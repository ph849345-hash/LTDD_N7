import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';

/// Bọc hình ảnh bài viết để hỗ trợ nháy đúp thả tim ❤️ với hiệu ứng tim bung mượt mà,
/// giữ nguyên thao tác chạm đơn (`onTap`) và không cản trở thao tác vuốt / cuộn trang.
class DoubleTapHeartImage extends StatefulWidget {
  const DoubleTapHeartImage({
    super.key,
    required this.child,
    required this.onDoubleTapHeart,
    this.onTap,
    this.borderRadius = BorderRadius.zero,
    this.enabled = true,
    this.heartColor = const Color(0xFFE0245E),
  });

  final Widget child;
  final VoidCallback onDoubleTapHeart;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final bool enabled;
  final Color heartColor;

  @override
  State<DoubleTapHeartImage> createState() => _DoubleTapHeartImageState();
}

class _DoubleTapHeartImageState extends State<DoubleTapHeartImage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;
  bool _showingHeart = false;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.35, end: 1.24).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.24, end: 0.96).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.96, end: 1.04),
        weight: 22,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.04, end: 1.32).chain(CurveTween(curve: Curves.easeIn)),
        weight: 28,
      ),
    ]).animate(_ctrl);

    _opacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeOut)),
        weight: 18,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 54,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeIn)),
        weight: 28,
      ),
    ]).animate(_ctrl);

    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _showingHeart = false);
      }
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _triggerDoubleTap() {
    if (!widget.enabled) return;
    HapticFeedback.lightImpact();
    widget.onDoubleTapHeart();

    final motion = SmartCookMotionScope.of(context);
    if (!motion.enabled) {
      _hideTimer?.cancel();
      setState(() {
        _showingHeart = true;
        _ctrl.value = 0.45;
      });
      _hideTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted) setState(() => _showingHeart = false);
      });
      return;
    }

    setState(() => _showingHeart = true);
    _ctrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    Widget content = Stack(
      alignment: Alignment.center,
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (_showingHeart)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, __) {
                  return Opacity(
                    opacity: _opacity.value.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: _scale.value,
                      child: Center(
                        child: Container(
                          key: const ValueKey('double-tap-heart-overlay'),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: widget.heartColor.withValues(alpha: 0.35),
                                blurRadius: 24,
                                spreadRadius: 2,
                              ),
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.20),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.favorite_rounded,
                            size: 74,
                            color: widget.heartColor,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );

    if (widget.borderRadius != BorderRadius.zero) {
      content = ClipRRect(
        borderRadius: widget.borderRadius,
        child: content,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onDoubleTap: widget.enabled ? _triggerDoubleTap : null,
      child: content,
    );
  }
}
