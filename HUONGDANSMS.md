# Hướng dẫn chi tiết quy trình SMS OTP & Giải thích thư viện `pubspec.yaml`

Tài liệu này giải thích toàn bộ **cơ chế gửi/nhận/xác thực mã SMS OTP** trong SmartCook và làm rõ **các thư viện `pub.dev` đang dùng trong `frontend/pubspec.yaml`** (nằm ở đâu, phiên bản mấy chấm, và lý do lựa chọn).

---

## PHẦN 1: Toàn bộ quy trình để nhận & xác thực mã SMS OTP

Hệ thống không cho ứng dụng điện thoại tự gửi SMS trực tiếp (vì mất an toàn và không chạy được trên Web/máy ảo), mà toàn bộ luồng gửi và kiểm tra OTP đi qua **Backend Spring Boot** kết hợp **Android SMS Gateway (SMSGate)** và **SQL Server**.

### 1.1. Sơ đồ luồng hoạt động End-to-End

```mermaid
sequenceDiagram
    actor User as Người dùng (App SmartCook)
    participant App as Flutter (RegisterScreen / OtpScreen)
    participant API as Spring Boot (AuthController / AuthService)
    participant OTP as OtpService (HMAC-SHA256)
    participant GW as AndroidSmsGatewayClient
    participant PhoneGW as App SMSGate (Điện thoại gắn SIM)
    participant Carrier as Nhà mạng VN (Viettel/Mobi/Vina...)
    participant DB as SQL Server (ma_xac_thuc_otp, tai_khoan)

    User->>App: 1. Nhập Họ tên, SĐT, Mật khẩu -> Bấm "Nhận mã xác thực SMS"
    App->>API: 2. POST /api/auth/register/request-otp (JSON qua gói http)
    API->>API: 3. Kiểm tra dữ liệu hợp lệ & SĐT/Email chưa đăng ký
    API->>OTP: 4. Kiểm tra cooldown 60s & giới hạn 5 lần/60 phút
    OTP->>OTP: 5. Dùng SecureRandom sinh mã OTP 6 chữ số
    OTP->>GW: 6. Chuyển SĐT sang +84... & đóng gói JSON
    GW->>PhoneGW: 7. POST /messages (Basic Auth) tới IP:8080 qua Wi-Fi/Cloud
    PhoneGW->>Carrier: 8. Gọi Android SmsManager gửi SMS thật bằng SIM
    Carrier-->>User: 9. Điện thoại nhận tin nhắn SMS chứa mã 6 số
    OTP->>DB: 10. Vô hiệu hóa mã cũ & lưu HMAC-SHA256(OTP) + hạn 5 phút
    API-->>App: 11. Trả 200 OK (SĐT che bớt, thời gian đếm ngược)
    User->>App: 12. Nhập 6 chữ số từ tin nhắn -> Bấm "Xác thực & Hoàn tất"
    App->>API: 13. POST /api/auth/register/verify-otp
    API->>OTP: 14. Tính lại HMAC-SHA256 & so sánh MessageDigest.isEqual
    OTP->>DB: 15. Đánh dấu da_su_dung = 1 (hoặc tăng so_lan_thu nếu sai)
    API->>DB: 16. Tạo tài khoản mới (BCrypt password, da_xac_thuc_sdt = 1)
    API-->>App: 17. Trả 201 Created -> Quay về màn Đăng nhập (không auto-login)
```

### 1.2. Giải thích từng bước cụ thể

1. **Bước 1 — Nhập thông tin ở Flutter (`frontend/lib/screens/auth_screen.dart`):**
   - Người dùng mở màn **Đăng ký qua SMS** (`RegisterScreen`), nhập Họ tên, SĐT Việt Nam (`0...`, `+84...`, `84...`), Email (không bắt buộc), Mật khẩu (≥ 8 ký tự) và tích đồng ý điều khoản.
   - `AppState.requestPhoneRegistrationOtp()` chuẩn hóa sơ bộ SĐT và gọi `ApiService.requestRegistrationOtp()` gửi `POST` tới `/api/auth/register/request-otp`.

2. **Bước 2 — Kiểm tra điều kiện & chống spam tại Backend (`AuthService.java`, `OtpService.java`):**
   - Backend chuẩn hóa số điện thoại về dạng `0xxxxxxxxx` bằng biểu thức chính quy `^(0|\+84|84)(3|5|7|8|9)\d{8}$`.
   - Kiểm tra bảng `tai_khoan`: nếu SĐT (hoặc Email) đã có tài khoản thì trả lỗi `409 Conflict` ngay, không tốn lượt gửi SMS.
   - Kiểm tra bảng `ma_xac_thuc_otp`:
     - **Cooldown:** Mỗi lần gửi cách nhau tối thiểu **60 giây** (gửi sớm hơn trả `429 Too Many Requests`).
     - **Rate-limit:** Tối đa **5 lần gửi trong 60 phút** cho cùng một SĐT.

3. **Bước 3 — Sinh mã OTP & gọi Android SMS Gateway (`AndroidSmsGatewayClient.java`):**
   - Backend dùng `java.security.SecureRandom` sinh mã ngẫu nhiên gồm **6 chữ số** (`000000`–`999999`).
   - Chuyển SĐT nội địa `0932865494` sang chuẩn quốc tế **E.164** `+84932865494`.
   - Backend gọi HTTP `POST` tới ứng dụng **SMSGate** đang chạy trên điện thoại Android gắn SIM (cấu hình trong `backend/.env` qua `SMS_GATEWAY_URL`, `SMS_GATEWAY_USERNAME`, `SMS_GATEWAY_PASSWORD`), gửi JSON:
     ```json
     {
       "phoneNumbers": ["+84932865494"],
       "textMessage": {
         "text": "Ma xac thuc SmartCook cua ban la XXXXXX. Hieu luc 5 phut."
       }
     }
     ```
   - **Vì sao gọi SMS trước khi lưu DB?** Nếu điện thoại Gateway tắt, mất mạng hoặc sai mật khẩu, Backend ném lỗi `502`/`503` ngay và **không** vô hiệu hóa mã OTP cũ hay lưu mã mới vào DB.

4. **Bước 4 — Điện thoại Gateway phát tin nhắn SMS thật qua nhà mạng:**
   - App **SMSGate** trên máy Android nhận yêu cầu HTTP và gọi API gửi tin nhắn hệ thống (`android.permission.SEND_SMS`) để **SIM vật lý trong máy** nhắn tin SMS thật qua trạm sóng nhà mạng đến đúng SĐT của người đăng ký.
   - *(Lưu ý kỹ thuật: Trên Android 13/14/15+, nếu cài SMSGate bằng file `.apk` ngoài CH Play, nút cấp quyền SMS có thể bị khóa bởi tính năng "Cài đặt bị hạn chế / Restricted Settings". Cần vào **Thông tin ứng dụng → dấu 3 chấm (⋮) góc trên phải → Cho phép cài đặt bị hạn chế** hoặc mở khóa qua `adb shell appops set me.capcom.smsgateway ACCESS_RESTRICTED_SETTINGS allow` + `pm grant ... SEND_SMS` thì máy mới phát tin nhắn được).*

5. **Bước 5 — Lưu băm OTP an toàn vào SQL Server (`MaXacThucOtp.java`):**
   - Sau khi Gateway nhận lệnh thành công (trả về mã tham chiếu `id` và `state`), Backend mới đánh dấu các mã OTP cũ chưa dùng thành hết hiệu lực (`da_su_dung = 1`), và lưu bản ghi mới vào bảng `ma_xac_thuc_otp`:
     - Mã OTP **không bao giờ lưu dạng số thô** mà được băm bằng **`HMAC-SHA256`** với khóa bí mật `OTP_HMAC_SECRET` trên server (`phone:REGISTER:otpCode`).
     - Lưu thời hạn 5 phút (`het_han_luc`), tên nhà cung cấp (`nha_cung_cap`), mã tham chiếu SMS (`ma_tham_chieu_sms`) và trạng thái (`trang_thai_gui`).

6. **Bước 6 — Nhập OTP trên app & kích hoạt tài khoản (`OtpVerificationScreen` → `/api/auth/register/verify-otp`):**
   - Người dùng nhận SMS trên điện thoại cá nhân, nhập 6 số vào ô xác thực trên app (có bộ đếm ngược 5 phút và nút gửi lại sau 60s).
   - Backend nhận OTP, băm lại bằng `HMAC-SHA256` và so sánh hằng thời gian (`MessageDigest.isEqual`) để chống timing attack:
     - **Nếu sai:** tăng `so_lan_thu` (kể cả khi ném HTTP 400 nhờ `noRollbackFor = ResponseStatusException.class`); sai đủ **5 lần** tự khóa mã (`da_su_dung = 1`, trả `429`).
     - **Nếu đúng & còn hạn:** đánh dấu `da_su_dung = 1`, mã hóa mật khẩu bằng **BCrypt**, tạo dòng mới trong bảng `tai_khoan` với `da_xac_thuc_sdt = 1`, rồi trả về `201 Created`.
   - **Không tự động đăng nhập:** App hiện thông báo thành công và quay lại màn hình Đăng nhập, tự điền sẵn SĐT để người dùng nhập mật khẩu đăng nhập lại từ đầu.

---

## PHẦN 2: Giải thích về các thư viện trong `frontend/pubspec.yaml`

### 2.1. Ở `pubspec.yaml` có dùng thư viện từ trang `pub.dev` không?
**CÓ.** File [frontend/pubspec.yaml](file:///D:/LTDD/LTDD_N7/frontend/pubspec.yaml) đang sử dụng các gói mã nguồn mở lấy từ kho **`https://pub.dev`** (thông tin khóa phiên bản thực tế nằm trong [frontend/pubspec.lock](file:///D:/LTDD/LTDD_N7/frontend/pubspec.lock) và đường dẫn ánh xạ nằm trong [frontend/.dart_tool/package_config.json](file:///D:/LTDD/LTDD_N7/frontend/.dart_tool/package_config.json)).

### 2.2. Các thư viện từ `pub.dev` nằm ở đâu và phiên bản mấy chấm?

#### A. Thư viện dùng trực tiếp cho luồng gọi API SMS OTP
* **Tên gói:** **`http`** *(chính chủ đội ngũ Dart — `https://pub.dev/packages/http`)*
* **Phiên bản khai báo trong `frontend/pubspec.yaml` (dòng 11):** `http: ^1.5.0`
* **Phiên bản thực tế đã cài & khóa trong `frontend/pubspec.lock` (dòng 155–162):** **`1.6.0`**
* **Thư viện này nằm ở đâu?**
  1. **Nơi khai báo:** `frontend/pubspec.yaml` (dòng 11) và khóa chi tiết tại `frontend/pubspec.lock`.
  2. **Nơi lưu mã nguồn gói đã tải về trên máy:** `C:\Users\DELL\AppData\Local\Pub\Cache\hosted\pub.dev\http-1.6.0` (được liên kết qua `frontend/.dart_tool/package_config.json`).
  3. **Nơi code dự án gọi tới nó:** [frontend/lib/services/api_service.dart](file:///D:/LTDD/LTDD_N7/frontend/lib/services/api_service.dart) (`import 'package:http/http.dart' as http;`) để gửi request JSON qua REST API tới `/api/auth/register/request-otp` và `/api/auth/register/verify-otp`.

#### B. Toàn bộ các thư viện `pub.dev` khác trong `frontend/pubspec.yaml`
| Tên thư viện | Khai báo ở `pubspec.yaml` | Phiên bản thực tế (`pubspec.lock`) | Đường dẫn cache trên máy (`%LOCALAPPDATA%\Pub\Cache\hosted\pub.dev\...`) | Vai trò trong dự án |
|---|---|---|---|---|
| `http` | `^1.5.0` | **`1.6.0`** | `http-1.6.0` | Giao tiếp REST API (Đăng ký SMS OTP, Đăng nhập, Tủ lạnh, Cộng đồng...) |
| `flutter_svg` | `>=2.0.0 <2.3.2` | **`2.3.0`** | `flutter_svg-2.3.0` | Hiển thị hệ thống icon & logo SVG tùy chỉnh của SmartCook |
| `image_picker` | `>=1.0.0 <1.2.4` | **`1.2.3`** | `image_picker-1.2.3` | Chọn ảnh từ thư viện hoặc camera cho Tủ lạnh AI, Bài viết, Ảnh đại diện |
| `intl` | `^0.20.2` | **`0.20.3`** | `intl-0.20.3` | Định dạng ngày tháng, thời gian và số liệu tiếng Việt |
| `shared_preferences` | `^2.3.0` | **`2.5.5`** | `shared_preferences-2.5.5` | Lưu cài đặt theme theo mùa, Dark/Light mode, hiệu ứng trên thiết bị |
| `flutter_lints` *(dev)* | `^5.0.0` | **`5.0.0`** | `flutter_lints-5.0.0` | Bộ quy tắc kiểm tra chất lượng mã nguồn Dart khi phân tích tĩnh |

*(Ngoài các gói `pub.dev` trên, `flutter` và `flutter_test` là 2 gói lấy trực tiếp từ bộ Flutter SDK tại `.tools/flutter`).*

---

### 2.3. Tại sao không dùng các bộ thư viện khác mà lại chọn cách này?

1. **Tại sao dùng `http` (`1.6.0`) thay vì `dio` hoặc `chopper`?**
   - `http` là thư viện **chính thức của nhóm phát triển Dart**, rất gọn nhẹ, ít phụ thuộc bắc cầu và không cần bước sinh code (`build_runner`).
   - Toàn bộ API của SmartCook đều là JSON REST đơn giản, không cần tính năng phức tạp của `dio`, nhưng vẫn có sẵn `MockClient` trong chính gói `http` để viết unit/widget test cho chức năng OTP rất nhanh.

2. **Tại sao không dùng `firebase_auth` (Firebase Phone Auth) từ `pub.dev`?**
   - Google hiện **không còn cho gửi SMS OTP miễn phí ở gói Spark** mà bắt buộc gắn thẻ thanh toán quốc tế nâng lên gói **Blaze**.
   - Tự làm luồng OTP trên **Backend Spring Boot + SQL Server** giúp nhóm **làm chủ 100% database** (`tai_khoan`, `ma_xac_thuc_otp`), dễ trình bày kiến trúc bảo mật (HMAC-SHA256, rate-limit, khóa sai 5 lần) khi bảo vệ đồ án, và đổi cổng SMS (`android-gateway`, `esms`, `speedsms`) chỉ bằng file `.env` mà app Flutter không phải sửa code.

3. **Tại sao không dùng thư viện gửi/đọc SMS trực tiếp trên Flutter (`telephony`, `flutter_sms`, `sms_autofill`)?**
   - **Bảo mật:** Nếu để app Flutter tự sinh mã và tự bắn SMS ngay trên máy khách, kẻ xấu có thể can thiệp client để bỏ qua bước xác thực OTP; đồng thời ứng dụng nấu ăn bình thường không nên xin quyền `SEND_SMS`/`READ_SMS` trực tiếp từ điện thoại người dùng cuối.
   - **Đa nền tảng & tương thích build:** Các plugin như `telephony` hay `sms_autofill` không chạy được trên Flutter Web/iOS và nhiều gói cũ chưa cập nhật tương thích với **Android Gradle Plugin 9.x / Flutter 3.50**, dễ làm gãy build Android. Đặt phần gửi SMS ở Backend giúp app chạy trơn tru trên cả **Chrome/Edge, Android Emulator và điện thoại thật**; trong Flutter chỉ cần dùng chuẩn có sẵn `AutofillHints.oneTimeCode` của hệ điều hành là đủ.

4. **Tại sao không cài thêm gói UI OTP (`pinput`, `pin_code_fields`) hay gói giả lập (`device_preview`) từ `pub.dev`?**
   - Việc tự thiết kế ô nhập OTP bằng `SmartCookTextField` (có sẵn trong Design System của app) và khung máy ảo `PhoneSimulatorShell` giúp **không phát sinh phụ thuộc mạng tới `pub.dev`** (giữ nguyên bộ khóa `pubspec.lock` chạy offline ổn định bằng `--no-pub`), đồng bộ tuyệt đối với 6 chủ đề mùa & Light/Dark mode của SmartCook, và dễ viết kiểm thử tự động hơn.
