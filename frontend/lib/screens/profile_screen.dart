import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../services/engagement_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/sc_icon.dart';
import 'create_recipe_sheet.dart';
import 'health_profile_screen.dart';
import 'settings_screen.dart';
import 'story_screens.dart';
import 'user_discovery_screen.dart';
import 'user_profile_screen.dart';

/// Trang cá nhân riêng của người dùng hiện tại (tách biệt hoàn toàn với Cài đặt).
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<CommunityPost> _serverMyPosts = [];
  List<Recipe> _serverMyRecipes = [];
  bool _postsLoaded = false;
  bool _recipesLoaded = false;
  bool _hasMorePosts = false;
  bool _loadingMore = false;
  int _page = 0;
  String _privacyFilter = 'all';
  String _recipePrivacyFilter = 'all';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    widget.state.addListener(_onStateChanged);
    _loadOwnData();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadOwnData() async {
    final s = widget.state;
    if (!s.api.isConfigured) {
      await s.refreshStories();
      return;
    }
    try {
      final profile = await s.refreshMyProfile();
      await s.refreshStories();
      final pageRes = await s.api.getUserPostsPage(
        profile.id,
        page: 0,
        size: 10,
        privacy: _privacyFilter,
      );
      final rawRecipes = await s.api.getUserRecipes(
        profile.id,
        privacy: _recipePrivacyFilter,
      );
      if (!mounted) return;
      final raw = pageRes['posts'] as List<dynamic>? ?? [];
      setState(() {
        _serverMyPosts = raw
            .map((e) => EngagementApi.parsePost(e as Map<String, dynamic>, baseUrl: s.api.baseUrl))
            .toList();
        _serverMyRecipes = rawRecipes
            .map((e) => Recipe.fromJson(e as Map<String, dynamic>, baseUrl: s.api.baseUrl))
            .toList();
        _postsLoaded = true;
        _recipesLoaded = true;
        _page = (pageRes['page'] as num?)?.toInt() ?? 0;
        _hasMorePosts = pageRes['hasMore'] == true;
      });
    } catch (_) {}
  }

  Future<void> _loadMoreOwnPosts() async {
    final s = widget.state;
    final myId = s.myProfile?.id ?? s.currentUserId;
    if (_loadingMore || !_hasMorePosts || !s.api.isConfigured || myId == null) return;
    setState(() => _loadingMore = true);
    try {
      final next = _page + 1;
      final res = await s.api.getUserPostsPage(
        myId,
        page: next,
        size: 10,
        privacy: _privacyFilter,
      );
      if (!mounted) return;
      final incoming = (res['posts'] as List<dynamic>? ?? [])
          .map((e) => EngagementApi.parsePost(e as Map<String, dynamic>, baseUrl: s.api.baseUrl))
          .toList();
      final seen = _serverMyPosts.map((e) => e.id).toSet();
      for (final p in incoming) {
        if (seen.add(p.id)) _serverMyPosts.add(p);
      }
      setState(() {
        _page = (res['page'] as num?)?.toInt() ?? next;
        _hasMorePosts = res['hasMore'] == true;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  List<CommunityPost> _effectiveMyPosts() {
    final s = widget.state;
    if (s.api.isConfigured && _postsLoaded) {
      return _serverMyPosts;
    }
    return s.posts
        .where((p) => p.isOwner || p.authorId == s.currentUserId || p.author == s.displayName)
        .toList();
  }

  List<StoryItem> _effectiveMyStories() {
    final s = widget.state;
    final myId = s.myProfile?.id ?? s.currentUserId;
    return s.activeStories
        .where((st) => st.isOwner || st.authorId == myId || st.authorName == s.displayName)
        .toList();
  }

  List<Recipe> _effectiveMyRecipes() {
    final s = widget.state;
    if (s.api.isConfigured && _recipesLoaded) {
      return _serverMyRecipes;
    }
    final myId = s.myProfile?.id ?? s.currentUserId;
    return s.recipes
        .where((r) => r.isOwner || (myId != null && r.authorId == myId))
        .toList();
  }

  Future<void> _openCreateRecipe() async {
    final created = await SmartCookBottomSheet.show<Recipe>(
      context: context,
      builder: (_) => CreateRecipeSheet(state: widget.state),
    );
    if (created != null && mounted) {
      if (!widget.state.api.isConfigured) {
        setState(() {});
      } else {
        await _loadOwnData();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã đăng công thức thành công!')),
      );
    }
  }

  Future<void> _deleteRecipe(Recipe recipe) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa công thức?'),
        content: Text('Công thức "${recipe.name}" sẽ bị xóa khỏi trang cá nhân.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Xóa', style: TextStyle(color: ctx.scColors.error)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      try {
        await widget.state.deleteUserRecipe(recipe.id);
        _serverMyRecipes.removeWhere((r) => r.id == recipe.id);
        setState(() {});
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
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
      await _loadOwnData();
    }
  }

  void _navigateToEditProfile() {
    // Điều hướng chuẩn luồng: Trang cá nhân → Cài đặt → Thông tin cá nhân
    Navigator.push(
      context,
      smartCookPageRoute(context, SettingsScreen(state: widget.state)),
    ).then((_) => _loadOwnData());
    Navigator.push(
      context,
      smartCookPageRoute(context, PersonalInfoEditScreen(state: widget.state)),
    ).then((_) => _loadOwnData());
  }

  Future<void> _editPost(CommunityPost post) async {
    final result = await showDialog<({String text, String privacy})>(
      context: context,
      builder: (_) => _EditPostDialog(
        initialText: post.text,
        initialPrivacy: post.isPrivate ? 'Chỉ mình tôi' : 'Công khai',
      ),
    );

    if (result != null && mounted) {
      try {
        await widget.state.updatePost(
          post,
          text: result.text,
          privacy: result.privacy,
        );
        if (!mounted) return;
        await _loadOwnData();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã cập nhật bài viết (${result.privacy}).')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _deletePost(CommunityPost post) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa bài viết?'),
        content: const Text('Bài viết sẽ bị xóa vĩnh viễn khỏi trang cá nhân và cộng đồng.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Xóa', style: TextStyle(color: ctx.scColors.error)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      try {
        await widget.state.deletePost(post);
        _serverMyPosts.removeWhere((p) => p.id == post.id);
        setState(() {});
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final profile = widget.state.effectiveMyProfile;
    final slug = (profile.username != null && profile.username!.isNotEmpty)
        ? profile.username!
        : profile.id;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Trang cá nhân',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.h1.copyWith(fontSize: 22),
                  ),
                ),
                IconButton(
                  tooltip: 'Khám phá mọi người',
                  onPressed: () => Navigator.push(
                    context,
                    smartCookPageRoute(context, UserDiscoveryScreen(state: widget.state)),
                  ),
                  icon: SmartCookSvgIcon('community', size: 22, color: c.textPrimary),
                ),
                IconButton(
                  tooltip: 'Cài đặt',
                  onPressed: () => Navigator.push(
                    context,
                    smartCookPageRoute(context, SettingsScreen(state: widget.state)),
                  ).then((_) => _loadOwnData()),
                  icon: SmartCookSvgIcon('settings', size: 22, color: c.textPrimary),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: c.primary,
              onRefresh: _loadOwnData,
              child: SocialProfileLayout(
                state: widget.state,
                profile: profile,
                isOwnProfile: true,
                tabController: _tabController,
                posts: _effectiveMyPosts(),
                recipes: _effectiveMyRecipes(),
                stories: _effectiveMyStories(),
                privacyFilter: _privacyFilter,
                recipePrivacyFilter: _recipePrivacyFilter,
                hasMorePosts: _hasMorePosts,
                loadingMorePosts: _loadingMore,
                onPrivacyFilterChanged: (val) {
                  setState(() => _privacyFilter = val);
                  _loadOwnData();
                },
                onRecipePrivacyFilterChanged: (val) {
                  setState(() => _recipePrivacyFilter = val);
                  _loadOwnData();
                },
                onLoadMorePosts: _loadMoreOwnPosts,
                onEditProfileTap: _navigateToEditProfile,
                onHealthProfileTap: () => Navigator.push(
                  context,
                  smartCookPageRoute(context, HealthProfileScreen(state: widget.state)),
                ).then((_) => _loadOwnData()),
                onAddStoryTap: _openCreateStory,
                onAddRecipeTap: _openCreateRecipe,
                onDeleteRecipeTap: _deleteRecipe,
                onShareTap: () {
                  Clipboard.setData(ClipboardData(text: 'https://smartcook.vn/u/$slug'));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Đã sao chép liên kết trang cá nhân.')),
                  );
                },
                onRefreshNeeded: _loadOwnData,
                onEditPostTap: _editPost,
                onDeletePostTap: _deletePost,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hộp thoại chỉnh sửa bài viết riêng tư với lifecycle controller an toàn.
class _EditPostDialog extends StatefulWidget {
  const _EditPostDialog({
    required this.initialText,
    required this.initialPrivacy,
  });

  final String initialText;
  final String initialPrivacy;

  @override
  State<_EditPostDialog> createState() => _EditPostDialogState();
}

class _EditPostDialogState extends State<_EditPostDialog> {
  late final TextEditingController _ctrl;
  late String _privacy;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialText);
    _privacy = widget.initialPrivacy;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Chỉnh sửa bài viết'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SmartCookTextField(
              controller: _ctrl,
              label: 'Nội dung bài viết',
              minLines: 2,
              maxLines: 5,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _privacy,
              decoration: const InputDecoration(labelText: 'Quyền riêng tư'),
              items: const [
                DropdownMenuItem(value: 'Công khai', child: Text('Công khai')),
                DropdownMenuItem(value: 'Chỉ mình tôi', child: Text('Chỉ mình tôi')),
              ],
              onChanged: (v) {
                if (v != null && mounted) {
                  setState(() => _privacy = v);
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(
            context,
            (text: _ctrl.text.trim(), privacy: _privacy),
          ),
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
