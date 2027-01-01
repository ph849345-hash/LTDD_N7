import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../services/engagement_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/liquid_glass.dart';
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

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final TabController _tabController;
  List<CommunityPost> _serverMyPosts = [];
  List<Recipe> _serverMyRecipes = [];
  bool _postsLoaded = false;
  bool _recipesLoaded = false;
  bool _hasMorePosts = false;
  bool _loadingMore = false;
  bool _refreshing = false;
  int _page = 0;
  int _lastSelectedTab = 0;
  String _lastFeedHeadKey = '';
  String _privacyFilter = 'all';
  String _recipePrivacyFilter = 'all';
  FeedRefreshStatus _refreshStatus = FeedRefreshStatus.idle;
  String? _refreshStatusMessage;
  Timer? _refreshStatusTimer;
  int _sig = 0;

  @override
  bool get wantKeepAlive => true;

  String _feedHeadFingerprint(AppState s) {
    final headIds = s.posts.take(5).map((p) => p.id).join(',');
    return '${s.posts.length}:$headIds';
  }

  int _computeSignature() {
    final s = widget.state;
    final prof = s.effectiveMyProfile;
    return Object.hash(
      s.displayName,
      s.selectedTab,
      prof.id,
      prof.fullName,
      prof.avatarUrl,
      prof.bio,
      s.userExp,
      s.streakDays,
      s.isVip,
      s.posts.length,
      s.posts.isNotEmpty ? s.posts.first.id : '',
      s.savedPosts.length,
      s.savedRecipes.length,
      s.activeStories.length,
      s.seasonalTheme.key,
    );
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _lastSelectedTab = widget.state.selectedTab;
    _lastFeedHeadKey = _feedHeadFingerprint(widget.state);
    _sig = _computeSignature();
    widget.state.addListener(_onStateChanged);
    _loadOwnData();
  }

  void _onStateChanged() {
    if (!mounted) return;
    final s = widget.state;
    final enteredProfileTab = s.selectedTab == 4 && _lastSelectedTab != 4;
    _lastSelectedTab = s.selectedTab;

    final nextHead = _feedHeadFingerprint(s);
    final feedChanged = nextHead != _lastFeedHeadKey;
    _lastFeedHeadKey = nextHead;

    if (enteredProfileTab || (feedChanged && s.api.isConfigured && s.isLoggedIn)) {
      unawaited(_loadOwnData());
    }

    final next = _computeSignature();
    if (next != _sig) {
      _sig = next;
      setState(() {});
    }
  }

  @override
  void dispose() {
    _refreshStatusTimer?.cancel();
    widget.state.removeListener(_onStateChanged);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handlePullToRefresh() async {
    _refreshStatusTimer?.cancel();
    if (mounted) {
      setState(() {
        _refreshStatus = FeedRefreshStatus.refreshing;
        _refreshStatusMessage = 'Đang làm mới trang cá nhân...';
      });
    }
    final ok = await _loadOwnData(forceFeedSync: true);
    if (!mounted) return;
    final visibleCount = _effectiveMyPosts().length;
    setState(() {
      _refreshStatus = ok ? FeedRefreshStatus.updated : FeedRefreshStatus.error;
      _refreshStatusMessage = ok
          ? 'Đã làm mới trang cá nhân ($visibleCount bài viết)'
          : 'Không thể kết nối máy chủ, chạm để thử lại.';
    });
    if (ok) {
      _refreshStatusTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _refreshStatus = FeedRefreshStatus.idle;
            _refreshStatusMessage = null;
          });
        }
      });
    }
  }

  Future<bool> _loadOwnData({bool forceFeedSync = false}) async {
    if (_refreshing) return true;
    final s = widget.state;
    if (!s.api.isConfigured) {
      await s.refreshStories();
      if (mounted) setState(() {});
      return true;
    }
    _refreshing = true;
    try {
      final knownId = s.myProfile?.id ?? s.currentUserId;
      late final Map<String, dynamic> pageRes;
      late final List<dynamic> rawRecipes;
      if (knownId != null && knownId.isNotEmpty) {
        final results = await Future.wait<dynamic>([
          s.refreshMyProfile(),
          s.refreshStories(),
          s.api.getUserPostsPage(
            knownId,
            page: 0,
            size: 10,
            privacy: _privacyFilter,
          ),
          s.api.getUserRecipes(
            knownId,
            privacy: _recipePrivacyFilter,
          ),
          if (forceFeedSync) s.refreshFeed(),
        ]);
        pageRes = results[2] as Map<String, dynamic>;
        rawRecipes = results[3] as List<dynamic>;
      } else {
        final profile = await s.refreshMyProfile();
        final results = await Future.wait<dynamic>([
          s.refreshStories(),
          s.api.getUserPostsPage(
            profile.id,
            page: 0,
            size: 10,
            privacy: _privacyFilter,
          ),
          s.api.getUserRecipes(
            profile.id,
            privacy: _recipePrivacyFilter,
          ),
          if (forceFeedSync) s.refreshFeed(),
        ]);
        pageRes = results[1] as Map<String, dynamic>;
        rawRecipes = results[2] as List<dynamic>;
      }
      if (!mounted) return true;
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
      return true;
    } catch (_) {
      return false;
    } finally {
      _refreshing = false;
    }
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
    final myId = s.myProfile?.id ?? s.currentUserId;
    bool isMineDemoOrOffline(CommunityPost p) =>
        p.isOwner ||
        (myId != null && myId.isNotEmpty && p.authorId == myId) ||
        (s.displayName.isNotEmpty && p.author == s.displayName);

    if (!s.api.isConfigured || !_postsLoaded) {
      return s.posts.where(isMineDemoOrOffline).toList();
    }

    bool isMineLive(CommunityPost p) =>
        !p.authorIsDemo &&
        !p.isDemo &&
        p.authorId != 'demo-user-me' &&
        (p.isOwner ||
            (myId != null && myId.isNotEmpty && p.authorId == myId) ||
            (s.displayName.isNotEmpty && p.author == s.displayName));

    final liveOwnerPosts = s.posts.where(isMineLive).toList();
    final merged = <CommunityPost>[..._serverMyPosts];
    final seenIds = merged.map((e) => e.id).toSet();
    for (final live in liveOwnerPosts.reversed) {
      if (!seenIds.contains(live.id)) {
        final matchesFilter = _privacyFilter == 'all' ||
            (_privacyFilter == 'public' && !live.isPrivate) ||
            (_privacyFilter == 'private' && live.isPrivate);
        if (matchesFilter) {
          merged.insert(0, live);
          seenIds.add(live.id);
        }
      }
    }
    return merged;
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
    final confirm = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'trash',
      title: 'Xóa công thức?',
      content: Text('Công thức "${recipe.name}" sẽ bị xóa khỏi trang cá nhân.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text('Xóa', style: TextStyle(color: context.scColors.error)),
        ),
      ],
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
    final c = context.scColors;
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: c.isDark ? 0.64 : 0.46),
      builder: (_) => StoryCreatorSheet(state: widget.state),
    );
    if (created == true && mounted) {
      await _loadOwnData();
    }
  }

  void _navigateToEditProfile() {
    Navigator.push(
      context,
      smartCookPageRoute(context, PersonalInfoEditScreen(state: widget.state)),
    ).then((_) => _loadOwnData());
  }

  Future<void> _editPost(CommunityPost post) async {
    final c = context.scColors;
    final result = await showDialog<({String text, String privacy})>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: c.isDark ? 0.66 : 0.46),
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
    final confirm = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'trash',
      title: 'Xóa bài viết?',
      content: const Text('Bài viết sẽ bị xóa vĩnh viễn khỏi trang cá nhân và cộng đồng.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text('Xóa', style: TextStyle(color: context.scColors.error)),
        ),
      ],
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
    super.build(context);
    final c = context.scColors;
    final t = context.scText;
    final profile = widget.state.effectiveMyProfile;
    final slug = (profile.username != null && profile.username!.isNotEmpty)
        ? profile.username!
        : profile.id;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
            child: LiquidGlassBox(
              level: LiquidGlassLevel.standard,
              borderRadius: BorderRadius.circular(20),
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Trang cá nhân',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.h1.copyWith(fontSize: 21.5),
                        ),
                        Text(
                          'Kéo xuống để làm mới',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.caption.copyWith(fontSize: 11, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: 'Khám phá mọi người',
                    child: LiquidGlassBox(
                      level: LiquidGlassLevel.floating,
                      width: 40,
                      height: 40,
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(context, UserDiscoveryScreen(state: widget.state)),
                      ),
                      child: Center(
                        child: SmartCookSvgIcon('community', size: 20, color: c.textPrimary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Cài đặt',
                    child: LiquidGlassBox(
                      level: LiquidGlassLevel.floating,
                      width: 40,
                      height: 40,
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(context, SettingsScreen(state: widget.state)),
                      ).then((_) => _loadOwnData()),
                      child: Center(
                        child: SmartCookSvgIcon('settings', size: 20, color: c.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_refreshStatus != FeedRefreshStatus.idle && _refreshStatusMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 4),
              child: Container(
                key: const ValueKey('profile-refresh-banner'),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: _refreshStatus == FeedRefreshStatus.error
                      ? c.error.withValues(alpha: c.isDark ? 0.18 : 0.10)
                      : (_refreshStatus == FeedRefreshStatus.updated ? c.primarySoft : c.surfaceSecondary),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (_refreshStatus == FeedRefreshStatus.error ? c.error : c.primary)
                        .withValues(alpha: 0.28),
                  ),
                ),
                child: Row(
                  children: [
                    if (_refreshStatus == FeedRefreshStatus.refreshing)
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: c.primary),
                      )
                    else
                      SmartCookSvgIcon(
                        _refreshStatus == FeedRefreshStatus.error ? 'alert' : 'check',
                        size: 15,
                        color: _refreshStatus == FeedRefreshStatus.error ? c.error : c.primaryDeep,
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _refreshStatusMessage!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(
                          color: _refreshStatus == FeedRefreshStatus.error ? c.error : c.primaryDeep,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_refreshStatus == FeedRefreshStatus.error)
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                        ),
                        onPressed: _handlePullToRefresh,
                        child: const Text('Thử lại'),
                      ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              key: const ValueKey('profile-refresh-indicator'),
              color: c.primary,
              backgroundColor: c.surface,
              notificationPredicate: (n) => n.metrics.axis == Axis.vertical && n.depth == 0,
              onRefresh: _handlePullToRefresh,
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
                onRefreshNeeded: _handlePullToRefresh,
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
    final t = context.scText;
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Chỉnh sửa bài viết', style: t.h2),
        const SizedBox(height: 12),
        Flexible(
          child: SingleChildScrollView(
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
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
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
        ),
      ],
    );

    if (!context.scGlass.enabled) {
      return AlertDialog(content: body);
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.sizeOf(context).height * 0.80,
        ),
        child: LiquidGlassBox(
          level: LiquidGlassLevel.modal,
          borderRadius: BorderRadius.circular(26),
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
          child: body,
        ),
      ),
    );
  }
}
