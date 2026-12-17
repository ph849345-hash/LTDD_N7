import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import 'sc_icon.dart';

/// Danh mục 7 biểu tượng cảm xúc kiểu Facebook (render hoàn toàn bằng SVG vector
/// để hiển thị sắc nét trên mọi nền tảng Web/Mobile không phụ thuộc font emoji hệ thống).
class ReactionMeta {
  const ReactionMeta({
    required this.key,
    required this.label,
    required this.color,
    required this.svgBody,
  });

  final String key;
  final String label;
  final Color color;
  final String svgBody;
}

class ReactionCatalog {
  static const List<ReactionMeta> all = [
    ReactionMeta(
      key: 'like',
      label: 'Thích',
      color: Color(0xFF1877F2),
      svgBody:
          '<circle cx="12" cy="12" r="11" fill="#1877F2"/>'
          '<path d="M7.5 11.2h2.1v5.8H7.5z" fill="#FFFFFF"/>'
          '<path d="M10.4 17h4.4c.7 0 1.3-.4 1.5-1l1-3.3c.2-.8-.4-1.6-1.2-1.6h-2.5l.4-2.1c.1-.7-.4-1.4-1.1-1.4-.4 0-.8.2-1 .6L10.4 11z" fill="#FFFFFF"/>',
    ),
    ReactionMeta(
      key: 'love',
      label: 'Yêu thích',
      color: Color(0xFFF33E58),
      svgBody:
          '<circle cx="12" cy="12" r="11" fill="#F33E58"/>'
          '<path d="M12 17.6s-5.4-3.4-5.4-6.9A3.1 3.1 0 0 1 12 8.7a3.1 3.1 0 0 1 5.4 2c0 3.5-5.4 6.9-5.4 6.9Z" fill="#FFFFFF"/>',
    ),
    ReactionMeta(
      key: 'care',
      label: 'Thương thương',
      color: Color(0xFFF59E0B),
      svgBody:
          '<circle cx="12" cy="12" r="11" fill="#F7B125"/>'
          '<path d="M7.8 9.2c.4-.6 1.2-.6 1.6 0M14.6 9.2c.4-.6 1.2-.6 1.6 0" stroke="#2D1B06" stroke-width="1.4" stroke-linecap="round" fill="none"/>'
          '<path d="M12 18.2s-3.3-2.1-3.3-4.2a1.9 1.9 0 0 1 3.3-1.2 1.9 1.9 0 0 1 3.3 1.2c0 2.1-3.3 4.2-3.3 4.2Z" fill="#F33E58"/>'
          '<circle cx="7.4" cy="14.2" r="1.4" fill="#FDE68A"/>'
          '<circle cx="16.6" cy="14.2" r="1.4" fill="#FDE68A"/>',
    ),
    ReactionMeta(
      key: 'haha',
      label: 'Haha',
      color: Color(0xFFEAB308),
      svgBody:
          '<circle cx="12" cy="12" r="11" fill="#F7B125"/>'
          '<path d="M6.8 8.3l2.6 1.4-2.6 1.2M17.2 8.3l-2.6 1.4 2.6 1.2" stroke="#2D1B06" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/>'
          '<path d="M7.2 12.6h9.6c0 2.8-2.1 5-4.8 5s-4.8-2.2-4.8-5Z" fill="#2D1B06"/>'
          '<path d="M9.4 15.8c.7-.8 1.6-1.1 2.6-1.1s1.9.3 2.6 1.1c-.7.7-1.6 1.1-2.6 1.1s-1.9-.4-2.6-1.1Z" fill="#F33E58"/>',
    ),
    ReactionMeta(
      key: 'wow',
      label: 'Wow',
      color: Color(0xFFF59E0B),
      svgBody:
          '<circle cx="12" cy="12" r="11" fill="#F7B125"/>'
          '<path d="M7.2 7.2c.6-.7 1.6-.8 2.4-.4M14.4 6.8c.8-.4 1.8-.3 2.4.4" stroke="#2D1B06" stroke-width="1.3" stroke-linecap="round" fill="none"/>'
          '<ellipse cx="8.6" cy="10.2" rx="1.1" ry="1.4" fill="#2D1B06"/>'
          '<ellipse cx="15.4" cy="10.2" rx="1.1" ry="1.4" fill="#2D1B06"/>'
          '<ellipse cx="12" cy="15.5" rx="2.1" ry="2.8" fill="#2D1B06"/>',
    ),
    ReactionMeta(
      key: 'sad',
      label: 'Buồn',
      color: Color(0xFF3B82F6),
      svgBody:
          '<circle cx="12" cy="12" r="11" fill="#F7B125"/>'
          '<path d="M6.8 8.8c.8-.2 1.7-.6 2.3-1.2M17.2 8.8c-.8-.2-1.7-.6-2.3-1.2" stroke="#2D1B06" stroke-width="1.3" stroke-linecap="round" fill="none"/>'
          '<circle cx="8.8" cy="11" r="1.2" fill="#2D1B06"/>'
          '<circle cx="15.2" cy="11" r="1.2" fill="#2D1B06"/>'
          '<path d="M9 16.5c.8-1.3 2-1.8 3-1.8s2.2.5 3 1.8" stroke="#2D1B06" stroke-width="1.5" stroke-linecap="round" fill="none"/>'
          '<path d="M16.8 12.6s1.4 1.9 1.4 2.9a1.4 1.4 0 0 1-2.8 0c0-1 1.4-2.9 1.4-2.9Z" fill="#3B82F6"/>',
    ),
    ReactionMeta(
      key: 'angry',
      label: 'Phẫn nộ',
      color: Color(0xFFEA580C),
      svgBody:
          '<circle cx="12" cy="12" r="11" fill="#EA580C"/>'
          '<path d="M7 8.4l3.3 1.6M17 8.4l-3.3 1.6" stroke="#2D1B06" stroke-width="1.6" stroke-linecap="round"/>'
          '<circle cx="9" cy="11.6" r="1.1" fill="#2D1B06"/>'
          '<circle cx="15" cy="11.6" r="1.1" fill="#2D1B06"/>'
          '<path d="M8.6 16.4c.9-1 2-1.4 3.4-1.4s2.5.4 3.4 1.4" stroke="#2D1B06" stroke-width="1.5" stroke-linecap="round" fill="none"/>',
    ),
  ];

  static ReactionMeta byKey(String? key) {
    if (key == null || key.isEmpty) return all[1];
    final lower = key.trim().toLowerCase();
    return all.firstWhere((e) => e.key == lower, orElse: () => all[1]);
  }
}

/// Render 1 biểu tượng cảm xúc SVG kích thước tùy chọn.
class ReactionIconWidget extends StatelessWidget {
  const ReactionIconWidget(
    this.reactionKey, {
    super.key,
    this.size = 20,
  });

  final String reactionKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    final meta = ReactionCatalog.byKey(reactionKey);
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">${meta.svgBody}</svg>',
      width: size,
      height: size,
    );
  }
}

/// Dải tóm tắt các biểu tượng cảm xúc nhiều nhất + tổng số lượt cảm xúc trên bài viết.
class ReactionSummaryRow extends StatelessWidget {
  const ReactionSummaryRow({
    super.key,
    required this.post,
    this.onTap,
  });

  final CommunityPost post;
  final VoidCallback? onTap;

  List<String> _topReactionKeys() {
    if (post.reactions.isEmpty) {
      return [post.myReaction ?? (post.liked ? 'love' : 'love')];
    }
    final sorted = post.reactions.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (sorted.isEmpty) {
      return [post.myReaction ?? 'love'];
    }
    return sorted.take(3).map((e) => e.key).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    final c = context.scColors;
    final topKeys = post.likes > 0 ? _topReactionKeys() : const <String>[];
    final activeMeta = post.liked ? ReactionCatalog.byKey(post.myReaction) : null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (topKeys.isNotEmpty) ...[
              SizedBox(
                width: topKeys.length == 1 ? 18 : 18 + (topKeys.length - 1) * 13.0,
                height: 18,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (int i = 0; i < topKeys.length; i++)
                      Positioned(
                        left: i * 13.0,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: c.surface, width: 1.4),
                          ),
                          child: ReactionIconWidget(topKeys[i], size: 16),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
            ] else ...[
              SmartCookSvgIcon('heart', size: 15, color: c.textSecondary),
              const SizedBox(width: 5),
            ],
            Text(
              '${post.likes}',
              style: t.caption.copyWith(
                color: activeMeta?.color ?? c.textSecondary,
                fontWeight: post.liked ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nút bấm cảm xúc kiểu Facebook:
/// * Chạm nhanh: bật/tắt cảm xúc.
/// * Nhấn giữ hoặc bấm nút khay cảm xúc bên cạnh: mở thanh 7 cảm xúc
///   (Thích, Yêu thích, Thương thương, Haha, Wow, Buồn, Phẫn nộ).
class PostReactionControl extends StatelessWidget {
  const PostReactionControl({
    super.key,
    required this.post,
    required this.onSelectReaction,
    this.compact = false,
  });

  final CommunityPost post;
  final ValueChanged<String?> onSelectReaction;
  final bool compact;

  Future<void> _openReactionPicker(BuildContext anchorContext) async {
    final renderObject = anchorContext.findRenderObject();
    final overlayObj = Overlay.maybeOf(anchorContext)?.context.findRenderObject();
    if (renderObject is! RenderBox || overlayObj is! RenderBox) {
      await _showFallbackReactionSheet(anchorContext);
      return;
    }

    final targetTopLeft = renderObject.localToGlobal(Offset.zero, ancestor: overlayObj);
    final overlaySize = overlayObj.size;
    final barWidth = 304.0;
    final left = (targetTopLeft.dx - 12).clamp(12.0, (overlaySize.width - barWidth - 12).clamp(12.0, overlaySize.width));
    final preferTop = targetTopLeft.dy - 68;
    final top = preferTop >= 20 ? preferTop : (targetTopLeft.dy + renderObject.size.height + 8);

    final picked = await showGeneralDialog<String>(
      context: anchorContext,
      barrierDismissible: true,
      barrierLabel: 'Chọn cảm xúc',
      barrierColor: Colors.black26,
      transitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (dlgCtx, _, __) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => Navigator.of(dlgCtx).pop(),
            ),
          ),
          Positioned(
            left: left,
            top: top,
            child: Material(
              color: Colors.transparent,
              child: _ReactionTrayCard(
                currentReaction: post.liked ? (post.myReaction ?? 'love') : null,
                onPick: (key) => Navigator.of(dlgCtx).pop(key),
              ),
            ),
          ),
        ],
      ),
    );

    if (picked != null) {
      onSelectReaction(picked);
    }
  }

  Future<void> _showFallbackReactionSheet(BuildContext context) async {
    final c = context.scColors;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: c.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: _ReactionTrayCard(
            currentReaction: post.liked ? (post.myReaction ?? 'love') : null,
            onPick: (key) => Navigator.of(ctx).pop(key),
          ),
        ),
      ),
    );
    if (picked != null) {
      onSelectReaction(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final hasReacted = post.liked;
    final activeMeta = hasReacted ? ReactionCatalog.byKey(post.myReaction) : null;

    return Row(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: InkWell(
            onTap: () => onSelectReaction(null),
            onLongPress: () => _openReactionPicker(context),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (activeMeta != null)
                    ReactionIconWidget(activeMeta.key, size: compact ? 16 : 18)
                  else
                    SmartCookSvgIcon(
                      'heart',
                      size: compact ? 16 : 18,
                      color: c.textSecondary,
                    ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      compact
                          ? (hasReacted ? '${post.likes} ${activeMeta!.label}' : '${post.likes}')
                          : (hasReacted ? activeMeta!.label : 'Cảm xúc'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(
                        color: activeMeta?.color ?? c.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Tooltip(
          message: 'Chọn biểu tượng cảm xúc',
          child: InkWell(
            key: ValueKey('reaction-picker-btn-${post.id}'),
            onTap: () => _openReactionPicker(context),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
              child: SmartCookSvgIcon(
                'chevron-down',
                size: 13,
                color: activeMeta?.color ?? c.textSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReactionTrayCard extends StatelessWidget {
  const _ReactionTrayCard({
    required this.currentReaction,
    required this.onPick,
  });

  final String? currentReaction;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: ReactionCatalog.all.map((meta) {
          final isSelected = currentReaction == meta.key;
          return Tooltip(
            message: meta.label,
            child: InkWell(
              onTap: () => onPick(meta.key),
              borderRadius: BorderRadius.circular(999),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: isSelected ? meta.color.withValues(alpha: 0.18) : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: ReactionIconWidget(meta.key, size: isSelected ? 30 : 27),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
