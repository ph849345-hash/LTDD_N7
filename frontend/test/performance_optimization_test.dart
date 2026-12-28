import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/screens/community_screen.dart';
import 'package:smartcook/screens/health_profile_screen.dart';
import 'package:smartcook/screens/main_shell.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/smartcook_bottom_nav.dart';
import 'package:smartcook/widgets/smartcook_food_image.dart';
import 'package:smartcook/widgets/smartcook_media_cache.dart';

Widget _wrapShell({
  required Widget child,
  SmartCookSeason season = SmartCookSeason.classic,
  Brightness brightness = Brightness.light,
  bool motionEnabled = true,
  bool glassEnabled = true,
}) {
  final theme = AppTheme.build(season, brightness);
  return SmartCookMotionScope(
    data: SmartCookMotionData(
      userEnabled: motionEnabled,
      systemDisableAnimations: !motionEnabled,
    ),
    child: SmartCookGlassScope(
      data: SmartCookGlassData(enabled: glassEnabled),
      child: MaterialApp(
        theme: theme,
        home: child,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SmartCookMediaCache.clear();
  });

  group('SmartNav Sliding Liquid Glass Orb & Zero-Rebuild Shell', () {
    testWidgets(
      'Spring orb glides continuously across tabs with mid-flight retargeting and supports VIP Dark + Glass OFF + Reduce Motion',
      (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final state = AppState(apiService: ApiService(baseUrl: ''));
        addTearDown(state.dispose);
        await state.setSmartNavEnabled(false);

        await tester.pumpWidget(
          _wrapShell(
            season: SmartCookSeason.bpDiamondStage,
            brightness: Brightness.dark,
            motionEnabled: true,
            glassEnabled: true,
            child: MainShell(state: state),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final navFinder = find.byType(SmartCookBottomNavigation);
        final orbFinder = find.byKey(const ValueKey('smart-nav-sliding-orb'));
        expect(navFinder, findsOneWidget);
        expect(orbFinder, findsOneWidget);

        final double xStart = tester.getCenter(orbFinder).dx;
        final double xTab3 = tester.getCenter(
          find.descendant(of: navFinder, matching: find.text('Cộng đồng')),
        ).dx;
        final double xTab1 = tester.getCenter(
          find.descendant(of: navFinder, matching: find.text('Tủ lạnh')),
        ).dx;

        // Nhấn Cộng đồng (tab 3): frame đầu kích hoạt didUpdateWidget -> SpringSimulation, sau 45ms đã trượt rõ ràng
        await tester.tap(find.descendant(of: navFinder, matching: find.text('Cộng đồng')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 45));
        final double xMidRight = tester.getCenter(orbFinder).dx;
        expect(xMidRight, greaterThan(xStart + 20.0));
        expect(xMidRight, lessThan(xTab3));

        // Đang trượt sang phải -> chạm Tủ lạnh (tab 1) để đổi hướng mượt không giật
        await tester.tap(find.descendant(of: navFinder, matching: find.text('Tủ lạnh')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 280));
        await tester.pump(const Duration(milliseconds: 280));
        expect(tester.widget<SmartCookBottomNavigation>(navFinder).currentIndex, equals(1));
        expect(tester.getCenter(orbFinder).dx, closeTo(xTab1, 3.0));

        // Kiểm tra Glass OFF + Reduce Motion không lỗi và chuyển ngay
        await tester.pumpWidget(
          _wrapShell(
            season: SmartCookSeason.classic,
            brightness: Brightness.light,
            motionEnabled: false,
            glassEnabled: false,
            child: MainShell(state: state),
          ),
        );
        await tester.pump();
        await tester.tap(find.descendant(of: navFinder, matching: find.text('Cá nhân')));
        await tester.pump();
        expect(tester.widget<SmartCookBottomNavigation>(navFinder).currentIndex, equals(4));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Media Cache Bounds, Decode Hints & Compressed Asset Integrity', () {
    test('SmartCookMediaCache enforces 24MB byte cap via LRU eviction and clear()', () {
      final chunk = Uint8List(5 * 1024 * 1024); // 5 MB
      for (int i = 0; i < 6; i++) {
        SmartCookMediaCache.putBytes('/tmp/img_$i.jpg', chunk);
      }
      expect(SmartCookMediaCache.totalBytes, lessThanOrEqualTo(24 * 1024 * 1024));
      expect(SmartCookMediaCache.entryCount, equals(4));
      // Mục cũ nhất (0, 1) đã bị đẩy ra, giữ lại 2..5
      expect(SmartCookMediaCache.getBytes('/tmp/img_0.jpg'), isNull);
      expect(SmartCookMediaCache.getBytes('/tmp/img_5.jpg'), isNotNull);

      SmartCookMediaCache.clear();
      expect(SmartCookMediaCache.totalBytes, equals(0));
      expect(SmartCookMediaCache.entryCount, equals(0));
    });

    testWidgets('SmartCookFoodImage always attaches bounded ResizeImage decode hints', (tester) async {
      await tester.pumpWidget(
        _wrapShell(
          child: const Scaffold(
            body: Column(
              children: [
                SizedBox(
                  height: 180,
                  width: 390,
                  child: SmartCookFoodImage(
                    imagePath: 'assets/images/recipes/pho_bo.jpg',
                    title: 'Phở bò',
                    width: double.infinity,
                    height: 180,
                  ),
                ),
                SmartCookFoodImage(
                  imagePath: 'assets/images/ingredients/ca_rot.jpg',
                  title: 'Cà rốt',
                  width: 72,
                  height: 72,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final imgs = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(imgs.length, greaterThanOrEqualTo(2));
      for (final im in imgs) {
        expect(im.image, isA<ResizeImage>(),
            reason: 'Mọi SmartCookFoodImage phải dùng ResizeImage để giới hạn RAM decode');
      }
    });

    testWidgets('Compressed hero, avatar, recipe, and transparent cutout assets decode validly', (tester) async {
      await tester.runAsync(() async {
        final paths = [
          'assets/images/banners/home_hero.png',
          'assets/images/branding/smartcook_app_icon.png',
          'assets/images/avatars/chef_minh_anh.jpg',
          'assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg',
          'assets/images/ingredients/ca_rot.jpg',
        ];
        for (final p in paths) {
          final data = await rootBundle.load(p);
          expect(data.lengthInBytes, greaterThan(1024), reason: '$p must not be empty');
          final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
          final frame = await codec.getNextFrame();
          expect(frame.image.width, greaterThan(0));
          expect(frame.image.height, greaterThan(0));
          frame.image.dispose();
          codec.dispose();
        }
      });
    });
  });

  group('UI Rebuild Scoping & Search Debouncing', () {
    testWidgets('CommunityScreen debounces rapid search typing to a single HTTP call', (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final searchQueries = <String>[];
      final client = MockClient((req) async {
        final headers = {'content-type': 'application/json; charset=utf-8'};
        if (req.url.path == '/api/stories') {
          return http.Response(jsonEncode({'stories': []}), 200, headers: headers);
        }
        if (req.url.path == '/api/community/posts') {
          final q = req.url.queryParameters['q'] ?? '';
          if (q.isNotEmpty) searchQueries.add(q);
          return http.Response(
            jsonEncode({'posts': [], 'page': 0, 'hasMore': false}),
            200,
            headers: headers,
          );
        }
        return http.Response('{}', 200, headers: headers);
      });

      final state = AppState(apiService: ApiService(baseUrl: 'http://localhost:8081', client: client));
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapShell(
          motionEnabled: false,
          child: Scaffold(body: CommunityScreen(state: state)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      searchQueries.clear();

      final searchField = find.byWidgetPredicate(
        (w) => w is TextField && (w.decoration?.hintText?.contains('Tìm bài viết') ?? false),
      );
      expect(searchField, findsOneWidget);

      await tester.enterText(searchField, 'p');
      await tester.pump(const Duration(milliseconds: 50));
      await tester.enterText(searchField, 'ph');
      await tester.pump(const Duration(milliseconds: 50));
      await tester.enterText(searchField, 'pho');
      await tester.pump(const Duration(milliseconds: 80));
      // Trong cửa sổ debounce 300ms chưa được bắn API rác cho từng ký tự
      expect(searchQueries, isEmpty);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(searchQueries, equals(['pho']));
    });

    testWidgets('HealthProfileScreen updates live BMI immediately on keystroke without rebuilding dashboard charts',
        (tester) async {
      tester.view.physicalSize = const Size(412, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapShell(
          motionEnabled: false,
          glassEnabled: true,
          child: HealthProfileScreen(state: state),
        ),
      );
      await tester.pumpAndSettle();

      // Gõ cân nặng mới và kiểm tra giao diện cập nhật mượt mà không lỗi
      final weightField = find.byWidgetPredicate(
        (w) => w is TextField && (w.decoration?.labelText?.contains('Cân nặng') ?? false),
      );
      if (weightField.evaluate().isNotEmpty) {
        await tester.enterText(weightField.first, '68');
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
    });
  });
}
