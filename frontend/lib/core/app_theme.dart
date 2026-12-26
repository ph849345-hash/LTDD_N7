import 'package:flutter/material.dart';
import 'design_tokens.dart';
import 'glass_config.dart';

export 'design_tokens.dart';
export 'glass_config.dart';
export 'motion_config.dart';
export 'vip_themes.dart';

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

  static ThemeData build(
    SmartCookSeason season,
    Brightness brightness, {
    bool glassEnabled = true,
  }) {
    final c = SmartCookColors.forSeason(season, brightness);
    final t = SmartCookTypography(c);
    final standardSpec = c.glassSpec(LiquidGlassLevel.standard);
    final subtleSpec = c.glassSpec(LiquidGlassLevel.subtle);
    final modalSpec = c.glassSpec(LiquidGlassLevel.modal);
    final floatingSpec = c.glassSpec(LiquidGlassLevel.floating);
    final notificationSpec = c.glassSpec(LiquidGlassLevel.notification);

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
      canvasColor: glassEnabled
          ? floatingSpec.baseTint.withValues(alpha: 0.94)
          : c.surface,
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
        backgroundColor: glassEnabled
            ? subtleSpec.baseTint.withValues(alpha: 0.45)
            : c.background,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: t.h2,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: glassEnabled
            ? subtleSpec.baseTint.withValues(alpha: subtleSpec.glassOpacity)
            : c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: t.bodyMedium.copyWith(color: c.textSecondary),
        labelStyle: t.label.copyWith(color: c.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
          borderSide: BorderSide(color: glassEnabled ? subtleSpec.borderTint : c.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
          borderSide: BorderSide(color: glassEnabled ? subtleSpec.borderTint : c.divider),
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
        color: glassEnabled
            ? standardSpec.baseTint.withValues(alpha: standardSpec.glassOpacity)
            : c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.lg),
          side: BorderSide(color: glassEnabled ? standardSpec.borderTint : c.divider),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: glassEnabled
            ? modalSpec.baseTint.withValues(alpha: 0.93)
            : c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.lg),
          side: BorderSide(
            color: glassEnabled ? modalSpec.borderTint : c.divider,
          ),
        ),
        titleTextStyle: t.h2,
        contentTextStyle: t.bodyMedium.copyWith(color: c.textSecondary),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: glassEnabled
            ? (c.isDark
                ? notificationSpec.baseTint.withValues(alpha: 0.95)
                : Color.lerp(c.primaryDeep, notificationSpec.baseTint, 0.14)!
                    .withValues(alpha: 0.95))
            : (c.isDark ? c.surfaceSecondary : c.primaryDeep),
        contentTextStyle: t.bodySmall.copyWith(
          color: c.isDark ? c.textPrimary : Colors.white,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
          side: BorderSide(
            color: glassEnabled
                ? (c.isDark
                    ? notificationSpec.borderTint
                    : Colors.white.withValues(alpha: 0.22))
                : Colors.transparent,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: glassEnabled
            ? subtleSpec.baseTint.withValues(alpha: subtleSpec.glassOpacity)
            : (c.isDark ? c.surfaceSecondary : c.surface),
        selectedColor: c.primary,
        disabledColor: c.surfaceSecondary.withValues(alpha: 0.45),
        checkmarkColor: c.buttonPrimaryFg,
        deleteIconColor: c.textPrimary,
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return BorderSide(color: c.divider.withValues(alpha: 0.45));
          }
          if (states.contains(WidgetState.selected)) {
            return BorderSide(color: c.primary, width: 1.2);
          }
          return BorderSide(
            color: glassEnabled
                ? subtleSpec.borderTint
                : (c.isDark ? c.primary.withValues(alpha: 0.35) : c.divider),
          );
        }),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.pill),
        ),
        labelStyle: WidgetStateTextStyle.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return t.caption.copyWith(
              color: c.textSecondary.withValues(alpha: 0.48),
              fontWeight: FontWeight.w500,
            );
          }
          if (states.contains(WidgetState.selected)) {
            return t.caption.copyWith(
              color: c.buttonPrimaryFg,
              fontWeight: FontWeight.w700,
            );
          }
          return t.caption.copyWith(
            color: c.textPrimary,
            fontWeight: FontWeight.w600,
          );
        }),
        secondaryLabelStyle: t.caption.copyWith(
          color: c.buttonPrimaryFg,
          fontWeight: FontWeight.w700,
        ),
      ),
      iconTheme: IconThemeData(color: c.textPrimary),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 450),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: c.isDark ? c.surfaceElevated : c.primaryDeep,
          borderRadius: BorderRadius.circular(SmartCookRadius.sm),
          border: Border.all(
            color: c.isDark ? c.divider : c.primaryDeep,
          ),
        ),
        textStyle: t.caption.copyWith(
          color: c.isDark ? c.textPrimary : Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: t.bodyMedium,
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(
            glassEnabled
                ? modalSpec.baseTint.withValues(alpha: 0.94)
                : c.surfaceElevated,
          ),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(SmartCookRadius.md),
              side: BorderSide(
                color: glassEnabled ? modalSpec.borderTint : c.divider,
              ),
            ),
          ),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        dividerColor: c.divider,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.lg),
          side: BorderSide(color: glassEnabled ? modalSpec.borderTint : c.divider),
        ),
        headerBackgroundColor: c.primarySoft,
        headerForegroundColor: c.textPrimary,
        headerHelpStyle: t.label.copyWith(color: c.textSecondary),
        weekdayStyle: t.caption.copyWith(
          color: c.textSecondary,
          fontWeight: FontWeight.w700,
        ),
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return c.textSecondary.withValues(alpha: 0.38);
          }
          if (states.contains(WidgetState.selected)) {
            return c.buttonPrimaryFg;
          }
          return c.textPrimary;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return c.primary;
          }
          return null;
        }),
        todayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return c.buttonPrimaryFg;
          }
          return c.primary;
        }),
        todayBorder: BorderSide(color: c.primary),
        yearForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return c.buttonPrimaryFg;
          }
          return c.textPrimary;
        }),
        yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return c.primary;
          }
          return null;
        }),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: glassEnabled
            ? modalSpec.baseTint.withValues(alpha: 0.93)
            : c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(SmartCookRadius.lg),
          ),
          side: BorderSide(
            color: glassEnabled ? modalSpec.borderTint : c.divider,
            width: 0.95,
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: glassEnabled
            ? modalSpec.baseTint.withValues(alpha: 0.94)
            : c.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: glassEnabled ? 2 : 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
          side: BorderSide(
            color: glassEnabled ? floatingSpec.borderTint : c.divider,
          ),
        ),
        textStyle: t.bodyMedium,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.textPrimary,
        textColor: c.textPrimary,
        subtitleTextStyle: t.bodySmall,
      ),
    );
  }
}
