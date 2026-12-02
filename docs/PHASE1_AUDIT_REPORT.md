# Phase 1 – Báo Cáo Audit Hệ Thống SmartCook

> Thời gian kiểm tra: 28/11/2026  
> Thư mục dự án: `D:\SmartCook` (`frontend/` + `backend/` + `docs/`)

---

## 1. Kiến trúc & Công nghệ hiện tại

- **Frontend:** Flutter (`smartcook`, `sdk: >=3.10.0 <4.0.0`), `flutter_svg`, `http`, `image_picker`, `intl`.
  - Quản lý trạng thái: `AppState` kế thừa `ChangeNotifier` (`lib/state/app_state.dart`).
  - Giao tiếp API: `ApiService` (`lib/services/api_service.dart`), cấu hình qua `--dart-define=API_BASE_URL=...`.
- **Backend:** Java 21 + Spring Boot `3.5.16` + Spring Data JPA + Flyway + `spring-security-crypto` (`BCryptPasswordEncoder`) + `mssql-jdbc`.
  - Xác thực phiên: `TokenAuthFilter` (`OncePerRequestFilter`) sử dụng SHA-256 hash lưu trong bảng `phien_dang_nhap`.
- **Database:** Microsoft SQL Server (`SmartCook`), Flyway migrations `V1`, `V2`, `V3`.

---

## 2. Kết quả Audit Font & Mã hóa UTF-8 (Ưu tiên cao)

### 2.1. Lỗi mã hóa UTF-8 (Double-encoded Mojibake)
Quét toàn bộ mã nguồn `.dart`, `.java`, `.sql`, `.yml`, `.xml`, `.md`:
- **`D:\SmartCook\frontend\lib\screens\community_screen.dart`**: Bị lỗi **double-encoded UTF-8** ở nhiều chuỗi tiếng Việt tại các dòng `20, 23-27, 50, 61, 75, 80, 92, 98, 130, 144, 191, 229, 265, 267, 276, 348, 373, 375, 390, 410, 422, 431` (ví dụ: `"Cá»™ng Ä‘á»“ng SmartCook"`, `"Ä Äƒng nháº­p"`, `"ðŸ ³"`).
- Các file Dart khác, Java controllers/entities và Flyway SQL (`V1`, `V2`, `V3`) đều là UTF-8 chuẩn (`NVARCHAR` có prefix `N'...'` trong `V3`), không bị lỗi mã hóa.
- Trong `ai_screen.dart` dòng 20 có chứa emoji `🧑‍🍳` và `community_screen.dart` dòng 92 có emoji bị lỗi mã hóa `ðŸ ³` → cần loại bỏ emoji khỏi UI.

### 2.2. Font chữ & Typography
- `pubspec.yaml` chưa khai báo `fonts:` và chưa có thư mục `assets/fonts/`.
- `app_theme.dart` đang dùng `fontFamily: 'Roboto'` mặc định, chưa có Typography System chuẩn hóa (`Display`, `Heading 1/2/3`, `Body Large/Medium/Small`, `Label`, `Caption`) và chưa đóng gói **Be Vietnam Pro** offline trong `assets/fonts/`.

---

## 3. Audit Màu sắc, Theme & Nhận diện thương hiệu

### 3.1. Màu sắc & Theme Engine
- `lib/core/app_theme.dart` chỉ có `AppColors` tĩnh (Light mode duy nhất: `forest: #145B46`, `canvas: #F7F8F4`, `orange: #E9A15B`, `red: #C75D4C`).
- Nhiều widget gán cứng `Colors.white`, `AppColors.canvas`, `Color(0xFFE5F1EB)`, `Color(0xFFFFF0DF)` trực tiếp thay vì lấy qua `Theme.of(context).colorScheme` / `SmartCookThemeExtension` tokens.
- Chưa có **Dark Theme** riêng biệt.
- Chưa có **Seasonal Theme Collection** (`Classic`, `Spring`, `Summer`, `Autumn`, `Winter`), chưa có `Light / Dark / System` mode và cơ chế lưu lựa chọn (`shared_preferences`).

### 3.2. Thương hiệu, Logo & App Icon
- Logo trong `onboarding_screen.dart` và `auth_screen.dart` hiện chỉ là chữ `'S'` trong ô vuông bo góc (`Container` với `Text('S')`), chưa sử dụng bộ logo SVG SmartCook hoàn chỉnh.
- `assets/icons/brand-mark.svg` đã có file cơ bản nhưng chưa tách thành hệ thống logo đầy đủ (đầy đủ / biểu tượng / nền sáng / nền tối / đơn sắc).
- Android `mipmap-*` hiện dùng icon launcher mặc định Flutter, chưa có Adaptive Icon (`mipmap-anydpi-v26/ic_launcher.xml`, `ic_launcher_foreground`, `ic_launcher_background`).

---

## 4. Audit Navigation, Splash & Phần mở đầu

- **Luồng khởi động hiện tại (`lib/main.dart`):**
  1. `WidgetsFlutterBinding.ensureInitialized()` -> `SmartCookApp`.
  2. `!appState.hasSeenOnboarding` -> `OnboardingScreen(onFinish: ...)`.
  3. `!appState.isLoggedIn` -> `AuthScreen(state: appState)`.
  4. `appState.isLoggedIn` -> `MainShell(state: appState)`.
  - **Kết luận bảo toàn:** Phải giữ nguyên `OnboardingScreen` (3 trang, `PageView`, dot indicator, logo mở đầu, animation hiện có) và thứ tự luồng khởi động `Onboarding -> Auth -> MainShell`.
- **Bottom Navigation (`lib/screens/main_shell.dart`):**
  - Đang dùng `Container` phẳng gắn đáy (`Border(top: ...)`), chưa phải thanh điều hướng dạng **viên thuốc (floating pill)** bo góc lớn với hiệu ứng nền selected trượt mượt (`AnimatedPositioned` / `AnimatedAlign` / `PageController`).
  - Cần đồng bộ khi bấm tab hoặc vuốt giữa các trang.

---

## 5. Audit Assets & Hình ảnh món ăn / nguyên liệu

- `assets/images/` hiện **chỉ có 1 file duy nhất**: `food_hero.png` (và rất nhiều file screenshot/XML tạm như `sc_*.png`, `ss_*.png`, `ui_*.xml` cần dọn dẹp).
- Toàn bộ 4 công thức mẫu trong `app_state.dart` và `V3__du_lieu_mau_cong_thuc.sql`, bài viết cộng đồng, màn hình nấu ăn đều dùng chung 1 ảnh `assets/images/food_hero.png`.
- Thiếu cấu trúc thư mục `assets/images/{branding,banners,recipes,ingredients,cooking_steps,community,avatars,themes}` và thiếu `ASSET_GUIDE.md`.
- `assets/icons/` đã có 42 file SVG nhưng `ScIcon` hiện render bằng map SVG inline tĩnh (`_paths`), chưa tích hợp đầy đủ danh sách icon theo chuẩn mới (`explore`, `meal-plan`, `ingredient`, `upload`, `image`, biến thể selected/unselected).

---

## 6. Audit Authentication & SMS OTP

- **Hiện trạng Frontend (`auth_screen.dart`, `app_state.dart`):**
  - Đăng nhập dùng email/mật khẩu (`demo@smartcook.local` / `SmartCook123!`).
  - Đăng ký (`RegisterScreen`) nhập Họ tên + Email + Mật khẩu → gọi `register` và **tự động đăng nhập thẳng vào `MainShell`** (chưa có Số điện thoại, chưa có SMS OTP, và vi phạm yêu cầu phải quay về Đăng nhập để người dùng đăng nhập thủ công sau khi đăng ký!).
- **Hiện trạng Backend (`AuthController.java`, `AuthService.java`, `TaiKhoan.java`, `V1`):**
  - Bảng `tai_khoan` chỉ có `id`, `ho_ten`, `email`, `mat_khau_hash`, `anh_dai_dien_url`, `ngay_tao`. Chưa có cột số điện thoại (`so_dien_thoai`), trạng thái xác thực SĐT (`da_xac_thuc_sdt`), bảng lưu mã OTP (`ma_xac_thuc_otp`) và bảng tùy chọn giao diện người dùng (`tuy_chon_nguoi_dung`).
  - Chưa có abstraction `SmsProvider` (eSMS / SpeedSMS / dev mode rõ ràng), chưa có OTP hashing/expiry/cooldown/rate-limit.

---

## 7. Audit Backend & Các màn hình chính

- **Backend đang hoạt động ổn định** ở cổng `8080`, health check `200 UP`, các endpoint hiện có (`/api/auth/*`, `/api/recipes/*`, `/api/fridge/items/*`, `/api/shopping/*`, `/api/community/*`, `/api/notifications/*`, `/api/ai/*`) hoạt động tốt → **bảo toàn toàn bộ API cũ**, chỉ mở rộng tương thích.
- **Màn hình cần thiết kế lại theo Design System thống nhất:**
  - `Home`, `Recipe & Detail`, `Fridge AI`, `Meal Planner`, `Shopping`, `Cooking Mode`, `AI Assistant`, `Community`, `Profile & Settings` (bổ sung màn hình `Cài đặt -> Giao diện -> Kho chủ đề` và `Chế độ Sáng/Tối/Hệ thống`).
  - Dọn dẹp các widget trùng lặp, chuẩn hóa bộ component `SmartCook*` (và giữ alias tương thích nếu cần).

---

## Kết luận Phase 1
Đã xác định chính xác toàn bộ nguyên nhân lỗi tiếng Việt, các khoảng trống về Design System, Theme Engine, SVG/Image Assets, Pill Bottom Navigation và luồng Đăng ký SMS OTP. Bắt đầu triển khai từ **Phase 2**.
