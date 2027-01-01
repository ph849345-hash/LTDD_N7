import 'package:flutter/material.dart';
import 'widgets/horizontal_bar.dart';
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
  late bool _liquidGlassEnabled;
  late SmartCookPerformanceMode _performanceMode;
  late bool _hasSeenOnboarding;
  late bool _isLoggedIn;
  late bool _preferencesLoaded;

  late ThemeData _lightTheme;
  late ThemeData _darkTheme;

  @override
  void initState() {
    super.initState();
    appState = AppState();
    _season = appState.effectiveSeason;
    _themePreference = appState.themePreference;
    _motionEnabled = appState.motionEnabled;
    _liquidGlassEnabled = appState.liquidGlassEnabled;
    _performanceMode = appState.performanceMode;
    _hasSeenOnboarding = appState.hasSeenOnboarding;
    _isLoggedIn = appState.isLoggedIn;
    _preferencesLoaded = appState.preferencesLoaded;
    _lightTheme = AppTheme.build(_season, Brightness.light, glassEnabled: _liquidGlassEnabled);
    _darkTheme = AppTheme.build(_season, Brightness.dark, glassEnabled: _liquidGlassEnabled);

    appState.addListener(_onShellStateChanged);
    appState.loadPreferences();
  }

  /// Chỉ rebuild `MaterialApp` khi các thuộc tính cấp ứng dụng thực sự thay đổi
  /// (tránh tạo lại ThemeData & kích hoạt AnimatedTheme mỗi khi dữ liệu bên trong đổi).
  void _onShellStateChanged() {
    final nextSeason = appState.effectiveSeason;
    final nextThemePref = appState.themePreference;
    final nextMotion = appState.motionEnabled;
    final nextGlass = appState.liquidGlassEnabled;
    final nextPerf = appState.performanceMode;
    final nextOnboarding = appState.hasSeenOnboarding;
    final nextLoggedIn = appState.isLoggedIn;
    final nextPrefsLoaded = appState.preferencesLoaded;

    if (nextSeason == _season &&
        nextThemePref == _themePreference &&
        nextMotion == _motionEnabled &&
        nextGlass == _liquidGlassEnabled &&
        nextPerf == _performanceMode &&
        nextOnboarding == _hasSeenOnboarding &&
        nextLoggedIn == _isLoggedIn &&
        nextPrefsLoaded == _preferencesLoaded) {
      return;
    }

    if (!mounted) return;
    setState(() {
      if (nextSeason != _season || nextGlass != _liquidGlassEnabled) {
        _season = nextSeason;
        _lightTheme = AppTheme.build(_season, Brightness.light, glassEnabled: nextGlass);
        _darkTheme = AppTheme.build(_season, Brightness.dark, glassEnabled: nextGlass);
      }
      _themePreference = nextThemePref;
      _motionEnabled = nextMotion;
      _liquidGlassEnabled = nextGlass;
      _performanceMode = nextPerf;
      _hasSeenOnboarding = nextOnboarding;
      _isLoggedIn = nextLoggedIn;
      _preferencesLoaded = nextPrefsLoaded;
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

    return SmartCookGlassScope(
      data: SmartCookGlassData(
        enabled: _liquidGlassEnabled,
        performanceMode: _performanceMode,
      ),
      child: SmartCookMotionScope(
        data: motionData,
        child: MaterialApp(
        title: 'SmartCook',
        debugShowCheckedModeBanner: false,
        scrollBehavior: const SmartCookScrollBehavior(),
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
        // Bảo toàn nguyên vẹn phần mở đầu -> Đăng nhập -> Ứng dụng chính,
        // chờ nạp SharedPreferences xong (~vài ms) để không chớp/văng về Onboarding khi phục hồi tiến trình
        home: !_preferencesLoaded
            ? const Scaffold(
                body: Center(child: CircularProgressIndicator(strokeWidth: 2.2)),
              )
            : (!_hasSeenOnboarding
                ? OnboardingScreen(
                    onFinish: () => appState.completeOnboarding(),
                  )
                : (_isLoggedIn
                    ? MainShell(state: appState)
                    : AuthScreen(state: appState))),
      ),
    ),
    );
  }
}
