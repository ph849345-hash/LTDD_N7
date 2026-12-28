import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'theme_motifs.dart';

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
          // Lớp 1: nền màu chủ đề pha nhẹ sắc thái để thẻ kính nổi khối có chiều sâu
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: const [0.0, 0.48, 1.0],
                  colors: [
                    Color.lerp(
                      palette.background,
                      palette.primarySoft,
                      palette.isVip
                          ? (palette.isDark ? 0.46 : 0.65)
                          : (palette.isDark ? 0.28 : 0.45),
                    )!,
                    Color.lerp(
                      palette.background,
                      palette.secondary,
                      palette.isVip
                          ? (palette.isDark ? 0.16 : 0.11)
                          : 0.0,
                    )!,
                    Color.lerp(
                      palette.background,
                      palette.accent,
                      palette.isVip
                          ? (palette.isDark ? 0.20 : 0.18)
                          : (palette.isDark ? 0.12 : 0.10),
                    )!,
                  ],
                ),
              ),
            ),
          ),

          // Lớp 2: họa tiết trang trí theo mùa (phía sau nội dung, cô lập RepaintBoundary)
          if (showDecoration && decorationOpacity > 0.0)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: decorationOpacity >= 0.999
                      ? AnimatedThemeDecoration(
                          season: season,
                          palette: palette,
                        )
                      : Opacity(
                          opacity: decorationOpacity,
                          child: AnimatedThemeDecoration(
                            season: season,
                            palette: palette,
                          ),
                        ),
                ),
              ),
            ),

          // Lớp 3: nội dung thực (chia sẻ BackdropGroup để gộp pass blur cho các card đồng cấp)
          Positioned.fill(child: BackdropGroup(child: body)),
        ],
      ),
    );
  }

  static Map<int, SmartCookSeason>? _hexToSeasonCache;

  /// Suy ngược Season từ màu primary của toàn bộ 36 chủ đề (Light & Dark).
  static SmartCookSeason _seasonFromPalette(SmartCookColors p) {
    final map = _hexToSeasonCache ??= {
      for (final s in SmartCookSeason.values) ...{
        SmartCookColors.forSeason(s, Brightness.light).primary.toARGB32() & 0xFFFFFF: s,
        SmartCookColors.forSeason(s, Brightness.dark).primary.toARGB32() & 0xFFFFFF: s,
      },
    };
    final hex = p.primary.toARGB32() & 0xFFFFFF;
    return map[hex] ?? SmartCookSeason.classic;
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
    );
    _anim = Tween<double>(begin: 0.0, end: 1.0)
        .chain(CurveTween(curve: Curves.easeInOut))
        .animate(_controller);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker(context.scMotion.enabled);
  }

  void _syncTicker(bool enabled) {
    if (enabled) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = context.scMotion;
    _syncTicker(motion.enabled);

    // Khi motion tắt, vẽ tĩnh & dừng ticker hoàn toàn để tiết kiệm pin / chống lag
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
      case SmartCookSeason.harvestSeason:
        _paintHarvestSeason(canvas, size);
      case SmartCookSeason.countryItaly:
        _paintCountryItaly(canvas, size);
      case SmartCookSeason.festivalTet:
        _paintFestivalTet(canvas, size);
      case SmartCookSeason.countryFrance:
      case SmartCookSeason.bts:
      case SmartCookSeason.blackpink:
      default:
        ThemeMotifPainter.paintVipOrSpecial(
          canvas,
          size.width,
          size.height,
          motif: season.motifKind,
          palette: palette,
          phase: animValue,
          ambientOnly: true,
        );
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

  // ─── 1. Classic — Subtle horizon sky & clean soft botanical wash ─
  void _paintClassicNature(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = palette;

    // Ánh sáng dịu trên cao, không vẽ vòng tròn cứng hay đường sóng cắt ngang Header/SearchBar
    final skyGlow = Rect.fromLTWH(0, 0, w, h * 0.36);
    canvas.drawRect(
      skyGlow,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            c.primarySoft.withValues(alpha: c.isDark ? 0.12 : 0.22),
            Colors.transparent,
          ],
        ).createShader(skyGlow),
    );

    // Đường chân trời rất mềm ở phần đáy để nút Thực đơn nổi nhẹ
    final dy = _sway(2);
    final hill1 = Path()
      ..moveTo(0, h * 0.82 + dy)
      ..quadraticBezierTo(w * 0.32, h * 0.72 + dy, w * 0.65, h * 0.80 + dy)
      ..quadraticBezierTo(w * 0.86, h * 0.85 + dy, w, h * 0.78 + dy)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill1, _fill(c.primary, c.isDark ? 0.06 : 0.06));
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

  // ─── 7. Mùa Gặt Vàng — Ruộng bậc thang, bông lúa & ánh nắng ấm ─────────
  void _paintHarvestSeason(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = palette;
    final sway = _sway(7);

    // Mặt trời ấm trên góc phải
    canvas.drawCircle(
      Offset(w * 0.85, h * 0.10 + sway * 0.3),
      w * 0.26,
      _fill(c.primary, 0.09),
    );
    canvas.drawCircle(
      Offset(w * 0.85, h * 0.10 + sway * 0.3),
      w * 0.16,
      _fill(c.accent, 0.13),
    );

    // Sóng đồi lúa vàng phía dưới
    final hill1 = Path()
      ..moveTo(0, h * 0.84)
      ..quadraticBezierTo(w * 0.32, h * 0.77 + sway * 0.35, w * 0.65, h * 0.83)
      ..quadraticBezierTo(w * 0.85, h * 0.87, w, h * 0.80)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill1, _fill(c.primary, 0.10));

    final hill2 = Path()
      ..moveTo(0, h * 0.90)
      ..quadraticBezierTo(w * 0.42, h * 0.94 - sway * 0.3, w, h * 0.87)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill2, _fill(c.secondary, 0.11));

    // Hạt lúa & bông lúa đung đưa nhẹ
    final stalkPaint = _stroke(c.primaryDeep, 0.22, 1.5);
    for (int i = 0; i < 4; i++) {
      final bx = w * (0.12 + i * 0.24);
      final by = h * 0.94;
      final tipX = bx + sway * (0.8 + i * 0.15) + 12;
      final tipY = by - 54 - (i % 2) * 14;
      canvas.drawLine(Offset(bx, by), Offset(tipX, tipY), stalkPaint);
      for (int k = 0; k < 4; k++) {
        final t = 0.4 + k * 0.16;
        final gx = bx + (tipX - bx) * t;
        final gy = by + (tipY - by) * t;
        canvas.drawOval(
          Rect.fromCenter(center: Offset(gx - 3, gy), width: 4.5, height: 8),
          _fill(c.accent, 0.26),
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(gx + 3, gy - 2), width: 4.5, height: 8),
          _fill(c.primary, 0.22),
        );
      }
    }
  }

  // ─── 8. Địa Trung Hải Ý — Sóng Amalfi, vòm gạch & chanh vàng ──────────
  void _paintCountryItaly(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = palette;
    final wave = _sway(8);

    // Mặt trời chanh vàng Sorrento
    canvas.drawCircle(
      Offset(w * 0.16, h * 0.12 + wave * 0.35),
      w * 0.19,
      _fill(c.accent, 0.12),
    );
    canvas.drawCircle(
      Offset(w * 0.16, h * 0.12 + wave * 0.35),
      w * 0.11,
      _fill(c.accent, 0.18),
    );

    // Vòm Địa Trung Hải góc phải trên
    final archPaint = _stroke(c.primary, 0.16, 2.0);
    canvas.drawCircle(Offset(w * 0.88, h * 0.16), w * 0.18, archPaint);
    canvas.drawCircle(Offset(w * 0.88, h * 0.16), w * 0.25, archPaint..color = c.primary.withValues(alpha: 0.08));

    // Hai lớp sóng biển Amalfi phía đáy
    for (int layer = 0; layer < 2; layer++) {
      final path = Path()..moveTo(0, h * (0.83 + layer * 0.06));
      for (double x = 0; x <= w; x += w / 6) {
        final y = h * (0.83 + layer * 0.06) +
            math.sin((x / w) * math.pi * 3 + animValue * math.pi * 2 + layer) * 8;
        path.lineTo(x, y);
      }
      path
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(path, _fill(layer == 0 ? c.primary : c.secondary, 0.09 + layer * 0.03));
    }

    // Chấm ô-liu & chanh lơ lửng
    canvas.drawCircle(Offset(w * 0.78 + wave * 0.4, h * 0.48), 10, _fill(c.accent, 0.18));
    canvas.drawCircle(Offset(w * 0.18 - wave * 0.4, h * 0.65), 8, _fill(c.secondary, 0.16));
  }

  // ─── 9. Lễ Hội Lồng Đèn — Đèn lồng Hội An đung đưa & hoa mai vàng ──────
  void _paintFestivalTet(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = palette;
    final sway = _sway(6);

    // 3 chiếc đèn lồng treo góc trên phải & trái
    final anchors = [
      (x: w * 0.84, y: h * 0.11, scale: 1.0, phase: 0.8),
      (x: w * 0.71, y: h * 0.08, scale: 0.75, phase: -0.6),
      (x: w * 0.14, y: h * 0.10, scale: 0.82, phase: 0.5),
    ];
    for (final a in anchors) {
      final lx = a.x + sway * a.phase;
      final ly = a.y;
      final lw = 26.0 * a.scale;
      final lh = 34.0 * a.scale;
      canvas.drawLine(Offset(a.x, 0), Offset(lx, ly - lh / 2), _stroke(c.accent, 0.28, 1.4));
      canvas.drawOval(
        Rect.fromCenter(center: Offset(lx, ly), width: lw * 1.4, height: lh * 1.25),
        _fill(c.accent, 0.10),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(lx, ly), width: lw, height: lh),
        _fill(c.primary, 0.22),
      );
      canvas.drawRect(
        Rect.fromCenter(center: Offset(lx, ly - lh / 2), width: lw * 0.52, height: 4),
        _fill(c.accent, 0.35),
      );
      canvas.drawLine(
        Offset(lx, ly + lh / 2),
        Offset(lx + sway * 0.25, ly + lh / 2 + 12 * a.scale),
        _stroke(c.accent, 0.34, 1.6),
      );
    }

    // Pháo hoa & chấm mai vàng phía dưới
    canvas.drawCircle(Offset(w * 0.22, h * 0.82 - sway * 0.4), w * 0.20, _fill(c.primary, 0.07));
    canvas.drawCircle(Offset(w * 0.78, h * 0.76 + sway * 0.4), 7, _fill(c.accent, 0.24));
    canvas.drawCircle(Offset(w * 0.30, h * 0.44 + sway * 0.3), 5, _fill(c.accent, 0.20));
  }

  @override
  bool shouldRepaint(covariant _FullScreenDecorationPainter old) =>
      old.season != season ||
      old.palette != palette ||
      (old.animValue - animValue).abs() > 0.005;
}
