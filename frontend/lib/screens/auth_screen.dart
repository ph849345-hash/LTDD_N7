import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/culinary_flow_waves.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import '../widgets/server_connection_sheet.dart';
import '../widgets/smartcook_logo.dart';

/// Màn hình Đăng nhập / Đăng ký SmartCook theo concept **CULINARY FLOW – Dòng Chảy Ẩm Thực**.
///
/// Bảo toàn 100% luồng xác thực hiện tại (Email/SĐT + Mật khẩu, Đăng ký SMS OTP, Quên mật khẩu SMS OTP),
/// giữ trạng thái sóng chuyển động liên tục khi chuyển đổi qua lại giữa Đăng nhập và Đăng ký,
/// không làm mất dữ liệu đang nhập, tương thích hoàn toàn 36 chủ đề, Light/Dark Mode, Liquid Glass
/// và Reduce Motion.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with TickerProviderStateMixin {
  // Login state
  final TextEditingController identifier = TextEditingController();
  final TextEditingController password = TextEditingController();
  bool showPassword = false;
  SmartCookButtonState btnState = SmartCookButtonState.idle;
  String? identifierError;
  String? passwordError;

  // Draft register state persisted across Login <-> Register morphs
  final TextEditingController _regName = TextEditingController();
  final TextEditingController _regPhone = TextEditingController();
  final TextEditingController _regEmail = TextEditingController();
  final TextEditingController _regPassword = TextEditingController();
  final TextEditingController _regConfirm = TextEditingController();
  bool _regAccepted = false;

  bool _isRegisterMode = false;
  late final AnimationController _entranceController;
  late final AnimationController _modeController;
  late final Animation<double> _modeCurve;
  bool _didConfigureEntrance = false;

  static const String _heroDishAsset = 'assets/images/recipes/real_com_ga_nuong.jpg';

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _modeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _modeCurve = CurvedAnimation(
      parent: _modeController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motionEnabled = context.scMotion.enabled;
    if (!motionEnabled) {
      _entranceController.value = 1.0;
      _modeController.value = _isRegisterMode ? 1.0 : 0.0;
      _didConfigureEntrance = true;
    } else if (!_didConfigureEntrance) {
      _didConfigureEntrance = true;
      _entranceController.forward();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _modeController.dispose();
    identifier.dispose();
    password.dispose();
    _regName.dispose();
    _regPhone.dispose();
    _regEmail.dispose();
    _regPassword.dispose();
    _regConfirm.dispose();
    super.dispose();
  }

  void _switchToRegister() {
    final prefill = identifier.text.trim();
    if (prefill.isNotEmpty) {
      if (prefill.contains('@') && _regEmail.text.trim().isEmpty) {
        _regEmail.text = prefill;
      } else if (!prefill.contains('@') && _regPhone.text.trim().isEmpty) {
        _regPhone.text = prefill;
      }
    }
    setState(() {
      _isRegisterMode = true;
    });
    if (context.scMotion.enabled) {
      _modeController.forward();
    } else {
      _modeController.value = 1.0;
    }
  }

  void _switchToLogin({String? registeredPhone}) {
    setState(() {
      _isRegisterMode = false;
      if (registeredPhone != null && registeredPhone.isNotEmpty) {
        identifier.text = registeredPhone;
        password.clear();
        btnState = SmartCookButtonState.idle;
        identifierError = null;
        passwordError = null;
      }
    });
    if (context.scMotion.enabled) {
      _modeController.reverse();
    } else {
      _modeController.value = 0.0;
    }
  }

  Future<void> _login() async {
    setState(() {
      identifierError = identifier.text.trim().isEmpty
          ? 'Vui lòng nhập email hoặc số điện thoại.'
          : null;
      passwordError = password.text.isEmpty ? 'Vui lòng nhập mật khẩu.' : null;
    });
    if (identifierError != null || passwordError != null) {
      setState(() => btnState = SmartCookButtonState.error);
      return;
    }

    setState(() => btnState = SmartCookButtonState.loading);
    final ok = await widget.state.login(identifier.text, password.text);
    if (!mounted) return;
    if (ok) {
      setState(() => btnState = SmartCookButtonState.success);
    } else {
      setState(() => btnState = SmartCookButtonState.error);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.state.errorMessage ?? 'Đăng nhập thất bại.')),
      );
    }
  }

  Future<void> _openForgotPassword() async {
    final resetId = await Navigator.push<String>(
      context,
      _smoothFlowRoute(ForgotPasswordScreen(state: widget.state)),
    );
    if (resetId != null && mounted) {
      setState(() {
        identifier.text = resetId;
        password.clear();
        btnState = SmartCookButtonState.idle;
        identifierError = null;
        passwordError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final motion = context.scMotion;
    final switchDuration = motion.ms(380);

    return PopScope(
      canPop: !_isRegisterMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isRegisterMode) {
          _switchToLogin();
        }
      },
      child: Scaffold(
        backgroundColor: c.background,
        resizeToAvoidBottomInset: true,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final isWideDesktop = constraints.maxWidth >= 820;
            if (isWideDesktop) {
              return _buildDesktopSplitLayout(context, constraints, switchDuration);
            }
            return _buildMobileFlowLayout(context, constraints, switchDuration);
          },
        ),
      ),
    );
  }

  Widget _buildDesktopSplitLayout(
    BuildContext context,
    BoxConstraints constraints,
    Duration switchDuration,
  ) {
    final c = context.scColors;

    return Row(
      children: [
        // Cột trái: Toàn bộ dải sóng Culinary Flow + Logo + Hình ảnh ẩm thực trung thực
        Expanded(
          flex: 11,
          child: AnimatedBuilder(
            animation: _modeCurve,
            builder: (context, child) {
              return CulinaryFlowWaveBackdrop(
                morphProgress: _modeCurve.value,
                bottomFadeToBackground: false,
                child: child!,
              );
            },
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(36, 28, 36, 32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildEntranceBand(
                          0.0,
                          0.55,
                          dy: 12,
                          child: _buildTopBrandRow(context),
                        ),
                        const SizedBox(height: 28),
                        _buildEntranceBand(
                          0.12,
                          0.68,
                          dy: 16,
                          child: _buildDynamicGreeting(
                            context,
                            switchDuration,
                            compact: false,
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildEntranceBand(
                          0.22,
                          0.82,
                          dy: 18,
                          child: _buildCulinaryHeroCard(
                            context,
                            height: constraints.maxHeight < 700 ? 190 : 250,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Cột phải: Thẻ biểu mẫu Đăng nhập <-> Đăng ký đồng bộ Liquid Glass / Material
        Expanded(
          flex: 12,
          child: Container(
            color: c.background,
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 470),
                    child: _buildEntranceBand(
                      0.28,
                      1.0,
                      dy: 20,
                      child: _buildAuthFormSurface(context, switchDuration),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileFlowLayout(
    BuildContext context,
    BoxConstraints constraints,
    Duration switchDuration,
  ) {
    final c = context.scColors;
    final compactHeight = constraints.maxHeight < 700;
    final heroHeight = compactHeight ? 132.0 : 162.0;

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom > 0 ? 18 : 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Vùng sóng Culinary Flow trên cùng (sóng chạy liên tục không bị reset khi đổi mode)
          AnimatedBuilder(
            animation: _modeCurve,
            builder: (context, child) {
              return CulinaryFlowWaveBackdrop(
                morphProgress: _modeCurve.value,
                bottomFadeToBackground: true,
                child: child!,
              );
            },
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      compactHeight ? 12 : 16,
                      20,
                      compactHeight ? 24 : 30,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildEntranceBand(
                          0.0,
                          0.55,
                          dy: 12,
                          child: _buildTopBrandRow(context),
                        ),
                        SizedBox(height: compactHeight ? 14 : 18),
                        _buildEntranceBand(
                          0.12,
                          0.70,
                          dy: 16,
                          child: _buildDynamicGreeting(
                            context,
                            switchDuration,
                            compact: compactHeight,
                          ),
                        ),
                        // Khi chuyển sang Đăng ký, thu gọn mượt mà thẻ ảnh hero theo _modeCurve
                        AnimatedBuilder(
                          animation: _modeCurve,
                          child: Padding(
                            padding: EdgeInsets.only(top: compactHeight ? 14 : 18),
                            child: _buildEntranceBand(
                              0.22,
                              0.85,
                              dy: 16,
                              child: _buildCulinaryHeroCard(
                                context,
                                height: heroHeight,
                              ),
                            ),
                          ),
                          builder: (context, heroChild) {
                            final factor = (1.0 - _modeCurve.value).clamp(0.0, 1.0);
                            if (factor <= 0.01) {
                              return const SizedBox(width: double.infinity, height: 6);
                            }
                            final fade = (1.0 - _modeCurve.value * 1.4).clamp(0.0, 1.0);
                            return ClipRect(
                              child: Align(
                                alignment: Alignment.topCenter,
                                heightFactor: factor,
                                child: Opacity(opacity: fade, child: heroChild),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Thẻ Form nổi nhẹ nhàng trên mép sóng đáy (nhìn xuyên kính khi bật Liquid Glass)
          Transform.translate(
            offset: const Offset(0, -14),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildEntranceBand(
                    0.28,
                    1.0,
                    dy: 18,
                    child: _buildAuthFormSurface(context, switchDuration),
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Text(
              'Nền tảng bếp thông minh SmartCook • Việt Nam',
              style: context.scText.caption.copyWith(
                fontSize: 11,
                color: c.textSecondary.withValues(alpha: 0.78),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEntranceBand(
    double begin,
    double end, {
    required double dy,
    required Widget child,
  }) {
    if (!context.scMotion.enabled || _entranceController.isCompleted) {
      return child;
    }
    final curved = CurvedAnimation(
      parent: _entranceController,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (_, builtChild) {
        final v = curved.value;
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, dy * (1 - v)),
            child: builtChild,
          ),
        );
      },
    );
  }

  Widget _buildTopBrandRow(BuildContext context) {
    final c = context.scColors;
    final glassActive = context.scGlass.enabled;

    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final badgeText = widget.state.demoMode ? 'DEMO MODE' : 'API CONNECTED';
        return Row(
          children: [
            SmartCookLogo(
              variant: SmartCookLogoVariant.full,
              size: 40,
              titleColor: Colors.white,
              subtitle: 'Bếp nhà mỗi ngày',
              subtitleColor: Colors.white.withValues(alpha: 0.86),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Semantics(
                    button: true,
                    label: 'Cấu hình IP máy chủ SmartCook',
                    child: InkWell(
                      key: const ValueKey('auth-server-config-btn'),
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => ServerConnectionSheet.show(
                        context,
                        state: widget.state,
                      ),
                      child: glassActive
                          ? LiquidGlassBox(
                              level: LiquidGlassLevel.subtle,
                              useBackdropFilter: false,
                              borderRadius: BorderRadius.circular(999),
                              tintColor: Colors.white.withValues(alpha: c.isDark ? 0.16 : 0.22),
                              borderColor: Colors.white.withValues(alpha: 0.45),
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: widget.state.demoMode
                                          ? const Color(0xFFFBBF24)
                                          : const Color(0xFF86EFAC),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    badgeText,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.24),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.32),
                                ),
                              ),
                              child: Text(
                                badgeText,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDynamicGreeting(
    BuildContext context,
    Duration switchDuration, {
    required bool compact,
  }) {
    final t = context.scText;
    final motion = context.scMotion;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isRegisterMode) ...[
          InkWell(
            onTap: () => _switchToLogin(),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SmartCookSvgIcon('back', size: 14, color: Colors.white),
                  SizedBox(width: 5),
                  Text(
                    'Quay lại đăng nhập',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        AnimatedSwitcher(
          duration: switchDuration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) {
            if (!motion.enabled) return child;
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.08),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            );
          },
          child: Column(
            key: ValueKey(_isRegisterMode ? 'greeting_register' : 'greeting_login'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isRegisterMode
                    ? 'Tạo căn bếp mới\ncùng SmartCook'
                    : 'Nấu ngon hơn,\nsống vui mỗi ngày.',
                style: t.display.copyWith(
                  color: Colors.white,
                  fontSize: compact ? 25 : 29,
                  height: 1.15,
                  shadows: [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 7),
              Text(
                _isRegisterMode
                    ? 'Hoàn tất hồ sơ căn bếp riêng và bảo vệ tài khoản bằng mã SMS OTP.'
                    : 'Chào mừng bạn trở lại căn bếp của mình.',
                style: t.bodySmall.copyWith(
                  color: Colors.white.withValues(alpha: 0.90),
                  fontSize: compact ? 13 : 14,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCulinaryHeroCard(
    BuildContext context, {
    required double height,
  }) {
    final glassActive = context.scGlass.enabled;

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: glassActive ? 0.55 : 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Ảnh món ăn Việt thực tế độ nét cao, giữ nguyên màu sắc tự nhiên (không phủ bộ lọc làm sai màu đồ ăn)
            Image.asset(
              _heroDishAsset,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Container(
                color: context.scColors.primaryDeep,
              ),
            ),
            // Chỉ làm tối nhẹ ở góc đáy dưới để nổi rõ phụ đề trên ảnh
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: height * 0.48,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.68),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Bếp nhà, niềm vui mỗi ngày',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Cơm gà nướng gia đình • Thực đơn lành mạnh',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (glassActive)
                    LiquidGlassBox(
                      level: LiquidGlassLevel.subtle,
                      useBackdropFilter: false,
                      borderRadius: BorderRadius.circular(999),
                      tintColor: Colors.black.withValues(alpha: 0.34),
                      borderColor: Colors.white.withValues(alpha: 0.45),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SmartCookSvgIcon('chef-hat', size: 13, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'Món Việt',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthFormSurface(
    BuildContext context,
    Duration switchDuration,
  ) {
    final c = context.scColors;
    final motion = context.scMotion;

    final innerContent = AnimatedSwitcher(
      duration: switchDuration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          alignment: Alignment.topCenter,
          children: <Widget>[
            ...previousChildren,
            ?currentChild,
          ],
        );
      },
      transitionBuilder: (child, anim) {
        if (!motion.enabled) return child;
        final keyVal = (child.key as ValueKey?)?.value?.toString() ?? '';
        final isIncomingReg = keyVal == 'register';
        final slideTween = Tween<Offset>(
          begin: Offset(isIncomingReg ? 0.06 : -0.06, 0.02),
          end: Offset.zero,
        );
        return FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: slideTween.animate(anim),
            child: child,
          ),
        );
      },
      child: _isRegisterMode
          ? KeyedSubtree(
              key: const ValueKey('register'),
              child: RegisterScreen(
                state: widget.state,
                embeddedInFlow: true,
                nameController: _regName,
                phoneController: _regPhone,
                emailController: _regEmail,
                passwordController: _regPassword,
                confirmController: _regConfirm,
                initialAccepted: _regAccepted,
                onAcceptedChanged: (v) => _regAccepted = v,
                onSwitchToLogin: () => _switchToLogin(),
                onRegisteredSuccess: (phone) =>
                    _switchToLogin(registeredPhone: phone),
              ),
            )
          : KeyedSubtree(
              key: const ValueKey('login'),
              child: _buildLoginFormContent(context),
            ),
    );

    // Tương thích hoàn toàn với hệ thống Apple Liquid Glass & Material fallback khi tắt kính lỏng
    return LiquidGlassBox(
      level: LiquidGlassLevel.premium,
      useBackdropFilter: context.scGlass.enabled && context.scGlass.useBackdropBlur,
      borderRadius: BorderRadius.circular(28),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      borderColor: context.scGlass.enabled
          ? null
          : c.divider,
      child: innerContent,
    );
  }

  Widget _buildLoginFormContent(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Đăng nhập tài khoản', style: t.h2),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: c.primarySoft.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Tài khoản',
                style: t.caption.copyWith(
                  color: c.primaryDeep,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SmartCookTextField(
          controller: identifier,
          label: 'Số điện thoại hoặc Email',
          hint: '0912345678 hoặc email@domain.com',
          prefixIcon: 'user',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          errorText: identifierError,
          onChanged: (_) {
            if (identifierError != null || btnState == SmartCookButtonState.error) {
              setState(() {
                identifierError = null;
                btnState = SmartCookButtonState.idle;
              });
            }
          },
        ),
        const SizedBox(height: 14),
        SmartCookTextField(
          controller: password,
          label: 'Mật khẩu',
          hint: 'Nhập mật khẩu',
          prefixIcon: 'lock',
          obscure: !showPassword,
          textInputAction: TextInputAction.done,
          errorText: passwordError,
          onChanged: (_) {
            if (passwordError != null || btnState == SmartCookButtonState.error) {
              setState(() {
                passwordError = null;
                btnState = SmartCookButtonState.idle;
              });
            }
          },
          onSubmitted: (_) {
            if (!widget.state.busy) _login();
          },
          suffix: IconButton(
            onPressed: () => setState(() => showPassword = !showPassword),
            icon: SmartCookSvgIcon(
              showPassword ? 'eye-off' : 'eye',
              size: 20,
              color: c.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _openForgotPassword,
            child: Text(
              'Quên mật khẩu?',
              style: t.label.copyWith(color: c.primary),
            ),
          ),
        ),
        const SizedBox(height: 4),
        SmartCookButton(
          label: 'Đăng nhập',
          icon: 'arrow',
          buttonState: widget.state.busy ? SmartCookButtonState.loading : btnState,
          onPressed: widget.state.busy ? null : _login,
        ),
        if (widget.state.demoMode) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.primarySoft.withValues(alpha: context.scGlass.enabled ? 0.56 : 1.0),
              borderRadius: BorderRadius.circular(SmartCookRadius.md),
              border: Border.all(color: c.primary.withValues(alpha: 0.22)),
            ),
            child: Text(
              'Chế độ Demo: nhập email hoặc SĐT bất kỳ và mật khẩu từ 6 ký tự để khám phá giao diện, hoặc kết nối Backend để dùng SMS OTP thực tế.',
              style: t.bodySmall.copyWith(
                color: c.isDark ? c.textPrimary : c.primaryDeep,
                height: 1.42,
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Chưa có tài khoản? ', style: t.bodySmall),
              GestureDetector(
                onTap: _switchToRegister,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Text(
                    'Đăng ký qua SMS',
                    style: t.label.copyWith(
                      color: c.primary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            'Bằng việc tiếp tục, bạn đồng ý với Điều khoản sử dụng và Chính sách riêng tư.',
            textAlign: TextAlign.center,
            style: t.caption.copyWith(fontSize: 10.5),
          ),
        ),
      ],
    );
  }
}

PageRoute<T> _smoothFlowRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (!context.scMotion.enabled) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.06, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.state,
    this.embeddedInFlow = false,
    this.nameController,
    this.phoneController,
    this.emailController,
    this.passwordController,
    this.confirmController,
    this.initialAccepted = false,
    this.onAcceptedChanged,
    this.onSwitchToLogin,
    this.onRegisteredSuccess,
  });

  final AppState state;
  final bool embeddedInFlow;
  final TextEditingController? nameController;
  final TextEditingController? phoneController;
  final TextEditingController? emailController;
  final TextEditingController? passwordController;
  final TextEditingController? confirmController;
  final bool initialAccepted;
  final ValueChanged<bool>? onAcceptedChanged;
  final VoidCallback? onSwitchToLogin;
  final ValueChanged<String>? onRegisteredSuccess;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  late final TextEditingController name;
  late final TextEditingController phone;
  late final TextEditingController email;
  late final TextEditingController password;
  late final TextEditingController confirm;
  late bool accepted;
  bool showPassword = false;
  String? nameError;
  String? phoneError;
  String? emailError;
  String? passwordError;
  String? confirmError;

  bool _ownsName = false;
  bool _ownsPhone = false;
  bool _ownsEmail = false;
  bool _ownsPassword = false;
  bool _ownsConfirm = false;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
    _ownsName = widget.nameController == null;
    _ownsPhone = widget.phoneController == null;
    _ownsEmail = widget.emailController == null;
    _ownsPassword = widget.passwordController == null;
    _ownsConfirm = widget.confirmController == null;

    name = widget.nameController ?? TextEditingController();
    phone = widget.phoneController ?? TextEditingController();
    email = widget.emailController ?? TextEditingController();
    password = widget.passwordController ?? TextEditingController();
    confirm = widget.confirmController ?? TextEditingController();
    accepted = widget.initialAccepted;
  }

  @override
  void dispose() {
    if (_ownsName) name.dispose();
    if (_ownsPhone) phone.dispose();
    if (_ownsEmail) email.dispose();
    if (_ownsPassword) password.dispose();
    if (_ownsConfirm) confirm.dispose();
    super.dispose();
  }

  Future<void> _requestOtp() async {
    final trimmedEmail = email.text.trim();
    setState(() {
      nameError = name.text.trim().length < 2 ? 'Họ tên tối thiểu 2 ký tự.' : null;
      phoneError = AppState.isValidVietnamesePhone(phone.text)
          ? null
          : 'Số điện thoại Việt Nam chưa hợp lệ (vd: 0912345678).';
      emailError = trimmedEmail.isNotEmpty && !_emailRegex.hasMatch(trimmedEmail)
          ? 'Email chưa đúng định dạng.'
          : null;
      passwordError = password.text.length < 8 ? 'Mật khẩu phải có ít nhất 8 ký tự.' : null;
      confirmError = confirm.text != password.text ? 'Mật khẩu xác nhận chưa khớp.' : null;
    });

    if (nameError != null ||
        phoneError != null ||
        emailError != null ||
        passwordError != null ||
        confirmError != null) {
      return;
    }
    if (!accepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng đồng ý điều khoản sử dụng để tiếp tục.')),
      );
      return;
    }

    try {
      final dispatch = await widget.state.requestPhoneRegistrationOtp(
        fullName: name.text,
        phone: phone.text,
        password: password.text,
        emailValue: trimmedEmail.isEmpty ? null : trimmedEmail,
      );
      if (!mounted) return;
      final normalizedPhone = (dispatch['phone'] ?? AppState.normalizeVietnamesePhone(phone.text)).toString();
      final verified = await Navigator.push<bool>(
        context,
        _smoothFlowRoute(
          OtpVerificationScreen(
            state: widget.state,
            fullName: name.text.trim(),
            phone: normalizedPhone,
            password: password.text,
            emailValue: trimmedEmail.isEmpty ? null : trimmedEmail,
            initialDispatch: dispatch,
          ),
        ),
      );
      if (verified == true && mounted) {
        if (widget.onRegisteredSuccess != null) {
          widget.onRegisteredSuccess!(normalizedPhone);
        } else {
          Navigator.pop(context, normalizedPhone);
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Widget _buildRegisterFormFields(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Đăng ký\ntài khoản SmartCook',
          style: t.h1.copyWith(fontSize: 22, height: 1.2),
        ),
        const SizedBox(height: 6),
        Text(
          'Xác thực số điện thoại qua mã SMS OTP để bảo vệ tài khoản căn bếp của bạn.',
          style: t.bodySmall.copyWith(fontSize: 13),
        ),
        const SizedBox(height: 18),
        SmartCookTextField(
          controller: name,
          label: 'Họ và tên',
          hint: 'Ví dụ: Nguyễn Minh Anh',
          prefixIcon: 'user',
          keyboardType: TextInputType.name,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          errorText: nameError,
          onChanged: (_) {
            if (nameError != null) setState(() => nameError = null);
          },
        ),
        const SizedBox(height: 13),
        SmartCookTextField(
          controller: phone,
          label: 'Số điện thoại',
          hint: '0912345678',
          prefixIcon: 'phone',
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s.\-()]'))],
          errorText: phoneError,
          onChanged: (_) {
            if (phoneError != null) setState(() => phoneError = null);
          },
        ),
        const SizedBox(height: 13),
        SmartCookTextField(
          controller: email,
          label: 'Email (không bắt buộc)',
          hint: 'email@domain.com',
          prefixIcon: 'mail',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          errorText: emailError,
          onChanged: (_) {
            if (emailError != null) setState(() => emailError = null);
          },
        ),
        const SizedBox(height: 13),
        SmartCookTextField(
          controller: password,
          label: 'Mật khẩu',
          hint: 'Tối thiểu 8 ký tự',
          prefixIcon: 'lock',
          obscure: !showPassword,
          textInputAction: TextInputAction.next,
          errorText: passwordError,
          onChanged: (_) {
            if (passwordError != null) setState(() => passwordError = null);
          },
          suffix: IconButton(
            onPressed: () => setState(() => showPassword = !showPassword),
            icon: SmartCookSvgIcon(
              showPassword ? 'eye-off' : 'eye',
              size: 19,
              color: c.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 13),
        SmartCookTextField(
          controller: confirm,
          label: 'Xác nhận mật khẩu',
          hint: 'Nhập lại mật khẩu',
          prefixIcon: 'shield',
          obscure: !showPassword,
          textInputAction: TextInputAction.done,
          errorText: confirmError,
          onChanged: (_) {
            if (confirmError != null) setState(() => confirmError = null);
          },
        ),
        const SizedBox(height: 10),
        CheckboxListTile(
          value: accepted,
          onChanged: (v) {
            final next = v ?? false;
            setState(() => accepted = next);
            widget.onAcceptedChanged?.call(next);
          },
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: c.primary,
          title: Text(
            'Tôi đồng ý với Điều khoản sử dụng và Chính sách riêng tư.',
            style: t.bodySmall,
          ),
        ),
        const SizedBox(height: 14),
        SmartCookButton(
          label: 'Nhận mã xác thực SMS',
          icon: 'arrow',
          loading: widget.state.busy,
          onPressed: widget.state.busy ? null : _requestOtp,
        ),
        const SizedBox(height: 16),
        Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Đã có tài khoản? ', style: t.bodySmall),
              GestureDetector(
                onTap: () {
                  if (widget.onSwitchToLogin != null) {
                    widget.onSwitchToLogin!();
                  } else {
                    Navigator.pop(context);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Text(
                    'Đăng nhập ngay',
                    style: t.label.copyWith(
                      color: c.primary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embeddedInFlow) {
      return _buildRegisterFormFields(context);
    }

    final c = context.scColors;
    return Scaffold(
      backgroundColor: c.background,
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(bottom: 28),
        child: Column(
          children: [
            CulinaryFlowWaveBackdrop(
              morphProgress: 1.0,
              bottomFadeToBackground: true,
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const SmartCookSvgIcon(
                              'back',
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const SmartCookLogo(
                            variant: SmartCookLogoVariant.full,
                            size: 36,
                            titleColor: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -14),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: LiquidGlassBox(
                      level: LiquidGlassLevel.premium,
                      useBackdropFilter:
                          context.scGlass.enabled && context.scGlass.useBackdropBlur,
                      borderRadius: BorderRadius.circular(28),
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
                      child: _buildRegisterFormFields(context),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OtpVerificationScreen extends StatefulWidget {
  const OtpVerificationScreen({
    super.key,
    required this.state,
    required this.fullName,
    required this.phone,
    required this.password,
    required this.initialDispatch,
    this.emailValue,
  });

  final AppState state;
  final String fullName;
  final String phone;
  final String password;
  final String? emailValue;
  final Map<String, dynamic> initialDispatch;

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final otpCtrl = TextEditingController();
  Timer? _ticker;
  int _cooldown = 60;
  int _expiresIn = 300;
  late String _deliveryMode;
  late String _providerName;
  late String _maskedPhone;
  String? _devPreview;
  late String _statusMessage;
  String? _otpError;

  @override
  void initState() {
    super.initState();
    _applyDispatch(widget.initialDispatch);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_cooldown > 0) _cooldown--;
        if (_expiresIn > 0) _expiresIn--;
      });
    });
  }

  void _applyDispatch(Map<String, dynamic> data) {
    _cooldown = (data['cooldownSeconds'] as num?)?.toInt() ?? 60;
    _expiresIn = (data['expiresInSeconds'] as num?)?.toInt() ?? 300;
    _deliveryMode = (data['deliveryMode'] ?? 'SMS_PROVIDER').toString();
    _providerName = (data['providerName'] ?? 'SMS Gateway').toString();
    _maskedPhone = (data['maskedPhone'] ?? widget.phone).toString();
    _devPreview = data['devOtpPreview']?.toString();
    _statusMessage = (data['message'] ?? '').toString();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _resendOtp() async {
    if (_cooldown > 0 || widget.state.busy) return;
    try {
      final res = await widget.state.requestPhoneRegistrationOtp(
        fullName: widget.fullName,
        phone: widget.phone,
        password: widget.password,
        emailValue: widget.emailValue,
      );
      if (!mounted) return;
      setState(() {
        _applyDispatch(res);
        otpCtrl.clear();
        _otpError = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _verifyOtp() async {
    if (_expiresIn <= 0) {
      setState(() => _otpError = 'Mã OTP đã hết hạn. Vui lòng nhấn Gửi lại mã OTP.');
      return;
    }
    final code = otpCtrl.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _otpError = 'Vui lòng nhập đủ 6 chữ số OTP.');
      return;
    }
    setState(() => _otpError = null);

    try {
      final msg = await widget.state.verifyPhoneRegistrationOtp(
        fullName: widget.fullName,
        phone: widget.phone,
        password: widget.password,
        otp: code,
        emailValue: widget.emailValue,
      );
      if (!mounted) return;
      await SmartCookDialog.show<void>(
        context: context,
        icon: 'badge-check',
        title: 'Đăng ký thành công',
        content: Text(msg),
        actions: [
          SmartCookButton(
            label: 'Về trang Đăng nhập',
            height: 44,
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context, true);
            },
          ),
        ],
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _otpError = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  String _mmss(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final isDevPreview = _deliveryMode == 'DEV_PREVIEW';
    final isExpired = _expiresIn <= 0;

    return Scaffold(
      backgroundColor: c.background,
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(bottom: 28),
        child: Column(
          children: [
            CulinaryFlowWaveBackdrop(
              morphProgress: 0.75,
              bottomFadeToBackground: true,
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 20, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                onPressed: () => Navigator.pop(context, false),
                                icon: const SmartCookSvgIcon('back', color: Colors.white),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Xác thực SMS OTP',
                                style: t.h2.copyWith(color: Colors.white),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Nhập mã xác thực 6 số',
                                  style: t.h1.copyWith(color: Colors.white),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isExpired
                                      ? 'Mã gửi tới $_maskedPhone đã hết hạn. Vui lòng yêu cầu mã mới.'
                                      : 'Số điện thoại: $_maskedPhone. Hiệu lực mã còn ${_mmss(_expiresIn)}.',
                                  style: t.bodySmall.copyWith(
                                    fontSize: 13.5,
                                    color: isExpired
                                        ? const Color(0xFFFCA5A5)
                                        : Colors.white.withValues(alpha: 0.90),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -14),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: LiquidGlassBox(
                      level: LiquidGlassLevel.premium,
                      useBackdropFilter:
                          context.scGlass.enabled && context.scGlass.useBackdropBlur,
                      borderRadius: BorderRadius.circular(28),
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SmartCookCard(
                            backgroundColor: isDevPreview
                                ? c.warning.withValues(alpha: 0.12)
                                : c.primarySoft,
                            borderColor: isDevPreview
                                ? c.warning.withValues(alpha: 0.45)
                                : c.divider,
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    SmartCookSvgIcon(
                                      isDevPreview ? 'shield' : 'check',
                                      size: 18,
                                      color: isDevPreview ? c.warning : c.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        isDevPreview
                                            ? 'Môi trường phát triển (DEV_PREVIEW)'
                                            : 'Đã gửi SMS qua $_providerName',
                                        style: t.label.copyWith(
                                          color: isDevPreview ? c.warning : c.primaryDeep,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isDevPreview && _devPreview != null
                                      ? '$_statusMessage\nMã thử nghiệm nội bộ: $_devPreview'
                                      : _statusMessage,
                                  style: t.bodySmall.copyWith(color: c.textPrimary),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          SmartCookTextField(
                            controller: otpCtrl,
                            label: 'Mã OTP (6 chữ số)',
                            hint: '••••••',
                            prefixIcon: 'lock',
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            autofocus: true,
                            textAlign: TextAlign.center,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            textStyle: t.h2.copyWith(
                              letterSpacing: 8,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                            errorText: _otpError,
                            onChanged: (_) {
                              if (_otpError != null) setState(() => _otpError = null);
                            },
                            onSubmitted: (_) {
                              if (!widget.state.busy && !isExpired) {
                                _verifyOtp();
                              }
                            },
                          ),
                          const SizedBox(height: 18),
                          SmartCookButton(
                            label: 'Xác thực & Hoàn tất',
                            icon: 'check',
                            loading: widget.state.busy,
                            onPressed: (widget.state.busy || isExpired) ? null : _verifyOtp,
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 4,
                              runSpacing: 0,
                              children: [
                                TextButton(
                                  onPressed: _cooldown > 0 ? null : _resendOtp,
                                  child: Text(
                                    _cooldown > 0 ? 'Gửi lại mã sau ${_cooldown}s' : 'Gửi lại mã OTP',
                                    style: t.label.copyWith(
                                      color: _cooldown > 0 ? c.textSecondary : c.primary,
                                    ),
                                  ),
                                ),
                                Text('•', style: t.bodySmall),
                                TextButton(
                                  onPressed:
                                      widget.state.busy ? null : () => Navigator.pop(context, false),
                                  child: Text(
                                    'Đổi số điện thoại',
                                    style: t.label.copyWith(color: c.textSecondary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final identifierCtrl = TextEditingController();
  final otpCtrl = TextEditingController();
  final newPasswordCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();

  bool _otpSent = false;
  bool _showPassword = false;
  Timer? _ticker;
  int _cooldown = 0;
  int _expiresIn = 0;
  String _deliveryMode = 'SMS_PROVIDER';
  String _providerName = 'Android SMS Gateway';
  String _maskedPhone = '';
  String _statusMessage = '';
  String? _devPreview;
  String? _identifierError;
  String? _otpError;
  String? _passwordError;
  String? _confirmError;

  @override
  void dispose() {
    _ticker?.cancel();
    identifierCtrl.dispose();
    otpCtrl.dispose();
    newPasswordCtrl.dispose();
    confirmCtrl.dispose();
    super.dispose();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_cooldown > 0) _cooldown--;
        if (_expiresIn > 0) _expiresIn--;
      });
    });
  }

  void _applyDispatch(Map<String, dynamic> data) {
    _cooldown = (data['cooldownSeconds'] as num?)?.toInt() ?? 60;
    _expiresIn = (data['expiresInSeconds'] as num?)?.toInt() ?? 300;
    _deliveryMode = (data['deliveryMode'] ?? 'SMS_PROVIDER').toString();
    _providerName = (data['providerName'] ?? 'SMS Gateway').toString();
    _maskedPhone = (data['maskedPhone'] ?? data['phone'] ?? '').toString();
    _devPreview = data['devOtpPreview']?.toString();
    _statusMessage = (data['message'] ?? '').toString();
    _otpSent = true;
    _startTicker();
  }

  String _mmss(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _sendOtp() async {
    final raw = identifierCtrl.text.trim();
    String? err;
    if (raw.isEmpty) {
      err = 'Vui lòng nhập số điện thoại hoặc email đã đăng ký.';
    } else if (!raw.contains('@') && !AppState.isValidVietnamesePhone(raw)) {
      err = 'Số điện thoại Việt Nam chưa hợp lệ (vd: 0912345678).';
    }
    setState(() => _identifierError = err);
    if (err != null) return;

    try {
      final res = await widget.state.requestPasswordResetOtp(raw);
      if (!mounted) return;
      setState(() {
        _applyDispatch(res);
        otpCtrl.clear();
        _otpError = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _submitReset() async {
    if (_expiresIn <= 0) {
      setState(() => _otpError = 'Mã OTP đã hết hạn. Vui lòng nhấn Gửi lại mã.');
      return;
    }
    final code = otpCtrl.text.trim();
    setState(() {
      _otpError = RegExp(r'^\d{6}$').hasMatch(code) ? null : 'Vui lòng nhập đủ 6 chữ số OTP.';
      _passwordError = newPasswordCtrl.text.length < 8 ? 'Mật khẩu mới phải có ít nhất 8 ký tự.' : null;
      _confirmError = confirmCtrl.text != newPasswordCtrl.text ? 'Mật khẩu xác nhận chưa khớp.' : null;
    });
    if (_otpError != null || _passwordError != null || _confirmError != null) return;

    try {
      final msg = await widget.state.resetPasswordWithOtp(
        identifier: identifierCtrl.text.trim(),
        otp: code,
        newPassword: newPasswordCtrl.text,
      );
      if (!mounted) return;
      await SmartCookDialog.show<void>(
        context: context,
        icon: 'badge-check',
        title: 'Đặt lại mật khẩu thành công',
        content: Text(msg),
        actions: [
          SmartCookButton(
            label: 'Về trang Đăng nhập',
            height: 44,
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context, identifierCtrl.text.trim());
            },
          ),
        ],
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _otpError = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final isDevPreview = _deliveryMode == 'DEV_PREVIEW';
    final isExpired = _otpSent && _expiresIn <= 0;

    return Scaffold(
      backgroundColor: c.background,
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(bottom: 28),
        child: Column(
          children: [
            CulinaryFlowWaveBackdrop(
              morphProgress: _otpSent ? 0.85 : 0.45,
              bottomFadeToBackground: true,
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 20, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                onPressed: () => Navigator.pop(context),
                                icon: const SmartCookSvgIcon('back', color: Colors.white),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Quên mật khẩu',
                                style: t.h2.copyWith(color: Colors.white),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Khôi phục mật khẩu qua SMS OTP',
                                  style: t.h1.copyWith(color: Colors.white),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _otpSent
                                      ? 'Mã OTP đã được gửi tới $_maskedPhone. Hiệu lực còn ${_mmss(_expiresIn)}.'
                                      : 'Nhập số điện thoại (hoặc email đã liên kết SĐT) để nhận mã SMS OTP đặt lại mật khẩu mới.',
                                  style: t.bodySmall.copyWith(
                                    height: 1.45,
                                    fontSize: 13.5,
                                    color: isExpired
                                        ? const Color(0xFFFCA5A5)
                                        : Colors.white.withValues(alpha: 0.90),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -14),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: LiquidGlassBox(
                      level: LiquidGlassLevel.premium,
                      useBackdropFilter:
                          context.scGlass.enabled && context.scGlass.useBackdropBlur,
                      borderRadius: BorderRadius.circular(28),
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                      child: AnimatedSwitcher(
                        duration: context.scMotion.ms(320),
                        child: !_otpSent
                            ? Column(
                                key: const ValueKey('fp_step_phone'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SmartCookTextField(
                                    controller: identifierCtrl,
                                    label: 'Số điện thoại hoặc Email',
                                    hint: '0912345678 hoặc email@domain.com',
                                    prefixIcon: 'phone',
                                    keyboardType: TextInputType.emailAddress,
                                    errorText: _identifierError,
                                    onChanged: (_) {
                                      if (_identifierError != null) {
                                        setState(() => _identifierError = null);
                                      }
                                    },
                                  ),
                                  const SizedBox(height: 18),
                                  SmartCookButton(
                                    label: 'Gửi mã OTP khôi phục',
                                    icon: 'arrow',
                                    loading: widget.state.busy,
                                    onPressed: widget.state.busy ? null : _sendOtp,
                                  ),
                                ],
                              )
                            : Column(
                                key: const ValueKey('fp_step_reset'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SmartCookCard(
                                    backgroundColor: isDevPreview
                                        ? c.warning.withValues(alpha: 0.12)
                                        : c.primarySoft,
                                    borderColor: isDevPreview
                                        ? c.warning.withValues(alpha: 0.45)
                                        : c.divider,
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            SmartCookSvgIcon(
                                              isDevPreview ? 'shield' : 'check',
                                              size: 18,
                                              color: isDevPreview ? c.warning : c.primary,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                isDevPreview
                                                    ? 'Môi trường phát triển (DEV_PREVIEW)'
                                                    : 'Đã gửi SMS qua $_providerName',
                                                style: t.label.copyWith(
                                                  color: isDevPreview ? c.warning : c.primaryDeep,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          isDevPreview && _devPreview != null
                                              ? '$_statusMessage\nMã thử nghiệm nội bộ: $_devPreview'
                                              : _statusMessage,
                                          style: t.bodySmall.copyWith(color: c.textPrimary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  SmartCookTextField(
                                    controller: otpCtrl,
                                    label: 'Mã OTP (6 chữ số)',
                                    hint: '••••••',
                                    prefixIcon: 'lock',
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    autofocus: true,
                                    textAlign: TextAlign.center,
                                    autofillHints: const [AutofillHints.oneTimeCode],
                                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                    textStyle: t.h2.copyWith(
                                      letterSpacing: 8,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                    errorText: _otpError,
                                    onChanged: (_) {
                                      if (_otpError != null) setState(() => _otpError = null);
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                  SmartCookTextField(
                                    controller: newPasswordCtrl,
                                    label: 'Mật khẩu mới',
                                    hint: 'Tối thiểu 8 ký tự',
                                    prefixIcon: 'lock',
                                    obscure: !_showPassword,
                                    errorText: _passwordError,
                                    onChanged: (_) {
                                      if (_passwordError != null) {
                                        setState(() => _passwordError = null);
                                      }
                                    },
                                    suffix: IconButton(
                                      onPressed: () =>
                                          setState(() => _showPassword = !_showPassword),
                                      icon: SmartCookSvgIcon(
                                        _showPassword ? 'eye-off' : 'eye',
                                        size: 20,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  SmartCookTextField(
                                    controller: confirmCtrl,
                                    label: 'Xác nhận mật khẩu mới',
                                    hint: 'Nhập lại mật khẩu mới',
                                    prefixIcon: 'lock',
                                    obscure: !_showPassword,
                                    errorText: _confirmError,
                                    onChanged: (_) {
                                      if (_confirmError != null) {
                                        setState(() => _confirmError = null);
                                      }
                                    },
                                  ),
                                  const SizedBox(height: 18),
                                  SmartCookButton(
                                    label: 'Đặt lại mật khẩu',
                                    icon: 'check',
                                    loading: widget.state.busy,
                                    onPressed: (widget.state.busy || isExpired)
                                        ? null
                                        : _submitReset,
                                  ),
                                  const SizedBox(height: 12),
                                  Center(
                                    child: Wrap(
                                      alignment: WrapAlignment.center,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      spacing: 4,
                                      children: [
                                        TextButton(
                                          onPressed: (_cooldown > 0 || widget.state.busy)
                                              ? null
                                              : _sendOtp,
                                          child: Text(
                                            _cooldown > 0
                                                ? 'Gửi lại mã sau ${_cooldown}s'
                                                : 'Gửi lại mã OTP',
                                            style: t.label.copyWith(
                                              color:
                                                  _cooldown > 0 ? c.textSecondary : c.primary,
                                            ),
                                          ),
                                        ),
                                        Text('•', style: t.bodySmall),
                                        TextButton(
                                          onPressed: widget.state.busy
                                              ? null
                                              : () => setState(() {
                                                    _ticker?.cancel();
                                                    _otpSent = false;
                                                    _otpError = null;
                                                  }),
                                          child: Text(
                                            'Đổi tài khoản khác',
                                            style: t.label.copyWith(color: c.textSecondary),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
