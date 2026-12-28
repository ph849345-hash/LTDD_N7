import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';

/// Bề mặt Apple Liquid Glass (iOS 26 crystal engine):
/// - Tự động theo dõi độ sâu lồng nhau ([LiquidGlassSurfaceDepth]) để ngăn BackdropFilter kép,
///   giữ bề mặt kính trong trẻo thay vì lớp sương trắng đục.
/// - Clip chặt chẽ theo chính xác [BorderRadius] của component.
/// - Viền quang học & phản chiếu ánh sáng đồng bộ màu chủ đề (36 Themes + Light/Dark).
class LiquidGlassBox extends StatelessWidget {
  const LiquidGlassBox({
    super.key,
    required this.child,
    this.level = LiquidGlassLevel.floating,
    this.padding,
    this.margin,
    this.borderRadius,
    this.blurSigma,
    this.tintColor,
    this.borderColor,
    this.onTap,
    this.width,
    this.height,
    this.forceFallback = false,
    this.useBackdropFilter = true,
  });

  final Widget child;
  final LiquidGlassLevel level;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final double? blurSigma;
  final Color? tintColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double? width;
  final double? height;
  final bool forceFallback;
  final bool useBackdropFilter;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final glassCfg = context.scGlass;
    final depth = context.scGlassDepth;
    final radius = borderRadius ?? BorderRadius.circular(SmartCookRadius.lg);

    // Chế độ Material sạch khi tắt Liquid Glass
    if (!glassCfg.enabled || forceFallback) {
      Widget body = Container(
        width: width,
        height: height,
        margin: margin,
        decoration: BoxDecoration(
          color: tintColor ?? c.surface,
          borderRadius: radius,
          border: Border.all(color: borderColor ?? c.divider),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.045),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: onTap != null
              ? InkWell(
                  onTap: onTap,
                  borderRadius: radius,
                  child: Padding(
                    padding: padding ?? EdgeInsets.zero,
                    child: child,
                  ),
                )
              : Padding(
                  padding: padding ?? EdgeInsets.zero,
                  child: child,
                ),
        ),
      );
      return body;
    }

    final isNested = depth > 0;
    final spec = c.glassSpec(level, nested: isNested);
    final effectiveBlur = blurSigma ?? spec.blurIntensity;

    // Không bao giờ chạy BackdropFilter thứ 2 bên trong lớp kính cha (chống nhòe & sương đục)
    final shouldBlur = useBackdropFilter &&
        !isNested &&
        glassCfg.useBackdropBlur &&
        effectiveBlur > 0.5;

    final bool isDenseLegibilityLevel =
        level == LiquidGlassLevel.modal ||
        level == LiquidGlassLevel.notification ||
        level == LiquidGlassLevel.premium;

    final Color baseTop;
    final Color baseMid;
    final Color baseBottom;
    if (tintColor != null) {
      final double maxTintAlpha = isDenseLegibilityLevel ? 0.95 : 0.72;
      final double tintScaleBoost = isDenseLegibilityLevel ? 0.08 : (isNested ? 0.06 : 0.14);
      final tintAlphaScale = (spec.glassOpacity + tintScaleBoost).clamp(0.22, maxTintAlpha);
      final resolvedTopAlpha = (tintColor!.a * tintAlphaScale).clamp(0.18, maxTintAlpha);
      baseTop = tintColor!.withValues(alpha: resolvedTopAlpha);
      baseMid = Color.lerp(tintColor!, spec.refractionTint, 0.08)!.withValues(
        alpha: (resolvedTopAlpha * (isDenseLegibilityLevel ? 0.96 : 0.80))
            .clamp(0.16, maxTintAlpha),
      );
      baseBottom = Color.lerp(tintColor!, spec.refractionTint, 0.16)!.withValues(
        alpha: (resolvedTopAlpha * (isDenseLegibilityLevel ? 0.98 : 0.92))
            .clamp(0.18, maxTintAlpha),
      );
    } else {
      final topAlpha = spec.glassOpacity;
      final midAlpha = isDenseLegibilityLevel
          ? (topAlpha * 0.97).clamp(0.22, 0.96)
          : (topAlpha * 0.78).clamp(0.12, 0.68);
      final bottomAlpha = isDenseLegibilityLevel
          ? (topAlpha * 0.98).clamp(0.24, 0.97)
          : (topAlpha * 0.92).clamp(0.16, 0.74);
      baseTop = spec.baseTint.withValues(alpha: topAlpha);
      baseMid = spec.baseTint.withValues(alpha: midAlpha);
      baseBottom = Color.lerp(
        spec.baseTint,
        spec.refractionTint,
        isDenseLegibilityLevel ? 0.10 : (isNested ? 0.10 : 0.18),
      )!.withValues(alpha: bottomAlpha);
    }

    final Widget paddedChild = Padding(
      padding: padding ?? EdgeInsets.zero,
      child: LiquidGlassSurfaceDepth(
        depth: depth + 1,
        child: child,
      ),
    );

    Widget content = Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: paddedChild,
            )
          : paddedChild,
    );

    // Kính tinh khiết với khúc xạ sắc chủ đề dưới nền và viền quang học mảnh ở cạnh (không che chữ)
    Widget glassLayer = CustomPaint(
      painter: _LiquidGlassUnderlaySheenPainter(
        radius: radius,
        spec: spec,
        primaryTint: c.primary,
        nested: isNested,
      ),
      foregroundPainter: LiquidGlassOpticalPainter(
        radius: radius,
        spec: spec,
        primaryTint: c.primary,
        borderColorOverride: borderColor,
        nested: isNested,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: const [0.0, 0.52, 1.0],
            colors: [baseTop, baseMid, baseBottom],
          ),
        ),
        child: content,
      ),
    );

    if (shouldBlur) {
      final blurFilter = ImageFilter.blur(
        sigmaX: effectiveBlur,
        sigmaY: effectiveBlur,
      );
      final canGroupBlur = spec.level == LiquidGlassLevel.subtle ||
          spec.level == LiquidGlassLevel.standard;
      glassLayer = canGroupBlur
          ? BackdropFilter.grouped(filter: blurFilter, child: glassLayer)
          : BackdropFilter(filter: blurFilter, child: glassLayer);
    }

    return Container(
      width: width,
      height: height,
      margin: margin,
      decoration: isNested
          ? null
          : BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: (c.isDark ? 0.34 : 0.08) * spec.shadowDepth,
                  ),
                  blurRadius: (spec.level == LiquidGlassLevel.modal ||
                          spec.level == LiquidGlassLevel.premium)
                      ? 26
                      : 12,
                  spreadRadius: -1,
                  offset: Offset(
                    0,
                    spec.level == LiquidGlassLevel.floating
                        ? 7
                        : (spec.level == LiquidGlassLevel.modal ? 10 : 4),
                  ),
                ),
                BoxShadow(
                  color: c.primary.withValues(
                    alpha: (c.isDark ? 0.12 : 0.045) * spec.shadowDepth,
                  ),
                  blurRadius: spec.level == LiquidGlassLevel.floating ? 18 : 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
      child: ClipRRect(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: glassLayer,
      ),
    );
  }
}

/// Khung Bottom Sheet chuẩn Apple Liquid Glass dùng chung toàn ứng dụng.
/// Dùng cấp độ [LiquidGlassLevel.modal] để đảm bảo nền kính đậm hơn card, không bị chữ phía sau xuyên qua.
class SmartCookGlassSheetContainer extends StatelessWidget {
  const SmartCookGlassSheetContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 22),
    this.maxWidth = 680,
    this.maxHeightFactor = 0.88,
    this.showDragHandle = true,
    this.level = LiquidGlassLevel.modal,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double maxWidth;
  final double maxHeightFactor;
  final bool showDragHandle;
  final LiquidGlassLevel level;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final screenH = MediaQuery.sizeOf(context).height;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    const sheetRadius = BorderRadius.vertical(top: Radius.circular(28));

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: screenH * maxHeightFactor,
          ),
          child: LiquidGlassBox(
            level: level,
            borderRadius: sheetRadius,
            padding: padding,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showDragHandle) ...[
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: (c.isDark ? Colors.white : c.textSecondary)
                              .withValues(alpha: c.isDark ? 0.34 : 0.30),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ],
                  Flexible(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ánh sáng khúc xạ rất nhẹ ở nền DƯỚI chữ, không bao giờ phủ vệt sáng cắt ngang nội dung văn bản.
class _LiquidGlassUnderlaySheenPainter extends CustomPainter {
  const _LiquidGlassUnderlaySheenPainter({
    required this.radius,
    required this.spec,
    required this.primaryTint,
    this.nested = false,
  });

  final BorderRadius radius;
  final LiquidGlassSpec spec;
  final Color primaryTint;
  final bool nested;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 2 || size.height <= 2) return;
    final rrect = radius.toRRect(Offset.zero & size);
    canvas.save();
    canvas.clipRRect(rrect);

    final isReadingSurface = spec.level == LiquidGlassLevel.modal ||
        spec.level == LiquidGlassLevel.notification;
    final double maxHeight = isReadingSurface ? 22.0 : 28.0;
    final glossHeight = (size.height * 0.14).clamp(8.0, maxHeight);
    final glossRect = Rect.fromLTWH(0, 0, size.width, glossHeight);
    final glossAlpha = spec.reflectionIntensity *
        (spec.isDark ? 0.08 : 0.18) *
        (isReadingSurface ? 0.45 : 1.0) *
        (nested ? 0.55 : 1.0);

    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.55, 1.0],
        colors: [
          Colors.white.withValues(alpha: glossAlpha.clamp(0.015, 0.18)),
          spec.innerGlowColor.withValues(alpha: (glossAlpha * 0.35).clamp(0.01, 0.08)),
          Colors.transparent,
        ],
      ).createShader(glossRect);
    canvas.drawRect(glossRect, sheenPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassUnderlaySheenPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.nested != nested ||
        oldDelegate.primaryTint != primaryTint ||
        oldDelegate.spec.level != spec.level ||
        oldDelegate.spec.isDark != spec.isDark ||
        oldDelegate.spec.reflectionIntensity != spec.reflectionIntensity ||
        oldDelegate.spec.innerGlowColor != spec.innerGlowColor;
  }
}

/// Painter vẽ viền quang học Liquid Glass (chỉ vẽ ở mép kính, không che chữ bên trong):
/// 1. Inner Top Rim Specular Highlight (cạnh sáng mỏng tụ ánh sáng ở mép trên-trái)
/// 2. Bottom Inner Depth Rim (viền bóng rất nhẹ giúp bề mặt có độ dày vật liệu kính)
/// 3. Outer Hairline Optical Glass Edge (viền kính mảnh liền mạch theo bo góc)
class LiquidGlassOpticalPainter extends CustomPainter {
  const LiquidGlassOpticalPainter({
    required this.radius,
    required this.spec,
    required this.primaryTint,
    this.borderColorOverride,
    this.nested = false,
  });

  final BorderRadius radius;
  final LiquidGlassSpec spec;
  final Color primaryTint;
  final Color? borderColorOverride;
  final bool nested;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 2 || size.height <= 2) return;
    final outerRect = Offset.zero & size;
    final rrect = radius.toRRect(outerRect);

    canvas.save();
    canvas.clipRRect(rrect);

    // 1. Specular Edge Highlight phía trên-trái (chỉ ở mép rrect, tuyệt đối không băng ngang qua chữ)
    final topRimAlpha = (spec.isDark ? 0.38 : 0.86) *
        spec.highlightIntensity *
        (nested ? 0.68 : 1.0);
    final innerRimRect = rrect.deflate(0.8);
    final topRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = nested ? 0.9 : 1.2
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.34, 0.68, 1.0],
        colors: [
          Colors.white.withValues(alpha: topRimAlpha.clamp(0.08, 0.92)),
          spec.innerGlowColor.withValues(alpha: (topRimAlpha * 0.44).clamp(0.04, 0.42)),
          Colors.transparent,
          Colors.transparent,
        ],
      ).createShader(outerRect);
    canvas.drawRRect(innerRimRect, topRimPaint);

    // 2. Soft inner bottom edge chromatic reflection & depth
    final chromaticBottomAlpha = spec.reflectionIntensity *
        (spec.isDark ? 0.22 : 0.20) *
        (nested ? 0.6 : 1.0);
    final bottomDepthPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = nested ? 0.85 : 1.1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.64, 1.0],
        colors: [
          Colors.transparent,
          Colors.transparent,
          Color.lerp(spec.refractionTint, primaryTint, 0.32)!
              .withValues(alpha: chromaticBottomAlpha.clamp(0.04, 0.26)),
        ],
      ).createShader(outerRect);
    canvas.drawRRect(innerRimRect, bottomDepthPaint);

    // 3. Outer Hairline Glass Border khớp 100% bo góc & khúc xạ theo Theme
    final outerHairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = nested ? 0.85 : 1.05
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.5, 1.0],
        colors: [
          borderColorOverride ??
              Colors.white.withValues(
                alpha: ((spec.isDark ? 0.38 : 0.92) * spec.borderOpacity)
                    .clamp(0.12, 0.94),
              ),
          Color.lerp(spec.borderTint, spec.refractionTint, 0.24)!.withValues(
            alpha: ((spec.isDark ? 0.26 : 0.58) * spec.borderOpacity)
                .clamp(0.09, 0.76),
          ),
          (borderColorOverride ?? spec.borderTint).withValues(
            alpha: borderColorOverride != null
                ? 0.90
                : ((spec.isDark ? 0.22 : 0.48) * spec.borderOpacity)
                    .clamp(0.07, 0.68),
          ),
        ],
      ).createShader(outerRect);
    canvas.drawRRect(rrect.deflate(0.45), outerHairline);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LiquidGlassOpticalPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.nested != nested ||
        oldDelegate.primaryTint != primaryTint ||
        oldDelegate.borderColorOverride != borderColorOverride ||
        oldDelegate.spec.level != spec.level ||
        oldDelegate.spec.isDark != spec.isDark ||
        oldDelegate.spec.glassOpacity != spec.glassOpacity ||
        oldDelegate.spec.reflectionIntensity != spec.reflectionIntensity ||
        oldDelegate.spec.highlightIntensity != spec.highlightIntensity ||
        oldDelegate.spec.borderOpacity != spec.borderOpacity ||
        oldDelegate.spec.refractionTint != spec.refractionTint ||
        oldDelegate.spec.baseTint != spec.baseTint ||
        oldDelegate.spec.borderTint != spec.borderTint;
  }
}
