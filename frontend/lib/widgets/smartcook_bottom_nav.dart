import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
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

/// Thanh điều hướng thông minh dạng viên thuốc nổi với **viên kính Liquid Glass trượt liên tục**:
/// - Khi [smartExpandable] bật: thu gọn chỉ hiện nút trung tâm (Thực đơn),
///   chạm vào sẽ mở ra 2 bên đầy đủ 5 mục; chọn xong tự thu gọn lại.
/// - Khi [smartExpandable] tắt: luôn hiển thị đầy đủ thanh 5 mục với viên kính tròn/viên thuốc
///   trượt vật lý lò xo liên tục giữa các tab mà không xê dịch icon hay làm render lại toàn app.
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

class _SmartCookBottomNavigationState extends State<SmartCookBottomNavigation>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late final AnimationController _orbController;
  static const SpringDescription _orbSpring = SpringDescription(
    mass: 1.0,
    stiffness: 340.0,
    damping: 27.5,
  );

  @override
  void initState() {
    super.initState();
    _orbController = AnimationController.unbounded(
      vsync: this,
      value: widget.currentIndex.toDouble(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!context.scMotion.enabled && _orbController.isAnimating) {
      _orbController.stop();
      _orbController.value = widget.currentIndex.toDouble();
    }
  }

  @override
  void didUpdateWidget(covariant SmartCookBottomNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.smartExpandable && _expanded) {
      _expanded = false;
    }
    final target = widget.currentIndex.toDouble();
    final motionEnabled = SmartCookMotionScope.read(context).enabled;
    if (!motionEnabled) {
      _orbController.stop();
      _orbController.value = target;
    } else if (oldWidget.currentIndex != widget.currentIndex) {
      final sim = SpringSimulation(
        _orbSpring,
        _orbController.value,
        target,
        _orbController.velocity,
      );
      _orbController.animateWith(sim);
    }
  }

  @override
  void dispose() {
    _orbController.dispose();
    super.dispose();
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
    final double baseOrbWidth = math.min(itemWidth - 2.0, 74.0).clamp(46.0, itemWidth);
    const double baseOrbHeight = 54.0;

    return Padding(
      key: const ValueKey('smart-nav-expanded'),
      padding: const EdgeInsets.all(5),
      child: Stack(
        alignment: Alignment.centerLeft,
        clipBehavior: Clip.none,
        children: [
          // Viên kính Liquid Glass trượt liên tục theo vật lý lò xo giữa các mục
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _orbController,
              builder: (context, _) {
                final pos = _orbController.value.clamp(0.0, (count - 1).toDouble());
                final velocity = motion.enabled ? _orbController.velocity.abs() : 0.0;
                final stretch = (velocity * 0.018).clamp(0.0, 0.24);
                final double orbWidth = (baseOrbWidth * (1.0 + stretch))
                    .clamp(baseOrbWidth, itemWidth * 1.18)
                    .toDouble();
                final double orbHeight = baseOrbHeight * (1.0 - stretch * 0.08);
                final double centerX = (pos + 0.5) * itemWidth;
                final double maxLeft = math.max<double>(0.0, innerWidth - orbWidth);
                final double left = (centerX - orbWidth * 0.5).clamp(0.0, maxLeft).toDouble();

                return Transform.translate(
                  offset: Offset(left, 0),
                  child: _SlidingGlassOrb(
                    key: const ValueKey('smart-nav-sliding-orb'),
                    width: orbWidth,
                    height: orbHeight,
                    glassActive: glassActive,
                    colors: c,
                  ),
                );
              },
            ),
          ),
          Row(
            children: List.generate(count, (i) {
              final item = widget.items[i];
              final active = i == widget.currentIndex;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: active,
                  label: item.label,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _handleItemTap(i),
                    child: SizedBox(
                      height: double.infinity,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedScale(
                            scale: (active && motion.enabled) ? 1.09 : 1.0,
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
                            duration: motion.ms(180),
                            style: t.caption.copyWith(
                              fontSize: 10.5,
                              fontWeight: active ? FontWeight.w800 : FontWeight.w500,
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
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Viên kính nổi trượt giữa các mục: dùng transform + gradient nhẹ (không tạo thêm BackdropFilter)
/// để đạt 60fps trên mọi thiết bị và luôn rõ tương phản ở cả Sáng/Tối & 36 Theme.
class _SlidingGlassOrb extends StatelessWidget {
  const _SlidingGlassOrb({
    super.key,
    required this.width,
    required this.height,
    required this.glassActive,
    required this.colors,
  });

  final double width;
  final double height;
  final bool glassActive;
  final SmartCookColors colors;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final radius = BorderRadius.circular(999);

    if (!glassActive) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: c.navSelectedBg,
          borderRadius: radius,
          border: Border.all(
            color: c.primary.withValues(alpha: c.isDark ? 0.45 : 0.25),
            width: 1.0,
          ),
        ),
      );
    }

    final topSurface = c.isDark
        ? Color.lerp(const Color(0xFF1A222E), c.primary, 0.30)!
            .withValues(alpha: 0.78)
        : Color.lerp(Colors.white, c.primarySoft, 0.44)!.withValues(alpha: 0.76);
    final bottomSurface = c.isDark
        ? Color.lerp(const Color(0xFF10161F), c.navSelectedBg, 0.56)!
            .withValues(alpha: 0.84)
        : Color.lerp(c.navSelectedBg, c.accent, 0.14)!.withValues(alpha: 0.68);
    final rimColor = c.isDark
        ? Color.lerp(Colors.white, c.primary, 0.45)!.withValues(alpha: 0.46)
        : Color.lerp(Colors.white, c.primary, 0.26)!.withValues(alpha: 0.86);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topSurface, bottomSurface],
        ),
        border: Border.all(color: rimColor, width: 1.15),
        boxShadow: [
          BoxShadow(
            color: c.primary.withValues(alpha: c.isDark ? 0.32 : 0.18),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.26 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          height: height * 0.32,
          margin: const EdgeInsets.fromLTRB(6, 2, 6, 0),
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: c.isDark ? 0.18 : 0.44),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
