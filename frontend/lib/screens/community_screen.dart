import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../services/engagement_api.dart';
import '../services/image_capture.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/post_comments_sheet.dart';
import '../widgets/reaction_bar.dart';
import '../widgets/sc_icon.dart';
import '../widgets/smartcook_media_cache.dart';
import 'community_hub_sheets.dart';
import 'story_screens.dart';
import 'user_discovery_screen.dart';
import 'user_profile_screen.dart';

/// Bảng màu chuẩn cho cửa sổ Tạo bài viết phong cách Facebook Mobile.
class _FbPalette {
  static const bg = Color(0xFFFFFFFF);
  static const surfaceSubtle = Color(0xFFF0F2F5);
  static const pillBg = Color(0xFFE4E6EB);
  static const primaryBlue = Color(0xFF0866FF);
  static const primaryBlueSoft = Color(0xFFE7F3FF);
  static const textPrimary = Color(0xFF050505);
  static const textSecondary = Color(0xFF65676B);
  static const divider = Color(0xFFCED0D4);
  static const disabledText = Color(0xFFBCC0C4);
  static const photoGreen = Color(0xFF45BD62);
  static const dishAmber = Color(0xFFF7B928);
  static const tipCoral = Color(0xFFF5533D);
  static const errorRed = Color(0xFFE41E3F);
}

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key, required this.state});
  final AppState state;

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchCtrl = TextEditingController();
  late final EngagementApi _engagement = EngagementApi(widget.state.api);

  String _postTypeFilter = 'all';
  String _sort = 'latest';
  bool _followingOnly = false;
  List<CommunityPost>? _filteredFeed;
  bool _filterLoading = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    widget.state.addListener(_onStateChanged);
    if (widget.state.api.isConfigured && widget.state.posts.length <= 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.state.refreshFeed();
          widget.state.refreshStories();
        }
      });
    }
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  bool get _hasActiveQueryOrFilter =>
      _postTypeFilter != 'all' ||
      _sort == 'trending' ||
      _followingOnly ||
      _searchCtrl.text.trim().isNotEmpty;

  Future<void> _applyFilter() async {
    if (!_hasActiveQueryOrFilter) {
      setState(() => _filteredFeed = null);
      return;
    }
    setState(() => _filterLoading = true);
    try {
      final list = await _engagement.fetchFilteredPosts(
        postType: _postTypeFilter,
        sort: _sort,
        query: _searchCtrl.text,
        followingOnly: _followingOnly,
        fallbackPosts: widget.state.publicFeedPosts,
      );
      if (mounted) setState(() => _filteredFeed = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _filterLoading = false);
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 260) {
      widget.state.loadMoreFeed();
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _scrollController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _createPost({String? preselectedDish, bool openPickerOnStart = false}) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CreateCommunityPostSheet(
        state: widget.state,
        preselectedDish: preselectedDish,
        openPickerOnStart: openPickerOnStart,
      ),
    );

    if (result != null && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result == 'story'
                ? 'Đã chia sẻ khoảnh khắc vào Tin (24 giờ)!'
                : 'Đã đăng bài viết thành công!',
          ),
        ),
      );
    }
  }

  Future<void> _openCreateStory() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StoryCreatorSheet(state: widget.state),
    );
    if (created == true && mounted) {
      setState(() {});
    }
  }

  void _openStoryViewer(List<StoryItem> activeStories, int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => StoryViewerScreen(
          state: widget.state,
          stories: activeStories,
          initialIndex: initialIndex,
          onAuthorTap: (authorId, authorName) {
            if (authorId == widget.state.currentUserId) {
              widget.state.setTab(4);
              return;
            }
            Navigator.push(
              context,
              smartCookPageRoute(
                context,
                UserProfileScreen(
                  state: widget.state,
                  userId: authorId,
                  initialName: authorName,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openAuthorProfile(CommunityPost post) {
    if (post.isOwner || post.authorId == widget.state.currentUserId) {
      widget.state.setTab(4);
      return;
    }
    if (post.authorId != null && post.authorId!.isNotEmpty) {
      Navigator.push(
        context,
        smartCookPageRoute(
          context,
          UserProfileScreen(
            state: widget.state,
            userId: post.authorId!,
            initialName: post.author,
            initialAvatarUrl: post.authorAvatarUrl,
          ),
        ),
      );
    }
  }

  Future<void> _deleteOwnPost(CommunityPost post) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa bài viết?'),
        content: const Text('Bài viết sẽ bị xóa vĩnh viễn khỏi bảng tin và trang cá nhân.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Xóa', style: TextStyle(color: ctx.scColors.error)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await widget.state.deletePost(post);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _toggleOwnPostPrivacy(CommunityPost post) async {
    final nextPrivacy = post.isPrivate ? 'Công khai' : 'Chỉ mình tôi';
    try {
      await widget.state.updatePost(post, privacy: nextPrivacy);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã chuyển bài viết sang chế độ $nextPrivacy.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  void _openImageViewer(List<String> paths, int initialIndex, {String? title}) {
    if (paths.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullScreenImageViewer(
          imagePaths: paths,
          initialIndex: initialIndex,
          title: title,
        ),
      ),
    );
  }

  void _showCommentsBottomSheet(CommunityPost post) {
    showPostCommentsBottomSheet(
      context: context,
      state: widget.state,
      post: post,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _editOwnPost(CommunityPost post) async {
    final textCtrl = TextEditingController(text: post.text);
    final dishCtrl = TextEditingController(text: post.dishName ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chỉnh sửa bài viết'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SmartCookTextField(controller: textCtrl, label: 'Nội dung bài viết', maxLines: 4),
              const SizedBox(height: 10),
              SmartCookTextField(controller: dishCtrl, label: 'Tên món ăn (không bắt buộc)'),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu')),
        ],
      ),
    );
    final nextText = textCtrl.text.trim();
    final nextDish = dishCtrl.text.trim();
    textCtrl.dispose();
    dishCtrl.dispose();
    if (ok == true && nextText.isNotEmpty && mounted) {
      await widget.state.updatePost(post, text: nextText, dishName: nextDish);
      if (_hasActiveQueryOrFilter) await _applyFilter();
    }
  }

  Future<void> _hidePost(CommunityPost post) async {
    await _engagement.hidePost(post.id);
    if (_filteredFeed != null) {
      _filteredFeed = _filteredFeed!.where((p) => p.id != post.id).toList();
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã ẩn bài viết khỏi bảng tin của bạn.')),
    );
  }

  Future<void> _blockAuthor(CommunityPost post) async {
    if (post.authorId == null || post.authorId!.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Chặn ${post.author}?'),
        content: const Text('Bạn sẽ không còn thấy bài viết của người này trên bảng tin cộng đồng.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Chặn', style: TextStyle(color: ctx.scColors.error)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final msg = await _engagement.blockUser(post.authorId!, fullName: post.author);
    if (_filteredFeed != null) {
      _filteredFeed = _filteredFeed!.where((p) => p.authorId != post.authorId).toList();
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final blockedIds = EngagementApi.demoBlockedUsers.map((e) => e.userId).toSet();
    final hiddenIds = EngagementApi.demoHiddenPostIds;
    final baseFeed = (_filteredFeed ?? widget.state.publicFeedPosts)
        .where((p) => !hiddenIds.contains(p.id) && (p.authorId == null || !blockedIds.contains(p.authorId)))
        .toList();
    final feedPosts = baseFeed;
    final stories = widget.state.activeStories;

    return SafeArea(
      child: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          await Future.wait([
            widget.state.refreshFeed(),
            widget.state.refreshStories(),
          ]);
        },
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 18, 18, 12),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Cộng đồng SmartCook', style: t.h1.copyWith(fontSize: 22)),
                    ),
                    InkWell(
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(context, UserDiscoveryScreen(state: widget.state)),
                      ),
                      borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SmartCookSvgIcon('community', size: 15, color: c.primaryDeep),
                            const SizedBox(width: 5),
                            Text(
                              'Khám phá',
                              style: t.caption.copyWith(
                                color: c.primaryDeep,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Khu vực Tin (Story 24h)
            SliverToBoxAdapter(
              child: _StoryStrip(
                state: widget.state,
                stories: stories,
                onCreateStory: _openCreateStory,
                onTapStory: (idx) => _openStoryViewer(stories, idx),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            // Dải hoạt động Cộng đồng: Thử thách, Nấu cùng, Nhật ký, Bộ sưu tập công khai
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  children: [
                    _HubShortcutChip(
                      icon: 'flame',
                      label: 'Thử thách',
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(context, ChallengesAndBadgesScreen(state: widget.state)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _HubShortcutChip(
                      icon: 'cooking-pot',
                      label: 'Nấu cùng nhau',
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(context, CookTogetherScreen(state: widget.state)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _HubShortcutChip(
                      icon: 'recipe',
                      label: 'Nhật ký bếp',
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(context, KitchenDiaryScreen(state: widget.state)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _HubShortcutChip(
                      icon: 'globe',
                      label: 'Bộ sưu tập',
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(context, PublicCollectionsScreen(state: widget.state)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            // Ô tạo bài viết nhanh
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              sliver: SliverToBoxAdapter(
                child: SmartCookCard(
                  onTap: () => _createPost(),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  borderRadius: 16,
                  child: Row(
                    children: [
                      SmartCookAvatar(
                        name: widget.state.displayName,
                        imagePath: widget.state.myProfile?.avatarUrl,
                        size: 40,
                        radius: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: c.surfaceSecondary,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Text(
                            'Bạn đang nghĩ gì về món ăn hôm nay?',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall.copyWith(fontSize: 13.5, color: c.textSecondary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => _createPost(openPickerOnStart: true),
                        borderRadius: BorderRadius.circular(12),
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: SmartCookSvgIcon(
                            'image',
                            size: 24,
                            color: _FbPalette.photoGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Tìm kiếm & bộ lọc bảng tin (Thịnh hành, Đang theo dõi, Hỏi đáp, Công thức, Thực đơn, Video)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 4),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _applyFilter(),
                      onChanged: (_) => _applyFilter(),
                      decoration: InputDecoration(
                        hintText: 'Tìm bài viết, món ăn, mẹo nấu hoặc tác giả...',
                        prefixIcon: const Padding(
                          padding: EdgeInsets.all(12),
                          child: SmartCookSvgIcon('search', size: 18),
                        ),
                        suffixIcon: _searchCtrl.text.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _applyFilter();
                                },
                                icon: const SmartCookSvgIcon('close', size: 16),
                              ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _FeedFilterChip(
                            label: 'Tất cả',
                            selected: !_hasActiveQueryOrFilter,
                            onTap: () {
                              _postTypeFilter = 'all';
                              _sort = 'latest';
                              _followingOnly = false;
                              _searchCtrl.clear();
                              _applyFilter();
                            },
                          ),
                          _FeedFilterChip(
                            label: 'Thịnh hành',
                            selected: _sort == 'trending',
                            onTap: () {
                              _sort = _sort == 'trending' ? 'latest' : 'trending';
                              _applyFilter();
                            },
                          ),
                          _FeedFilterChip(
                            label: 'Đang theo dõi',
                            selected: _followingOnly,
                            onTap: () {
                              _followingOnly = !_followingOnly;
                              _applyFilter();
                            },
                          ),
                          _FeedFilterChip(
                            label: 'Hỏi đáp & Giải cứu',
                            selected: _postTypeFilter == 'question',
                            onTap: () {
                              _postTypeFilter = _postTypeFilter == 'question' ? 'all' : 'question';
                              _applyFilter();
                            },
                          ),
                          _FeedFilterChip(
                            label: 'Công thức',
                            selected: _postTypeFilter == 'recipe',
                            onTap: () {
                              _postTypeFilter = _postTypeFilter == 'recipe' ? 'all' : 'recipe';
                              _applyFilter();
                            },
                          ),
                          _FeedFilterChip(
                            label: 'Thực đơn',
                            selected: _postTypeFilter == 'menu',
                            onTap: () {
                              _postTypeFilter = _postTypeFilter == 'menu' ? 'all' : 'menu';
                              _applyFilter();
                            },
                          ),
                          _FeedFilterChip(
                            label: 'Video',
                            selected: _postTypeFilter == 'video',
                            onTap: () {
                              _postTypeFilter = _postTypeFilter == 'video' ? 'all' : 'video';
                              _applyFilter();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(22, 12, 22, 10),
              sliver: SliverToBoxAdapter(child: SectionTitle('Bảng tin gần đây')),
            ),
            if ((widget.state.feedLoading || _filterLoading) && feedPosts.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (feedPosts.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 30),
                sliver: SliverToBoxAdapter(
                  child: SmartCookEmptyState(
                    title: 'Chưa có bài viết cộng đồng',
                    description: widget.state.feedError ?? 'Hãy chia sẻ món ngon đầu tiên hoặc kéo xuống để làm mới bảng tin.',
                    icon: 'community',
                    actionLabel: widget.state.feedError != null ? 'Thử lại' : 'Khám phá mọi người',
                    onAction: () {
                      if (widget.state.feedError != null) {
                        widget.state.refreshFeed();
                      } else {
                        Navigator.push(
                          context,
                          smartCookPageRoute(context, UserDiscoveryScreen(state: widget.state)),
                        );
                      }
                    },
                  ),
                ),
              )
            else ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
                sliver: SliverList.separated(
                  itemCount: feedPosts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (context, i) {
                    final post = feedPosts[i];
                    return _PostCard(
                      key: ValueKey('community-post-${post.id}'),
                      post: post,
                      onAuthorTap: () => _openAuthorProfile(post),
                      onImageTap: (idx) => _openImageViewer(
                        post.imageUrls,
                        idx,
                        title: post.dishName ?? post.author,
                      ),
                      onReact: (reaction) async {
                        await widget.state.reactToPost(post, reaction: reaction);
                        if (mounted) setState(() {});
                      },
                      onComment: () => _showCommentsBottomSheet(post),
                      onBookmark: () {
                        widget.state.toggleBookmarkPost(post);
                        setState(() {});
                      },
                      onFollow: () {
                        widget.state.toggleFollowAuthor(post);
                        setState(() {});
                      },
                      onTogglePrivacy: post.isOwner ? () => _toggleOwnPostPrivacy(post) : null,
                      onEdit: post.isOwner ? () => _editOwnPost(post) : null,
                      onDelete: post.isOwner ? () => _deleteOwnPost(post) : null,
                      onHide: () => _hidePost(post),
                      onReport: () => showReportContentDialog(
                        context,
                        engagement: _engagement,
                        targetType: 'post',
                        targetId: post.id,
                      ),
                      onBlockAuthor: (!post.isOwner && post.authorId != null) ? () => _blockAuthor(post) : null,
                      onVote: () async {
                        await _engagement.toggleVote(post.id);
                        if (mounted) setState(() {});
                      },
                      onCookedThis: () => _createPost(preselectedDish: post.dishName),
                      onCopyShare: () async {
                        final res = await _engagement.sharePost(post.id);
                        await Clipboard.setData(ClipboardData(text: '${res.link} — ${post.author}: ${post.text}'));
                        if (!context.mounted) return;
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Đã sao chép liên kết chia sẻ (${res.shares} lượt chia sẻ)!')),
                        );
                      },
                    );
                  },
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
                sliver: SliverToBoxAdapter(
                  child: _FeedFooter(
                    loadingMore: widget.state.feedLoadingMore,
                    hasMore: widget.state.feedHasMore,
                    error: widget.state.feedError,
                    onRetry: () => widget.state.loadMoreFeed(),
                    onDiscoverTap: () => Navigator.push(
                      context,
                      smartCookPageRoute(context, UserDiscoveryScreen(state: widget.state)),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Cửa sổ Tạo bài viết phong cách Facebook Mobile (dùng được từ Cộng đồng và sau khi nấu xong).
class CreateCommunityPostSheet extends StatefulWidget {
  const CreateCommunityPostSheet({
    super.key,
    required this.state,
    this.preselectedDish,
    this.initialText,
    this.openPickerOnStart = false,
    this.openCameraOnStart = false,
  });

  final AppState state;
  final String? preselectedDish;
  final String? initialText;
  final bool openPickerOnStart;
  final bool openCameraOnStart;

  @override
  State<CreateCommunityPostSheet> createState() => _CreateCommunityPostSheetState();
}

class _CreateCommunityPostSheetState extends State<CreateCommunityPostSheet> {
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _tipController = TextEditingController();
  final TextEditingController _customDishController = TextEditingController();
  final TextEditingController _videoUrlController = TextEditingController();
  final FocusNode _contentFocus = FocusNode();
  final ImagePicker _picker = ImagePicker();

  final List<XFile> _selectedImages = [];
  String? _selectedDish;
  String _postType = 'post';
  bool _showVideoField = false;
  late String _privacy;
  bool _shareAsStory = false;
  String _storyBgHex = '#2D6A4F';
  bool _showTipField = false;
  bool _submitting = false;
  String? _errorMessage;

  static const _postTypeOptions = [
    ('post', 'Kinh nghiệm'),
    ('question', 'Hỏi đáp / Giải cứu'),
    ('recipe', 'Công thức'),
    ('menu', 'Thực đơn'),
    ('video', 'Video'),
  ];

  static const _storyColors = [
    ('#2D6A4F', Color(0xFF2D6A4F)),
    ('#B13D66', Color(0xFFB13D66)),
    ('#20756D', Color(0xFF20756D)),
    ('#B3682D', Color(0xFFB3682D)),
    ('#4A90B8', Color(0xFF4A90B8)),
  ];

  @override
  void initState() {
    super.initState();
    _privacy = widget.state.preferredPostPrivacy;
    if (widget.preselectedDish != null && widget.preselectedDish!.trim().isNotEmpty) {
      _selectedDish = widget.preselectedDish!.trim();
    }
    if (widget.initialText != null && widget.initialText!.trim().isNotEmpty) {
      _contentController.text = widget.initialText!.trim();
    }

    if (widget.openCameraOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickFromCamera();
      });
    } else if (widget.openPickerOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickFromGallery();
      });
    }
  }

  @override
  void dispose() {
    _contentController.dispose();
    _tipController.dispose();
    _customDishController.dispose();
    _videoUrlController.dispose();
    _contentFocus.dispose();
    super.dispose();
  }

  bool get _canSubmit {
    if (_submitting) return false;
    final hasText = _contentController.text.trim().isNotEmpty;
    final hasTip = _tipController.text.trim().isNotEmpty;
    final hasImages = _selectedImages.isNotEmpty;
    return hasText || hasTip || hasImages;
  }

  /// Chọn nhiều ảnh gốc từ thư viện — TUYỆT ĐỐI KHÔNG nén, KHÔNG resize, KHÔNG giảm quality.
  Future<void> _pickFromGallery() async {
    try {
      final picked = await _picker.pickMultiImage(requestFullMetadata: true);
      if (picked.isEmpty || !mounted) return;
      for (final xfile in picked) {
        await SmartCookMediaCache.cacheXFile(xfile);
      }
      if (!mounted) return;
      setState(() {
        for (final xfile in picked) {
          final exists = _selectedImages.any((f) => f.path == xfile.path);
          if (!exists) {
            _selectedImages.add(xfile);
          }
        }
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Không thể mở thư viện ảnh: $e');
    }
  }

  /// Chụp ảnh gốc từ camera — TUYỆT ĐỐI KHÔNG nén, KHÔNG resize, KHÔNG giảm quality.
  Future<void> _pickFromCamera() async {
    try {
      final photo = await pickSmartCookImage(
        context,
        _picker,
        source: ImageSource.camera,
      );
      if (photo == null || !mounted) return;
      await SmartCookMediaCache.cacheXFile(photo);
      if (!mounted) return;
      setState(() {
        _selectedImages.add(photo);
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Không thể mở máy ảnh: $e');
    }
  }

  void _removeImageAt(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  void _openPreviewViewer(int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullScreenImageViewer(
          imagePaths: _selectedImages.map((f) => f.path).toList(),
          initialIndex: index,
          title: 'Xem trước ảnh gốc',
        ),
      ),
    );
  }

  Future<void> _selectPrivacy() async {
    const options = [
      ('Công khai', 'Mọi người đều có thể xem bài viết của bạn.', 'globe'),
      ('Chỉ mình tôi', 'Chỉ bạn mới có thể xem bài viết này.', 'lock'),
    ];

    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _FbPalette.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: _FbPalette.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _shareAsStory ? 'Ai có thể xem Tin này?' : 'Ai có thể xem bài viết này?',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _FbPalette.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ...options.map((opt) {
                final selected = _privacy == opt.$1;
                return ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: selected ? _FbPalette.primaryBlueSoft : _FbPalette.surfaceSubtle,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: SmartCookSvgIcon(
                        opt.$3,
                        size: 20,
                        color: selected ? _FbPalette.primaryBlue : _FbPalette.textPrimary,
                      ),
                    ),
                  ),
                  title: Text(
                    opt.$1,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: _FbPalette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    opt.$2,
                    style: const TextStyle(fontSize: 12.5, color: _FbPalette.textSecondary),
                  ),
                  trailing: selected
                      ? const SmartCookSvgIcon('check', size: 18, color: _FbPalette.primaryBlue)
                      : null,
                  onTap: () => Navigator.pop(ctx, opt.$1),
                );
              }),
            ],
          ),
        ),
      ),
    );

    if (chosen != null && mounted) {
      setState(() => _privacy = chosen);
      widget.state.setPreferredPostPrivacy(chosen);
    }
  }

  Future<void> _selectOrEditDish() async {
    _customDishController.text = _selectedDish ?? '';
    final recipeNames = widget.state.recipes.map((r) => r.name).toSet().toList();
    final suggestions = <String>{
      ...recipeNames,
      'Cá hồi sốt mật ong',
      'Bún gà trộn thanh mát',
      'Canh bí xanh nấu tôm',
      'Salad bơ trứng lòng đào',
      'Phở bò Hà Nội',
      'Món ăn tự sáng tạo',
    }.toList();

    final result = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _FbPalette.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _FbPalette.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text(
                      'Gắn tên món ăn',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: _FbPalette.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    if (_selectedDish != null)
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, ''),
                        child: const Text(
                          'Bỏ gắn',
                          style: TextStyle(color: _FbPalette.errorRed, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customDishController,
                        autocorrect: false,
                        enableSuggestions: false,
                        textCapitalization: TextCapitalization.sentences,
                        style: const TextStyle(fontSize: 15, color: _FbPalette.textPrimary),
                        decoration: InputDecoration(
                          hintText: 'Nhập hoặc chỉnh sửa tên món ăn...',
                          hintStyle: const TextStyle(color: _FbPalette.textSecondary, fontSize: 14.5),
                          filled: true,
                          fillColor: _FbPalette.surfaceSubtle,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _FbPalette.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx, _customDishController.text.trim());
                      },
                      child: const Text('Xong', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Gợi ý từ SmartCook',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _FbPalette.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: suggestions.map((name) {
                        final active = _selectedDish == name;
                        return InkWell(
                          onTap: () => Navigator.pop(ctx, name),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: active ? _FbPalette.primaryBlueSoft : _FbPalette.surfaceSubtle,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: active ? _FbPalette.primaryBlue : Colors.transparent,
                              ),
                            ),
                            child: Text(
                              name,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: active ? _FbPalette.primaryBlue : _FbPalette.textPrimary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedDish = result.trim().isEmpty ? null : result.trim();
      });
    }
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;

    final mainText = _contentController.text.trim();
    final tipText = _tipController.text.trim();
    final parts = <String>[];
    if (_selectedDish != null && _selectedDish!.isNotEmpty) {
      if (mainText.isNotEmpty) {
        parts.add('[$_selectedDish] $mainText');
      } else {
        parts.add('Mình vừa hoàn thành món $_selectedDish!');
      }
    } else if (mainText.isNotEmpty) {
      parts.add(mainText);
    }
    if (tipText.isNotEmpty) {
      parts.add('Bí quyết: $tipText');
    }

    final finalContent = parts.isNotEmpty ? parts.join('\n\n') : 'Chia sẻ khoảnh khắc vào bếp';

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      if (_shareAsStory) {
        await widget.state.addStory(
          content: finalContent,
          imageFile: _selectedImages.isNotEmpty ? _selectedImages.first : null,
          backgroundColor: _selectedImages.isEmpty ? _storyBgHex : null,
          privacy: _privacy,
        );
        if (mounted) {
          Navigator.pop(context, 'story');
        }
      } else {
        final rawVideo = _videoUrlController.text.trim();
        if (_postType != 'post' || rawVideo.isNotEmpty) {
          final created = await EngagementApi(widget.state.api).createTypedPost(
            text: finalContent,
            postType: _postType,
            dishName: _selectedDish,
            privacy: _privacy,
            videoUrl: rawVideo.isEmpty ? null : rawVideo,
            imageFiles: List<XFile>.from(_selectedImages),
          );
          if (created != null) {
            await widget.state.refreshFeed();
          } else {
            await widget.state.addPost(
              finalContent,
              dishName: _selectedDish,
              imageFiles: List<XFile>.from(_selectedImages),
              privacy: _privacy,
            );
            if (widget.state.posts.isNotEmpty) {
              EngagementApi.metaForPost(widget.state.posts.first.id)
                ..postType = _postType
                ..videoUrl = rawVideo.isEmpty ? null : rawVideo;
            }
          }
        } else {
          await widget.state.addPost(
            finalContent,
            dishName: _selectedDish,
            imageFiles: List<XFile>.from(_selectedImages),
            privacy: _privacy,
          );
        }
        if (mounted) {
          Navigator.pop(context, 'post');
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final privacyIcon = _privacy == 'Chỉ mình tôi' ? 'lock' : 'globe';

    return AnimatedPadding(
      duration: context.scMotion.ms(120),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: screenHeight * 0.92,
          minHeight: screenHeight * 0.56,
        ),
        decoration: const BoxDecoration(
          color: _FbPalette.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Thanh kéo + Tiêu đề "Tạo bài viết"
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _FbPalette.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 12, 10),
                child: SizedBox(
                  height: 38,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Center(
                        child: Text(
                          'Tạo bài viết',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: _FbPalette.textPrimary,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        child: InkWell(
                          onTap: _submitting ? null : () => Navigator.pop(context),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              color: _FbPalette.pillBg,
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: SmartCookSvgIcon(
                                'close',
                                size: 18,
                                color: _FbPalette.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, thickness: 1, color: _FbPalette.divider),

              // Phần nội dung có thể cuộn
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Thông tin người đăng + quyền riêng tư
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SmartCookAvatar(
                            name: widget.state.displayName,
                            size: 44,
                            radius: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.state.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    color: _FbPalette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    InkWell(
                                      onTap: _selectPrivacy,
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _FbPalette.pillBg,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            SmartCookSvgIcon(
                                              privacyIcon,
                                              size: 13,
                                              color: _FbPalette.textPrimary,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              _privacy,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: _FbPalette.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(width: 3),
                                            const SmartCookSvgIcon(
                                              'chevron-down',
                                              size: 13,
                                              color: _FbPalette.textPrimary,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (_selectedDish != null)
                                      InkWell(
                                        onTap: _selectOrEditDish,
                                        borderRadius: BorderRadius.circular(6),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _FbPalette.primaryBlueSoft,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const SmartCookSvgIcon(
                                                'chef-hat',
                                                size: 13,
                                                color: _FbPalette.primaryBlue,
                                              ),
                                              const SizedBox(width: 4),
                                              ConstrainedBox(
                                                constraints: const BoxConstraints(maxWidth: 160),
                                                child: Text(
                                                  _selectedDish!,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: _FbPalette.primaryBlue,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              const SmartCookSvgIcon(
                                                'edit',
                                                size: 12,
                                                color: _FbPalette.primaryBlue,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Chọn hình thức chia sẻ: Đăng lên trang cá nhân OR Thêm vào Tin (Story 24h)
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _FbPalette.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: _submitting ? null : () => setState(() => _shareAsStory = false),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                                  decoration: BoxDecoration(
                                    color: !_shareAsStory ? _FbPalette.bg : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Text(
                                    'Đăng lên trang cá nhân',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: !_shareAsStory ? FontWeight.w700 : FontWeight.w500,
                                      color: !_shareAsStory ? _FbPalette.primaryBlue : _FbPalette.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: _submitting ? null : () => setState(() => _shareAsStory = true),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                                  decoration: BoxDecoration(
                                    color: _shareAsStory ? _FbPalette.bg : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Text(
                                    'Thêm vào Tin (24h)',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: _shareAsStory ? FontWeight.w700 : FontWeight.w500,
                                      color: _shareAsStory ? _FbPalette.primaryBlue : _FbPalette.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!_shareAsStory) ...[
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _postTypeOptions.map((opt) {
                              final active = _postType == opt.$1;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(opt.$2),
                                  selected: active,
                                  onSelected: _submitting
                                      ? null
                                      : (_) => setState(() {
                                            _postType = opt.$1;
                                            if (opt.$1 == 'video') _showVideoField = true;
                                          }),
                                  selectedColor: _FbPalette.primaryBlueSoft,
                                  backgroundColor: _FbPalette.surfaceSubtle,
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: active ? _FbPalette.primaryBlue : _FbPalette.textPrimary,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                      if (!_shareAsStory && (_showVideoField || _postType == 'video')) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: _FbPalette.surfaceSubtle,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const SmartCookSvgIcon('play', size: 16, color: _FbPalette.primaryBlue),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _videoUrlController,
                                  autocorrect: false,
                                  style: const TextStyle(fontSize: 13.5, color: _FbPalette.textPrimary),
                                  decoration: const InputDecoration(
                                    hintText: 'Dán liên kết video hoặc chọn video nấu ăn...',
                                    border: InputBorder.none,
                                    filled: false,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _submitting
                                    ? null
                                    : () async {
                                        final v = await _picker.pickVideo(source: ImageSource.gallery);
                                        if (v != null && mounted) {
                                          setState(() {
                                            _videoUrlController.text = v.name;
                                            _postType = 'video';
                                          });
                                        }
                                      },
                                child: const Text('Chọn file'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_shareAsStory && _selectedImages.isEmpty) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Text(
                              'Màu nền Tin:',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: _FbPalette.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            ..._storyColors.map((opt) {
                              final active = opt.$1 == _storyBgHex;
                              return GestureDetector(
                                onTap: () => setState(() => _storyBgHex = opt.$1),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  margin: const EdgeInsets.only(right: 6),
                                  decoration: BoxDecoration(
                                    color: opt.$2,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: active ? _FbPalette.primaryBlue : Colors.white,
                                      width: active ? 2.5 : 1,
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),

                      // Ô nhập nội dung kiểu Facebook (trực tiếp trên nền trắng, không khung viền)
                      TextField(
                        controller: _contentController,
                        focusNode: _contentFocus,
                        autocorrect: false,
                        minLines: _selectedImages.isEmpty ? 4 : 2,
                        maxLines: null,
                        keyboardType: TextInputType.multiline,
                        enableSuggestions: false,
                        textCapitalization: TextCapitalization.sentences,
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.4,
                          color: _FbPalette.textPrimary,
                          fontWeight: FontWeight.w400,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Bạn đang nghĩ gì về món ăn hôm nay?',
                          hintStyle: TextStyle(
                            fontSize: 17,
                            color: _FbPalette.textSecondary,
                            fontWeight: FontWeight.w400,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                          isDense: true,
                        ),
                      ),

                      // Phần bí quyết nấu ăn tinh gọn (hòa vào giao diện)
                      if (_showTipField) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                          decoration: BoxDecoration(
                            color: _FbPalette.surfaceSubtle,
                            borderRadius: BorderRadius.circular(10),
                            border: const Border(
                              left: BorderSide(color: _FbPalette.primaryBlue, width: 3),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _tipController,
                                  autocorrect: false,
                                  minLines: 1,
                                  maxLines: 3,
                                  enableSuggestions: false,
                                  textCapitalization: TextCapitalization.sentences,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    color: _FbPalette.textPrimary,
                                  ),
                                  decoration: const InputDecoration(
                                    hintText: 'Bí quyết nấu ăn hoặc mẹo nêm nếm...',
                                    hintStyle: TextStyle(
                                      fontSize: 14,
                                      color: _FbPalette.textSecondary,
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    filled: false,
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(vertical: 4),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () {
                                  _tipController.clear();
                                  setState(() => _showTipField = false);
                                },
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: SmartCookSvgIcon(
                                    'close',
                                    size: 16,
                                    color: _FbPalette.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Khu vực xem trước ảnh gốc đã chọn
                      if (_selectedImages.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _FbMediaGrid(
                          imagePaths: _selectedImages.map((f) => f.path).toList(),
                          editable: true,
                          onTapImage: _openPreviewViewer,
                          onRemoveImage: _removeImageAt,
                          onAddMore: _pickFromGallery,
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Thanh công cụ & Nút Đăng bài (luôn nổi phía trên bàn phím)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                decoration: const BoxDecoration(
                  color: _FbPalette.bg,
                  border: Border(top: BorderSide(color: _FbPalette.surfaceSubtle, width: 1)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_errorMessage != null) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: _FbPalette.errorRed.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: _FbPalette.errorRed,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],

                    // Thanh "Thêm vào bài viết"
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: _FbPalette.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _FbPalette.divider, width: 1),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Thêm vào bài viết',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _FbPalette.textPrimary,
                              ),
                            ),
                          ),
                          _ToolbarActionButton(
                            icon: 'image',
                            color: _FbPalette.photoGreen,
                            tooltip: 'Ảnh từ thư viện (chất lượng gốc)',
                            onTap: _submitting ? null : _pickFromGallery,
                          ),
                          const SizedBox(width: 4),
                          _ToolbarActionButton(
                            icon: 'camera',
                            color: _FbPalette.primaryBlue,
                            tooltip: 'Chụp ảnh món ăn',
                            onTap: _submitting ? null : _pickFromCamera,
                          ),
                          const SizedBox(width: 4),
                          _ToolbarActionButton(
                            icon: 'chef-hat',
                            color: _FbPalette.dishAmber,
                            tooltip: 'Gắn tên món ăn',
                            onTap: _submitting ? null : _selectOrEditDish,
                          ),
                          const SizedBox(width: 4),
                          _ToolbarActionButton(
                            icon: 'lightbulb',
                            color: _FbPalette.tipCoral,
                            tooltip: 'Thêm bí quyết nấu ăn',
                            onTap: _submitting
                                ? null
                                : () => setState(() => _showTipField = !_showTipField),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Nút Đăng bài chuẩn Facebook (chỉ rebuild nút khi gõ, giữ nguyên IME composing)
                    ListenableBuilder(
                      listenable: Listenable.merge([_contentController, _tipController]),
                      builder: (_, __) => SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton(
                          onPressed: _canSubmit ? _submit : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _FbPalette.primaryBlue,
                            disabledBackgroundColor: _FbPalette.pillBg,
                            foregroundColor: Colors.white,
                            disabledForegroundColor: _FbPalette.disabledText,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: _submitting
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      _shareAsStory ? 'Đang thêm vào Tin...' : 'Đang đăng...',
                                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                )
                              : Text(
                                  _shareAsStory ? 'Thêm vào Tin' : 'Đăng',
                                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolbarActionButton extends StatelessWidget {
  const _ToolbarActionButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final String icon;
  final Color color;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: SmartCookSvgIcon(icon, size: 22, color: color),
        ),
      ),
    );
  }
}

/// Bố cục lưới ảnh kiểu Facebook cho 1, 2, 3, 4+ ảnh.
class _FbMediaGrid extends StatelessWidget {
  const _FbMediaGrid({
    required this.imagePaths,
    required this.onTapImage,
    this.editable = false,
    this.onRemoveImage,
    this.onAddMore,
    this.fallbackTitle = 'Thành phẩm từ căn bếp',
  });

  final List<String> imagePaths;
  final void Function(int index) onTapImage;
  final bool editable;
  final void Function(int index)? onRemoveImage;
  final VoidCallback? onAddMore;
  final String fallbackTitle;

  Widget _buildTile(int index, {double? height}) {
    final path = imagePaths[index];
    return Stack(
      fit: height == null ? StackFit.expand : StackFit.loose,
      children: [
        GestureDetector(
          onTap: () => onTapImage(index),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SmartCookFoodImage(
              imagePath: path,
              title: fallbackTitle,
              width: double.infinity,
              height: height ?? double.infinity,
              borderRadius: 8,
              fit: BoxFit.cover,
            ),
          ),
        ),
        if (editable && onRemoveImage != null)
          Positioned(
            top: 8,
            right: 8,
            child: InkWell(
              onTap: () => onRemoveImage!(index),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: SmartCookSvgIcon('close', size: 15, color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (imagePaths.isEmpty) return const SizedBox.shrink();

    Widget grid;
    final count = imagePaths.length;

    if (count == 1) {
      grid = ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 340, minHeight: 180),
        child: Stack(
          children: [
            GestureDetector(
              onTap: () => onTapImage(0),
              child: SmartCookFoodImage(
                imagePath: imagePaths[0],
                title: fallbackTitle,
                width: double.infinity,
                height: 240,
                borderRadius: 10,
                fit: BoxFit.cover,
              ),
            ),
            if (editable && onRemoveImage != null)
              Positioned(
                top: 8,
                right: 8,
                child: InkWell(
                  onTap: () => onRemoveImage!(0),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: SmartCookSvgIcon('close', size: 15, color: Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    } else if (count == 2) {
      grid = SizedBox(
        height: 200,
        child: Row(
          children: [
            Expanded(child: _buildTile(0)),
            const SizedBox(width: 4),
            Expanded(child: _buildTile(1)),
          ],
        ),
      );
    } else if (count == 3) {
      grid = SizedBox(
        height: 240,
        child: Row(
          children: [
            Expanded(flex: 3, child: _buildTile(0)),
            const SizedBox(width: 4),
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  Expanded(child: _buildTile(1)),
                  const SizedBox(height: 4),
                  Expanded(child: _buildTile(2)),
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      final extra = count - 4;
      grid = Column(
        children: [
          SizedBox(
            height: 135,
            child: Row(
              children: [
                Expanded(child: _buildTile(0)),
                const SizedBox(width: 4),
                Expanded(child: _buildTile(1)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 135,
            child: Row(
              children: [
                Expanded(child: _buildTile(2)),
                const SizedBox(width: 4),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildTile(3),
                      if (extra > 0)
                        GestureDetector(
                          onTap: () => onTapImage(3),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.52),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Text(
                                '+$extra',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (!editable || onAddMore == null) return grid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        grid,
        const SizedBox(height: 8),
        InkWell(
          onTap: onAddMore,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _FbPalette.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SmartCookSvgIcon('plus', size: 16, color: _FbPalette.primaryBlue),
                SizedBox(width: 6),
                Text(
                  'Thêm ảnh',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _FbPalette.primaryBlue,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Trình xem ảnh gốc toàn màn hình, hỗ trợ phóng to/thu nhỏ và vuốt xem nhiều ảnh.
class _FullScreenImageViewer extends StatefulWidget {
  const _FullScreenImageViewer({
    required this.imagePaths,
    required this.initialIndex,
    this.title,
  });

  final List<String> imagePaths;
  final int initialIndex;
  final String? title;

  @override
  State<_FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<_FullScreenImageViewer> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.imagePaths.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.imagePaths.length,
              onPageChanged: (idx) => setState(() => _currentIndex = idx),
              itemBuilder: (_, idx) {
                final path = widget.imagePaths[idx];
                return Center(
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: SmartCookFoodImage(
                      imagePath: path,
                      title: widget.title ?? 'Ảnh gốc SmartCook',
                      borderRadius: 0,
                      fit: BoxFit.contain,
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  if (widget.title != null)
                    Expanded(
                      child: Text(
                        widget.title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  if (widget.imagePaths.length > 1)
                    Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '${_currentIndex + 1}/${widget.imagePaths.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: SmartCookSvgIcon('close', size: 18, color: Colors.white),
                      ),
                    ),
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

class _PostCard extends StatelessWidget {
  const _PostCard({
    super.key,
    required this.post,
    required this.onAuthorTap,
    required this.onImageTap,
    required this.onReact,
    required this.onComment,
    required this.onBookmark,
    required this.onFollow,
    this.onTogglePrivacy,
    this.onEdit,
    this.onDelete,
    this.onHide,
    this.onReport,
    this.onBlockAuthor,
    this.onVote,
    required this.onCookedThis,
    required this.onCopyShare,
  });

  final CommunityPost post;
  final VoidCallback onAuthorTap;
  final void Function(int index) onImageTap;
  final ValueChanged<String?> onReact;
  final VoidCallback onComment;
  final VoidCallback onBookmark;
  final VoidCallback onFollow;
  final VoidCallback? onTogglePrivacy;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onHide;
  final VoidCallback? onReport;
  final VoidCallback? onBlockAuthor;
  final VoidCallback? onVote;
  final VoidCallback onCookedThis;
  final VoidCallback onCopyShare;

  String _formatPostTime(DateTime? dt) {
    if (dt == null) return 'Vừa chia sẻ';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
    if (diff.inDays < 1) return '${diff.inHours} giờ trước';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    return SmartCookCard(
      padding: const EdgeInsets.all(16),
      borderRadius: SmartCookRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: onAuthorTap,
                child: SmartCookAvatar(
                  name: post.author,
                  imagePath: post.authorAvatarUrl,
                  size: 40,
                  radius: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: GestureDetector(
                  onTap: onAuthorTap,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.label.copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 5,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(_formatPostTime(post.createdAt), style: t.caption),
                          SmartCookSvgIcon(
                            post.isPrivate ? 'lock' : 'globe',
                            size: 12,
                            color: c.textSecondary,
                          ),
                          Text(post.privacy, style: t.caption),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (!post.isOwner) ...[
                InkWell(
                  onTap: onFollow,
                  borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                  child: ScTag(
                    post.followingAuthor ? 'Đang theo dõi' : 'Theo dõi',
                    color: post.followingAuthor ? c.primary : c.primarySoft,
                    textColor: post.followingAuthor ? c.buttonPrimaryFg : c.primaryDeep,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              IconButton(
                onPressed: onBookmark,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                icon: SmartCookSvgIcon(
                  'bookmark',
                  selected: post.bookmarked,
                  size: 19,
                  color: c.textSecondary,
                  selectedColor: c.primary,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Tùy chọn bài viết',
                icon: SmartCookSvgIcon('more', size: 18, color: c.textSecondary),
                onSelected: (v) {
                  if (v == 'edit') onEdit?.call();
                  if (v == 'privacy') onTogglePrivacy?.call();
                  if (v == 'delete') onDelete?.call();
                  if (v == 'hide') onHide?.call();
                  if (v == 'report') onReport?.call();
                  if (v == 'block') onBlockAuthor?.call();
                },
                itemBuilder: (_) => [
                  if (post.isOwner && onEdit != null)
                    const PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa bài viết')),
                  if (post.isOwner && onTogglePrivacy != null)
                    PopupMenuItem(
                      value: 'privacy',
                      child: Text(post.isPrivate ? 'Chuyển sang Công khai' : 'Chuyển sang Chỉ mình tôi'),
                    ),
                  if (onHide != null)
                    const PopupMenuItem(value: 'hide', child: Text('Ẩn bài viết này')),
                  if (!post.isOwner && onReport != null)
                    const PopupMenuItem(value: 'report', child: Text('Báo cáo bài viết')),
                  if (!post.isOwner && onBlockAuthor != null)
                    const PopupMenuItem(value: 'block', child: Text('Chặn người dùng này')),
                  if (post.isOwner && onDelete != null)
                    const PopupMenuItem(value: 'delete', child: Text('Xóa bài viết')),
                ],
              ),
            ],
          ),
          if (EngagementApi.metaForPost(post.id).postType != 'post') ...[
            const SizedBox(height: 8),
            ScTag(
              EngagementApi.metaForPost(post.id).postTypeLabel,
              color: c.accent.withValues(alpha: 0.16),
              textColor: c.accent,
            ),
          ],
          if (EngagementApi.metaForPost(post.id).videoUrl != null &&
              EngagementApi.metaForPost(post.id).videoUrl!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: c.surfaceSecondary,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.divider),
              ),
              child: Row(
                children: [
                  SmartCookSvgIcon('play', size: 16, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Video nấu ăn: ${EngagementApi.metaForPost(post.id).videoUrl}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(color: c.primary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (post.dishName != null && post.dishName!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SmartCookSvgIcon('chef-hat', size: 13, color: c.primaryDeep),
                  const SizedBox(width: 5),
                  Text(
                    post.dishName!,
                    style: t.caption.copyWith(
                      color: c.primaryDeep,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(post.text, style: t.bodyMedium),
          if (post.hasImages) ...[
            const SizedBox(height: 12),
            _FbMediaGrid(
              imagePaths: post.imageUrls,
              fallbackTitle: post.dishName ?? 'Thành phẩm từ căn bếp',
              onTapImage: onImageTap,
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              ReactionSummaryRow(post: post),
              const Spacer(),
              Text(
                '${post.comments} bình luận${EngagementApi.metaForPost(post.id).shares > 0 ? ' • ${EngagementApi.metaForPost(post.id).shares} chia sẻ' : ''}',
                style: t.caption,
              ),
            ],
          ),
          Divider(height: 20, color: c.divider),
          Row(
            children: [
              Expanded(
                child: PostReactionControl(
                  post: post,
                  onSelectReaction: onReact,
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: onComment,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SmartCookSvgIcon('comment', size: 18, color: c.textSecondary),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Bình luận',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: onCopyShare,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SmartCookSvgIcon('share', size: 18, color: c.textSecondary),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Chia sẻ',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SmartCookButton(
                  label: 'Mình đã nấu món này',
                  icon: 'chef-hat',
                  secondary: true,
                  height: 40,
                  onPressed: onCookedThis,
                ),
              ),
              if (onVote != null) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onVote,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    side: BorderSide(
                      color: EngagementApi.metaForPost(post.id).voted ? c.accent : c.divider,
                    ),
                    backgroundColor: EngagementApi.metaForPost(post.id).voted
                        ? c.accent.withValues(alpha: 0.14)
                        : null,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SmartCookRadius.md)),
                  ),
                  icon: SmartCookSvgIcon(
                    'star',
                    size: 16,
                    color: EngagementApi.metaForPost(post.id).voted ? c.accent : c.textSecondary,
                  ),
                  label: Text(
                    'Bình chọn (${EngagementApi.metaForPost(post.id).voteCount})',
                    style: t.caption.copyWith(
                      color: EngagementApi.metaForPost(post.id).voted ? c.accent : c.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Dải Tin (Story 24h) nằm phía trên bảng tin Cộng đồng.
class _StoryStrip extends StatelessWidget {
  const _StoryStrip({
    required this.state,
    required this.stories,
    required this.onCreateStory,
    required this.onTapStory,
  });

  final AppState state;
  final List<StoryItem> stories;
  final VoidCallback onCreateStory;
  final void Function(int index) onTapStory;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    return SizedBox(
      height: 106,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        itemCount: stories.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, idx) {
          if (idx == 0) {
            return GestureDetector(
              onTap: onCreateStory,
              child: SizedBox(
                width: 72,
                child: Column(
                  children: [
                    Stack(
                      children: [
                        SmartCookAvatar(
                          name: state.displayName,
                          imagePath: state.myProfile?.avatarUrl,
                          size: 64,
                          radius: 24,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: c.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.surface, width: 2),
                            ),
                            child: Center(
                              child: SmartCookSvgIcon('plus', size: 13, color: c.buttonPrimaryFg),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Thêm vào Tin',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            );
          }

          final s = stories[idx - 1];
          final ringColor = s.viewedByMe ? c.divider : c.primary;
          return GestureDetector(
            onTap: () => onTapStory(idx - 1),
            child: SizedBox(
              width: 72,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: ringColor, width: 2.3),
                    ),
                    child: SmartCookAvatar(
                      name: s.authorName,
                      imagePath: s.thumbnailUrl ?? s.imageUrl ?? s.authorAvatarUrl,
                      size: 59,
                      radius: 22,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.isOwner ? 'Tin của bạn' : s.authorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(
                      fontWeight: s.viewedByMe ? FontWeight.w500 : FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Chân trang bảng tin cộng đồng hiển thị trạng thái phân trang & thử lại khi lỗi.
class _FeedFooter extends StatelessWidget {
  const _FeedFooter({
    required this.loadingMore,
    required this.hasMore,
    required this.error,
    required this.onRetry,
    required this.onDiscoverTap,
  });

  final bool loadingMore;
  final bool hasMore;
  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onDiscoverTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    if (loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (error != null) {
      return SmartCookCard(
        padding: const EdgeInsets.all(14),
        borderRadius: SmartCookRadius.md,
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Không tải thêm được bài viết: $error',
                style: t.bodySmall.copyWith(color: c.error),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(onPressed: onRetry, child: const Text('Thử lại')),
          ],
        ),
      );
    }

    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Text(
              'Bạn đã xem hết bài viết mới nhất trên bảng tin.',
              style: t.caption,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: onDiscoverTap,
              icon: SmartCookSvgIcon('community', size: 16, color: c.primary),
              label: const Text('Khám phá thêm đầu bếp SmartCook'),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _HubShortcutChip extends StatelessWidget {
  const _HubShortcutChip({required this.icon, required this.label, required this.onTap});
  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SmartCookRadius.pill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(SmartCookRadius.pill),
          border: Border.all(color: c.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartCookSvgIcon(icon, size: 15, color: c.primary),
            const SizedBox(width: 6),
            Text(label, style: t.caption.copyWith(color: c.textPrimary, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _FeedFilterChip extends StatelessWidget {
  const _FeedFilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: c.primary,
        backgroundColor: c.surface,
        side: BorderSide(color: selected ? c.primary : c.divider),
        labelStyle: t.caption.copyWith(
          color: selected ? c.buttonPrimaryFg : c.textSecondary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
