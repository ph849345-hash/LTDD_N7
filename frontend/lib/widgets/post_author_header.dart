import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import 'common.dart';
import 'sc_icon.dart';

/// Header bài viết dùng chung toàn SmartCook (Bảng tin, Trang cá nhân, Dữ liệu cá nhân).
/// Bố cục 3 khu vực cố định:
/// - Trái: Avatar tròn cố định 40-44px (không bị co méo)
/// - Giữa: flex: 1, min-width: 0 — Tên (1 dòng ellipsis) / Chức danh / Huy hiệu / Thời gian & Quyền riêng tư
/// - Phải: Nhóm nút Theo dõi, Lưu bài viết và Menu thẳng hàng, responsive mọi màn hình.
class PostAuthorHeader extends StatelessWidget {
  const PostAuthorHeader({
    super.key,
    required this.post,
    this.onAuthorTap,
    this.onFollow,
    this.onBookmark,
    this.bookmarkFilled,
    this.bookmarkTooltip,
    this.menuItems,
    this.onMenuSelected,
    this.showFollowButton = true,
    this.timeFormatter,
  });

  final CommunityPost post;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onFollow;
  final VoidCallback? onBookmark;
  final bool? bookmarkFilled;
  final String? bookmarkTooltip;
  final PopupMenuItemBuilder<String>? menuItems;
  final PopupMenuItemSelected<String>? onMenuSelected;
  final bool showFollowButton;
  final String Function(DateTime?)? timeFormatter;

  static String formatDefaultTime(DateTime? dt) {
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
    final isBookmarked = bookmarkFilled ?? post.bookmarked;
    final specialty = post.authorSpecialty?.trim();
    final roleDesc = (specialty != null && specialty.isNotEmpty)
        ? specialty
        : (post.isChefAuthor ? 'Đầu bếp SmartCook' : null);
    final roleBadge = post.authorRoleBadge?.trim();
    final showDemoBadge = post.authorIsDemo || post.isDemo;
    final hasBadges = (roleBadge != null && roleBadge.isNotEmpty) || showDemoBadge;
    final formattedTime = (timeFormatter ?? formatDefaultTime)(post.createdAt);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 340.0;
        final isVeryNarrow = maxW < 292;
        final isNarrow = maxW < 340;
        final isWide = maxW >= 420;

        final double avatarSize = isVeryNarrow ? 40.0 : (isWide ? 44.0 : 42.0);
        final double actionSlot = isVeryNarrow ? 26.0 : (isNarrow ? 28.0 : 32.0);

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Khu vực trái: Avatar cố định không co nhỏ
            SizedBox(
              width: avatarSize,
              height: avatarSize,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onAuthorTap,
                child: SmartCookAvatar(
                  name: post.author,
                  imagePath: post.authorAvatarUrl,
                  size: avatarSize,
                  radius: avatarSize / 2,
                ),
              ),
            ),
            SizedBox(width: isVeryNarrow ? 9 : 12),

            // Khu vực giữa: Thông tin người đăng (flex: 1, minWidth: 0)
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 0),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onAuthorTap,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Dòng 1: Tên người dùng (ngắn hiện đủ, dài ellipsis cuối dòng trên 1 hàng)
                      Text(
                        post.author,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: t.label.copyWith(
                          fontSize: isVeryNarrow ? 13.5 : 14.5,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),

                      // Dòng 2: Chức danh / chuyên môn (nếu có)
                      if (roleDesc != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          roleDesc,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: t.caption.copyWith(
                            fontSize: isVeryNarrow ? 11 : 11.5,
                            color: c.textSecondary,
                            height: 1.2,
                          ),
                        ),
                      ],

                      // Dòng 3: Huy hiệu tài khoản (nếu có)
                      if (hasBadges) ...[
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 5,
                          runSpacing: 3,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (roleBadge != null && roleBadge.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: post.isChefAuthor ? c.primarySoft : c.surfaceSecondary,
                                  borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                                ),
                                child: Text(
                                  roleBadge,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.caption.copyWith(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                    color: post.isChefAuthor ? c.primaryDeep : c.textSecondary,
                                  ),
                                ),
                              ),
                            if (showDemoBadge)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: c.accent.withValues(alpha: c.isDark ? 0.18 : 0.12),
                                  borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                                ),
                                child: Text(
                                  'Mẫu',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: t.caption.copyWith(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                    color: c.accent,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],

                      // Dòng 4: Thời gian & Trạng thái công khai (không bao giờ tràn ở mọi chiều rộng)
                      const SizedBox(height: 3),
                      Text.rich(
                        TextSpan(
                          children: [
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: SmartCookSvgIcon(
                                  post.isPrivate ? 'lock' : 'globe',
                                  size: 11,
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                            TextSpan(text: '$formattedTime · ${post.privacy}'),
                          ],
                        ),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(
                          fontSize: 11,
                          color: c.textSecondary,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            SizedBox(width: isNarrow ? 6 : 8),

            // Khu vực phải: Các nút chức năng căn chỉnh thẳng hàng, không co méo
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (showFollowButton && !post.isOwner && onFollow != null) ...[
                  Material(
                    color: post.followingAuthor ? c.primary : c.primarySoft,
                    borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                    child: InkWell(
                      onTap: onFollow,
                      borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: isVeryNarrow ? 28 : 30),
                        child: Container(
                          alignment: Alignment.center,
                          padding: EdgeInsets.symmetric(
                            horizontal: isVeryNarrow ? 7 : 10,
                            vertical: 4,
                          ),
                          child: Text(
                            post.followingAuthor ? 'Đang theo dõi' : 'Theo dõi',
                            maxLines: 1,
                            softWrap: false,
                            style: t.caption.copyWith(
                              fontSize: isVeryNarrow ? 10.5 : 11.5,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                              color: post.followingAuthor ? c.buttonPrimaryFg : c.primaryDeep,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: isVeryNarrow ? 2 : 4),
                ],
                if (onBookmark != null)
                  SizedBox(
                    width: actionSlot,
                    height: 32,
                    child: IconButton(
                      tooltip: bookmarkTooltip ?? (isBookmarked ? 'Bỏ lưu bài viết' : 'Lưu bài viết'),
                      onPressed: onBookmark,
                      constraints: BoxConstraints.tightFor(width: actionSlot, height: 32),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      icon: SmartCookSvgIcon(
                        bookmarkFilled == true ? 'bookmark-filled' : 'bookmark',
                        selected: isBookmarked,
                        size: isVeryNarrow ? 18 : 19,
                        color: isBookmarked ? c.primary : c.textSecondary,
                        selectedColor: c.primary,
                      ),
                    ),
                  ),
                if (menuItems != null && onMenuSelected != null)
                  SizedBox(
                    width: actionSlot,
                    height: 32,
                    child: PopupMenuButton<String>(
                      tooltip: 'Tùy chọn bài viết',
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      icon: SmartCookSvgIcon('more', size: 18, color: c.textSecondary),
                      onSelected: onMenuSelected,
                      itemBuilder: menuItems!,
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}
