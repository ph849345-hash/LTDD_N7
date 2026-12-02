import 'package:flutter/material.dart';
import 'design_tokens.dart';

export 'design_tokens.dart';
export 'motion_config.dart';

/// Bảng màu mặc định (Classic Light) dùng làm fallback cho tham số const tĩnh.
/// Mọi Widget giao diện nên đọc màu động từ `context.scColors`.
class AppColors {
  static const forest = Color(0xFF315B49);
  static const forestDark = Color(0xFF234637);
  static const forestSoft = Color(0xFFE6EFE8);
  static const mint = Color(0xFFF0F1EB);
  static const canvas = Color(0xFFF7F6F0);
  static const white = Color(0xFFFFFFFF);
  static const ink = Color(0xFF26342C);
  static const muted = Color(0xFF737C73);
  static const line = Color(0xFFE5E8E0);
  static const orange = Color(0xFFBE8660);
  static const red = Color(0xFFB96259);
  static const blue = Color(0xFF62866C);
}

extension SmartCookThemeContext on BuildContext {
  SmartCookColors get scColors =>
      Theme.of(this).extension<SmartCookColors>() ??
      SmartCookColors.forSeason(SmartCookSeason.classic, Brightness.light);

  SmartCookTypography get scText => SmartCookTypography(scColors);
}

class AppTheme {
  static ThemeData get light => build(SmartCookSeason.classic, Brightness.light);
  static ThemeData get dark => build(SmartCookSeason.classic, Brightness.dark);

  static ThemeData build(SmartCookSeason season, Brightness brightness) {
    final c = SmartCookColors.forSeason(season, brightness);
    final t = SmartCookTypography(c);

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.buttonPrimaryFg,
      primaryContainer: c.primarySoft,
      onPrimaryContainer: c.primaryDeep,
      secondary: c.secondary,
      onSecondary: Colors.white,
      secondaryContainer: c.surfaceSecondary,
      onSecondaryContainer: c.textPrimary,
      tertiary: c.accent,
      onTertiary: Colors.white,
      error: c.error,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.textPrimary,
      onSurfaceVariant: c.textSecondary,
      outline: c.divider,
      outlineVariant: c.divider,
      surfaceContainerHighest: c.surfaceSecondary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: SmartCookTypography.fontFamily,
      scaffoldBackgroundColor: c.background,
      colorScheme: colorScheme,
      dividerColor: c.divider,
      extensions: [c],
      textTheme: TextTheme(
        displaySmall: t.display,
        headlineLarge: t.h1,
        headlineMedium: t.h2,
        titleLarge: t.h2,
        titleMedium: t.h3,
        bodyLarge: t.bodyLarge,
        bodyMedium: t.bodyMedium,
        bodySmall: t.bodySmall,
        labelLarge: t.label,
        labelSmall: t.caption,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: t.h2,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: t.bodyMedium.copyWith(color: c.textSecondary),
        labelStyle: t.label.copyWith(color: c.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
          borderSide: BorderSide(color: c.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
          borderSide: BorderSide(color: c.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
          borderSide: BorderSide(color: c.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
          borderSide: BorderSide(color: c.error),
        ),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.lg),
          side: BorderSide(color: c.divider),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.lg),
        ),
        titleTextStyle: t.h2,
        contentTextStyle: t.bodyMedium.copyWith(color: c.textSecondary),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.isDark ? c.surfaceSecondary : c.primaryDeep,
        contentTextStyle: t.bodySmall.copyWith(
          color: c.isDark ? c.textPrimary : Colors.white,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.primary,
        side: BorderSide(color: c.divider),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.pill),
        ),
        labelStyle: t.caption,
      ),
    );
  }
}
