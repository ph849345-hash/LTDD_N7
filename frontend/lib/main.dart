import 'package:flutter/material.dart';
import 'core/app_theme.dart';
import 'screens/auth_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'state/app_state.dart';
import 'widgets/phone_simulator_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartCookApp());
}

class SmartCookApp extends StatefulWidget {
  const SmartCookApp({super.key});

  @override
  State<SmartCookApp> createState() => _SmartCookAppState();
}

class _SmartCookAppState extends State<SmartCookApp> {
  late final AppState appState;

  @override
  void initState() {
    super.initState();
    appState = AppState();
    appState.loadPreferences();
  }

  @override
  void dispose() {
    appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final season = appState.effectiveSeason;
        final systemDisableAnimations =
            MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        final motionData = SmartCookMotionData(
          userEnabled: appState.motionEnabled,
          systemDisableAnimations: systemDisableAnimations,
        );

        return SmartCookMotionScope(
          data: motionData,
          child: MaterialApp(
            title: 'SmartCook',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(season, Brightness.light),
            darkTheme: AppTheme.build(season, Brightness.dark),
            themeMode: appState.themePreference.flutterThemeMode,
            themeAnimationDuration: motionData.duration(const Duration(milliseconds: 260)),
            themeAnimationCurve: motionData.curve(Curves.easeOutCubic),
            builder: (ctx, child) {
              return SmartCookMotionScope(
                data: SmartCookMotionData(
                  userEnabled: appState.motionEnabled,
                  systemDisableAnimations:
                      MediaQuery.maybeDisableAnimationsOf(ctx) ?? systemDisableAnimations,
                ),
                child: PhoneSimulatorShell(
                  apiConnected: appState.api.isConfigured,
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            // Bảo toàn nguyên vẹn phần mở đầu -> Đăng nhập -> Ứng dụng chính
            home: !appState.hasSeenOnboarding
                ? OnboardingScreen(
                    onFinish: () => appState.completeOnboarding(),
                  )
                : (appState.isLoggedIn
                    ? MainShell(state: appState)
                    : AuthScreen(state: appState)),
          ),
        );
      },
    );
  }
}
