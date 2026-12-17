# Quy trình kiểm thử chức năng SMS OTP — SmartCook (Nhóm 7)

Tài liệu này mô tả **quy trình kiểm thử đầy đủ** cho chức năng gửi, nhận và xác thực mã **SMS OTP** trong ứng dụng **SmartCook** (phục vụ đăng ký tài khoản và quên/đặt lại mật khẩu), giúp thành viên nhóm và giảng viên kiểm tra lại toàn bộ luồng theo đúng mã nguồn thực tế.

> **Lưu ý về tài liệu liên quan:**
> - Hướng dẫn cài đặt & chạy dự án từ đầu: [HUONGDANCHAY.md](HUONGDANCHAY.md)
> - Giải thích kiến trúc SMS OTP & thư viện `pub.dev`: [HUONGDANSMS.md](HUONGDANSMS.md)
> - Hướng dẫn cấu hình ứng dụng Android SMS Gateway: [docs/ANDROID_SMS_GATEWAY_GUIDE.md](docs/ANDROID_SMS_GATEWAY_GUIDE.md)

---

## 1. Mục tiêu & Phạm vi kiểm thử

### Mục tiêu
1. Xác nhận ứng dụng **gửi được SMS OTP thực tế** tới số điện thoại Việt Nam qua **Backend Spring Boot + Android SMS Gateway (SMSGate)**.
2. Xác nhận luồng **đăng ký tài khoản** và **quên/đặt lại mật khẩu** hoạt động đúng, không cho tạo tài khoản hoặc đổi mật khẩu khi chưa xác thực OTP hợp lệ.
3. Xác nhận các cơ chế **bảo mật & chống spam** (băm HMAC-SHA256, giới hạn số lần nhập sai, thời gian chờ gửi lại, giới hạn lượt gửi theo khung giờ, hết hạn mã).
4. Xác nhận hệ thống **xử lý lỗi an toàn** khi cổng SMS sai mật khẩu, sai IP, mất mạng hoặc thiếu cấu hình (không làm sai lệch dữ liệu trong SQL Server).

### Phạm vi & Giới hạn thực tế
- **Bao gồm:** REST API `/api/auth/**`, `OtpService`, `AuthService`, `VietnamSmsProviderRouter`, `AndroidSmsGatewayClient`, bảng `dbo.ma_xac_thuc_otp`, `dbo.tai_khoan`, `dbo.phien_dang_nhap`, màn hình đăng ký/nhập OTP/quên mật khẩu trong `frontend/lib/screens/auth_screen.dart` và client HTTP `frontend/lib/services/api_service.dart`.
- **Giới hạn:** Ứng dụng Flutter **không** tự đọc SMS trực tiếp từ hộp thư máy khách (không dùng `BroadcastReceiver` hay `SMS Retriever API`); người dùng nhận SMS trên điện thoại và **nhập thủ công 6 chữ số** vào ứng dụng để gửi về Backend đối chiếu.

---

## 2. Chính sách OTP mặc định trong hệ thống

Các tham số cấu hình trong `backend/src/main/resources/application.yml` và `backend/src/main/java/vn/smartcook/auth/OtpService.java`:

| Tham số (`.env`) | Giá trị mặc định | Ý nghĩa kiểm thử |
| :--- | :---: | :--- |
| `OTP_LENGTH` | `6` | Mã OTP gồm đúng 6 chữ số ngẫu nhiên (`SecureRandom`) |
| `OTP_EXPIRY_MINUTES` | `5` phút | Thời gian hiệu lực của mỗi mã (`300` giây) |
| `OTP_RESEND_COOLDOWN_SECONDS` | `60` giây | Thời gian tối thiểu giữa 2 lần yêu cầu gửi lại khi mã cũ chưa dùng |
| `OTP_MAX_VERIFY_ATTEMPTS` | `5` lần | Nhập sai tối đa 5 lần; chạm ngưỡng mã bị đánh dấu `da_su_dung = 1` |
| `OTP_MAX_SENDS_PER_WINDOW` | `5` lần | Số lượt gửi tối đa cho cùng `(so_dien_thoai, loai)` trong 1 khung giờ |
| `OTP_SEND_WINDOW_MINUTES` | `60` phút | Độ dài khung giờ giới hạn lượt gửi |
| Dọn mã hết hạn (`purgeExpiredOtps`) | `24` giờ | Xóa các bản ghi OTP đã quá hạn hơn 24 giờ |
| Thuật toán lưu mã | `HMAC-SHA256` | Lưu chuỗi hex 64 ký tự của `phone:purpose:otpCode`; so sánh bằng `MessageDigest.isEqual` |
| Định dạng SĐT hợp lệ | `^(0\|\+84\|84)(3\|5\|7\|8\|9)\d{8}$` | Tự loại bỏ khoảng trắng, `.`, `-`, `(` `)` và chuẩn hóa về `0xxxxxxxxx` |

---

## 3. Chuẩn bị môi trường & Chế độ kiểm thử

### 3.1. Chọn 1 trong 3 chế độ gửi SMS trong `backend/.env`

| Chế độ | Khi nào dùng | Cấu hình chính trong `backend/.env` *(không commit lên Git)* |
| :--- | :--- | :--- |
| **A. SMS thật — Local Server** *(khuyên dùng khi demo cùng mạng)* | Laptop và điện thoại Android gắn SIM (cài SMSGate) nối **cùng 1 Wi-Fi hoặc Hotspot** | `SMS_PROVIDER=android-gateway`<br>`SMS_GATEWAY_URL=http://<LOCAL_IP>:8080/messages`<br>`SMS_GATEWAY_USERNAME=<user>`<br>`SMS_GATEWAY_PASSWORD=<pass>`<br>`SMS_DEV_PREVIEW=false` |
| **B. SMS thật — Cloud Server** | Máy SMSGate ở **khác mạng Wi-Fi** hoặc dùng 4G/5G riêng | `SMS_PROVIDER=android-gateway`<br>`SMS_GATEWAY_URL=https://api.sms-gate.app/3rdparty/v1/messages`<br>`SMS_GATEWAY_USERNAME=<cloud_user>`<br>`SMS_GATEWAY_PASSWORD=<cloud_pass>`<br>`SMS_DEV_PREVIEW=false` |
| **C. Nội bộ không cần SIM (`dev-preview`)** | Test luồng UI/DB nhanh khi chưa có điện thoại gắn SIM | `SMS_PROVIDER=dev-preview`<br>`SMS_DEV_PREVIEW=true` |

> **Quan trọng:** Sau mỗi lần chỉnh sửa `backend/.env`, **bắt buộc lưu file (`Ctrl + S`) và khởi động lại Backend** để nạp giá trị mới. Khi dùng Local Server, luôn lấy **Local IP** (ví dụ `192.168.x.x` hoặc `172.16.x.x` / `172.20.10.x`), **không** lấy Public IP của nhà mạng.

### 3.2. Checklist 6 bước trước khi bắt đầu kiểm thử
1. [ ] **SQL Server** đang chạy và đã có database `SmartCook` (Flyway tự cập nhật bảng `V1`–`V22`).
2. [ ] **Backend** đã khởi động (`cd backend; .\run-local.bat`) và trả về `UP` khi kiểm tra:
   ```powershell
   Invoke-RestMethod http://localhost:8081/api/health
   ```
3. [ ] **Cổng Android SMS Gateway** *(nếu chạy chế độ A/B)*: máy Android có SIM còn tiền/gói SMS, đã cấp quyền gửi SMS, đã bật Local Server hoặc Cloud Server.
4. [ ] **Kiểm tra thông mạch & tài khoản SMSGate (không tốn tin nhắn thử):**
   ```powershell
   # Thay <LOCAL_IP>, <USER>, <PASS> bằng thông tin trên app SMSGate
   $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("<USER>:<PASS>"))
   Invoke-WebRequest -Uri "http://<LOCAL_IP>:8080/device" -Headers @{ Authorization = "Basic $b64" } -UseBasicParsing
   # Kỳ vọng: StatusCode = 200
   ```
5. [ ] **Cầu nối thiết bị Android** *(nếu test trên điện thoại thật hoặc máy ảo qua `localhost:8081`)*: chạy `ket-noi-dien-thoai-usb.bat` hoặc `adb reverse tcp:8081 tcp:8081`.
6. [ ] **Mở ứng dụng Flutter** có truyền `API_BASE_URL=http://localhost:8081` (Web tại `http://localhost:5500`, máy ảo Android hoặc APK trên máy thật).

---

## 4. Sơ đồ quy trình kiểm thử tổng quát

```mermaid
flowchart TD
    A["1. Chuẩn bị SQL Server, .env và SMSGate"] --> B{"Kiểm tra /api/health và GET /device = 200?"}
    B -- Không --> C["Xem mục 9: Khắc phục sự cố, lưu .env và restart Backend"]
    C --> B
    B -- Có --> D["2. Chạy Automated Tests - Maven và Flutter"]
    D --> E["3. Kiểm thử thủ công - Nhóm A đến E"]
    E --> F["4. Đối chiếu SQL Server - ma_xac_thuc_otp và tai_khoan"]
    F --> G["5. Ghi nhận Pass/Fail và chụp ảnh bằng chứng"]
    G --> H["6. Dọn dữ liệu SĐT test nếu cần demo lại"]
```

---

## 5. Kịch bản kiểm thử chi tiết (20 Test Cases)

*Quy ước:* Sử dụng số điện thoại test giả định `0912345678` (khi test thật hãy thay bằng số điện thoại kiểm thử của nhóm). Cột **Kết quả** để trống `[ ]` để người kiểm thử tự đánh dấu `Pass` / `Fail` khi thực hiện trực tiếp.

### Nhóm A — Kiểm tra dữ liệu đầu vào & chuẩn hóa SĐT

| Mã TC | Tên kịch bản | Bước thực hiện / Dữ liệu mẫu | Kết quả kỳ vọng | HTTP | Kết quả |
| :--- | :--- | :--- | :--- | :-: | :-: |
| `TC-01` | SĐT trống hoặc sai định dạng | Nhập `""`, `"12345"`, `"0123456789"` rồi bấm **Nhận mã xác thực SMS** | Chặn gửi, báo lỗi định dạng SĐT Việt Nam (ví dụ: *Số điện thoại Việt Nam không hợp lệ*). Không gọi SMSGate, không ghi DB. | `400` | `[ ]` |
| `TC-02` | Chuẩn hóa SĐT có `+84` / `84` / dấu cách | Nhập `"+84 912.345-678"` hoặc `"84912345678"` cùng họ tên, mật khẩu hợp lệ | Backend chuẩn hóa thành `0912345678` khi lưu DB; gửi sang SMSGate dạng E.164 `+84912345678`. | `200` | `[ ]` |
| `TC-03` | Họ tên quá ngắn hoặc mật khẩu `< 8` ký tự | Nhập họ tên `"A"` hoặc mật khẩu `"1234567"` rồi yêu cầu OTP | Báo lỗi: *"Họ và tên phải có ít nhất 2 ký tự."* hoặc *"Mật khẩu phải có tối thiểu 8 ký tự."* | `400` | `[ ]` |
| `TC-04` | SĐT hoặc email đã tồn tại | Nhập SĐT (hoặc email) đã có trong `dbo.tai_khoan` rồi yêu cầu OTP đăng ký | Báo lỗi: *"Số điện thoại này đã được đăng ký."* (hoặc *"Email đã được sử dụng."*). Không gửi SMS. | `409` | `[ ]` |

### Nhóm B — Luồng Đăng ký tài khoản (`loai = REGISTER`)

| Mã TC | Tên kịch bản | Bước thực hiện / Dữ liệu mẫu | Kết quả kỳ vọng | HTTP | Kết quả |
| :--- | :--- | :--- | :--- | :-: | :-: |
| `TC-05` | Gửi OTP đăng ký thành công | Nhập họ tên, SĐT chưa đăng ký, mật khẩu `>= 8` ký tự → bấm **Nhận mã xác thực SMS** | Backend log `Dispatched OTP via Android SMS Gateway` (SĐT được che `091****678`); điện thoại nhận được tin nhắn chứa mã 6 số; app chuyển sang màn hình nhập OTP có đếm ngược `60s`. | `200` | `[ ]` |
| `TC-06` | Xác thực OTP đúng & tạo tài khoản | Nhập đúng 6 số nhận qua SMS → bấm **Xác thực & Hoàn tất** | Báo *"Xác thực số điện thoại và tạo tài khoản thành công. Vui lòng đăng nhập để tiếp tục."* **Không** tự động đăng nhập (không trả token); quay về màn hình đăng nhập. Trong DB: `tai_khoan.da_xac_thuc_sdt = 1`, `ma_xac_thuc_otp.da_su_dung = 1`. | `201` | `[ ]` |
| `TC-07` | Đăng nhập thủ công sau khi đăng ký | Nhập SĐT vừa đăng ký + mật khẩu vừa tạo → bấm **Đăng nhập** | Đăng nhập thành công, trả về Bearer token, tạo phiên mới trong `dbo.phien_dang_nhap` (lưu SHA-256). | `200` | `[ ]` |
| `TC-08` | Đổi số điện thoại ở màn hình nhập OTP | Ở màn hình nhập OTP, bấm nút quay lại/đổi SĐT và nhập SĐT mới | Quay lại form đăng ký để sửa SĐT, không tự tạo tài khoản với SĐT cũ. | — | `[ ]` |

### Nhóm C — Luồng Quên & Đặt lại mật khẩu (`loai = RESET_PASSWORD`)

| Mã TC | Tên kịch bản | Bước thực hiện / Dữ liệu mẫu | Kết quả kỳ vọng | HTTP | Kết quả |
| :--- | :--- | :--- | :--- | :-: | :-: |
| `TC-09` | Gửi OTP quên mật khẩu | Tại màn hình **Quên mật khẩu**, nhập SĐT đã đăng ký → yêu cầu gửi OTP | Gửi SMS OTP thành công; bản ghi mới trong `ma_xac_thuc_otp` có `loai = 'RESET_PASSWORD'`. | `200` | `[ ]` |
| `TC-10` | Đặt lại mật khẩu & thu hồi phiên cũ | Nhập đúng OTP + mật khẩu mới `>= 8` ký tự → xác nhận. Sau đó thử đăng nhập bằng mật khẩu cũ và mới | Báo *"Đặt lại mật khẩu thành công. Vui lòng đăng nhập lại bằng mật khẩu mới."* Các phiên cũ trong `phien_dang_nhap` bị thu hồi; mật khẩu cũ bị từ chối, mật khẩu mới đăng nhập thành công. | `200` | `[ ]` |
| `TC-11` | Tài khoản chưa gắn SĐT hoặc mật khẩu mới yếu | Yêu cầu OTP cho tài khoản email cũ (`so_dien_thoai IS NULL`) hoặc nhập mật khẩu mới `< 8` ký tự | Báo lỗi rõ ràng (*chưa liên kết số điện thoại...* hoặc *Mật khẩu mới phải có tối thiểu 8 ký tự.*). | `400` | `[ ]` |

### Nhóm D — Bảo mật, Chống spam & Thời hạn OTP

| Mã TC | Tên kịch bản | Bước thực hiện / Dữ liệu mẫu | Kết quả kỳ vọng | HTTP | Kết quả |
| :--- | :--- | :--- | :--- | :-: | :-: |
| `TC-12` | Nhập sai OTP (lần 1–4) | Nhập mã sai 6 số (ví dụ `000000`) | Báo *"Mã OTP chưa chính xác. Bạn còn X lần thử."* (`X` giảm dần `4 → 3 → 2 → 1`). Trong DB: `so_lan_thu` tăng tương ứng (không bị rollback). | `400` | `[ ]` |
| `TC-13` | Nhập sai OTP lần thứ 5 (khóa mã) | Tiếp tục nhập sai lần thứ 5 | Báo *"Bạn đã nhập sai quá số lần cho phép. Vui lòng yêu cầu mã mới."* Trong DB: `da_su_dung = 1`. Nhập lại mã đúng sau đó vẫn bị từ chối. | `429` | `[ ]` |
| `TC-14` | Gửi lại OTP trước khi hết 60 giây | Vừa gửi OTP xong, gửi yêu cầu lần 2 sau ~10 giây | Báo *"Vui lòng đợi X giây trước khi yêu cầu gửi lại mã OTP."* Không gửi thêm SMS. *(Sau khi qua 60s gửi lại thì mã cũ tự đổi `da_su_dung = 1`.)* | `429` | `[ ]` |
| `TC-15` | Gửi quá 5 lần trong 60 phút | Gửi OTP lần thứ 6 cho cùng SĐT & cùng `loai` trong vòng 60 phút | Báo *"Bạn đã yêu cầu gửi OTP quá số lần cho phép. Vui lòng thử lại sau."* | `429` | `[ ]` |
| `TC-16` | Mã hết hạn (`> 5` phút) hoặc đã sử dụng + kiểm tra mã hóa DB | Đợi quá 5 phút (hoặc nhập lại mã đã xác thực thành công); mở SQL Server xem `ma_otp_hash` | Báo *"Mã OTP đã hết hạn..."* hoặc *"Mã OTP đã được sử dụng..."*. Cột `ma_otp_hash` là chuỗi hex 64 ký tự, **không** hiển thị 6 số OTP gốc. | `400` | `[ ]` |

### Nhóm E — Xử lý lỗi cổng SMS & Chế độ dự phòng

| Mã TC | Tên kịch bản | Bước thực hiện / Dữ liệu mẫu | Kết quả kỳ vọng | HTTP | Kết quả |
| :--- | :--- | :--- | :--- | :-: | :-: |
| `TC-17` | Sai Username / Password SMSGate | Cố tình điền sai `SMS_GATEWAY_PASSWORD`, restart Backend, gửi OTP | Backend log `HTTP 401`, trả lỗi *"Xác thực với Android SMS Gateway thất bại..."*. **Không** tạo bản ghi OTP mới và **không** hủy mã cũ trong DB. | `502` | `[ ]` |
| `TC-18` | Sai IP / tắt Local Server / khác Wi-Fi | Tắt Local Server trên SMSGate hoặc đổi sang IP không truy cập được, gửi OTP | Backend log `Connect timed out`, trả lỗi *"Không kết nối được tới Android SMS Gateway..."*. DB không bị thay đổi. | `502` | `[ ]` |
| `TC-19` | Thiếu hoặc sai định dạng `SMS_GATEWAY_URL` | Để trống `SMS_GATEWAY_URL` hoặc bỏ `http://`, restart Backend, gửi OTP | Báo lỗi cấu hình (`Thiếu cấu hình SMS_GATEWAY_URL...` hoặc `phải bắt đầu bằng http:// hoặc https://`). | `503` | `[ ]` |
| `TC-20` | Chế độ `dev-preview` (không dùng SIM) | Đặt `SMS_PROVIDER=dev-preview`, `SMS_DEV_PREVIEW=true`, restart Backend, gửi OTP | Trả về `deliveryMode = "DEV_PREVIEW"`, `deliveredToCarrier = false`, có `devOtpPreview` chứa mã 6 số để test tiếp; không gọi SMSGate. | `200` | `[ ]` |

---

## 6. Kiểm thử nhanh bằng API (PowerShell)

Có thể kiểm thử trực tiếp Backend (độc lập với giao diện) bằng PowerShell:

```powershell
# 1. Yêu cầu OTP đăng ký
$body = @{ fullName = "Nguyen Van Test"; phone = "0912345678"; password = "Password123" } | ConvertTo-Json
Invoke-RestMethod -Uri "http://localhost:8081/api/auth/register/request-otp" -Method POST -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($body))

# 2. Xác thực OTP (thay 123456 bằng mã thực tế nhận được)
$verify = @{ fullName = "Nguyen Van Test"; phone = "0912345678"; password = "Password123"; otp = "123456" } | ConvertTo-Json
Invoke-RestMethod -Uri "http://localhost:8081/api/auth/register/verify-otp" -Method POST -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($verify))

# 3. Yêu cầu OTP quên mật khẩu
$fp = @{ identifier = "0912345678" } | ConvertTo-Json
Invoke-RestMethod -Uri "http://localhost:8081/api/auth/forgot-password/request-otp" -Method POST -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($fp))

# 4. Đặt lại mật khẩu với OTP
$reset = @{ identifier = "0912345678"; otp = "123456"; newPassword = "NewPassword456" } | ConvertTo-Json
Invoke-RestMethod -Uri "http://localhost:8081/api/auth/forgot-password/reset" -Method POST -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($reset))
```

---

## 7. Đối chiếu & Dọn dữ liệu kiểm thử trên SQL Server

### Kiểm tra bản ghi OTP và tài khoản sau khi test
```sql
USE SmartCook;
GO

-- Xem 10 bản ghi OTP gần nhất (chú ý ma_otp_hash đã được băm, không lưu plaintext)
SELECT TOP 10
    so_dien_thoai, loai, ma_otp_hash, so_lan_thu, da_su_dung,
    so_lan_gui, nha_cung_cap, ma_tham_chieu_sms, trang_thai_gui,
    ngay_tao, het_han_luc
FROM dbo.ma_xac_thuc_otp
ORDER BY ngay_tao DESC;

-- Kiểm tra tài khoản đã xác thực SĐT (không in cột mat_khau_hash)
SELECT id, ho_ten, so_dien_thoai, da_xac_thuc_sdt, ngay_tao
FROM dbo.tai_khoan
WHERE so_dien_thoai = '0912345678';
```

### Xóa riêng dữ liệu SĐT test để kiểm thử lại *(chỉ dùng cho tài khoản test chưa phát sinh bài viết/dữ liệu con)*
```sql
USE SmartCook;
GO

BEGIN TRAN;
DELETE FROM dbo.phien_dang_nhap
WHERE tai_khoan_id IN (SELECT id FROM dbo.tai_khoan WHERE so_dien_thoai = '0912345678');

DELETE FROM dbo.ma_xac_thuc_otp
WHERE so_dien_thoai IN ('0912345678', '+84912345678');

DELETE FROM dbo.tai_khoan
WHERE so_dien_thoai = '0912345678';

-- Kiểm tra số dòng bị xóa đúng ý rồi mới COMMIT (nếu nhầm chạy ROLLBACK)
SELECT COUNT(*) AS con_lai FROM dbo.tai_khoan WHERE so_dien_thoai = '0912345678';
COMMIT;
```

---

## 8. Kiểm thử tự động (Automated Tests)

### Lệnh chạy
```powershell
# Backend (từ thư mục backend/, yêu cầu JDK 21)
mvn -q test -Dtest=OtpServiceTest,AuthControllerOtpTest,VietnamSmsProviderRouterTest

# Frontend (từ thư mục frontend/)
flutter test --no-pub test/auth_otp_test.dart
```

### Kết quả thực thi xác nhận gần nhất (`17/12/2026`)

| Bộ test | Đường dẫn | Số ca | Đạt | Lỗi | Nội dung bao phủ chính |
| :--- | :--- | :-: | :-: | :-: | :--- |
| `OtpServiceTest` | `backend/src/test/java/vn/smartcook/auth/OtpServiceTest.java` | 7 | 7 | 0 | Chuẩn hóa/từ chối SĐT, lưu HMAC + metadata, cooldown `60s`, không sửa DB khi cổng SMS lỗi, giới hạn gửi, khóa sau `5` lần sai, hết hạn `5` phút |
| `AuthControllerOtpTest` | `backend/src/test/java/vn/smartcook/auth/AuthControllerOtpTest.java` | 5 | 5 | 0 | API gửi OTP đăng ký, từ chối mật khẩu ngắn, xác thực OTP trả `201` không auto-login, quên/đặt lại mật khẩu, đổi mật khẩu |
| `VietnamSmsProviderRouterTest` | `backend/src/test/java/vn/smartcook/auth/sms/VietnamSmsProviderRouterTest.java` | 5 | 5 | 0 | E.164 + Basic Auth + parse `messageId`, Cloud URL + Bearer token, ánh xạ lỗi `401→502` & thiếu config `→503`, `dev-preview`, eSMS |
| `auth_otp_test.dart` | `frontend/test/auth_otp_test.dart` | 5 | 5 | 0 | `4` test payload/lỗi/timeout API & luồng UI `RegisterScreen` / `OtpVerificationScreen` (không auto-login, báo lỗi OTP sai, đổi SĐT) + `1` test `PhoneSimulatorShell` |
| **Tổng cộng** | | **22** | **22** | **0** | |

---

## 9. Bảng khắc phục sự cố thường gặp khi kiểm thử / demo

| Hiện tượng / Lỗi | Nguyên nhân phổ biến | Cách xử lý nhanh |
| :--- | :--- | :--- |
| `Connect timed out` tới cổng SMS | Đổi Wi-Fi/Hotspot làm đổi IP của máy SMSGate, hoặc 2 máy không cùng mạng, hoặc dán nhầm **Public IP** (thay vì **Local IP**), hoặc Wi-Fi trường chặn kết nối nội bộ (AP Isolation) | Cho 2 máy bắt chung **Hotspot 4G/5G** (hoặc chuyển sang **Cloud Server**), cập nhật `SMS_GATEWAY_URL` trong `backend/.env` → `Ctrl + S` → restart Backend |
| `Xác thực với Android SMS Gateway thất bại` (`HTTP 401`) | Sai `SMS_GATEWAY_USERNAME` hoặc `SMS_GATEWAY_PASSWORD` (thường nhầm `0`/`O`, `l`/`I` hoặc dư khoảng trắng) | Mở app SMSGate kiểm tra lại Username/Password, đảm bảo `SMS_GATEWAY_TOKEN=` để trống, lưu `backend/.env` → restart Backend |
| Sửa `.env` xong vẫn báo lỗi cũ | Quên bấm `Ctrl + S` lưu file hoặc chưa khởi động lại Backend | Lưu file `.env`, tắt Backend cũ và chạy lại `backend\run-local.bat` |
| Backend báo `Dispatched OTP` nhưng máy nhận không thấy SMS | SIM hết tiền/chặn SMS, máy 2 SIM chọn nhầm khay, hoặc Android chặn quyền gửi SMS nền | Kiểm tra SIM còn gửi tin thủ công được không, điền `SMS_GATEWAY_SIM_NUMBER=1` (hoặc `2`) nếu máy 2 SIM, kiểm tra mục *Messages* trong app SMSGate |
| Điện thoại thật không kết nối được `localhost:8081` | Lỏng cáp USB làm mất `adb reverse` | Chạy lại `ket-noi-dien-thoai-usb.bat` ở thư mục gốc |

---

## 10. Bảng tổng hợp kết quả kiểm thử thủ công

- **Ngày thực hiện:** `____ / ____ / 2026`
- **Người thực hiện:** `__________________________`
- **Chế độ SMSGate:** `[ ] Local Server` • `[ ] Cloud Server` • `[ ] dev-preview`
- **Thiết bị chạy app:** `[ ] Flutter Web` • `[ ] Android Emulator` • `[ ] Điện thoại Android thật`
- **Tổng số ca đạt / thất bại:** `____ / 20` Pass • `____ / 20` Fail
- **Ghi chú:** `________________________________________________________________`
