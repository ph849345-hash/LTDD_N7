import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import 'liquid_glass.dart';
import 'sc_icon.dart';
import 'smartcook_food_image.dart';

export 'smartcook_food_image.dart';

enum SmartCookButtonState {
  idle,
  loading,
  success,
  error,
}

/// Nút bấm chuẩn SmartCook Design System (Default, Hover, Pressed, Focused, Disabled, Loading, Success, Error).
class SmartCookButton extends StatefulWidget {
  const SmartCookButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
    this.danger = false,
    this.loading = false,
    this.buttonState = SmartCookButtonState.idle,
    this.height = 52,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final bool secondary;
  final bool danger;
  final bool loading;
  final SmartCookButtonState buttonState;
  final double height;
  final bool expand;

  @override
  State<SmartCookButton> createState() => _SmartCookButtonState();
}

class _SmartCookButtonState extends State<SmartCookButton> {
  bool hovering = false;
  bool pressed = false;
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final isLoading = widget.loading || widget.buttonState == SmartCookButtonState.loading;
    final isSuccess = widget.buttonState == SmartCookButtonState.success;
    final isError = widget.buttonState == SmartCookButtonState.error;
    final disabled = widget.onPressed == null || isLoading;

    Color bg;
    Color fg;
    if (isSuccess) {
      bg = c.success;
      fg = Colors.white;
    } else if (widget.danger || isError) {
      bg = c.error;
      fg = Colors.white;
    } else if (widget.secondary) {
      bg = c.surface;
      fg = c.primary;
    } else {
      bg = c.buttonPrimaryBg;
      fg = c.buttonPrimaryFg;
    }

    final glassActive = context.scGlass.enabled;
    final nestedGlass = context.scGlassDepth > 0;
    final glassSubtle = c.glassSpec(LiquidGlassLevel.subtle, nested: nestedGlass);
    final useGlassSecondary =
        glassActive && widget.secondary && !disabled && !isSuccess && !isError && !widget.danger;
    final useGlassPrimary = glassActive && !widget.secondary && !disabled;

    final resolvedBg = disabled
        ? bg.withValues(alpha: 0.48)
        : (useGlassSecondary
            ? (hovering
                ? Color.lerp(glassSubtle.baseTint, c.primarySoft, 0.36)!
                    .withValues(alpha: (glassSubtle.glassOpacity + 0.16).clamp(0.42, 0.84))
                : glassSubtle.baseTint.withValues(
                    alpha: (glassSubtle.glassOpacity + 0.10).clamp(0.36, 0.78),
                  ))
            : (hovering && !widget.secondary
                ? Color.lerp(bg, c.primaryDeep, 0.25)!
                : (hovering && widget.secondary ? c.surfaceSecondary : bg)));

    final buttonDecorGradient = useGlassSecondary
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              resolvedBg,
              Color.lerp(resolvedBg, glassSubtle.refractionTint, 0.14)!,
            ],
          )
        : (useGlassPrimary
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(resolvedBg, Colors.white, c.isDark ? 0.08 : 0.12)!,
                  resolvedBg,
                ],
              )
            : null);

    return FocusableActionDetector(
      onShowFocusHighlight: (v) => setState(() => focused = v),
      child: MouseRegion(
        onEnter: (_) => setState(() => hovering = true),
        onExit: (_) => setState(() {
          hovering = false;
          pressed = false;
        }),
        child: GestureDetector(
          onTapDown: disabled ? null : (_) => setState(() => pressed = true),
          onTapCancel: () => setState(() => pressed = false),
          onTapUp: disabled ? null : (_) => setState(() => pressed = false),
          child: AnimatedScale(
            scale: (pressed && motion.enabled) ? 0.98 : 1.0,
            duration: motion.ms(110),
            child: AnimatedContainer(
              duration: motion.ms(160),
              height: widget.height,
              width: widget.expand ? double.infinity : null,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: buttonDecorGradient == null ? resolvedBg : null,
                gradient: buttonDecorGradient,
                borderRadius: BorderRadius.circular(SmartCookRadius.md),
                border: focused
                    ? Border.all(color: c.accent, width: 2)
                    : (widget.secondary
                        ? Border.all(
                            color: useGlassSecondary ? glassSubtle.borderTint : c.divider,
                            width: 1.15,
                          )
                        : (useGlassPrimary
                            ? Border.all(
                                color: Colors.white.withValues(alpha: c.isDark ? 0.24 : 0.42),
                                width: 0.9,
                              )
                            : null)),
                boxShadow: hovering && !disabled && !widget.secondary
                    ? [BoxShadow(color: bg.withValues(alpha: 0.22), blurRadius: 16, offset: const Offset(0, 5))]
                    : [BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.18 : 0.05), blurRadius: 8, offset: const Offset(0, 2))],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(SmartCookRadius.md),
                  onTap: disabled ? null : widget.onPressed,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: motion.ms(180),
                      child: Row(
                        key: ValueKey('${isLoading}_${isSuccess}_${isError}_${widget.label}'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
                        children: [
                          if (isLoading) ...[
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
                            ),
                            const SizedBox(width: 10),
                          ] else if (isSuccess) ...[
                            SmartCookSvgIcon('check', color: fg, size: 18),
                            const SizedBox(width: 8),
                          ] else if (isError) ...[
                            SmartCookSvgIcon('close', color: fg, size: 18),
                            const SizedBox(width: 8),
                          ] else if (widget.icon != null) ...[
                            SmartCookSvgIcon(widget.icon!, color: fg, size: 18),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.label.copyWith(color: fg, fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Alias tương thích ngược.
class ScButton extends StatelessWidget {
  const ScButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
    this.danger = false,
    this.loading = false,
    this.buttonState = SmartCookButtonState.idle,
    this.height = 52,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final bool secondary;
  final bool danger;
  final bool loading;
  final SmartCookButtonState buttonState;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) => SmartCookButton(
        label: label,
        onPressed: onPressed,
        icon: icon,
        secondary: secondary,
        danger: danger,
        loading: loading,
        buttonState: buttonState,
        height: height,
        expand: expand,
      );
}

/// Thẻ card chuẩn SmartCook Design System (Soft Layered Design & Subtle Depth).
class SmartCookCard extends StatelessWidget {
  const SmartCookCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius = SmartCookRadius.lg,
    this.gradient,
    this.elevated = false,
    this.glassLevel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderRadius;
  final Gradient? gradient;
  final bool elevated;
  final LiquidGlassLevel? glassLevel;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final glassActive = context.scGlass.enabled;
    final radius = BorderRadius.circular(borderRadius);

    // Thống nhất 100% thẻ SmartCookCard qua hệ thống LiquidGlassBox (kể cả thẻ có tintColor
    // và tự động chống nhòe/double-blur khi thẻ nằm trong card cha hoặc Bottom Sheet).
    if (glassActive && gradient == null) {
      return LiquidGlassBox(
        level: glassLevel ?? (elevated ? LiquidGlassLevel.floating : LiquidGlassLevel.standard),
        padding: padding,
        borderRadius: radius,
        tintColor: backgroundColor,
        borderColor: borderColor,
        onTap: onTap,
        child: child,
      );
    }

    final Widget card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null
            ? (backgroundColor ?? (elevated ? c.surfaceElevated : c.surface))
            : null,
        gradient: gradient,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? c.divider.withValues(alpha: c.isDark ? 0.95 : 0.85),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.045),
            blurRadius: elevated ? 18 : 12,
            offset: Offset(0, elevated ? 5 : 3),
          ),
          if (!c.isDark)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
        ],
      ),
      child: child,
    );

    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: card,
      ),
    );
  }
}

/// Header chuẩn trang với tiêu đề, mô tả phụ và action bên phải.
class SmartCookHeader extends StatelessWidget {
  const SmartCookHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return Row(
      children: [
        if (leading != null) ...[
          leading!,
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: t.h1),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: t.bodySmall),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Thanh tìm kiếm chuẩn SmartCook.
class SmartCookSearchBar extends StatelessWidget {
  const SmartCookSearchBar({
    super.key,
    this.controller,
    this.hint = 'Tìm món ăn, nguyên liệu...',
    this.onTap,
    this.onChanged,
    this.onFilterTap,
    this.readOnly = false,
  });

  final TextEditingController? controller;
  final String hint;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onFilterTap;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final glassActive = context.scGlass.enabled;

    if (readOnly && onTap != null) {
      return LiquidGlassBox(
        level: LiquidGlassLevel.subtle,
        useBackdropFilter: false,
        borderRadius: BorderRadius.circular(SmartCookRadius.pill),
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        height: 48,
        child: Row(
          children: [
            SmartCookSvgIcon('search', size: 19, color: c.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                hint,
                style: t.bodyMedium.copyWith(color: c.textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SmartCookSvgIcon('filter', size: 19, color: c.primary),
          ],
        ),
      );
    }

    final field = TextField(
      controller: controller,
      onChanged: onChanged,
      autocorrect: false,
      // Suggestions can rewrite an unfinished Telex/VNI syllable while the
      // IME is still composing it. Keep text entry predictable across the app.
      enableSuggestions: false,
      style: t.bodyMedium,
      decoration: InputDecoration(
        hintText: hint,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        prefixIcon: Padding(
          padding: const EdgeInsets.all(14),
          child: SmartCookSvgIcon('search', size: 18, color: c.textSecondary),
        ),
        suffixIcon: onFilterTap != null
            ? IconButton(
                onPressed: onFilterTap,
                icon: SmartCookSvgIcon('filter', size: 18, color: c.primary),
              )
            : null,
      ),
    );

    if (glassActive) {
      return _GlassSearchInputWrapper(child: field);
    }

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(SmartCookRadius.pill),
        border: Border.all(color: c.divider),
      ),
      child: field,
    );
  }
}

class _GlassSearchInputWrapper extends StatefulWidget {
  const _GlassSearchInputWrapper({required this.child});
  final Widget child;

  @override
  State<_GlassSearchInputWrapper> createState() =>
      _GlassSearchInputWrapperState();
}

class _GlassSearchInputWrapperState extends State<_GlassSearchInputWrapper> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    return Focus(
      onFocusChange: (hasFocus) {
        if (mounted && _focused != hasFocus) {
          setState(() => _focused = hasFocus);
        }
      },
      child: LiquidGlassBox(
        level: LiquidGlassLevel.subtle,
        useBackdropFilter: false,
        borderRadius: BorderRadius.circular(SmartCookRadius.pill),
        borderColor: _focused ? c.primary : null,
        child: widget.child,
      ),
    );
  }
}

/// Chip lọc đồng bộ vật liệu Liquid Glass Level 1 (Subtle) & trạng thái chọn nổi bật.
class SmartCookGlassChip extends StatelessWidget {
  const SmartCookGlassChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
  final bool glassActive = context.scGlass.enabled;
    final bool inModal = context.scGlassDepth > 0;

    if (glassActive) {
      final unselectedFill = inModal
          ? Color.lerp(c.surfaceElevated, c.primarySoft, c.isDark ? 0.14 : 0.20)
          : null;
      return LiquidGlassBox(
        level: selected ? LiquidGlassLevel.floating : LiquidGlassLevel.subtle,
        useBackdropFilter: false,
        borderRadius: BorderRadius.circular(SmartCookRadius.pill),
        tintColor: selected
            ? Color.lerp(Colors.white, c.primarySoft, c.isDark ? 0.35 : 0.72)
            : unselectedFill,
        borderColor: selected ? c.primary : null,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              SmartCookSvgIcon(
                icon!,
                size: 13,
                color: selected ? c.primaryDeep : c.textSecondary,
              ),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.caption.copyWith(
                  color: selected
                      ? c.primaryDeep
                      : c.textPrimary,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SmartCookRadius.pill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? c.primarySoft : c.surface,
          borderRadius: BorderRadius.circular(SmartCookRadius.pill),
          border: Border.all(color: selected ? c.primary : c.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              SmartCookSvgIcon(
                icon!,
                size: 13,
                color: selected ? c.primaryDeep : c.textSecondary,
              ),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.caption.copyWith(
                  color: selected ? c.primaryDeep : c.textSecondary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Avatar chữ cái hoặc ảnh người dùng.
class SmartCookAvatar extends StatelessWidget {
  const SmartCookAvatar({
    super.key,
    required this.name,
    this.imagePath,
    this.size = 42,
    this.radius = 15,
    this.onTap,
  });

  final String name;
  final String? imagePath;
  final double size;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final initial = name.trim().isEmpty ? 'S' : name.trim().substring(0, 1).toUpperCase();

    final glassActive = context.scGlass.enabled;
    final avatarRadius = BorderRadius.circular(radius);
    final child = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.primarySoft.withValues(alpha: glassActive ? 0.85 : 1.0),
        borderRadius: avatarRadius,
        border: Border.all(
          color: glassActive
              ? (c.isDark
                  ? Colors.white.withValues(alpha: 0.34)
                  : Colors.white.withValues(alpha: 0.92))
              : c.divider,
          width: glassActive ? 1.4 : 1.0,
        ),
        boxShadow: glassActive
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.28 : 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: (imagePath != null && imagePath!.isNotEmpty)
          ? SmartCookFoodImage(
              imagePath: imagePath!,
              title: name,
              width: size,
              height: size,
              borderRadius: radius,
              compact: true,
              fallbackIcon: 'user',
            )
          : Center(
              child: Text(
                initial,
                style: t.h3.copyWith(
                  color: c.primaryDeep,
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
    );

    if (onTap == null) return child;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: child,
    );
  }
}

/// Tiêu đề phân mục với nút hành động phụ.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing, this.onTap});
  final String title;
  final String? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Row(
      children: [
        Expanded(child: Text(title, style: t.h2)),
        if (trailing != null)
          GestureDetector(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                trailing!,
                style: t.label.copyWith(color: c.primary, fontSize: 13),
              ),
            ),
          ),
      ],
    );
  }
}

/// Nhãn trạng thái / Thẻ tag bo tròn đồng bộ Theme.
class ScTag extends StatelessWidget {
  const ScTag(this.text, {super.key, this.color, this.textColor});
  final String text;
  final Color? color;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final glassActive = context.scGlass.enabled && color == null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color ??
            (glassActive ? c.primarySoft.withValues(alpha: c.isDark ? 0.58 : 0.72) : c.primarySoft),
        borderRadius: BorderRadius.circular(SmartCookRadius.pill),
        border: glassActive
            ? Border.all(
                color: c.isDark
                    ? Colors.white.withValues(alpha: 0.20)
                    : Colors.white.withValues(alpha: 0.85),
                width: 0.9,
              )
            : null,
      ),
      child: Text(
        text,
        style: t.caption.copyWith(
          color: textColor ?? (c.isDark ? c.primary : c.primaryDeep),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Trường nhập liệu chuẩn SmartCook, bảo toàn trạng thái IME tiếng Việt (Telex/VNI).
class SmartCookTextField extends StatefulWidget {
  const SmartCookTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.suffix,
    this.prefixIcon,
    this.errorText,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.enabled = true,
    this.readOnly = false,
    this.autocorrect = false,
    this.enableSuggestions = false,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.textAlign = TextAlign.start,
    this.textStyle,
    this.autofocus = false,
    this.onChanged,
    this.onTap,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final Widget? suffix;
  final String? prefixIcon;
  final String? errorText;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final bool enabled;
  final bool readOnly;
  final bool autocorrect;
  final bool enableSuggestions;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final TextAlign textAlign;
  final TextStyle? textStyle;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;

  @override
  State<SmartCookTextField> createState() => _SmartCookTextFieldState();
}

class _SmartCookTextFieldState extends State<SmartCookTextField> {
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final hasError = widget.errorText != null;

    // Giữ TextField làm child bất biến trong ListenableBuilder để thay đổi focus
    // KHÔNG rebuild TextField và KHÔNG làm mất composing region của bộ gõ tiếng Việt.
    final textField = TextField(
      focusNode: _focus,
      controller: widget.controller,
      obscureText: widget.obscure,
      keyboardType: widget.keyboardType,
      maxLines: widget.obscure ? 1 : widget.maxLines,
      minLines: widget.obscure ? 1 : widget.minLines,
      maxLength: widget.maxLength,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      autocorrect: widget.obscure ? false : widget.autocorrect,
      enableSuggestions: widget.obscure ? false : widget.enableSuggestions,
      textCapitalization: widget.textCapitalization,
      inputFormatters: widget.inputFormatters,
      autofillHints: widget.autofillHints,
      textInputAction: widget.textInputAction,
      textAlign: widget.textAlign,
      onSubmitted: widget.onSubmitted,
      onChanged: widget.onChanged,
      onTap: widget.onTap,
      style: (widget.textStyle ?? t.bodyMedium).copyWith(
        color: widget.enabled ? c.textPrimary : c.textSecondary,
      ),
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: t.bodyMedium.copyWith(color: c.textSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        filled: false,
        counterText: '',
        prefixIcon: widget.prefixIcon != null
            ? Padding(
                padding: const EdgeInsets.only(left: 14, right: 10),
                child: SmartCookSvgIcon(
                  widget.prefixIcon!,
                  size: 19,
                  color: c.textSecondary,
                ),
              )
            : null,
        prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        suffixIcon: widget.suffix,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: t.label),
        const SizedBox(height: 7),
        ListenableBuilder(
          listenable: _focus,
          child: textField,
          builder: (_, child) {
            final focused = _focus.hasFocus;
            final glassActive = context.scGlass.enabled;
            if (glassActive && widget.enabled) {
              return LiquidGlassBox(
                level: LiquidGlassLevel.subtle,
                borderRadius: BorderRadius.circular(SmartCookRadius.md),
                borderColor: hasError
                    ? c.error
                    : (focused ? c.primary : null),
                child: child ?? const SizedBox.shrink(),
              );
            }
            return AnimatedContainer(
              duration: motion.ms(160),
              decoration: BoxDecoration(
                color: widget.enabled ? c.surface : c.surfaceSecondary,
                borderRadius: BorderRadius.circular(SmartCookRadius.md),
                border: Border.all(
                  color: hasError
                      ? c.error
                      : (focused ? c.primary : c.divider),
                  width: (hasError || focused) ? 1.5 : 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: c.isDark ? 0.15 : 0.025),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: child,
            );
          },
        ),
        if (hasError) ...[
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              children: [
                SmartCookSvgIcon('close', size: 13, color: c.error),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    widget.errorText!,
                    style: t.caption.copyWith(color: c.error),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Alias tương thích ngược.
class ScTextField extends StatelessWidget {
  const ScTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.suffix,
    this.prefixIcon,
    this.errorText,
    this.maxLines = 1,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final Widget? suffix;
  final String? prefixIcon;
  final String? errorText;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => SmartCookTextField(
        controller: controller,
        label: label,
        hint: hint,
        obscure: obscure,
        keyboardType: keyboardType,
        suffix: suffix,
        prefixIcon: prefixIcon,
        errorText: errorText,
        maxLines: maxLines,
        onChanged: onChanged,
      );
}

/// Thẻ công thức chuẩn SmartCook với ảnh từng món riêng và Hero transition.
class SmartCookRecipeCard extends StatelessWidget {
  const SmartCookRecipeCard({
    super.key,
    required this.recipe,
    required this.onTap,
    this.onFavorite,
    this.isSaved,
    this.heroTagPrefix = 'recipe',
    this.allergyWarnings = const [],
  });

  final Recipe recipe;
  final VoidCallback onTap;
  final VoidCallback? onFavorite;
  final bool? isSaved;
  final String heroTagPrefix;
  final List<String> allergyWarnings;

  static String _formatCardCost(int cost) {
    if (cost <= 0) return 'Chưa rõ giá';
    final s = cost.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final posFromRight = s.length - i;
      buf.write(s[i]);
      if (posFromRight > 1 && posFromRight % 3 == 1) {
        buf.write('.');
      }
    }
    return '${buf.toString()} đ';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final effectiveSaved = isSaved ?? recipe.saved;

    final thumb = SmartCookFoodImage(
      imagePath: recipe.imageUrl,
      thumbnailPath: recipe.displayThumbnailUrl,
      imageType: recipe.imageType,
      verificationStatus: recipe.verificationStatus,
      title: recipe.name,
      width: 92,
      height: 88,
      borderRadius: SmartCookRadius.md,
      fallbackIcon: 'recipe',
      compact: true,
    );

    return SmartCookCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      borderRadius: SmartCookRadius.lg,
      child: Row(
        children: [
          motion.enabled
              ? Hero(tag: '$heroTagPrefix-${recipe.id}', child: thumb)
              : thumb,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ScTag(recipe.category),
                          if (recipe.isAiGeneratedContent)
                            ScTag(
                              'AI đề xuất – Cần kiểm tra',
                              color: c.warning.withValues(alpha: c.isDark ? 0.22 : 0.14),
                              textColor: c.warning,
                            )
                          else if (recipe.recipeSource == 'USER_SHARED' ||
                              recipe.contentVerificationStatus == 'PENDING_MODERATION')
                            ScTag(
                              'Cộng đồng',
                              color: c.teal.withValues(alpha: c.isDark ? 0.20 : 0.12),
                              textColor: c.teal,
                            )
                          else
                            ScTag(
                              'Đã xác thực',
                              color: c.primary.withValues(alpha: c.isDark ? 0.20 : 0.10),
                              textColor: c.primary,
                            ),
                          if (allergyWarnings.isNotEmpty)
                            ScTag(
                              'Tránh: ${allergyWarnings.first}',
                              color: c.error.withValues(alpha: 0.14),
                              textColor: c.error,
                            ),
                        ],
                      ),
                    ),
                    if (onFavorite != null)
                      Material(
                        color: Colors.transparent,
                        child: Tooltip(
                          message: effectiveSaved ? 'Bỏ yêu thích' : 'Lưu yêu thích',
                          child: InkWell(
                            onTap: onFavorite,
                            customBorder: const CircleBorder(),
                            child: Padding(
                              padding: const EdgeInsets.all(7),
                              child: SmartCookSvgIcon(
                                'heart',
                                selected: effectiveSaved,
                                size: 20,
                                color: c.textSecondary,
                                selectedColor: c.error,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  recipe.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.h3.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    SmartCookSvgIcon('clock', size: 14, color: c.textSecondary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${recipe.minutes}p • ${recipe.difficulty}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _formatCardCost(recipe.cost),
                      style: t.label.copyWith(
                        color: recipe.cost <= 0 ? c.textSecondary : c.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Alias tương thích ngược.
class RecipeHorizontalCard extends StatelessWidget {
  const RecipeHorizontalCard({super.key, required this.recipe, required this.onTap, this.onFavorite, this.isSaved});
  final Recipe recipe;
  final VoidCallback onTap;
  final VoidCallback? onFavorite;
  final bool? isSaved;

  @override
  Widget build(BuildContext context) => SmartCookRecipeCard(
        recipe: recipe,
        onTap: onTap,
        onFavorite: onFavorite,
        isSaved: isSaved,
      );
}

/// Thẻ nguyên liệu dùng trong Tủ lạnh thông minh (có ảnh riêng theo nguyên liệu & cảnh báo hạn dùng).
class SmartCookIngredientCard extends StatelessWidget {
  const SmartCookIngredientCard({
    super.key,
    required this.item,
    required this.onDecrease,
    required this.onIncrease,
    required this.onDelete,
    this.onEdit,
  });

  final FridgeItem item;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;

  String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final expired = item.isExpired;
    final soon = item.isExpiringSoon;

    final Color badgeBg = expired
        ? c.error.withValues(alpha: 0.14)
        : (soon ? c.warning.withValues(alpha: 0.16) : c.primarySoft);
    final Color badgeFg = expired
        ? c.error
        : (soon ? c.warning : (c.isDark ? c.primary : c.primaryDeep));
    final String statusText = expired
        ? 'Hết hạn'
        : (item.daysLeft == 0 ? 'Hết hạn hôm nay' : 'Còn ${item.daysLeft} ngày');
    final String dateMeta = item.addedDate != null
        ? 'Mua ${_fmtDate(item.addedDate!)} • HSD ${_fmtDate(item.expiry)}'
        : 'HSD ${_fmtDate(item.expiry)}';

    return SmartCookCard(
      onTap: onEdit,
      padding: const EdgeInsets.all(12),
      borderColor: expired ? c.error.withValues(alpha: 0.45) : (soon ? c.warning.withValues(alpha: 0.45) : c.divider),
      child: Row(
        children: [
          SmartCookFoodImage(
            imagePath: item.resolvedImageUrl,
            title: item.name,
            width: 56,
            height: 56,
            borderRadius: 14,
            compact: true,
            fallbackIcon: 'ingredient',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.h3.copyWith(fontSize: 14.5)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ScTag(statusText, color: badgeBg, textColor: badgeFg),
                    Text(
                      '${item.quantity % 1 == 0 ? item.quantity.toInt() : item.quantity} ${item.unit}',
                      style: t.caption.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  dateMeta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(fontSize: 11, color: c.textSecondary),
                ),
                if (item.hasNutritionData) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${item.totalCalories != null ? '${item.totalCalories!.round()} kcal' : '${item.caloriesPer100g!.round()} kcal/100g'}'
                    '${item.weightGrams != null && item.weightGrams! > 0 ? ' • ${item.weightGrams!.round()}g' : ''}'
                    ' (${item.caloriesPer100g!.round()} kcal/100g • ${item.cookingState == 'chin' ? 'Chín' : 'Sống'})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(
                      fontSize: 11,
                      color: c.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MiniIconBtn(icon: 'minus', onTap: onDecrease),
              const SizedBox(width: 4),
              _MiniIconBtn(icon: 'plus', onTap: onIncrease),
              if (onEdit != null) ...[
                const SizedBox(width: 4),
                _MiniIconBtn(icon: 'edit', onTap: onEdit!),
              ],
              const SizedBox(width: 4),
              InkWell(
                onTap: onDelete,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: SmartCookSvgIcon('trash', size: 17, color: c.error),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  const _MiniIconBtn({required this.icon, required this.onTap});
  final String icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: c.surfaceSecondary,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: c.divider),
        ),
        child: Center(
          child: SmartCookSvgIcon(icon, size: 14, color: c.textPrimary),
        ),
      ),
    );
  }
}

/// Skeleton loading nhẹ nhàng không gây giật.
class SmartCookLoading extends StatefulWidget {
  const SmartCookLoading({super.key, this.height = 84, this.borderRadius = SmartCookRadius.lg});
  final double height;
  final double borderRadius;

  @override
  State<SmartCookLoading> createState() => _SmartCookLoadingState();
}

class _SmartCookLoadingState extends State<SmartCookLoading> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.scMotion.enabled) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 0.5;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final motion = context.scMotion;
    final box = Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: c.surfaceSecondary,
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
    );
    if (!motion.enabled) return box;
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 0.95).animate(_controller),
      child: box,
    );
  }
}

/// Dialog & BottomSheet chuẩn hệ thống SmartCook.
class SmartCookDialog {
  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    required Widget content,
    List<Widget>? actions,
    String? icon,
    double maxWidth = 440,
  }) {
    final c = context.scColors;
    return showDialog<T>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: c.isDark ? 0.66 : 0.46),
      builder: (ctx) {
        final ct = ctx.scColors;
        if (!ctx.scGlass.enabled) {
          return AlertDialog(
            title: Text(title),
            content: content,
            actions: actions,
          );
        }
        final t = ctx.scText;
        final maxH = MediaQuery.sizeOf(ctx).height * 0.82;
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxH),
            child: LiquidGlassBox(
              level: LiquidGlassLevel.modal,
              borderRadius: BorderRadius.circular(26),
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (icon != null) ...[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: ct.primarySoft.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Center(
                            child: SmartCookSvgIcon(
                              icon,
                              size: 18,
                              color: ct.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(child: Text(title, style: t.h2)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: DefaultTextStyle.merge(
                        style: t.bodyMedium.copyWith(color: ct.textSecondary),
                        child: content,
                      ),
                    ),
                  ),
                  if (actions != null && actions.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: actions,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class SmartCookBottomSheet {
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool wrapWithGlassFrame = false,
    double maxHeightFactor = 0.88,
    EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(20, 12, 20, 22),
  }) {
    final c = context.scColors;
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: c.isDark ? 0.64 : 0.46),
      builder: (ctx) {
        final built = builder(ctx);
        if (!wrapWithGlassFrame) return built;
        return SmartCookGlassSheetContainer(
          level: LiquidGlassLevel.modal,
          maxHeightFactor: maxHeightFactor,
          padding: padding,
          child: built,
        );
      },
    );
  }
}

/// Trạng thái rỗng chuyên nghiệp.
class SmartCookEmptyState extends StatelessWidget {
  const SmartCookEmptyState({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String description;
  final String icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return SmartCookCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Center(child: SmartCookSvgIcon(icon, size: 26, color: c.primary)),
            ),
            const SizedBox(height: 14),
            Text(title, style: t.h3, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: t.bodySmall.copyWith(height: 1.45),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              SmartCookButton(
                label: actionLabel!,
                onPressed: onAction,
                expand: false,
                height: 44,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Alias tương thích ngược.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String description;
  final String icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => SmartCookEmptyState(
        title: title,
        description: description,
        icon: icon,
        actionLabel: actionLabel,
        onAction: onAction,
      );
}

/// Trạng thái lỗi mạng / API kèm nút thử lại.
class SmartCookErrorState extends StatelessWidget {
  const SmartCookErrorState({
    super.key,
    required this.title,
    required this.description,
    this.onRetry,
  });

  final String title;
  final String description;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return SmartCookCard(
      borderColor: c.error.withValues(alpha: 0.4),
      padding: const EdgeInsets.all(22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: c.error.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(child: SmartCookSvgIcon('close', size: 24, color: c.error)),
          ),
          const SizedBox(height: 12),
          Text(title, style: t.h3, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(description, style: t.bodySmall, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            SmartCookButton(
              label: 'Thử lại',
              icon: 'refresh',
              onPressed: onRetry,
              expand: false,
              height: 42,
            ),
          ],
        ],
      ),
    );
  }
}

/// Thanh ngân sách trực quan với mức cảnh báo.
class BudgetProgressBar extends StatelessWidget {
  const BudgetProgressBar({
    super.key,
    required this.current,
    required this.total,
  });

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final ratio = total <= 0 ? 0.0 : (current.toDouble() / total).clamp(0.0, 1.2);
    final overBudget = current > total;
    final warning = ratio >= 0.85 && !overBudget;

    Color barColor = c.primary;
    if (overBudget) {
      barColor = c.error;
    } else if (warning) {
      barColor = c.warning;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Chi tiêu: $current đ',
              style: t.label.copyWith(color: barColor),
            ),
            Text(
              'Ngân sách: $total đ',
              style: t.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: ratio > 1.0 ? 1.0 : ratio,
            minHeight: 8,
            backgroundColor: c.divider,
            color: barColor,
          ),
        ),
        if (overBudget) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              SmartCookSvgIcon('close', size: 13, color: c.error),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Vượt ngân sách ${current - total} đ! Hãy cân nhắc giảm bớt nguyên liệu.',
                  style: t.caption.copyWith(color: c.error),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
