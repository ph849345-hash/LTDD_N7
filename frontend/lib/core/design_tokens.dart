import 'package:flutter/material.dart';
import 'glass_config.dart';
import 'vip_themes.dart';

/// Chủ đề giao diện & thư viện VIP của SmartCook (36 chủ đề: 6 miễn phí, 3 thử thách, 27 VIP).
enum SmartCookSeason {
  classic,
  sakura,
  spring,
  summer,
  autumn,
  winter,
  harvestSeason,
  countryItaly,
  festivalTet,
  countryFrance,
  bts,
  blackpink,
  // 24 chủ đề VIP mới thuộc 5 bộ sưu tập
  bpDiamondStage,
  bpPinkRoyale,
  bpMidnight,
  btsBorahaeDream,
  btsEternalUniverse,
  btsRoyalStage,
  vipLunarNewYear,
  vipMidAutumn,
  vipJapanSakura,
  vipDiwali,
  vipRioCarnival,
  vipLanternFest,
  vipSpringBlossom,
  vipSummerParadise,
  vipAutumnMaple,
  vipWinterAurora,
  vipGoldenHarvest,
  vipSakuraRain,
  vipVietnamHeritage,
  vipTokyoMidnight,
  vipItalyAmalfi,
  vipSwissAlpine,
  vipEgyptDesert,
  vipMoroccoRoyal,
}

extension SmartCookSeasonInfo on SmartCookSeason {
  String get key => name;

  bool get isStandardFree => switch (this) {
        SmartCookSeason.classic ||
        SmartCookSeason.sakura ||
        SmartCookSeason.spring ||
        SmartCookSeason.summer ||
        SmartCookSeason.autumn ||
        SmartCookSeason.winter =>
          true,
        _ => false,
      };

  bool get requiresUnlock => !isStandardFree;

  bool get isChallengeTier => switch (this) {
        SmartCookSeason.harvestSeason ||
        SmartCookSeason.countryItaly ||
        SmartCookSeason.festivalTet =>
          true,
        _ => false,
      };

  bool get isVipTier => requiresUnlock && !isChallengeTier;

  ThemeCollection get collection => SmartCookThemeCatalog.collectionFor(this);
  Set<ThemeStyleTag> get styleTags => SmartCookThemeCatalog.stylesFor(this);
  ThemeMotifKind get motifKind => SmartCookThemeCatalog.motifFor(this);

  String get tierBadge {
    if (isVipTier) return 'VIP';
    if (isChallengeTier) return 'CHALLENGE';
    return categoryTag;
  }

  String get displayName {
    final vip = SmartCookThemeCatalog.vipPaletteSpecs[this];
    if (vip != null) return vip.displayName;
    return switch (this) {
      SmartCookSeason.classic => 'Thiên Nhiên Xanh',
      SmartCookSeason.sakura => 'Sakura Bếp Hồng',
      SmartCookSeason.spring => 'Xuân Thảo Mộc',
      SmartCookSeason.summer => 'Ngọc Bích Thanh Mát',
      SmartCookSeason.autumn => 'Mật Ong Gốm Ấm',
      SmartCookSeason.winter => 'Xanh Rêu Tối Giản',
      SmartCookSeason.harvestSeason => 'Mùa Gặt Vàng',
      SmartCookSeason.countryItaly => 'Địa Trung Hải Ý',
      SmartCookSeason.festivalTet => 'Lễ Hội Lồng Đèn',
      SmartCookSeason.countryFrance => 'Paris Golden Hour',
      SmartCookSeason.bts => 'BTS Purple Galaxy',
      SmartCookSeason.blackpink => 'BLACKPINK Velvet Rose',
      _ => name,
    };
  }

  String get shortName {
    final vip = SmartCookThemeCatalog.vipPaletteSpecs[this];
    if (vip != null) return vip.shortName;
    return switch (this) {
      SmartCookSeason.classic => 'Đề xuất',
      SmartCookSeason.sakura => 'Cao cấp',
      SmartCookSeason.spring => 'Tươi mới',
      SmartCookSeason.summer => 'Thanh mát',
      SmartCookSeason.autumn => 'Ấm áp',
      SmartCookSeason.winter => 'Tối giản',
      SmartCookSeason.harvestSeason => 'Mùa gặt',
      SmartCookSeason.countryItaly => 'Ý Amalfi',
      SmartCookSeason.festivalTet => 'Lễ hội',
      SmartCookSeason.countryFrance => 'Paris VIP',
      SmartCookSeason.bts => 'BTS Galaxy',
      SmartCookSeason.blackpink => 'BP Velvet',
      _ => name,
    };
  }

  /// Nhóm chủ đề để lọc nhanh trong Bộ lọc.
  String get categoryTag {
    if (isVipTier) return 'VIP';
    if (isChallengeTier) return 'Thử thách';
    return switch (this) {
      SmartCookSeason.classic || SmartCookSeason.spring => 'Đề xuất',
      SmartCookSeason.sakura || SmartCookSeason.autumn => 'Cao cấp',
      _ => 'Tối giản',
    };
  }

  String get subtitle {
    final vip = SmartCookThemeCatalog.vipPaletteSpecs[this];
    if (vip != null) return vip.subtitle;
    return switch (this) {
      SmartCookSeason.classic =>
        'Xanh rừng sâu, xanh trời & vàng nắng thiên nhiên',
      SmartCookSeason.sakura => 'Hồng Sakura thanh nhã, trắng ấm & mật ong',
      SmartCookSeason.spring =>
        'Bạc hà tươi mát, hồng phấn & đào dịu xuân',
      SmartCookSeason.summer =>
        'Ngọc bích đại dương, xanh biển & san hô sáng',
      SmartCookSeason.autumn => 'Vàng mật ong, nâu thực phẩm & đất nung ấm',
      SmartCookSeason.winter =>
        'Xanh rêu trầm, nâu đất & đồng cổ điển tối giản',
      SmartCookSeason.harvestSeason =>
        'Mùa màng lúa chín vàng óng & lá xanh đồng quê',
      SmartCookSeason.countryItaly =>
        'Xanh coban bờ biển Amalfi, chanh vàng & lá húng Ý',
      SmartCookSeason.festivalTet =>
        'Đỏ son lồng đèn rực rỡ & ánh vàng mai lễ hội',
      SmartCookSeason.countryFrance =>
        'Vàng champagne hoàng hôn Paris, kem & nâu chàm cổ điển',
      SmartCookSeason.bts =>
        'Tím vũ trụ sâu thẳm, xanh đêm & ánh sao dải ngân hà',
      SmartCookSeason.blackpink =>
        'Đỏ rượu vang quý phái, hồng nhung & đen sân khấu',
      _ => '',
    };
  }

  String get previewAssetPath => switch (this) {
        SmartCookSeason.classic => 'assets/images/themes/classic.jpg',
        SmartCookSeason.sakura || SmartCookSeason.spring => 'assets/images/themes/spring.jpg',
        SmartCookSeason.summer || SmartCookSeason.countryItaly => 'assets/images/themes/summer.jpg',
        SmartCookSeason.autumn || SmartCookSeason.harvestSeason => 'assets/images/themes/autumn.jpg',
        SmartCookSeason.winter || SmartCookSeason.countryFrance => 'assets/images/themes/winter.jpg',
        _ => 'assets/images/themes/spring.jpg',
      };

  static SmartCookSeason fromKey(String? value) {
    return SmartCookSeason.values.firstWhere(
      (s) => s.name == value,
      orElse: () => SmartCookSeason.classic,
    );
  }
}

/// Chế độ sáng/tối lưu theo tùy chọn người dùng.
enum SmartCookThemePreference {
  light,
  dark,
  system,
}

extension SmartCookThemePreferenceExt on SmartCookThemePreference {
  String get key => name;

  String get label => switch (this) {
        SmartCookThemePreference.light => 'Sáng',
        SmartCookThemePreference.dark => 'Tối',
        SmartCookThemePreference.system => 'Hệ thống',
      };

  ThemeMode get flutterThemeMode => switch (this) {
        SmartCookThemePreference.light => ThemeMode.light,
        SmartCookThemePreference.dark => ThemeMode.dark,
        SmartCookThemePreference.system => ThemeMode.system,
      };

  static SmartCookThemePreference fromKey(String? value) {
    return SmartCookThemePreference.values.firstWhere(
      (m) => m.name == value,
      orElse: () => SmartCookThemePreference.system,
    );
  }
}

/// Quy chuẩn bo góc thống nhất.
class SmartCookRadius {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double pill = 999;
}

/// Quy chuẩn khoảng cách thống nhất.
class SmartCookSpacing {
  static const double xs = 6;
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
}

/// Token màu toàn diện hỗ trợ Light/Dark có chủ đích và 6 chủ đề ẩm thực.
@immutable
class SmartCookColors extends ThemeExtension<SmartCookColors> {
  const SmartCookColors({
    required this.primary,
    required this.primaryDeep,
    required this.primarySoft,
    required this.secondary,
    required this.accent,
    required this.background,
    required this.surface,
    required this.surfaceSecondary,
    required this.surfaceElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.divider,
    required this.success,
    required this.warning,
    required this.error,
    required this.navBackground,
    required this.navSelectedBg,
    required this.navSelectedFg,
    required this.navUnselectedFg,
    required this.buttonPrimaryBg,
    required this.buttonPrimaryFg,
    required this.sakura,
    required this.peach,
    required this.honey,
    required this.teal,
    required this.brown,
    required this.olive,
    required this.isDark,
    this.isVip = false,
  });

  final Color primary;
  final Color primaryDeep;
  final Color primarySoft;
  final Color secondary;
  final Color accent;
  final Color background;
  final Color surface;
  final Color surfaceSecondary;
  final Color surfaceElevated;
  final Color textPrimary;
  final Color textSecondary;
  final Color divider;
  final Color success;
  final Color warning;
  final Color error;
  final Color navBackground;
  final Color navSelectedBg;
  final Color navSelectedFg;
  final Color navUnselectedFg;
  final Color buttonPrimaryBg;
  final Color buttonPrimaryFg;

  // Tông màu bổ trợ có chủ đích cho ẩm thực
  final Color sakura;
  final Color peach;
  final Color honey;
  final Color teal;
  final Color brown;
  final Color olive;

  final bool isDark;
  final bool isVip;

  /// Token Apple Liquid Glass phân 4 cấp (Subtle / Standard / Floating / Premium)
  /// đồng bộ 36 chủ đề: Light Mode kính trắng thanh sạch / Dark Mode Charcoal Glass sâu.
  /// Hệ thống Token Liquid Glass đồng bộ cho tất cả Theme (Light/Dark & 36 chủ đề).
  /// - [nested]: Tự động tinh chỉnh khi component kính nằm bên trong lớp kính cha (Sheet, Dialog, Card lớn),
  ///   tránh chồng đục trắng hoặc mất độ sâu phân tách.
  LiquidGlassSpec glassSpec(LiquidGlassLevel level, {bool nested = false}) {
    final (
      double blur,
      double opacity,
      double nestedOpacity,
      double borderAlpha,
      double highlight,
      double reflection,
      double shadow,
    ) = switch (level) {
      // Level 1: Subtle Glass (Search Bar pill, Inputs, Chips, Nested tiles)
      LiquidGlassLevel.subtle => (
          10.0,
          isDark ? 0.28 : 0.24,
          isDark ? 0.18 : 0.16,
          isDark ? (nested ? 0.26 : 0.36) : (nested ? 0.46 : 0.68),
          isDark ? 0.40 : 0.58,
          isDark ? 0.22 : 0.26,
          0.56,
        ),
      // Level 2: Standard Glass Card (Cards, KPI Stats, Recipe/Post/Topic Panels — giữ độ trong trẻo)
      LiquidGlassLevel.standard => (
          16.0,
          isDark ? 0.38 : 0.34,
          isDark ? 0.24 : 0.22,
          isDark ? (nested ? 0.30 : 0.44) : (nested ? 0.60 : 0.86),
          isDark ? 0.48 : 0.70,
          isDark ? 0.34 : 0.42,
          0.80,
        ),
      // Level 3: Floating Glass (Bottom Nav, Circular Thực đơn Orb, Header nổi, Dock cảm xúc)
      LiquidGlassLevel.floating => (
          20.0,
          isDark ? 0.60 : 0.46,
          isDark ? 0.42 : 0.30,
          isDark ? 0.52 : 0.92,
          isDark ? 0.54 : 0.78,
          isDark ? 0.40 : 0.46,
          0.96,
        ),
      // Level 4: Premium Highlight (Active Floating Pills, Theme Live Preview, CTAs nổi)
      LiquidGlassLevel.premium => (
          26.0,
          isDark ? 0.76 : 0.72,
          isDark ? 0.58 : 0.52,
          isDark ? 0.60 : 0.94,
          isDark ? 0.58 : 0.74,
          isDark ? 0.36 : 0.40,
          1.0,
        ),
      // Level 5: Glass Modal (Báo cáo BMI, Dialog, Bottom Sheet, Bình luận — nền kính đậm, blur sâu 32px chống xuyên chữ)
      LiquidGlassLevel.modal => (
          32.0,
          isDark ? 0.90 : 0.89,
          isDark ? 0.82 : 0.80,
          isDark ? 0.66 : 0.96,
          isDark ? 0.52 : 0.66,
          isDark ? 0.24 : 0.28,
          1.0,
        ),
      // Level 6: Glass Notification (Trung tâm thông báo, Toast, Banner an toàn — ưu tiên đọc tức thì)
      LiquidGlassLevel.notification => (
          20.0,
          isDark ? 0.89 : 0.91,
          isDark ? 0.80 : 0.84,
          isDark ? 0.58 : 0.94,
          isDark ? 0.44 : 0.56,
          isDark ? 0.18 : 0.22,
          0.88,
        ),
    };

    // Light Mode: nền kính pha lê hòa quyện sắc chủ đề, riêng modal/notification đủ đậm để chữ phía sau không xuyên qua
    // Dark Mode: Obsidian / Charcoal Mirror Glass tối sâu ánh sắc chủ đề tinh tế (không neon chói, không đen bệt)
    final themeAmbient = Color.lerp(primarySoft, background, 0.38)!;
    final themeTintMix = switch (level) {
      LiquidGlassLevel.floating => nested ? 0.14 : 0.18,
      LiquidGlassLevel.premium => 0.16,
      LiquidGlassLevel.modal => 0.22,
      LiquidGlassLevel.notification => 0.24,
      _ => nested ? 0.16 : 0.22,
    };

    final darkObsidian = switch (level) {
      LiquidGlassLevel.modal || LiquidGlassLevel.notification =>
        Color.lerp(const Color(0xFF0C1219), surfaceElevated, 0.38)!,
      LiquidGlassLevel.floating || LiquidGlassLevel.premium =>
        const Color(0xFF0A0F15),
      _ => const Color(0xFF0F151D),
    };

    final effectiveOpacity = nested ? nestedOpacity : opacity;

    final baseTint = isDark
        ? Color.lerp(
            Color.lerp(darkObsidian, background, 0.22)!,
            surfaceElevated,
            nested ? 0.22 : 0.10,
          )!
        : (level == LiquidGlassLevel.modal || level == LiquidGlassLevel.notification
            ? Color.lerp(surface, themeAmbient, themeTintMix)!
            : Color.lerp(Colors.white, themeAmbient, themeTintMix)!);

    final refractionTint = isVip
        ? (isDark
            ? Color.lerp(primary, Color.lerp(secondary, accent, 0.50)!, 0.52)!
            : Color.lerp(primarySoft, Color.lerp(secondary, accent, 0.48)!, 0.52)!)
        : (isDark
            ? Color.lerp(primary, secondary, 0.42)!
            : Color.lerp(primarySoft, Color.lerp(secondary, accent, 0.35)!, 0.44)!);

    final vipBorderBoost = isVip ? (isDark ? 0.06 : 0.04) : 0.0;
    final effectiveReflection =
        (reflection + (isVip ? 0.08 : 0.0)).clamp(0.18, 0.66);

    final borderTint = isDark
        ? Color.lerp(
            Colors.white.withValues(alpha: (borderAlpha + vipBorderBoost).clamp(0.1, 0.96)),
            refractionTint.withValues(alpha: (borderAlpha + vipBorderBoost).clamp(0.1, 0.96)),
            isVip ? 0.44 : 0.34,
          )!
        : Color.lerp(
            Colors.white.withValues(alpha: borderAlpha),
            (isVip ? refractionTint : primary).withValues(alpha: borderAlpha * (isVip ? 0.56 : 0.48)),
            isVip ? 0.26 : 0.20,
          )!;

    final highlightColor = isDark
        ? Color.lerp(Colors.white, isVip ? accent : primarySoft, isVip ? 0.28 : 0.24)!
            .withValues(alpha: (highlight + (isVip ? 0.06 : 0.0)).clamp(0.1, 0.96))
        : Colors.white.withValues(alpha: highlight);
    final innerGlowColor = isDark
        ? Color.lerp(Colors.white, isVip ? secondary : primary, isVip ? 0.30 : 0.24)!
            .withValues(alpha: (isVip ? 0.26 : 0.22) * highlight)
        : Color.lerp(Colors.white, isVip ? primarySoft : Colors.white, isVip ? 0.35 : 0.0)!
            .withValues(alpha: 0.74 * highlight);

    return LiquidGlassSpec(
      level: level,
      glassOpacity: effectiveOpacity,
      nestedGlassOpacity: nestedOpacity,
      blurIntensity: blur,
      borderOpacity: borderAlpha,
      highlightIntensity: highlight,
      reflectionIntensity: effectiveReflection,
      shadowDepth: shadow,
      baseTint: baseTint,
      refractionTint: refractionTint,
      borderTint: borderTint,
      highlightColor: highlightColor,
      innerGlowColor: innerGlowColor,
      isDark: isDark,
    );
  }

  Color get glassFill {
    final s = glassSpec(LiquidGlassLevel.floating);
    return s.baseTint.withValues(alpha: s.glassOpacity);
  }

  Color get glassTintSecondary {
    final s = glassSpec(LiquidGlassLevel.floating);
    return Color.lerp(s.baseTint, s.refractionTint, 0.24)!
        .withValues(alpha: (s.glassOpacity - 0.10).clamp(0.32, 0.85));
  }

  Color get glassBorder => glassSpec(LiquidGlassLevel.floating).borderTint;

  Color get glassSpecularHighlight =>
      glassSpec(LiquidGlassLevel.floating).highlightColor;

  LinearGradient get glassGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          glassFill,
          glassTintSecondary,
        ],
      );

  static SmartCookColors forSeason(SmartCookSeason season, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final vipColors = SmartCookThemeCatalog.buildVipColors(season, dark);
    if (vipColors != null) return vipColors;
    return switch ((season, dark)) {
      // 1. Thiên Nhiên Xanh (Classic) — Forest green + sky blue + sunshine yellow
      (SmartCookSeason.classic, false) => const SmartCookColors(
          primary: Color(0xFF1A6B42),
          primaryDeep: Color(0xFF0F4A2C),
          primarySoft: Color(0xFFDEF0E7),
          secondary: Color(0xFF4A90B8),
          accent: Color(0xFFE8C547),
          background: Color(0xFFF0F7F4),
          surface: Color(0xFFFFFFFF),
          surfaceSecondary: Color(0xFFE6F2ED),
          surfaceElevated: Color(0xFFF5FAF7),
          textPrimary: Color(0xFF0D2318),
          textSecondary: Color(0xFF4E7060),
          divider: Color(0xFFCFE4D9),
          success: Color(0xFF2E7A54),
          warning: Color(0xFFB8860B),
          error: Color(0xFFC24B45),
          navBackground: Color(0xFFFBFEFC),
          navSelectedBg: Color(0xFFD5EDE0),
          navSelectedFg: Color(0xFF0F4A2C),
          navUnselectedFg: Color(0xFF5A7A6A),
          buttonPrimaryBg: Color(0xFF1A6B42),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFD97C98),
          peach: Color(0xFFE5986A),
          honey: Color(0xFFE8C547),
          teal: Color(0xFF4A90B8),
          brown: Color(0xFF8A6040),
          olive: Color(0xFF567A44),
          isDark: false,
        ),
      // Classic Dark — deep forest + sky blue glows
      (SmartCookSeason.classic, true) => const SmartCookColors(
          primary: Color(0xFF6BB89A),
          primaryDeep: Color(0xFF3D8A67),
          primarySoft: Color(0xFF193326),
          secondary: Color(0xFF6BAED4),
          accent: Color(0xFFD4AE3A),
          background: Color(0xFF0D1F17),
          surface: Color(0xFF1A2E22),
          surfaceSecondary: Color(0xFF142519),
          surfaceElevated: Color(0xFF213B2B),
          textPrimary: Color(0xFFECF4EF),
          textSecondary: Color(0xFF8DB09A),
          divider: Color(0xFF27432F),
          success: Color(0xFF5DAD84),
          warning: Color(0xFFCCA440),
          error: Color(0xFFD07A72),
          navBackground: Color(0xFF142519),
          navSelectedBg: Color(0xFF213B2B),
          navSelectedFg: Color(0xFF6BB89A),
          navUnselectedFg: Color(0xFF8DB09A),
          buttonPrimaryBg: Color(0xFF6BB89A),
          buttonPrimaryFg: Color(0xFF0D1F17),
          sakura: Color(0xFFD890A6),
          peach: Color(0xFFDC9E7B),
          honey: Color(0xFFD4AE3A),
          teal: Color(0xFF6BAED4),
          brown: Color(0xFFC59B78),
          olive: Color(0xFF9BB07C),
          isDark: true,
        ),

      // 2. Sakura Bếp Hồng (lấy cảm hứng từ Sakura Garden trong hình 2)
      (SmartCookSeason.sakura, false) => const SmartCookColors(
          primary: Color(0xFFB13D66),
          primaryDeep: Color(0xFF89274B),
          primarySoft: Color(0xFFF9E9EE),
          secondary: Color(0xFF9A6D53),
          accent: Color(0xFFE08C6D),
          background: Color(0xFFFCF6F8),
          surface: Color(0xFFFFFFFF),
          surfaceSecondary: Color(0xFFF5EBEE),
          surfaceElevated: Color(0xFFFBF0F4),
          textPrimary: Color(0xFF2C2025),
          textSecondary: Color(0xFF76636B),
          divider: Color(0xFFEEDCE2),
          success: Color(0xFF478365),
          warning: Color(0xFFC68536),
          error: Color(0xFFC0565B),
          navBackground: Color(0xFFFFFFFF),
          navSelectedBg: Color(0xFFF7E2E9),
          navSelectedFg: Color(0xFF89274B),
          navUnselectedFg: Color(0xFF7A6870),
          buttonPrimaryBg: Color(0xFFB13D66),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFD46A8E),
          peach: Color(0xFFE49477),
          honey: Color(0xFFD8A24A),
          teal: Color(0xFF488E84),
          brown: Color(0xFF8D634E),
          olive: Color(0xFF6B7D4E),
          isDark: false,
        ),
      (SmartCookSeason.sakura, true) => const SmartCookColors(
          primary: Color(0xFFE193AE),
          primaryDeep: Color(0xFFB55D7D),
          primarySoft: Color(0xFF332229),
          secondary: Color(0xFFD6AD84),
          accent: Color(0xFFE1A084),
          background: Color(0xFF151214),
          surface: Color(0xFF241D20),
          surfaceSecondary: Color(0xFF1C1719),
          surfaceElevated: Color(0xFF2E2428),
          textPrimary: Color(0xFFF5F0F2),
          textSecondary: Color(0xFFBCAAB1),
          divider: Color(0xFF3D3035),
          success: Color(0xFF7FB395),
          warning: Color(0xFFD9A660),
          error: Color(0xFFD68084),
          navBackground: Color(0xFF1C1719),
          navSelectedBg: Color(0xFF34242B),
          navSelectedFg: Color(0xFFE193AE),
          navUnselectedFg: Color(0xFFBCAAB1),
          buttonPrimaryBg: Color(0xFFE193AE),
          buttonPrimaryFg: Color(0xFF181114),
          sakura: Color(0xFFE193AE),
          peach: Color(0xFFDF9E82),
          honey: Color(0xFFDAB168),
          teal: Color(0xFF7BB8AE),
          brown: Color(0xFFC89D7A),
          olive: Color(0xFF9FB280),
          isDark: true,
        ),

      // 3. Xuân Thảo Mộc — Mint + Blush Pink + Peach (completely different from greens!)
      (SmartCookSeason.spring, false) => const SmartCookColors(
          primary: Color(0xFF4ABFA0),
          primaryDeep: Color(0xFF2D9A80),
          primarySoft: Color(0xFFE2F6F1),
          secondary: Color(0xFFE8A4B0),
          accent: Color(0xFFF0956A),
          background: Color(0xFFF5FBF8),
          surface: Color(0xFFFFFFFF),
          surfaceSecondary: Color(0xFFEAF8F3),
          surfaceElevated: Color(0xFFF2FBF7),
          textPrimary: Color(0xFF1A2E28),
          textSecondary: Color(0xFF547568),
          divider: Color(0xFFC8E9E0),
          success: Color(0xFF3A9070),
          warning: Color(0xFFD4874E),
          error: Color(0xFFC05060),
          navBackground: Color(0xFFFFFFFF),
          navSelectedBg: Color(0xFFD5F2EA),
          navSelectedFg: Color(0xFF2D9A80),
          navUnselectedFg: Color(0xFF5A7B6E),
          buttonPrimaryBg: Color(0xFF4ABFA0),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFE8A4B0),
          peach: Color(0xFFF0956A),
          honey: Color(0xFFE8C060),
          teal: Color(0xFF4ABFA0),
          brown: Color(0xFF8A6248),
          olive: Color(0xFF5A8A60),
          isDark: false,
        ),
      // Spring Dark — deep sage + mint glow + blush accent
      (SmartCookSeason.spring, true) => const SmartCookColors(
          primary: Color(0xFF7ED4B8),
          primaryDeep: Color(0xFF4DAA90),
          primarySoft: Color(0xFF1A2E27),
          secondary: Color(0xFFD4848F),
          accent: Color(0xFFE89060),
          background: Color(0xFF111E1A),
          surface: Color(0xFF1C2E28),
          surfaceSecondary: Color(0xFF162420),
          surfaceElevated: Color(0xFF233C34),
          textPrimary: Color(0xFFEBF5F1),
          textSecondary: Color(0xFF8DBDAD),
          divider: Color(0xFF264038),
          success: Color(0xFF60B494),
          warning: Color(0xFFD0944E),
          error: Color(0xFFD07878),
          navBackground: Color(0xFF162420),
          navSelectedBg: Color(0xFF233C34),
          navSelectedFg: Color(0xFF7ED4B8),
          navUnselectedFg: Color(0xFF8DBDAD),
          buttonPrimaryBg: Color(0xFF7ED4B8),
          buttonPrimaryFg: Color(0xFF0F1E1A),
          sakura: Color(0xFFD4848F),
          peach: Color(0xFFDD9E7A),
          honey: Color(0xFFDAB165),
          teal: Color(0xFF7ED4B8),
          brown: Color(0xFFC79D78),
          olive: Color(0xFF9EB47E),
          isDark: true,
        ),

      // 4. Ngọc Bích Thanh Mát (Xanh ngọc dịu)
      (SmartCookSeason.summer, false) => const SmartCookColors(
          primary: Color(0xFF20756D),
          primaryDeep: Color(0xFF15544E),
          primarySoft: Color(0xFFE3F1EE),
          secondary: Color(0xFF987554),
          accent: Color(0xFFD1855A),
          background: Color(0xFFF4F8F7),
          surface: Color(0xFFFFFFFF),
          surfaceSecondary: Color(0xFFE9F0EE),
          surfaceElevated: Color(0xFFF0F6F4),
          textPrimary: Color(0xFF1D2C2A),
          textSecondary: Color(0xFF5E6F6C),
          divider: Color(0xFFDCE6E4),
          success: Color(0xFF3C836B),
          warning: Color(0xFFC48638),
          error: Color(0xFFC05F58),
          navBackground: Color(0xFFFFFFFF),
          navSelectedBg: Color(0xFFE1F0ED),
          navSelectedFg: Color(0xFF15544E),
          navUnselectedFg: Color(0xFF6A7A77),
          buttonPrimaryBg: Color(0xFF20756D),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFD47893),
          peach: Color(0xFFE1946F),
          honey: Color(0xFFD7A344),
          teal: Color(0xFF20756D),
          brown: Color(0xFF8B6348),
          olive: Color(0xFF647D4B),
          isDark: false,
        ),
      (SmartCookSeason.summer, true) => const SmartCookColors(
          primary: Color(0xFF7EC4BA),
          primaryDeep: Color(0xFF4D948B),
          primarySoft: Color(0xFF203331),
          secondary: Color(0xFFD6AD84),
          accent: Color(0xFFD99B78),
          background: Color(0xFF111817),
          surface: Color(0xFF1D2927),
          surfaceSecondary: Color(0xFF16201F),
          surfaceElevated: Color(0xFF243432),
          textPrimary: Color(0xFFF0F5F4),
          textSecondary: Color(0xFFA5B7B4),
          divider: Color(0xFF304240),
          success: Color(0xFF78B49A),
          warning: Color(0xFFD6A25C),
          error: Color(0xFFD27D75),
          navBackground: Color(0xFF16201F),
          navSelectedBg: Color(0xFF233533),
          navSelectedFg: Color(0xFF7EC4BA),
          navUnselectedFg: Color(0xFFA5B7B4),
          buttonPrimaryBg: Color(0xFF7EC4BA),
          buttonPrimaryFg: Color(0xFF101716),
          sakura: Color(0xFFD790A5),
          peach: Color(0xFFDC9E7B),
          honey: Color(0xFFD8AE62),
          teal: Color(0xFF7EC4BA),
          brown: Color(0xFFC59B78),
          olive: Color(0xFF9AB07B),
          isDark: true,
        ),

      // 5. Mật Ong Gốm Ấm
      (SmartCookSeason.autumn, false) => const SmartCookColors(
          primary: Color(0xFFB3682D),
          primaryDeep: Color(0xFF83481B),
          primarySoft: Color(0xFFF6EBE0),
          secondary: Color(0xFF476953),
          accent: Color(0xFFD4973D),
          background: Color(0xFFFBF6EE),
          surface: Color(0xFFFFFDFA),
          surfaceSecondary: Color(0xFFF2E9DC),
          surfaceElevated: Color(0xFFF8F1E6),
          textPrimary: Color(0xFF2D241D),
          textSecondary: Color(0xFF75685D),
          divider: Color(0xFFE8DDD0),
          success: Color(0xFF4E7F5E),
          warning: Color(0xFFC58435),
          error: Color(0xFFB85B50),
          navBackground: Color(0xFFFFFDFA),
          navSelectedBg: Color(0xFFF5E6D6),
          navSelectedFg: Color(0xFF83481B),
          navUnselectedFg: Color(0xFF7B6E63),
          buttonPrimaryBg: Color(0xFFB3682D),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFD67C95),
          peach: Color(0xFFE19168),
          honey: Color(0xFFD4973D),
          teal: Color(0xFF45877D),
          brown: Color(0xFF8D5D3E),
          olive: Color(0xFF6C7F49),
          isDark: false,
        ),
      (SmartCookSeason.autumn, true) => const SmartCookColors(
          primary: Color(0xFFD6AD84),
          primaryDeep: Color(0xFFA6784E),
          primarySoft: Color(0xFF31271F),
          secondary: Color(0xFF8FC5A5),
          accent: Color(0xFFD8AE5E),
          background: Color(0xFF181411),
          surface: Color(0xFF26201B),
          surfaceSecondary: Color(0xFF1F1A16),
          surfaceElevated: Color(0xFF302821),
          textPrimary: Color(0xFFF5EFE8),
          textSecondary: Color(0xFFB8ACA0),
          divider: Color(0xFF3E352E),
          success: Color(0xFF81B292),
          warning: Color(0xFFD8A45C),
          error: Color(0xFFD27D73),
          navBackground: Color(0xFF1F1A16),
          navSelectedBg: Color(0xFF33281F),
          navSelectedFg: Color(0xFFD6AD84),
          navUnselectedFg: Color(0xFFB8ACA0),
          buttonPrimaryBg: Color(0xFFD6AD84),
          buttonPrimaryFg: Color(0xFF181411),
          sakura: Color(0xFFD992A7),
          peach: Color(0xFFDE9F7B),
          honey: Color(0xFFD8AE5E),
          teal: Color(0xFF7CB7AD),
          brown: Color(0xFFD6AD84),
          olive: Color(0xFF9FB17D),
          isDark: true,
        ),

      // 6. Xanh Rêu Tối Giản — Moss olive + earth brown + bronze (completely unique)
      (SmartCookSeason.winter, false) => const SmartCookColors(
          primary: Color(0xFF5C6B45),
          primaryDeep: Color(0xFF3E4A2E),
          primarySoft: Color(0xFFEBEDE3),
          secondary: Color(0xFF8B6B4A),
          accent: Color(0xFFC4A882),
          background: Color(0xFFF4F2ED),
          surface: Color(0xFFFDFCF8),
          surfaceSecondary: Color(0xFFECEAE2),
          surfaceElevated: Color(0xFFF5F3EE),
          textPrimary: Color(0xFF25231A),
          textSecondary: Color(0xFF6A6655),
          divider: Color(0xFFDEDCD2),
          success: Color(0xFF547050),
          warning: Color(0xFFA8832A),
          error: Color(0xFFB35A52),
          navBackground: Color(0xFFFDFCF8),
          navSelectedBg: Color(0xFFE6E3D7),
          navSelectedFg: Color(0xFF3E4A2E),
          navUnselectedFg: Color(0xFF716E5E),
          buttonPrimaryBg: Color(0xFF5C6B45),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFCF7B93),
          peach: Color(0xFFD0916A),
          honey: Color(0xFFC4A882),
          teal: Color(0xFF5A7A6E),
          brown: Color(0xFF8B6B4A),
          olive: Color(0xFF5C6B45),
          isDark: false,
        ),
      // Winter Dark — deep moss + warm stone + bronze highlights
      (SmartCookSeason.winter, true) => const SmartCookColors(
          primary: Color(0xFF9BAD7C),
          primaryDeep: Color(0xFF6A8054),
          primarySoft: Color(0xFF262C1E),
          secondary: Color(0xFFC4A882),
          accent: Color(0xFFB89A6E),
          background: Color(0xFF1E2418),
          surface: Color(0xFF2A3020),
          surfaceSecondary: Color(0xFF232918),
          surfaceElevated: Color(0xFF333C28),
          textPrimary: Color(0xFFECEDE4),
          textSecondary: Color(0xFFA4AC90),
          divider: Color(0xFF384230),
          success: Color(0xFF80A870),
          warning: Color(0xFFBEA052),
          error: Color(0xFFCE7A72),
          navBackground: Color(0xFF232918),
          navSelectedBg: Color(0xFF333C28),
          navSelectedFg: Color(0xFF9BAD7C),
          navUnselectedFg: Color(0xFFA4AC90),
          buttonPrimaryBg: Color(0xFF9BAD7C),
          buttonPrimaryFg: Color(0xFF1E2418),
          sakura: Color(0xFFD591A5),
          peach: Color(0xFFDA9E78),
          honey: Color(0xFFB89A6E),
          teal: Color(0xFF7A9E8E),
          brown: Color(0xFFC4A882),
          olive: Color(0xFF9BAD7C),
          isDark: true,
        ),

      // 7. Mùa Gặt Vàng (Challenge - Mùa màng)
      (SmartCookSeason.harvestSeason, false) => const SmartCookColors(
          primary: Color(0xFFC27803),
          primaryDeep: Color(0xFF925600),
          primarySoft: Color(0xFFFDF1D6),
          secondary: Color(0xFF3E6B48),
          accent: Color(0xFFE08B1A),
          background: Color(0xFFFFFAF0),
          surface: Color(0xFFFFFFFF),
          surfaceSecondary: Color(0xFFF7EBD2),
          surfaceElevated: Color(0xFFFFFFFF),
          textPrimary: Color(0xFF2B2111),
          textSecondary: Color(0xFF6E5C3E),
          divider: Color(0xFFE7D8B7),
          success: Color(0xFF2F855A),
          warning: Color(0xFFD97706),
          error: Color(0xFFC53030),
          navBackground: Color(0xFFFFFDF7),
          navSelectedBg: Color(0xFFFDF1D6),
          navSelectedFg: Color(0xFF925600),
          navUnselectedFg: Color(0xFF73644B),
          buttonPrimaryBg: Color(0xFFC27803),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFE08D97),
          peach: Color(0xFFEBA86D),
          honey: Color(0xFFF0B429),
          teal: Color(0xFF3E6B48),
          brown: Color(0xFF9E6B43),
          olive: Color(0xFF7A8B45),
          isDark: false,
        ),
      (SmartCookSeason.harvestSeason, true) => const SmartCookColors(
          primary: Color(0xFFF5B73B),
          primaryDeep: Color(0xFFD18E17),
          primarySoft: Color(0xFF2E2412),
          secondary: Color(0xFF7BC48A),
          accent: Color(0xFFFFCD6B),
          background: Color(0xFF1B170F),
          surface: Color(0xFF252016),
          surfaceSecondary: Color(0xFF30291C),
          surfaceElevated: Color(0xFF372F20),
          textPrimary: Color(0xFFF8F2E4),
          textSecondary: Color(0xFFC8BCA3),
          divider: Color(0xFF423927),
          success: Color(0xFF68D391),
          warning: Color(0xFFF6AD55),
          error: Color(0xFFFC8181),
          navBackground: Color(0xFF211C13),
          navSelectedBg: Color(0xFF362B17),
          navSelectedFg: Color(0xFFF5B73B),
          navUnselectedFg: Color(0xFFABA089),
          buttonPrimaryBg: Color(0xFFF5B73B),
          buttonPrimaryFg: Color(0xFF1B170F),
          sakura: Color(0xFFE69FA9),
          peach: Color(0xFFF2B679),
          honey: Color(0xFFF5B73B),
          teal: Color(0xFF7BC48A),
          brown: Color(0xFFC79D78),
          olive: Color(0xFFA2B571),
          isDark: true,
        ),

      // 8. Địa Trung Hải Ý (Challenge - Đất nước Ý)
      (SmartCookSeason.countryItaly, false) => const SmartCookColors(
          primary: Color(0xFF155EEF),
          primaryDeep: Color(0xFF0E43B3),
          primarySoft: Color(0xFFE3ECFF),
          secondary: Color(0xFF2A7B56),
          accent: Color(0xFFEAB308),
          background: Color(0xFFF5F8FF),
          surface: Color(0xFFFFFFFF),
          surfaceSecondary: Color(0xFFE9F0FC),
          surfaceElevated: Color(0xFFFFFFFF),
          textPrimary: Color(0xFF10213D),
          textSecondary: Color(0xFF4E6282),
          divider: Color(0xFFD5E1F6),
          success: Color(0xFF16A34A),
          warning: Color(0xFFD97706),
          error: Color(0xFFDC2626),
          navBackground: Color(0xFFFAFBFD),
          navSelectedBg: Color(0xFFE3ECFF),
          navSelectedFg: Color(0xFF0E43B3),
          navUnselectedFg: Color(0xFF5D7090),
          buttonPrimaryBg: Color(0xFF155EEF),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFE48499),
          peach: Color(0xFFEB9B6D),
          honey: Color(0xFFEAB308),
          teal: Color(0xFF1D8F7E),
          brown: Color(0xFF9C7250),
          olive: Color(0xFF6B8E4E),
          isDark: false,
        ),
      (SmartCookSeason.countryItaly, true) => const SmartCookColors(
          primary: Color(0xFF6EA8FF),
          primaryDeep: Color(0xFF3B82F6),
          primarySoft: Color(0xFF1B2B47),
          secondary: Color(0xFF69C99B),
          accent: Color(0xFFFACC15),
          background: Color(0xFF111927),
          surface: Color(0xFF182336),
          surfaceSecondary: Color(0xFF202D45),
          surfaceElevated: Color(0xFF273652),
          textPrimary: Color(0xFFEEF4FF),
          textSecondary: Color(0xFFA9BBD6),
          divider: Color(0xFF2D3E5E),
          success: Color(0xFF4ADE80),
          warning: Color(0xFFFBBF24),
          error: Color(0xFFF87171),
          navBackground: Color(0xFF141E2F),
          navSelectedBg: Color(0xFF1F3254),
          navSelectedFg: Color(0xFF7CB2FF),
          navUnselectedFg: Color(0xFF93A6C4),
          buttonPrimaryBg: Color(0xFF6EA8FF),
          buttonPrimaryFg: Color(0xFF0D1624),
          sakura: Color(0xFFE596AC),
          peach: Color(0xFFF0AD82),
          honey: Color(0xFFFACC15),
          teal: Color(0xFF69C99B),
          brown: Color(0xFFC59B78),
          olive: Color(0xFF8DB36B),
          isDark: true,
        ),

      // 9. Lễ Hội Lồng Đèn (Challenge - Lễ hội văn hóa)
      (SmartCookSeason.festivalTet, false) => const SmartCookColors(
          primary: Color(0xFFB91C1C),
          primaryDeep: Color(0xFF881313),
          primarySoft: Color(0xFFFDE8E6),
          secondary: Color(0xFFC2820A),
          accent: Color(0xFFD97706),
          background: Color(0xFFFFF6F4),
          surface: Color(0xFFFFFFFF),
          surfaceSecondary: Color(0xFFFBE9E5),
          surfaceElevated: Color(0xFFFFFFFF),
          textPrimary: Color(0xFF2D1212),
          textSecondary: Color(0xFF754C4C),
          divider: Color(0xFFF0D2CD),
          success: Color(0xFF15803D),
          warning: Color(0xFFD97706),
          error: Color(0xFF991B1B),
          navBackground: Color(0xFFFFFAF9),
          navSelectedBg: Color(0xFFFDE8E6),
          navSelectedFg: Color(0xFF991B1B),
          navUnselectedFg: Color(0xFF7E5757),
          buttonPrimaryBg: Color(0xFFB91C1C),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFE26D7E),
          peach: Color(0xFFE58F65),
          honey: Color(0xFFF59E0B),
          teal: Color(0xFF3E7B6D),
          brown: Color(0xFF8F5D43),
          olive: Color(0xFF7B8746),
          isDark: false,
        ),
      (SmartCookSeason.festivalTet, true) => const SmartCookColors(
          primary: Color(0xFFF87171),
          primaryDeep: Color(0xFFDC2626),
          primarySoft: Color(0xFF341819),
          secondary: Color(0xFFFBBF24),
          accent: Color(0xFFF59E0B),
          background: Color(0xFF1D1113),
          surface: Color(0xFF29171A),
          surfaceSecondary: Color(0xFF361F23),
          surfaceElevated: Color(0xFF3F252A),
          textPrimary: Color(0xFFFFF1EF),
          textSecondary: Color(0xFFD5B3B0),
          divider: Color(0xFF4B2D32),
          success: Color(0xFF4ADE80),
          warning: Color(0xFFFBBF24),
          error: Color(0xFFFCA5A5),
          navBackground: Color(0xFF231417),
          navSelectedBg: Color(0xFF3D1D22),
          navSelectedFg: Color(0xFFFCA5A5),
          navUnselectedFg: Color(0xFFB99592),
          buttonPrimaryBg: Color(0xFFF87171),
          buttonPrimaryFg: Color(0xFF1D1113),
          sakura: Color(0xFFF08A9B),
          peach: Color(0xFFF4A27B),
          honey: Color(0xFFFBBF24),
          teal: Color(0xFF6BB5A2),
          brown: Color(0xFFC99980),
          olive: Color(0xFF9EB074),
          isDark: true,
        ),

      // 10. Paris Hoàng Hôn (VIP - Đất nước Pháp)
      (SmartCookSeason.countryFrance, false) => const SmartCookColors(
          primary: Color(0xFF2D4380),
          primaryDeep: Color(0xFF192754),
          primarySoft: Color(0xFFE4EAF9),
          secondary: Color(0xFFB15872),
          accent: Color(0xFFD69A4B),
          background: Color(0xFFF6F2FA),
          surface: Color(0xFFFCFAFF),
          surfaceSecondary: Color(0xFFECE5F6),
          surfaceElevated: Color(0xFFFFFFFF),
          textPrimary: Color(0xFF181E34),
          textSecondary: Color(0xFF575E78),
          divider: Color(0xFFD7D1E6),
          success: Color(0xFF2A7D5B),
          warning: Color(0xFFC88B3A),
          error: Color(0xFFBB364A),
          navBackground: Color(0xFFF8F4FC),
          navSelectedBg: Color(0xFFE4EAF9),
          navSelectedFg: Color(0xFF192754),
          navUnselectedFg: Color(0xFF5E6580),
          buttonPrimaryBg: Color(0xFF2D4380),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFC7738E),
          peach: Color(0xFFDF9E72),
          honey: Color(0xFFD69A4B),
          teal: Color(0xFF4A7C86),
          brown: Color(0xFF8A6856),
          olive: Color(0xFF6F7B55),
          isDark: false,
          isVip: true,
        ),
      (SmartCookSeason.countryFrance, true) => const SmartCookColors(
          primary: Color(0xFFA7BCFF),
          primaryDeep: Color(0xFF657FD4),
          primarySoft: Color(0xFF1F2745),
          secondary: Color(0xFFE6A1B7),
          accent: Color(0xFFEDBC74),
          background: Color(0xFF13172B),
          surface: Color(0xFF1B2038),
          surfaceSecondary: Color(0xFF242A48),
          surfaceElevated: Color(0xFF2D3456),
          textPrimary: Color(0xFFF3F4FC),
          textSecondary: Color(0xFFB3B9D4),
          divider: Color(0xFF33395C),
          success: Color(0xFF6FD0A4),
          warning: Color(0xFFE7B673),
          error: Color(0xFFF08A98),
          navBackground: Color(0xFF14182C),
          navSelectedBg: Color(0xFF262D50),
          navSelectedFg: Color(0xFFB8C9FF),
          navUnselectedFg: Color(0xFF9AA1BE),
          buttonPrimaryBg: Color(0xFFA7BCFF),
          buttonPrimaryFg: Color(0xFF101324),
          sakura: Color(0xFFE6A1B7),
          peach: Color(0xFFE8B78E),
          honey: Color(0xFFEDBC74),
          teal: Color(0xFF7AB8C2),
          brown: Color(0xFFC2A38C),
          olive: Color(0xFF9CA980),
          isDark: true,
          isVip: true,
        ),

      // 11. BTS Borahae (VIP - Âm nhạc & Ngân hà tím)
      (SmartCookSeason.bts, false) => const SmartCookColors(
          primary: Color(0xFF7232EB),
          primaryDeep: Color(0xFF4F1AA8),
          primarySoft: Color(0xFFE9DEFF),
          secondary: Color(0xFFB362FF),
          accent: Color(0xFFF04DA2),
          background: Color(0xFFF4ECFF),
          surface: Color(0xFFFCF9FF),
          surfaceSecondary: Color(0xFFE8DCFA),
          surfaceElevated: Color(0xFFFFFFFF),
          textPrimary: Color(0xFF1F113B),
          textSecondary: Color(0xFF604D84),
          divider: Color(0xFFDCCDF4),
          success: Color(0xFF199B52),
          warning: Color(0xFFD97B12),
          error: Color(0xFFD92D4E),
          navBackground: Color(0xFFF8F2FF),
          navSelectedBg: Color(0xFFE6D9FF),
          navSelectedFg: Color(0xFF4F1AA8),
          navUnselectedFg: Color(0xFF6A568E),
          buttonPrimaryBg: Color(0xFF7232EB),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFF04DA2),
          peach: Color(0xFFF49A7A),
          honey: Color(0xFFF5B73B),
          teal: Color(0xFF4CA59C),
          brown: Color(0xFF8C6B82),
          olive: Color(0xFF768B6B),
          isDark: false,
          isVip: true,
        ),
      (SmartCookSeason.bts, true) => const SmartCookColors(
          primary: Color(0xFFC58CFF),
          primaryDeep: Color(0xFF9333EA),
          primarySoft: Color(0xFF281647),
          secondary: Color(0xFFA78BFA),
          accent: Color(0xFFF472B6),
          background: Color(0xFF140F28),
          surface: Color(0xFF1E1636),
          surfaceSecondary: Color(0xFF281E47),
          surfaceElevated: Color(0xFF322657),
          textPrimary: Color(0xFFF7F0FF),
          textSecondary: Color(0xFFC4B3DF),
          divider: Color(0xFF3E2D60),
          success: Color(0xFF4ADE80),
          warning: Color(0xFFFBBF24),
          error: Color(0xFFF87171),
          navBackground: Color(0xFF150E2A),
          navSelectedBg: Color(0xFF321E59),
          navSelectedFg: Color(0xFFDDBBFF),
          navUnselectedFg: Color(0xFFA796C6),
          buttonPrimaryBg: Color(0xFFC58CFF),
          buttonPrimaryFg: Color(0xFF110B22),
          sakura: Color(0xFFF472B6),
          peach: Color(0xFFF7AE92),
          honey: Color(0xFFFACC15),
          teal: Color(0xFF6BC5BA),
          brown: Color(0xFFB596AC),
          olive: Color(0xFF95AE8A),
          isDark: true,
          isVip: true,
        ),

      // 12. Blackpink Rose (VIP - Nhung đen & Hồng Neon rực rỡ)
      (SmartCookSeason.blackpink, false) => const SmartCookColors(
          primary: Color(0xFFE11968),
          primaryDeep: Color(0xFF181116),
          primarySoft: Color(0xFFFFDDE9),
          secondary: Color(0xFF241B21),
          accent: Color(0xFFFF5299),
          background: Color(0xFFFFEEF4),
          surface: Color(0xFFFFF8FA),
          surfaceSecondary: Color(0xFFFCE0EC),
          surfaceElevated: Color(0xFFFFFFFF),
          textPrimary: Color(0xFF181015),
          textSecondary: Color(0xFF6A485B),
          divider: Color(0xFFF0C6D9),
          success: Color(0xFF178243),
          warning: Color(0xFFD97706),
          error: Color(0xFFBE123C),
          navBackground: Color(0xFFFFF2F6),
          navSelectedBg: Color(0xFFFFD8E7),
          navSelectedFg: Color(0xFFBA1255),
          navUnselectedFg: Color(0xFF6A485B),
          buttonPrimaryBg: Color(0xFF1A1217),
          buttonPrimaryFg: Color(0xFFFFFFFF),
          sakura: Color(0xFFFF5299),
          peach: Color(0xFFF2988E),
          honey: Color(0xFFE5A93B),
          teal: Color(0xFF3E8E87),
          brown: Color(0xFF7D5564),
          olive: Color(0xFF6E7D63),
          isDark: false,
          isVip: true,
        ),
      (SmartCookSeason.blackpink, true) => const SmartCookColors(
          primary: Color(0xFFFF63A4),
          primaryDeep: Color(0xFFD61864),
          primarySoft: Color(0xFF361426),
          secondary: Color(0xFFF6C2D7),
          accent: Color(0xFFFF8EC0),
          background: Color(0xFF171015),
          surface: Color(0xFF20161D),
          surfaceSecondary: Color(0xFF2B1E28),
          surfaceElevated: Color(0xFF372633),
          textPrimary: Color(0xFFFFF3F7),
          textSecondary: Color(0xFFDAB7C7),
          divider: Color(0xFF452E3E),
          success: Color(0xFF4ADE80),
          warning: Color(0xFFFBBF24),
          error: Color(0xFFFB7185),
          navBackground: Color(0xFF140E12),
          navSelectedBg: Color(0xFF3F172C),
          navSelectedFg: Color(0xFFFF88BA),
          navUnselectedFg: Color(0xFFB695A6),
          buttonPrimaryBg: Color(0xFFFF63A4),
          buttonPrimaryFg: Color(0xFF110B0F),
          sakura: Color(0xFFFF8EC0),
          peach: Color(0xFFF5AC9E),
          honey: Color(0xFFF3C35F),
          teal: Color(0xFF6BC0B7),
          brown: Color(0xFFC295A6),
          olive: Color(0xFF93A886),
          isDark: true,
          isVip: true,
        ),
      _ => SmartCookColors.forSeason(SmartCookSeason.classic, brightness),
    };
  }

  @override
  SmartCookColors copyWith({
    Color? primary,
    Color? primaryDeep,
    Color? primarySoft,
    Color? secondary,
    Color? accent,
    Color? background,
    Color? surface,
    Color? surfaceSecondary,
    Color? surfaceElevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? divider,
    Color? success,
    Color? warning,
    Color? error,
    Color? navBackground,
    Color? navSelectedBg,
    Color? navSelectedFg,
    Color? navUnselectedFg,
    Color? buttonPrimaryBg,
    Color? buttonPrimaryFg,
    Color? sakura,
    Color? peach,
    Color? honey,
    Color? teal,
    Color? brown,
    Color? olive,
    bool? isDark,
    bool? isVip,
  }) {
    return SmartCookColors(
      primary: primary ?? this.primary,
      primaryDeep: primaryDeep ?? this.primaryDeep,
      primarySoft: primarySoft ?? this.primarySoft,
      secondary: secondary ?? this.secondary,
      accent: accent ?? this.accent,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceSecondary: surfaceSecondary ?? this.surfaceSecondary,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      divider: divider ?? this.divider,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      navBackground: navBackground ?? this.navBackground,
      navSelectedBg: navSelectedBg ?? this.navSelectedBg,
      navSelectedFg: navSelectedFg ?? this.navSelectedFg,
      navUnselectedFg: navUnselectedFg ?? this.navUnselectedFg,
      buttonPrimaryBg: buttonPrimaryBg ?? this.buttonPrimaryBg,
      buttonPrimaryFg: buttonPrimaryFg ?? this.buttonPrimaryFg,
      sakura: sakura ?? this.sakura,
      peach: peach ?? this.peach,
      honey: honey ?? this.honey,
      teal: teal ?? this.teal,
      brown: brown ?? this.brown,
      olive: olive ?? this.olive,
      isDark: isDark ?? this.isDark,
      isVip: isVip ?? this.isVip,
    );
  }

  @override
  SmartCookColors lerp(ThemeExtension<SmartCookColors>? other, double t) {
    if (other is! SmartCookColors) return this;
    return SmartCookColors(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDeep: Color.lerp(primaryDeep, other.primaryDeep, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSecondary: Color.lerp(surfaceSecondary, other.surfaceSecondary, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      navBackground: Color.lerp(navBackground, other.navBackground, t)!,
      navSelectedBg: Color.lerp(navSelectedBg, other.navSelectedBg, t)!,
      navSelectedFg: Color.lerp(navSelectedFg, other.navSelectedFg, t)!,
      navUnselectedFg: Color.lerp(navUnselectedFg, other.navUnselectedFg, t)!,
      buttonPrimaryBg: Color.lerp(buttonPrimaryBg, other.buttonPrimaryBg, t)!,
      buttonPrimaryFg: Color.lerp(buttonPrimaryFg, other.buttonPrimaryFg, t)!,
      sakura: Color.lerp(sakura, other.sakura, t)!,
      peach: Color.lerp(peach, other.peach, t)!,
      honey: Color.lerp(honey, other.honey, t)!,
      teal: Color.lerp(teal, other.teal, t)!,
      brown: Color.lerp(brown, other.brown, t)!,
      olive: Color.lerp(olive, other.olive, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
      isVip: t < 0.5 ? isVip : other.isVip,
    );
  }
}

/// Hệ thống Typography thống nhất sử dụng font BeVietnamPro.
class SmartCookTypography {
  SmartCookTypography(this.colors);
  final SmartCookColors colors;

  static const String fontFamily = 'BeVietnamPro';

  TextStyle get display => TextStyle(
        fontFamily: fontFamily,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        height: 1.18,
        letterSpacing: -0.6,
        color: colors.textPrimary,
      );

  TextStyle get h1 => TextStyle(
        fontFamily: fontFamily,
        fontSize: 23,
        fontWeight: FontWeight.w800,
        height: 1.22,
        letterSpacing: -0.4,
        color: colors.textPrimary,
      );

  TextStyle get h2 => TextStyle(
        fontFamily: fontFamily,
        fontSize: 18.5,
        fontWeight: FontWeight.w700,
        height: 1.26,
        letterSpacing: -0.2,
        color: colors.textPrimary,
      );

  TextStyle get h3 => TextStyle(
        fontFamily: fontFamily,
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        height: 1.32,
        letterSpacing: -0.1,
        color: colors.textPrimary,
      );

  TextStyle get bodyLarge => TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        height: 1.48,
        color: colors.textPrimary,
      );

  TextStyle get bodyMedium => TextStyle(
        fontFamily: fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.46,
        color: colors.textPrimary,
      );

  TextStyle get bodySmall => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        height: 1.42,
        color: colors.textSecondary,
      );

  TextStyle get label => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        height: 1.26,
        letterSpacing: 0.1,
        color: colors.textPrimary,
      );

  TextStyle get caption => TextStyle(
        fontFamily: fontFamily,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        height: 1.28,
        letterSpacing: 0.15,
        color: colors.textSecondary,
      );
}
