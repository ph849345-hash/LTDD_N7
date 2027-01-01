import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/main.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/auth_screen.dart';
import 'package:smartcook/screens/onboarding_screen.dart';
import 'package:smartcook/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Process Restart Onboarding Persistence & Fruit Taxonomy', () {
    testWidgets('completeOnboarding persists across cold AppState/SmartCookApp restarts',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final firstState = AppState();
      await firstState.loadPreferences();
      expect(firstState.hasSeenOnboarding, isFalse);

      firstState.completeOnboarding();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      firstState.dispose();

      // Khởi tạo app lần sau (mô phỏng Android kill tiến trình sau khi mở camera)
      final restoredState = AppState();
      await restoredState.loadPreferences();
      expect(restoredState.preferencesLoaded, isTrue);
      expect(restoredState.hasSeenOnboarding, isTrue);
      restoredState.dispose();

      await tester.pumpWidget(const SmartCookApp());
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(AuthScreen), findsOneWidget);
    });

    test('Saved server/session auto-prevents returning to Onboarding on restart', () async {
      SharedPreferences.setMockInitialValues({
        'smartcook_server_url_v1': 'https://demo.ngrok-free.dev',
        'smartcook_auth_session_v1':
            '{"token":"jwt-test","userId":"u1","displayName":"Phúc","email":"p@test.vn"}',
      });

      final restored = AppState();
      addTearDown(restored.dispose);
      await restored.loadPreferences();

      expect(restored.preferencesLoaded, isTrue);
      expect(restored.hasSeenOnboarding, isTrue);
      expect(restored.isLoggedIn, isTrue);
    });

    testWidgets('Persisted onboarding flag skips OnboardingScreen on SmartCookApp restart',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        'smartcook_has_seen_onboarding_v1': true,
      });

      await tester.pumpWidget(const SmartCookApp());
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(AuthScreen), findsOneWidget);
    });

    test('SmartCookAssetResolver maps avocado and tropical VN fruits without butter/generic errors',
        () {
      expect(
        SmartCookAssetResolver.ingredientImage('Bơ', null, category: 'Trái cây'),
        'assets/images/ingredients/bo_sap.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Bơ lạt', null, category: 'Sữa & Đồ uống'),
        'assets/images/ingredients/bo_lat.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Chôm chôm', null, category: 'Trái cây'),
        'svg-ingredient:fruit',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Măng cụt', null, category: 'Trái cây'),
        'svg-ingredient:fruit',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Chanh dây', null, category: 'Trái cây'),
        'svg-ingredient:fruit',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Việt quất', null, category: 'Trái cây'),
        'assets/images/ingredients/viet_quat.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Tắc', null, category: 'Trái cây'),
        'svg-ingredient:orange',
      );
    });
  });
}
