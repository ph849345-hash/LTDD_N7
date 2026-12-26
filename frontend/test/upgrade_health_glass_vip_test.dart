import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/core/dietary_matcher.dart';
import 'package:smartcook/models/nutrition_models.dart';
import 'package:smartcook/screens/health_profile_screen.dart';
import 'package:smartcook/services/nutrition_api.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/decorative_scaffold.dart';
import 'package:smartcook/widgets/health_dashboard_widgets.dart';
import 'package:smartcook/widgets/liquid_glass.dart';
import 'package:smartcook/widgets/smartcook_food_image.dart';
import 'package:smartcook/widgets/theme_artwork.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NutritionApi.resetDemoCache();
  });

  group('All 27 VIP Themes & Mirror-Glass Optics Verification', () {
    test('Preserves exact count of 27 VIP themes with unique luminous specs across Light and Dark', () {
      final vips = SmartCookSeason.values.where((s) => s.isVipTier).toList();
      expect(vips.length, 27);

      final lightPrimaries = <Color>{};
      for (final season in vips) {
        final light = SmartCookColors.forSeason(season, Brightness.light);
        final dark = SmartCookColors.forSeason(season, Brightness.dark);

        expect(light.isVip, isTrue, reason: '${season.name} light missing isVip');
        expect(dark.isVip, isTrue, reason: '${season.name} dark missing isVip');

        // Nền thẻ Light VIP có sắc thái tinh tế, không phải màu trắng phẳng chung (#FFFFFF)
        expect(light.surface.toARGB32(), isNot(equals(Colors.white.toARGB32())),
            reason: '${season.name} should have tinted boutique light surface');

        // Chữ chính trên nền Light & Dark luôn đủ độ tương phản dễ đọc
        expect(light.textPrimary.computeLuminance(), lessThan(0.25),
            reason: '${season.name} light textPrimary contrast check');
        expect(dark.textPrimary.computeLuminance(), greaterThan(0.60),
            reason: '${season.name} dark textPrimary contrast check');

        // Liquid Glass spec vẫn giữ trong suốt pha lê Light & Obsidian Dark + reflection quang học
        final lSpec = light.glassSpec(LiquidGlassLevel.standard);
        final dSpec = dark.glassSpec(LiquidGlassLevel.standard);
        expect(lSpec.glassOpacity, lessThanOrEqualTo(0.45));
        expect(dSpec.glassOpacity, lessThanOrEqualTo(0.45));
        expect(lSpec.reflectionIntensity, greaterThan(0.40));
        expect(dSpec.reflectionIntensity, greaterThan(0.35));
        expect(lSpec.baseTint.computeLuminance(), greaterThan(0.75));
        expect(dSpec.baseTint.computeLuminance(), lessThan(0.18));

        lightPrimaries.add(light.primary);
      }
      // Không trùng màu chủ đạo đơn điệu
      expect(lightPrimaries.length, greaterThanOrEqualTo(24));
    });

    testWidgets('Renders all 27 VIP ThemeArtwork cards across Light and Dark cleanly',
        (tester) async {
      final vips = SmartCookSeason.values.where((s) => s.isVipTier).toList();
      for (final season in vips) {
        final c = SmartCookColors.forSeason(season, Brightness.dark);
        await tester.pumpWidget(
          SmartCookGlassScope(
            data: const SmartCookGlassData(enabled: true),
            child: MaterialApp(
              theme: AppTheme.build(season, Brightness.dark, glassEnabled: true),
              home: DecorativeScaffold(
                showDecoration: true,
                body: SizedBox(
                  height: 160,
                  child: SmartCookThemeArtwork(
                    season: season,
                    palette: c,
                    enableMotion: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 20));
        expect(find.byType(SmartCookThemeArtwork), findsOneWidget);
      }
    });

    testWidgets('LiquidGlassBox mirror optics render with glass on and remove blurs when off',
        (tester) async {
      Widget buildSample(bool glassOn) {
        return SmartCookGlassScope(
          data: SmartCookGlassData(enabled: glassOn),
          child: MaterialApp(
            theme: AppTheme.build(
              SmartCookSeason.bpDiamondStage,
              Brightness.light,
              glassEnabled: glassOn,
            ),
            home: const Scaffold(
              body: LiquidGlassBox(
                level: LiquidGlassLevel.standard,
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Kính lỏng gương'),
                ),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildSample(true));
      expect(find.byType(BackdropFilter), findsOneWidget);
      await tester.pumpWidget(buildSample(false));
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('Health Dashboard, Pregnancy Guard, Period Filter & Cross-App Sync', () {
    test('Detects goal/diet conflicts and pregnancy BMI caveat accurately', () {
      final pregBmi = BmiEvaluation.compute(
        weightKg: 62.0,
        heightCm: 160.0,
        age: 28,
        pregnantOrMedicalCondition: true,
      );
      expect(pregBmi.bmi, 24.2);
      expect(pregBmi.adultClassificationApplicable, isFalse);
      expect(pregBmi.categoryCode, 'special_condition');

      final conflict = detectGoalAndDietConflict(
        weightGoal: 'giam_can',
        dietModes: const ['can_bang'],
        weightKg: 52.0,
        targetWeightKg: 60.0,
        age: 24,
        pregnantOrMedical: false,
      );
      expect(conflict, isNotNull);
    });

    testWidgets('HealthProfileScreen syncs allergies into AppState filtering & logs activity',
        (tester) async {
      final state = AppState();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(SmartCookSeason.classic, Brightness.light),
          home: HealthProfileScreen(state: state),
        ),
      );
      await tester.pump();
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Điền thông tin cơ thể -> BMI preview xuất hiện tức thì
      await tester.enterText(
        find.widgetWithText(TextField, 'VD: 22'),
        '25',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'VD: 165'),
        '165',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'VD: 56.5'),
        '56.0',
      );
      await tester.pump();
      expect(find.byType(BmiHeroDashboardCard), findsOneWidget);

      // Ghi nhận 1 hoạt động tập luyện thủ công (scrollUntilVisible + ensureVisible vì nằm trong ListView)
      final mainScrollable = find.byType(Scrollable).first;
      final logActivityBtn = find.text('+ Ghi hoạt động');
      await tester.scrollUntilVisible(
        logActivityBtn,
        300,
        scrollable: mainScrollable,
      );
      await tester.ensureVisible(logActivityBtn);
      await tester.pump();
      await tester.tap(logActivityBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final runningChip = find.text('Chạy bộ').last;
      await tester.ensureVisible(runningChip);
      await tester.tap(runningChip);
      final saveActivityBtn = find.text('Lưu hoạt động');
      await tester.ensureVisible(saveActivityBtn);
      await tester.tap(saveActivityBtn);
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Chạy bộ • 30 phút'), findsOneWidget);

      // Chọn dị ứng Tôm & lưu hồ sơ -> đồng bộ sang AppState lọc công thức
      final shrimpChip = find.widgetWithText(FilterChip, 'Tôm');
      await tester.scrollUntilVisible(
        shrimpChip,
        300,
        scrollable: mainScrollable,
      );
      await tester.ensureVisible(shrimpChip);
      await tester.pump();
      await tester.tap(shrimpChip);
      await tester.pump();

      final saveBtn = find.text('Lưu hồ sơ & Xem kết quả BMI');
      await tester.scrollUntilVisible(
        saveBtn,
        300,
        scrollable: mainScrollable,
      );
      await tester.ensureVisible(saveBtn);
      await tester.pump();
      await tester.tap(saveBtn);
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(state.healthProfile, isNotNull);
      expect(state.allFamilyAllergies, contains('Tôm'));
      final unsafeShrimp = state.recipes.firstWhere(
        (r) => !DietaryMatcher.matchesFamilyProfile(
          r,
          requiredAudiences: state.allFamilySpecialAudiences,
          requiredDiets: state.allFamilyDiets,
          excludedTerms: state.allFamilyExcludedIngredients,
        ),
        orElse: () => state.recipes.first,
      );
      if (state.recipeAllergyConflicts(unsafeShrimp).isNotEmpty) {
        expect(state.recipeFitsFamily(unsafeShrimp), isFalse);
      }
    });

    test('Tiered Liquid Glass keeps cards translucent while modals & notifications block text bleed-through', () {
      for (final season in SmartCookSeason.values) {
        for (final brightness in [Brightness.light, Brightness.dark]) {
          final colors = SmartCookColors.forSeason(season, brightness);
          final cardSpec = colors.glassSpec(LiquidGlassLevel.standard);
          final modalSpec = colors.glassSpec(LiquidGlassLevel.modal);
          final notifSpec = colors.glassSpec(LiquidGlassLevel.notification);

          expect(cardSpec.glassOpacity, lessThanOrEqualTo(0.45));
          expect(modalSpec.glassOpacity, greaterThanOrEqualTo(0.85));
          expect(notifSpec.glassOpacity, greaterThanOrEqualTo(0.85));
          expect(modalSpec.blurIntensity, greaterThanOrEqualTo(30.0));
          // Modal & Notification reflection stays calmer than glossy cards to prevent text glare
          expect(modalSpec.reflectionIntensity, lessThan(cardSpec.reflectionIntensity));
          expect(notifSpec.reflectionIntensity, lessThan(cardSpec.reflectionIntensity));
        }
      }
    });

    test('PersonalizedMealSuggestion resolves /api media URLs against baseUrl', () {
      final parsed = PersonalizedMealSuggestion.fromJson(
        {
          'recipeId': 'r-1',
          'mealType': 'sang',
          'mealLabel': 'Bữa sáng',
          'dishName': 'Cháo thịt bằm cà rốt',
          'category': 'Bữa sáng',
          'minutes': 30,
          'imageUrl': '/api/recipes/images/thumb-dish-chao.jpg',
          'verificationStatus': 'VERIFIED',
          'hasVerifiedImage': true,
          'reason': 'Giảm cân',
        },
        baseUrl: 'http://192.168.1.50:8081/',
      );
      expect(
        parsed.imageUrl,
        equals('http://192.168.1.50:8081/api/recipes/images/thumb-dish-chao.jpg'),
      );
    });

    testWidgets('PersonalizedSmartCookMenuCard collapses to 2 items with Xem thêm/Thu gọn and never shows Lỗi ảnh',
        (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const sampleMenu = [
        PersonalizedMealSuggestion(
          recipeId: 'm1',
          mealType: 'sang',
          mealLabel: 'Bữa sáng',
          dishName: 'Cháo thịt bằm cà rốt',
          category: 'Bữa sáng',
          minutes: 30,
          imageUrl: null,
          verificationStatus: 'PENDING',
          hasVerifiedImage: false,
          estimatedCalories: 270,
          ingredientsPreview: ['Gừng tươi', 'Cà rốt', 'Thịt bằm'],
          reason: 'Giảm cân',
        ),
        PersonalizedMealSuggestion(
          recipeId: 'm2',
          mealType: 'trua',
          mealLabel: 'Bữa trưa',
          dishName: 'Canh cần ô cá thác lác',
          category: 'Bữa trưa',
          minutes: 20,
          imageUrl: 'assets/images/recipes/real_canh_can_o_ca.jpg',
          verificationStatus: 'VERIFIED',
          hasVerifiedImage: true,
          estimatedCalories: 111,
          ingredientsPreview: ['Chả cá thác lác', 'Rau cần ô'],
          reason: 'Giảm cân',
        ),
        PersonalizedMealSuggestion(
          recipeId: 'm3',
          mealType: 'toi',
          mealLabel: 'Bữa tối',
          dishName: 'Đậu trắng hầm cà chua xúc xích',
          category: 'Bữa tối',
          minutes: 35,
          imageUrl: '/api/recipes/images/unresolved-should-not-say-loi-anh.jpg',
          verificationStatus: 'VERIFIED',
          hasVerifiedImage: true,
          estimatedCalories: 289,
          ingredientsPreview: ['Đậu trắng', 'Cà chua'],
          reason: 'Giảm cân',
        ),
        PersonalizedMealSuggestion(
          recipeId: 'm4',
          mealType: 'phu',
          mealLabel: 'Bữa phụ',
          dishName: 'Bánh bắp kẹp thịt xé đậu đen',
          category: 'Bữa phụ',
          minutes: 30,
          imageUrl: null,
          verificationStatus: 'PENDING',
          hasVerifiedImage: false,
          estimatedCalories: 336,
          ingredientsPreview: ['Ức gà', 'Đậu đen'],
          reason: 'Giảm cân',
        ),
      ];

      await tester.pumpWidget(
        SmartCookGlassScope(
          data: const SmartCookGlassData(enabled: true),
          child: SmartCookMotionScope(
            data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
            child: MaterialApp(
              theme: AppTheme.build(SmartCookSeason.vipJapanSakura, Brightness.light),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: PersonalizedSmartCookMenuCard(
                    dailyMenu: sampleMenu,
                    safetyRestrictionActive: false,
                    onOpenRecipe: (_) {},
                    onAddToWeeklyPlan: (_) {},
                    onOpenDetailedReport: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Ban đầu chỉ hiển thị 2 món + nút Xem thêm 2 món, tuyệt đối không xuất hiện chuỗi "Lỗi ảnh"
      expect(find.text('Cháo thịt bằm cà rốt'), findsOneWidget);
      expect(find.text('Canh cần ô cá thác lác'), findsOneWidget);
      expect(find.text('Đậu trắng hầm cà chua xúc xích'), findsNothing);
      expect(find.text('Bánh bắp kẹp thịt xé đậu đen'), findsNothing);
      expect(find.text('Xem thêm 2 món'), findsOneWidget);
      expect(find.text('Lỗi ảnh'), findsNothing);

      // Mở rộng xem toàn bộ các bữa
      await tester.ensureVisible(find.text('Xem thêm 2 món'));
      await tester.tap(find.text('Xem thêm 2 món'));
      await tester.pump();
      expect(find.text('Đậu trắng hầm cà chua xúc xích'), findsOneWidget);
      expect(find.text('Bánh bắp kẹp thịt xé đậu đen'), findsOneWidget);
      expect(find.text('Thu gọn'), findsOneWidget);
      expect(find.text('Lỗi ảnh'), findsNothing);

      // Thu gọn lại như mặc định
      await tester.ensureVisible(find.text('Thu gọn'));
      await tester.tap(find.text('Thu gọn'));
      await tester.pump();
      expect(find.text('Đậu trắng hầm cà chua xúc xích'), findsNothing);
      expect(find.text('Xem thêm 2 món'), findsOneWidget);
    });

    testWidgets('Health Report Modal renders cleanly in Light VIP & Dark VIP without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const report = HealthReportData(
        configured: true,
        period: '3m',
        periodLabel: '3 tháng',
        bmi: BmiEvaluation(
          bmi: 26.1,
          categoryCode: 'overweight',
          categoryLabel: 'Thừa cân',
          guidance: 'Duy trì thâm hụt nhẹ',
          standardName: 'WHO',
          isAdult: true,
          adultClassificationApplicable: true,
          medicalDisclaimer: BmiEvaluation.defaultDisclaimer,
        ),
        goalProgress: WeightGoalProgress(
          weightGoal: 'giam_can',
          weightGoalLabel: 'Giảm cân',
          startWeightKg: 80.0,
          currentWeightKg: 80.0,
          targetWeightKg: 70.0,
          remainingDeltaKg: -10.0,
          progressPercent: 0,
          targetReached: false,
          guidance: 'Giảm chậm và bền vững',
        ),
        bmrKcal: 1789,
        tdeeKcal: 2460,
        recommendedDailyCalories: 2160,
        recommendedProteinG: 97,
        recommendedCarbG: 297,
        recommendedFatG: 65,
      );

      for (final combo in [
        (SmartCookSeason.vipJapanSakura, Brightness.light),
        (SmartCookSeason.bts, Brightness.dark),
      ]) {
        await tester.pumpWidget(
          SmartCookGlassScope(
            data: const SmartCookGlassData(enabled: true),
            child: MaterialApp(
              theme: AppTheme.build(combo.$1, combo.$2, glassEnabled: true),
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showDetailedHealthReportSheet(
                          context: ctx,
                          report: report,
                          onLoadPeriod: (_) async => report,
                        );
                      },
                      child: const Text('Mở báo cáo'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Mở báo cáo'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Báo cáo phân tích sức khỏe'), findsOneWidget);
        expect(find.text('Đóng báo cáo'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Đóng báo cáo'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      }
    });

    testWidgets('SmartCookFoodImage fallback renders category placeholder cleanly without Lỗi ảnh',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SmartCookFoodImage(
              imagePath: '',
              title: 'Cháo thịt bằm cà rốt',
              width: 76,
              height: 76,
              compact: true,
              fallbackIcon: 'recipe',
            ),
          ),
        ),
      );
      expect(find.text('Lỗi ảnh'), findsNothing);
      expect(find.text('Chưa có ảnh'), findsOneWidget);
    });
  });
}
