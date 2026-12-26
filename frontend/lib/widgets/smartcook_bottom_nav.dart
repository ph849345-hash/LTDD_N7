import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'liquid_glass.dart';
import 'sc_icon.dart';

class SmartCookNavItem {
  const SmartCookNavItem({
    required this.icon,
    required this.label,
  });

  final String icon;
  final String label;
}

/// Thanh điều hướng thông minh dạng viên thuốc nổi (không có lớp nền phía sau):
/// - Khi [smartExpandable] bật: thu gọn chỉ hiện nút trung tâm (Thực đơn),
///   chạm vào sẽ mở ra 2 bên đầy đủ 5 mục; chọn xong tự thu gọn lại.
/// - Khi [smartExpandable] tắt: luôn hiển thị đầy đủ thanh 5 mục với viên chọn trượt.
class SmartCookBottomNavigation extends StatefulWidget {
  const SmartCookBottomNavigation({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.smartExpandable = true,
    this.centerIndex = 2,
  });

  final List<SmartCookNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool smartExpandable;
  final int centerIndex;

  @override
  State<SmartCookBottomNavigation> createState() =>
      _SmartCookBottomNavigationState();
}

class _SmartCookBottomNavigationState extends State<SmartCookBottomNavigation> {
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant SmartCookBottomNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.smartExpandable && _expanded) {
      _expanded = false;
    }
  }

  void _handleCenterTap() {
    setState(() => _expanded = !_expanded);
  }

  void _handleItemTap(int index) {
    widget.onTap(index);
    if (widget.smartExpandable && _expanded) {
      setState(() => _expanded = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final count = widget.items.length;
    final showFullBar = !widget.smartExpandable || _expanded;
    final safeCenterIndex = widget.centerIndex.clamp(0, count - 1);
    final centerItem = widget.items[safeCenterIndex];

    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxAllowedWidth = math.min(640.0, constraints.maxWidth);
              const double collapsedSize = 70.0;
              final targetWidth = showFullBar ? maxAllowedWidth : collapsedSize;
              final targetHeight = showFullBar ? 66.0 : collapsedSize;

              return AnimatedContainer(
                duration: motion.ms(280),
                curve: motion.curve(Curves.easeOutCubic),
                width: targetWidth,
                height: targetHeight,
                child: LiquidGlassBox(
                  level: LiquidGlassLevel.floating,
                  borderRadius: BorderRadius.circular(999),
                  tintColor: !showFullBar
                      ? (c.isDark
                          ? Color.lerp(const Color(0xFF141B24), c.primary, 0.22)!
                          : Color.lerp(Colors.white, c.primarySoft, 0.26)!)
                      : (c.isDark
                          ? Color.lerp(const Color(0xFF10161E), c.background, 0.30)!
                          : Color.lerp(Colors.white, c.primarySoft, 0.16)!),
                  borderColor: !showFullBar
                      ? (widget.currentIndex == safeCenterIndex
                          ? c.primary.withValues(alpha: c.isDark ? 0.78 : 0.70)
                          : (c.isDark
                              ? Colors.white.withValues(alpha: 0.42)
                              : c.primary.withValues(alpha: 0.38)))
                      : (c.isDark
                          ? Colors.white.withValues(alpha: 0.26)
                          : Colors.white.withValues(alpha: 0.88)),
                  child: showFullBar
                      ? OverflowBox(
                          minWidth: maxAllowedWidth,
                          maxWidth: maxAllowedWidth,
                          minHeight: 66,
                          maxHeight: 66,
                          alignment: Alignment.center,
                          child: _buildFullPillBar(
                            context,
                            c,
                            t,
                            motion,
                            count,
                            maxAllowedWidth,
                          ),
                        )
                      : Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _buildCompactCenterDock(
                              context,
                              c,
                              t,
                              centerItem,
                              safeCenterIndex,
                            ),
                          ),
                        ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCompactCenterDock(
    BuildContext context,
    SmartCookColors c,
    SmartCookTypography t,
    SmartCookNavItem centerItem,
    int safeCenterIndex,
  ) {
    final onCenterTab = widget.currentIndex == safeCenterIndex;
    final fgColor = onCenterTab
        ? (c.isDark ? Colors.white : c.primaryDeep)
        : (c.isDark ? Colors.white.withValues(alpha: 0.92) : c.textPrimary);

    return Material(
      key: const ValueKey('smart-nav-collapsed'),
      color: Colors.transparent,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _handleCenterTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 70,
          height: 70,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 30,
                decoration: BoxDecoration(
                  color: onCenterTab
                      ? c.primary.withValues(alpha: c.isDark ? 0.30 : 0.16)
                      : c.primarySoft.withValues(alpha: c.isDark ? 0.24 : 0.55),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    SmartCookSvgIcon(
                      centerItem.icon,
                      size: 20,
                      selected: true,
                      color: onCenterTab
                          ? (c.isDark ? Colors.white : c.primaryDeep)
                          : c.primary,
                      selectedColor: onCenterTab
                          ? (c.isDark ? Colors.white : c.primaryDeep)
                          : c.primary,
                    ),
                    if (!onCenterTab)
                      Positioned(
                        right: 4,
                        top: 3,
                        child: Container(
                          width: 6.5,
                          height: 6.5,
                          decoration: BoxDecoration(
                            color: c.accent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.90),
                              width: 1.0,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                centerItem.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.label.copyWith(
                  fontSize: 10.2,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFullPillBar(
    BuildContext context,
    SmartCookColors c,
    SmartCookTypography t,
    SmartCookMotionData motion,
    int count,
    double totalWidth,
  ) {
    final innerWidth = totalWidth - 10;
    final itemWidth = innerWidth / count;
    final glassActive = context.scGlass.enabled;
    return Padding(
      key: const ValueKey('smart-nav-expanded'),
      padding: const EdgeInsets.all(5),
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: motion.ms(280),
            curve: motion.curve(Curves.easeOutCubic),
            left: widget.currentIndex * itemWidth,
            top: 0,
            bottom: 0,
            width: itemWidth,
            child: glassActive
                ? LiquidGlassBox(
                    level: LiquidGlassLevel.premium,
                    useBackdropFilter: false,
                    tintColor: c.isDark
                        ? Color.lerp(c.navSelectedBg, c.primary, 0.24)!
                        : Color.lerp(c.navSelectedBg, Colors.white, 0.28)!,
                    borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                    borderColor: c.primary.withValues(alpha: c.isDark ? 0.52 : 0.45),
                    child: const SizedBox.expand(),
                  )
                : Container(
                    decoration: BoxDecoration(
                      color: c.navSelectedBg,
                      borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                    ),
                  ),
          ),
          Row(
            children: List.generate(count, (i) {
              final item = widget.items[i];
              final active = i == widget.currentIndex;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _handleItemTap(i),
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
      ),
    );
  }
}
