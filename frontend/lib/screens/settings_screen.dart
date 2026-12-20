import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../services/image_capture.dart';
import '../core/zodiac_data.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';
import '../widgets/smartcook_media_cache.dart';
import 'community_hub_sheets.dart';
import 'family_personalization_screen.dart';
import 'food_diary_screen.dart';
import 'health_profile_screen.dart';
import 'notifications_screen.dart';
import 'personal_data_screen.dart';
import 'theme_settings_screen.dart';
import 'zodiac_explorer_screen.dart';

/// Trang Cài đặt độc lập: tập trung quản lý hồ sơ, tài khoản, quyền riêng tư, giao diện và dữ liệu.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onChange);
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.state.removeListener(_onChange);
    super.dispose();
  }

  Future<void> _openChangePasswordDialog(BuildContext outerCtx, AppState state) async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool showPass = false;
    bool saving = false;
    String? errorMsg;

    await showDialog<void>(
      context: outerCtx,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Đổi mật khẩu'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SmartCookTextField(
                  controller: currentCtrl,
                  label: 'Mật khẩu hiện tại',
                  prefixIcon: 'lock',
                  obscure: !showPass,
                ),
                const SizedBox(height: 12),
                SmartCookTextField(
                  controller: newCtrl,
                  label: 'Mật khẩu mới (tối thiểu 8 ký tự)',
                  prefixIcon: 'lock',
                  obscure: !showPass,
                ),
                const SizedBox(height: 12),
                SmartCookTextField(
                  controller: confirmCtrl,
                  label: 'Xác nhận mật khẩu mới',
                  prefixIcon: 'lock',
                  obscure: !showPass,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Checkbox(
                      value: showPass,
                      onChanged: (v) => setDlg(() => showPass = v == true),
                    ),
                    const Text('Hiện mật khẩu'),
                  ],
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 6),
                  Text(errorMsg!, style: TextStyle(color: ctx.scColors.error, fontSize: 12.5)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (currentCtrl.text.isEmpty) {
                        setDlg(() => errorMsg = 'Vui lòng nhập mật khẩu hiện tại.');
                        return;
                      }
                      if (newCtrl.text.length < 8) {
                        setDlg(() => errorMsg = 'Mật khẩu mới phải có ít nhất 8 ký tự.');
                        return;
                      }
                      if (confirmCtrl.text != newCtrl.text) {
                        setDlg(() => errorMsg = 'Mật khẩu xác nhận chưa khớp.');
                        return;
                      }
                      setDlg(() {
                        saving = true;
                        errorMsg = null;
                      });
                      try {
                        final msg = await state.changePassword(
                          currentPassword: currentCtrl.text,
                          newPassword: newCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!outerCtx.mounted) return;
                        ScaffoldMessenger.of(outerCtx).showSnackBar(SnackBar(content: Text(msg)));
                      } catch (e) {
                        setDlg(() {
                          saving = false;
                          errorMsg = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: Text(saving ? 'Đang lưu...' : 'Lưu mật khẩu'),
            ),
          ],
        ),
      ),
    );
    currentCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final state = widget.state;

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Cài đặt'),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          const SectionTitle('Tài khoản & Cá nhân'),
          const SizedBox(height: 10),
          _SettingsTile(
            icon: 'user',
            title: 'Thông tin cá nhân',
            subtitle: 'Ảnh đại diện, ảnh bìa, đổi tên 7 ngày, giới thiệu, ngày sinh & cung hoàng đạo',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, PersonalInfoEditScreen(state: state)),
            ),
          ),
          _SettingsTile(
            icon: 'heart-pulse',
            title: 'Hồ sơ sức khỏe & BMI',
            subtitle: 'Chỉ số BMI, biểu đồ cân nặng, mức vận động, chế độ ăn & dị ứng',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, HealthProfileScreen(state: state)),
            ),
          ),
          _SettingsTile(
            icon: 'calendar',
            title: 'Nhật ký dinh dưỡng',
            subtitle: 'Theo dõi calo, protein, carb, chất béo đã nạp theo bữa & mục tiêu ngày',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, FoodDiaryScreen(state: state)),
            ),
          ),
          _SettingsTile(
            icon: 'community',
            title: 'Sở thích ăn uống & Gia đình',
            subtitle:
                '${state.familyMembers.length} thành viên • ${state.allFamilyAllergies.length} dị ứng • Lọc theo độ tuổi & chế độ ăn',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, FamilyPersonalizationScreen(state: state)),
            ),
          ),
          _SettingsTile(
            icon: 'shield',
            title: 'Tài khoản và bảo mật',
            subtitle: state.phoneVerified
                ? 'Đã xác thực SMS OTP • Đổi mật khẩu & bảo mật'
                : 'Email, số điện thoại và đổi mật khẩu',
            onTap: () => SmartCookDialog.show(
              context: context,
              title: 'Tài khoản & Bảo mật',
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Email: ${state.email.isEmpty ? "Chưa liên kết" : state.email}'),
                  const SizedBox(height: 6),
                  Text('Số điện thoại: ${state.phoneNumber ?? "Chưa liên kết"}'),
                  const SizedBox(height: 6),
                  Text(
                    state.phoneVerified
                        ? 'Trạng thái SMS: Đã xác thực OTP'
                        : 'Trạng thái SMS: Chưa xác thực',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Phiên đăng nhập được bảo vệ bằng Bearer token ngẫu nhiên và mật khẩu mã hóa BCrypt trên máy chủ.',
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _openChangePasswordDialog(context, state);
                  },
                  child: const Text('Đổi mật khẩu'),
                ),
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng')),
              ],
            ),
          ),
          _SettingsTile(
            icon: 'lock',
            title: 'Quyền riêng tư',
            subtitle: 'Quyền xem bài viết mặc định, hiển thị ngày sinh, cung hoàng đạo & gợi ý',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, PrivacySettingsScreen(state: state)),
            ),
          ),
          _SettingsTile(
            icon: 'bell',
            title: 'Thông báo',
            subtitle: 'Hạn sử dụng nguyên liệu, gợi ý bữa ăn & cộng đồng',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, NotificationsScreen(state: state)),
            ),
          ),
          _SettingsTile(
            icon: 'settings',
            title: 'Quản lý loại thông báo',
            subtitle: 'Bật hoặc tắt từng loại thông báo (cảm xúc, bình luận, hạn dùng, thực đơn)',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, NotificationSettingsScreen(state: state)),
            ),
          ),
          _SettingsTile(
            icon: 'shield',
            title: 'Người dùng đã chặn',
            subtitle: 'Quản lý danh sách tài khoản đã chặn',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, BlockedUsersScreen(state: state)),
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Giao diện và chuyển động'),
          const SizedBox(height: 10),
          SmartCookCard(
            padding: const EdgeInsets.all(14),
            borderRadius: SmartCookRadius.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Chế độ hiển thị', style: t.label),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: c.surfaceSecondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: SmartCookThemePreference.values.map((pref) {
                      final selected = state.themePreference == pref;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => state.setThemePreference(pref),
                          child: AnimatedContainer(
                            duration: motion.ms(180),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: selected ? c.surface : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              pref.label,
                              textAlign: TextAlign.center,
                              style: t.caption.copyWith(
                                color: selected ? c.primary : c.textSecondary,
                                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: c.divider),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Hiệu ứng chuyển động', style: t.label.copyWith(fontSize: 13.5)),
                          const SizedBox(height: 2),
                          Text(
                            'Bật hoặc tắt các hiệu ứng chuyển động trên ứng dụng',
                            style: t.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: state.motionEnabled,
                      activeTrackColor: c.primary,
                      activeThumbColor: c.buttonPrimaryFg,
                      onChanged: (v) => state.setMotionEnabled(v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _SettingsTile(
            icon: 'palette',
            title: 'Kho chủ đề SmartCook',
            subtitle: '${state.seasonalTheme.displayName} • ${state.themePreference.label}',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, ThemeSettingsScreen(state: state)),
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Dữ liệu cá nhân'),
          const SizedBox(height: 10),
          _SettingsTile(
            icon: 'bookmark',
            title: 'Quản lý dữ liệu cá nhân',
            subtitle:
                '${state.savedPosts.length} bài viết đã lưu • ${state.savedRecipes.length} công thức • ${state.fridgeItems.length} nguyên liệu',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, PersonalDataScreen(state: state)),
            ),
          ),
          _SettingsTile(
            icon: 'comment',
            title: 'Quản lý bài viết, bình luận & bài ẩn',
            subtitle: 'Chỉnh sửa quyền riêng tư, xóa bài/bình luận hoặc khôi phục bài viết đã ẩn',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, PersonalSafetyModerationScreen(state: state)),
            ),
          ),
          const SizedBox(height: 20),
          SmartCookButton(
            label: 'Đăng xuất',
            secondary: true,
            icon: 'close',
            onPressed: () => showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Đăng xuất khỏi SmartCook?'),
                content: const Text('Bạn có thể đăng nhập lại bất cứ lúc nào.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Ở lại')),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).popUntil((route) => route.isFirst);
                      state.logout();
                    },
                    child: Text('Đăng xuất', style: TextStyle(color: c.error)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: Text(
              state.demoMode ? 'SmartCook • Demo Mode • v1.0' : 'SmartCook • Connected API • v1.0',
              style: t.caption,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cài đặt → Thông tin cá nhân (Chỉnh sửa hồ sơ, đổi tên 7 ngày, ngày sinh & cung hoàng đạo).
class PersonalInfoEditScreen extends StatefulWidget {
  const PersonalInfoEditScreen({super.key, required this.state});
  final AppState state;

  @override
  State<PersonalInfoEditScreen> createState() => _PersonalInfoEditScreenState();
}

class _PersonalInfoEditScreenState extends State<PersonalInfoEditScreen> {
  final TextEditingController _usernameCtrl = TextEditingController();
  final TextEditingController _bioCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _newAvatar;
  Uint8List? _newAvatarBytes;
  bool _clearAvatar = false;
  XFile? _newCover;
  Uint8List? _newCoverBytes;
  DateTime? _birthday;
  bool _clearBirthday = false;
  bool _saving = false;
  bool _renaming = false;

  @override
  void initState() {
    super.initState();
    _syncFromProfile(widget.state.effectiveMyProfile);
    if (widget.state.api.isConfigured) {
      widget.state.refreshMyProfile().then((prof) {
        if (mounted) {
          setState(() => _syncFromProfile(prof));
        }
      }).catchError((_) {});
    }
  }

  void _syncFromProfile(UserProfile p) {
    _usernameCtrl.text = p.username ?? '';
    _bioCtrl.text = p.bio ?? '';
    _birthday = p.birthday;
    _clearBirthday = false;
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _showImageSourceSheet({required bool isAvatar}) async {
    final profile = widget.state.effectiveMyProfile;
    final hasAvatar = (_newAvatar != null || (profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty)) && !_clearAvatar;

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn từ thư viện ảnh'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Chụp ảnh mới bằng Camera'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            if (isAvatar && hasAvatar)
              ListTile(
                leading: Icon(Icons.delete_outline, color: ctx.scColors.error),
                title: Text('Gỡ ảnh đại diện hiện tại', style: TextStyle(color: ctx.scColors.error)),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;
    if (action == 'remove') {
      setState(() {
        _newAvatar = null;
        _newAvatarBytes = null;
        _clearAvatar = true;
      });
      return;
    }
    await _pickImage(
      isAvatar: isAvatar,
      source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
    );
  }

  Future<void> _pickImage({required bool isAvatar, ImageSource source = ImageSource.gallery}) async {
    try {
      // Tuyệt đối không nén hoặc giảm kích thước ảnh gốc.
      final xfile = await pickSmartCookImage(
        context,
        _picker,
        source: source,
      );
      if (xfile == null || !mounted) return;
      final bytes = await SmartCookMediaCache.cacheXFile(xfile);
      if (!mounted) return;
      setState(() {
        if (isAvatar) {
          _newAvatar = xfile;
          _newAvatarBytes = bytes;
          _clearAvatar = false;
        } else {
          _newCover = xfile;
          _newCoverBytes = bytes;
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Thiết bị hoặc trình duyệt không hỗ trợ mở Camera. Hãy chọn ảnh từ thư viện.'
                : 'Không thể chọn ảnh: $e',
          ),
        ),
      );
    }
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final initial = _birthday ?? DateTime(now.year - 22, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1920, 1, 1),
      lastDate: now,
      helpText: 'Chọn ngày sinh của bạn',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (picked != null && mounted) {
      setState(() {
        _birthday = picked;
        _clearBirthday = false;
      });
    }
  }

  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _formatDateTime(DateTime d) =>
      '${_formatDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Future<void> _openRenameDialog() async {
    final profile = widget.state.effectiveMyProfile;
    final renameCtrl = TextEditingController(text: profile.fullName);
    final allowedAt = profile.nextRenameAllowedAt;
    final locked = allowedAt != null && DateTime.now().isBefore(allowedAt);

    final confirmedNewName = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return AlertDialog(
          title: const Text('Đổi tên hiển thị'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tên hiện tại: ${profile.fullName}', style: t.bodyMedium),
              const SizedBox(height: 10),
              if (locked) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Bạn đang trong thời gian chờ 7 ngày giữa các lần đổi tên.\nCó thể đổi tên tiếp theo vào: ${_formatDateTime(allowedAt)}.',
                    style: t.bodySmall.copyWith(color: c.error),
                  ),
                ),
              ] else ...[
                SmartCookTextField(
                  controller: renameCtrl,
                  label: 'Tên hiển thị mới',
                  hint: 'Nhập tên tiếng Việt có dấu đầy đủ...',
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 10),
                Text(
                  'Lưu ý: Sau khi đổi tên, bạn sẽ phải chờ 7 ngày mới có thể đổi tên lần tiếp theo.',
                  style: t.caption.copyWith(color: c.textSecondary),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
            if (!locked)
              ListenableBuilder(
                listenable: renameCtrl,
                builder: (_, __) {
                  final candidate = renameCtrl.text.trim();
                  final valid = candidate.length >= 2 && candidate != profile.fullName;
                  return TextButton(
                    onPressed: valid ? () => Navigator.pop(ctx, candidate) : null,
                    child: const Text('Tiếp tục'),
                  );
                },
              ),
          ],
        );
      },
    );
    renameCtrl.dispose();

    if (confirmedNewName == null || !mounted) return;

    // Hộp thoại xác nhận bắt buộc trước khi đổi tên 7 ngày
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận thay đổi tên?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bạn đang chuẩn bị thay đổi tên hiển thị. Sau khi xác nhận, bạn sẽ phải chờ 7 ngày mới có thể đổi tên lần tiếp theo.',
            ),
            const SizedBox(height: 12),
            Text('Tên cũ: ${profile.fullName}', style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Tên mới: $confirmedNewName', style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xác nhận đổi tên'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) return;

    setState(() => _renaming = true);
    try {
      final msg = await widget.state.renameDisplayName(confirmedNewName);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _renaming = false);
    }
  }

  Future<void> _saveProfile() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.state.updateMyProfile(
        username: _usernameCtrl.text.trim(),
        bio: _bioCtrl.text.trim(),
        avatarFile: _newAvatar,
        clearAvatar: _clearAvatar,
        coverFile: _newCover,
        birthday: _birthday,
        clearBirthday: _clearBirthday,
      );
      if (!mounted) return;
      _newAvatar = null;
      _newAvatarBytes = null;
      _clearAvatar = false;
      _newCover = null;
      _newCoverBytes = null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã lưu thông tin cá nhân.')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final profile = widget.state.effectiveMyProfile;
    final allowedAt = profile.nextRenameAllowedAt;
    final renameLocked = allowedAt != null && DateTime.now().isBefore(allowedAt);
    final zodiac = ZodiacCatalog.fromBirthday(_birthday);

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Thông tin cá nhân'),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 34),
        children: [
          // Ảnh bìa & Ảnh đại diện (giữ chất lượng gốc)
          SmartCookCard(
            padding: const EdgeInsets.all(14),
            borderRadius: SmartCookRadius.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ảnh bìa & Ảnh đại diện', style: t.label),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () => _showImageSourceSheet(isAvatar: false),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      height: 120,
                      width: double.infinity,
                      color: c.primarySoft,
                      child: _newCoverBytes != null
                          ? Image.memory(_newCoverBytes!, fit: BoxFit.cover)
                          : (profile.coverUrl != null && profile.coverUrl!.isNotEmpty)
                              ? SmartCookFoodImage(
                                  imagePath: profile.coverUrl!,
                                  title: 'Ảnh bìa',
                                  width: double.infinity,
                                  height: 120,
                                  borderRadius: 14,
                                  fit: BoxFit.cover,
                                )
                              : Center(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SmartCookSvgIcon('camera', size: 18, color: c.primary),
                                      const SizedBox(width: 8),
                                      Text('Chạm để chọn ảnh bìa', style: t.label.copyWith(color: c.primary)),
                                    ],
                                  ),
                                ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => _showImageSourceSheet(isAvatar: true),
                      child: _newAvatarBytes != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(22),
                              child: Image.memory(
                                _newAvatarBytes!,
                                width: 62,
                                height: 62,
                                fit: BoxFit.cover,
                              ),
                            )
                          : SmartCookAvatar(
                              name: profile.fullName,
                              imagePath: _clearAvatar ? null : (_newAvatar?.path ?? profile.avatarUrl),
                              size: 62,
                              radius: 22,
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Ảnh đại diện', style: t.label),
                          const SizedBox(height: 2),
                          Text(
                            _clearAvatar
                                ? 'Sẽ gỡ ảnh đại diện sau khi lưu thay đổi.'
                                : 'Hỗ trợ chọn từ thư viện hoặc chụp ảnh mới.',
                            style: t.caption,
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => _showImageSourceSheet(isAvatar: true),
                      child: const Text('Đổi ảnh'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Tên hiển thị & Quy tắc 7 ngày
          SmartCookCard(
            padding: const EdgeInsets.all(14),
            borderRadius: SmartCookRadius.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Tên hiển thị', style: t.caption),
                          const SizedBox(height: 3),
                          Text(profile.fullName, style: t.h3),
                        ],
                      ),
                    ),
                    SmartCookButton(
                      label: renameLocked ? 'Đang khóa' : 'Đổi tên',
                      expand: false,
                      secondary: renameLocked,
                      height: 38,
                      loading: _renaming,
                      onPressed: _renaming ? null : _openRenameDialog,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  renameLocked
                      ? 'Bạn có thể đổi tên tiếp theo vào ngày ${_formatDateTime(allowedAt)}.'
                      : 'Quy định: Mỗi lần đổi tên hiển thị cách nhau 7 ngày.',
                  style: t.bodySmall.copyWith(
                    color: renameLocked ? c.error : c.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          SmartCookTextField(
            controller: _usernameCtrl,
            label: 'Tên tài khoản (@username)',
            hint: 'vd: minhan_bepnha (tùy chọn)',
            prefixIcon: 'user',
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.none,
          ),
          const SizedBox(height: 14),
          SmartCookTextField(
            controller: _bioCtrl,
            label: 'Giới thiệu bản thân',
            hint: 'Chia sẻ đôi nét về phong cách nấu ăn của bạn...',
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.sentences,
          ),

          const SizedBox(height: 14),

          // Ngày sinh & Cung hoàng đạo
          SmartCookCard(
            padding: const EdgeInsets.all(14),
            borderRadius: SmartCookRadius.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Ngày sinh', style: t.label),
                          const SizedBox(height: 3),
                          Text(
                            _birthday != null ? _formatDate(_birthday!) : 'Chưa cập nhật ngày sinh',
                            style: t.bodyMedium.copyWith(
                              color: _birthday != null ? c.textPrimary : c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_birthday != null)
                      IconButton(
                        tooltip: 'Xóa ngày sinh',
                        onPressed: () => setState(() {
                          _birthday = null;
                          _clearBirthday = true;
                        }),
                        icon: SmartCookSvgIcon('close', size: 17, color: c.textSecondary),
                      ),
                    OutlinedButton.icon(
                      onPressed: _pickBirthday,
                      icon: SmartCookSvgIcon('calendar', size: 16, color: c.primary),
                      label: const Text('Chọn ngày'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (zodiac != null) ...[
                  Divider(height: 1, color: c.divider),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => Navigator.push(
                      context,
                      smartCookPageRoute(
                        context,
                        ZodiacExplorerScreen(
                          initialZodiacKey: zodiac.key,
                          ownerName: profile.fullName,
                        ),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          ZodiacIllustration(zodiac: zodiac, size: 48),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Cung ${zodiac.name} ${zodiac.symbol}',
                                  style: t.label.copyWith(fontSize: 14),
                                ),
                                Text(zodiac.dateRange, style: t.caption),
                              ],
                            ),
                          ),
                          SmartCookSvgIcon('chevron', size: 17, color: c.textSecondary),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => Navigator.push(
                    context,
                    smartCookPageRoute(context, PrivacySettingsScreen(state: widget.state)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SmartCookSvgIcon('lock', size: 15, color: c.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Quản lý ai thấy ngày sinh & cung hoàng đạo của bạn',
                            style: t.caption.copyWith(
                              color: c.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        SmartCookSvgIcon('chevron', size: 15, color: c.primary),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),
          SmartCookButton(
            label: 'Lưu thay đổi',
            icon: 'check',
            loading: _saving,
            onPressed: _saving ? null : _saveProfile,
          ),
        ],
      ),
    );
  }
}

/// Màn hình quản lý Quyền riêng tư (ngày sinh, cung hoàng đạo, bài viết mặc định, gợi ý).
class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> {
  late String _dobVisibility;
  late bool _showZodiac;
  late bool _discoverable;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.state.effectiveMyProfile;
    _dobVisibility = p.birthdayVisibility;
    _showZodiac = p.showZodiac;
    _discoverable = p.discoverable;
  }

  Future<void> _savePrivacy() async {
    setState(() => _saving = true);
    try {
      await widget.state.updateMyProfile(
        birthdayVisibility: _dobVisibility,
        showZodiac: _showZodiac,
        discoverable: _discoverable,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật cài đặt quyền riêng tư.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final state = widget.state;

    const dobOptions = [
      ('hidden', 'Ẩn ngày sinh', 'Chỉ mình bạn xem được ngày sinh đầy đủ.'),
      ('day_month', 'Chỉ ngày và tháng sinh', 'Ẩn năm sinh, hiển thị ngày/tháng trên trang cá nhân.'),
      ('full', 'Hiển thị đầy đủ ngày/tháng/năm', 'Hiển thị ngày sinh đầy đủ với mọi người.'),
    ];

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Quyền riêng tư'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          const SectionTitle('Đối tượng xem bài viết mặc định'),
          const SizedBox(height: 10),
          SmartCookCard(
            padding: const EdgeInsets.all(14),
            borderRadius: SmartCookRadius.lg,
            child: Row(
              children: [
                Expanded(
                  child: _PrivacyModeBtn(
                    icon: 'globe',
                    label: 'Công khai',
                    selected: state.preferredPostPrivacy == 'Công khai',
                    onTap: () {
                      state.setPreferredPostPrivacy('Công khai');
                      setState(() {});
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PrivacyModeBtn(
                    icon: 'lock',
                    label: 'Chỉ mình tôi',
                    selected: state.preferredPostPrivacy == 'Chỉ mình tôi',
                    onTap: () {
                      state.setPreferredPostPrivacy('Chỉ mình tôi');
                      setState(() {});
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          const SectionTitle('Hiển thị ngày sinh'),
          const SizedBox(height: 10),
          SmartCookCard(
            padding: const EdgeInsets.all(8),
            borderRadius: SmartCookRadius.lg,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: dobOptions.map((opt) {
                  final selected = _dobVisibility == opt.$1;
                  return ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    onTap: () => setState(() => _dobVisibility = opt.$1),
                    leading: SmartCookSvgIcon(
                      opt.$1 == 'hidden' ? 'lock' : 'calendar',
                      color: selected ? c.primary : c.textSecondary,
                      size: 20,
                    ),
                    title: Text(opt.$2, style: t.label),
                    subtitle: Text(opt.$3, style: t.bodySmall),
                    trailing: selected
                        ? SmartCookSvgIcon('check', color: c.primary, size: 18)
                        : null,
                  );
                }).toList(),
              ),
            ),
          ),

          const SizedBox(height: 18),
          const SectionTitle('Hiển thị & Khám phá'),
          const SizedBox(height: 10),
          SmartCookCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            borderRadius: SmartCookRadius.lg,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    activeTrackColor: c.primary,
                    value: _showZodiac,
                    title: Text('Hiển thị cung hoàng đạo', style: t.label),
                    subtitle: Text('Cho phép hiển thị thẻ cung hoàng đạo trên hồ sơ của bạn', style: t.bodySmall),
                    onChanged: (v) => setState(() => _showZodiac = v),
                  ),
                  Divider(height: 1, color: c.divider),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    activeTrackColor: c.primary,
                    value: _discoverable,
                    title: Text('Hiển thị trong Khám phá mọi người', style: t.label),
                    subtitle: Text('Cho phép người dùng khác tìm thấy và gợi ý kết nối với bạn', style: t.bodySmall),
                    onChanged: (v) => setState(() => _discoverable = v),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),
          SmartCookButton(
            label: 'Lưu quyền riêng tư',
            icon: 'check',
            loading: _saving,
            onPressed: _saving ? null : _savePrivacy,
          ),
        ],
      ),
    );
  }
}

class _PrivacyModeBtn extends StatelessWidget {
  const _PrivacyModeBtn({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? c.primarySoft : c.surfaceSecondary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? c.primary : Colors.transparent, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SmartCookSvgIcon(icon, size: 16, color: selected ? c.primaryDeep : c.textSecondary),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.label.copyWith(
                  fontSize: 13,
                  color: selected ? c.primaryDeep : c.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SmartCookCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        borderRadius: SmartCookRadius.md,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Center(
                child: SmartCookSvgIcon(icon, color: c.primary, size: 19),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.label.copyWith(fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: t.bodySmall.copyWith(fontSize: 11.5)),
                ],
              ),
            ),
            SmartCookSvgIcon('chevron', size: 17, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}
