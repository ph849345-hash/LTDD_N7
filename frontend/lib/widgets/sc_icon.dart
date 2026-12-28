import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/app_theme.dart';

/// Hệ thống SVG Icon thiết kế riêng cho SmartCook.
/// Hỗ trợ biến thể selected/unselected và tự động thích ứng Light/Dark + Theme mùa.
class SmartCookSvgIcon extends StatelessWidget {
  const SmartCookSvgIcon(
    this.name, {
    super.key,
    this.size = 22,
    this.color,
    this.selected = false,
    this.selectedColor,
    this.strokeWidth = 1.8,
  });

  final String name;
  final double size;
  final Color? color;
  final bool selected;
  final Color? selectedColor;
  final double strokeWidth;

  static const Map<String, String> _paths = {
    'home': '<path d="M3 10.8 12 3l9 7.8v9a1.2 1.2 0 0 1-1.2 1.2H4.2A1.2 1.2 0 0 1 3 19.8z"/><path d="M9 21v-7h6v7"/>',
    'home-filled': '<path d="M3 10.8 12 3l9 7.8v9a1.2 1.2 0 0 1-1.2 1.2H4.2A1.2 1.2 0 0 1 3 19.8z" fill="currentColor"/><path d="M9 21v-7h6v7" stroke="#INNER" stroke-width="1.8"/>',
    'explore': '<circle cx="12" cy="12" r="9"/><polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76"/>',
    'explore-filled': '<circle cx="12" cy="12" r="9" fill="currentColor"/><polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76" fill="#INNER" stroke="#INNER"/>',
    'fridge': '<rect x="5" y="2.5" width="14" height="19" rx="2.5"/><path d="M5 10h14M8 5.5v2.5M8 13.5v3.5"/>',
    'fridge-filled': '<rect x="5" y="2.5" width="14" height="19" rx="2.5" fill="currentColor"/><path d="M5 10h14M8 5.5v2.5M8 13.5v3.5" stroke="#INNER" stroke-width="1.8"/>',
    'meal-plan': '<rect x="3" y="5" width="18" height="16" rx="2.5"/><path d="M7 2.5v5M17 2.5v5M3 10h18M7 14h4M14 14h3M7 17.5h6"/>',
    'calendar': '<rect x="3" y="5" width="18" height="16" rx="2.5"/><path d="M7 2.5v5M17 2.5v5M3 10h18M7 14h2M12 14h2M17 14h2M7 17h2M12 17h2"/>',
    'calendar-filled': '<rect x="3" y="5" width="18" height="16" rx="2.5" fill="currentColor"/><path d="M7 2.5v5M17 2.5v5"/><path d="M3 10h18M8 14h2M14 14h2M8 17.5h5" stroke="#INNER" stroke-width="1.8"/>',
    'cart': '<path d="M3 4h2.5l2.2 11a2 2 0 0 0 2 1.6h8.6a2 2 0 0 0 1.9-1.5L22 8H6"/><circle cx="10" cy="20" r="1.2"/><circle cx="18" cy="20" r="1.2"/>',
    'shopping': '<path d="M6 8h12l1.2 12a1.5 1.5 0 0 1-1.5 1.6H6.3a1.5 1.5 0 0 1-1.5-1.6L6 8Z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/>',
    'community': '<circle cx="9" cy="8" r="3"/><path d="M3 20c.4-3.2 2.5-5 6-5s5.6 1.8 6 5"/><circle cx="17" cy="9" r="2.2"/><path d="M17 14.5c2 .4 3.5 1.8 4 4.5"/>',
    'community-filled': '<circle cx="9" cy="8" r="3" fill="currentColor"/><path d="M3 20c.4-3.2 2.5-5 6-5s5.6 1.8 6 5" fill="currentColor"/><circle cx="17" cy="9" r="2.2" fill="currentColor"/><path d="M17 14.5c2 .4 3.5 1.8 4 4.5"/>',
    'user': '<circle cx="12" cy="8" r="3.5"/><path d="M4 21c.4-4.2 3.1-6.4 8-6.4s7.6 2.2 8 6.4"/>',
    'user-filled': '<circle cx="12" cy="8" r="3.5" fill="currentColor"/><path d="M4 21c.4-4.2 3.1-6.4 8-6.4s7.6 2.2 8 6.4" fill="currentColor"/>',
    'profile': '<circle cx="12" cy="8" r="3.5"/><path d="M4 21c.4-4.2 3.1-6.4 8-6.4s7.6 2.2 8 6.4"/>',
    'search': '<circle cx="11" cy="11" r="7"/><path d="m16.5 16.5 4.5 4.5"/>',
    'bell': '<path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9ZM10 21h4"/>',
    'bell-filled': '<path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9Z" fill="currentColor"/><path d="M10 21h4"/>',
    'heart': '<path d="M20.5 8.7c0 5-8.5 11-8.5 11s-8.5-6-8.5-11A4.5 4.5 0 0 1 12 6.1a4.5 4.5 0 0 1 8.5 2.6Z"/>',
    'heart-filled': '<path d="M20.5 8.7c0 5-8.5 11-8.5 11s-8.5-6-8.5-11A4.5 4.5 0 0 1 12 6.1a4.5 4.5 0 0 1 8.5 2.6Z" fill="currentColor"/>',
    'bookmark': '<path d="M6 3h12v18l-6-4-6 4z"/>',
    'bookmark-filled': '<path d="M6 3h12v18l-6-4-6 4z" fill="currentColor"/>',
    'chef-hat': '<path d="M6 14a4 4 0 0 1-2-7.5 4.5 4.5 0 0 1 8.5-2 4.5 4.5 0 0 1 8.5 2A4 4 0 0 1 18 14H6z"/><path d="M6 14v4a2 2 0 0 0 2 2h8a2 2 0 0 0 2-2v-4"/><path d="M6 17h12"/>',
    'cooking-pot': '<path d="M4 11h16v6a4 4 0 0 1-4 4H8a4 4 0 0 1-4-4v-6Z"/><path d="M2 11h20"/><path d="M9 7V5a2 2 0 0 1 2-2h2a2 2 0 0 1 2 2v2"/><path d="M7 8h10"/>',
    'timer': '<circle cx="12" cy="13" r="8"/><path d="M12 9v4l2.5 1.5"/><path d="M10 2h4M12 2v2"/>',
    'camera': '<path d="M4 7h3l1.5-2h7L17 7h3v12a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2z"/><circle cx="12" cy="13" r="3.5"/>',
    'ai': '<path d="m12 2 2 6 6 2-6 2-2 6-2-6-6-2 6-2z"/><path d="M19 16l.8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8z"/>',
    'spark': '<path d="m12 2 2 6 6 2-6 2-2 6-2-6-6-2 6-2z"/><path d="M19 16l.8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8z"/>',
    'settings': '<circle cx="12" cy="12" r="3"/><path d="m19.4 15 .1.1 1.2 2.1-2 2-2.1-1.2-.1-.1a7.8 7.8 0 0 1-1.7.7l-.6 2.4h-2.8l-.6-2.4a7.8 7.8 0 0 1-1.7-.7l-.1.1L7 19.2l-2-2 1.2-2.1.1-.1a7.8 7.8 0 0 1-.7-1.7l-2.4-.6V9.9l2.4-.6a7.8 7.8 0 0 1 .7-1.7l-.1-.1L5 5.4l2-2 2.1 1.2.1.1a7.8 7.8 0 0 1 1.7-.7l.6-2.4h2.8l.6 2.4a7.8 7.8 0 0 1 1.7.7l.1-.1 2.1-1.2 2 2-1.2 2.1-.1.1a7.8 7.8 0 0 1 .7 1.7l2.4.6v2.8l-2.4.6a7.8 7.8 0 0 1-.7 1.7Z"/>',
    'ingredient': '<path d="M12 21c-4.5 0-7.5-3.3-7.5-7.8 0-4 2.7-7.2 7.5-7.2s7.5 3.2 7.5 7.2C19.5 17.7 16.5 21 12 21Z"/><path d="M12 6c0-2 1.5-3.5 3.5-3.5"/><path d="M9 5c1.5 0 3 1 3 2"/>',
    'add': '<path d="M12 5v14M5 12h14"/>',
    'plus': '<path d="M12 5v14M5 12h14"/>',
    'remove': '<path d="M5 12h14"/>',
    'minus': '<path d="M5 12h14"/>',
    'edit': '<path d="M11 4H4a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7"/><path d="M18.5 2.5a2.121 2.121 0 0 1 3 3L12 15l-4 1 1-4 9.5-9.5z"/>',
    'delete': '<polyline points="3 6 5 6 21 6"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/><line x1="10" y1="11" x2="10" y2="17"/><line x1="14" y1="11" x2="14" y2="17"/>',
    'trash': '<polyline points="3 6 5 6 21 6"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/><line x1="10" y1="11" x2="10" y2="17"/><line x1="14" y1="11" x2="14" y2="17"/>',
    'close': '<path d="m6 6 12 12M18 6 6 18"/>',
    'check': '<path d="m4 12 5 5L20 6"/>',
    'filter': '<path d="M3 5h18M6 12h12M10 19h4"/>',
    'arrow': '<path d="M4 12h15M13 5l7 7-7 7"/>',
    'back': '<path d="m15 18-6-6 6-6"/>',
    'chevron': '<path d="m8 5 7 7-7 7"/>',
    'upload': '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" y1="3" x2="12" y2="15"/>',
    'image': '<rect x="3" y="4" width="18" height="16" rx="2.5"/><circle cx="8.5" cy="9.5" r="1.5"/><path d="m21 16-5-5L5 20"/>',
    'recipe': '<path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"/><path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z"/><path d="M9 7h6M9 11h4"/>',
    'clock': '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.5 2"/>',
    'serving': '<path d="M3 13a9 9 0 0 0 18 0H3z"/><path d="M12 4v3M7 5.5l1.5 2.5M17 5.5 15.5 8"/><path d="M6 18h12"/>',
    'star': '<path d="M12 2l3.09 6.26L22 9.27l-5 4.87 1.18 6.88L12 17.77l-6.18 3.25L7 14.14 2 9.27l6.91-1.01L12 2z"/>',
    'play': '<polygon points="6 4 20 12 6 20 6 4" fill="currentColor"/>',
    'pause': '<rect x="6" y="4" width="4" height="16" rx="1" fill="currentColor"/><rect x="14" y="4" width="4" height="16" rx="1" fill="currentColor"/>',
    'refresh': '<path d="M21 12a9 9 0 1 1-2.6-6.4L21 8"/><path d="M21 3v5h-5"/>',
    'eye': '<path d="M2.5 12s3.4-6 9.5-6 9.5 6 9.5 6-3.4 6-9.5 6-9.5-6-9.5-6Z"/><circle cx="12" cy="12" r="2.5"/>',
    'eye-off': '<path d="M17.94 17.94A10.07 10.07 0 0 1 12 20c-6.1 0-9.5-8-9.5-8a18.45 18.45 0 0 1 5.06-5.94"/><path d="M9.9 4.24A9.12 9.12 0 0 1 12 4c6.1 0 9.5 8 9.5 8a18.5 18.5 0 0 1-2.16 3.19"/><path d="m2 2 20 20"/>',
    'send': '<path d="m3 4 18 8-18 8 3-8zM6 12h15"/>',
    'lightbulb': '<path d="M9 18h6M10 21h4"/><path d="M12 2a7 7 0 0 0-4.5 12.3c.7.6 1.5 1.7 1.5 2.7h6c0-1 .8-2.1 1.5-2.7A7 7 0 0 0 12 2z"/>',
    'share': '<circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><line x1="8.59" y1="13.51" x2="15.42" y2="17.49"/><line x1="15.41" y1="6.51" x2="8.59" y2="10.49"/>',
    'comment': '<path d="M21 11.5a8.38 8.38 0 0 1-.9 3.8 8.5 8.5 0 0 1-7.6 4.7 8.38 8.38 0 0 1-3.8-.9L3 21l1.9-5.7a8.38 8.38 0 0 1-.9-3.8 8.5 8.5 0 0 1 4.7-7.6 8.38 8.38 0 0 1 3.8-.9h.5a8.48 8.48 0 0 1 8 8v.5z"/>',
    'flame': '<path d="M12 22c4 0 7-2.8 7-6.7 0-3.3-2.1-5.5-4.3-8.3.1 2.1-.8 3.2-1.8 3.8C12.2 7 10 4.5 7.5 3 8 7.7 5 9.6 5 14.8 5 19.1 8 22 12 22Z"/><path d="M12 22c-1.8-1-2.5-2.4-2.2-4.1.2-1.2 1.2-2.3 2.2-3.5 1.4 1.1 2.4 2.5 2.4 4.1 0 1.5-.9 2.8-2.4 3.5Z"/>',
    'badge-check': '<path d="M12 2l2.4 2.8 3.7-.4 1.3 3.5 3.3 1.7-1 3.6 2.1 3.1-2.6 2.6.2 3.7-3.7 1-1.8 3.3-3.6-1-3.6 1-1.8-3.3-3.7-1 .2-3.7-2.6-2.6 2.1-3.1-1-3.6 3.3-1.7 1.3-3.5 3.7.4L12 2z"/><path d="m9 12 2 2 4-4"/>',
    'palette': '<path d="M12 2C6.5 2 2 6.5 2 12s4.5 10 10 10c1.3 0 2.2-.9 2.2-2.1 0-.5-.2-1-.6-1.4-.3-.4-.5-.8-.5-1.3 0-1.1.9-2 2-2H17c2.8 0 5-2.2 5-5 0-4.6-4.5-8.2-10-8.2Z"/><circle cx="7.5" cy="10.5" r="1.2"/><circle cx="10.5" cy="7.5" r="1.2"/><circle cx="15.5" cy="7.5" r="1.2"/>',
    'sun': '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41"/>',
    'moon': '<path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/>',
    'phone': '<path d="M22 16.92v3a2 2 0 0 1-2.18 2 19.79 19.79 0 0 1-8.63-3.07 19.5 19.5 0 0 1-6-6 19.79 19.79 0 0 1-3.07-8.67A2 2 0 0 1 4.11 2h3a2 2 0 0 1 2 1.72c.12.96.36 1.9.7 2.81a2 2 0 0 1-.45 2.11L8.09 9.91a16 16 0 0 0 6 6l1.27-1.27a2 2 0 0 1 2.11-.45c.91.34 1.85.58 2.81.7A2 2 0 0 1 22 16.92z"/>',
    'lock': '<rect x="4" y="11" width="16" height="10" rx="2.5"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>',
    'mail': '<rect x="3" y="5" width="18" height="14" rx="2.5"/><path d="m3.5 7 8.5 6 8.5-6"/>',
    'shield': '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10Z"/><path d="m9 12 2 2 4-4"/>',
    'globe': '<circle cx="12" cy="12" r="9"/><path d="M3.6 9h16.8M3.6 15h16.8"/><path d="M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/>',
    'chevron-down': '<path d="m6 9 6 6 6-6"/>',
    'heart-pulse': '<path d="M19.5 12.6 12 20l-7.5-7.4a5 5 0 0 1 7.5-6.5 5 5 0 0 1 7.5 6.5Z"/><path d="M7.5 12h2.2l1.3-2.5 2 5 1.3-2.5h2.2"/>',
    'scale': '<rect x="3" y="4" width="18" height="17" rx="3"/><path d="M8 10a4 4 0 0 1 8 0"/><path d="m12 10 1.8-2.4"/>',
    'chart': '<path d="M3 3v18h18"/><path d="m7 15 4-4 3 3 5-6"/>',
    'more': '<circle cx="5" cy="12" r="1.4" fill="currentColor"/><circle cx="12" cy="12" r="1.4" fill="currentColor"/><circle cx="19" cy="12" r="1.4" fill="currentColor"/>',
    'mic': '<rect x="9" y="2.5" width="6" height="11" rx="3"/><path d="M5.5 11.5a6.5 6.5 0 0 0 13 0"/><path d="M12 18v3.5M8.5 21.5h7"/>',
    'crown': '<path d="M3 18h18l-1.5-10-4.5 4-3-6-3 6-4.5-4z" fill="currentColor" fill-opacity="0.22"/><path d="M3 18h18l-1.5-10-4.5 4-3-6-3 6-4.5-4z"/><path d="M4 21h16"/>',
    'trophy': '<path d="M6 4h12v5a6 6 0 0 1-12 0V4z" fill="currentColor" fill-opacity="0.18"/><path d="M6 4h12v5a6 6 0 0 1-12 0V4z"/><path d="M6 6H3.5a1.5 1.5 0 0 0-1.5 1.5v1A3.5 3.5 0 0 0 5.5 12H6"/><path d="M18 6h2.5A1.5 1.5 0 0 1 22 7.5v1A3.5 3.5 0 0 1 18.5 12H18"/><path d="M12 15v4M8 21h8"/>',
    'award': '<circle cx="12" cy="9" r="5.5" fill="currentColor" fill-opacity="0.16"/><circle cx="12" cy="9" r="5.5"/><path d="M8.5 14 7 21l5-2.6L17 21l-1.5-7"/>',
    'scan': '<path d="M4 8V5a1.5 1.5 0 0 1 1.5-1.5H8M16 3.5h2.5A1.5 1.5 0 0 1 20 5v3M20 16v3a1.5 1.5 0 0 1-1.5 1.5H16M8 20.5H5.5A1.5 1.5 0 0 1 4 19v-3"/><path d="M4 12h16"/>',
    'barcode': '<path d="M3 7V5a1.5 1.5 0 0 1 1.5-1.5H7M17 3.5h2.5A1.5 1.5 0 0 1 21 5v2M21 17v2a1.5 1.5 0 0 1-1.5 1.5H17M7 20.5H4.5A1.5 1.5 0 0 1 3 19v-2"/><path d="M6.5 8v8M9.5 8v8M12 8v8M15 8v8M17.5 8v8"/>',
    'receipt': '<path d="M6 3h12v18l-2.5-1.8L13 21l-2.5-1.8L8 21l-2-1.5z"/><path d="M9 8h6M9 12h6M9 16h3.5"/>',
    'copy': '<rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15H4.5A1.5 1.5 0 0 1 3 13.5V4.5A1.5 1.5 0 0 1 4.5 3h9A1.5 1.5 0 0 1 15 4.5V5"/>',
    'leaf': '<path d="M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.48 19 2c1 2 2 4.18 2 8 0 5.5-4.78 10-10 10Z" fill="currentColor" fill-opacity="0.2"/><path d="M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.48 19 2c1 2 2 4.18 2 8 0 5.5-4.78 10-10 10Z"/><path d="M2 21c0-3 1.85-5.36 5.08-6C9.5 14.52 12 13 13 12"/>',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final effectiveColor = selected
        ? (selectedColor ?? c.primary)
        : (color ?? c.textPrimary);
    final innerBg = c.navSelectedBg;

    final selectedKey = '$name-filled';
    final resolvedKey = (selected && _paths.containsKey(selectedKey)) ? selectedKey : name;
    final rawBody = _paths[resolvedKey] ?? _paths['spark']!;

    final hexColor = effectiveColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2);
    final innerHex = innerBg.toARGB32().toRadixString(16).padLeft(8, '0').substring(2);
    final body = rawBody
        .replaceAll('currentColor', '#$hexColor')
        .replaceAll('#INNER', '#$innerHex');

    final svg = '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#$hexColor" stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round">$body</svg>';

    return SvgPicture.string(
      svg,
      width: size,
      height: size,
    );
  }
}

/// Alias tương thích ngược cho toàn bộ màn hình hiện có.
class ScIcon extends StatelessWidget {
  const ScIcon(
    this.name, {
    super.key,
    this.size = 22,
    this.color,
    this.selected = false,
    this.strokeWidth = 1.8,
  });

  final String name;
  final double size;
  final Color? color;
  final bool selected;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SmartCookSvgIcon(
      name,
      size: size,
      color: color,
      selected: selected,
      strokeWidth: strokeWidth,
    );
  }
}
