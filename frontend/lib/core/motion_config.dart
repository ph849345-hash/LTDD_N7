import 'package:flutter/material.dart';

/// Dữ liệu cấu hình chuyển động tập trung cho toàn ứng dụng SmartCook.
/// Tự động đồng bộ giữa công tắc cài đặt của người dùng và cài đặt
/// AccessibilityFeatures.disableAnimations của hệ điều hành.
@immutable
class SmartCookMotionData {
  const SmartCookMotionData({
    required this.userEnabled,
    required this.systemDisableAnimations,
  });

  final bool userEnabled;
  final bool systemDisableAnimations;

  /// Chuyển động chỉ chạy khi người dùng bật VÀ hệ điều hành không yêu cầu giảm chuyển động.
  bool get enabled => userEnabled && !systemDisableAnimations;

  Duration duration(Duration normal) => enabled ? normal : Duration.zero;

  Duration ms(int milliseconds) =>
      enabled ? Duration(milliseconds: milliseconds) : Duration.zero;

  Curve curve(Curve normal) => enabled ? normal : Curves.linear;

  @override
  bool operator ==(Object other) =>
      other is SmartCookMotionData &&
      other.userEnabled == userEnabled &&
      other.systemDisableAnimations == systemDisableAnimations;

  @override
  int get hashCode => Object.hash(userEnabled, systemDisableAnimations);
}

/// Scope cung cấp cấu hình chuyển động xuống toàn bộ cây widget.
class SmartCookMotionScope extends InheritedWidget {
  const SmartCookMotionScope({
    super.key,
    required this.data,
    required super.child,
  });

  final SmartCookMotionData data;

  static SmartCookMotionData of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SmartCookMotionScope>();
    final sysDisable = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (scope != null) {
      return SmartCookMotionData(
        userEnabled: scope.data.userEnabled,
        systemDisableAnimations: sysDisable || scope.data.systemDisableAnimations,
      );
    }
    return SmartCookMotionData(
      userEnabled: true,
      systemDisableAnimations: sysDisable,
    );
  }

  /// Đọc cấu hình chuyển động mà KHÔNG đăng ký phụ thuộc InheritedElement
  /// (an toàn tuyệt đối khi gọi bên trong callback `onPressed` / `onTap`).
  static SmartCookMotionData read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<SmartCookMotionScope>();
    final mqWidget = context.getElementForInheritedWidgetOfExactType<MediaQuery>()?.widget;
    final sysDisable = mqWidget is MediaQuery ? mqWidget.data.disableAnimations : false;
    if (scope != null) {
      return SmartCookMotionData(
        userEnabled: scope.data.userEnabled,
        systemDisableAnimations: sysDisable || scope.data.systemDisableAnimations,
      );
    }
    return SmartCookMotionData(
      userEnabled: true,
      systemDisableAnimations: sysDisable,
    );
  }

  @override
  bool updateShouldNotify(SmartCookMotionScope oldWidget) => data != oldWidget.data;
}

extension SmartCookMotionContext on BuildContext {
  SmartCookMotionData get scMotion => SmartCookMotionScope.of(this);
}

/// Hiệu ứng xuất hiện Fade + Slide nhẹ cho Card / Section khi bật chuyển động.
/// Khi tắt chuyển động, hiển thị ngay lập tức không chạy animation thừa.
class SmartCookReveal extends StatefulWidget {
  const SmartCookReveal({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.offsetY = 12,
  });

  final Widget child;
  final int delayMs;
  final double offsetY;

  @override
  State<SmartCookReveal> createState() => _SmartCookRevealState();
}

class _SmartCookRevealState extends State<SmartCookReveal>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _opacity;
  Animation<Offset>? _slide;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final motion = context.scMotion;
    if (!motion.enabled) return;

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    final curved = CurvedAnimation(parent: _controller!, curve: Curves.easeOutCubic);
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY / 40),
      end: Offset.zero,
    ).animate(curved);

    if (widget.delayMs > 0) {
      Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
        if (mounted) _controller?.forward();
      });
    } else {
      _controller!.forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = context.scMotion;
    if (!motion.enabled || _controller == null || _opacity == null || _slide == null) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity!,
      child: SlideTransition(
        position: _slide!,
        child: widget.child,
      ),
    );
  }
}

/// Điều hướng trang tôn trọng cài đặt bật/tắt hiệu ứng chuyển động.
Route<T> smartCookPageRoute<T>(BuildContext context, Widget page) {
  final motion = SmartCookMotionScope.read(context);
  if (!motion.enabled) {
    return PageRouteBuilder<T>(
      pageBuilder: (_, __, ___) => page,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }
  return MaterialPageRoute<T>(builder: (_) => page);
}
