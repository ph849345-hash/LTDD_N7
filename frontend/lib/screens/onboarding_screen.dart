import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';
import '../widgets/smartcook_logo.dart';
import '../widgets/theme_artwork.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onFinish});
  final VoidCallback onFinish;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _currentPage = 0;

  final List<_OnboardingItem> _pages = const [
    _OnboardingItem(
      title: 'Tủ lạnh thông minh\n& AI thị giác',
      subtitle:
          'Quản lý nguyên liệu thông minh. Chụp ảnh tủ lạnh để AI tự động nhận diện và nhắc hạn sử dụng kịp thời.',
      icon: 'fridge',
      badge: 'QUẢN LÝ THỰC PHẨM',
      season: SmartCookSeason.classic,
    ),
    _OnboardingItem(
      title: 'Hơn 100+ công thức\n& Trợ lý bếp AI',
      subtitle:
          'Tìm món ngon từ chính những gì bạn có trong bếp. Hướng dẫn từng bước rõ ràng với đồng hồ bấm giờ rảnh tay.',
      icon: 'chef-hat',
      badge: 'NẤU ĂN DỄ DÀNG',
      season: SmartCookSeason.autumn,
    ),
    _OnboardingItem(
      title: 'Thực đơn tuần\n& Đi chợ tối ưu',
      subtitle:
          'Lên kế hoạch ăn uống cân bằng dinh dưỡng theo ngân sách gia đình. Tự động tổng hợp danh sách đi chợ.',
      icon: 'calendar',
      badge: 'TIẾT KIỆM & KHỎE MẠNH',
      season: SmartCookSeason.sakura,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _nextPage() {
    final motion = context.scMotion;
    if (_currentPage < _pages.length - 1) {
      if (!motion.enabled) {
        _controller.jumpToPage(_currentPage + 1);
      } else {
        _controller.nextPage(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    } else {
      widget.onFinish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final size = MediaQuery.sizeOf(context);
    final brightness = Theme.of(context).brightness;

    return DecorativeScaffold(
      backgroundColor: c.background,
      decorationOpacity: 0.85,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const SmartCookLogo(variant: SmartCookLogoVariant.full, size: 36),
                  if (_currentPage < _pages.length - 1)
                    TextButton(
                      onPressed: widget.onFinish,
                      child: Text(
                        'Bỏ qua',
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    ),
                ],
              ),
            ),

            Expanded(
              child: PageView.builder(
                controller: _controller,
                onPageChanged: (idx) => setState(() => _currentPage = idx),
                itemCount: _pages.length,
                itemBuilder: (context, idx) {
                  final item = _pages[idx];
                  final itemPalette = SmartCookColors.forSeason(item.season, brightness);

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: double.infinity,
                          height: size.height * 0.36,
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(color: c.divider),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: c.isDark ? 0.28 : 0.06),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(27),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SmartCookThemeArtwork(
                                  season: item.season,
                                  palette: itemPalette,
                                ),
                                SmartCookFoodImage(
                                  imagePath: 'assets/images/banners/home_hero.png',
                                  title: item.badge,
                                  width: double.infinity,
                                  height: double.infinity,
                                  borderRadius: 27,
                                  fit: BoxFit.cover,
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withValues(alpha: 0.62),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 20,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.surface.withValues(alpha: 0.94),
                                      borderRadius: BorderRadius.circular(30),
                                      border: Border.all(color: c.divider),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SmartCookSvgIcon(
                                          item.icon,
                                          size: 18,
                                          color: itemPalette.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          item.badge,
                                          style: t.caption.copyWith(
                                            color: itemPalette.primary,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          item.title,
                          textAlign: TextAlign.center,
                          style: t.display.copyWith(fontSize: 25, height: 1.2),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          item.subtitle,
                          textAlign: TextAlign.center,
                          style: t.bodyMedium.copyWith(
                            color: c.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _pages.length,
                      (i) => AnimatedContainer(
                        duration: motion.ms(240),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _currentPage == i ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _currentPage == i ? c.primary : c.divider,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  SmartCookButton(
                    label: _currentPage == _pages.length - 1 ? 'Bắt đầu ngay' : 'Tiếp tục',
                    icon: 'arrow',
                    onPressed: _nextPage,
                  ),
                ],
              ),
            ),
          ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingItem {
  const _OnboardingItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.badge,
    required this.season,
  });

  final String title;
  final String subtitle;
  final String icon;
  final String badge;
  final SmartCookSeason season;
}
