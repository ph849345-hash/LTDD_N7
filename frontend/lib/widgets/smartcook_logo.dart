import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/app_theme.dart';

enum SmartCookLogoVariant {
  mark,
  full,
  mono,
}

/// Biểu tượng và Logo thương hiệu SmartCook đồng bộ theo Theme Sáng/Tối và Chủ đề mùa.
class SmartCookLogo extends StatelessWidget {
  const SmartCookLogo({
    super.key,
    this.variant = SmartCookLogoVariant.full,
    this.size = 42,
    this.subtitle,
    this.titleColor,
    this.subtitleColor,
  });

  final SmartCookLogoVariant variant;
  final double size;
  final String? subtitle;
  final Color? titleColor;
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final markBgHex = _hex(variant == SmartCookLogoVariant.mono ? Colors.transparent : c.primary);
    final strokeHex = _hex(variant == SmartCookLogoVariant.mono ? c.textPrimary : c.buttonPrimaryFg);
    final bowlHex = _hex(variant == SmartCookLogoVariant.mono ? c.textPrimary : c.buttonPrimaryFg);
    final leafHex = _hex(variant == SmartCookLogoVariant.mono ? c.textPrimary : c.accent);
    final baseHex = _hex(variant == SmartCookLogoVariant.mono ? c.textPrimary : c.primarySoft);

    final svgMark = variant == SmartCookLogoVariant.mono
        ? '''
<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120" viewBox="0 0 120 120" fill="none">
  <rect x="6" y="6" width="108" height="108" rx="30" stroke="#$strokeHex" stroke-width="5"/>
  <path d="M46 48C43 41 49 35 46 28" stroke="#$strokeHex" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M58 50C55 42 62 35 58 27" stroke="#$strokeHex" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M68 48C79 48 86 41 86 30C75 30 68 37 68 48Z" stroke="#$strokeHex" stroke-width="4" stroke-linejoin="round"/>
  <path d="M27 60H93" stroke="#$strokeHex" stroke-width="4.8" stroke-linecap="round"/>
  <path d="M32 60H88C88 79 75.5 91 60 91C44.5 91 32 79 32 60Z" stroke="#$strokeHex" stroke-width="4.5" stroke-linejoin="round"/>
  <path d="M47 96H73" stroke="#$strokeHex" stroke-width="4.2" stroke-linecap="round"/>
</svg>
'''
        : '''
<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120" viewBox="0 0 120 120" fill="none">
  <rect width="120" height="120" rx="32" fill="#$markBgHex"/>
  <path d="M46 48C43 41 49 35 46 28" stroke="#$strokeHex" stroke-width="4.5" stroke-linecap="round"/>
  <path d="M58 50C55 42 62 35 58 27" stroke="#$strokeHex" stroke-width="4.5" stroke-linecap="round"/>
  <path d="M68 48C79 48 86 41 86 30C75 30 68 37 68 48Z" fill="#$leafHex"/>
  <path d="M68 48L77 39" stroke="#$strokeHex" stroke-width="2.6" stroke-linecap="round"/>
  <path d="M27 60H93" stroke="#$strokeHex" stroke-width="5" stroke-linecap="round"/>
  <path d="M32 60H88C88 79 75.5 91 60 91C44.5 91 32 79 32 60Z" fill="#$bowlHex"/>
  <path d="M47 96H73" stroke="#$baseHex" stroke-width="4.5" stroke-linecap="round"/>
</svg>
''';

    final markWidget = SvgPicture.string(svgMark, width: size, height: size);
    if (variant == SmartCookLogoVariant.mark || variant == SmartCookLogoVariant.mono) {
      return markWidget;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        markWidget,
        const SizedBox(width: 11),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'SmartCook',
              style: t.h2.copyWith(
                fontSize: size * 0.50,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: titleColor ?? c.textPrimary,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: t.caption.copyWith(
                  fontSize: (size * 0.23).clamp(9.5, 12),
                  letterSpacing: 1.1,
                  color: subtitleColor ?? c.textSecondary,
                ),
              ),
          ],
        ),
      ],
    );
  }

  static String _hex(Color color) =>
      color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2);
}
