import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/onboarding_stages.dart';
import '../widgets/sc_icon.dart';
import '../widgets/smartcook_logo.dart';

/// Màn hình Onboarding "Culinary Cinematic – Hành trình khám phá ẩm thực".
/// - 5 trang có bố cục, ảnh món ăn/nguyên liệu thực tế và animation parallax riêng biệt.
/// - Tự động đồng bộ màu sắc, họa tiết, nền sáng/tối & vật liệu Liquid Glass của 36 Theme.
/// - Tôn trọng hoàn toàn cài đặt Reduce Motion và chế độ hiệu năng tiết kiệm.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onFinish});
  final VoidCallback onFinish;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _controller = PageController();
  final ValueNotifier<double> _pageOffset = ValueNotifier<double>(0.0);
  late final AnimationController _introController;
  late final AnimationController _ambientController;

  int _currentPage = 0;
  bool _precached = false;
  bool _introStarted = false;

  List<OnboardingPageSpec> get _pages => smartCookOnboardingPages;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 880),
    );
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
    _controller.addListener(_handlePageScroll);
  }

  void _handlePageScroll() {
    if (!_controller.hasClients) return;
    final nextOffset = _controller.page ?? _currentPage.toDouble();
    if ((nextOffset - _pageOffset.value).abs() > 0.001) {
      _pageOffset.value = nextOffset;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!_precached) {
      _precached = true;
      for (final asset in onboardingPrecacheAssetPaths) {
        try {
          precacheImage(ResizeImage(AssetImage(asset), width: 720), context);
        } catch (_) {}
      }
    }

    final nextMotion = context.scMotion.enabled;
    final isPowerSaver = context.scGlass.isPowerSaver;
    final targetAmbient = isPowerSaver
        ? const Duration(seconds: 15)
        : const Duration(seconds: 10);
    if (_ambientController.duration != targetAmbient) {
      final prev = _ambientController.value;
      _ambientController.duration = targetAmbient;
      _ambientController.value = prev;
    }

    if (nextMotion) {
      if (!_introStarted) {
        _introStarted = true;
        _introController.forward();
      } else if (_introController.value < 1.0 && !_introController.isAnimating) {
        _introController.value = 1.0;
      }
      if (!_ambientController.isAnimating) {
        _ambientController.repeat();
      }
    } else {
      _introStarted = true;
      _introController.stop();
      _introController.value = 1.0;
      _ambientController.stop();
      if (_ambientController.value == 0.0) {
        _ambientController.value = 0.22;
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handlePageScroll);
    _controller.dispose();
    _pageOffset.dispose();
    _introController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    final target = index.clamp(0, _pages.length - 1);
    final motion = SmartCookMotionScope.read(context);
    if (!motion.enabled) {
      _controller.jumpToPage(target);
      _pageOffset.value = target.toDouble();
      setState(() {
        _currentPage = target;
      });
    } else {
      _controller.animateToPage(
        target,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _goToPage(_currentPage + 1);
    } else {
      widget.onFinish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final motion = context.scMotion;
    final glassEnabled = context.scGlass.enabled;
    final activeSpec = _pages[_currentPage];
    final isLastPage = _currentPage == _pages.length - 1;

    return DecorativeScaffold(
      backgroundColor: c.background,
      decorationOpacity: 1.0,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Lớp dải sáng & lụa màu đồng bộ Theme chạy liên tục xuyên suốt 5 trang
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: Listenable.merge([_ambientController, _pageOffset]),
                builder: (_, __) => OnboardingCinematicBackdrop(
                  pageOffset: _pageOffset.value,
                  ambientPhase: _ambientController.value,
                  pageCount: _pages.length,
                ),
              ),
            ),
          ),

          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compactHeight = constraints.maxHeight < 680;
                    final vPad = compactHeight ? 8.0 : 14.0;

                    return Column(
                      children: [
                        // 1. Header Thương hiệu + Nút Bỏ qua Liquid Glass
                        Padding(
                          padding: EdgeInsets.fromLTRB(20, vPad, 20, compactHeight ? 4 : 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: SmartCookLogo(
                                    variant: SmartCookLogoVariant.horizontal,
                                    size: compactHeight ? 34 : 38,
                                    animatedEntrance: true,
                                    useGlassFrame: glassEnabled,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              AnimatedOpacity(
                                duration: motion.ms(200),
                                opacity: isLastPage ? 0.0 : 1.0,
                                child: IgnorePointer(
                                  ignoring: isLastPage,
                                  child: _SkipGlassPill(
                                    onTap: widget.onFinish,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // 2. Sân khấu Hình ảnh & Motion riêng từng trang
                        Expanded(
                          child: PageView.builder(
                            controller: _controller,
                            physics: const BouncingScrollPhysics(),
                            onPageChanged: (idx) => setState(() => _currentPage = idx),
                            itemCount: _pages.length,
                            itemBuilder: (context, idx) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: AnimatedBuilder(
                                  animation: Listenable.merge([
                                    _ambientController,
                                    _introController,
                                    _pageOffset,
                                  ]),
                                  builder: (_, __) {
                                    final stageIntro =
                                        ((_introController.value - 0.10) / 0.65)
                                            .clamp(0.0, 1.0);
                                    return OnboardingStageCanvas(
                                      pageIndex: idx,
                                      parallaxDelta: _pageOffset.value - idx,
                                      ambientPhase: _ambientController.value,
                                      introProgress: motion.enabled ? stageIntro : 1.0,
                                      motionEnabled: motion.enabled,
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        ),

                        // 3. Thẻ Nội dung Editorial Liquid Glass + Phù hiệu nổi + Chuyển trang
                        AnimatedBuilder(
                          animation: _introController,
                          builder: (context, child) {
                            final cardT = motion.enabled
                                ? Curves.easeOutCubic.transform(
                                    ((_introController.value - 0.25) / 0.62)
                                        .clamp(0.0, 1.0),
                                  )
                                : 1.0;
                            return Opacity(
                              opacity: cardT,
                              child: Transform.translate(
                                offset: Offset(0, (1.0 - cardT) * 18),
                                child: child,
                              ),
                            );
                          },
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              20,
                              compactHeight ? 14 : 22,
                              20,
                              compactHeight ? 14 : 22,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _OnboardingEditorialCard(
                                  spec: activeSpec,
                                  compact: compactHeight,
                                ),
                                SizedBox(height: compactHeight ? 12 : 16),

                                // Dấu phân trang tương tác (vuốt hoặc chạm trực tiếp từng chấm)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(_pages.length, (i) {
                                    final selected = _currentPage == i;
                                    return Semantics(
                                      button: true,
                                      selected: selected,
                                      label: 'Trang ${i + 1} / ${_pages.length}',
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _goToPage(i),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                            vertical: 6,
                                          ),
                                          child: AnimatedContainer(
                                            duration: motion.ms(260),
                                            curve: motion.curve(Curves.easeOutCubic),
                                            width: selected ? 26 : 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? c.primary
                                                  : c.textSecondary.withValues(alpha: 0.28),
                                              borderRadius: BorderRadius.circular(999),
                                              boxShadow: selected
                                                  ? [
                                                      BoxShadow(
                                                        color: c.primary.withValues(alpha: 0.36),
                                                        blurRadius: 8,
                                                        offset: const Offset(0, 2),
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ),

                                SizedBox(height: compactHeight ? 10 : 14),

                                // Nút CTA chính đồng bộ Theme
                                AnimatedBuilder(
                                  animation: _introController,
                                  builder: (_, btn) {
                                    final btnT = motion.enabled
                                        ? Curves.easeOutCubic.transform(
                                            ((_introController.value - 0.42) / 0.58)
                                                .clamp(0.0, 1.0),
                                          )
                                        : 1.0;
                                    return Opacity(opacity: btnT, child: btn);
                                  },
                                  child: _OnboardingPrimaryCta(
                                    label: isLastPage ? 'Bắt đầu khám phá' : 'Tiếp tục',
                                    isLastPage: isLastPage,
                                    onPressed: _nextPage,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SkipGlassPill extends StatelessWidget {
  const _SkipGlassPill({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return LiquidGlassBox(
      level: LiquidGlassLevel.floating,
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
      child: Text(
        'Bỏ qua',
        style: t.label.copyWith(
          color: c.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _OnboardingEditorialCard extends StatelessWidget {
  const _OnboardingEditorialCard({
    required this.spec,
    required this.compact,
  });

  final OnboardingPageSpec spec;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        LiquidGlassBox(
          level: LiquidGlassLevel.premium,
          borderRadius: BorderRadius.circular(28),
          padding: EdgeInsets.fromLTRB(
            18,
            compact ? 26 : 32,
            18,
            compact ? 14 : 18,
          ),
          child: AnimatedSwitcher(
            duration: motion.ms(260),
            switchInCurve: motion.curve(Curves.easeOutCubic),
            switchOutCurve: motion.curve(Curves.easeIn),
            transitionBuilder: (child, anim) {
              if (!motion.enabled) return child;
              return FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.05, 0),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              );
            },
            child: Column(
              key: ValueKey(spec.id),
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  spec.title,
                  textAlign: TextAlign.center,
                  style: t.display.copyWith(
                    color: c.textPrimary,
                    fontSize: compact ? 22 : 24.5,
                    fontWeight: FontWeight.w800,
                    height: 1.18,
                    letterSpacing: -0.45,
                  ),
                ),
                SizedBox(height: compact ? 6 : 9),
                Text(
                  spec.subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium.copyWith(
                    color: c.textSecondary,
                    fontSize: compact ? 13.2 : 14.0,
                    height: 1.42,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: compact ? 10 : 14),
                Row(
                  children: [
                    for (int i = 0; i < spec.highlights.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: LiquidGlassBox(
                          level: LiquidGlassLevel.subtle,
                          borderRadius: BorderRadius.circular(15),
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: compact ? 7 : 9,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SmartCookSvgIcon(
                                spec.highlights[i].icon,
                                size: 17,
                                color: c.primary,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                spec.highlights[i].label,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t.caption.copyWith(
                                  color: c.textPrimary,
                                  fontSize: 10.6,
                                  fontWeight: FontWeight.w700,
                                  height: 1.18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),

        // Phù hiệu biểu tượng tròn nổi phía đỉnh thẻ Editorial
        Positioned(
          top: compact ? -22 : -25,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.primary.withValues(alpha: c.isDark ? 0.24 : 0.14),
            ),
            child: LiquidGlassBox(
              level: LiquidGlassLevel.floating,
              width: compact ? 44 : 48,
              height: compact ? 44 : 48,
              borderRadius: BorderRadius.circular(999),
              child: Center(
                child: AnimatedSwitcher(
                  duration: motion.ms(220),
                  child: SmartCookSvgIcon(
                    spec.badgeIcon,
                    key: ValueKey('badge_${spec.id}'),
                    size: 21,
                    color: c.primary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _OnboardingPrimaryCta extends StatefulWidget {
  const _OnboardingPrimaryCta({
    required this.label,
    required this.isLastPage,
    required this.onPressed,
  });

  final String label;
  final bool isLastPage;
  final VoidCallback onPressed;

  @override
  State<_OnboardingPrimaryCta> createState() => _OnboardingPrimaryCtaState();
}

class _OnboardingPrimaryCtaState extends State<_OnboardingPrimaryCta> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final glassActive = context.scGlass.enabled;

    final gradStart = Color.lerp(
      c.buttonPrimaryBg,
      Colors.white,
      c.isDark ? 0.10 : 0.16,
    )!;
    final gradEnd = Color.lerp(c.buttonPrimaryBg, c.primaryDeep, 0.45)!;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: (_pressed && motion.enabled) ? 0.975 : 1.0,
        duration: motion.ms(110),
        child: Container(
          height: 52,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [gradStart, c.buttonPrimaryBg, gradEnd],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: glassActive ? 0.42 : 0.16),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: c.buttonPrimaryBg.withValues(alpha: c.isDark ? 0.34 : 0.28),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              onTap: widget.onPressed,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AnimatedSwitcher(
                          duration: motion.ms(200),
                          child: Text(
                            widget.label,
                            key: ValueKey(widget.label),
                            maxLines: 1,
                            style: t.label.copyWith(
                              color: c.buttonPrimaryFg,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SmartCookSvgIcon(
                      widget.isLastPage ? 'spark' : 'arrow',
                      size: 19,
                      color: c.buttonPrimaryFg,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
