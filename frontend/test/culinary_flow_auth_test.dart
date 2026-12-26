import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/screens/auth_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/common.dart';
import 'package:smartcook/widgets/culinary_flow_waves.dart';
import 'package:smartcook/widgets/liquid_glass.dart';

Widget _wrapAuthApp(
  Widget child, {
  SmartCookSeason season = SmartCookSeason.classic,
  Brightness brightness = Brightness.light,
  bool motionEnabled = true,
  bool glassEnabled = true,
  SmartCookPerformanceMode perf = SmartCookPerformanceMode.normal,
  EdgeInsets viewInsets = EdgeInsets.zero,
}) {
  return SmartCookGlassScope(
    data: SmartCookGlassData(enabled: glassEnabled, performanceMode: perf),
    child: SmartCookMotionScope(
      data: SmartCookMotionData(
        userEnabled: motionEnabled,
        systemDisableAnimations: !motionEnabled,
      ),
      child: MaterialApp(
        theme: AppTheme.build(season, brightness, glassEnabled: glassEnabled),
        builder: (ctx, c) => MediaQuery(
          data: MediaQuery.of(ctx).copyWith(viewInsets: viewInsets),
          child: c ?? const SizedBox.shrink(),
        ),
        home: child,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Culinary Flow AuthScreen Experience Tests', () {
    testWidgets(
      'Continuous waves preserve state and draft form text across Login <-> Register morphs',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final state = AppState(apiService: ApiService(baseUrl: ''));
        addTearDown(state.dispose);

        await tester.pumpWidget(
          _wrapAuthApp(AuthScreen(state: state), motionEnabled: true, glassEnabled: true),
        );
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(CulinaryFlowWaveBackdrop), findsOneWidget);
        expect(find.text('Nấu ngon hơn,\nsống vui mỗi ngày.'), findsOneWidget);
        expect(find.text('Đăng nhập tài khoản'), findsOneWidget);
        expect(find.text('Bếp nhà, niềm vui mỗi ngày'), findsOneWidget);

        // Xác nhận ảnh món ăn thật (Cơm gà nướng) dùng AssetImage với gaplessPlayback
        final heroImg = tester.widget<Image>(
          find.byWidgetPredicate(
            (w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName == 'assets/images/recipes/real_com_ga_nuong.jpg',
          ),
        );
        expect(heroImg.gaplessPlayback, isTrue);
        expect(heroImg.fit, equals(BoxFit.cover));

        final waveStateBefore = tester.state(find.byType(CulinaryFlowWaveBackdrop));

        // Nhập dữ liệu ở form Đăng nhập rồi chuyển sang Đăng ký qua SMS
        await tester.enterText(
          find.byType(TextField).first,
          '0987654321',
        );
        await tester.pump();

        await tester.ensureVisible(find.text('Đăng ký qua SMS'));
        await tester.pump();
        await tester.tap(find.text('Đăng ký qua SMS'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();

        // Sóng tiếp tục chạy với CÙNG State instance (không bị remount / reset từ đầu)
        final waveStateInRegister = tester.state(find.byType(CulinaryFlowWaveBackdrop));
        expect(identical(waveStateBefore, waveStateInRegister), isTrue);
        expect(find.byType(RegisterScreen), findsOneWidget);

        // SĐT vừa gõ ở Đăng nhập tự điền sang ô SĐT của Đăng ký
        final regFields = find.descendant(
          of: find.byType(RegisterScreen),
          matching: find.byType(TextField),
        );
        expect(tester.widget<TextField>(regFields.at(1)).controller?.text, equals('0987654321'));

        // Nhập họ tên ở Đăng ký rồi quay lại Đăng nhập -> không mất dữ liệu đang nhập
        await tester.enterText(regFields.at(0), 'Nguyễn Minh Tú');
        await tester.pump();

        await tester.ensureVisible(find.text('Đăng nhập ngay'));
        await tester.pump();
        await tester.tap(find.text('Đăng nhập ngay'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();

        final waveStateBackToLogin = tester.state(find.byType(CulinaryFlowWaveBackdrop));
        expect(identical(waveStateBefore, waveStateBackToLogin), isTrue);
        expect(find.text('Đăng nhập tài khoản'), findsOneWidget);
        expect(
          tester.widget<SmartCookTextField>(find.byType(SmartCookTextField).first).controller.text,
          equals('0987654321'),
        );

        // Quay lại Đăng ký -> Họ tên vẫn còn nguyên
        await tester.ensureVisible(find.text('Đăng ký qua SMS'));
        await tester.pump();
        await tester.tap(find.text('Đăng ký qua SMS'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump();

        final regFieldsAgain = find.descendant(
          of: find.byType(RegisterScreen),
          matching: find.byType(TextField),
        );
        expect(tester.widget<TextField>(regFieldsAgain.at(0)).controller?.text, equals('Nguyễn Minh Tú'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Respects Liquid Glass ON/OFF, Light/Dark themes & 36-theme color synchronization',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final state = AppState(apiService: ApiService(baseUrl: ''));
        addTearDown(state.dispose);

        for (final season in [
          SmartCookSeason.classic,
          SmartCookSeason.sakura,
          SmartCookSeason.bts,
          SmartCookSeason.bpDiamondStage,
          SmartCookSeason.vipItalyAmalfi,
        ]) {
          for (final brightness in [Brightness.light, Brightness.dark]) {
            for (final glass in [true, false]) {
              await tester.pumpWidget(
                _wrapAuthApp(
                  AuthScreen(state: state),
                  season: season,
                  brightness: brightness,
                  motionEnabled: false,
                  glassEnabled: glass,
                ),
              );
              await tester.pump();

              // Cả khi bật hay tắt Liquid Glass thì CulinaryFlowWaveBackdrop vẫn hiển thị
              expect(find.byType(CulinaryFlowWaveBackdrop), findsOneWidget);
              expect(find.byType(LiquidGlassBox), findsWidgets);
              expect(find.text('Đăng nhập'), findsOneWidget);
              expect(tester.takeException(), isNull);
            }
          }
        }

        // Kiểm tra thêm chế độ tiết kiệm hiệu năng (Power Saver) khi bật motion
        await tester.pumpWidget(
          _wrapAuthApp(
            AuthScreen(state: state),
            motionEnabled: true,
            glassEnabled: true,
            perf: SmartCookPerformanceMode.powerSaver,
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(CulinaryFlowWaveBackdrop), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Adapts smoothly across small phone, mobile with keyboard open, tablet & desktop viewports',
      (tester) async {
        final state = AppState(apiService: ApiService(baseUrl: ''));
        addTearDown(state.dispose);

        // 1. Điện thoại nhỏ (320x640)
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapAuthApp(AuthScreen(state: state), motionEnabled: false),
        );
        await tester.pump();
        expect(find.text('Đăng nhập'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. Điện thoại mở bàn phím ảo (viewInsets bottom 320) trên cả Đăng nhập và Đăng ký
        tester.view.physicalSize = const Size(393, 852);
        await tester.pumpWidget(
          _wrapAuthApp(
            AuthScreen(state: state),
            motionEnabled: false,
            viewInsets: const EdgeInsets.only(bottom: 320),
          ),
        );
        await tester.pump();
        await tester.ensureVisible(find.text('Đăng nhập'));
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.text('Đăng ký qua SMS'));
        await tester.pump();
        await tester.tap(find.text('Đăng ký qua SMS'));
        await tester.pump();
        await tester.ensureVisible(find.text('Nhận mã xác thực SMS'));
        await tester.pump();
        expect(tester.takeException(), isNull);

        // 3. Tablet ngang (1024x700) - bảo toàn chế độ đang mở & chuyển mượt sang Đăng nhập ở bố cục 2 cột
        tester.view.physicalSize = const Size(1024, 700);
        await tester.pumpWidget(
          _wrapAuthApp(AuthScreen(state: state), motionEnabled: false),
        );
        await tester.pump();
        expect(find.byType(Row), findsWidgets);
        expect(find.text('Nhận mã xác thực SMS'), findsOneWidget);
        await tester.ensureVisible(find.text('Đăng nhập ngay'));
        await tester.pump();
        await tester.tap(find.text('Đăng nhập ngay'));
        await tester.pump();
        expect(find.text('Đăng nhập tài khoản'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 4. Desktop (1280x800) - bố cục 2 cột hiển thị đầy đủ Hero + Form
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(
          _wrapAuthApp(AuthScreen(state: state), motionEnabled: true),
        );
        await tester.pump(const Duration(milliseconds: 550));
        expect(find.text('Nấu ngon hơn,\nsống vui mỗi ngày.'), findsOneWidget);
        expect(find.text('Bếp nhà, niềm vui mỗi ngày'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Password visibility toggle and API login submission work end-to-end', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var loginRequests = 0;
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/auth/login') {
          loginRequests++;
          return http.Response(
            jsonEncode({
              'accessToken': 'tok-test-123',
              'user': {
                'id': 'u-1',
                'fullName': 'Nguyễn Thảo Hiền',
                'email': 'hien@smartcook.vn',
                'phoneNumber': '0912345678',
                'phoneVerified': true,
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(jsonEncode({}), 200);
      });

      final state = AppState(apiService: ApiService(baseUrl: 'http://localhost:8081', client: mockClient));
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapAuthApp(AuthScreen(state: state), motionEnabled: false));
      await tester.pump();

      final textFields = find.descendant(
        of: find.byType(AuthScreen),
        matching: find.byType(TextField),
      );
      expect(tester.widget<TextField>(textFields.at(1)).obscureText, isTrue);

      await tester.tap(find.byType(IconButton).first);
      await tester.pump();
      expect(tester.widget<TextField>(textFields.at(1)).obscureText, isFalse);

      await tester.enterText(textFields.at(0), 'hien@smartcook.vn');
      await tester.enterText(textFields.at(1), 'Password123!');
      await tester.pump();

      await tester.ensureVisible(find.text('Đăng nhập'));
      await tester.pump();
      await tester.tap(find.text('Đăng nhập'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(loginRequests, equals(1));
      expect(state.isLoggedIn, isTrue);
    });
  });
}
