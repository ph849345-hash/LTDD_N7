import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';

enum SmartCookLogoVariant {
  mark,
  full,
  horizontal,
  primary,
  mono,
  monoLight,
}

/// Biểu tượng & Hệ thống Logo chính thức của SmartCook:
/// Sử dụng trực tiếp biểu tượng đại diện chính thức của ứng dụng (`smartcook_app_icon.png`)
/// cho phiên bản màu đầy đủ, đồng bộ animation mở đầu + viền kính Liquid Glass,
/// và cung cấp bản vector đơn sắc ([mono], [monoLight]) tương ứng mũ đầu bếp + mái ấm + đĩa nĩa + lá xanh.
class SmartCookLogo extends StatefulWidget {
  const SmartCookLogo({
    super.key,
    this.variant = SmartCookLogoVariant.full,
    this.size = 42,
    this.subtitle,
    this.titleColor,
    this.subtitleColor,
    this.animatedEntrance = false,
    this.useGlassFrame = false,
  });

  final SmartCookLogoVariant variant;
  final double size;
  final String? subtitle;
  final Color? titleColor;
  final Color? subtitleColor;

  /// Bật chuyển động nhẹ lúc mở đầu (scale/fade + tia sáng lướt qua icon + chữ hiện tiếp nối).
  /// Tự tắt khi Reduce Motion đang bật và chỉ chạy 1 lần mỗi phiên mở màn hình.
  final bool animatedEntrance;

  /// Bổ sung viền sáng kính lỏng & bóng đổ nhẹ quanh icon đại diện.
  final bool useGlassFrame;

  static const String appIconAssetPath =
      'assets/images/branding/smartcook_app_icon.png';

  @override
  State<SmartCookLogo> createState() => _SmartCookLogoState();
}

class _SmartCookLogoState extends State<SmartCookLogo>
    with SingleTickerProviderStateMixin {
  AnimationController? _entranceController;
  bool _hasStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motionEnabled = context.scMotion.enabled;
    if (widget.animatedEntrance && motionEnabled) {
      _entranceController ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 780),
      );
      if (!_hasStarted) {
        _hasStarted = true;
        _entranceController!.forward();
      }
    } else {
      _entranceController?.stop();
    }
  }

  @override
  void dispose() {
    _entranceController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motionEnabled = context.scMotion.enabled;
    final ctrl = _entranceController;

    final isMono = widget.variant == SmartCookLogoVariant.mono ||
        widget.variant == SmartCookLogoVariant.monoLight;

    Widget buildContent(double animValue) {
      final markProgress = Curves.easeOutBack
          .transform((animValue / 0.68).clamp(0.0, 1.0))
          .clamp(0.84, 1.06);
      final markOpacity =
          Curves.easeOut.transform((animValue / 0.45).clamp(0.0, 1.0));
      final sheenSweep = ((animValue - 0.18) / 0.72).clamp(0.0, 1.0);
      final textProgress = Curves.easeOutCubic
          .transform(((animValue - 0.16) / 0.68).clamp(0.0, 1.0));

      final radius = BorderRadius.circular((widget.size * 0.225).clamp(6.0, 28.0));

      Widget markGraphic;
      if (isMono) {
        markGraphic = SizedBox(
          width: widget.size,
          height: widget.size,
          child: CustomPaint(
            painter: SmartCookBrandMarkPainter(
              colors: c,
              mono: true,
              monoLight: widget.variant == SmartCookLogoVariant.monoLight,
              monoColor: widget.titleColor,
            ),
          ),
        );
      } else {
        markGraphic = Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: c.primary.withValues(
                  alpha: widget.useGlassFrame ? 0.26 : (c.isDark ? 0.24 : 0.14),
                ),
                blurRadius: widget.useGlassFrame ? 14 : 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  SmartCookLogo.appIconAssetPath,
                  width: widget.size,
                  height: widget.size,
                  cacheWidth: (widget.size * 2.5).round().clamp(64, 320),
                  cacheHeight: (widget.size * 2.5).round().clamp(64, 320),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => CustomPaint(
                    painter: SmartCookBrandMarkPainter(
                      colors: c,
                      useGlassFrame: widget.useGlassFrame,
                    ),
                  ),
                ),
                if (widget.useGlassFrame)
                  IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.44),
                          width: 1.0,
                        ),
                      ),
                    ),
                  ),
                if (widget.animatedEntrance &&
                    motionEnabled &&
                    sheenSweep > 0.0 &&
                    sheenSweep < 1.0)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _LogoSheenOverlayPainter(progress: sheenSweep),
                    ),
                  ),
              ],
            ),
          ),
        );
      }

      final mark = Opacity(
        opacity: widget.animatedEntrance && motionEnabled ? markOpacity : 1.0,
        child: Transform.scale(
          scale: widget.animatedEntrance && motionEnabled ? markProgress : 1.0,
          child: markGraphic,
        ),
      );

      if (widget.variant == SmartCookLogoVariant.mark || isMono) {
        return mark;
      }

      if (widget.variant == SmartCookLogoVariant.primary) {
        if (widget.subtitle == null || widget.subtitle!.isEmpty) {
          return mark;
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            mark,
            SizedBox(height: (widget.size * 0.14).clamp(6.0, 12.0)),
            _buildSubtitleOnly(t, c, textProgress, motionEnabled),
          ],
        );
      }

      final wordmark = _buildWordmark(c, t, textProgress, motionEnabled);
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark,
          SizedBox(width: (widget.size * 0.25).clamp(8.0, 14.0)),
          wordmark,
        ],
      );
    }

    if (!widget.animatedEntrance || !motionEnabled || ctrl == null) {
      return buildContent(1.0);
    }

    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, __) => buildContent(ctrl.value),
    );
  }

  Widget _buildSubtitleOnly(
    SmartCookTypography t,
    SmartCookColors c,
    double textProgress,
    bool motionEnabled,
  ) {
    Widget sub = Text(
      widget.subtitle!,
      textAlign: TextAlign.center,
      style: t.caption.copyWith(
        fontSize: (widget.size * 0.14).clamp(9.5, 12.5),
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
        color: widget.subtitleColor ?? c.textSecondary,
      ),
    );
    if (widget.animatedEntrance && motionEnabled && textProgress < 1.0) {
      sub = Opacity(opacity: textProgress, child: sub);
    }
    return sub;
  }

  Widget _buildWordmark(
    SmartCookColors c,
    SmartCookTypography t,
    double textProgress,
    bool motionEnabled,
  ) {
    final primaryTextColor = widget.titleColor ?? c.textPrimary;
    final cookAccentColor = widget.titleColor ?? c.primary;
    final fontSize = widget.size * 0.50;
    final subFontSize = (widget.size * 0.23).clamp(9.2, 12.5);

    Widget block = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        RichText(
          text: TextSpan(
            style: t.h2.copyWith(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.55,
              height: 1.05,
              color: primaryTextColor,
            ),
            children: [
              const TextSpan(text: 'Smart'),
              TextSpan(
                text: 'Cook',
                style: TextStyle(color: cookAccentColor),
              ),
            ],
          ),
        ),
        if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            widget.subtitle!,
            style: t.caption.copyWith(
              fontSize: subFontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.05,
              color: widget.subtitleColor ?? c.textSecondary,
            ),
          ),
        ],
      ],
    );

    if (widget.animatedEntrance && motionEnabled && textProgress < 1.0) {
      block = Opacity(
        opacity: textProgress,
        child: Transform.translate(
          offset: Offset((1.0 - textProgress) * 10, 0),
          child: block,
        ),
      );
    }

    return block;
  }
}

class _LogoSheenOverlayPainter extends CustomPainter {
  const _LogoSheenOverlayPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final sweepX = -size.width * 0.4 + progress * size.width * 1.8;
    final rect = Rect.fromLTWH(sweepX - size.width * 0.22, 0, size.width * 0.44, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.transparent,
            Colors.white.withValues(alpha: 0.36),
            Colors.transparent,
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _LogoSheenOverlayPainter old) =>
      (old.progress - progress).abs() > 0.005;
}

/// Vector Painter đồng bộ biểu tượng Mũ đầu bếp + Mái ấm cửa sổ + Dải chữ S + Nĩa + Lá + Ngôi sao AI
/// dùng cho chế độ đơn sắc ([mono], [monoLight]) và fallback khi chưa tải ảnh.
class SmartCookBrandMarkPainter extends CustomPainter {
  const SmartCookBrandMarkPainter({
    required this.colors,
    this.mono = false,
    this.monoLight = false,
    this.monoColor,
    this.useGlassFrame = false,
  });

  final SmartCookColors colors;
  final bool mono;
  final bool monoLight;
  final Color? monoColor;
  final bool useGlassFrame;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    if (side <= 0) return;

    canvas.save();
    canvas.translate((size.width - side) * 0.5, (size.height - side) * 0.5);
    canvas.scale(side / 120.0, side / 120.0);

    final fg = mono
        ? (monoColor ?? (monoLight ? Colors.white : colors.textPrimary))
        : Colors.white;

    if (!mono) {
      final outer = RRect.fromRectAndRadius(
        const Rect.fromLTWH(4, 4, 112, 112),
        const Radius.circular(28),
      );
      canvas.drawRRect(
        outer,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF289F48),
              colors.primary,
              colors.primaryDeep,
            ],
          ).createShader(const Rect.fromLTWH(4, 4, 112, 112)),
      );
      canvas.drawRRect(
        outer.deflate(2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: useGlassFrame ? 0.45 : 0.25),
      );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(6, 6, 108, 108),
          const Radius.circular(26),
        ),
        Paint()
          ..color = fg
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.8,
      );
    }

    final stroke = Paint()
      ..color = fg
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Vòng cung bao quanh & 2 tia sáng AI
    canvas.drawArc(
      const Rect.fromLTWH(19, 25, 76, 70),
      math.pi * 0.85,
      math.pi * 0.85,
      false,
      stroke..strokeWidth = 2.6,
    );
    _drawFourPointSpark(canvas, const Offset(91, 29), 5.6, fg);
    _drawFourPointSpark(canvas, const Offset(95, 41), 3.4, fg);

    // Mũ đầu bếp phía trên
    final hatPath = Path()
      ..moveTo(41, 44)
      ..cubicTo(30, 40, 31, 25, 44, 24)
      ..cubicTo(48, 14, 67, 14, 71, 24)
      ..cubicTo(83, 25, 84, 39, 74, 44)
      ..lineTo(72, 52)
      ..quadraticBezierTo(58, 48, 43, 52)
      ..close();
    canvas.drawPath(hatPath, stroke..strokeWidth = 3.2);

    // Mái nhà & Dải chữ S kết hợp đầu nĩa
    canvas.drawPath(
      Path()
        ..moveTo(79, 60)
        ..lineTo(58, 50)
        ..lineTo(36, 61)
        ..cubicTo(27, 66, 29, 77, 43, 76)
        ..cubicTo(55, 75, 76, 69, 78, 80)
        ..cubicTo(80, 90, 62, 95, 42, 93),
      stroke..strokeWidth = 4.0,
    );

    // Cửa sổ bếp 4 ô ấm áp
    const winColor = 4.2;
    canvas.drawRect(const Rect.fromLTWH(53, 58, winColor, winColor), Paint()..color = fg);
    canvas.drawRect(const Rect.fromLTWH(59, 58, winColor, winColor), Paint()..color = fg);
    canvas.drawRect(const Rect.fromLTWH(53, 64, winColor, winColor), Paint()..color = fg);
    canvas.drawRect(const Rect.fromLTWH(59, 64, winColor, winColor), Paint()..color = fg);

    // Hai chiếc lá tươi bên phải
    canvas.drawPath(
      Path()
        ..moveTo(79, 86)
        ..cubicTo(82, 74, 91, 66, 99, 65)
        ..cubicTo(97, 76, 89, 84, 79, 86)
        ..close(),
      stroke..strokeWidth = 2.6,
    );
    canvas.drawPath(
      Path()
        ..moveTo(81, 95)
        ..cubicTo(86, 87, 93, 83, 99, 82)
        ..cubicTo(96, 90, 90, 94, 81, 95)
        ..close(),
      stroke..strokeWidth = 2.4,
    );

    canvas.restore();
  }

  void _drawFourPointSpark(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final inner = radius * 0.28;
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + inner, center.dy - inner)
      ..lineTo(center.dx + radius, center.dy)
      ..lineTo(center.dx + inner, center.dy + inner)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - inner, center.dy + inner)
      ..lineTo(center.dx - radius, center.dy)
      ..lineTo(center.dx - inner, center.dy - inner)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant SmartCookBrandMarkPainter old) =>
      old.colors != colors ||
      old.mono != mono ||
      old.monoLight != monoLight ||
      old.monoColor != monoColor ||
      old.useGlassFrame != useGlassFrame;
}
