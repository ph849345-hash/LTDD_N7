import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'liquid_glass.dart';
import 'sc_icon.dart';

/// Mô tả cấu trúc nội dung một trang Onboarding Culinary Cinematic.
class OnboardingPageSpec {
  const OnboardingPageSpec({
    required this.id,
    required this.badgeLabel,
    required this.badgeIcon,
    required this.title,
    required this.subtitle,
    required this.highlights,
  });

  final String id;
  final String badgeLabel;
  final String badgeIcon;
  final String title;
  final String subtitle;
  final List<({String icon, String label})> highlights;
}

const List<OnboardingPageSpec> smartCookOnboardingPages = [
  OnboardingPageSpec(
    id: 'discovery',
    badgeLabel: 'KHÁM PHÁ ẨM THỰC',
    badgeIcon: 'recipe',
    title: 'Khám phá ẩm thực\nbất tận',
    subtitle:
        'Hàng trăm công thức Việt Nam và quốc tế chuẩn vị, tìm nhanh theo nguyên liệu bạn sẵn có.',
    highlights: [
      (icon: 'recipe', label: 'Đa dạng món ăn'),
      (icon: 'search', label: 'Dễ dàng tìm kiếm'),
      (icon: 'star', label: 'Chuẩn vị mỗi ngày'),
    ],
  ),
  OnboardingPageSpec(
    id: 'ai_assistant',
    badgeLabel: 'TRỢ LÝ BẾP AI',
    badgeIcon: 'ai',
    title: 'Trợ lý bếp AI\nđồng hành 24/7',
    subtitle:
        'Gợi ý thực đơn thông minh, hướng dẫn chế biến từng bước rõ ràng cùng đồng hồ bấm giờ.',
    highlights: [
      (icon: 'ai', label: 'Gợi ý thông minh'),
      (icon: 'timer', label: 'Nấu từng bước'),
      (icon: 'comment', label: 'Hỏi đáp bếp núc'),
    ],
  ),
  OnboardingPageSpec(
    id: 'smart_fridge',
    badgeLabel: 'TỦ LẠNH THÔNG MINH',
    badgeIcon: 'fridge',
    title: 'Tủ lạnh AI quét nhanh\nchống lãng phí',
    subtitle:
        'Chụp ảnh thực phẩm để AI tự động nhận diện, theo dõi hạn dùng và ưu tiên món nấu ngay.',
    highlights: [
      (icon: 'camera', label: 'Quét thực phẩm AI'),
      (icon: 'clock', label: 'Nhắc hạn sử dụng'),
      (icon: 'flame', label: 'Nấu từ đồ sẵn có'),
    ],
  ),
  OnboardingPageSpec(
    id: 'health_nutrition',
    badgeLabel: 'SỨC KHỎE & THỰC ĐƠN',
    badgeIcon: 'heart-pulse',
    title: 'Hồ sơ BMI & Thực đơn\ntuần khoa học',
    subtitle:
        'Theo dõi chỉ số cơ thể, thiết lập mục tiêu dinh dưỡng, lọc dị ứng và tự động gộp đi chợ.',
    highlights: [
      (icon: 'scale', label: 'Phân tích BMI'),
      (icon: 'shield', label: 'Lọc dị ứng an toàn'),
      (icon: 'shopping', label: 'Đi chợ tự động'),
    ],
  ),
  OnboardingPageSpec(
    id: 'community',
    badgeLabel: 'CỘNG ĐỒNG ẨM THỰC',
    badgeIcon: 'community',
    title: 'Cộng đồng yêu bếp\n& Dấu ấn riêng',
    subtitle:
        'Chia sẻ thành quả nấu ăn, theo dõi đầu bếp tài năng và biến hóa với 36 giao diện VIP.',
    highlights: [
      (icon: 'share', label: 'Chia sẻ món ngon'),
      (icon: 'user', label: 'Khám phá đầu bếp'),
      (icon: 'palette', label: 'Chủ đề VIP riêng'),
    ],
  ),
];

/// Danh sách toàn bộ hình ảnh cục bộ được precache trước khi vuốt để chuyển trang 0ms giật.
const List<String> onboardingPrecacheAssetPaths = [
  'assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg',
  'assets/images/recipes/real_bun_dau.jpg',
  'assets/images/recipes/pho_bo.jpg',
  'assets/images/ingredients/ca_chua_bi.jpg',
  'assets/images/ingredients/chanh.jpg',
  'assets/images/recipes/real_com_ga_nuong.jpg',
  'assets/images/cooking_steps/xao.jpg',
  'assets/images/recipes/real_cai_xanh_xao.jpg',
  'assets/images/ingredients/bo_sap.jpg',
  'assets/images/ingredients/bong_cai_xanh.jpg',
  'assets/images/recipes/salad_bo_trung.jpg',
  'assets/images/recipes/banh_xeo.jpg',
  'assets/images/recipes/bun_cha.jpg',
  'assets/images/avatars/chef_minh_anh.jpg',
  'assets/images/avatars/chef_hoang_nam.jpg',
];

/// Lớp dải lụa ánh sáng Culinary Cinematic phía sau các trang Onboarding.
/// Đồng bộ tuyệt đối bảng màu Theme hiện tại và chạy liên tục theo [pageOffset] không bị reset.
class OnboardingCinematicBackdrop extends StatelessWidget {
  const OnboardingCinematicBackdrop({
    super.key,
    required this.pageOffset,
    required this.ambientPhase,
    required this.pageCount,
  });

  final double pageOffset;
  final double ambientPhase;
  final int pageCount;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final simplified = context.scGlass.isPowerSaver;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _CinematicAuroraPainter(
          colors: c,
          pageOffset: pageOffset,
          ambientPhase: ambientPhase,
          pageCount: pageCount,
          simplified: simplified,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _CinematicAuroraPainter extends CustomPainter {
  const _CinematicAuroraPainter({
    required this.colors,
    required this.pageOffset,
    required this.ambientPhase,
    required this.pageCount,
    required this.simplified,
  });

  final SmartCookColors colors;
  final double pageOffset;
  final double ambientPhase;
  final int pageCount;
  final bool simplified;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 1 || size.height <= 1) return;
    final w = size.width;
    final h = size.height;
    final norm = (pageOffset / math.max(1, pageCount - 1)).clamp(0.0, 1.0);
    const tau = math.pi * 2;
    final sway = math.sin(ambientPhase * tau);
    final cosSway = math.cos(ambientPhase * tau);

    // 1. Vầng hào quang tâm Hero dịch chuyển uyển chuyển theo tiến trình lật trang
    final haloX = w * (0.34 + 0.32 * math.sin(norm * math.pi * 1.4 + 0.4)) + sway * 10;
    final haloY = h * (0.28 + 0.04 * cosSway);
    final primaryGlow = colors.isDark
        ? colors.primary.withValues(alpha: 0.22)
        : colors.primary.withValues(alpha: 0.14);
    final accentGlow = colors.isDark
        ? colors.accent.withValues(alpha: 0.16)
        : colors.accent.withValues(alpha: 0.14);

    canvas.drawCircle(
      Offset(haloX, haloY),
      w * 0.56,
      Paint()
        ..shader = RadialGradient(
          colors: [primaryGlow, Colors.transparent],
        ).createShader(Rect.fromCircle(center: Offset(haloX, haloY), radius: w * 0.56)),
    );

    final secX = w * (0.78 - 0.52 * norm) - sway * 8;
    final secY = h * (0.38 - 0.03 * sway);
    canvas.drawCircle(
      Offset(secX, secY),
      w * 0.44,
      Paint()
        ..shader = RadialGradient(
          colors: [accentGlow, Colors.transparent],
        ).createShader(Rect.fromCircle(center: Offset(secX, secY), radius: w * 0.44)),
    );

    if (simplified) return;

    // 2. Dải sóng lụa thị giác liên tục (không bị ngắt nhịp giữa các slide)
    final ribbonAlpha1 = colors.isDark ? 0.14 : 0.11;
    final ribbonAlpha2 = colors.isDark ? 0.10 : 0.09;

    _drawRibbonArc(
      canvas,
      size,
      yBase: h * 0.24,
      amp: h * 0.055,
      phaseShift: ambientPhase * tau - norm * 2.4,
      color: Color.lerp(colors.primary, colors.secondary, 0.45)!
          .withValues(alpha: ribbonAlpha1),
      strokeWidth: 26,
    );
    _drawRibbonArc(
      canvas,
      size,
      yBase: h * 0.36,
      amp: h * 0.042,
      phaseShift: -ambientPhase * tau + norm * 1.9 + 1.1,
      color: Color.lerp(colors.accent, colors.primarySoft, 0.40)!
          .withValues(alpha: ribbonAlpha2),
      strokeWidth: 16,
    );
  }

  void _drawRibbonArc(
    Canvas canvas,
    Size size, {
    required double yBase,
    required double amp,
    required double phaseShift,
    required Color color,
    required double strokeWidth,
  }) {
    final path = Path();
    const steps = 28;
    for (int i = 0; i <= steps; i++) {
      final u = i / steps;
      final x = u * size.width;
      final y = yBase +
          math.sin(u * math.pi * 2.2 + phaseShift) * amp +
          math.cos(u * math.pi * 1.4 - phaseShift * 0.6) * (amp * 0.38);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CinematicAuroraPainter old) =>
      old.colors != colors ||
      (old.pageOffset - pageOffset).abs() > 0.004 ||
      (old.ambientPhase - ambientPhase).abs() > 0.004 ||
      old.simplified != simplified;
}

/// Khung hiển thị nghệ thuật riêng biệt cho từng trong 5 trang Onboarding.
/// Mỗi trang có bố cục, hình ảnh, thành phần kính & hiệu ứng chuyển động parallax khác nhau.
class OnboardingStageCanvas extends StatelessWidget {
  const OnboardingStageCanvas({
    super.key,
    required this.pageIndex,
    required this.parallaxDelta,
    required this.ambientPhase,
    required this.introProgress,
    required this.motionEnabled,
  });

  final int pageIndex;

  /// Khoảng lệch tương đối so với trang hiện tại (`pageOffset - pageIndex`).
  final double parallaxDelta;
  final double ambientPhase;
  final double introProgress;
  final bool motionEnabled;

  @override
  Widget build(BuildContext context) {
    final scaleIntro = motionEnabled
        ? (0.90 + 0.10 * Curves.easeOutCubic.transform(introProgress))
        : 1.0;
    final fadeIntro = motionEnabled
        ? Curves.easeOut.transform(introProgress.clamp(0.0, 1.0))
        : 1.0;
    final pageFocus = (1.0 - parallaxDelta.abs() * 0.10).clamp(0.86, 1.0);
    final floatA = motionEnabled ? math.sin(ambientPhase * math.pi * 2) * 5.0 : 0.0;
    final floatB =
        motionEnabled ? math.cos(ambientPhase * math.pi * 2 + 1.0) * 5.5 : 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        return Opacity(
          opacity: fadeIntro,
          child: Transform.scale(
            scale: scaleIntro * pageFocus,
            child: switch (pageIndex) {
              0 => _buildDiscoveryStage(context, w, h, floatA, floatB),
              1 => _buildAiChefStage(context, w, h, floatA, floatB),
              2 => _buildSmartFridgeStage(context, w, h, floatA, floatB),
              3 => _buildHealthNutritionStage(context, w, h, floatA, floatB),
              _ => _buildCommunityStage(context, w, h, floatA, floatB),
            },
          ),
        );
      },
    );
  }

  // ── TRANG 1: KHÁM PHÁ ẨM THỰC — ĐĨA MÓN CHÍNH TRUNG TÂM + VỆ TINH NỔI ──
  Widget _buildDiscoveryStage(
    BuildContext context,
    double w,
    double h,
    double floatA,
    double floatB,
  ) {
    final c = context.scColors;
    final mainSize =
        math.min(w * 0.56, h * 0.78).clamp(96.0, 230.0);
    final miniSize = (mainSize * 0.42).clamp(48.0, 92.0);
    final ingSize = (mainSize * 0.25).clamp(32.0, 56.0);
    final pSlow = parallaxDelta * w * 0.12;
    final pFast = parallaxDelta * w * 0.30;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Vòng quỹ đạo ánh sáng mờ quanh món chính
        Transform.translate(
          offset: Offset(-pSlow * 0.5, 0),
          child: Container(
            width: mainSize + 34,
            height: mainSize + 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: c.primary.withValues(alpha: c.isDark ? 0.28 : 0.18),
                width: 1.4,
              ),
              gradient: RadialGradient(
                colors: [
                  c.primarySoft.withValues(alpha: c.isDark ? 0.20 : 0.38),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),

        // Đĩa Cá hồi sốt mật ong trung tâm
        Transform.translate(
          offset: Offset(-pSlow, floatA * 0.45),
          child: Container(
            width: mainSize,
            height: mainSize,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: c.isDark ? 0.28 : 0.88),
                  c.primary.withValues(alpha: 0.45),
                  c.accent.withValues(alpha: 0.40),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: c.primary.withValues(alpha: c.isDark ? 0.28 : 0.18),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipOval(
              child: _assetPhoto(
                'assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg',
                w: mainSize,
                h: mainSize,
              ),
            ),
          ),
        ),

        // Thẻ vệ tinh trên-trái: Bún đậu
        Positioned(
          left: math.max(8.0, w * 0.05),
          top: math.max(4.0, h * 0.05),
          child: Transform.translate(
            offset: Offset(-pFast, floatB),
            child: Transform.rotate(
              angle: -0.07,
              child: _FloatingDishThumbCard(
                assetPath: 'assets/images/recipes/real_bun_dau.jpg',
                label: 'Món Việt',
                size: miniSize,
              ),
            ),
          ),
        ),

        // Thẻ vệ tinh trên-phải: Phở bò
        Positioned(
          right: math.max(8.0, w * 0.05),
          top: math.max(10.0, h * 0.08),
          child: Transform.translate(
            offset: Offset(-pFast * 1.15, -floatA * 0.9),
            child: Transform.rotate(
              angle: 0.08,
              child: _FloatingDishThumbCard(
                assetPath: 'assets/images/recipes/pho_bo.jpg',
                label: 'Chuẩn vị',
                size: miniSize,
              ),
            ),
          ),
        ),

        // Nguyên liệu nổi dưới-trái: Cà chua bi
        Positioned(
          left: math.max(14.0, w * 0.09),
          bottom: math.max(8.0, h * 0.08),
          child: Transform.translate(
            offset: Offset(-pFast * 1.25, -floatB * 0.8),
            child: _FloatingIngredientBubble(
              assetPath: 'assets/images/ingredients/ca_chua_bi.jpg',
              size: ingSize,
            ),
          ),
        ),

        // Nguyên liệu nổi dưới-phải: Chanh vàng
        Positioned(
          right: math.max(14.0, w * 0.10),
          bottom: math.max(6.0, h * 0.06),
          child: Transform.translate(
            offset: Offset(-pFast * 0.9, floatA * 0.9),
            child: _FloatingIngredientBubble(
              assetPath: 'assets/images/ingredients/chanh.jpg',
              size: ingSize * 0.92,
            ),
          ),
        ),
      ],
    );
  }

  // ── TRANG 2: TRỢ LÝ BẾP AI — COLLAGE MÓN ĂN + BONG BÓNG HỎI ĐÁP KÍNH LỎNG ──
  Widget _buildAiChefStage(
    BuildContext context,
    double w,
    double h,
    double floatA,
    double floatB,
  ) {
    final c = context.scColors;
    final t = context.scText;
    final heroW = math.min(w * 0.56, 224.0);
    final heroH = (h * 0.78).clamp(96.0, 232.0);
    final pSlow = parallaxDelta * w * 0.14;
    final pFast = parallaxDelta * w * 0.30;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Ảnh chính chế biến Cơm gà nướng
        Transform.translate(
          offset: Offset(-pSlow + 16, floatA * 0.35),
          child: Container(
            width: heroW,
            height: heroH,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: Colors.white.withValues(alpha: c.isDark ? 0.24 : 0.72),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: c.primary.withValues(alpha: c.isDark ? 0.26 : 0.16),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _assetPhoto(
                    'assets/images/recipes/real_com_ga_nuong.jpg',
                    w: heroW,
                    h: heroH,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.48),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: c.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SmartCookSvgIcon('timer', size: 12, color: c.buttonPrimaryFg),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Bước 3 • 03:30',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.caption.copyWith(
                                  color: c.buttonPrimaryFg,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Bong bóng chat AI nổi góc trên-trái
        Positioned(
          left: math.max(8.0, w * 0.03),
          top: math.max(6.0, h * 0.06),
          child: Transform.translate(
            offset: Offset(-pFast, floatB * 0.8),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: math.min(w * 0.62, 232)),
              child: LiquidGlassBox(
                level: LiquidGlassLevel.floating,
                borderRadius: BorderRadius.circular(18),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [c.primary, c.accent],
                        ),
                      ),
                      child: Center(
                        child: SmartCookSvgIcon('ai', size: 15, color: c.buttonPrimaryFg),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'SmartCook AI',
                            style: t.caption.copyWith(
                              color: c.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 10.5,
                            ),
                          ),
                          Text(
                            'Gợi ý Cơm gà nướng chuẩn vị từ đồ sẵn có',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption.copyWith(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 10.8,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Ảnh bước nấu nhỏ gọn dưới-phải
        Positioned(
          right: math.max(8.0, w * 0.04),
          bottom: math.max(4.0, h * 0.06),
          child: Transform.translate(
            offset: Offset(-pFast * 1.15, -floatA * 0.75),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: math.min(w * 0.68, 224)),
              child: LiquidGlassBox(
                level: LiquidGlassLevel.floating,
                borderRadius: BorderRadius.circular(18),
                padding: const EdgeInsets.all(5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: _assetPhoto(
                        'assets/images/cooking_steps/xao.jpg',
                        w: 44,
                        h: 44,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Đang hướng dẫn',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption.copyWith(
                              color: c.textSecondary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Áp chảo lửa vừa',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption.copyWith(
                              color: c.textPrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── TRANG 3: TỦ LẠNH THÔNG MINH AI — KHUNG QUÉT AI + THẺ NGUYÊN LIỆU NỔI ──
  Widget _buildSmartFridgeStage(
    BuildContext context,
    double w,
    double h,
    double floatA,
    double floatB,
  ) {
    final c = context.scColors;
    final t = context.scText;
    final scannerW = math.min(w * 0.56, 212.0);
    final scannerH = (h * 0.76).clamp(96.0, 224.0);
    final pSlow = parallaxDelta * w * 0.14;
    final pFast = parallaxDelta * w * 0.30;
    final scanNorm = motionEnabled
        ? (0.5 - 0.5 * math.cos(ambientPhase * math.pi * 2))
        : 0.42;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Khung Scanner AI trung tâm
        Transform.translate(
          offset: Offset(-pSlow - 12, floatA * 0.25),
          child: SizedBox(
            width: scannerW,
            height: scannerH,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _assetPhoto(
                          'assets/images/recipes/real_cai_xanh_xao.jpg',
                          w: scannerW,
                          h: scannerH,
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                c.primaryDeep.withValues(alpha: 0.25),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.52),
                              ],
                            ),
                          ),
                        ),
                        // Tia quét ngang AI
                        Positioned(
                          left: 8,
                          right: 8,
                          top: 14 + scanNorm * (scannerH - 42),
                          child: Container(
                            height: 2.6,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(99),
                              gradient: LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  c.accent,
                                  Colors.white,
                                  c.accent,
                                  Colors.transparent,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: c.accent.withValues(alpha: 0.65),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 10,
                          child: Row(
                            children: [
                              const SmartCookSvgIcon('camera', size: 14, color: Colors.white),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'AI đã nhận diện 3 món tươi',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.caption.copyWith(
                                    color: Colors.white,
                                    fontSize: 10.2,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ScannerBracketPainter(
                      color: Color.lerp(c.accent, Colors.white, 0.35)!,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // 3 thẻ nhận diện nguyên liệu nổi xung quanh
        Positioned(
          right: math.max(6.0, w * 0.03),
          top: math.max(8.0, h * 0.07),
          child: Transform.translate(
            offset: Offset(-pFast, floatB * 0.9),
            child: const _FridgeDetectTag(
              assetPath: 'assets/images/ingredients/ca_chua_bi.jpg',
              name: 'Cà chua bi',
              status: 'Còn 5 ngày',
            ),
          ),
        ),
        Positioned(
          right: math.max(4.0, w * 0.02),
          top: h * 0.39,
          child: Transform.translate(
            offset: Offset(-pFast * 1.12, -floatA * 0.8),
            child: const _FridgeDetectTag(
              assetPath: 'assets/images/ingredients/bong_cai_xanh.jpg',
              name: 'Bông cải xanh',
              status: 'Còn 4 ngày',
            ),
          ),
        ),
        Positioned(
          left: math.max(6.0, w * 0.03),
          bottom: math.max(6.0, h * 0.05),
          child: Transform.translate(
            offset: Offset(-pFast * 1.2, floatB * 0.65),
            child: const _FridgeDetectTag(
              assetPath: 'assets/images/ingredients/bo_sap.jpg',
              name: 'Bơ sáp chín',
              status: 'Dùng ngay hôm nay',
            ),
          ),
        ),
      ],
    );
  }

  // ── TRANG 4: SỨC KHỎE & THỰC ĐƠN — BMI ARC CARD + SALAD LÀNH MẠNH ──
  Widget _buildHealthNutritionStage(
    BuildContext context,
    double w,
    double h,
    double floatA,
    double floatB,
  ) {
    final c = context.scColors;
    final t = context.scText;
    final dishSize = math.min(w * 0.44, h * 0.62).clamp(88.0, 178.0);
    final pSlow = parallaxDelta * w * 0.14;
    final pFast = parallaxDelta * w * 0.28;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Ảnh Salad bơ trứng lòng đào bên phải
        Positioned(
          right: math.max(10.0, w * 0.05),
          top: math.max(8.0, h * 0.08),
          child: Transform.translate(
            offset: Offset(-pSlow, floatA * 0.55),
            child: Container(
              width: dishSize,
              height: dishSize,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: c.isDark ? 0.25 : 0.85),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: c.primary.withValues(alpha: c.isDark ? 0.25 : 0.16),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipOval(
                child: _assetPhoto(
                  'assets/images/recipes/salad_bo_trung.jpg',
                  w: dishSize,
                  h: dishSize,
                ),
              ),
            ),
          ),
        ),

        // Card kính lỏng Hồ sơ BMI & Macro bên trái
        Positioned(
          left: math.max(10.0, w * 0.04),
          top: math.max(14.0, h * 0.14),
          child: Transform.translate(
            offset: Offset(-pFast, floatB * 0.65),
            child: SizedBox(
              width: math.max(166.0, math.min(w * 0.56, 198.0)),
              child: LiquidGlassBox(
                level: LiquidGlassLevel.floating,
                borderRadius: BorderRadius.circular(22),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: CustomPaint(
                            painter: _MiniBmiArcPainter(
                              primary: c.primary,
                              accent: c.accent,
                              track: c.divider,
                              pulse: motionEnabled
                                  ? 0.5 + 0.5 * math.sin(ambientPhase * math.pi * 2)
                                  : 0.5,
                            ),
                            child: Center(
                              child: Text(
                                '22.5',
                                style: t.caption.copyWith(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Chỉ số BMI',
                                style: t.caption.copyWith(
                                  color: c.textSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Cân đối',
                                style: t.caption.copyWith(
                                  color: c.success,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _MacroBarRow(label: 'Đạm', ratio: 0.72, color: c.primary),
                    const SizedBox(height: 5),
                    _MacroBarRow(label: 'Chất xơ', ratio: 0.84, color: c.secondary),
                    const SizedBox(height: 5),
                    _MacroBarRow(label: 'Calo', ratio: 0.62, color: c.accent),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Chip lịch tuần & lọc dị ứng nổi ở mép dưới
        Positioned(
          right: math.max(12.0, w * 0.06),
          bottom: math.max(6.0, h * 0.06),
          child: Transform.translate(
            offset: Offset(-pFast * 1.1, -floatA * 0.7),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: math.max(140, w - 24)),
              child: LiquidGlassBox(
                level: LiquidGlassLevel.floating,
                borderRadius: BorderRadius.circular(999),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SmartCookSvgIcon('shield', size: 14, color: c.primary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Thực đơn 7 ngày • Lọc dị ứng',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 10.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── TRANG 5: CỘNG ĐỒNG — THẺ BÀI VIẾT CHIA SẺ XẾP LỚP + AVATAR ĐẦU BẾP ──
  Widget _buildCommunityStage(
    BuildContext context,
    double w,
    double h,
    double floatA,
    double floatB,
  ) {
    final c = context.scColors;
    final t = context.scText;
    final cardW = math.min(w * 0.62, 236.0);
    final cardH = (h * 0.72).clamp(96.0, 208.0);
    final pSlow = parallaxDelta * w * 0.14;
    final pFast = parallaxDelta * w * 0.30;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Card phía sau nghiêng nhẹ (Bún chả)
        Transform.translate(
          offset: Offset(-pSlow - 28, -6 + floatB * 0.5),
          child: Transform.rotate(
            angle: -0.09,
            child: Container(
              width: cardW * 0.86,
              height: cardH * 0.86,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: Colors.white.withValues(alpha: c.isDark ? 0.22 : 0.72),
                  width: 1.5,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: _assetPhoto(
                  'assets/images/recipes/bun_cha.jpg',
                  w: cardW * 0.86,
                  h: cardH * 0.86,
                ),
              ),
            ),
          ),
        ),

        // Card chia sẻ chính phía trước (Bánh xèo + Đầu bếp Minh Anh)
        Transform.translate(
          offset: Offset(-pSlow + 16, floatA * 0.4),
          child: SizedBox(
            width: cardW,
            child: LiquidGlassBox(
              level: LiquidGlassLevel.floating,
              borderRadius: BorderRadius.circular(24),
              padding: const EdgeInsets.all(10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipOval(
                        child: _assetPhoto(
                          'assets/images/avatars/chef_minh_anh.jpg',
                          w: 30,
                          h: 30,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nguyễn Minh Anh',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.caption.copyWith(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              'Đầu bếp món Việt',
                              style: t.caption.copyWith(
                                color: c.textSecondary,
                                fontSize: 9.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SmartCookSvgIcon('heart-filled', size: 15, color: c.error),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: _assetPhoto(
                      'assets/images/recipes/banh_xeo.jpg',
                      w: cardW - 20,
                      h: (cardH * 0.52).clamp(52.0, 118.0),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Bánh xèo miền Tây giòn rụm tự làm tại nhà',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Huy hiệu đầu bếp kết nối ở góc dưới-trái
        Positioned(
          left: math.max(8.0, w * 0.04),
          bottom: math.max(6.0, h * 0.05),
          child: Transform.translate(
            offset: Offset(-pFast, -floatB * 0.8),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: math.max(140, w - 24)),
              child: LiquidGlassBox(
                level: LiquidGlassLevel.floating,
                borderRadius: BorderRadius.circular(999),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipOval(
                      child: _assetPhoto(
                        'assets/images/avatars/chef_hoang_nam.jpg',
                        w: 24,
                        h: 24,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Hoàng Nam & 120+ đầu bếp',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 10.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _assetPhoto(String assetPath, {required double w, required double h}) {
    final cw = (w * 2).round().clamp(120, 960);
    final ch = (h * 2).round().clamp(120, 960);
    return Image.asset(
      assetPath,
      width: w,
      height: h,
      cacheWidth: cw,
      cacheHeight: ch,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (context, _, __) {
        final c = context.scColors;
        return Container(
          width: w,
          height: h,
          color: c.primarySoft,
          child: Center(
            child: SmartCookSvgIcon('recipe', size: 24, color: c.primary),
          ),
        );
      },
    );
  }
}

class _FloatingDishThumbCard extends StatelessWidget {
  const _FloatingDishThumbCard({
    required this.assetPath,
    required this.label,
    required this.size,
  });

  final String assetPath;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return LiquidGlassBox(
      level: LiquidGlassLevel.floating,
      borderRadius: BorderRadius.circular(18),
      padding: const EdgeInsets.all(4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Image.asset(
              assetPath,
              width: size,
              height: size * 0.72,
              cacheWidth: (size * 2).round().clamp(80, 480),
              cacheHeight: (size * 1.44).round().clamp(60, 360),
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: t.caption.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 9.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingIngredientBubble extends StatelessWidget {
  const _FloatingIngredientBubble({
    required this.assetPath,
    required this.size,
  });

  final String assetPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassBox(
      level: LiquidGlassLevel.floating,
      borderRadius: BorderRadius.circular(999),
      padding: const EdgeInsets.all(3.5),
      child: ClipOval(
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          cacheWidth: (size * 2).round().clamp(64, 320),
          cacheHeight: (size * 2).round().clamp(64, 320),
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}

class _FridgeDetectTag extends StatelessWidget {
  const _FridgeDetectTag({
    required this.assetPath,
    required this.name,
    required this.status,
  });

  final String assetPath;
  final String name;
  final String status;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 184),
      child: LiquidGlassBox(
        level: LiquidGlassLevel.floating,
        borderRadius: BorderRadius.circular(16),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipOval(
              child: Image.asset(
                assetPath,
                width: 26,
                height: 26,
                cacheWidth: 72,
                cacheHeight: 72,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 10.5,
                    ),
                  ),
                  Text(
                    status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(
                      color: c.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 9.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroBarRow extends StatelessWidget {
  const _MacroBarRow({
    required this.label,
    required this.ratio,
    required this.color,
  });

  final String label;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Row(
      children: [
        SizedBox(
          width: 44,
          child: Text(
            label,
            style: t.caption.copyWith(
              color: c.textSecondary,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: c.divider.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: ratio.clamp(0.1, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ScannerBracketPainter extends CustomPainter {
  const _ScannerBracketPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 8.0;
    const len = 18.0;
    const r = 12.0;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(pad, pad + len)
        ..lineTo(pad, pad + r)
        ..quadraticBezierTo(pad, pad, pad + r, pad)
        ..lineTo(pad + len, pad),
      p,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - pad - len, pad)
        ..lineTo(size.width - pad - r, pad)
        ..quadraticBezierTo(size.width - pad, pad, size.width - pad, pad + r)
        ..lineTo(size.width - pad, pad + len),
      p,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(pad, size.height - pad - len)
        ..lineTo(pad, size.height - pad - r)
        ..quadraticBezierTo(pad, size.height - pad, pad + r, size.height - pad)
        ..lineTo(pad + len, size.height - pad),
      p,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - pad - len, size.height - pad)
        ..lineTo(size.width - pad - r, size.height - pad)
        ..quadraticBezierTo(
          size.width - pad,
          size.height - pad,
          size.width - pad,
          size.height - pad - r,
        )
        ..lineTo(size.width - pad, size.height - pad - len),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerBracketPainter old) => old.color != color;
}

class _MiniBmiArcPainter extends CustomPainter {
  const _MiniBmiArcPainter({
    required this.primary,
    required this.accent,
    required this.track,
    required this.pulse,
  });

  final Color primary;
  final Color accent;
  final Color track;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final strokeRect = rect.deflate(4);
    const startAngle = math.pi * 0.78;
    const sweepTotal = math.pi * 1.44;
    canvas.drawArc(
      strokeRect,
      startAngle,
      sweepTotal,
      false,
      Paint()
        ..color = track.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      strokeRect,
      startAngle,
      sweepTotal * (0.64 + 0.04 * (pulse - 0.5)),
      false,
      Paint()
        ..shader = SweepGradient(
          colors: [primary, accent, primary],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniBmiArcPainter old) =>
      old.primary != primary ||
      old.accent != accent ||
      old.track != track ||
      (old.pulse - pulse).abs() > 0.01;
}
