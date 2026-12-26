import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/screens/learning_hub_screen.dart';
import 'package:smartcook/screens/settings_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/common.dart';
import 'package:smartcook/widgets/liquid_glass.dart';

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _wrapGlassApp({
  required SmartCookSeason season,
  required Brightness brightness,
  required bool glassEnabled,
  required Widget child,
}) {
  return SmartCookGlassScope(
    data: SmartCookGlassData(enabled: glassEnabled),
    child: SmartCookMotionScope(
      data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
      child: MaterialApp(
        theme: AppTheme.build(season, Brightness.light, glassEnabled: glassEnabled),
        darkTheme: AppTheme.build(season, Brightness.dark, glassEnabled: glassEnabled),
        themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
        home: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Apple Liquid Glass Unified System Matrix', () {
    test('Light & Dark Glass specs keep crystal translucency (no chalky fog) across all core themes', () {
      const seasons = [
        SmartCookSeason.classic,
        SmartCookSeason.countryItaly,
        SmartCookSeason.bts,
        SmartCookSeason.blackpink,
        SmartCookSeason.vipGoldenHarvest,
      ];

      final lightBaseColors = <Color>{};
      final darkBaseColors = <Color>{};

      for (final season in seasons) {
        final light = SmartCookColors.forSeason(season, Brightness.light);
        final dark = SmartCookColors.forSeason(season, Brightness.dark);

        final lStd = light.glassSpec(LiquidGlassLevel.standard);
        final lNested = light.glassSpec(LiquidGlassLevel.standard, nested: true);
        final dStd = dark.glassSpec(LiquidGlassLevel.standard);
        final dNested = dark.glassSpec(LiquidGlassLevel.standard, nested: true);

        // Crystal translucency (avoids >=0.80 opaque white fog)
        expect(lStd.glassOpacity, lessThanOrEqualTo(0.60));
        expect(lNested.glassOpacity, lessThan(lStd.glassOpacity));
        expect(dStd.glassOpacity, lessThanOrEqualTo(0.65));
        expect(dNested.glassOpacity, lessThan(dStd.glassOpacity));

        // Dark mode obsidian stays dark charcoal, distinct from light mode
        expect(dStd.baseTint.computeLuminance(), lessThan(0.18));
        expect(lStd.baseTint.computeLuminance(), greaterThan(0.75));

        lightBaseColors.add(lStd.baseTint);
        darkBaseColors.add(dStd.baseTint);
      }

      // Every theme imparts its own distinct ambient glass tint
      expect(lightBaseColors.length, equals(seasons.length));
      expect(darkBaseColors.length, equals(seasons.length));
    });

    testWidgets('LiquidGlassBox tracks nested depth and suppresses double BackdropFilter', (tester) async {
      _setPhoneViewport(tester);
      int outerDepth = -1;
      int innerDepth = -1;

      await tester.pumpWidget(
        _wrapGlassApp(
          season: SmartCookSeason.classic,
          brightness: Brightness.light,
          glassEnabled: true,
          child: LiquidGlassBox(
            level: LiquidGlassLevel.premium,
            child: Builder(
              builder: (outerCtx) {
                outerDepth = outerCtx.scGlassDepth;
                return SmartCookCard(
                  child: Builder(
                    builder: (innerCtx) {
                      innerDepth = innerCtx.scGlassDepth;
                      return const Text('Inner content');
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      expect(outerDepth, equals(1));
      expect(innerDepth, equals(2));
      // Only 1 BackdropFilter exists on screen despite nested SmartCookCard inside LiquidGlassBox
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('Global toggle off removes BackdropFilter blur across cards, dialogs and bottom sheets', (tester) async {
      _setPhoneViewport(tester);

      await tester.pumpWidget(
        _wrapGlassApp(
          season: SmartCookSeason.bts,
          brightness: Brightness.dark,
          glassEnabled: false,
          child: Builder(
            builder: (ctx) => Column(
              children: [
                const SmartCookCard(child: Text('Material Flat Card')),
                ElevatedButton(
                  onPressed: () {
                    SmartCookDialog.show<void>(
                      context: ctx,
                      title: 'Hộp thoại thử nghiệm',
                      content: const Text('Nội dung Material'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
                      ],
                    );
                  },
                  child: const Text('Open Dialog'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Material Flat Card'), findsOneWidget);

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('Settings toggle updates global state and persists via SharedPreferences', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState();
      await state.loadPreferences();
      addTearDown(state.dispose);

      expect(state.liquidGlassEnabled, isTrue);

      await tester.pumpWidget(
        SmartCookGlassScope(
          data: SmartCookGlassData(enabled: state.liquidGlassEnabled),
          child: SmartCookMotionScope(
            data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
            child: MaterialApp(
              theme: AppTheme.build(SmartCookSeason.classic, Brightness.light),
              home: SettingsScreen(state: state),
            ),
          ),
        ),
      );
      await tester.pump();

      final toggleTitle = find.text('Hiệu ứng Liquid Glass');
      await tester.scrollUntilVisible(toggleTitle, 320, scrollable: find.byType(Scrollable).first);
      await tester.pump();

      expect(toggleTitle, findsOneWidget);
      expect(
        find.text('Trải nghiệm giao diện kính lỏng với hiệu ứng trong suốt, chiều sâu và phản chiếu ánh sáng hiện đại.'),
        findsOneWidget,
      );

      final switchFinder = find.descendant(
        of: find.ancestor(of: toggleTitle, matching: find.byType(Row)).first,
        matching: find.byType(Switch),
      );
      await tester.tap(switchFinder.first);
      await tester.pumpAndSettle();

      expect(state.liquidGlassEnabled, isFalse);

      // Reopen AppState from SharedPreferences -> toggle stays disabled
      final reopened = AppState();
      await reopened.loadPreferences();
      addTearDown(reopened.dispose);
      expect(reopened.liquidGlassEnabled, isFalse);
    });
  });

  group('Learning Hub Uniform Lesson Images & Fallback Verification', () {
    testWidgets('Plant-based topic shows verified 64x64 thumbnails and exact 64x64 unverified placeholder', (tester) async {
      _setPhoneViewport(tester);
      final client = MockClient((req) async {
        if (req.url.path == '/api/learning/overview') {
          return http.Response(
            jsonEncode({
              'progression': {
                'exp': 40,
                'level': 1,
                'expIntoLevel': 40,
                'expForNextLevel': 100,
                'expRemainingToNextLevel': 60,
                'streakDays': 1,
                'quizBestScore': 0,
                'completedLessonsCount': 0,
                'completedRecipesCount': 0,
                'savedFavoritesCount': 0,
                'checkedInToday': true,
              },
              'topics': [
                {
                  'id': 'top-plant',
                  'code': 'plant_based',
                  'title': 'Món chay thanh đạm & Rau củ',
                  'description': 'Khám phá đạm thực vật và nước dùng thanh ngọt.',
                  'accessType': 'free',
                  'unlocked': true,
                  'progressLabel': '0/3',
                  'lessons': [
                    {
                      'id': 'l-dashi',
                      'title': 'Nước dùng rau củ (Dashi chay) ngọt thanh',
                      'summary': 'Ninh củ cải trắng, cà rốt, nấm hương.',
                      'rewardExp': 40,
                      'durationMinutes': 12,
                      'completed': false,
                      'imageUrl': 'assets/images/recipes/real_canh_can_o_chay.jpg',
                      'thumbnailUrl': 'assets/images/recipes/real_canh_can_o_chay.jpg',
                      'imageType': 'VERIFIED_ASSET',
                      'verificationStatus': 'VERIFIED',
                    },
                    {
                      'id': 'l-tofu',
                      'title': 'Chế biến đậu hũ giòn ngoài mềm trong',
                      'summary': 'Thấm khô nước trước khi chiên.',
                      'rewardExp': 35,
                      'durationMinutes': 10,
                      'completed': false,
                      'linkedRecipeId': 'rec-tofu',
                      'linkedRecipeName': 'Đậu hũ sốt cà chua',
                      'linkedRecipeImageUrl': 'assets/images/recipes/dau_phu_sot_ca.jpg',
                      'linkedRecipeThumbnailUrl': 'assets/images/recipes/dau_phu_sot_ca.jpg',
                      'linkedRecipeImageType': 'VERIFIED_ASSET',
                      'linkedRecipeVerificationStatus': 'VERIFIED',
                    },
                    {
                      'id': 'l-mushroom',
                      'title': 'Xào nấm săn ngọt không ra nước',
                      'summary': 'Làm nóng chảo trước khi cho nấm.',
                      'rewardExp': 40,
                      'durationMinutes': 9,
                      'completed': false,
                      'imageUrl': null,
                      'verificationStatus': 'PENDING',
                    },
                  ],
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(jsonEncode({}), 200);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: client)..accessToken = 'jwt';
      final state = AppState(apiService: api)..isLoggedIn = true;
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapGlassApp(
          season: SmartCookSeason.classic,
          brightness: Brightness.light,
          glassEnabled: true,
          child: LearningHubScreen(state: state),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Nước dùng rau củ (Dashi chay) ngọt thanh'), findsOneWidget);
      expect(find.text('Chế biến đậu hũ giòn ngoài mềm trong'), findsOneWidget);
      expect(find.text('Xào nấm săn ngọt không ra nước'), findsOneWidget);

      // Two verified photos render via SmartCookFoodImage with identical 64x64 bounds
      final imgs = find.byType(SmartCookFoodImage);
      expect(imgs, findsNWidgets(2));
      for (int i = 0; i < 2; i++) {
        final sz = tester.getSize(imgs.at(i));
        expect(sz, equals(const Size(64, 64)));
      }

      // Unverified PENDING lesson renders explicit "Chưa có ảnh" placeholder slot with exact 64x64 geometry
      final pendingPlaceholder = find.text('Chưa có ảnh');
      expect(pendingPlaceholder, findsOneWidget);
      final placeholderBox = tester.getSize(
        find.ancestor(of: pendingPlaceholder, matching: find.byType(Container)).first,
      );
      expect(placeholderBox, equals(const Size(64, 64)));
    });
  });
}
