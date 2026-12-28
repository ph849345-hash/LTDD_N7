import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/main.dart';
import 'package:smartcook/screens/onboarding_screen.dart';
import 'package:smartcook/widgets/onboarding_stages.dart';
import 'package:smartcook/widgets/smartcook_logo.dart';

Widget _wrapOnboardingApp({
  required Widget child,
  required SmartCookSeason season,
  required Brightness brightness,
  bool motionEnabled = true,
  bool glassEnabled = true,
  SmartCookPerformanceMode performanceMode = SmartCookPerformanceMode.normal,
}) {
  return SmartCookGlassScope(
    data: SmartCookGlassData(
      enabled: glassEnabled,
      performanceMode: performanceMode,
    ),
    child: SmartCookMotionScope(
      data: SmartCookMotionData(
        userEnabled: motionEnabled,
        systemDisableAnimations: !motionEnabled,
      ),
      child: MaterialApp(
        theme: AppTheme.build(season, brightness, glassEnabled: glassEnabled),
        themeAnimationDuration:
            motionEnabled ? const Duration(milliseconds: 260) : Duration.zero,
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

  group('Onboarding Culinary Cinematic & Brand Identity Tests', () {
    testWidgets(
      'Renders all 5 bespoke pages, supports swipe/next/dots/skip, preserves continuous motion and completes cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var finishedCount = 0;
        await tester.pumpWidget(
          _wrapOnboardingApp(
            season: SmartCookSeason.classic,
            brightness: Brightness.light,
            child: OnboardingScreen(onFinish: () => finishedCount++),
          ),
        );

        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 700));

        // Trang 1: Khám phá ẩm thực
        expect(find.byType(SmartCookLogo), findsOneWidget);
        expect(find.byType(OnboardingCinematicBackdrop), findsOneWidget);
        expect(find.text('Khám phá ẩm thực\nbất tận'), findsOneWidget);
        expect(find.text('Bỏ qua'), findsOneWidget);
        expect(find.text('Tiếp tục'), findsOneWidget);

        // Chuyển sang Trang 2 qua nút Tiếp tục
        await tester.tap(find.text('Tiếp tục'));
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pump(const Duration(milliseconds: 280));
        expect(find.text('Trợ lý bếp AI\nđồng hành 24/7'), findsOneWidget);

        // Chuyển sang Trang 3 qua nút Tiếp tục
        await tester.tap(find.text('Tiếp tục'));
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pump(const Duration(milliseconds: 280));
        expect(find.text('Tủ lạnh AI quét nhanh\nchống lãng phí'), findsOneWidget);

        // Vuốt sang trái sang Trang 4
        await tester.drag(find.byType(PageView), const Offset(-320, 0));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Hồ sơ BMI & Thực đơn\ntuần khoa học'), findsOneWidget);

        // Chạm dấu phân trang thứ 5 để nhảy thẳng tới trang cuối
        await tester.tap(find.bySemanticsLabel('Trang 5 / 5'));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Cộng đồng yêu bếp\n& Dấu ấn riêng'), findsOneWidget);
        expect(find.text('Bắt đầu khám phá'), findsOneWidget);

        // Nhấn Bắt đầu khám phá gọi onFinish đúng 1 lần
        await tester.tap(find.text('Bắt đầu khám phá'));
        await tester.pump();
        expect(finishedCount, 1);

        // Kiểm tra vuốt ngược lại Trang 4 & bấm Bỏ qua
        await tester.drag(find.byType(PageView), const Offset(320, 0));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(find.text('Bỏ qua'));
        await tester.pump();
        expect(finishedCount, 2);
      },
    );

    testWidgets(
      'Respects Liquid Glass OFF, Reduce Motion ON, and compact mobile screen sizes without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 700);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapOnboardingApp(
            season: SmartCookSeason.bts,
            brightness: Brightness.dark,
            motionEnabled: false,
            glassEnabled: false,
            performanceMode: SmartCookPerformanceMode.powerSaver,
            child: OnboardingScreen(onFinish: () {}),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('Khám phá ẩm thực\nbất tận'), findsOneWidget);

        // Nhảy qua cả 5 trang khi tắt Motion trên màn hình nhỏ 360x700 -> 0 overflow
        const expectedTitles = [
          'Trợ lý bếp AI\nđồng hành 24/7',
          'Tủ lạnh AI quét nhanh\nchống lãng phí',
          'Hồ sơ BMI & Thực đơn\ntuần khoa học',
          'Cộng đồng yêu bếp\n& Dấu ấn riêng',
        ];
        for (final title in expectedTitles) {
          await tester.tap(find.text('Tiếp tục'));
          await tester.pump();
          expect(find.text(title), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'All 36 SmartCook themes x Light/Dark (72 states) render cleanly and adapt colors dynamically',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final currentSeason = ValueNotifier<SmartCookSeason>(SmartCookSeason.classic);
        final currentBrightness = ValueNotifier<Brightness>(Brightness.light);

        await tester.pumpWidget(
          ValueListenableBuilder<SmartCookSeason>(
            valueListenable: currentSeason,
            builder: (_, season, __) {
              return ValueListenableBuilder<Brightness>(
                valueListenable: currentBrightness,
                builder: (_, brightness, __) {
                  return _wrapOnboardingApp(
                    season: season,
                    brightness: brightness,
                    motionEnabled: false,
                    glassEnabled: true,
                    child: OnboardingScreen(onFinish: () {}),
                  );
                },
              );
            },
          ),
        );
        await tester.pump();

        for (final season in SmartCookSeason.values) {
          for (final brightness in Brightness.values) {
            currentSeason.value = season;
            currentBrightness.value = brightness;
            await tester.pump();

            final ex = tester.takeException();
            expect(
              ex,
              isNull,
              reason: 'Failed rendering Onboarding for ${season.name} ($brightness): $ex',
            );

            // Kiểm tra Title không bị mất và giữ đúng màu theme hiện tại
            final titleFinder = find.text('Khám phá ẩm thực\nbất tận');
            expect(titleFinder, findsOneWidget);
            final expectedPalette = SmartCookColors.forSeason(season, brightness);
            final titleWidget = tester.widget<Text>(titleFinder);
            expect(
              titleWidget.style?.color,
              expectedPalette.textPrimary,
              reason: 'Text primary mismatch on ${season.name} ($brightness)',
            );
          }
        }
      },
    );

    testWidgets('SmartCookApp starts at Onboarding and transitions cleanly to AuthScreen', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SmartCookApp());
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(OnboardingScreen), findsOneWidget);
      await tester.tap(find.text('Bỏ qua'));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.text('Đăng nhập tài khoản'), findsOneWidget);
    });

    testWidgets('All SmartCookLogo variants render cleanly in Light & Dark themes', (tester) async {
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(
          _wrapOnboardingApp(
            season: SmartCookSeason.blackpink,
            brightness: brightness,
            motionEnabled: true,
            child: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final variant in SmartCookLogoVariant.values)
                      SmartCookLogo(
                        variant: variant,
                        size: 46,
                        subtitle: 'CULINARY AI STUDIO',
                        animatedEntrance: variant == SmartCookLogoVariant.primary,
                        useGlassFrame: variant == SmartCookLogoVariant.horizontal,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 450));
        expect(tester.takeException(), isNull);
        expect(find.byType(SmartCookLogo), findsNWidgets(SmartCookLogoVariant.values.length));
      }
    });

    test('Brand SVG files, Android launcher icons, and Web PWA icons exist on disk', () {
      const requiredFiles = [
        'assets/images/branding/smartcook_app_icon.png',
        'assets/images/branding/logo_mark.svg',
        'assets/images/branding/logo_primary.svg',
        'assets/images/branding/logo_horizontal.svg',
        'assets/images/branding/logo_full_light.svg',
        'assets/images/branding/logo_full_dark.svg',
        'assets/images/branding/logo_mono.svg',
        'assets/images/branding/logo_mono_light.svg',
        'android/app/src/main/res/drawable-xxxhdpi/ic_launcher_foreground.png',
        'android/app/src/main/res/values/ic_launcher_background.xml',
        'android/app/src/main/res/mipmap-mdpi/ic_launcher.png',
        'android/app/src/main/res/mipmap-hdpi/ic_launcher.png',
        'android/app/src/main/res/mipmap-xhdpi/ic_launcher.png',
        'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png',
        'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
        'web/favicon.png',
        'web/icons/Icon-192.png',
        'web/icons/Icon-512.png',
        'web/icons/Icon-maskable-192.png',
        'web/icons/Icon-maskable-512.png',
      ];
      for (final rel in requiredFiles) {
        final f = File(rel);
        expect(f.existsSync(), isTrue, reason: 'Missing brand asset: $rel');
        expect(f.lengthSync(), greaterThan(50), reason: 'Empty brand asset: $rel');
      }
      for (final path in onboardingPrecacheAssetPaths) {
        expect(File(path).existsSync(), isTrue, reason: 'Missing onboarding photo: $path');
      }
    });
  });
}
