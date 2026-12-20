import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/models/nutrition_models.dart';
import 'package:smartcook/screens/health_profile_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/services/nutrition_api.dart';
import 'package:smartcook/state/app_state.dart';

Widget _wrapPhone(Widget child) {
  return SmartCookMotionScope(
    data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
    child: MaterialApp(
      theme: AppTheme.light,
      home: child,
    ),
  );
}

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NutritionApi.resetDemoCache();
  });

  group('Stage 1 - BMI & Health Profile logic', () {
    test('BmiEvaluation.compute evaluates WHO adult boundaries accurately', () {
      final under = BmiEvaluation.compute(weightKg: 50, heightCm: 170, age: 24);
      expect(under.bmi, 17.3);
      expect(under.adultClassificationApplicable, isTrue);
      expect(under.categoryCode, 'underweight');

      final normal = BmiEvaluation.compute(weightKg: 62, heightCm: 170, age: 24);
      expect(normal.bmi, 21.5);
      expect(normal.categoryCode, 'normal');
      expect(normal.minHealthyWeightKg, isNotNull);
      expect(normal.maxHealthyWeightKg, isNotNull);

      final over = BmiEvaluation.compute(weightKg: 78, heightCm: 170, age: 30);
      expect(over.bmi, 27.0);
      expect(over.categoryCode, 'overweight');

      final obese = BmiEvaluation.compute(weightKg: 92, heightCm: 170, age: 35);
      expect(obese.bmi, 31.8);
      expect(obese.categoryCode, 'obese');
    });

    test('BmiEvaluation.compute does not apply adult classification for children under 18', () {
      final child = BmiEvaluation.compute(weightKg: 42, heightCm: 150, age: 12);
      expect(child.bmi, 18.7);
      expect(child.isAdult, isFalse);
      expect(child.adultClassificationApplicable, isFalse);
      expect(child.categoryCode, 'child_not_applicable');
      expect(child.minHealthyWeightKg, isNull);
      expect(child.maxHealthyWeightKg, isNull);
    });

    test('BmiEvaluation.compute rejects zero or negative height and weight', () {
      expect(() => BmiEvaluation.compute(weightKg: 60, heightCm: 0, age: 22), throwsArgumentError);
      expect(() => BmiEvaluation.compute(weightKg: -5, heightCm: 165, age: 22), throwsArgumentError);
      expect(() => BmiEvaluation.compute(weightKg: 60, heightCm: -160, age: 22), throwsArgumentError);
      expect(() => BmiEvaluation.compute(weightKg: 60, heightCm: 165, age: 0), throwsArgumentError);
    });
    test('AppTheme dark and light chipTheme provide high contrast selected and unselected text', () {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        final c = theme.extension<SmartCookColors>()!;
        final chip = theme.chipTheme;
        final labelStyle = chip.labelStyle! as WidgetStateTextStyle;
        final selectedColor = labelStyle.resolve({WidgetState.selected}).color;
        final unselectedColor = labelStyle.resolve(<WidgetState>{}).color;

        expect(selectedColor, c.buttonPrimaryFg);
        expect(unselectedColor, c.textPrimary);
        expect(chip.checkmarkColor, c.buttonPrimaryFg);
      }
    });
  });

  group('Stage 1 - HealthProfileScreen & BmiResultScreen widget tests', () {
    testWidgets('Validates invalid height/weight and saves adult profile then opens BMI & weight chart', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState(apiService: ApiService(baseUrl: ''));
      final nutritionApi = NutritionApi(state.api);

      await tester.pumpWidget(_wrapPhone(HealthProfileScreen(state: state, nutritionApi: nutritionApi)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Nhập chiều cao = 0 -> phải hiện thông báo lỗi hợp lệ
      await tester.enterText(find.widgetWithText(TextField, 'VD: 22'), '22');
      await tester.enterText(find.widgetWithText(TextField, 'VD: 165'), '0');
      await tester.enterText(find.widgetWithText(TextField, 'VD: 56.5'), '58');

      final saveBtn = find.text('Lưu hồ sơ & Xem kết quả BMI');
      await tester.scrollUntilVisible(saveBtn, 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Chiều cao phải lớn hơn 0 cm.'), findsOneWidget);

      // Sửa lại chiều cao hợp lệ 165 cm -> lưu và mở màn hình Kết quả BMI
      await tester.scrollUntilVisible(
        find.widgetWithText(TextField, 'VD: 165'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(find.widgetWithText(TextField, 'VD: 165'), '165');
      await tester.scrollUntilVisible(saveBtn, 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      // Đã sang màn hình Kết quả BMI & Cân nặng
      expect(find.text('Kết quả BMI & Cân nặng'), findsOneWidget);
      expect(find.text('21.3'), findsOneWidget);
      expect(find.text('Bình thường'), findsOneWidget);
      expect(find.byType(BmiGaugeBar), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byType(WeightHistoryChart),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byType(WeightHistoryChart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Child under 18 hides adult BMI gauge and displays pediatric guidance', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState(apiService: ApiService(baseUrl: ''));
      final nutritionApi = NutritionApi(state.api);
      final overview = await nutritionApi.saveHealthProfile(
        age: 12,
        gender: 'nam',
        heightCm: 150,
        weightKg: 42,
        activityLevel: 'van_dong_vua',
        weightGoal: 'lanh_manh',
        dietModes: const ['can_bang'],
        allergies: const [],
        dislikes: const [],
      );

      await tester.pumpWidget(
        _wrapPhone(
          BmiResultScreen(
            state: state,
            nutritionApi: nutritionApi,
            initialOverview: overview,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('18.7'), findsOneWidget);
      expect(find.text('Không áp dụng ngưỡng BMI người trưởng thành'), findsOneWidget);
      expect(find.byType(BmiGaugeBar), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
