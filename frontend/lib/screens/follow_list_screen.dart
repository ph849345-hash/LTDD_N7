import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';
import 'user_profile_screen.dart';

/// Màn hình danh sách Người theo dõi / Đang theo dõi.
class FollowListScreen extends StatefulWidget {
  const FollowListScreen({
    super.key,
    required this.state,
    required this.userId,
    required this.userName,
    required this.showFollowers,
  });

  final AppState state;
  final String userId;
  final String userName;
  final bool showFollowers;

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  List<SocialUserCard> _users = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (widget.state.api.isConfigured) {
        final raw = widget.showFollowers
            ? await widget.state.api.getFollowers(widget.userId)
            : await widget.state.api.getFollowing(widget.userId);
        _users = raw
            .map((e) => SocialUserCard.fromJson(e as Map<String, dynamic>, baseUrl: widget.state.api.baseUrl))
            .toList();
      } else {
        _users = widget.state.getOfflineFollowList(
          widget.userId,
          showFollowers: widget.showFollowers,
        );
      }
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final title = widget.showFollowers
        ? 'Người theo dõi • ${widget.userName}'
        : 'Đang theo dõi • ${widget.userName}';

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      SmartCookEmptyState(
                        title: 'Không tải được danh sách',
                        description: _error!,
                        icon: 'community',
                        actionLabel: 'Thử lại',
                        onAction: _load,
                      ),
                    ],
                  )
                : _users.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          SmartCookEmptyState(
                            title: widget.showFollowers
                                ? 'Chưa có người theo dõi'
                                : 'Chưa theo dõi ai',
                            description: widget.showFollowers
                                ? 'Khi có người theo dõi ${widget.userName}, họ sẽ xuất hiện tại đây.'
                                : 'Khám phá cộng đồng SmartCook để kết nối với những người cùng đam mê nấu ăn.',
                            icon: 'community',
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                        itemCount: _users.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final user = _users[idx];
                          return SocialUserTile(
                            state: widget.state,
                            user: user,
                            onUpdated: () => setState(() {}),
                          );
                        },
                      ),
      ),
    );
  }
}

/// Thẻ người dùng dùng chung cho Khám phá mọi người, Tìm kiếm và Danh sách Theo dõi.
class SocialUserTile extends StatefulWidget {
  const SocialUserTile({
    super.key,
    required this.state,
    required this.user,
    this.onUpdated,
  });

  final AppState state;
  final SocialUserCard user;
  final VoidCallback? onUpdated;

  @override
  State<SocialUserTile> createState() => _SocialUserTileState();
}

class _SocialUserTileState extends State<SocialUserTile> {
  bool _toggling = false;

  Future<void> _handleFollow() async {
    if (_toggling) return;
    setState(() => _toggling = true);
    try {
      final res = await widget.state.toggleFollowUser(
        widget.user.id,
        currentlyFollowing: widget.user.isFollowing,
      );
      if (!mounted) return;
      setState(() {
        widget.user.isFollowing = res['isFollowing'] == true;
        widget.user.isFollowedBy = res['isFollowedBy'] == true;
        widget.user.isMutualFollow = res['isMutualFollow'] == true;
        if (res['followersCount'] is num) {
          widget.user.followersCount = (res['followersCount'] as num).toInt();
        }
      });
      widget.onUpdated?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final u = widget.user;
    final isSelf = widget.state.currentUserId == u.id;

    String followLabel;
    if (u.isFollowing) {
      followLabel = 'Đang theo dõi';
    } else if (u.isFollowedBy) {
      followLabel = 'Theo dõi lại';
    } else {
      followLabel = 'Theo dõi';
    }

    return SmartCookCard(
      onTap: isSelf
          ? null
          : () => Navigator.push(
                context,
                smartCookPageRoute(
                  context,
                  UserProfileScreen(
                    state: widget.state,
                    userId: u.id,
                    initialName: u.fullName,
                    initialAvatarUrl: u.avatarUrl,
                    initialUser: u,
                  ),
                ),
              ).then((_) {
                if (mounted) setState(() {});
                widget.onUpdated?.call();
              }),
      padding: const EdgeInsets.all(14),
      borderRadius: SmartCookRadius.lg,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              SmartCookAvatar(
                name: u.fullName,
                imagePath: u.avatarUrl,
                size: 52,
                radius: 18,
              ),
              if (u.isChef)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: c.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.surface, width: 1.5),
                    ),
                    child: SmartCookSvgIcon('chef-hat', size: 10, color: c.buttonPrimaryFg),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      u.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.label.copyWith(fontSize: 14.5),
                    ),
                    if (u.roleBadge != null && u.roleBadge!.isNotEmpty)
                      ScTag(
                        u.roleBadge!,
                        color: u.isChef
                            ? c.primarySoft
                            : c.surfaceSecondary,
                        textColor: u.isChef ? c.primaryDeep : c.textSecondary,
                      ),
                    if (u.isDemo)
                      ScTag(
                        'Mẫu',
                        color: c.accent.withValues(alpha: c.isDark ? 0.18 : 0.12),
                        textColor: c.accent,
                      ),
                  ],
                ),
                if ((u.username != null && u.username!.isNotEmpty) ||
                    (u.specialty != null && u.specialty!.isNotEmpty)) ...[
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (u.username != null && u.username!.isNotEmpty) '@${u.username}',
                      if (u.specialty != null && u.specialty!.isNotEmpty) u.specialty!,
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(color: c.primary),
                  ),
                ],
                if (u.bio != null && u.bio!.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    u.bio!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall.copyWith(fontSize: 12),
                  ),
                ],
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${u.followersCount} người theo dõi'
                      '${u.postsCount > 0 ? ' • ${u.postsCount} bài viết' : ''}',
                      style: t.caption,
                    ),
                    if (u.isMutualFollow)
                      ScTag(
                        'Theo dõi lẫn nhau',
                        color: c.primarySoft,
                        textColor: c.isDark ? c.primary : c.primaryDeep,
                      )
                    else if (u.isFollowedBy && !u.isFollowing)
                      ScTag(
                        'Đang theo dõi bạn',
                        color: c.accent.withValues(alpha: 0.14),
                        textColor: c.accent,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (!isSelf) ...[
            const SizedBox(width: 10),
            InkWell(
              onTap: _toggling ? null : _handleFollow,
              borderRadius: BorderRadius.circular(SmartCookRadius.pill),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                decoration: BoxDecoration(
                  color: u.isFollowing ? c.surfaceSecondary : c.primary,
                  borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                  border: Border.all(
                    color: u.isFollowing ? c.divider : c.primary,
                  ),
                ),
                child: _toggling
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: u.isFollowing ? c.primary : c.buttonPrimaryFg,
                        ),
                      )
                    : Text(
                        followLabel,
                        style: t.caption.copyWith(
                          color: u.isFollowing ? c.textPrimary : c.buttonPrimaryFg,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
