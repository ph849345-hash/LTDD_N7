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

  late SmartCookSeason _season;
  late SmartCookThemePreference _themePreference;
  late bool _motionEnabled;
  late bool _hasSeenOnboarding;
  late bool _isLoggedIn;

  late ThemeData _lightTheme;
  late ThemeData _darkTheme;

  @override
  void initState() {
    super.initState();
    appState = AppState();
    _season = appState.effectiveSeason;
    _themePreference = appState.themePreference;
    _motionEnabled = appState.motionEnabled;
    _hasSeenOnboarding = appState.hasSeenOnboarding;
    _isLoggedIn = appState.isLoggedIn;
    _lightTheme = AppTheme.build(_season, Brightness.light);
    _darkTheme = AppTheme.build(_season, Brightness.dark);

    appState.addListener(_onShellStateChanged);
    appState.loadPreferences();
  }

  /// Chỉ rebuild `MaterialApp` khi các thuộc tính cấp ứng dụng thực sự thay đổi
  /// (tránh tạo lại ThemeData & kích hoạt AnimatedTheme mỗi khi dữ liệu bên trong đổi).
  void _onShellStateChanged() {
    final nextSeason = appState.effectiveSeason;
    final nextThemePref = appState.themePreference;
    final nextMotion = appState.motionEnabled;
    final nextOnboarding = appState.hasSeenOnboarding;
    final nextLoggedIn = appState.isLoggedIn;

    if (nextSeason == _season &&
        nextThemePref == _themePreference &&
        nextMotion == _motionEnabled &&
        nextOnboarding == _hasSeenOnboarding &&
        nextLoggedIn == _isLoggedIn) {
      return;
    }

    if (!mounted) return;
    setState(() {
      if (nextSeason != _season) {
        _season = nextSeason;
        _lightTheme = AppTheme.build(_season, Brightness.light);
        _darkTheme = AppTheme.build(_season, Brightness.dark);
      }
      _themePreference = nextThemePref;
      _motionEnabled = nextMotion;
      _hasSeenOnboarding = nextOnboarding;
      _isLoggedIn = nextLoggedIn;
    });
  }

  @override
  void dispose() {
    appState.removeListener(_onShellStateChanged);
    appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final systemDisableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final motionData = SmartCookMotionData(
      userEnabled: _motionEnabled,
      systemDisableAnimations: systemDisableAnimations,
    );

    return SmartCookMotionScope(
      data: motionData,
      child: MaterialApp(
        title: 'SmartCook',
        debugShowCheckedModeBanner: false,
        theme: _lightTheme,
        darkTheme: _darkTheme,
        themeMode: _themePreference.flutterThemeMode,
        themeAnimationDuration: motionData.duration(const Duration(milliseconds: 260)),
        themeAnimationCurve: motionData.curve(Curves.easeOutCubic),
        builder: (ctx, child) {
          return PhoneSimulatorShell(
            apiConnected: appState.api.isConfigured,
            child: child ?? const SizedBox.shrink(),
          );
        },
        // Bảo toàn nguyên vẹn phần mở đầu -> Đăng nhập -> Ứng dụng chính
        home: !_hasSeenOnboarding
            ? OnboardingScreen(
                onFinish: () => appState.completeOnboarding(),
              )
            : (_isLoggedIn
                ? MainShell(state: appState)
                : AuthScreen(state: appState)),
      ),
    );
  }
}
