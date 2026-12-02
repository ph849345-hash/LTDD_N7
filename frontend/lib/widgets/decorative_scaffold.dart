import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';

// ═══════════════════════════════════════════════════════════════════
// DecorativeScaffold — Wrapper đặt họa tiết trang trí theo chủ đề
// phía sau nội dung. Thay thế Scaffold bình thường trên mọi màn hình
// chính để có lớp background decorative riêng theo mùa.
// ═══════════════════════════════════════════════════════════════════

class DecorativeScaffold extends StatelessWidget {
  const DecorativeScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.backgroundColor,
    // Điều chỉnh độ hiển thị họa tiết (0.0 – 1.0)
    this.decorationOpacity = 1.0,
    // Cho phép tắt họa tiết trên màn hình quá dày đặc nội dung
    this.showDecoration = true,
    this.resizeToAvoidBottomInset = true,
    this.extendBodyBehindAppBar = false,
    this.extendBody = false,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Color? backgroundColor;
  final double decorationOpacity;
  final bool showDecoration;
  final bool resizeToAvoidBottomInset;
  final bool extendBodyBehindAppBar;
  final bool extendBody;

  @override
  Widget build(BuildContext context) {
    final palette = context.scColors;
    final season = _seasonFromPalette(palette);

    return Scaffold(
      backgroundColor: backgroundColor ?? palette.background,
      appBar: appBar,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      extendBodyBehindAppBar: extendBodyBehindAppBar,
      extendBody: extendBody,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Lớp 1: nền màu chủ đề
          Positioned.fill(child: ColoredBox(color: palette.background)),

          // Lớp 2: họa tiết trang trí theo mùa (phía sau nội dung)
          if (showDecoration)
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: decorationOpacity,
                  child: AnimatedThemeDecoration(
                    season: season,
                    palette: palette,
                  ),
                ),
              ),
            ),

          // Lớp 3: nội dung thực
          Positioned.fill(child: body),
        ],
      ),
    );
  }

  /// Suy ngược Season từ màu primary của palette — không cần truyền
  /// Season riêng để giữ API đơn giản.
  static SmartCookSeason _seasonFromPalette(SmartCookColors p) {
    final hex = p.primary.toARGB32() & 0xFFFFFF;
    // Classic: #1A6B42  Spring: #4ABFA0  Winter: #5C6B45
    // Sakura: #B13D66   Summer: #20756D  Autumn: #B3682D
    if (hex == 0xB13D66 || hex == 0xE193AE) return SmartCookSeason.sakura;
    if (hex == 0xB3682D || hex == 0xD6AD84) return SmartCookSeason.autumn;
    if (hex == 0x20756D || hex == 0x7EC4BA) return SmartCookSeason.summer;
    if (hex == 0x4ABFA0 || hex == 0x7ED4B8) return SmartCookSeason.spring;
    if (hex == 0x5C6B45 || hex == 0x9BAD7C) return SmartCookSeason.winter;
    // classic (default + dark variant)
    return SmartCookSeason.classic;
  }
}

// ═══════════════════════════════════════════════════════════════════
// AnimatedThemeDecoration — Wrapper thêm chuyển động nhẹ cho họa tiết
// ═══════════════════════════════════════════════════════════════════

class AnimatedThemeDecoration extends StatefulWidget {
  const AnimatedThemeDecoration({
    super.key,
    required this.season,
    required this.palette,
  });

  final SmartCookSeason season;
  final SmartCookColors palette;

  @override
  State<AnimatedThemeDecoration> createState() =>
      _AnimatedThemeDecorationState();
}

class _AnimatedThemeDecorationState extends State<AnimatedThemeDecoration>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.0, end: 1.0)
        .chain(CurveTween(curve: Curves.easeInOut))
        .animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = context.scMotion;

    // Khi motion tắt, vẽ tĩnh — không chạy AnimatedBuilder
    if (!motion.enabled) {
      return CustomPaint(
        painter: _FullScreenDecorationPainter(
          season: widget.season,
          palette: widget.palette,
          animValue: 0.5,
        ),
        child: const SizedBox.expand(),
      );
    }

    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => CustomPaint(
        painter: _FullScreenDecorationPainter(
          season: widget.season,
          palette: widget.palette,
          animValue: _anim.value,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// _FullScreenDecorationPainter — CustomPainter vẽ họa tiết toàn màn
// Alpha thấp (0.06–0.18) để không che nội dung.
// ═══════════════════════════════════════════════════════════════════

class _FullScreenDecorationPainter extends CustomPainter {
  _FullScreenDecorationPainter({
    required this.season,
    required this.palette,
    required this.animValue, // 0.0 → 1.0 oscillating
  });

  final SmartCookSeason season;
  final SmartCookColors palette;
  final double animValue;

  @override
  void paint(Canvas canvas, Size size) {
    switch (season) {
      case SmartCookSeason.classic:
        _paintClassicNature(canvas, size);
      case SmartCookSeason.sakura:
        _paintSakura(canvas, size);
      case SmartCookSeason.spring:
        _paintSpringHerb(canvas, size);
      case SmartCookSeason.summer:
        _paintSummerOcean(canvas, size);
      case SmartCookSeason.autumn:
        _paintAutumnHoney(canvas, size);
      case SmartCookSeason.winter:
        _paintMossMinimal(canvas, size);
    }
  }

  // ─── Helpers ────────────────────────────────────────────────────

  Paint _fill(Color c, double alpha) =>
      Paint()..color = c.withValues(alpha: alpha);

  Paint _stroke(Color c, double alpha, double width) => Paint()
    ..color = c.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  /// Offset lướt nhẹ theo animValue (±maxPx)
  double _sway(double maxPx) =>
      math.sin(animValue * math.pi) * maxPx;

  // ─── 1. Classic — Forest hills + sky + sun + ripples ────────────
  void _paintClassicNature(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = palette;

    // Mặt trời góc trên trái
    final sunY = h * 0.08 + _sway(4);
    canvas.drawCircle(
      Offset(w * 0.12, sunY),
      w * 0.09,
      _fill(c.honey, palette.isDark ? 0.14 : 0.22),
    );
    // Vầng sáng mặt trời
    canvas.drawCircle(
      Offset(w * 0.12, sunY),
      w * 0.14,
      _fill(c.honey, 0.07),
    );

    // Mây bồng bềnh góc trên phải
    final cloudX = w * 0.75 + _sway(6);
    final cloudY = h * 0.07;
    for (final d in [0.0, 0.08, 0.16, 0.24]) {
      canvas.drawCircle(
        Offset(cloudX + w * d, cloudY),
        w * (0.055 - d * 0.004),
        _fill(c.secondary, 0.11),
      );
    }

    // Đồi/đường chân trời — làn sóng đồi
    final hill1 = Path()
      ..moveTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.25, h * 0.60, w * 0.50, h * 0.72)
      ..quadraticBezierTo(w * 0.75, h * 0.84, w, h * 0.70)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill1, _fill(c.primary, palette.isDark ? 0.09 : 0.11));

    final hill2 = Path()
      ..moveTo(0, h * 0.86)
      ..quadraticBezierTo(w * 0.30, h * 0.74, w * 0.60, h * 0.84)
      ..quadraticBezierTo(w * 0.80, h * 0.90, w, h * 0.82)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill2, _fill(c.primary, palette.isDark ? 0.14 : 0.17));

    // Gợn nước dưới cùng
    for (int i = 0; i < 3; i++) {
      final yOffset = _sway(3 - i.toDouble());
      final ripple = Path()
        ..moveTo(w * 0.1, h * (0.90 + i * 0.03) + yOffset)
        ..quadraticBezierTo(
          w * 0.4,
          h * (0.87 + i * 0.03) + yOffset,
          w * 0.7,
          h * (0.90 + i * 0.03) + yOffset,
        );
      canvas.drawPath(ripple, _stroke(c.teal, 0.10, 1.4));
    }
  }

  // ─── 2. Sakura — Petals + branch silhouette ─────────────────────
  void _paintSakura(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = palette;

    // Cành anh đào góc trên phải
    final branchPaint = _stroke(c.brown, 0.18, 1.8);
    final branch = Path()
      ..moveTo(w, h * 0.0)
      ..quadraticBezierTo(w * 0.75, h * 0.08, w * 0.60, h * 0.18)
      ..quadraticBezierTo(w * 0.50, h * 0.26, w * 0.44, h * 0.34);
    canvas.drawPath(branch, branchPaint);

    // Cành nhỏ
    final branch2 = Path()
      ..moveTo(w * 0.70, h * 0.11)
      ..quadraticBezierTo(w * 0.78, h * 0.20, w * 0.82, h * 0.28);
    canvas.drawPath(branch2, branchPaint);

    // Hoa anh đào lớn
    final blossoms = [
      (Offset(w * 0.80, h * 0.09 + _sway(5)), w * 0.055),
      (Offset(w * 0.65, h * 0.19 + _sway(4)), w * 0.045),
      (Offset(w * 0.50, h * 0.30 + _sway(3)), w * 0.040),
      (Offset(w * 0.86, h * 0.26 + _sway(5)), w * 0.038),
      (Offset(w * 0.14, h * 0.78 + _sway(4)), w * 0.042),
      (Offset(w * 0.26, h * 0.86 + _sway(3)), w * 0.034),
    ];
    for (final (center, r) in blossoms) {
      _drawBlossom(canvas, center, r, c.primary.withValues(alpha: 0.22),
          c.honey.withValues(alpha: 0.80));
    }

    // Cánh hoa rơi rải rác
    final petals = [
      Offset(w * 0.30, h * 0.14 + _sway(8)),
      Offset(w * 0.44, h * 0.08 + _sway(6)),
      Offset(w * 0.56, h * 0.42 + _sway(7)),
      Offset(w * 0.18, h * 0.52 + _sway(5)),
      Offset(w * 0.90, h * 0.60 + _sway(9)),
    ];
    for (final p in petals) {
      _drawPetal(canvas, p, w * 0.016, c.primary.withValues(alpha: 0.14));
    }
  }

  void _drawBlossom(Canvas canvas, Offset center, double r, Color petalColor,
      Color coreColor) {
    for (int i = 0; i < 5; i++) {
      final angle = (i * 72 - 18) * math.pi / 180;
      final px = center.dx + math.cos(angle) * r * 0.65;
      final py = center.dy + math.sin(angle) * r * 0.65;
      canvas.drawCircle(Offset(px, py), r * 0.50, Paint()..color = petalColor);
    }
    canvas.drawCircle(center, r * 0.28, Paint()..color = coreColor);
  }

  void _drawPetal(Canvas canvas, Offset center, double r, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r * 1.6)
      ..quadraticBezierTo(
          center.dx + r * 1.0, center.dy, center.dx, center.dy + r * 1.6)
      ..quadraticBezierTo(
          center.dx - r * 1.0, center.dy, center.dx, center.dy - r * 1.6)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  // ─── 3. Spring Herb — Mint branches + blush buds ─────────────────
  void _paintSpringHerb(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = palette;

    // Cành lá mùa xuân góc trên trái
    final stemPaint = _stroke(c.olive, 0.20, 1.6);
    final stem = Path()
      ..moveTo(0, h * 0.0)
      ..quadraticBezierTo(w * 0.08, h * 0.12, w * 0.18, h * 0.22)
      ..quadraticBezierTo(w * 0.24, h * 0.32, w * 0.22, h * 0.42);
    canvas.drawPath(stem, stemPaint);

    // Lá nhỏ dọc cành
    final leaves = [
      (Offset(w * 0.10, h * 0.14 + _sway(4)), -0.5),
      (Offset(w * 0.15, h * 0.22 + _sway(3)), 0.4),
      (Offset(w * 0.19, h * 0.31 + _sway(5)), -0.6),
    ];
    for (final (pos, angle) in leaves) {
      _drawLeaf(canvas, pos, w * 0.028, angle,
          c.primary.withValues(alpha: 0.18));
    }

    // Nụ hoa hồng phấn
    final buds = [
      Offset(w * 0.08, h * 0.10 + _sway(5)),
      Offset(w * 0.21, h * 0.19 + _sway(4)),
    ];
    for (final bud in buds) {
      canvas.drawCircle(bud, w * 0.022, _fill(c.sakura, 0.22));
      canvas.drawCircle(bud, w * 0.012, _fill(c.peach, 0.40));
    }

    // Cành góc dưới phải
    final stem2 = Path()
      ..moveTo(w, h)
      ..quadraticBezierTo(w * 0.90, h * 0.86, w * 0.80, h * 0.76)
      ..quadraticBezierTo(w * 0.74, h * 0.70, w * 0.76, h * 0.60);
    canvas.drawPath(stem2, stemPaint);

    final leaves2 = [
      (Offset(w * 0.86, h * 0.84 + _sway(4)), 0.5),
      (Offset(w * 0.80, h * 0.75 + _sway(3)), -0.4),
    ];
    for (final (pos, angle) in leaves2) {
      _drawLeaf(canvas, pos, w * 0.026, angle,
          c.primary.withValues(alpha: 0.16));
    }

    // Vòng trang trí mềm mại ở giữa
    canvas.drawCircle(
      Offset(w * 0.80, h * 0.30 + _sway(6)),
      w * 0.18,
      _fill(c.sakura, 0.07),
    );
    canvas.drawCircle(
      Offset(w * 0.20, h * 0.70 + _sway(4)),
      w * 0.14,
      _fill(c.teal, 0.07),
    );
  }

  void _drawLeaf(
      Canvas canvas, Offset center, double size, double angle, Color color) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final path = Path()
      ..moveTo(0, -size * 1.4)
      ..quadraticBezierTo(size * 0.9, 0, 0, size * 1.4)
      ..quadraticBezierTo(-size * 0.9, 0, 0, -size * 1.4)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  // ─── 4. Summer Ocean — Waves + sun + coral accents ───────────────
  void _paintSummerOcean(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = palette;

    // Vòng tròn mặt trời
    final sunDy = _sway(5);
    canvas.drawCircle(
      Offset(w * 0.85, h * 0.10 + sunDy),
      w * 0.10,
      _fill(c.honey, 0.26),
    );
    canvas.drawCircle(
      Offset(w * 0.85, h * 0.10 + sunDy),
      w * 0.16,
      _fill(c.honey, 0.09),
    );

    // Dải sóng biển — 3 lớp
    for (int i = 0; i < 3; i++) {
      final yBase = h * (0.65 + i * 0.10);
      final yWave = _sway(4.0 - i);
      final wave = Path()
        ..moveTo(0, yBase + yWave)
        ..quadraticBezierTo(
            w * 0.25, yBase - h * 0.04 + yWave, w * 0.50, yBase + yWave)
        ..quadraticBezierTo(
            w * 0.75, yBase + h * 0.04 + yWave, w, yBase + yWave)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(
          wave, _fill(c.primary, palette.isDark ? (0.08 + i * 0.05) : (0.09 + i * 0.06)));
    }

    // Vòng trang trí san hô / bong bóng
    final bubbles = [
      (Offset(w * 0.14, h * 0.72 + _sway(5)), w * 0.028),
      (Offset(w * 0.22, h * 0.80 + _sway(4)), w * 0.018),
      (Offset(w * 0.08, h * 0.85 + _sway(6)), w * 0.014),
    ];
    for (final (pos, r) in bubbles) {
      canvas.drawCircle(pos, r, _fill(c.accent, 0.16));
    }
  }

  // ─── 5. Autumn Honey — Lanterns + honey drip + warm halos ────────
  void _paintAutumnHoney(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = palette;

    // Vầng sáng ấm góc trên trái
    canvas.drawCircle(
      Offset(w * 0.18, h * 0.12 + _sway(5)),
      w * 0.18,
      _fill(c.honey, 0.17),
    );
    canvas.drawCircle(
      Offset(w * 0.18, h * 0.12 + _sway(5)),
      w * 0.26,
      _fill(c.honey, 0.07),
    );

    // Đèn lồng mật ong nhỏ
    final lanterns = [
      Offset(w * 0.72, h * 0.08 + _sway(5)),
      Offset(w * 0.86, h * 0.16 + _sway(4)),
    ];
    for (final pos in lanterns) {
      // Dây treo
      canvas.drawLine(
        Offset(pos.dx, 0),
        pos,
        _stroke(c.brown, 0.22, 1.2),
      );
      // Thân đèn oval
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(pos.dx, pos.dy + 10), width: 16, height: 24),
        _fill(c.accent, 0.55),
      );
      // Vầng sáng đèn
      canvas.drawCircle(
        Offset(pos.dx, pos.dy + 10),
        14,
        _fill(c.honey, 0.14),
      );
    }

    // Giọt mật ong chảy
    final drip = Path()
      ..moveTo(w * 0.80, h * 0.36)
      ..quadraticBezierTo(w * 0.82, h * 0.44, w * 0.80, h * 0.52 + _sway(8))
      ..quadraticBezierTo(w * 0.78, h * 0.56, w * 0.80, h * 0.60 + _sway(8));
    canvas.drawPath(drip, _stroke(c.honey, 0.20, 2.0));

    // Vầng ấm góc dưới phải
    canvas.drawCircle(
      Offset(w * 0.88, h * 0.82 + _sway(5)),
      w * 0.20,
      _fill(c.accent, 0.14),
    );

    // Chấm gốm trang trí
    for (int i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(w * (0.10 + i * 0.06), h * (0.88 + i * 0.03) + _sway(3.0)),
        w * 0.012,
        _fill(c.brown, 0.16),
      );
    }
  }

  // ─── 6. Winter Moss — Topographic lines + organic shapes ─────────
  void _paintMossMinimal(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = palette;

    // Đường đồng mức địa hình (topographic) phía trên
    for (int i = 0; i < 5; i++) {
      final yShift = _sway(2.0 + i * 0.5);
      final topo = Path()
        ..moveTo(w * (0.0 + i * 0.04), h * (0.08 + i * 0.06) + yShift)
        ..cubicTo(
          w * (0.20 + i * 0.02), h * (0.04 + i * 0.04) + yShift,
          w * (0.50 - i * 0.02), h * (0.12 + i * 0.03) + yShift,
          w * (0.80 + i * 0.02), h * (0.06 + i * 0.05) + yShift,
        )
        ..lineTo(w, h * (0.08 + i * 0.05) + yShift);
      canvas.drawPath(topo, _stroke(c.primary, 0.08, 1.0));
    }

    // Hình tảng rêu hữu cơ góc dưới trái
    final mossBlob = Path()
      ..moveTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.08, h * 0.70, w * 0.18, h * 0.74)
      ..quadraticBezierTo(w * 0.26, h * 0.78, w * 0.20, h * 0.86)
      ..quadraticBezierTo(w * 0.10, h * 0.92, 0, h * 0.88)
      ..close();
    canvas.drawPath(mossBlob, _fill(c.primary, palette.isDark ? 0.09 : 0.10));

    // Hình tảng nhỏ góc trên phải
    final blobY = _sway(4);
    final mossBlob2 = Path()
      ..moveTo(w, h * 0.14 + blobY)
      ..quadraticBezierTo(
          w * 0.92, h * 0.08 + blobY, w * 0.82, h * 0.12 + blobY)
      ..quadraticBezierTo(
          w * 0.76, h * 0.18 + blobY, w * 0.82, h * 0.24 + blobY)
      ..quadraticBezierTo(w * 0.90, h * 0.28 + blobY, w, h * 0.24 + blobY)
      ..close();
    canvas.drawPath(mossBlob2, _fill(c.primary, 0.08));

    // Lá nhỏ rải rác (phong cách tối giản)
    final leafPositions = [
      (Offset(w * 0.44, h * 0.22 + _sway(4)), 0.3),
      (Offset(w * 0.60, h * 0.78 + _sway(3)), -0.4),
      (Offset(w * 0.76, h * 0.44 + _sway(5)), 0.6),
    ];
    for (final (pos, angle) in leafPositions) {
      _drawLeaf(canvas, pos, w * 0.022, angle, c.olive.withValues(alpha: 0.14));
    }

    // Đường ngang tối giản phân cách (xu hướng Graphite/Moss)
    for (int i = 0; i < 3; i++) {
      canvas.drawLine(
        Offset(w * (0.06 + i * 0.02), h * (0.44 + i * 0.08)),
        Offset(w * (0.28 - i * 0.02), h * (0.44 + i * 0.08)),
        _stroke(c.divider, 0.55, 0.8),
      );
    }

    // Vòng trang trí đồng cổ điển
    final ringPaint = _stroke(c.brown, 0.12, 1.2);
    canvas.drawCircle(Offset(w * 0.72, h * 0.68 + _sway(3)), w * 0.14, ringPaint);
    canvas.drawCircle(Offset(w * 0.72, h * 0.68 + _sway(3)), w * 0.22, ringPaint..color = c.brown.withValues(alpha: 0.06));
  }

  @override
  bool shouldRepaint(covariant _FullScreenDecorationPainter old) =>
      old.season != season ||
      old.palette != palette ||
      (old.animValue - animValue).abs() > 0.005;
}
