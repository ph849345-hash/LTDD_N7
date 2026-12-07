import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'sc_icon.dart';

class SmartCookNavItem {
  const SmartCookNavItem({
    required this.icon,
    required this.label,
  });

  final String icon;
  final String label;
}

/// Thanh điều hướng dạng viên thuốc nổi (Floating Pill) với hiệu ứng trượt mượt mà.
class SmartCookBottomNavigation extends StatelessWidget {
  const SmartCookBottomNavigation({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<SmartCookNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final count = items.length;

    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              height: 68,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: c.navBackground,
                borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                border: Border.all(color: c.divider.withValues(alpha: 0.9)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: c.isDark ? 0.30 : 0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final itemWidth = constraints.maxWidth / count;
                  return Stack(
                    children: [
                      // Viên nền trượt mượt giữa các tab (tức thời khi tắt hiệu ứng)
                      AnimatedPositioned(
                        duration: motion.ms(280),
                        curve: motion.curve(Curves.easeOutCubic),
                        left: currentIndex * itemWidth,
                        top: 0,
                        bottom: 0,
                        width: itemWidth,
                        child: Container(
                          decoration: BoxDecoration(
                            color: c.navSelectedBg,
                            borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                          ),
                        ),
                      ),
                      Row(
                        children: List.generate(count, (i) {
                          final item = items[i];
                          final active = i == currentIndex;
                          return Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => onTap(i),
                              child: SizedBox(
                                height: double.infinity,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AnimatedScale(
                                      scale: (active && motion.enabled) ? 1.08 : 1.0,
                                      duration: motion.ms(220),
                                      curve: motion.curve(Curves.easeOutBack),
                                      child: SmartCookSvgIcon(
                                        item.icon,
                                        size: 20,
                                        selected: active,
                                        color: c.navUnselectedFg,
                                        selectedColor: c.navSelectedFg,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    AnimatedDefaultTextStyle(
                                      duration: motion.ms(200),
                                      style: t.caption.copyWith(
                                        fontSize: 10.5,
                                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                        color: active ? c.navSelectedFg : c.navUnselectedFg,
                                      ),
                                      child: Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
