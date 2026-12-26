import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';

/// Hệ thống sóng động đa tầng **CULINARY FLOW – Dòng Chảy Ẩm Thực**.
///
/// - Vẽ từ 3–4 lớp sóng uốn lượn lệch pha bằng CustomPainter nhẹ (cô lập bằng [RepaintBoundary]
///   để không gây rebuild hoặc làm giật ô nhập liệu).
/// - Tự động đồng bộ bảng màu theo 36 chủ đề (Xanh lá – Mint – Sage – Trắng kem – Vàng kem
///   mặc định, hoặc Sakura / BTS / Blackpink / Dark Mode tương ứng).
/// - Giữ pha sóng chạy liên tục khi chuyển giữa Đăng nhập <-> Đăng ký ([morphProgress]).
/// - Tôn trọng Reduce Motion ([SmartCookMotionScope]) và chế độ tiết kiệm pin ([SmartCookPerformanceMode]).
class CulinaryFlowWaveBackdrop extends StatefulWidget {
  const CulinaryFlowWaveBackdrop({
    super.key,
    required this.child,
    this.morphProgress = 0.0,
    this.bottomFadeToBackground = true,
  });

  final Widget child;

  /// Tiến trình chuyển đổi bố cục: `0.0` (Đăng nhập) -> `1.0` (Đăng ký).
  /// Dùng để nâng nhẹ cao độ/nhịp uốn lượn của dải sóng mà không reset pha chuyển động.
  final double morphProgress;

  /// Phủ lớp chuyển sắc mềm xuống màu nền `c.background` ở mép dưới để giao diện Mobile
  /// hòa mượt vào thẻ form.
  final bool bottomFadeToBackground;

  @override
  State<CulinaryFlowWaveBackdrop> createState() =>
      _CulinaryFlowWaveBackdropState();
}

class _CulinaryFlowWaveBackdropState extends State<CulinaryFlowWaveBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;
  bool _motionEnabled = true;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextMotion = context.scMotion.enabled;
    final perfMode = context.scGlass.performanceMode;
    final targetDuration = perfMode == SmartCookPerformanceMode.powerSaver
        ? const Duration(seconds: 14)
        : const Duration(seconds: 10);
    if (_waveController.duration != targetDuration) {
      final prev = _waveController.value;
      _waveController.duration = targetDuration;
      _waveController.value = prev;
    }
    _motionEnabled = nextMotion;
    if (_motionEnabled) {
      if (!_waveController.isAnimating) {
        _waveController.repeat();
      }
    } else {
      if (_waveController.isAnimating) {
        _waveController.stop();
      }
      // Giữ pha tĩnh cân đối khi bật Reduce Motion
      if (_waveController.value == 0.0) {
        _waveController.value = 0.18;
      }
    }
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final simplified =
        context.scGlass.performanceMode == SmartCookPerformanceMode.powerSaver;

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _waveController,
              builder: (context, _) {
                return CustomPaint(
                  isComplex: true,
                  willChange: _motionEnabled,
                  painter: _CulinaryFlowWavePainter(
                    phase: _waveController.value,
                    morphProgress: widget.morphProgress,
                    colors: c,
                    simplified: simplified,
                    bottomFadeToBackground: widget.bottomFadeToBackground,
                  ),
                );
              },
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _CulinaryFlowWavePainter extends CustomPainter {
  const _CulinaryFlowWavePainter({
    required this.phase,
    required this.morphProgress,
    required this.colors,
    required this.simplified,
    required this.bottomFadeToBackground,
  });

  final double phase;
  final double morphProgress;
  final SmartCookColors colors;
  final bool simplified;
  final bool bottomFadeToBackground;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 1 || size.height <= 1) return;
    final rect = Offset.zero & size;
    final isDark = colors.isDark;

    // 1. Nền dải trời / không gian ẩm thực đồng bộ bảng màu chủ đề (đảm bảo độ tương phản chữ trắng)
    final rawTop = isDark
        ? Color.lerp(colors.background, colors.primaryDeep, 0.72)!
        : Color.lerp(colors.primaryDeep, colors.primary, 0.22)!;
    final topBase = rawTop.computeLuminance() > 0.30
        ? Color.lerp(rawTop, const Color(0xFF14181F), 0.36)!
        : rawTop;
    final rawBottom = isDark
        ? Color.lerp(colors.surface, colors.primary, 0.26)!
        : Color.lerp(colors.primary, colors.secondary, 0.36)!;
    final bottomBase = rawBottom.computeLuminance() > 0.36
        ? Color.lerp(rawBottom, topBase, 0.42)!
        : rawBottom;

    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [topBase, bottomBase],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    // Điểm nhấn ánh sáng ấm nhẹ từ góc trên (vàng kem / trắng kem tinh tế)
    final warmGlowCenter = Offset(
      size.width * (0.82 - 0.08 * morphProgress),
      size.height * 0.14,
    );
    final warmGlowPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          (warmGlowCenter.dx / size.width) * 2 - 1,
          (warmGlowCenter.dy / size.height) * 2 - 1,
        ),
        radius: 0.85,
        colors: [
          Color.lerp(colors.honey, colors.primarySoft, 0.45)!
              .withValues(alpha: isDark ? 0.16 : 0.28),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, warmGlowPaint);

    const tau = math.pi * 2;
    final m = morphProgress.clamp(0.0, 1.0);

    // Xanh lá đậm, xanh sage chuyển tiếp, xanh mint tươi mới & vàng/trắng kem điểm nhấn
    final deepWaveColor = isDark
        ? Color.lerp(colors.primaryDeep, colors.primary, 0.55)!
            .withValues(alpha: 0.58)
        : colors.primaryDeep.withValues(alpha: 0.72);

    final sageWaveColor = isDark
        ? Color.lerp(colors.primary, colors.secondary, 0.50)!
            .withValues(alpha: 0.34)
        : Color.lerp(colors.primary, colors.secondary, 0.52)!
            .withValues(alpha: 0.62);

    final mintWaveColor = isDark
        ? Color.lerp(colors.secondary, colors.primarySoft, 0.35)!
            .withValues(alpha: 0.24)
        : Color.lerp(colors.secondary, colors.primarySoft, 0.64)!
            .withValues(alpha: 0.52);

    final creamWaveColor = isDark
        ? Color.lerp(colors.honey, colors.primarySoft, 0.45)!
            .withValues(alpha: 0.18)
        : Color.lerp(colors.honey, const Color(0xFFFFFDF7), 0.66)!
            .withValues(alpha: 0.40);

    // Lớp sóng 1: Xanh lá đậm chủ đạo (di chuyển thuận pha mượt mà)
    _drawFlowBand(
      canvas: canvas,
      size: size,
      baseYRatio: 0.36 - 0.04 * m,
      amp1: size.height * 0.055,
      amp2: size.height * 0.025,
      freq1: 1.0,
      freq2: 2.0,
      horizontalPhase: phase * tau + 0.35 + m * 0.6,
      verticalBob: math.sin(phase * tau) * size.height * 0.015,
      topColor: deepWaveColor,
      bottomColor: deepWaveColor.withValues(alpha: deepWaveColor.a * 0.65),
      crestStrokeColor:
          Colors.white.withValues(alpha: isDark ? 0.10 : 0.18),
    );

    // Lớp sóng 2: Xanh sage chuyển tiếp (chuyển động ngược pha tạo độ sâu)
    _drawFlowBand(
      canvas: canvas,
      size: size,
      baseYRatio: 0.50 - 0.05 * m,
      amp1: size.height * 0.062,
      amp2: size.height * 0.022,
      freq1: 1.0,
      freq2: 2.0,
      horizontalPhase: -phase * tau + 1.85 - m * 0.5,
      verticalBob: math.cos(phase * tau + 0.8) * size.height * 0.016,
      topColor: sageWaveColor,
      bottomColor:
          Color.lerp(sageWaveColor, mintWaveColor, 0.5)!
              .withValues(alpha: sageWaveColor.a * 0.72),
      crestStrokeColor:
          Colors.white.withValues(alpha: isDark ? 0.12 : 0.22),
    );

    // Lớp sóng 3: Xanh mint tươi mới (nhịp nhanh nhẹ nhàng)
    _drawFlowBand(
      canvas: canvas,
      size: size,
      baseYRatio: 0.64 - 0.06 * m,
      amp1: size.height * 0.052,
      amp2: size.height * 0.020,
      freq1: 1.0,
      freq2: 3.0,
      horizontalPhase: phase * tau * 2.0 + 3.1 + m * 0.8,
      verticalBob: math.sin(phase * tau + 2.2) * size.height * 0.012,
      topColor: mintWaveColor,
      bottomColor: mintWaveColor.withValues(alpha: mintWaveColor.a * 0.55),
      crestStrokeColor:
          Colors.white.withValues(alpha: isDark ? 0.14 : 0.26),
    );

    // Lớp sóng 4: Vàng kem / Trắng kem điểm nhấn ẩm thực (bỏ qua khi Power Saver)
    if (!simplified) {
      _drawFlowBand(
        canvas: canvas,
        size: size,
        baseYRatio: 0.76 - 0.05 * m,
        amp1: size.height * 0.044,
        amp2: size.height * 0.018,
        freq1: 1.0,
        freq2: 2.0,
        horizontalPhase: -phase * tau + 4.4 + m * 0.9,
        verticalBob: math.cos(phase * tau * 2.0) * size.height * 0.010,
        topColor: creamWaveColor,
        bottomColor:
            colors.background.withValues(alpha: isDark ? 0.45 : 0.55),
        crestStrokeColor: Color.lerp(Colors.white, colors.honey, 0.35)!
            .withValues(alpha: isDark ? 0.18 : 0.38),
      );
    }

    // Hòa mép dưới vào màu nền Scaffold để card nổi phía trên cực kỳ tự nhiên
    if (bottomFadeToBackground) {
      final fadeRect = Rect.fromLTWH(
        0,
        size.height * 0.72,
        size.width,
        size.height * 0.28 + 1,
      );
      final fadePaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colors.background.withValues(alpha: 0.0),
            colors.background.withValues(alpha: 0.86),
            colors.background,
          ],
          stops: const [0.0, 0.74, 1.0],
        ).createShader(fadeRect);
      canvas.drawRect(fadeRect, fadePaint);
    }
  }

  void _drawFlowBand({
    required Canvas canvas,
    required Size size,
    required double baseYRatio,
    required double amp1,
    required double amp2,
    required double freq1,
    required double freq2,
    required double horizontalPhase,
    required double verticalBob,
    required Color topColor,
    required Color bottomColor,
    required Color crestStrokeColor,
  }) {
    final w = size.width;
    final h = size.height;
    final baseY = h * baseYRatio + verticalBob;
    const steps = 44;
    const tau = math.pi * 2;

    final path = Path();
    final crest = Path();

    for (int i = 0; i <= steps; i++) {
      final u = i / steps;
      final x = u * w;
      final y = baseY +
          math.sin(u * tau * freq1 + horizontalPhase) * amp1 +
          math.cos(u * tau * freq2 - horizontalPhase * 0.7) * amp2;
      if (i == 0) {
        path.moveTo(x, y);
        crest.moveTo(x, y);
      } else {
        final prevU = (i - 1) / steps;
        final prevX = prevU * w;
        final prevY = baseY +
            math.sin(prevU * tau * freq1 + horizontalPhase) * amp1 +
            math.cos(prevU * tau * freq2 - horizontalPhase * 0.7) * amp2;
        final midX = (prevX + x) * 0.5;
        final midY = (prevY + y) * 0.5;
        path.quadraticBezierTo(prevX, prevY, midX, midY);
        crest.quadraticBezierTo(prevX, prevY, midX, midY);
        if (i == steps) {
          path.lineTo(x, y);
          crest.lineTo(x, y);
        }
      }
    }

    path.lineTo(w, h);
    path.lineTo(0, h);
    path.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, bottomColor],
      ).createShader(Rect.fromLTWH(0, baseY - amp1 - amp2, w, h));
    canvas.drawPath(path, fillPaint);

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..color = crestStrokeColor;
    canvas.drawPath(crest, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _CulinaryFlowWavePainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.morphProgress != morphProgress ||
        oldDelegate.colors != colors ||
        oldDelegate.simplified != simplified ||
        oldDelegate.bottomFadeToBackground != bottomFadeToBackground;
  }
}
