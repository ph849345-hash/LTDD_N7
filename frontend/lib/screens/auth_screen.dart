import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';
import '../widgets/smartcook_logo.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final identifier = TextEditingController();
  final password = TextEditingController();
  bool showPassword = false;
  SmartCookButtonState btnState = SmartCookButtonState.idle;
  String? identifierError;
  String? passwordError;

  @override
  void dispose() {
    identifier.dispose();
    password.dispose();
    super.dispose();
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

  Future<void> _openRegister() async {
    final registeredPhone = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => RegisterScreen(state: widget.state)),
    );
    if (registeredPhone != null && mounted) {
      setState(() {
        identifier.text = registeredPhone;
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
    final t = context.scText;
    final size = MediaQuery.sizeOf(context);

    return DecorativeScaffold(
      decorationOpacity: 0.85,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SmartCookLogo(variant: SmartCookLogoVariant.full, size: 42),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: ScTag(
                              widget.state.demoMode ? 'DEMO MODE' : 'API CONNECTED',
                              color: widget.state.demoMode
                                  ? c.warning.withValues(alpha: 0.16)
                                  : c.primarySoft,
                              textColor: widget.state.demoMode ? c.warning : c.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Text('Nấu ngon hơn,\nsống vui mỗi ngày.', style: t.display),
                  const SizedBox(height: 8),
                  Text('Chào mừng bạn trở lại căn bếp của mình.', style: t.bodySmall.copyWith(fontSize: 14)),
                  const SizedBox(height: 20),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(SmartCookRadius.lg),
                    child: Stack(
                      alignment: Alignment.bottomLeft,
                      children: [
                        SmartCookFoodImage(
                          imagePath: 'assets/images/banners/home_hero.png',
                          title: 'Bếp nhà SmartCook',
                          height: size.height < 760 ? 155 : 185,
                          width: double.infinity,
                          borderRadius: SmartCookRadius.lg,
                        ),
                        Container(
                          height: 76,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                c.primaryDeep.withValues(alpha: 0.78),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'Bếp nhà, niềm vui mỗi ngày',
                            style: t.label.copyWith(color: Colors.white, fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text('Đăng nhập tài khoản', style: t.h2),
                  const SizedBox(height: 16),
                  SmartCookTextField(
                    controller: identifier,
                    label: 'Số điện thoại hoặc Email',
                    hint: '0912345678 hoặc email@domain.com',
                    prefixIcon: 'user',
                    keyboardType: TextInputType.emailAddress,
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
                  const SizedBox(height: 15),
                  SmartCookTextField(
                    controller: password,
                    label: 'Mật khẩu',
                    hint: 'Nhập mật khẩu',
                    prefixIcon: 'lock',
                    obscure: !showPassword,
                    errorText: passwordError,
                    onChanged: (_) {
                      if (passwordError != null || btnState == SmartCookButtonState.error) {
                        setState(() {
                          passwordError = null;
                          btnState = SmartCookButtonState.idle;
                        });
                      }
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
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () async {
                        final resetId = await Navigator.push<String>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ForgotPasswordScreen(state: widget.state),
                          ),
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
                      },
                      child: Text(
                        'Quên mật khẩu?',
                        style: t.label.copyWith(color: c.primary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SmartCookButton(
                    label: 'Đăng nhập',
                    icon: 'arrow',
                    buttonState: widget.state.busy ? SmartCookButtonState.loading : btnState,
                    onPressed: widget.state.busy ? null : _login,
                  ),
                  const SizedBox(height: 14),
                  if (widget.state.demoMode)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(SmartCookRadius.md),
                      ),
                      child: Text(
                        'Chế độ Demo: nhập email hoặc SĐT bất kỳ và mật khẩu từ 6 ký tự để khám phá giao diện, hoặc kết nối Backend để dùng SMS OTP thực tế.',
                        style: t.bodySmall.copyWith(color: c.primaryDeep, height: 1.45),
                      ),
                    ),
                  const SizedBox(height: 20),
                  Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        Text('Chưa có tài khoản? ', style: t.bodySmall),
                        GestureDetector(
                          onTap: _openRegister,
                          child: Text(
                            'Đăng ký qua SMS',
                            style: t.label.copyWith(color: c.primary, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      'Bằng việc tiếp tục, bạn đồng ý với Điều khoản sử dụng và Chính sách riêng tư.',
                      textAlign: TextAlign.center,
                      style: t.caption.copyWith(fontSize: 10.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.state});
  final AppState state;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  bool showPassword = false;
  bool accepted = false;
  String? nameError;
  String? phoneError;
  String? emailError;
  String? passwordError;
  String? confirmError;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    email.dispose();
    password.dispose();
    confirm.dispose();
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
        MaterialPageRoute(
          builder: (_) => OtpVerificationScreen(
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
        Navigator.pop(context, normalizedPhone);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              children: [
                Text('Đăng ký\ntài khoản SmartCook', style: t.display),
                const SizedBox(height: 8),
                Text(
                  'Xác thực số điện thoại qua mã SMS OTP để bảo vệ tài khoản căn bếp của bạn.',
                  style: t.bodySmall.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 24),
                SmartCookTextField(
                  controller: name,
                  label: 'Họ và tên',
                  hint: 'Ví dụ: Nguyễn Minh Anh',
                  prefixIcon: 'user',
                  keyboardType: TextInputType.name,
                  textCapitalization: TextCapitalization.words,
                  errorText: nameError,
                  onChanged: (_) {
                    if (nameError != null) setState(() => nameError = null);
                  },
                ),
                const SizedBox(height: 14),
                SmartCookTextField(
                  controller: phone,
                  label: 'Số điện thoại',
                  hint: '0912345678',
                  prefixIcon: 'phone',
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s.\-()]'))],
                  errorText: phoneError,
                  onChanged: (_) {
                    if (phoneError != null) setState(() => phoneError = null);
                  },
                ),
                const SizedBox(height: 14),
                SmartCookTextField(
                  controller: email,
                  label: 'Email (không bắt buộc)',
                  hint: 'email@domain.com',
                  prefixIcon: 'mail',
                  keyboardType: TextInputType.emailAddress,
                  errorText: emailError,
                  onChanged: (_) {
                    if (emailError != null) setState(() => emailError = null);
                  },
                ),
                const SizedBox(height: 14),
                SmartCookTextField(
                  controller: password,
                  label: 'Mật khẩu',
                  hint: 'Tối thiểu 8 ký tự',
                  prefixIcon: 'lock',
                  obscure: !showPassword,
                  errorText: passwordError,
                  onChanged: (_) {
                    if (passwordError != null) setState(() => passwordError = null);
                  },
                  suffix: IconButton(
                    onPressed: () => setState(() => showPassword = !showPassword),
                    icon: SmartCookSvgIcon(showPassword ? 'eye-off' : 'eye', size: 19, color: c.textSecondary),
                  ),
                ),
                const SizedBox(height: 14),
                SmartCookTextField(
                  controller: confirm,
                  label: 'Xác nhận mật khẩu',
                  hint: 'Nhập lại mật khẩu',
                  prefixIcon: 'shield',
                  obscure: !showPassword,
                  errorText: confirmError,
                  onChanged: (_) {
                    if (confirmError != null) setState(() => confirmError = null);
                  },
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  value: accepted,
                  onChanged: (v) => setState(() => accepted = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: c.primary,
                  title: Text(
                    'Tôi đồng ý với Điều khoản sử dụng và Chính sách riêng tư.',
                    style: t.bodySmall,
                  ),
                ),
                const SizedBox(height: 16),
                SmartCookButton(
                  label: 'Nhận mã xác thực SMS',
                  icon: 'arrow',
                  loading: widget.state.busy,
                  onPressed: widget.state.busy ? null : _requestOtp,
                ),
              ],
            ),
          ),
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
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Đăng ký thành công'),
          content: Text(msg),
          actions: [
            SmartCookButton(
              label: 'Về trang Đăng nhập',
              height: 44,
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, true);
              },
            ),
          ],
        ),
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
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context, false),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Xác thực SMS OTP'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text('Nhập mã xác thực 6 số', style: t.h1),
                const SizedBox(height: 8),
                Text(
                  isExpired
                      ? 'Mã gửi tới $_maskedPhone đã hết hạn. Vui lòng yêu cầu mã mới.'
                      : 'Số điện thoại: $_maskedPhone. Hiệu lực mã còn ${_mmss(_expiresIn)}.',
                  style: t.bodySmall.copyWith(
                    fontSize: 13.5,
                    color: isExpired ? c.error : c.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                SmartCookCard(
                  backgroundColor: isDevPreview ? c.warning.withValues(alpha: 0.12) : c.primarySoft,
                  borderColor: isDevPreview ? c.warning.withValues(alpha: 0.45) : c.divider,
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
                const SizedBox(height: 22),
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
                const SizedBox(height: 14),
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
                        onPressed: widget.state.busy ? null : () => Navigator.pop(context, false),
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
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Đặt lại mật khẩu thành công'),
          content: Text(msg),
          actions: [
            SmartCookButton(
              label: 'Về trang Đăng nhập',
              height: 44,
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, identifierCtrl.text.trim());
              },
            ),
          ],
        ),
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

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Quên mật khẩu'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text('Khôi phục mật khẩu qua SMS OTP', style: t.h1),
                const SizedBox(height: 8),
                Text(
                  _otpSent
                      ? 'Mã OTP đã được gửi tới $_maskedPhone. Hiệu lực còn ${_mmss(_expiresIn)}.'
                      : 'Nhập số điện thoại (hoặc email đã liên kết SĐT) để nhận mã SMS OTP đặt lại mật khẩu mới.',
                  style: t.bodySmall.copyWith(
                    height: 1.5,
                    fontSize: 13.5,
                    color: isExpired ? c.error : c.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                if (!_otpSent) ...[
                  SmartCookTextField(
                    controller: identifierCtrl,
                    label: 'Số điện thoại hoặc Email',
                    hint: '0912345678 hoặc email@domain.com',
                    prefixIcon: 'phone',
                    keyboardType: TextInputType.emailAddress,
                    errorText: _identifierError,
                    onChanged: (_) {
                      if (_identifierError != null) setState(() => _identifierError = null);
                    },
                  ),
                  const SizedBox(height: 18),
                  SmartCookButton(
                    label: 'Gửi mã OTP khôi phục',
                    icon: 'arrow',
                    loading: widget.state.busy,
                    onPressed: widget.state.busy ? null : _sendOtp,
                  ),
                ] else ...[
                  SmartCookCard(
                    backgroundColor: isDevPreview ? c.warning.withValues(alpha: 0.12) : c.primarySoft,
                    borderColor: isDevPreview ? c.warning.withValues(alpha: 0.45) : c.divider,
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
                      if (_passwordError != null) setState(() => _passwordError = null);
                    },
                    suffix: IconButton(
                      onPressed: () => setState(() => _showPassword = !_showPassword),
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
                      if (_confirmError != null) setState(() => _confirmError = null);
                    },
                  ),
                  const SizedBox(height: 18),
                  SmartCookButton(
                    label: 'Đặt lại mật khẩu',
                    icon: 'check',
                    loading: widget.state.busy,
                    onPressed: (widget.state.busy || isExpired) ? null : _submitReset,
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        TextButton(
                          onPressed: (_cooldown > 0 || widget.state.busy) ? null : _sendOtp,
                          child: Text(
                            _cooldown > 0 ? 'Gửi lại mã sau ${_cooldown}s' : 'Gửi lại mã OTP',
                            style: t.label.copyWith(
                              color: _cooldown > 0 ? c.textSecondary : c.primary,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
