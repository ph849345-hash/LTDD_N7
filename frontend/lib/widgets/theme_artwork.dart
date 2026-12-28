import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'theme_motifs.dart';

/// Hình minh họa vector nhiều lớp cho từng thẻ chủ đề (dùng CustomPainter).
/// Các chủ đề Challenge & VIP hỗ trợ hiệu ứng chuyển động mượt và tự tắt khi Motion tắt.
class SmartCookThemeArtwork extends StatefulWidget {
  const SmartCookThemeArtwork({
    super.key,
    required this.season,
    required this.palette,
    this.enableMotion = true,
  });

  final SmartCookSeason season;
  final SmartCookColors palette;
  final bool enableMotion;

  @override
  State<SmartCookThemeArtwork> createState() => _SmartCookThemeArtworkState();
}

class _SmartCookThemeArtworkState extends State<SmartCookThemeArtwork>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  void _syncTicker(bool motionEnabled) {
    final shouldAnimate =
        widget.enableMotion && widget.season.requiresUnlock && motionEnabled;
    if (shouldAnimate) {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(seconds: 6),
      );
      if (!_controller!.isAnimating) {
        _controller!.repeat(reverse: true);
      }
    } else if (_controller != null && _controller!.isAnimating) {
      _controller!.stop();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motionEnabled = context.scMotion.enabled;
    _syncTicker(motionEnabled);

    final ctrl = _controller;
    if (!widget.enableMotion ||
        !widget.season.requiresUnlock ||
        !motionEnabled ||
        ctrl == null) {
      return RepaintBoundary(
        child: CustomPaint(
          painter: _ThemeArtworkPainter(
            season: widget.season,
            palette: widget.palette,
            phase: 0.5,
          ),
          child: const SizedBox.expand(),
        ),
      );
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: ctrl,
        builder: (_, __) => CustomPaint(
          painter: _ThemeArtworkPainter(
            season: widget.season,
            palette: widget.palette,
            phase: ctrl.value,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _ThemeArtworkPainter extends CustomPainter {
  _ThemeArtworkPainter({
    required this.season,
    required this.palette,
    this.phase = 0.5,
  });

  final SmartCookSeason season;
  final SmartCookColors palette;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Nền gradient nhiều lớp sâu hơn đối với chủ đề VIP
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: season.isVipTier
            ? [
                palette.primarySoft,
                Color.lerp(palette.surfaceSecondary, palette.secondary, palette.isDark ? 0.16 : 0.10)!,
                Color.lerp(palette.background, palette.accent, palette.isDark ? 0.10 : 0.08)!,
              ]
            : [
                palette.primarySoft,
                palette.surfaceSecondary,
              ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    switch (season) {
      case SmartCookSeason.sakura:
        _paintSakura(canvas, w, h);
        break;
      case SmartCookSeason.classic:
        _paintClassicLeaves(canvas, w, h);
        break;
      case SmartCookSeason.spring:
        _paintSpringCircles(canvas, w, h);
        break;
      case SmartCookSeason.summer:
        _paintSummerWaves(canvas, w, h);
        break;
      case SmartCookSeason.autumn:
        _paintAutumnHoney(canvas, w, h);
        break;
      case SmartCookSeason.winter:
        _paintWinterMinimal(canvas, w, h);
        break;
      case SmartCookSeason.harvestSeason:
        _paintHarvestSeason(canvas, w, h);
        break;
      case SmartCookSeason.countryItaly:
        _paintCountryItaly(canvas, w, h);
        break;
      case SmartCookSeason.festivalTet:
        _paintFestivalTet(canvas, w, h);
        break;
      default:
        ThemeMotifPainter.paintVipOrSpecial(
          canvas,
          w,
          h,
          motif: season.motifKind,
          palette: palette,
          phase: phase,
          ambientOnly: false,
        );
        break;
    }
  }

  void _paintSakura(Canvas canvas, double w, double h) {
    // Vòng tròn mềm trang trí góc
    canvas.drawCircle(
      Offset(w * 0.18, h * 0.25),
      w * 0.22,
      Paint()..color = palette.primary.withValues(alpha: 0.10),
    );
    canvas.drawCircle(
      Offset(w * 0.85, h * 0.78),
      w * 0.26,
      Paint()..color = palette.accent.withValues(alpha: 0.14),
    );
    // Vẽ hoa anh đào 5 cánh nhẹ nhàng
    _drawBlossom(canvas, Offset(w * 0.78, h * 0.24), w * 0.10, palette.primary.withValues(alpha: 0.26));
    _drawBlossom(canvas, Offset(w * 0.26, h * 0.68), w * 0.08, palette.accent.withValues(alpha: 0.30));
    _drawBlossom(canvas, Offset(w * 0.56, h * 0.18), w * 0.055, palette.primary.withValues(alpha: 0.20));
  }

  void _drawBlossom(Canvas canvas, Offset center, double radius, Color color) {
    final petalPaint = Paint()..color = color;
    for (int i = 0; i < 5; i++) {
      final angle = (i * 72) * math.pi / 180;
      final px = center.dx + math.cos(angle) * radius * 0.62;
      final py = center.dy + math.sin(angle) * radius * 0.62;
      canvas.drawCircle(Offset(px, py), radius * 0.45, petalPaint);
    }
    canvas.drawCircle(
      center,
      radius * 0.26,
      Paint()..color = palette.honey.withValues(alpha: 0.85),
    );
  }

  void _paintClassicLeaves(Canvas canvas, double w, double h) {
    // Thiên Nhiên Xanh: Mặt trời vàng nắng + đồi xanh rừng + gợn nước xanh trời
    canvas.drawCircle(
      Offset(w * 0.22, h * 0.26),
      w * 0.11,
      Paint()..color = palette.honey.withValues(alpha: 0.48),
    );
    canvas.drawCircle(
      Offset(w * 0.78, h * 0.22),
      w * 0.08,
      Paint()..color = palette.secondary.withValues(alpha: 0.22),
    );
    final hill1 = Path()
      ..moveTo(0, h * 0.68)
      ..quadraticBezierTo(w * 0.30, h * 0.48, w * 0.62, h * 0.66)
      ..quadraticBezierTo(w * 0.84, h * 0.76, w, h * 0.60)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill1, Paint()..color = palette.primary.withValues(alpha: 0.18));
    final hill2 = Path()
      ..moveTo(0, h * 0.82)
      ..quadraticBezierTo(w * 0.42, h * 0.68, w, h * 0.80)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill2, Paint()..color = palette.primary.withValues(alpha: 0.28));
  }

  void _paintSpringCircles(Canvas canvas, double w, double h) {
    // Xuân Thảo Mộc: Bạc hà + nụ hồng phấn + lá xuân mềm
    canvas.drawCircle(
      Offset(w * 0.76, h * 0.28),
      w * 0.22,
      Paint()..color = palette.sakura.withValues(alpha: 0.22),
    );
    canvas.drawCircle(
      Offset(w * 0.24, h * 0.72),
      w * 0.24,
      Paint()..color = palette.primary.withValues(alpha: 0.20),
    );
    canvas.drawCircle(
      Offset(w * 0.66, h * 0.74),
      w * 0.12,
      Paint()..color = palette.peach.withValues(alpha: 0.28),
    );
    final stemPaint = Paint()
      ..color = palette.olive.withValues(alpha: 0.45)
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final stem = Path()
      ..moveTo(w * 0.08, h * 0.86)
      ..quadraticBezierTo(w * 0.32, h * 0.48, w * 0.78, h * 0.22);
    canvas.drawPath(stem, stemPaint);
    canvas.drawCircle(
      Offset(w * 0.78, h * 0.22),
      5,
      Paint()..color = palette.sakura,
    );
  }

  void _paintSummerWaves(Canvas canvas, double w, double h) {
    // Mặt trời mật ong dịu
    canvas.drawCircle(
      Offset(w * 0.22, h * 0.24),
      w * 0.12,
      Paint()..color = palette.honey.withValues(alpha: 0.45),
    );
    // Sóng nước xanh ngọc nhiều lớp
    final wave1 = Path()
      ..moveTo(0, h * 0.60)
      ..quadraticBezierTo(w * 0.28, h * 0.46, w * 0.56, h * 0.60)
      ..quadraticBezierTo(w * 0.80, h * 0.72, w, h * 0.56)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(wave1, Paint()..color = palette.primary.withValues(alpha: 0.20));

    final wave2 = Path()
      ..moveTo(0, h * 0.75)
      ..quadraticBezierTo(w * 0.35, h * 0.64, w * 0.70, h * 0.78)
      ..quadraticBezierTo(w * 0.88, h * 0.84, w, h * 0.74)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(wave2, Paint()..color = palette.primary.withValues(alpha: 0.32));
  }

  void _paintAutumnHoney(Canvas canvas, double w, double h) {
    // Đèn lồng / giọt mật ong ấm áp
    canvas.drawCircle(
      Offset(w * 0.25, h * 0.25),
      w * 0.16,
      Paint()..color = palette.honey.withValues(alpha: 0.24),
    );
    canvas.drawCircle(
      Offset(w * 0.82, h * 0.78),
      w * 0.22,
      Paint()..color = palette.accent.withValues(alpha: 0.22),
    );
    // Đèn nhỏ ấm góc trên
    for (final pos in [Offset(w * 0.62, h * 0.20), Offset(w * 0.78, h * 0.28)]) {
      canvas.drawLine(
        Offset(pos.dx, 0),
        pos,
        Paint()
          ..color = palette.brown.withValues(alpha: 0.35)
          ..strokeWidth = 1.4,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(pos.dx, pos.dy + 7), width: 13, height: 17),
        Paint()..color = palette.accent.withValues(alpha: 0.70),
      );
    }
  }

  void _paintWinterMinimal(Canvas canvas, double w, double h) {
    // Xanh Rêu Tối Giản: Đường đồng mức địa hình + vòng đồng cổ điển + mảng rêu
    final topoPaint = Paint()
      ..color = palette.primary.withValues(alpha: 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    for (int i = 0; i < 4; i++) {
      final path = Path()
        ..moveTo(0, h * (0.20 + i * 0.14))
        ..quadraticBezierTo(w * 0.35, h * (0.10 + i * 0.14), w * 0.70, h * (0.24 + i * 0.12))
        ..lineTo(w, h * (0.18 + i * 0.12));
      canvas.drawPath(path, topoPaint);
    }

    final ringPaint = Paint()
      ..color = palette.brown.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(Offset(w * 0.78, h * 0.30), w * 0.18, ringPaint);
    canvas.drawCircle(Offset(w * 0.78, h * 0.30), w * 0.28, ringPaint);
    canvas.drawCircle(
      Offset(w * 0.78, h * 0.30),
      w * 0.08,
      Paint()..color = palette.accent.withValues(alpha: 0.38),
    );
  }

  void _paintHarvestSeason(Canvas canvas, double w, double h) {
    final shift = math.sin(phase * math.pi * 2) * 4.0;
    canvas.drawCircle(
      Offset(w * 0.80, h * 0.22 + shift * 0.3),
      w * 0.16,
      Paint()..color = palette.accent.withValues(alpha: 0.28),
    );
    final hill = Path()
      ..moveTo(0, h * 0.70)
      ..quadraticBezierTo(w * 0.42, h * 0.56 + shift * 0.25, w, h * 0.68)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill, Paint()..color = palette.primary.withValues(alpha: 0.22));
    final meadow = Path()
      ..moveTo(0, h * 0.82)
      ..quadraticBezierTo(w * 0.55, h * 0.74 - shift * 0.2, w, h * 0.84)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(meadow, Paint()..color = palette.secondary.withValues(alpha: 0.22));
    for (int i = 0; i < 3; i++) {
      final bx = w * (0.20 + i * 0.16);
      final tipX = bx + 6 + shift * 0.6;
      canvas.drawLine(
        Offset(bx, h * 0.90),
        Offset(tipX, h * 0.50),
        Paint()
          ..color = palette.primaryDeep.withValues(alpha: 0.42)
          ..strokeWidth = 1.6,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(tipX, h * 0.53), width: 6, height: 11),
        Paint()..color = palette.accent.withValues(alpha: 0.65),
      );
    }
  }

  void _paintCountryItaly(Canvas canvas, double w, double h) {
    final wave = math.sin(phase * math.pi * 2) * 3.5;
    canvas.drawCircle(
      Offset(w * 0.22, h * 0.25 + wave * 0.2),
      w * 0.13,
      Paint()..color = palette.accent.withValues(alpha: 0.48),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.30, h * 0.17), width: 12, height: 7),
      Paint()..color = palette.secondary.withValues(alpha: 0.55),
    );
    final archPaint = Paint()
      ..color = palette.primary.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(Offset(w * 0.78, h * 0.28), w * 0.16, archPaint);
    final sea = Path()
      ..moveTo(0, h * 0.68)
      ..quadraticBezierTo(w * 0.35, h * 0.58 + wave, w * 0.68, h * 0.70)
      ..quadraticBezierTo(w * 0.85, h * 0.76 - wave, w, h * 0.66)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(sea, Paint()..color = palette.primary.withValues(alpha: 0.26));
  }

  void _paintFestivalTet(Canvas canvas, double w, double h) {
    final sway = math.sin(phase * math.pi * 2) * 3.5;
    final spots = [
      (x: w * 0.24, y: h * 0.28, r: 12.0),
      (x: w * 0.76, y: h * 0.32, r: 14.0),
    ];
    for (final s in spots) {
      final lx = s.x + sway;
      canvas.drawLine(
        Offset(s.x, 0),
        Offset(lx, s.y - s.r),
        Paint()
          ..color = palette.accent.withValues(alpha: 0.55)
          ..strokeWidth = 1.4,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(lx, s.y), width: s.r * 1.9, height: s.r * 2.2),
        Paint()..color = palette.accent.withValues(alpha: 0.20),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(lx, s.y), width: s.r * 1.35, height: s.r * 1.75),
        Paint()..color = palette.primary.withValues(alpha: 0.62),
      );
      canvas.drawLine(
        Offset(lx, s.y + s.r),
        Offset(lx + sway * 0.4, s.y + s.r + 10),
        Paint()
          ..color = palette.accent.withValues(alpha: 0.68)
          ..strokeWidth = 1.5,
      );
    }
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.80),
      w * 0.24,
      Paint()..color = palette.primary.withValues(alpha: 0.14),
    );
  }

  @override
  bool shouldRepaint(covariant _ThemeArtworkPainter oldDelegate) =>
      oldDelegate.season != season ||
      oldDelegate.palette != palette ||
      (oldDelegate.phase - phase).abs() > 0.005;
}

/// Họa tiết nền hữu cơ nhẹ nhàng cho Hero Banner trang chủ.
class SmartCookOrganicBackdrop extends StatelessWidget {
  const SmartCookOrganicBackdrop({super.key, required this.colors});
  final SmartCookColors colors;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _OrganicBackdropPainter(colors),
      child: const SizedBox.expand(),
    );
  }
}

class _OrganicBackdropPainter extends CustomPainter {
  _OrganicBackdropPainter(this.c);
  final SmartCookColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawCircle(
      Offset(w * 0.90, h * 0.18),
      h * 0.45,
      Paint()..color = Colors.white.withValues(alpha: c.isDark ? 0.06 : 0.10),
    );
    canvas.drawCircle(
      Offset(w * 0.75, h * 0.88),
      h * 0.32,
      Paint()..color = c.honey.withValues(alpha: 0.16),
    );
  }

  @override
  bool shouldRepaint(covariant _OrganicBackdropPainter oldDelegate) =>
      oldDelegate.c != c;
}
