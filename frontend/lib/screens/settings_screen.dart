import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../core/kitchen_formatter.dart';
import '../core/zodiac_data.dart';
import '../models/app_models.dart';
import '../services/image_capture.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import '../widgets/server_connection_sheet.dart';
import '../widgets/smartcook_media_cache.dart';
import 'community_hub_sheets.dart';
import 'family_personalization_screen.dart';
import 'food_diary_screen.dart';
import 'health_profile_screen.dart';
import 'notifications_screen.dart';
import 'personal_data_screen.dart';
import 'theme_settings_screen.dart';
import 'zodiac_explorer_screen.dart';

/// Trang Cài đặt SmartCook theo phong cách danh sách nhóm gọn gàng (Facebook Settings)
/// kết hợp vật liệu Apple Liquid Glass đồng bộ chủ đề & Light/Dark Mode.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  int _sig = 0;

  int _computeSignature() {
    final s = widget.state;
    return Object.hash(
      s.displayName,
      s.effectiveMyProfile.avatarUrl,
      s.email,
      s.phoneNumber,
      s.phoneVerified,
      s.isVip,
      s.userExp,
      s.seasonalTheme.key,
      s.themePreference,
      s.motionEnabled,
      s.liquidGlassEnabled,
      s.smartNavEnabled,
      s.performanceMode,
      s.familyServingCount,
      s.unreadNotificationsCount,
      s.preferredPostPrivacy,
    );
  }

  @override
  void initState() {
    super.initState();
    _sig = _computeSignature();
    widget.state.addListener(_onChange);
  }

  void _onChange() {
    if (!mounted) return;
    final next = _computeSignature();
    if (next != _sig) {
      _sig = next;
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onChange);
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matchesSearch(String title, String subtitle, String keywords) {
    final q = KitchenFormatter.normalizeAscii(_searchQuery);
    if (q.isEmpty) return true;
    final haystack = KitchenFormatter.normalizeAscii('$title $subtitle $keywords');
    return haystack.contains(q);
  }

  Future<void> _openChangePasswordDialog(BuildContext outerCtx, AppState state) async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool showPass = false;
    bool saving = false;
    String? errorMsg;

    await SmartCookDialog.show<void>(
      context: outerCtx,
      icon: 'lock',
      title: 'Đổi mật khẩu',
      content: StatefulBuilder(
        builder: (ctx, setDlg) => Column(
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
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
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
          ],
        ),
      ),
    );
    currentCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  void _openSecurityOverviewDialog(BuildContext context, AppState state) {
    final c = context.scColors;
    final t = context.scText;
    final loginMethod = state.phoneVerified
        ? 'Mật khẩu (BCrypt) • Đã xác thực SMS OTP'
        : 'Email / Số điện thoại & Mật khẩu (BCrypt)';

    SmartCookDialog.show(
      context: context,
      title: 'Tài khoản & Bảo mật',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SecurityInfoLine(
            label: 'Email liên kết',
            value: state.email.isEmpty ? 'Chưa liên kết' : state.email,
          ),
          const SizedBox(height: 8),
          _SecurityInfoLine(
            label: 'Số điện thoại',
            value: state.phoneNumber == null || state.phoneNumber!.isEmpty
                ? 'Chưa liên kết'
                : state.phoneNumber!,
          ),
          const SizedBox(height: 8),
          _SecurityInfoLine(
            label: 'Xác thực SMS OTP',
            value: state.phoneVerified ? 'Đã xác thực' : 'Chưa xác thực',
            valueColor: state.phoneVerified ? c.success : c.textSecondary,
          ),
          const SizedBox(height: 8),
          _SecurityInfoLine(
            label: 'Phương thức đăng nhập',
            value: loginMethod,
          ),
          const SizedBox(height: 10),
          Text(
            'Phiên đăng nhập được bảo vệ bằng Bearer token ngẫu nhiên và mật khẩu mã hóa BCrypt trên máy chủ.',
            style: t.bodySmall,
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
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Đóng'),
        ),
      ],
    );
  }

  Future<void> _openServingsSheet(BuildContext context, AppState state) async {
    await SmartCookBottomSheet.show<void>(
      context: context,
      builder: (ctx) => _ServingsConfigSheet(state: state),
    );
  }

  void _openHelpCenterSheet(BuildContext context) {
    SmartCookBottomSheet.show<void>(
      context: context,
      builder: (_) => const _SmartCookInfoSheet(
        title: 'Hướng dẫn sử dụng SmartCook',
        icon: 'lightbulb',
        sections: [
          (
            'Quét tủ lạnh thông minh bằng AI',
            'Vào tab Tủ lạnh và chọn Quét AI để nhận diện nguyên liệu tươi hoặc sắp hết hạn, giúp gợi ý món ưu tiên nguyên liệu có sẵn.',
          ),
          (
            'Lập thực đơn & Khẩu phần gia đình',
            'Thiết lập số người ăn mặc định hoặc hồ sơ thành viên gia đình trong Cài đặt để SmartCook tự lọc dị ứng và quy đổi nguyên liệu hợp lý.',
          ),
          (
            'Chủ đề VIP, Liquid Glass & Tối ưu hiệu năng',
            'Mở Thư viện giao diện & Chủ đề để xem thử và mở khóa 36 chủ đề. Nếu máy cấu hình thấp, hãy bật Chế độ hiệu năng "Tiết kiệm" hoặc tắt chuyển động.',
          ),
          (
            'Quy định đổi tên hiển thị 7 ngày',
            'Để giữ nhận diện cộng đồng ổn định, tên hiển thị có thể cập nhật lại mỗi 7 ngày trong mục Thông tin cá nhân.',
          ),
        ],
      ),
    );
  }

  void _openTermsAndPrivacySheet(BuildContext context) {
    SmartCookBottomSheet.show<void>(
      context: context,
      builder: (_) => const _SmartCookInfoSheet(
        title: 'Điều khoản & Quyền riêng tư',
        icon: 'shield',
        sections: [
          (
            'Bảo vệ thông tin tài khoản',
            'Mật khẩu của bạn được mã hóa một chiều (BCrypt) trên máy chủ và phiên làm việc sử dụng Bearer token tách biệt cho từng lần đăng nhập.',
          ),
          (
            'Kiểm soát hiển thị cá nhân',
            'Bạn toàn quyền chọn đối tượng xem bài viết mặc định (Công khai / Chỉ mình tôi), ẩn hoặc hiện ngày sinh, cung hoàng đạo và khả năng tìm thấy trong Khám phá.',
          ),
          (
            'Dữ liệu sức khỏe & Gia đình',
            'Thông số BMI, mục tiêu cân nặng, dị ứng thực phẩm và ảnh quét tủ lạnh chỉ dùng để cá nhân hóa thực đơn và gợi ý món ăn trong tài khoản của bạn.',
          ),
          (
            'An toàn cộng đồng',
            'Bạn có thể chặn tài khoản khác, ẩn bài viết hoặc quản lý lại các bình luận cá nhân bất kỳ lúc nào trong mục Bảo mật & Quyền riêng tư.',
          ),
        ],
      ),
    );
  }

  void _openAboutDialog(BuildContext context, AppState state) {
    final c = context.scColors;
    SmartCookDialog.show(
      context: context,
      title: 'Phiên bản ứng dụng',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SecurityInfoLine(label: 'Ứng dụng', value: 'SmartCook'),
          const SizedBox(height: 8),
          const _SecurityInfoLine(label: 'Phiên bản', value: 'v1.0.0 (Build 1)'),
          const SizedBox(height: 8),
          _SecurityInfoLine(
            label: 'Trạng thái kết nối',
            value: state.demoMode ? 'Demo Mode (Ngoại tuyến)' : 'Connected API',
            valueColor: state.demoMode ? c.warning : c.success,
          ),
          if (!state.demoMode) ...[
            const SizedBox(height: 8),
            _SecurityInfoLine(label: 'Máy chủ Backend', value: state.serverUrl),
          ],
          const SizedBox(height: 8),
          _SecurityInfoLine(
            label: 'Chủ đề đang áp dụng',
            value: state.seasonalTheme.displayName,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            ServerConnectionSheet.show(context, state: state);
          },
          child: const Text('Đổi IP máy chủ'),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng')),
      ],
    );
  }

  void _confirmLogout(BuildContext context, AppState state) {
    final c = context.scColors;
    SmartCookDialog.show(
      context: context,
      title: 'Đăng xuất khỏi SmartCook?',
      content: const Text('Bạn có thể đăng nhập lại bất cứ lúc nào.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Ở lại'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            Navigator.of(context).popUntil((route) => route.isFirst);
            state.logout();
          },
          child: Text('Đăng xuất', style: TextStyle(color: c.error)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final state = widget.state;
    final profile = state.effectiveMyProfile;
    final isDarkNow = Theme.of(context).brightness == Brightness.dark;

    final hasCookingPrefs = state.hasFamilyPersonalization;
    final cookingSubtitle = hasCookingPrefs
        ? '${state.dietaryPreferences.likes.length} khẩu vị • ${state.allFamilyDiets.length} chế độ • ${state.allFamilyAllergies.length} dị ứng'
        : 'Khẩu vị yêu thích, chế độ ăn uống & nguyên liệu kiêng';

    final groups = <_SettingsGroupData>[
      _SettingsGroupData(
        title: 'Tài khoản',
        accentColor: c.primary,
        items: [
          _SettingsItemEntry.action(
            keywords: 'thong tin ca nhan anh dai dien anh bia doi ten ngay sinh cung hoang dao bio username',
            icon: 'user',
            accentColor: c.primary,
            title: 'Thông tin cá nhân',
            subtitle: 'Ảnh đại diện, ảnh bìa, tên hiển thị (7 ngày), @username & ngày sinh',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, PersonalInfoEditScreen(state: state)),
            ),
          ),
          _SettingsItemEntry.action(
            keywords: 'ho so suc khoe bmi can nang chieu cao van dong muc tieu che do an',
            icon: 'heart-pulse',
            accentColor: c.peach,
            title: 'Hồ sơ sức khỏe & BMI',
            subtitle: 'Chỉ số BMI, biểu đồ cân nặng, mức vận động & mục tiêu dinh dưỡng',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, HealthProfileScreen(state: state)),
            ),
          ),
          _SettingsItemEntry.action(
            keywords: 'nhat ky dinh duong calo protein carb chat beo bua an',
            icon: 'calendar',
            accentColor: c.teal,
            title: 'Nhật ký dinh dưỡng',
            subtitle: 'Theo dõi calo, protein, carb & chất béo đã nạp theo bữa',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, FoodDiaryScreen(state: state)),
            ),
          ),
        ],
      ),
      _SettingsGroupData(
        title: 'Trải nghiệm nấu ăn',
        accentColor: c.peach,
        items: [
          _SettingsItemEntry.action(
            keywords: 'so thich khau vi che do an uong nguyen lieu yeu thich di ung khong thich',
            icon: 'heart',
            accentColor: c.peach,
            title: 'Sở thích, khẩu vị & chế độ ăn',
            subtitle: cookingSubtitle,
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(
                context,
                FamilyPersonalizationScreen(state: state, initialTabIndex: 0),
              ),
            ),
          ),
          _SettingsItemEntry.action(
            keywords: 'thiet lap so luong nguoi an khau phan phan an thuc don',
            icon: 'serving',
            accentColor: c.honey,
            title: 'Thiết lập số lượng người ăn',
            subtitle: state.familyMembers.isEmpty
                ? 'Khẩu phần mặc định khi xem công thức & tạo thực đơn'
                : 'Đang đồng bộ theo ${state.familyMembers.length} thành viên gia đình',
            trailingBadge: '${state.familyServingCount} người',
            onTap: () => _openServingsSheet(context, state),
          ),
          _SettingsItemEntry.action(
            keywords: 'ho so thanh vien gia dinh tre em nguoi lon tuoi di ung',
            icon: 'community',
            accentColor: c.teal,
            title: 'Hồ sơ thành viên gia đình',
            subtitle: state.familyMembers.isEmpty
                ? 'Thêm thành viên để tự lọc món theo độ tuổi & dị ứng'
                : '${state.familyMembers.length} thành viên • Tự lọc món phù hợp cả nhà',
            trailingBadge: state.familyMembers.isNotEmpty ? '${state.familyMembers.length}' : null,
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(
                context,
                FamilyPersonalizationScreen(state: state, initialTabIndex: 1),
              ),
            ),
          ),
        ],
      ),
      _SettingsGroupData(
        title: 'Giao diện & Tùy chỉnh',
        accentColor: c.primary,
        items: [
          _SettingsItemEntry(
            keywords: 'che do hien thi sang toi he thong dark light theme',
            title: 'Chế độ sáng / tối',
            subtitle: 'Chọn giao diện Sáng, Tối hoặc tự động theo hệ thống',
            builder: (_, isFirst, isLast) => _ThemePreferenceRow(
              icon: isDarkNow ? 'moon' : 'sun',
              accentColor: c.honey,
              currentPreference: state.themePreference,
              onSelect: (pref) => state.setThemePreference(pref),
              isFirst: isFirst,
              isLast: isLast,
            ),
          ),
          _SettingsItemEntry.action(
            keywords: 'thu vien giao dien kho chu de vip challenge blackpink bts theme mau sac',
            icon: 'palette',
            accentColor: c.primary,
            title: 'Thư viện giao diện & Chủ đề',
            subtitle: '${state.seasonalTheme.displayName} • ${state.themePreference.label}',
            trailingBadge: '36 chủ đề',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, ThemeSettingsScreen(state: state)),
            ),
          ),
          _SettingsItemEntry.toggle(
            keywords: 'thanh dieu huong thong minh navigation menu duoi thuc don',
            icon: 'meal-plan',
            accentColor: c.teal,
            title: 'Thanh điều hướng thông minh',
            subtitle: 'Thu gọn chỉ hiện Thực đơn, chạm để mở 2 bên (tắt để luôn hiện 5 mục)',
            value: state.smartNavEnabled,
            onChanged: (v) => state.setSmartNavEnabled(v),
          ),
          _SettingsItemEntry.toggle(
            keywords: 'hieu ung chuyen dong chu de animation anh sao canh hoa den long',
            icon: 'spark',
            accentColor: c.peach,
            title: 'Hiệu ứng chuyển động chủ đề',
            subtitle: 'Bật/tắt chuyển động ánh sao, cánh hoa & đèn lồng VIP',
            value: state.motionEnabled,
            onChanged: (v) => state.setMotionEnabled(v),
          ),
          _SettingsItemEntry.toggle(
            keywords: 'hieu ung liquid glass kinh long trong suot apple',
            icon: 'explore',
            accentColor: c.primary,
            title: 'Hiệu ứng Liquid Glass',
            subtitle: 'Trải nghiệm giao diện kính lỏng với hiệu ứng trong suốt, chiều sâu và phản chiếu ánh sáng hiện đại.',
            value: state.liquidGlassEnabled,
            onChanged: (v) => state.setLiquidGlassEnabled(v),
          ),
          _SettingsItemEntry.action(
            keywords: 'che do hieu nang binh thuong tiet kiem android capacitor muot',
            icon: 'scale',
            accentColor: c.olive,
            title: 'Chế độ hiệu năng',
            subtitle: 'Chuyển Bình thường / Tiết kiệm cho Android & thiết bị cấu hình thấp',
            trailingPill: state.performanceMode.label,
            trailingPillActive: state.performanceMode == SmartCookPerformanceMode.powerSaver,
            showChevron: false,
            onTap: () => state.setPerformanceMode(
              state.performanceMode == SmartCookPerformanceMode.normal
                  ? SmartCookPerformanceMode.powerSaver
                  : SmartCookPerformanceMode.normal,
            ),
          ),
        ],
      ),
      _SettingsGroupData(
        title: 'Bảo mật & Quyền riêng tư',
        accentColor: c.olive,
        items: [
          _SettingsItemEntry.action(
            keywords: 'tai khoan bao mat phuong thuc dang nhap email so dien thoai sms otp',
            icon: 'shield',
            accentColor: c.primary,
            title: 'Tài khoản và bảo mật',
            subtitle: state.phoneVerified
                ? 'Đã xác thực SMS OTP • Phương thức đăng nhập & phiên an toàn'
                : 'Email, số điện thoại & phương thức đăng nhập',
            onTap: () => _openSecurityOverviewDialog(context, state),
          ),
          _SettingsItemEntry.action(
            keywords: 'doi mat khau password bao mat',
            icon: 'lock',
            accentColor: c.olive,
            title: 'Đổi mật khẩu',
            subtitle: 'Cập nhật mật khẩu mới tối thiểu 8 ký tự cho tài khoản',
            onTap: () => _openChangePasswordDialog(context, state),
          ),
          _SettingsItemEntry.action(
            keywords: 'quyen rieng tu bai viet mac dinh ngay sinh cung hoang dao kham pha',
            icon: 'eye',
            accentColor: c.teal,
            title: 'Quyền riêng tư',
            subtitle: 'Mặc định: ${state.preferredPostPrivacy} • Ngày sinh, cung hoàng đạo & gợi ý',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, PrivacySettingsScreen(state: state)),
            ),
          ),
          _SettingsItemEntry.action(
            keywords: 'quan ly du lieu ca nhan bai viet da luu cong thuc yeu thich tu lanh',
            icon: 'bookmark',
            accentColor: c.honey,
            title: 'Quản lý dữ liệu cá nhân',
            subtitle:
                '${state.savedPosts.length} bài viết đã lưu • ${state.savedRecipes.length} công thức • ${state.fridgeItems.length} nguyên liệu',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, PersonalDataScreen(state: state)),
            ),
          ),
          _SettingsItemEntry.action(
            keywords: 'quan ly bai viet binh luan bai an kiem duyet quyen rieng tu',
            icon: 'comment',
            accentColor: c.peach,
            title: 'Quản lý bài viết, bình luận & bài ẩn',
            subtitle: 'Chỉnh quyền riêng tư, xóa bài/bình luận hoặc khôi phục bài đã ẩn',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, PersonalSafetyModerationScreen(state: state)),
            ),
          ),
          _SettingsItemEntry.action(
            keywords: 'nguoi dung da chan block tai khoan',
            icon: 'close',
            accentColor: c.error,
            title: 'Người dùng đã chặn',
            subtitle: 'Quản lý danh sách tài khoản đã chặn',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, BlockedUsersScreen(state: state)),
            ),
          ),
        ],
      ),
      _SettingsGroupData(
        title: 'Thông báo',
        accentColor: c.honey,
        items: [
          _SettingsItemEntry.action(
            keywords: 'thong bao hop thu nhac nho han su dung nguyen lieu goi y mon an cong dong',
            icon: 'bell',
            accentColor: c.honey,
            title: 'Thông báo cá nhân',
            subtitle: 'Hạn sử dụng nguyên liệu, gợi ý bữa ăn & tương tác cộng đồng',
            trailingBadge: state.unreadNotificationsCount > 0
                ? '${state.unreadNotificationsCount} mới'
                : null,
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, NotificationsScreen(state: state)),
            ),
          ),
          _SettingsItemEntry.action(
            keywords: 'quan ly loai thong bao tuy chinh nhac lich cam xuc binh luan',
            icon: 'filter',
            accentColor: c.primary,
            title: 'Quản lý loại thông báo',
            subtitle: 'Bật/tắt thông báo cảm xúc, bình luận, hạn dùng & lịch thực đơn',
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, NotificationSettingsScreen(state: state)),
            ),
          ),
        ],
      ),
      _SettingsGroupData(
        title: 'Hỗ trợ & Thông tin',
        accentColor: c.teal,
        items: [
          _SettingsItemEntry.action(
            keywords: 'huong dan su dung trung tam tro giup ai quet tu lanh thuc don',
            icon: 'lightbulb',
            accentColor: c.teal,
            title: 'Hướng dẫn sử dụng SmartCook',
            subtitle: 'Mẹo quét tủ lạnh AI, lập thực đơn & tối ưu hiệu năng thiết bị',
            onTap: () => _openHelpCenterSheet(context),
          ),
          _SettingsItemEntry.action(
            keywords: 'dieu khoan su dung chinh sach quyen rieng tu bao mat',
            icon: 'recipe',
            accentColor: c.olive,
            title: 'Điều khoản & Chính sách quyền riêng tư',
            subtitle: 'Cam kết bảo vệ dữ liệu tài khoản, ảnh tủ lạnh & bài viết cá nhân',
            onTap: () => _openTermsAndPrivacySheet(context),
          ),
          _SettingsItemEntry.action(
            keywords: 'may chu ket noi server ip zerotier lan wifi dong bo',
            icon: 'globe',
            accentColor: state.demoMode ? c.warning : c.success,
            title: 'Máy chủ & Đồng bộ (ZeroTier / LAN)',
            subtitle: state.demoMode
                ? 'Chưa kết nối Backend • Chạm để nhập IP ZeroTier'
                : 'Đang kết nối: ${state.serverUrl}',
            trailingBadge: state.demoMode ? 'Demo' : 'Live',
            onTap: () => ServerConnectionSheet.show(context, state: state),
          ),
          _SettingsItemEntry.action(
            keywords: 'phien ban ung dung smartcook version ket noi api demo',
            icon: 'star',
            accentColor: c.primary,
            title: 'Phiên bản ứng dụng',
            subtitle: state.demoMode
                ? 'SmartCook v1.0.0 • Demo Mode (ngoại tuyến)'
                : 'SmartCook v1.0.0 • Đã kết nối máy chủ API',
            trailingBadge: 'v1.0.0',
            onTap: () => _openAboutDialog(context, state),
          ),
        ],
      ),
    ];

    final filteredGroups = groups
        .map((g) {
          final visibleItems = g.items
              .where((item) => _matchesSearch(item.title, item.subtitle, item.keywords))
              .toList();
          return (group: g, items: visibleItems);
        })
        .where((pair) => pair.items.isNotEmpty)
        .toList();

    final accountSub = <String>[
      if (profile.username != null && profile.username!.trim().isNotEmpty)
        '@${profile.username!.trim()}',
      if (state.email.isNotEmpty)
        state.email
      else if (state.phoneNumber != null && state.phoneNumber!.isNotEmpty)
        state.phoneNumber!,
    ].join(' • ');

    return DecorativeScaffold(
      decorationOpacity: 0.72,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                // Header kính lỏng đồng nhất (tránh lặp tiêu đề)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: LiquidGlassBox(
                    level: LiquidGlassLevel.standard,
                    borderRadius: BorderRadius.circular(20),
                    padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Quay lại',
                          onPressed: () => Navigator.pop(context),
                          icon: const SmartCookSvgIcon('back', size: 20),
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cài đặt',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.h1.copyWith(fontSize: 21),
                              ),
                              Text(
                                'Tùy chỉnh SmartCook theo thói quen của bạn',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.caption,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tooltip(
                          message: 'Thông tin cá nhân',
                          child: SmartCookAvatar(
                            name: profile.fullName,
                            imagePath: profile.avatarUrl,
                            size: 38,
                            radius: 13,
                            onTap: () => Navigator.push(
                              context,
                              smartCookPageRoute(
                                context,
                                PersonalInfoEditScreen(state: state),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      // Thanh tìm kiếm cài đặt (Subtle Glass Pill)
                      _SettingsSearchField(
                        controller: _searchCtrl,
                        onChanged: (val) => setState(() => _searchQuery = val),
                        onClear: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      ),
                      const SizedBox(height: 14),

                      // Thẻ tóm tắt tài khoản đầu trang (tương tự Account Center của Facebook)
                      if (_searchQuery.trim().isEmpty) ...[
                        LiquidGlassBox(
                          level: LiquidGlassLevel.standard,
                          borderRadius: BorderRadius.circular(18),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          onTap: () => Navigator.push(
                            context,
                            smartCookPageRoute(context, PersonalInfoEditScreen(state: state)),
                          ),
                          child: Row(
                            children: [
                              SmartCookAvatar(
                                name: profile.fullName,
                                imagePath: profile.avatarUrl,
                                size: 48,
                                radius: 15,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            profile.fullName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.label.copyWith(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (state.phoneVerified) ...[
                                          const SizedBox(width: 6),
                                          SmartCookSvgIcon(
                                            'badge-check',
                                            size: 15,
                                            color: c.primary,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                    accountSub.isEmpty
                                        ? 'Tài khoản SmartCook của bạn'
                                        : accountSub,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.bodySmall.copyWith(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: c.primarySoft,
                                  borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                                ),
                                child: Text(
                                  'Hồ sơ',
                                  style: t.caption.copyWith(
                                    color: c.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              SmartCookSvgIcon('chevron', size: 16, color: c.textSecondary),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],

                      if (filteredGroups.isEmpty)
                        SmartCookEmptyState(
                          icon: 'search',
                          title: 'Không tìm thấy mục phù hợp',
                          description:
                              'Thử tìm với từ khóa khác như "mật khẩu", "chủ đề", "kính lỏng", "dị ứng" hoặc "thông báo".',
                          actionLabel: 'Xóa tìm kiếm',
                          onAction: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      else ...[
                        for (int gi = 0; gi < filteredGroups.length; gi++) ...[
                          _SettingsSectionHeader(
                            title: filteredGroups[gi].group.title,
                            accentColor: filteredGroups[gi].group.accentColor,
                          ),
                          const SizedBox(height: 8),
                          _SettingsGroupCard(
                            children: [
                              for (int ii = 0; ii < filteredGroups[gi].items.length; ii++) ...[
                                filteredGroups[gi].items[ii].buildRow(
                                  ii == 0,
                                  ii == filteredGroups[gi].items.length - 1,
                                ),
                                if (ii < filteredGroups[gi].items.length - 1)
                                  Divider(
                                    height: 1,
                                    thickness: 0.75,
                                    indent: 62,
                                    endIndent: 14,
                                    color: c.divider.withValues(alpha: c.isDark ? 0.55 : 0.72),
                                  ),
                              ],
                            ],
                          ),
                          if (gi < filteredGroups.length - 1)
                            const SizedBox(height: 18),
                        ],
                        const SizedBox(height: 22),
                        LiquidGlassBox(
                          level: LiquidGlassLevel.standard,
                          useBackdropFilter: false,
                          borderRadius: BorderRadius.circular(18),
                          borderColor: c.error.withValues(alpha: c.isDark ? 0.42 : 0.28),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          onTap: () => _confirmLogout(context, state),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SmartCookSvgIcon('close', size: 18, color: c.error),
                              const SizedBox(width: 8),
                              Text(
                                'Đăng xuất',
                                style: t.label.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: c.error,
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
              ],
            ),
          ),
        ),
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

    final action = await SmartCookBottomSheet.show<String>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 14),
      builder: (ctx) => Column(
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

    final confirmedNewName = await SmartCookDialog.show<String>(
      context: context,
      icon: 'edit',
      title: 'Đổi tên hiển thị',
      content: Builder(
        builder: (ctx) {
          final c = ctx.scColors;
          final t = ctx.scText;
          return Column(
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
          );
        },
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng')),
        if (!locked)
          ListenableBuilder(
            listenable: renameCtrl,
            builder: (ctx, __) {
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
    renameCtrl.dispose();

    if (confirmedNewName == null || !mounted) return;

    // Hộp thoại xác nhận bắt buộc trước khi đổi tên 7 ngày
    final ok = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'badge-check',
      title: 'Xác nhận thay đổi tên?',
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
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Xác nhận đổi tên'),
        ),
      ],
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
                          ? Image.memory(
                              _newCoverBytes!,
                              cacheWidth: 960,
                              fit: BoxFit.cover,
                            )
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
                                cacheWidth: 180,
                                cacheHeight: 180,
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

class _SettingsGroupData {
  const _SettingsGroupData({
    required this.title,
    required this.accentColor,
    required this.items,
  });

  final String title;
  final Color accentColor;
  final List<_SettingsItemEntry> items;
}

class _SettingsItemEntry {
  const _SettingsItemEntry({
    required this.title,
    required this.subtitle,
    required this.keywords,
    required this.builder,
  });

  factory _SettingsItemEntry.action({
    required String icon,
    required Color accentColor,
    required String title,
    required String subtitle,
    required String keywords,
    required VoidCallback onTap,
    String? trailingBadge,
    String? trailingPill,
    bool trailingPillActive = false,
    bool showChevron = true,
  }) =>
      _SettingsItemEntry(
        title: title,
        subtitle: subtitle,
        keywords: keywords,
        builder: (item, isFirst, isLast) => _SettingsActionRow(
          icon: icon,
          accentColor: accentColor,
          title: item.title,
          subtitle: item.subtitle,
          trailingBadge: trailingBadge,
          trailingPill: trailingPill,
          trailingPillActive: trailingPillActive,
          showChevron: showChevron,
          isFirst: isFirst,
          isLast: isLast,
          onTap: onTap,
        ),
      );

  factory _SettingsItemEntry.toggle({
    required String icon,
    required Color accentColor,
    required String title,
    required String subtitle,
    required String keywords,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) =>
      _SettingsItemEntry(
        title: title,
        subtitle: subtitle,
        keywords: keywords,
        builder: (item, isFirst, isLast) => _SettingsSwitchRow(
          icon: icon,
          accentColor: accentColor,
          title: item.title,
          subtitle: item.subtitle,
          value: value,
          onChanged: onChanged,
          isFirst: isFirst,
          isLast: isLast,
        ),
      );

  final String title;
  final String subtitle;
  final String keywords;
  final Widget Function(_SettingsItemEntry item, bool isFirst, bool isLast) builder;

  Widget buildRow(bool isFirst, bool isLast) => builder(this, isFirst, isLast);
}

class _SettingsSearchField extends StatelessWidget {
  const _SettingsSearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return LiquidGlassBox(
      level: LiquidGlassLevel.subtle,
      borderRadius: BorderRadius.circular(SmartCookRadius.pill),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      height: 46,
      child: Material(
        type: MaterialType.transparency,
        child: Row(
          children: [
            SmartCookSvgIcon('search', size: 18, color: c.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                autocorrect: false,
                enableSuggestions: false,
                style: t.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'Tìm nhanh cài đặt...',
                  hintStyle: t.bodyMedium.copyWith(color: c.textSecondary),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (controller.text.isNotEmpty)
              IconButton(
                tooltip: 'Xóa tìm kiếm',
                visualDensity: VisualDensity.compact,
                onPressed: onClear,
                icon: SmartCookSvgIcon('close', size: 16, color: c.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSectionHeader extends StatelessWidget {
  const _SettingsSectionHeader({
    required this.title,
    required this.accentColor,
  });

  final String title;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 3.5,
            height: 17,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.h3.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassBox(
      level: LiquidGlassLevel.standard,
      borderRadius: BorderRadius.circular(18),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: children,
          ),
        ),
      ),
    );
  }
}

class _SettingsIconBadge extends StatelessWidget {
  const _SettingsIconBadge({
    required this.icon,
    required this.accentColor,
  });

  final String icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: c.isDark ? 0.20 : 0.13),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: accentColor.withValues(alpha: c.isDark ? 0.28 : 0.18),
          width: 0.8,
        ),
      ),
      child: Center(
        child: SmartCookSvgIcon(icon, color: accentColor, size: 18.5),
      ),
    );
  }
}

BorderRadius _rowBorderRadius(bool isFirst, bool isLast) => BorderRadius.vertical(
      top: isFirst ? const Radius.circular(18) : Radius.zero,
      bottom: isLast ? const Radius.circular(18) : Radius.zero,
    );

class _SettingsActionRow extends StatelessWidget {
  const _SettingsActionRow({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.isFirst,
    required this.isLast,
    this.trailingBadge,
    this.trailingPill,
    this.trailingPillActive = false,
    this.showChevron = true,
  });

  final String icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isFirst;
  final bool isLast;
  final String? trailingBadge;
  final String? trailingPill;
  final bool trailingPillActive;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return InkWell(
      onTap: onTap,
      borderRadius: _rowBorderRadius(isFirst, isLast),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            _SettingsIconBadge(icon: icon, accentColor: accentColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.label.copyWith(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall.copyWith(fontSize: 11.8),
                  ),
                ],
              ),
            ),
            if (trailingBadge != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: c.isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                ),
                child: Text(
                  trailingBadge!,
                  style: t.caption.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
            if (trailingPill != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: trailingPillActive ? c.primary : c.surfaceSecondary,
                  borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                  border: Border.all(
                    color: trailingPillActive ? c.primary : c.divider,
                  ),
                ),
                child: Text(
                  trailingPill!,
                  style: t.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: trailingPillActive ? c.buttonPrimaryFg : c.textPrimary,
                  ),
                ),
              ),
            ],
            if (showChevron) ...[
              const SizedBox(width: 6),
              SmartCookSvgIcon('chevron', size: 16, color: c.textSecondary),
            ],
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.isFirst,
    required this.isLast,
  });

  final String icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: _rowBorderRadius(isFirst, isLast),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            _SettingsIconBadge(icon: icon, accentColor: accentColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.label.copyWith(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall.copyWith(fontSize: 11.8),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(
              value: value,
              activeTrackColor: c.primary,
              activeThumbColor: c.buttonPrimaryFg,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemePreferenceRow extends StatelessWidget {
  const _ThemePreferenceRow({
    required this.icon,
    required this.accentColor,
    required this.currentPreference,
    required this.onSelect,
    required this.isFirst,
    required this.isLast,
  });

  final String icon;
  final Color accentColor;
  final SmartCookThemePreference currentPreference;
  final ValueChanged<SmartCookThemePreference> onSelect;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SettingsIconBadge(icon: icon, accentColor: accentColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chế độ sáng / tối',
                      style: t.label.copyWith(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Chọn giao diện Sáng, Tối hoặc tự động theo hệ thống',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall.copyWith(fontSize: 11.8),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(3.5),
            decoration: BoxDecoration(
              color: c.surfaceSecondary.withValues(alpha: c.isDark ? 0.68 : 0.85),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: c.divider.withValues(alpha: c.isDark ? 0.5 : 0.7),
                width: 0.8,
              ),
            ),
            child: Row(
              children: SmartCookThemePreference.values.map((pref) {
                final selected = currentPreference == pref;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => onSelect(pref),
                    child: AnimatedContainer(
                      duration: motion.ms(180),
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: selected ? c.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: c.isDark ? 0.24 : 0.06,
                                  ),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        pref.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
        ],
      ),
    );
  }
}

class _SecurityInfoLine extends StatelessWidget {
  const _SecurityInfoLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 124,
          child: Text(label, style: t.bodySmall),
        ),
        Expanded(
          child: Text(
            value,
            style: t.label.copyWith(
              color: valueColor ?? c.textPrimary,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

class _ServingsConfigSheet extends StatefulWidget {
  const _ServingsConfigSheet({required this.state});
  final AppState state;

  @override
  State<_ServingsConfigSheet> createState() => _ServingsConfigSheetState();
}

class _ServingsConfigSheetState extends State<_ServingsConfigSheet> {
  late int _count;

  @override
  void initState() {
    super.initState();
    _count = widget.state.familyServingCount;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final state = widget.state;
    final syncedToFamily = state.familyMembers.isNotEmpty;
    final maxH = MediaQuery.sizeOf(context).height * 0.85;

    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 680, maxHeight: maxH),
        child: LiquidGlassBox(
          level: LiquidGlassLevel.modal,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SafeArea(
            top: false,
            child: Material(
              type: MaterialType.transparency,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: c.divider,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _SettingsIconBadge(icon: 'serving', accentColor: c.honey),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Số lượng người ăn mặc định', style: t.h3),
                              Text(
                                syncedToFamily
                                    ? 'Đang tự động tính theo ${state.familyMembers.length} thành viên gia đình'
                                    : 'Áp dụng khi mở chi tiết món và tạo thực đơn mới',
                                style: t.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    LiquidGlassBox(
                      level: LiquidGlassLevel.subtle,
                      useBackdropFilter: false,
                      borderRadius: BorderRadius.circular(16),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Khẩu phần bữa ăn',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.label.copyWith(fontSize: 13.5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Giảm số người',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                            onPressed: (!syncedToFamily && _count > 1)
                                ? () => setState(() => _count -= 1)
                                : null,
                            icon: const SmartCookSvgIcon('minus', size: 17),
                          ),
                          Container(
                            constraints: const BoxConstraints(minWidth: 68),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: c.primarySoft,
                              borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                            ),
                            child: Text(
                              '$_count người',
                              textAlign: TextAlign.center,
                              style: t.label.copyWith(color: c.primary, fontSize: 12.5),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Tăng số người',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                            onPressed: (!syncedToFamily && _count < 12)
                                ? () => setState(() => _count += 1)
                                : null,
                            icon: const SmartCookSvgIcon('plus', size: 17),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (!syncedToFamily)
                      SmartCookButton(
                        label: 'Lưu số người ăn ($_count người)',
                        icon: 'check',
                        onPressed: () async {
                          await state.setDefaultServings(_count);
                          if (!context.mounted) return;
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Đã đặt khẩu phần mặc định $_count người ăn.')),
                          );
                        },
                      )
                    else
                      Text(
                        'Bạn đã thiết lập hồ sơ thành viên gia đình nên khẩu phần được tự động tính theo số thành viên.',
                        style: t.bodySmall,
                      ),
                    const SizedBox(height: 10),
                    SmartCookButton(
                      label: syncedToFamily
                          ? 'Quản lý thành viên gia đình (${state.familyMembers.length})'
                          : 'Thiết lập hồ sơ thành viên gia đình',
                      secondary: true,
                      icon: 'community',
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          smartCookPageRoute(
                            context,
                            FamilyPersonalizationScreen(state: state, initialTabIndex: 1),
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
    );
  }
}

class _SmartCookInfoSheet extends StatelessWidget {
  const _SmartCookInfoSheet({
    required this.title,
    required this.icon,
    required this.sections,
  });

  final String title;
  final String icon;
  final List<(String heading, String body)> sections;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final maxH = MediaQuery.sizeOf(context).height * 0.78;
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 680, maxHeight: maxH),
        child: LiquidGlassBox(
          level: LiquidGlassLevel.modal,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.divider,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _SettingsIconBadge(icon: icon, accentColor: c.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(title, style: t.h3)),
                  ],
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: sections.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final sec = sections[idx];
                      return LiquidGlassBox(
                        level: LiquidGlassLevel.subtle,
                        useBackdropFilter: false,
                        borderRadius: BorderRadius.circular(14),
                        padding: const EdgeInsets.all(13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(sec.$1, style: t.label.copyWith(fontSize: 13.5)),
                            const SizedBox(height: 4),
                            Text(sec.$2, style: t.bodySmall),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                SmartCookButton(
                  label: 'Đóng',
                  secondary: true,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
