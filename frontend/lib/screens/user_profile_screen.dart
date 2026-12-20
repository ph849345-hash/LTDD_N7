import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';
import '../core/zodiac_data.dart';
import '../models/app_models.dart';
import '../services/engagement_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/post_comments_sheet.dart';
import '../widgets/reaction_bar.dart';
import '../widgets/sc_icon.dart';
import '../widgets/theme_artwork.dart';
import 'follow_list_screen.dart';
import 'recipe_screen.dart';
import 'story_screens.dart';
import 'zodiac_explorer_screen.dart';

/// Trang cá nhân của người dùng khác: chỉ hiển thị thông tin, bài viết và Tin được phép công khai.
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({
    super.key,
    required this.state,
    required this.userId,
    this.initialName,
    this.initialAvatarUrl,
  });

  final AppState state;
  final String userId;
  final String? initialName;
  final String? initialAvatarUrl;

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  UserProfile? _profile;
  List<CommunityPost> _posts = [];
  List<Recipe> _recipes = [];
  List<StoryItem> _stories = [];
  bool _loading = true;
  bool _followBusy = false;
  bool _loadingMorePosts = false;
  bool _hasMorePosts = false;
  int _postPage = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (widget.state.api.isConfigured) {
        final profMap = await widget.state.api.getUserProfile(widget.userId);
        final postsPage = await widget.state.api.getUserPostsPage(
          widget.userId,
          page: 0,
          size: 10,
          privacy: 'public',
        );
        final recipesRaw = await widget.state.api.getUserRecipes(
          widget.userId,
          privacy: 'public',
        );
        final storiesRaw = await widget.state.api.getUserStories(widget.userId);

        if (!mounted) return;
        _profile = UserProfile.fromJson(profMap, baseUrl: widget.state.api.baseUrl);
        final rawPosts = postsPage['posts'] as List<dynamic>? ?? [];
        _posts = rawPosts
            .map((e) => EngagementApi.parsePost(e as Map<String, dynamic>, baseUrl: widget.state.api.baseUrl))
            .where((p) => !p.isPrivate)
            .toList();
        _recipes = recipesRaw
            .map((e) => Recipe.fromJson(e as Map<String, dynamic>, baseUrl: widget.state.api.baseUrl))
            .where((r) => !r.isPrivate)
            .toList();
        _postPage = (postsPage['page'] as num?)?.toInt() ?? 0;
        _hasMorePosts = postsPage['hasMore'] == true;
        _stories = storiesRaw
            .map((e) => StoryItem.fromJson(e as Map<String, dynamic>, baseUrl: widget.state.api.baseUrl))
            .where((s) => !s.isExpired && !s.isPrivate)
            .toList();
      } else {
        _profile = UserProfile(
          id: widget.userId,
          fullName: widget.initialName ?? 'Đầu bếp SmartCook',
          avatarUrl: widget.initialAvatarUrl,
          bio: 'Thành viên cộng đồng SmartCook.',
          postsCount: widget.state.posts
              .where((p) => !p.isPrivate && (p.authorId == widget.userId || p.author == widget.initialName))
              .length,
          recipesCount: widget.state.recipes
              .where((r) => !r.isPrivate && r.authorId == widget.userId)
              .length,
        );
        _posts = widget.state.posts
            .where((p) => !p.isPrivate && (p.authorId == widget.userId || p.author == widget.initialName))
            .toList();
        _recipes = widget.state.recipes
            .where((r) => !r.isPrivate && r.authorId == widget.userId)
            .toList();
        _stories = widget.state.activeStories
            .where((s) => !s.isPrivate && s.authorId == widget.userId)
            .toList();
      }
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMorePosts() async {
    if (_loadingMorePosts || !_hasMorePosts || !widget.state.api.isConfigured) return;
    setState(() => _loadingMorePosts = true);
    try {
      final nextPage = _postPage + 1;
      final res = await widget.state.api.getUserPostsPage(
        widget.userId,
        page: nextPage,
        size: 10,
        privacy: 'public',
      );
      if (!mounted) return;
      final incoming = (res['posts'] as List<dynamic>? ?? [])
          .map((e) => EngagementApi.parsePost(e as Map<String, dynamic>, baseUrl: widget.state.api.baseUrl))
          .where((p) => !p.isPrivate)
          .toList();
      final seen = _posts.map((e) => e.id).toSet();
      for (final item in incoming) {
        if (seen.add(item.id)) _posts.add(item);
      }
      _postPage = (res['page'] as num?)?.toInt() ?? nextPage;
      _hasMorePosts = res['hasMore'] == true;
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingMorePosts = false);
    }
  }

  Future<void> _toggleFollow() async {
    final p = _profile;
    if (p == null || _followBusy) return;
    setState(() => _followBusy = true);
    try {
      final res = await widget.state.toggleFollowUser(p.id, currentlyFollowing: p.isFollowing);
      if (!mounted) return;
      setState(() {
        p.isFollowing = res['isFollowing'] == true;
        p.isFollowedBy = res['isFollowedBy'] == true;
        p.isMutualFollow = res['isMutualFollow'] == true;
        if (res['followersCount'] is num) {
          p.followersCount = (res['followersCount'] as num).toInt();
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  void _shareProfile(UserProfile p) {
    final slug = (p.username != null && p.username!.isNotEmpty) ? p.username! : p.id;
    Clipboard.setData(ClipboardData(text: 'https://smartcook.vn/u/$slug'));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã sao chép liên kết trang cá nhân.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final profile = _profile;

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: Text(
          profile?.fullName ?? widget.initialName ?? 'Trang cá nhân',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (profile != null)
            IconButton(
              tooltip: 'Chia sẻ trang cá nhân',
              onPressed: () => _shareProfile(profile),
              icon: const SmartCookSvgIcon('share', size: 20),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && profile == null
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: SmartCookEmptyState(
                      title: 'Không tải được hồ sơ',
                      description: _error!,
                      icon: 'user',
                      actionLabel: 'Thử lại',
                      onAction: _loadAll,
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: c.primary,
                  onRefresh: _loadAll,
                  child: SocialProfileLayout(
                    state: widget.state,
                    profile: profile!,
                    isOwnProfile: false,
                    tabController: _tabController,
                    posts: _posts,
                    recipes: _recipes,
                    stories: _stories,
                    followBusy: _followBusy,
                    hasMorePosts: _hasMorePosts,
                    loadingMorePosts: _loadingMorePosts,
                    onLoadMorePosts: _loadMorePosts,
                    onFollowTap: _toggleFollow,
                    onShareTap: () => _shareProfile(profile),
                    onRefreshNeeded: _loadAll,
                  ),
                ),
    );
  }
}

/// Bố cục dùng chung cho Trang cá nhân của tôi và Trang cá nhân người khác.
class SocialProfileLayout extends StatelessWidget {
  const SocialProfileLayout({
    super.key,
    required this.state,
    required this.profile,
    required this.isOwnProfile,
    required this.tabController,
    required this.posts,
    required this.stories,
    this.recipes = const [],
    this.followBusy = false,
    this.hasMorePosts = false,
    this.loadingMorePosts = false,
    this.privacyFilter = 'all',
    this.recipePrivacyFilter = 'all',
    this.onPrivacyFilterChanged,
    this.onRecipePrivacyFilterChanged,
    this.onLoadMorePosts,
    this.onEditProfileTap,
    this.onHealthProfileTap,
    this.onFollowTap,
    this.onShareTap,
    this.onAddStoryTap,
    this.onAddRecipeTap,
    this.onRefreshNeeded,
    this.onEditPostTap,
    this.onDeletePostTap,
    this.onDeleteRecipeTap,
  });

  final AppState state;
  final UserProfile profile;
  final bool isOwnProfile;
  final TabController tabController;
  final List<CommunityPost> posts;
  final List<Recipe> recipes;
  final List<StoryItem> stories;
  final bool followBusy;
  final bool hasMorePosts;
  final bool loadingMorePosts;
  final String privacyFilter;
  final String recipePrivacyFilter;
  final ValueChanged<String>? onPrivacyFilterChanged;
  final ValueChanged<String>? onRecipePrivacyFilterChanged;
  final VoidCallback? onLoadMorePosts;
  final VoidCallback? onEditProfileTap;
  final VoidCallback? onHealthProfileTap;
  final VoidCallback? onFollowTap;
  final VoidCallback? onShareTap;
  final VoidCallback? onAddStoryTap;
  final VoidCallback? onAddRecipeTap;
  final Future<void> Function()? onRefreshNeeded;
  final ValueChanged<CommunityPost>? onEditPostTap;
  final ValueChanged<CommunityPost>? onDeletePostTap;
  final ValueChanged<Recipe>? onDeleteRecipeTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final zodiac = ZodiacCatalog.byKey(profile.zodiacKey);

    return NestedScrollView(
      headerSliverBuilder: (_, __) => [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Ảnh bìa + Ảnh đại diện chồng lớp hiện đại
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(SmartCookRadius.lg),
                      child: SizedBox(
                        height: 150,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (profile.coverUrl != null && profile.coverUrl!.isNotEmpty)
                              SmartCookFoodImage(
                                imagePath: profile.coverUrl!,
                                title: 'Ảnh bìa ${profile.fullName}',
                                width: double.infinity,
                                height: 150,
                                borderRadius: SmartCookRadius.lg,
                                fit: BoxFit.cover,
                              )
                            else
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [c.primaryDeep, c.primary, c.accent],
                                  ),
                                ),
                              ),
                            IgnorePointer(child: SmartCookOrganicBackdrop(colors: c)),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      bottom: -34,
                      child: Container(
                        padding: const EdgeInsets.all(3.5),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(26),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.14),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: SmartCookAvatar(
                          name: profile.fullName,
                          imagePath: profile.avatarUrl,
                          size: 76,
                          radius: 23,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 44),

                // Tên hiển thị + username + verified
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        profile.fullName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.h2.copyWith(fontSize: 21),
                      ),
                    ),
                    if (profile.phoneVerified) ...[
                      const SizedBox(width: 6),
                      SmartCookSvgIcon('badge-check', size: 18, color: c.primary),
                    ],
                  ],
                ),
                if (profile.username != null && profile.username!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    '@${profile.username}',
                    style: t.bodySmall.copyWith(color: c.primary, fontWeight: FontWeight.w600),
                  ),
                ],
                if (profile.bio != null && profile.bio!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(profile.bio!, style: t.bodyMedium),
                ],

                // Cung hoàng đạo + Ngày sinh công khai
                if (zodiac != null || (profile.publicBirthdayDisplay != null && profile.publicBirthdayDisplay!.isNotEmpty)) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (zodiac != null)
                        InkWell(
                          onTap: () => Navigator.push(
                            context,
                            smartCookPageRoute(
                              context,
                              ZodiacExplorerScreen(
                                initialZodiacKey: zodiac.key,
                                ownerName: profile.fullName,
                              ),
                            ),
                          ),
                          borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                            decoration: BoxDecoration(
                              color: c.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                              border: Border.all(color: c.accent.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(zodiac.symbol, style: const TextStyle(fontSize: 13)),
                                const SizedBox(width: 5),
                                Text(
                                  isOwnProfile
                                      ? 'Cung hoàng đạo của bạn: ${zodiac.name}'
                                      : zodiac.name,
                                  style: t.caption.copyWith(
                                    color: c.isDark ? c.textPrimary : c.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (profile.publicBirthdayDisplay != null &&
                          profile.publicBirthdayDisplay!.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: c.surfaceSecondary,
                            borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SmartCookSvgIcon('calendar', size: 13, color: c.textSecondary),
                              const SizedBox(width: 5),
                              Text(profile.publicBirthdayDisplay!, style: t.caption),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: 14),

                // Thống kê Bài viết / Công thức / Người theo dõi / Đang theo dõi
                SmartCookCard(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                  borderRadius: SmartCookRadius.md,
                  child: Row(
                    children: [
                      Expanded(
                        child: _ProfileStatItem(
                          value: '${profile.postsCount}',
                          label: 'Bài viết',
                          onTap: () => tabController.animateTo(0),
                        ),
                      ),
                      Container(width: 1, height: 28, color: c.divider),
                      Expanded(
                        child: _ProfileStatItem(
                          value: '${recipes.isNotEmpty && profile.recipesCount == 0 ? recipes.length : profile.recipesCount}',
                          label: 'Công thức',
                          onTap: () => tabController.animateTo(1),
                        ),
                      ),
                      Container(width: 1, height: 28, color: c.divider),
                      Expanded(
                        child: _ProfileStatItem(
                          value: '${profile.followersCount}',
                          label: 'Người theo dõi',
                          onTap: () => Navigator.push(
                            context,
                            smartCookPageRoute(
                              context,
                              FollowListScreen(
                                state: state,
                                userId: profile.id,
                                userName: profile.fullName,
                                showFollowers: true,
                              ),
                            ),
                          ).then((_) => onRefreshNeeded?.call()),
                        ),
                      ),
                      Container(width: 1, height: 28, color: c.divider),
                      Expanded(
                        child: _ProfileStatItem(
                          value: '${profile.followingCount}',
                          label: 'Đang theo dõi',
                          onTap: () => Navigator.push(
                            context,
                            smartCookPageRoute(
                              context,
                              FollowListScreen(
                                state: state,
                                userId: profile.id,
                                userName: profile.fullName,
                                showFollowers: false,
                              ),
                            ),
                          ).then((_) => onRefreshNeeded?.call()),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Các nút hành động: Chỉnh sửa hồ sơ (chỉ mình) / Theo dõi (người khác) / Chia sẻ
                Row(
                  children: [
                    if (isOwnProfile) ...[
                      Expanded(
                        child: SmartCookButton(
                          label: 'Chỉnh sửa hồ sơ',
                          icon: 'edit',
                          height: 44,
                          onPressed: onEditProfileTap,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SmartCookButton(
                        label: 'Chia sẻ',
                        icon: 'share',
                        secondary: true,
                        expand: false,
                        height: 44,
                        onPressed: onShareTap,
                      ),
                    ] else ...[
                      Expanded(
                        child: SmartCookButton(
                          label: profile.isFollowing
                              ? 'Đang theo dõi'
                              : (profile.isFollowedBy ? 'Theo dõi lại' : 'Theo dõi'),
                          secondary: profile.isFollowing,
                          loading: followBusy,
                          height: 44,
                          onPressed: followBusy ? null : onFollowTap,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SmartCookButton(
                        label: 'Chia sẻ',
                        icon: 'share',
                        secondary: true,
                        expand: false,
                        height: 44,
                        onPressed: onShareTap,
                      ),
                    ],
                  ],
                ),
                if (isOwnProfile && onHealthProfileTap != null) ...[
                  const SizedBox(height: 10),
                  SmartCookCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    borderRadius: SmartCookRadius.md,
                    onTap: onHealthProfileTap,
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: c.primarySoft,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Center(
                            child: SmartCookSvgIcon('heart-pulse', size: 20, color: c.primary),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Hồ sơ sức khỏe & BMI', style: t.label),
                              const SizedBox(height: 2),
                              Text(
                                'Tính BMI, theo dõi biểu đồ cân nặng & chế độ ăn',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.caption.copyWith(color: c.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        SmartCookSvgIcon('chevron', size: 18, color: c.textSecondary),
                      ],
                    ),
                  ),
                ],
                if (!isOwnProfile && profile.isMutualFollow) ...[
                  const SizedBox(height: 8),
                  ScTag(
                    'Theo dõi lẫn nhau',
                    color: c.primarySoft,
                    textColor: c.isDark ? c.primary : c.primaryDeep,
                  ),
                ],
              ],
            ),
          ),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: _StickyTabBarDelegate(
            color: c.background,
            dividerColor: c.divider,
            tabBar: TabBar(
              controller: tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: c.primary,
              unselectedLabelColor: c.textSecondary,
              indicatorColor: c.primary,
              indicatorWeight: 2.5,
              labelStyle: t.label.copyWith(fontSize: 13),
              tabs: const [
                Tab(text: 'Bài viết'),
                Tab(text: 'Công thức'),
                Tab(text: 'Tin'),
                Tab(text: 'Ảnh'),
                Tab(text: 'Giới thiệu'),
              ],
            ),
          ),
        ),
      ],
      body: TabBarView(
        controller: tabController,
        children: [
          _PostsTab(
            state: state,
            isOwnProfile: isOwnProfile,
            posts: posts,
            privacyFilter: privacyFilter,
            onPrivacyFilterChanged: onPrivacyFilterChanged,
            hasMorePosts: hasMorePosts,
            loadingMorePosts: loadingMorePosts,
            onLoadMore: onLoadMorePosts,
            onEditPost: onEditPostTap,
            onDeletePost: onDeletePostTap,
          ),
          _RecipesTab(
            state: state,
            isOwnProfile: isOwnProfile,
            recipes: recipes,
            privacyFilter: recipePrivacyFilter,
            onPrivacyFilterChanged: onRecipePrivacyFilterChanged,
            onAddRecipe: onAddRecipeTap,
            onDeleteRecipe: onDeleteRecipeTap,
            onRefreshNeeded: onRefreshNeeded,
          ),
          _StoriesTab(
            state: state,
            isOwnProfile: isOwnProfile,
            stories: stories,
            onAddStory: onAddStoryTap,
            onRefreshNeeded: onRefreshNeeded,
          ),
          _PhotosTab(posts: posts, stories: stories),
          _AboutTab(
            state: state,
            profile: profile,
            isOwnProfile: isOwnProfile,
            zodiac: zodiac,
          ),
        ],
      ),
    );
  }
}

class _PostsTab extends StatelessWidget {
  const _PostsTab({
    required this.state,
    required this.isOwnProfile,
    required this.posts,
    required this.privacyFilter,
    required this.onPrivacyFilterChanged,
    required this.hasMorePosts,
    required this.loadingMorePosts,
    this.onLoadMore,
    this.onEditPost,
    this.onDeletePost,
  });

  final AppState state;
  final bool isOwnProfile;
  final List<CommunityPost> posts;
  final String privacyFilter;
  final ValueChanged<String>? onPrivacyFilterChanged;
  final bool hasMorePosts;
  final bool loadingMorePosts;
  final VoidCallback? onLoadMore;
  final ValueChanged<CommunityPost>? onEditPost;
  final ValueChanged<CommunityPost>? onDeletePost;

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

    final filtered = isOwnProfile
        ? posts.where((p) {
            if (privacyFilter == 'public') return !p.isPrivate;
            if (privacyFilter == 'private') return p.isPrivate;
            return true;
          }).toList()
        : posts.where((p) => !p.isPrivate).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      children: [
        if (isOwnProfile && onPrivacyFilterChanged != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _FilterChipPill(
                label: 'Tất cả',
                selected: privacyFilter == 'all',
                onTap: () => onPrivacyFilterChanged!('all'),
              ),
              _FilterChipPill(
                label: 'Công khai',
                icon: 'globe',
                selected: privacyFilter == 'public',
                onTap: () => onPrivacyFilterChanged!('public'),
              ),
              _FilterChipPill(
                label: 'Chỉ mình tôi',
                icon: 'lock',
                selected: privacyFilter == 'private',
                onTap: () => onPrivacyFilterChanged!('private'),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (filtered.isEmpty)
          SmartCookEmptyState(
            title: privacyFilter == 'private'
                ? 'Chưa có bài viết riêng tư'
                : 'Chưa có bài viết nào',
            description: isOwnProfile
                ? 'Hãy chia sẻ thành phẩm món ngon lên trang cá nhân hoặc lưu riêng trong nhật ký bếp.'
                : 'Người dùng này chưa chia sẻ bài viết công khai nào.',
            icon: 'recipe',
          )
        else
          ...filtered.map(
            (post) => Padding(
              key: ValueKey('profile-post-${post.id}'),
              padding: const EdgeInsets.only(bottom: 12),
              child: ListenableBuilder(
                listenable: state,
                builder: (context, _) {
                  final livePost = state.posts.cast<CommunityPost?>().firstWhere(
                        (e) => e?.id == post.id,
                        orElse: () => null,
                      ) ??
                      post;
                  return SmartCookCard(
                  onTap: () => showPostCommentsBottomSheet(
                    context: context,
                    state: state,
                    post: livePost,
                  ),
                  padding: const EdgeInsets.all(14),
                  borderRadius: SmartCookRadius.lg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SmartCookAvatar(
                            name: livePost.author,
                            imagePath: livePost.authorAvatarUrl,
                            size: 38,
                            radius: 19,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  livePost.author,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.label,
                                ),
                                const SizedBox(height: 2),
                                Wrap(
                                  spacing: 5,
                                  runSpacing: 2,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(_formatPostTime(livePost.createdAt), style: t.caption),
                                    SmartCookSvgIcon(
                                      livePost.isPrivate ? 'lock' : 'globe',
                                      size: 12,
                                      color: c.textSecondary,
                                    ),
                                    Text(livePost.privacy, style: t.caption),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: livePost.bookmarked ? 'Bỏ lưu bài viết' : 'Lưu bài viết',
                            onPressed: () => state.toggleBookmarkPost(livePost),
                            icon: SmartCookSvgIcon(
                              livePost.bookmarked ? 'bookmark-filled' : 'bookmark',
                              size: 18,
                              color: livePost.bookmarked ? c.primary : c.textSecondary,
                            ),
                          ),
                          if (isOwnProfile && (onEditPost != null || onDeletePost != null))
                            PopupMenuButton<String>(
                              tooltip: 'Tùy chọn bài viết',
                              icon: SmartCookSvgIcon('more', size: 18, color: c.textSecondary),
                              onSelected: (v) {
                                if (v == 'edit') onEditPost?.call(livePost);
                                if (v == 'delete') onDeletePost?.call(livePost);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa / Đổi quyền riêng tư')),
                                PopupMenuItem(value: 'delete', child: Text('Xóa bài viết')),
                              ],
                            ),
                        ],
                      ),
                      if (EngagementApi.metaForPost(livePost.id).postType != 'post') ...[
                        const SizedBox(height: 8),
                        ScTag(
                          EngagementApi.metaForPost(livePost.id).postTypeLabel,
                          color: c.accent.withValues(alpha: 0.16),
                          textColor: c.accent,
                        ),
                      ],
                      if (livePost.dishName != null && livePost.dishName!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ScTag(livePost.dishName!, color: c.primarySoft, textColor: c.primaryDeep),
                      ],
                      if (livePost.text.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(livePost.text, style: t.bodyMedium),
                      ],
                      if (livePost.imageUrls.isNotEmpty && !livePost.imageUrl.endsWith('food_hero.png')) ...[
                        const SizedBox(height: 10),
                        SmartCookFoodImage(
                          imagePath: livePost.imageUrls.first,
                          title: livePost.dishName ?? 'Bài viết SmartCook',
                          width: double.infinity,
                          height: 190,
                          borderRadius: 12,
                          fit: BoxFit.cover,
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          ReactionSummaryRow(post: livePost),
                          const Spacer(),
                          Text('${livePost.comments} bình luận', style: t.caption),
                        ],
                      ),
                      Divider(height: 14, color: c.divider),
                      Row(
                        children: [
                          Expanded(
                            child: PostReactionControl(
                              post: livePost,
                              onSelectReaction: (r) => state.reactToPost(livePost, reaction: r),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => showPostCommentsBottomSheet(
                                context: context,
                                state: state,
                                post: livePost,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SmartCookSvgIcon('comment', size: 16, color: c.textSecondary),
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
                        ],
                      ),
                    ],
                  ),
                );
                },
              ),
            ),
          ),
        if (hasMorePosts && onLoadMore != null)
          Center(
            child: loadingMorePosts
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  )
                : TextButton(
                    onPressed: onLoadMore,
                    child: const Text('Tải thêm bài viết'),
                  ),
          ),
      ],
    );
  }
}

class _RecipesTab extends StatelessWidget {
  const _RecipesTab({
    required this.state,
    required this.isOwnProfile,
    required this.recipes,
    required this.privacyFilter,
    this.onPrivacyFilterChanged,
    this.onAddRecipe,
    this.onDeleteRecipe,
    this.onRefreshNeeded,
  });

  final AppState state;
  final bool isOwnProfile;
  final List<Recipe> recipes;
  final String privacyFilter;
  final ValueChanged<String>? onPrivacyFilterChanged;
  final VoidCallback? onAddRecipe;
  final ValueChanged<Recipe>? onDeleteRecipe;
  final Future<void> Function()? onRefreshNeeded;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    final filtered = isOwnProfile
        ? recipes.where((r) {
            if (privacyFilter == 'public') return !r.isPrivate;
            if (privacyFilter == 'private') return r.isPrivate;
            return true;
          }).toList()
        : recipes.where((r) => !r.isPrivate).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      children: [
        if (isOwnProfile && onAddRecipe != null) ...[
          SmartCookButton(
            label: 'Đăng công thức mới',
            icon: 'add',
            height: 44,
            onPressed: onAddRecipe,
          ),
          const SizedBox(height: 12),
        ],
        if (isOwnProfile && onPrivacyFilterChanged != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _FilterChipPill(
                label: 'Tất cả',
                selected: privacyFilter == 'all',
                onTap: () => onPrivacyFilterChanged!('all'),
              ),
              _FilterChipPill(
                label: 'Công khai',
                icon: 'globe',
                selected: privacyFilter == 'public',
                onTap: () => onPrivacyFilterChanged!('public'),
              ),
              _FilterChipPill(
                label: 'Chỉ mình tôi',
                icon: 'lock',
                selected: privacyFilter == 'private',
                onTap: () => onPrivacyFilterChanged!('private'),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (filtered.isEmpty)
          SmartCookEmptyState(
            title: privacyFilter == 'private'
                ? 'Chưa có công thức riêng tư'
                : 'Chưa có công thức đã đăng',
            description: isOwnProfile
                ? 'Chia sẻ công thức nấu ăn của riêng bạn để mọi người cùng trổ tài.'
                : 'Người dùng này chưa đăng công thức công khai nào.',
            icon: 'recipe',
          )
        else
          ...filtered.map(
            (recipe) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SmartCookRecipeCard(
                    recipe: recipe,
                    heroTagPrefix: 'profile-recipe',
                    onFavorite: () async {
                      await state.toggleSaved(recipe);
                      await onRefreshNeeded?.call();
                    },
                    onTap: () => Navigator.push(
                      context,
                      smartCookPageRoute(
                        context,
                        RecipeDetailScreen(state: state, recipe: recipe),
                      ),
                    ),
                  ),
                  if (isOwnProfile) ...[
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        children: [
                          SmartCookSvgIcon(
                            recipe.isPrivate ? 'lock' : 'globe',
                            size: 13,
                            color: c.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(recipe.privacy, style: t.caption),
                          const Spacer(),
                          if (onDeleteRecipe != null)
                            InkWell(
                              onTap: () => onDeleteRecipe!(recipe),
                              child: Text(
                                'Xóa công thức',
                                style: t.caption.copyWith(
                                  color: c.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _StoriesTab extends StatelessWidget {
  const _StoriesTab({
    required this.state,
    required this.isOwnProfile,
    required this.stories,
    this.onAddStory,
    this.onRefreshNeeded,
  });

  final AppState state;
  final bool isOwnProfile;
  final List<StoryItem> stories;
  final VoidCallback? onAddStory;
  final Future<void> Function()? onRefreshNeeded;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final active = stories.where((s) => !s.isExpired).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      children: [
        if (isOwnProfile && onAddStory != null) ...[
          SmartCookButton(
            label: 'Thêm khoảnh khắc vào Tin (24 giờ)',
            icon: 'plus',
            height: 44,
            onPressed: onAddStory,
          ),
          const SizedBox(height: 14),
        ],
        if (active.isEmpty)
          SmartCookEmptyState(
            title: 'Không có Tin đang hoạt động',
            description: isOwnProfile
                ? 'Tin bạn chia sẻ sẽ hiển thị trong 24 giờ và tự hết hạn sau đó.'
                : 'Người dùng này hiện chưa có Tin nào còn hiệu lực.',
            icon: 'spark',
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.72,
            ),
            itemCount: active.length,
            itemBuilder: (_, idx) {
              final s = active[idx];
              return GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    fullscreenDialog: true,
                    builder: (_) => StoryViewerScreen(
                      state: state,
                      stories: active,
                      initialIndex: idx,
                    ),
                  ),
                ).then((_) => onRefreshNeeded?.call()),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (s.imageUrl != null && s.imageUrl!.isNotEmpty)
                        SmartCookFoodImage(
                          imagePath: s.imageUrl!,
                          title: s.content ?? 'Tin SmartCook',
                          width: double.infinity,
                          height: double.infinity,
                          borderRadius: 16,
                          fit: BoxFit.cover,
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(14),
                          color: _parseHexColor(s.backgroundColor, c.primary),
                          child: Center(
                            child: Text(
                              s.content ?? '',
                              maxLines: 5,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: t.label.copyWith(color: Colors.white),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: SmartCookSvgIcon(
                            s.isPrivate ? 'lock' : 'globe',
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Color _parseHexColor(String? hex, Color fallback) {
    if (hex == null || !hex.startsWith('#') || hex.length != 7) return fallback;
    final val = int.tryParse('FF${hex.substring(1)}', radix: 16);
    return val != null ? Color(val) : fallback;
  }
}

class _PhotosTab extends StatelessWidget {
  const _PhotosTab({required this.posts, required this.stories});
  final List<CommunityPost> posts;
  final List<StoryItem> stories;

  @override
  Widget build(BuildContext context) {
    final photos = <String>{
      for (final p in posts)
        for (final u in p.imageUrls)
          if (u.isNotEmpty && !u.endsWith('food_hero.png')) u,
      for (final s in stories)
        if (s.imageUrl != null && s.imageUrl!.isNotEmpty) s.imageUrl!,
    }.toList();

    if (photos.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
        children: const [
          SmartCookEmptyState(
            title: 'Chưa có ảnh chia sẻ',
            description: 'Các ảnh từ bài viết và Tin sẽ được tổng hợp gọn gàng tại đây.',
            icon: 'image',
          ),
        ],
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: photos.length,
      itemBuilder: (_, idx) {
        final path = photos[idx];
        return GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              fullscreenDialog: true,
              builder: (_) => Scaffold(
                backgroundColor: Colors.black,
                appBar: AppBar(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                ),
                body: Center(
                  child: InteractiveViewer(
                    child: SmartCookFoodImage(
                      imagePath: path,
                      title: 'Ảnh SmartCook',
                      borderRadius: 0,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
          ),
          child: SmartCookFoodImage(
            imagePath: path,
            title: 'Ảnh đã chia sẻ',
            borderRadius: 10,
            fit: BoxFit.cover,
          ),
        );
      },
    );
  }
}

class _AboutTab extends StatelessWidget {
  const _AboutTab({
    required this.state,
    required this.profile,
    required this.isOwnProfile,
    required this.zodiac,
  });

  final AppState state;
  final UserProfile profile;
  final bool isOwnProfile;
  final ZodiacSignInfo? zodiac;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      children: [
        SmartCookCard(
          padding: const EdgeInsets.all(14),
          borderRadius: SmartCookRadius.lg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Thông tin hồ sơ', style: t.h3),
              const SizedBox(height: 10),
              _AboutRow(icon: 'user', label: 'Tên hiển thị', value: profile.fullName),
              if (profile.username != null && profile.username!.isNotEmpty)
                _AboutRow(icon: 'spark', label: 'Tài khoản', value: '@${profile.username}'),
              if (profile.bio != null && profile.bio!.trim().isNotEmpty)
                _AboutRow(icon: 'edit', label: 'Giới thiệu', value: profile.bio!),
              if (profile.publicBirthdayDisplay != null && profile.publicBirthdayDisplay!.isNotEmpty)
                _AboutRow(icon: 'calendar', label: 'Ngày sinh', value: profile.publicBirthdayDisplay!),
              if (profile.createdAt != null)
                _AboutRow(
                  icon: 'clock',
                  label: 'Tham gia SmartCook',
                  value:
                      '${profile.createdAt!.day.toString().padLeft(2, '0')}/${profile.createdAt!.month.toString().padLeft(2, '0')}/${profile.createdAt!.year}',
                ),
            ],
          ),
        ),
        if (zodiac != null) ...[
          const SizedBox(height: 12),
          SmartCookCard(
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(
                context,
                ZodiacExplorerScreen(
                  initialZodiacKey: zodiac!.key,
                  ownerName: profile.fullName,
                ),
              ),
            ),
            padding: const EdgeInsets.all(14),
            borderRadius: SmartCookRadius.lg,
            child: Row(
              children: [
                ZodiacIllustration(zodiac: zodiac!, size: 56),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Cung hoàng đạo của ${isOwnProfile ? "bạn" : profile.fullName}', style: t.caption),
                      const SizedBox(height: 2),
                      Text('${zodiac!.name} ${zodiac!.symbol}', style: t.h3),
                      const SizedBox(height: 2),
                      Text(zodiac!.kitchenPersonality, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                    ],
                  ),
                ),
                SmartCookSvgIcon('chevron', size: 17, color: c.textSecondary),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({required this.icon, required this.label, required this.value});
  final String icon, label, value;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SmartCookSvgIcon(icon, size: 16, color: c.textSecondary),
          const SizedBox(width: 10),
          SizedBox(width: 112, child: Text(label, style: t.caption)),
          Expanded(child: Text(value, style: t.bodyMedium)),
        ],
      ),
    );
  }
}

class _ProfileStatItem extends StatelessWidget {
  const _ProfileStatItem({required this.value, required this.label, this.onTap});
  final String value, label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Text(value, style: t.h3.copyWith(fontSize: 16)),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: t.caption.copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SmartCookRadius.pill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? c.primarySoft : c.surface,
          borderRadius: BorderRadius.circular(SmartCookRadius.pill),
          border: Border.all(color: selected ? c.primary : c.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              SmartCookSvgIcon(icon!, size: 13, color: selected ? c.primaryDeep : c.textSecondary),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: t.caption.copyWith(
                color: selected ? c.primaryDeep : c.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _StickyTabBarDelegate({
    required this.tabBar,
    required this.color,
    required this.dividerColor,
  });

  final TabBar tabBar;
  final Color color;
  final Color dividerColor;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        border: Border(bottom: BorderSide(color: dividerColor)),
      ),
      child: tabBar,
    );
  }

  @override
  double get maxExtent => 48;

  @override
  double get minExtent => 48;

  @override
  bool shouldRebuild(covariant _StickyTabBarDelegate oldDelegate) =>
      color != oldDelegate.color || dividerColor != oldDelegate.dividerColor;
}
