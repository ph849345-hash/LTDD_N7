import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import 'liquid_glass.dart';

class ReactionMeta {
  const ReactionMeta({
    required this.key,
    required this.emoji,
    required this.label,
    required this.color,
  });

  final String key;
  final String emoji;
  final String label;
  final Color color;
}

class ReactionCatalog {
  static const ReactionMeta like = ReactionMeta(
    key: 'like',
    emoji: '👍',
    label: 'Thích',
    color: Color(0xFF1877F2),
  );
  static const ReactionMeta love = ReactionMeta(
    key: 'love',
    emoji: '❤️',
    label: 'Yêu thích',
    color: Color(0xFFE0245E),
  );
  static const ReactionMeta haha = ReactionMeta(
    key: 'haha',
    emoji: '😆',
    label: 'Haha',
    color: Color(0xFFF5A623),
  );
  static const ReactionMeta wow = ReactionMeta(
    key: 'wow',
    emoji: '😮',
    label: 'Wow',
    color: Color(0xFFF5A623),
  );
  static const ReactionMeta sad = ReactionMeta(
    key: 'sad',
    emoji: '😢',
    label: 'Buồn',
    color: Color(0xFF5D87B5),
  );
  static const ReactionMeta angry = ReactionMeta(
    key: 'angry',
    emoji: '😡',
    label: 'Phẫn nộ',
    color: Color(0xFFD94B2B),
  );
  static const ReactionMeta care = ReactionMeta(
    key: 'care',
    emoji: '🥰',
    label: 'Thương thương',
    color: Color(0xFFF59E0B),
  );

  /// 6 biểu tượng chuẩn trên khay nhấn giữ cảm xúc phong cách Facebook.
  static const List<ReactionMeta> all = [
    like,
    love,
    haha,
    wow,
    sad,
    angry,
  ];

  static final Map<String, ReactionMeta> _lookup = {
    for (final item in all) item.key: item,
    care.key: care,
  };

  static ReactionMeta byKey(String? key) {
    if (key == null || key.isEmpty) return love;
    return _lookup[key.toLowerCase()] ?? love;
  }
}

class ReactionIconWidget extends StatelessWidget {
  const ReactionIconWidget(
    this.reactionKey, {
    super.key,
    this.size = 18,
  });

  final String? reactionKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    final meta = ReactionCatalog.byKey(reactionKey);
    return Text(
      meta.emoji,
      style: TextStyle(fontSize: size, height: 1.05),
    );
  }
}

class ReactionSummaryRow extends StatelessWidget {
  const ReactionSummaryRow({
    super.key,
    required this.post,
  });

  final CommunityPost post;

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    final c = context.scColors;
    final total = post.likes;
    if (total <= 0) {
      return Text(
        'Chưa có cảm xúc',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: t.caption,
      );
    }

    final counts = <String, int>{};
    post.reactions.forEach((k, v) {
      if (v > 0) counts[k] = v;
    });
    if (counts.isEmpty) {
      final fallbackKey = (post.myReaction != null && post.myReaction!.isNotEmpty)
          ? post.myReaction!
          : 'love';
      counts[fallbackKey] = total;
    }

    const order = ['like', 'love', 'care', 'haha', 'wow', 'sad', 'angry'];
    final sortedKeys = counts.keys.toList()
      ..sort((a, b) {
        final cmp = (counts[b] ?? 0).compareTo(counts[a] ?? 0);
        if (cmp != 0) return cmp;
        final ia = order.indexOf(a);
        final ib = order.indexOf(b);
        return (ia == -1 ? 99 : ia).compareTo(ib == -1 ? 99 : ib);
      });
    final topKeys = sortedKeys.take(3).toList();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 14.0 + (topKeys.length - 1) * 12.0 + 4,
          height: 20,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (int i = 0; i < topKeys.length; i++)
                Positioned(
                  left: i * 12.0,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: c.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.surface, width: 1.5),
                    ),
                    child: Center(
                      child: ReactionIconWidget(topKeys[i], size: 12),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '$total',
          style: t.caption.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// Nút thả cảm xúc phong cách Facebook:
/// - Nhấn 1 lần: mặc định thả `👍 Thích` nếu chưa có cảm xúc; nếu đã có cảm xúc thì gỡ bỏ.
/// - Nhấn giữ + trượt ngón tay hoặc bấm nút mở rộng: hiện thanh kính nổi 6 biểu tượng
///   (`👍 Thích`, `❤️ Yêu thích`, `😆 Haha`, `😮 Wow`, `😢 Buồn`, `😡 Phẫn nộ`),
///   phóng to biểu tượng đang chọn kèm nhãn nổi và thả tay để chọn.
class PostReactionControl extends StatefulWidget {
  const PostReactionControl({
    super.key,
    required this.post,
    required this.onSelectReaction,
    this.enabled = true,
    this.compact = false,
  });

  final CommunityPost post;
  final ValueChanged<String?> onSelectReaction;
  final bool enabled;
  final bool compact;

  @override
  State<PostReactionControl> createState() => _PostReactionControlState();
}

class _PostReactionControlState extends State<PostReactionControl> {
  final GlobalKey _anchorKey = GlobalKey();
  late final List<GlobalKey> _optionKeys = List.generate(ReactionCatalog.all.length, (_) => GlobalKey());
  OverlayEntry? _overlayEntry;
  final ValueNotifier<int?> _hoveredIndex = ValueNotifier<int?>(null);
  Rect _trayRect = Rect.zero;
  bool _longPressDragActive = false;
  bool _enteredTrayDuringDrag = false;

  @override
  void dispose() {
    _removeOverlay();
    _hoveredIndex.dispose();
    super.dispose();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _hoveredIndex.value = null;
    _longPressDragActive = false;
    _enteredTrayDuringDrag = false;
  }

  void _selectReactionKey(String? reactionKey) {
    if (!widget.enabled) return;
    widget.onSelectReaction(reactionKey);
  }

  void _handlePrimaryTap() {
    if (!widget.enabled) return;
    if (_overlayEntry != null) {
      _removeOverlay();
      return;
    }
    HapticFeedback.selectionClick();
    // Chạm đơn: chưa có cảm xúc -> mặc định 👍 Thích; đã có cảm xúc -> bỏ cảm xúc.
    _selectReactionKey(widget.post.liked ? null : ReactionCatalog.like.key);
  }

  void _toggleTrayFromPickerButton() {
    if (!widget.enabled) return;
    if (_overlayEntry != null) {
      _removeOverlay();
      return;
    }
    _showOverlayTray(fromLongPress: false);
  }

  void _showOverlayTray({required bool fromLongPress}) {
    _overlayEntry?.remove();
    _overlayEntry = null;

    final box = _anchorKey.currentContext?.findRenderObject() as RenderBox?;
    final overlayState = Overlay.maybeOf(context, rootOverlay: true);
    if (box == null || !box.attached || overlayState == null) return;

    final mq = MediaQuery.of(context);
    final screen = mq.size;
    final pad = mq.padding;
    final anchorPos = box.localToGlobal(Offset.zero);
    final anchorRect = anchorPos & box.size;

    final trayWidth = math.min<double>(296.0, math.max<double>(220.0, screen.width - 20.0));
    const double trayHeight = 52.0;

    final left = (anchorRect.left - 4.0)
        .clamp(10.0, math.max<double>(10.0, screen.width - trayWidth - 10.0))
        .toDouble();
    final preferTop = anchorRect.top - trayHeight - 10.0;
    final openBelow = preferTop < (pad.top + 8.0);
    final double top = openBelow
        ? (anchorRect.bottom + 8.0)
            .clamp(
              pad.top + 8.0,
              math.max<double>(pad.top + 8.0, screen.height - pad.bottom - trayHeight - 10.0),
            )
            .toDouble()
        : preferTop;

    _trayRect = Rect.fromLTWH(left, top, trayWidth, trayHeight);
    _longPressDragActive = fromLongPress;
    _enteredTrayDuringDrag = false;
    _hoveredIndex.value = null;

    final entry = OverlayEntry(
      builder: (overlayCtx) {
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  if (!_longPressDragActive) _removeOverlay();
                },
                onPanDown: (_) {
                  if (!_longPressDragActive) _removeOverlay();
                },
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: trayWidth,
              child: _FloatingReactionDock(
                postId: widget.post.id,
                selectedKey: widget.post.liked ? widget.post.myReaction : null,
                openBelow: openBelow,
                hoveredIndex: _hoveredIndex,
                optionKeys: _optionKeys,
                onPick: (pickedKey) {
                  _removeOverlay();
                  _selectReactionKey(pickedKey);
                },
              ),
            ),
          ],
        );
      },
    );

    overlayState.insert(entry);
    _overlayEntry = entry;
  }

  void _updateHoverFromGlobal(Offset globalPos) {
    if (_overlayEntry == null || _trayRect == Rect.zero) return;
    // Cho phép trượt ngón tay rộng theo chiều dọc quanh khay (~72px trên / 46px dưới)
    final verticalActive = globalPos.dy >= _trayRect.top - 72 &&
        globalPos.dy <= _trayRect.bottom + 46;
    final horizontalActive = globalPos.dx >= _trayRect.left - 24 &&
        globalPos.dx <= _trayRect.right + 24;

    if (!verticalActive || !horizontalActive) {
      if (_hoveredIndex.value != null) {
        _hoveredIndex.value = null;
      }
      return;
    }

    _enteredTrayDuringDrag = true;
    int? bestIdx;
    double bestDist = double.infinity;
    for (int i = 0; i < _optionKeys.length; i++) {
      final ro = _optionKeys[i].currentContext?.findRenderObject();
      if (ro is RenderBox && ro.attached) {
        final cx = ro.localToGlobal(ro.size.center(Offset.zero)).dx;
        final d = (globalPos.dx - cx).abs();
        if (d < bestDist) {
          bestDist = d;
          bestIdx = i;
        }
      }
    }
    if (bestIdx == null) {
      const itemCount = 6;
      final innerLeft = _trayRect.left + 8;
      final innerWidth = math.max(1.0, _trayRect.width - 16);
      final slotWidth = innerWidth / itemCount;
      final relX = (globalPos.dx - innerLeft).clamp(0.0, innerWidth - 0.1);
      bestIdx = (relX / slotWidth).floor().clamp(0, itemCount - 1);
    }
    if (_hoveredIndex.value != bestIdx) {
      _hoveredIndex.value = bestIdx;
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final post = widget.post;
    final activeMeta = post.liked ? ReactionCatalog.byKey(post.myReaction) : null;

    return Row(
      key: _anchorKey,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: GestureDetector(
            key: ValueKey('reaction-main-btn-${post.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: _handlePrimaryTap,
            onLongPressStart: (details) {
              if (!widget.enabled) return;
              HapticFeedback.mediumImpact();
              _showOverlayTray(fromLongPress: true);
              _updateHoverFromGlobal(details.globalPosition);
            },
            onLongPressMoveUpdate: (details) {
              if (!widget.enabled) return;
              _updateHoverFromGlobal(details.globalPosition);
            },
            onLongPressEnd: (_) {
              if (!widget.enabled) return;
              final hovered = _hoveredIndex.value;
              if (_enteredTrayDuringDrag && hovered != null) {
                final picked = ReactionCatalog.all[hovered].key;
                _removeOverlay();
                HapticFeedback.lightImpact();
                _selectReactionKey(picked);
              } else {
                // Nếu chỉ nhấn giữ tại chỗ mà chưa trượt qua khay, giữ khay mở để người dùng chạm chọn.
                _longPressDragActive = false;
              }
            },
            onLongPressCancel: () {
              if (_longPressDragActive) {
                _removeOverlay();
              }
            },
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: widget.compact ? 4 : 6,
                horizontal: widget.compact ? 4 : 6,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (activeMeta != null)
                    ReactionIconWidget(activeMeta.key, size: widget.compact ? 15 : 17)
                  else
                    Icon(
                      Icons.thumb_up_alt_outlined,
                      size: widget.compact ? 15 : 17,
                      color: c.textSecondary,
                    ),
                  SizedBox(width: widget.compact ? 4 : 5),
                  Flexible(
                    child: Text(
                      activeMeta != null ? activeMeta.label : 'Thích',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(
                        fontSize: widget.compact ? 11.5 : null,
                        color: activeMeta?.color ?? c.textSecondary,
                        fontWeight: activeMeta != null ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        InkWell(
          key: ValueKey('reaction-picker-btn-${post.id}'),
          onTap: _toggleTrayFromPickerButton,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
            child: Icon(
              Icons.keyboard_arrow_up_rounded,
              size: 15,
              color: c.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _FloatingReactionDock extends StatefulWidget {
  const _FloatingReactionDock({
    required this.postId,
    required this.selectedKey,
    required this.openBelow,
    required this.hoveredIndex,
    required this.optionKeys,
    required this.onPick,
  });

  final String postId;
  final String? selectedKey;
  final bool openBelow;
  final ValueNotifier<int?> hoveredIndex;
  final List<GlobalKey> optionKeys;
  final ValueChanged<String> onPick;

  @override
  State<_FloatingReactionDock> createState() => _FloatingReactionDockState();
}

class _FloatingReactionDockState extends State<_FloatingReactionDock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enterCtrl;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 190),
    );
    _scaleAnim = Tween<double>(begin: 0.86, end: 1.0)
        .chain(CurveTween(curve: Curves.easeOutBack))
        .animate(_enterCtrl);
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0)
        .chain(CurveTween(curve: Curves.easeOut))
        .animate(_enterCtrl);
    _enterCtrl.forward();
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final motion = SmartCookMotionScope.of(context);
    const items = ReactionCatalog.all;

    Widget dock = ValueListenableBuilder<int?>(
      valueListenable: widget.hoveredIndex,
      builder: (ctx, hovered, _) {
        return Material(
          color: Colors.transparent,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.42 : 0.16),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: LiquidGlassBox(
              key: ValueKey('reaction-tray-${widget.postId}'),
              level: LiquidGlassLevel.premium,
              borderRadius: BorderRadius.circular(999),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (int i = 0; i < items.length; i++)
                    _DockEmojiOption(
                      key: widget.optionKeys[i],
                      meta: items[i],
                      isSelected: widget.selectedKey == items[i].key,
                      isHovered: hovered == i,
                      openBelow: widget.openBelow,
                      onHoverChanged: (entering) {
                        if (entering) {
                          widget.hoveredIndex.value = i;
                        } else if (widget.hoveredIndex.value == i) {
                          widget.hoveredIndex.value = null;
                        }
                      },
                      onTap: () => widget.onPick(items[i].key),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (!motion.enabled) return dock;

    return FadeTransition(
      opacity: _fadeAnim,
      child: ScaleTransition(
        alignment: widget.openBelow ? Alignment.topCenter : Alignment.bottomCenter,
        scale: _scaleAnim,
        child: dock,
      ),
    );
  }
}

class _DockEmojiOption extends StatelessWidget {
  const _DockEmojiOption({
    super.key,
    required this.meta,
    required this.isSelected,
    required this.isHovered,
    required this.openBelow,
    required this.onHoverChanged,
    required this.onTap,
  });

  final ReactionMeta meta;
  final bool isSelected;
  final bool isHovered;
  final bool openBelow;
  final ValueChanged<bool> onHoverChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final motion = SmartCookMotionScope.of(context);
    final double scale = isHovered ? 1.42 : (isSelected ? 1.12 : 1.0);
    final double dy = isHovered ? (openBelow ? 6.0 : -8.0) : 0.0;

    return Expanded(
      child: MouseRegion(
        onEnter: (_) => onHoverChanged(true),
        onExit: (_) => onHoverChanged(false),
        cursor: SystemMouseCursors.click,
        child: Tooltip(
          message: meta.label,
          child: Semantics(
            button: true,
            label: meta.label,
            child: InkWell(
              key: ValueKey('reaction-tray-option-${meta.key}'),
              onTap: onTap,
              borderRadius: BorderRadius.circular(999),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AnimatedContainer(
                    duration: motion.ms(130),
                    curve: Curves.easeOutBack,
                    transform: Matrix4.identity()
                      ..translateByDouble(0.0, dy, 0.0, 1.0)
                      ..scaleByDouble(scale, scale, 1.0, 1.0),
                    transformAlignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? meta.color.withValues(alpha: c.isDark ? 0.24 : 0.14)
                          : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: ReactionIconWidget(meta.key, size: 22),
                  ),
                  if (isHovered)
                    Positioned(
                      top: openBelow ? null : -34,
                      bottom: openBelow ? -34 : null,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: c.isDark ? const Color(0xFF1E2420) : const Color(0xFF1B241E),
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            meta.label,
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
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
  }
}
