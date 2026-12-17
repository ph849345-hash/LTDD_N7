import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../services/engagement_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/post_comments_sheet.dart';
import '../widgets/reaction_bar.dart';
import '../widgets/sc_icon.dart';
import 'community_hub_sheets.dart';
import 'recipe_screen.dart';
import 'user_profile_screen.dart';

/// Màn hình Quản lý dữ liệu cá nhân: xem chi tiết các bài viết đã lưu,
/// công thức yêu thích và nguyên liệu hiện có trong tủ lạnh.
class PersonalDataScreen extends StatefulWidget {
  const PersonalDataScreen({
    super.key,
    required this.state,
    this.initialTab = 0,
  });

  final AppState state;
  final int initialTab;

  @override
  State<PersonalDataScreen> createState() => _PersonalDataScreenState();
}

class _PersonalDataScreenState extends State<PersonalDataScreen> {
  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.state.api.isConfigured) {
        widget.state.refreshBookmarkedPosts();
      }
    });
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return 'Gần đây';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    if (diff.inDays < 7) return '${diff.inDays} ngày trước';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  void _openPostDetail(CommunityPost post) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SavedPostDetailSheet(
        state: widget.state,
        post: post,
        formatTime: _formatDateTime,
        onOpenAuthor: () {
          Navigator.pop(context);
          _openAuthorProfile(post);
        },
      ),
    );
  }

  void _openAuthorProfile(CommunityPost post) {
    final targetId = (post.authorId != null && post.authorId!.isNotEmpty)
        ? post.authorId!
        : (post.isOwner ? (widget.state.currentUserId ?? 'demo-user-me') : 'user-${post.author.hashCode}');
    Navigator.push(
      context,
      smartCookPageRoute(
        context,
        UserProfileScreen(
          state: widget.state,
          userId: targetId,
          initialName: post.author,
          initialAvatarUrl: post.authorAvatarUrl,
        ),
      ),
    );
  }

  Future<void> _unbookmarkPost(CommunityPost post) async {
    final messenger = ScaffoldMessenger.of(context);
    await widget.state.toggleBookmarkPost(post);
    if (!mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Đã bỏ lưu bài viết khỏi dữ liệu cá nhân.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final savedPosts = widget.state.savedPosts;
    final savedRecipes = widget.state.savedRecipes;
    final fridgeItems = widget.state.fridgeItems;

    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2),
      child: DecorativeScaffold(
        decorationOpacity: 0.72,
        appBar: AppBar(
          title: const Text('Quản lý dữ liệu cá nhân'),
          leading: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const SmartCookSvgIcon('back'),
          ),
          actions: [
            IconButton(
              tooltip: 'Bài viết, bình luận & chặn',
              onPressed: () => Navigator.push(
                context,
                smartCookPageRoute(
                  context,
                  PersonalSafetyModerationScreen(state: widget.state),
                ),
              ),
              icon: const SmartCookSvgIcon('shield', size: 20),
            ),
            IconButton(
              tooltip: 'Bộ sưu tập công thức',
              onPressed: () => Navigator.push(
                context,
                smartCookPageRoute(
                  context,
                  RecipeCollectionsScreen(state: widget.state),
                ),
              ),
              icon: const SmartCookSvgIcon('bookmark', size: 20),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: SmartCookCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                borderRadius: SmartCookRadius.lg,
                child: Row(
                  children: [
                    Expanded(
                      child: _SummaryCountCell(
                        icon: 'bookmark',
                        count: savedPosts.length,
                        label: 'Bài viết đã lưu',
                        color: c.primary,
                      ),
                    ),
                    Container(width: 1, height: 34, color: c.divider),
                    Expanded(
                      child: _SummaryCountCell(
                        icon: 'heart',
                        count: savedRecipes.length,
                        label: 'Công thức thích',
                        color: c.error,
                      ),
                    ),
                    Container(width: 1, height: 34, color: c.divider),
                    Expanded(
                      child: _SummaryCountCell(
                        icon: 'fridge',
                        count: fridgeItems.length,
                        label: 'Trong tủ lạnh',
                        color: c.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: c.surfaceSecondary,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.divider),
                ),
                child: TabBar(
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: c.divider),
                  ),
                  indicatorPadding: const EdgeInsets.all(3),
                  labelColor: c.primary,
                  unselectedLabelColor: c.textSecondary,
                  labelStyle: t.caption.copyWith(fontWeight: FontWeight.w700),
                  tabs: [
                    Tab(text: 'Bài viết (${savedPosts.length})'),
                    Tab(text: 'Công thức (${savedRecipes.length})'),
                    Tab(text: 'Tủ lạnh (${fridgeItems.length})'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: TabBarView(
                children: [
                  _SavedPostsTab(
                    posts: savedPosts,
                    loading: widget.state.bookmarksLoading,
                    formatTime: _formatDateTime,
                    onRefresh: () => widget.state.refreshBookmarkedPosts(),
                    onOpenDetail: _openPostDetail,
                    onOpenAuthor: _openAuthorProfile,
                    onReact: (post, reaction) => widget.state.reactToPost(post, reaction: reaction),
                    onUnbookmark: _unbookmarkPost,
                  ),
                  _SavedRecipesTab(
                    recipes: savedRecipes,
                    onOpenRecipe: (r) => Navigator.push(
                      context,
                      smartCookPageRoute(
                        context,
                        RecipeDetailScreen(state: widget.state, recipe: r),
                      ),
                    ),
                    onRemoveFavorite: (r) async {
                      final messenger = ScaffoldMessenger.of(context);
                      await widget.state.toggleSaved(r);
                      if (mounted) {
                        messenger.showSnackBar(
                          SnackBar(content: Text('Đã bỏ yêu thích "${r.name}".')),
                        );
                      }
                    },
                  ),
                  _FridgeDataTab(
                    items: fridgeItems,
                    onRemoveItem: (item) async {
                      final messenger = ScaffoldMessenger.of(context);
                      await widget.state.removeFridgeItem(item.id);
                      if (mounted) {
                        messenger.showSnackBar(
                          SnackBar(content: Text('Đã xóa "${item.name}" khỏi tủ lạnh.')),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCountCell extends StatelessWidget {
  const _SummaryCountCell({
    required this.icon,
    required this.count,
    required this.label,
    required this.color,
  });

  final String icon;
  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SmartCookSvgIcon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              '$count',
              style: t.h3.copyWith(color: color),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.caption,
        ),
      ],
    );
  }
}

class _SavedPostsTab extends StatelessWidget {
  const _SavedPostsTab({
    required this.posts,
    required this.loading,
    required this.formatTime,
    required this.onRefresh,
    required this.onOpenDetail,
    required this.onOpenAuthor,
    required this.onReact,
    required this.onUnbookmark,
  });

  final List<CommunityPost> posts;
  final bool loading;
  final String Function(DateTime?) formatTime;
  final Future<void> Function() onRefresh;
  final ValueChanged<CommunityPost> onOpenDetail;
  final ValueChanged<CommunityPost> onOpenAuthor;
  final void Function(CommunityPost post, String? reaction) onReact;
  final ValueChanged<CommunityPost> onUnbookmark;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    if (loading && posts.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (posts.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: const [
            SizedBox(height: 28),
            SmartCookEmptyState(
              title: 'Chưa có bài viết nào được lưu',
              description:
                  'Khi lướt Cộng đồng, hãy bấm biểu tượng dấu trang (Bookmark) ở góc phải bài viết để lưu lại xem sau tại đây.',
              icon: 'bookmark',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        itemCount: posts.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final post = posts[index];
          final hasCustomPhoto = post.imageUrls.isNotEmpty &&
              !post.imageUrls.first.endsWith('food_hero.png');

          return SmartCookCard(
            onTap: () => onOpenDetail(post),
            padding: const EdgeInsets.all(14),
            borderRadius: SmartCookRadius.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SmartCookAvatar(
                      name: post.author,
                      imagePath: post.authorAvatarUrl,
                      size: 38,
                      radius: 13,
                      onTap: () => onOpenAuthor(post),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => onOpenAuthor(post),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              post.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.label.copyWith(fontSize: 13.5),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(formatTime(post.createdAt), style: t.caption),
                                const SizedBox(width: 6),
                                SmartCookSvgIcon(
                                  post.isPrivate ? 'lock' : 'globe',
                                  size: 11,
                                  color: c.textSecondary,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    post.privacy,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.caption,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Tooltip(
                      message: 'Bỏ lưu bài viết',
                      child: IconButton(
                        onPressed: () => onUnbookmark(post),
                        icon: SmartCookSvgIcon(
                          'bookmark-filled',
                          size: 20,
                          color: c.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (post.dishName != null && post.dishName!.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ScTag(
                    post.dishName!,
                    color: c.primarySoft,
                    textColor: c.primaryDeep,
                  ),
                ],
                if (post.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    post.text,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyMedium,
                  ),
                ],
                if (hasCustomPhoto) ...[
                  const SizedBox(height: 10),
                  SmartCookFoodImage(
                    imagePath: post.imageUrls.first,
                    title: post.dishName ?? post.author,
                    width: double.infinity,
                    height: 168,
                    borderRadius: 12,
                    fit: BoxFit.cover,
                  ),
                ],
                const SizedBox(height: 10),
                Divider(height: 1, color: c.divider),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          PostReactionControl(
                            post: post,
                            compact: true,
                            onSelectReaction: (r) => onReact(post, r),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SmartCookSvgIcon('comment', size: 14, color: c.textSecondary),
                              const SizedBox(width: 4),
                              Text('${post.comments} bình luận', style: t.caption),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Xem chi tiết ›',
                      style: t.caption.copyWith(
                        color: c.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SavedRecipesTab extends StatelessWidget {
  const _SavedRecipesTab({
    required this.recipes,
    required this.onOpenRecipe,
    required this.onRemoveFavorite,
  });

  final List<Recipe> recipes;
  final ValueChanged<Recipe> onOpenRecipe;
  final ValueChanged<Recipe> onRemoveFavorite;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    if (recipes.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: const [
          SizedBox(height: 28),
          SmartCookEmptyState(
            title: 'Chưa có công thức yêu thích',
            description:
                'Nhấn biểu tượng trái tim ở bất kỳ món ăn nào trong mục Khám phá công thức để lưu lại tại đây.',
            icon: 'heart',
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      itemCount: recipes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final recipe = recipes[index];
        return SmartCookCard(
          onTap: () => onOpenRecipe(recipe),
          padding: const EdgeInsets.all(12),
          borderRadius: SmartCookRadius.lg,
          child: Row(
            children: [
              SmartCookFoodImage(
                imagePath: recipe.imageUrl,
                title: recipe.name,
                width: 68,
                height: 68,
                borderRadius: 12,
                fit: BoxFit.cover,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.label.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${recipe.category} • ${recipe.minutes} phút • ${recipe.difficulty}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall,
                    ),
                    if (recipe.authorName != null && recipe.authorName!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Bởi ${recipe.authorName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption,
                      ),
                    ],
                  ],
                ),
              ),
              Tooltip(
                message: 'Bỏ yêu thích',
                child: IconButton(
                  onPressed: () => onRemoveFavorite(recipe),
                  icon: SmartCookSvgIcon(
                    'heart-filled',
                    size: 20,
                    color: c.error,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FridgeDataTab extends StatelessWidget {
  const _FridgeDataTab({
    required this.items,
    required this.onRemoveItem,
  });

  final List<FridgeItem> items;
  final ValueChanged<FridgeItem> onRemoveItem;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    if (items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: const [
          SizedBox(height: 28),
          SmartCookEmptyState(
            title: 'Tủ lạnh đang trống',
            description: 'Thêm nguyên liệu trong mục Tủ lạnh để theo dõi hạn sử dụng tại đây.',
            icon: 'fridge',
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = items[index];
        final isExpired = item.daysLeft < 0;
        final isSoon = item.daysLeft >= 0 && item.daysLeft <= 2;
        final statusText = isExpired
            ? 'Đã hết hạn'
            : (item.daysLeft == 0 ? 'Hết hạn hôm nay' : 'Còn ${item.daysLeft} ngày');
        final statusColor = isExpired ? c.error : (isSoon ? c.warning : c.success);
        final qtyStr = item.quantity % 1 == 0
            ? item.quantity.toInt().toString()
            : item.quantity.toString();

        return SmartCookCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          borderRadius: SmartCookRadius.lg,
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: SmartCookSvgIcon('ingredient', size: 20, color: statusColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: t.label.copyWith(fontSize: 14)),
                    const SizedBox(height: 3),
                    Text(
                      '$qtyStr ${item.unit} • HSD ${item.expiry.day.toString().padLeft(2, '0')}/${item.expiry.month.toString().padLeft(2, '0')}/${item.expiry.year}',
                      style: t.bodySmall,
                    ),
                  ],
                ),
              ),
                    Flexible(
                      child: ScTag(
                        statusText,
                        color: statusColor.withValues(alpha: 0.14),
                        textColor: statusColor,
                      ),
                    ),
              IconButton(
                tooltip: 'Xóa nguyên liệu',
                onPressed: () => onRemoveItem(item),
                icon: SmartCookSvgIcon('trash', size: 17, color: c.textSecondary),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SavedPostDetailSheet extends StatefulWidget {
  const _SavedPostDetailSheet({
    required this.state,
    required this.post,
    required this.formatTime,
    required this.onOpenAuthor,
  });

  final AppState state;
  final CommunityPost post;
  final String Function(DateTime?) formatTime;
  final VoidCallback onOpenAuthor;

  @override
  State<_SavedPostDetailSheet> createState() => _SavedPostDetailSheetState();
}

class _SavedPostDetailSheetState extends State<_SavedPostDetailSheet> {
  final TextEditingController _commentCtrl = TextEditingController();
  final FocusNode _commentFocus = FocusNode();
  PostComment? _replyingTo;
  bool _loadingComments = false;
  bool _sendingComment = false;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    if (!widget.state.api.isConfigured) return;
    setState(() => _loadingComments = true);
    try {
      final raw = await widget.state.api.getPostComments(widget.post.id);
      widget.post.commentsList
        ..clear()
        ..addAll(raw.map((e) {
          final map = e as Map<String, dynamic>;
          EngagementApi.captureCommentMetaFromJson(map);
          return PostComment.fromJson(map);
        }));
      widget.post.comments = widget.post.commentsList.length;
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingComments = false);
    }
  }

  Future<void> _submitComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty || _sendingComment) return;
    setState(() => _sendingComment = true);
    try {
      await widget.state.addComment(
        widget.post.id,
        text,
        parentId: _replyingTo?.id,
        targetPost: widget.post,
      );
      if (widget.state.api.isConfigured &&
          widget.post.commentsList.every((c) => c.content != text)) {
        await _loadComments();
      }
      _commentCtrl.clear();
      _replyingTo = null;
    } catch (_) {
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final post = widget.post;
    final visibleImages = post.imageUrls
        .where((u) => !u.endsWith('food_hero.png'))
        .toList();

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(SmartCookRadius.xl)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        expand: false,
        builder: (context, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: c.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
              child: Row(
                children: [
                  SmartCookAvatar(
                    name: post.author,
                    imagePath: post.authorAvatarUrl,
                    size: 40,
                    radius: 13,
                    onTap: widget.onOpenAuthor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: widget.onOpenAuthor,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(post.author, style: t.label.copyWith(fontSize: 14.5)),
                          Text(
                            '${widget.formatTime(post.createdAt)} • ${post.privacy}',
                            style: t.caption,
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: post.bookmarked ? 'Bỏ lưu' : 'Lưu bài viết',
                    onPressed: () async {
                      await widget.state.toggleBookmarkPost(post);
                      if (mounted) setState(() {});
                    },
                    icon: SmartCookSvgIcon(
                      post.bookmarked ? 'bookmark-filled' : 'bookmark',
                      size: 20,
                      color: post.bookmarked ? c.primary : c.textSecondary,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const SmartCookSvgIcon('close', size: 18),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: c.divider),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                children: [
                  if (post.dishName != null && post.dishName!.trim().isNotEmpty) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ScTag(
                        post.dishName!,
                        color: c.primarySoft,
                        textColor: c.primaryDeep,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(post.text, style: t.bodyLarge),
                  if (visibleImages.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    ...visibleImages.map(
                      (img) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SmartCookFoodImage(
                          imagePath: img,
                          title: post.dishName ?? post.author,
                          width: double.infinity,
                          height: 220,
                          borderRadius: 14,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      ReactionSummaryRow(post: post),
                      const SizedBox(width: 10),
                      PostReactionControl(
                        post: post,
                        compact: true,
                        onSelectReaction: (r) async {
                          await widget.state.reactToPost(post, reaction: r);
                          if (mounted) setState(() {});
                        },
                      ),
                      const Spacer(),
                      SmartCookSvgIcon('comment', size: 17, color: c.textSecondary),
                      const SizedBox(width: 6),
                      Text('${post.comments} bình luận', style: t.caption),
                    ],
                  ),
                  Divider(height: 22, color: c.divider),
                  Text('Bình luận', style: t.label),
                  const SizedBox(height: 10),
                  if (_loadingComments)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else
                    PostCommentsThread(
                      post: post,
                      comments: post.commentsList,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      emptyText: 'Chưa có bình luận nào cho bài viết này.',
                      onReplyTap: (cm) {
                        setState(() => _replyingTo = cm);
                        _commentFocus.requestFocus();
                      },
                    ),
                ],
              ),
            ),
            Divider(height: 1, color: c.divider),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_replyingTo != null)
                    ReplyingToBanner(
                      authorName: _replyingTo!.author,
                      onCancel: () => setState(() => _replyingTo = null),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentCtrl,
                          focusNode: _commentFocus,
                          decoration: InputDecoration(
                            hintText: _replyingTo != null
                                ? 'Viết phản hồi cho @${_replyingTo!.author}...'
                                : 'Viết bình luận...',
                            isDense: true,
                          ),
                          onSubmitted: (_) => _submitComment(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _sendingComment ? null : _submitComment,
                        icon: SmartCookSvgIcon('send', size: 20, color: c.primary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
