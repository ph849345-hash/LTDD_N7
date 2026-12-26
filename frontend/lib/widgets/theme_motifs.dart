import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';

/// Bộ vẽ vector nguyên bản cho toàn bộ 27 chủ đề VIP + 3 Challenge + 6 Cơ bản.
/// Hỗ trợ 2 chế độ:
/// - [ambientOnly] = false: Minh họa sắc nét cho thẻ Thư viện chủ đề & Live Preview.
/// - [ambientOnly] = true: Lớp trang trí toàn màn hình alpha thấp để đảm bảo độ tương phản chữ & số.
class ThemeMotifPainter {
  ThemeMotifPainter._();

  static void paintVipOrSpecial(
    Canvas canvas,
    double w,
    double h, {
    required ThemeMotifKind motif,
    required SmartCookColors palette,
    required double phase,
    bool ambientOnly = false,
  }) {
    final s = ambientOnly ? 0.56 : 1.0;
    final sway = math.sin(phase * math.pi * 2);
    final pulse = 0.80 + 0.20 * math.cos(phase * math.pi * 2);

    // Lớp hào quang nền mềm tạo chiều sâu sân khấu / vũ trụ / văn hóa cho Liquid Glass phản chiếu
    _paintAtmosphericWashes(canvas, w, h, palette, s, pulse, ambientOnly);

    switch (motif) {
      // ── BLACKPINK Collection ──────────────────────────────────────────
      case ThemeMotifKind.bpDiamondStage:
        _paintSpotlights(canvas, w, h, palette, sway, s,
            beamA: palette.primary, beamB: palette.secondary);
        _drawFacetedDiamond(
            canvas,
            Offset(w * 0.76, h * 0.27 + sway * 3),
            w * (ambientOnly ? 0.085 : 0.145),
            palette.primary,
            palette.accent,
            s);
        _drawFacetedDiamond(
            canvas,
            Offset(w * 0.22, h * 0.72 - sway * 3),
            w * (ambientOnly ? 0.055 : 0.095),
            palette.secondary,
            palette.primary,
            s * 0.85);
        _paintSparkStars(canvas, w, h, palette.accent, pulse, s, 5);
      case ThemeMotifKind.bpPinkRoyale:
        _fillRadialGlow(canvas, Offset(w * 0.50, h * 0.34), w * 0.40,
            palette.accent.withValues(alpha: 0.24 * s));
        final arch = Paint()
          ..color = palette.secondary.withValues(alpha: 0.48 * s)
          ..style = PaintingStyle.stroke
          ..strokeWidth = ambientOnly ? 1.5 : 2.2;
        canvas.drawArc(
          Rect.fromCenter(center: Offset(w * 0.5, h * 0.56), width: w * 0.70, height: h * 0.74),
          math.pi,
          math.pi,
          false,
          arch,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(w * 0.5, h * 0.56), width: w * 0.58, height: h * 0.62),
          math.pi,
          math.pi,
          false,
          arch..color = palette.primary.withValues(alpha: 0.28 * s),
        );
        _drawCrown(
            canvas,
            Offset(w * 0.76, h * 0.24 + sway * 2.5),
            w * (ambientOnly ? 0.085 : 0.155),
            palette.secondary.withValues(alpha: 0.82 * s),
            gemColor: palette.accent.withValues(alpha: 0.90 * s));
        _drawPearlRing(canvas, Offset(w * 0.22, h * 0.74), w * 0.105, palette, s);
        _paintSparkStars(canvas, w, h, palette.secondary, pulse, s, 4);
      case ThemeMotifKind.bpMidnight:
        _fillRadialGlow(canvas, Offset(w * 0.78, h * 0.22), w * 0.32,
            palette.primary.withValues(alpha: 0.28 * s * pulse));
        final curtain = Path()
          ..moveTo(0, h * 0.64)
          ..quadraticBezierTo(w * 0.35, h * 0.52 + sway * 5, w * 0.72, h * 0.68)
          ..quadraticBezierTo(w * 0.88, h * 0.74, w, h * 0.62)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(
          curtain,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                palette.secondary.withValues(alpha: 0.28 * s),
                palette.primary.withValues(alpha: 0.14 * s),
              ],
            ).createShader(Rect.fromLTWH(0, h * 0.5, w, h * 0.5)),
        );
        canvas.drawCircle(
          Offset(w * 0.24, h * 0.26),
          w * 0.14,
          Paint()
            ..color = palette.accent.withValues(alpha: 0.32 * s)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
        _paintSparkStars(canvas, w, h, palette.primary, pulse, s, 6);
      case ThemeMotifKind.bpVelvetRose:
        _paintSpotlights(canvas, w, h, palette, sway, s,
            beamA: palette.primary, beamB: palette.accent);
        _drawBlossom(
            canvas,
            Offset(w * 0.77, h * 0.26 + sway * 2.5),
            w * (ambientOnly ? 0.095 : 0.15),
            palette.primary.withValues(alpha: 0.64 * s),
            palette.accent);
        _drawFacetedDiamond(canvas, Offset(w * 0.22, h * 0.75), w * 0.075,
            palette.secondary, palette.primary, s * 0.8);
        _paintSparkStars(canvas, w, h, palette.accent, pulse, s, 4);

      // ── BTS Collection ────────────────────────────────────────────────
      case ThemeMotifKind.btsPurpleGalaxy:
        _paintConstellation(canvas, w, h, palette, sway, pulse, s);
      case ThemeMotifKind.btsBorahaeDream:
        _fillRadialGlow(canvas, Offset(w * 0.26, h * 0.28), w * 0.34,
            palette.secondary.withValues(alpha: 0.28 * s));
        _fillRadialGlow(canvas, Offset(w * 0.76, h * 0.74), w * 0.34,
            palette.primary.withValues(alpha: 0.22 * s));
        _drawCrescent(canvas, Offset(w * 0.76, h * 0.25 + sway * 2.5),
            w * (ambientOnly ? 0.095 : 0.155), palette.primary.withValues(alpha: 0.76 * s), palette.background);
        _paintSparkStars(canvas, w, h, palette.accent, pulse, s, 7);
      case ThemeMotifKind.btsEternalUniverse:
        _fillRadialGlow(canvas, Offset(w * 0.50, h * 0.50), w * 0.42,
            palette.primary.withValues(alpha: 0.18 * s));
        final orbitPaint = Paint()
          ..color = palette.accent.withValues(alpha: 0.44 * s)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        final cPt = Offset(w * 0.72, h * 0.32);
        canvas.drawOval(Rect.fromCenter(center: cPt, width: w * 0.52, height: w * 0.19), orbitPaint);
        canvas.drawOval(
          Rect.fromCenter(center: cPt, width: w * 0.38, height: w * 0.13),
          orbitPaint..color = palette.secondary.withValues(alpha: 0.30 * s),
        );
        _fillRadialGlow(canvas, cPt, w * (ambientOnly ? 0.10 : 0.16),
            palette.primary.withValues(alpha: 0.45 * s));
        canvas.drawCircle(cPt, w * (ambientOnly ? 0.065 : 0.10),
            Paint()..color = palette.primary.withValues(alpha: 0.55 * s));
        canvas.drawCircle(
          Offset(cPt.dx + math.cos(phase * math.pi * 2) * w * 0.24,
              cPt.dy + math.sin(phase * math.pi * 2) * w * 0.085),
          4.5,
          Paint()..color = palette.secondary.withValues(alpha: 0.90 * s),
        );
        _paintSparkStars(canvas, w, h, palette.accent, pulse, s, 8);
      case ThemeMotifKind.btsRoyalStage:
        for (int i = 0; i < 5; i++) {
          final px = w * (0.16 + i * 0.17);
          final ph = h * (0.38 + 0.16 * math.sin(phase * math.pi * 2 + i));
          final rect = Rect.fromLTWH(px, h - ph, w * 0.065, ph);
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(8)),
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  palette.accent.withValues(alpha: (0.28 + i * 0.03) * s),
                  palette.primary.withValues(alpha: (0.12 + i * 0.02) * s),
                ],
              ).createShader(rect),
          );
        }
        _fillRadialGlow(canvas, Offset(w * 0.50, h * 0.20), w * 0.30,
            palette.accent.withValues(alpha: 0.26 * s * pulse));
        _paintSparkStars(canvas, w, h, palette.secondary, pulse, s, 5);

      // ── Cultural Festivals Collection ─────────────────────────────────
      case ThemeMotifKind.lunarNewYear:
        _paintLanterns(canvas, w, h, palette, sway, s);
        _drawBlossom(
            canvas,
            Offset(w * 0.22, h * 0.72),
            w * (ambientOnly ? 0.06 : 0.11),
            palette.accent.withValues(alpha: 0.65 * s),
            palette.primary);
      case ThemeMotifKind.midAutumn:
        final moonC = Offset(w * 0.75, h * 0.26 + sway * 2);
        _fillGlow(canvas, moonC, w * 0.24, palette.accent.withValues(alpha: 0.22 * s));
        canvas.drawCircle(moonC, w * (ambientOnly ? 0.10 : 0.16),
            Paint()..color = palette.accent.withValues(alpha: 0.72 * s));
        // Cloud curls & water shimmer
        _drawWaveLayer(canvas, w, h, 0.74, palette.primary, 0.20 * s, phase, 2);
        _drawWaveLayer(canvas, w, h, 0.84, palette.secondary, 0.22 * s, phase + 0.3, 3);
      case ThemeMotifKind.japanSakura:
        // Torii Gate silhouette + sakura blooms
        _drawToriiGate(canvas, Offset(w * 0.74, h * 0.54), w * 0.26,
            palette.primary.withValues(alpha: 0.34 * s));
        _drawBlossom(
            canvas,
            Offset(w * 0.24, h * 0.26 + sway * 2),
            w * (ambientOnly ? 0.07 : 0.12),
            palette.primary.withValues(alpha: 0.50 * s),
            palette.accent);
        _paintSparkDots(canvas, w, h, palette.accent, pulse, s, 5);
      case ThemeMotifKind.diwali:
        final mandC = Offset(w * 0.74, h * 0.30);
        _drawMandala(canvas, mandC, w * (ambientOnly ? 0.14 : 0.22), palette, s, phase);
        _fillGlow(canvas, Offset(w * 0.24, h * 0.72), w * 0.18,
            palette.accent.withValues(alpha: 0.24 * s * pulse));
      case ThemeMotifKind.rioCarnival:
        // Colorful confetti & curving carnival plume arcs
        for (int i = 0; i < 3; i++) {
          final arc = Paint()
            ..color = (i == 0
                    ? palette.primary
                    : (i == 1 ? palette.secondary : palette.accent))
                .withValues(alpha: 0.38 * s)
            ..style = PaintingStyle.stroke
            ..strokeWidth = ambientOnly ? 2.0 : 3.2;
          canvas.drawArc(
            Rect.fromCircle(center: Offset(w * 0.85, h * 0.85), radius: w * (0.28 + i * 0.12)),
            math.pi,
            math.pi * 0.65,
            false,
            arc,
          );
        }
        _paintSparkDots(canvas, w, h, palette.secondary, pulse, s, 8);
      case ThemeMotifKind.lanternFestival:
        // Multiple glowing sky lanterns rising
        for (int i = 0; i < 4; i++) {
          final lx = w * (0.20 + i * 0.20) + sway * (i.isEven ? 3 : -2);
          final ly = h * (0.22 + (i % 2) * 0.24) - (phase * 8);
          final r = w * (0.055 + (i % 2) * 0.018);
          _fillGlow(canvas, Offset(lx, ly), r * 1.8, palette.accent.withValues(alpha: 0.22 * s));
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(lx, ly), width: r * 1.6, height: r * 2.1),
              const Radius.circular(6),
            ),
            Paint()..color = palette.primary.withValues(alpha: 0.56 * s),
          );
        }

      // ── Four Seasons & Nature Collection ──────────────────────────────
      case ThemeMotifKind.springBlossom:
        _drawWaveLayer(canvas, w, h, 0.72, palette.primary, 0.22 * s, phase, 2);
        _drawBlossom(
            canvas,
            Offset(w * 0.76, h * 0.24 + sway * 3),
            w * (ambientOnly ? 0.07 : 0.12),
            palette.secondary.withValues(alpha: 0.54 * s),
            palette.accent);
        _drawLeaf(canvas, Offset(w * 0.24, h * 0.54), w * 0.10, palette.primary.withValues(alpha: 0.45 * s));
      case ThemeMotifKind.summerParadise:
        _fillGlow(canvas, Offset(w * 0.78, h * 0.22 + sway * 2), w * 0.20,
            palette.accent.withValues(alpha: 0.42 * s));
        _drawWaveLayer(canvas, w, h, 0.62, palette.secondary, 0.24 * s, phase, 3);
        _drawWaveLayer(canvas, w, h, 0.74, palette.primary, 0.28 * s, phase + 0.5, 2.5);
      case ThemeMotifKind.autumnMaple:
        _drawWaveLayer(canvas, w, h, 0.76, palette.secondary, 0.20 * s, phase, 2);
        _drawDiamond(canvas, Offset(w * 0.76 + sway * 4, h * 0.26), w * 0.11,
            palette.primary.withValues(alpha: 0.55 * s));
        _drawLeaf(canvas, Offset(w * 0.26 - sway * 3, h * 0.56), w * 0.11,
            palette.accent.withValues(alpha: 0.50 * s));
      case ThemeMotifKind.winterAurora:
        // Glowing aurora curtain ribbons
        for (int i = 0; i < 2; i++) {
          final ribbon = Path()..moveTo(0, h * (0.28 + i * 0.14));
          for (double x = 0; x <= w; x += w / 6) {
            final y = h * (0.26 + i * 0.14) +
                math.sin((x / w) * math.pi * 2.5 + phase * math.pi * 2 + i) * 12;
            ribbon.lineTo(x, y);
          }
          ribbon
            ..lineTo(w, h * (0.48 + i * 0.14))
            ..lineTo(0, h * (0.50 + i * 0.14))
            ..close();
          canvas.drawPath(
            ribbon,
            Paint()
              ..color = (i == 0 ? palette.accent : palette.secondary)
                  .withValues(alpha: 0.22 * s),
          );
        }
        _drawSnowflake(canvas, Offset(w * 0.78, h * 0.22), w * 0.10,
            palette.primary.withValues(alpha: 0.58 * s));
      case ThemeMotifKind.goldenHarvest:
        _paintHarvest(canvas, w, h, palette, sway, s);
      case ThemeMotifKind.sakuraRain:
        // Soft diagonal wind trails of sakura petals
        for (int i = 0; i < 6; i++) {
          final px = w * ((0.14 * i + phase * 0.2) % 0.92 + 0.04);
          final py = h * ((0.18 + i * 0.13 + sway * 0.04) % 0.85);
          canvas.drawOval(
            Rect.fromCenter(center: Offset(px, py), width: 10, height: 6),
            Paint()..color = palette.primary.withValues(alpha: (0.42 + (i % 2) * 0.15) * s),
          );
        }
        _drawBlossom(canvas, Offset(w * 0.78, h * 0.26), w * 0.11,
            palette.secondary.withValues(alpha: 0.48 * s), palette.accent);

      // ── Countries & Regions Collection ────────────────────────────────
      case ThemeMotifKind.vietnamHeritage:
        // Lac Viet bronze drum concentric rings + Lotus blossom
        _drawMandala(canvas, Offset(w * 0.74, h * 0.30), w * 0.20, palette, s, phase);
        _drawLeaf(canvas, Offset(w * 0.26, h * 0.70), w * 0.11,
            palette.secondary.withValues(alpha: 0.45 * s));
      case ThemeMotifKind.parisGoldenHour:
        _paintParis(canvas, w, h, palette, pulse, s);
      case ThemeMotifKind.tokyoMidnight:
        // Urban skyline silhouettes + lantern glow
        for (int i = 0; i < 5; i++) {
          final bw = w * 0.14;
          final bh = h * (0.30 + (i % 3) * 0.16);
          canvas.drawRect(
            Rect.fromLTWH(w * (0.08 + i * 0.18), h - bh, bw, bh),
            Paint()..color = palette.primary.withValues(alpha: (0.20 + (i % 2) * 0.10) * s),
          );
        }
        _fillGlow(canvas, Offset(w * 0.78, h * 0.24), w * 0.15,
            palette.secondary.withValues(alpha: 0.48 * s * pulse));
        _paintSparkDots(canvas, w, h, palette.accent, pulse, s, 4);
      case ThemeMotifKind.italyAmalfi:
        _paintItaly(canvas, w, h, palette, sway, phase, s);
      case ThemeMotifKind.swissAlpine:
        // Triple snow-capped mountain peaks
        final peak1 = Path()
          ..moveTo(0, h * 0.85)
          ..lineTo(w * 0.32, h * 0.32)
          ..lineTo(w * 0.65, h * 0.85)
          ..close();
        final peak2 = Path()
          ..moveTo(w * 0.38, h * 0.85)
          ..lineTo(w * 0.72, h * 0.22)
          ..lineTo(w, h * 0.85)
          ..close();
        canvas.drawPath(peak1, Paint()..color = palette.primary.withValues(alpha: 0.26 * s));
        canvas.drawPath(peak2, Paint()..color = palette.secondary.withValues(alpha: 0.30 * s));
        _drawSnowflake(canvas, Offset(w * 0.20, h * 0.24), w * 0.09,
            palette.accent.withValues(alpha: 0.55 * s));
      case ThemeMotifKind.egyptDesert:
        _fillGlow(canvas, Offset(w * 0.76, h * 0.24), w * 0.18,
            palette.accent.withValues(alpha: 0.42 * s));
        final pyr1 = Path()
          ..moveTo(w * 0.12, h * 0.84)
          ..lineTo(w * 0.38, h * 0.42)
          ..lineTo(w * 0.64, h * 0.84)
          ..close();
        final pyr2 = Path()
          ..moveTo(w * 0.44, h * 0.84)
          ..lineTo(w * 0.72, h * 0.34)
          ..lineTo(w * 0.96, h * 0.84)
          ..close();
        canvas.drawPath(pyr1, Paint()..color = palette.primary.withValues(alpha: 0.34 * s));
        canvas.drawPath(pyr2, Paint()..color = palette.primaryDeep.withValues(alpha: 0.28 * s));
        _drawWaveLayer(canvas, w, h, 0.82, palette.secondary, 0.20 * s, phase, 2);
      case ThemeMotifKind.moroccoRoyal:
        // Keyhole arch + zellige 8-star
        final arch = Paint()
          ..color = palette.secondary.withValues(alpha: 0.38 * s)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2;
        canvas.drawCircle(Offset(w * 0.50, h * 0.42), w * 0.24, arch);
        _drawMandala(canvas, Offset(w * 0.78, h * 0.24), w * 0.12, palette, s, phase);
      default:
        _paintHarvest(canvas, w, h, palette, sway, s);
    }
  }

  static void _paintAtmosphericWashes(
    Canvas canvas,
    double w,
    double h,
    SmartCookColors palette,
    double s,
    double pulse,
    bool ambientOnly,
  ) {
    final boost = ambientOnly ? 0.55 : 1.0;
    _fillRadialGlow(
      canvas,
      Offset(w * 0.18, h * 0.16),
      w * 0.44,
      palette.primary.withValues(alpha: (palette.isDark ? 0.14 : 0.12) * boost * pulse),
    );
    _fillRadialGlow(
      canvas,
      Offset(w * 0.84, h * 0.82),
      w * 0.42,
      palette.secondary.withValues(alpha: (palette.isDark ? 0.13 : 0.11) * boost),
    );
  }

  static void _fillRadialGlow(
      Canvas canvas, Offset center, double r, Color color) {
    if (r <= 1) return;
    final rect = Rect.fromCircle(center: center, radius: r);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color,
            color.withValues(alpha: color.a * 0.35),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(rect),
    );
  }

  static void _fillGlow(Canvas canvas, Offset center, double r, Color color) {
    _fillRadialGlow(canvas, center, r, color);
  }

  static void _paintSpotlights(
    Canvas canvas,
    double w,
    double h,
    SmartCookColors palette,
    double sway,
    double s, {
    required Color beamA,
    required Color beamB,
  }) {
    final shift = sway * 8.0;
    final b1 = Path()
      ..moveTo(w * 0.08, 0)
      ..lineTo(w * 0.56 + shift, h)
      ..lineTo(w * 0.22 + shift * 0.5, h)
      ..close();
    canvas.drawPath(
      b1,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            beamA.withValues(alpha: 0.28 * s),
            beamA.withValues(alpha: 0.04 * s),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    final b2 = Path()
      ..moveTo(w * 0.92, 0)
      ..lineTo(w * 0.44 - shift, h)
      ..lineTo(w * 0.78 - shift * 0.5, h)
      ..close();
    canvas.drawPath(
      b2,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            beamB.withValues(alpha: 0.24 * s),
            beamB.withValues(alpha: 0.03 * s),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  static void _drawDiamond(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + r * 0.82, c.dy)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - r * 0.82, c.dy)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  static void _drawFacetedDiamond(
      Canvas canvas, Offset c, double r, Color primary, Color highlight, double s) {
    _fillRadialGlow(canvas, c, r * 1.65, primary.withValues(alpha: 0.24 * s));
    final outer = Path()
      ..moveTo(c.dx - r * 0.55, c.dy - r * 0.65)
      ..lineTo(c.dx + r * 0.55, c.dy - r * 0.65)
      ..lineTo(c.dx + r * 0.95, c.dy - r * 0.15)
      ..lineTo(c.dx, c.dy + r * 0.98)
      ..lineTo(c.dx - r * 0.95, c.dy - r * 0.15)
      ..close();
    canvas.drawPath(outer, Paint()..color = primary.withValues(alpha: 0.68 * s));

    final crownFacet = Path()
      ..moveTo(c.dx - r * 0.55, c.dy - r * 0.65)
      ..lineTo(c.dx + r * 0.55, c.dy - r * 0.65)
      ..lineTo(c.dx + r * 0.32, c.dy - r * 0.15)
      ..lineTo(c.dx - r * 0.32, c.dy - r * 0.15)
      ..close();
    canvas.drawPath(crownFacet, Paint()..color = highlight.withValues(alpha: 0.52 * s));

    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.52 * s)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(c.dx - r * 0.95, c.dy - r * 0.15),
        Offset(c.dx + r * 0.95, c.dy - r * 0.15), linePaint);
    canvas.drawLine(Offset(c.dx - r * 0.32, c.dy - r * 0.15),
        Offset(c.dx, c.dy + r * 0.98), linePaint);
    canvas.drawLine(Offset(c.dx + r * 0.32, c.dy - r * 0.15),
        Offset(c.dx, c.dy + r * 0.98), linePaint);
  }

  static void _drawCrown(
      Canvas canvas, Offset c, double r, Color color, {Color? gemColor}) {
    final p = Path()
      ..moveTo(c.dx - r, c.dy + r * 0.4)
      ..lineTo(c.dx - r * 0.72, c.dy - r * 0.45)
      ..lineTo(c.dx - r * 0.28, c.dy - r * 0.02)
      ..lineTo(c.dx, c.dy - r * 0.72)
      ..lineTo(c.dx + r * 0.28, c.dy - r * 0.02)
      ..lineTo(c.dx + r * 0.72, c.dy - r * 0.45)
      ..lineTo(c.dx + r, c.dy + r * 0.4)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
    if (gemColor != null) {
      canvas.drawCircle(Offset(c.dx, c.dy - r * 0.74), r * 0.14, Paint()..color = gemColor);
      canvas.drawCircle(Offset(c.dx - r * 0.72, c.dy - r * 0.48), r * 0.10, Paint()..color = gemColor);
      canvas.drawCircle(Offset(c.dx + r * 0.72, c.dy - r * 0.48), r * 0.10, Paint()..color = gemColor);
    }
  }

  static void _drawPearlRing(
      Canvas canvas, Offset c, double r, SmartCookColors palette, double s) {
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = palette.secondary.withValues(alpha: 0.46 * s)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    for (int i = 0; i < 6; i++) {
      final a = (i * 60) * math.pi / 180;
      canvas.drawCircle(
        Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r),
        2.6,
        Paint()..color = Colors.white.withValues(alpha: 0.78 * s),
      );
    }
  }

  static void _paintSparkStars(Canvas canvas, double w, double h, Color color,
      double pulse, double s, int count) {
    for (int i = 0; i < count; i++) {
      final dx = w * (0.14 + (i * 0.17) % 0.76);
      final dy = h * (0.18 + ((i * 0.29) % 0.68));
      final sr = (3.4 + (i % 2) * 1.4) * pulse;
      final star = Path()
        ..moveTo(dx, dy - sr)
        ..quadraticBezierTo(dx, dy, dx + sr, dy)
        ..quadraticBezierTo(dx, dy, dx, dy + sr)
        ..quadraticBezierTo(dx, dy, dx - sr, dy)
        ..quadraticBezierTo(dx, dy, dx, dy - sr)
        ..close();
      canvas.drawPath(star, Paint()..color = color.withValues(alpha: 0.78 * s));
    }
  }

  static void _paintSparkDots(Canvas canvas, double w, double h, Color color,
      double pulse, double s, int count) {
    _paintSparkStars(canvas, w, h, color, pulse, s, count);
  }

  static void _paintConstellation(
    Canvas canvas,
    double w,
    double h,
    SmartCookColors palette,
    double sway,
    double pulse,
    double s,
  ) {
    _fillGlow(canvas, Offset(w * 0.74, h * 0.26), w * 0.26,
        palette.primary.withValues(alpha: 0.22 * s * pulse));
    _fillGlow(canvas, Offset(w * 0.24, h * 0.78), w * 0.22,
        palette.accent.withValues(alpha: 0.16 * s));
    final pts = [
      Offset(w * 0.18, h * 0.26 + sway * 1.5),
      Offset(w * 0.30, h * 0.20),
      Offset(w * 0.44, h * 0.28 - sway * 1.2),
      Offset(w * 0.62, h * 0.18),
      Offset(w * 0.76, h * 0.26 + sway * 1.5),
      Offset(w * 0.84, h * 0.40),
      Offset(w * 0.68, h * 0.44),
    ];
    final lp = Paint()
      ..color = palette.primary.withValues(alpha: 0.38 * s * pulse)
      ..strokeWidth = 1.2;
    for (int i = 0; i < pts.length - 1; i++) {
      canvas.drawLine(pts[i], pts[i + 1], lp);
    }
    for (final p in pts) {
      canvas.drawCircle(p, 3.4 * pulse, Paint()..color = palette.accent.withValues(alpha: 0.75 * s));
    }
  }

  static void _drawCrescent(
      Canvas canvas, Offset c, double r, Color color, Color cutout) {
    canvas.drawCircle(c, r, Paint()..color = color);
    canvas.drawCircle(
        Offset(c.dx + r * 0.35, c.dy - r * 0.15), r * 0.82, Paint()..color = cutout);
  }

  static void _paintLanterns(Canvas canvas, double w, double h,
      SmartCookColors palette, double sway, double s) {
    final spots = [
      (x: w * 0.24, y: h * 0.28, r: 12.0),
      (x: w * 0.76, y: h * 0.32, r: 14.0),
    ];
    for (final sp in spots) {
      final lx = sp.x + sway * 3.5;
      canvas.drawLine(
        Offset(sp.x, 0),
        Offset(lx, sp.y - sp.r),
        Paint()
          ..color = palette.accent.withValues(alpha: 0.55 * s)
          ..strokeWidth = 1.4,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(lx, sp.y), width: sp.r * 1.4, height: sp.r * 1.8),
        Paint()..color = palette.primary.withValues(alpha: 0.62 * s),
      );
    }
  }

  static void _drawBlossom(
      Canvas canvas, Offset center, double radius, Color petal, Color centerDot) {
    final paint = Paint()..color = petal;
    for (int i = 0; i < 5; i++) {
      final angle = (i * 72) * math.pi / 180;
      final px = center.dx + math.cos(angle) * radius * 0.6;
      final py = center.dy + math.sin(angle) * radius * 0.6;
      canvas.drawCircle(Offset(px, py), radius * 0.44, paint);
    }
    canvas.drawCircle(center, radius * 0.24, Paint()..color = centerDot);
  }

  static void _drawLeaf(Canvas canvas, Offset center, double r, Color color) {
    final p = Path()
      ..moveTo(center.dx - r, center.dy + r * 0.5)
      ..quadraticBezierTo(center.dx, center.dy - r, center.dx + r, center.dy - r * 0.5)
      ..quadraticBezierTo(center.dx, center.dy + r, center.dx - r, center.dy + r * 0.5)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  static void _drawWaveLayer(Canvas canvas, double w, double h, double yRatio,
      Color color, double alpha, double phase, double freq) {
    final path = Path()..moveTo(0, h * yRatio);
    for (double x = 0; x <= w; x += w / 6) {
      final y = h * yRatio + math.sin((x / w) * math.pi * freq + phase * math.pi * 2) * 8;
      path.lineTo(x, y);
    }
    path
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
  }

  static void _drawToriiGate(Canvas canvas, Offset center, double size, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size * 0.14
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx - size * 0.55, center.dy - size * 0.35),
      Offset(center.dx + size * 0.55, center.dy - size * 0.35),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx - size * 0.42, center.dy - size * 0.12),
      Offset(center.dx + size * 0.42, center.dy - size * 0.12),
      paint..strokeWidth = size * 0.09,
    );
    canvas.drawLine(
      Offset(center.dx - size * 0.30, center.dy - size * 0.35),
      Offset(center.dx - size * 0.30, center.dy + size * 0.45),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx + size * 0.30, center.dy - size * 0.35),
      Offset(center.dx + size * 0.30, center.dy + size * 0.45),
      paint,
    );
  }

  static void _drawMandala(Canvas canvas, Offset c, double r,
      SmartCookColors palette, double s, double phase) {
    final stroke = Paint()
      ..color = palette.accent.withValues(alpha: 0.42 * s)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(c, r, stroke);
    canvas.drawCircle(c, r * 0.65, stroke..color = palette.primary.withValues(alpha: 0.36 * s));
    for (int i = 0; i < 8; i++) {
      final a = (i * 45) * math.pi / 180 + phase * 0.4;
      canvas.drawCircle(
        Offset(c.dx + math.cos(a) * r * 0.78, c.dy + math.sin(a) * r * 0.78),
        r * 0.18,
        Paint()..color = palette.secondary.withValues(alpha: 0.42 * s),
      );
    }
  }

  static void _drawSnowflake(Canvas canvas, Offset c, double r, Color color) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final a = (i * 60) * math.pi / 180;
      canvas.drawLine(
        Offset(c.dx - math.cos(a) * r, c.dy - math.sin(a) * r),
        Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r),
        p,
      );
    }
  }

  static void _paintHarvest(Canvas canvas, double w, double h,
      SmartCookColors palette, double sway, double s) {
    final shift = sway * 4.0;
    _fillGlow(canvas, Offset(w * 0.80, h * 0.22 + shift * 0.3), w * 0.16,
        palette.accent.withValues(alpha: 0.28 * s));
    _drawWaveLayer(canvas, w, h, 0.70, palette.primary, 0.22 * s, 0.3, 2);
    _drawWaveLayer(canvas, w, h, 0.82, palette.secondary, 0.22 * s, 0.8, 2);
  }

  static void _paintParis(Canvas canvas, double w, double h,
      SmartCookColors palette, double pulse, double s) {
    _fillGlow(canvas, Offset(w * 0.52, h * 0.38), w * 0.26 * pulse,
        palette.accent.withValues(alpha: 0.22 * s));
    final tx = w * 0.76;
    final tower = Path()
      ..moveTo(tx, h * 0.16)
      ..lineTo(tx + 14, h * 0.90)
      ..lineTo(tx + 5, h * 0.90)
      ..quadraticBezierTo(tx, h * 0.72, tx - 5, h * 0.90)
      ..lineTo(tx - 14, h * 0.90)
      ..close();
    canvas.drawPath(tower, Paint()..color = palette.primary.withValues(alpha: 0.35 * s));
  }

  static void _paintItaly(Canvas canvas, double w, double h,
      SmartCookColors palette, double sway, double phase, double s) {
    canvas.drawCircle(
      Offset(w * 0.22, h * 0.25 + sway * 0.4),
      w * 0.13,
      Paint()..color = palette.accent.withValues(alpha: 0.48 * s),
    );
    canvas.drawCircle(
      Offset(w * 0.78, h * 0.28),
      w * 0.16,
      Paint()
        ..color = palette.primary.withValues(alpha: 0.24 * s)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    _drawWaveLayer(canvas, w, h, 0.68, palette.primary, 0.26 * s, phase, 3);
  }
}
