# Hướng dẫn tích hợp & demo SMS OTP bằng Android SMS Gateway (0đ)

Tài liệu này hướng dẫn cài đặt và chạy demo gửi **SMS OTP thật** tới điện thoại bằng **Android SMS Gateway (SMSGate)** trên dự án SmartCook mà không cần tốn phí cổng SMS thương mại hay đăng ký Brandname doanh nghiệp.

---

## 1. Chuẩn bị trên điện thoại làm trạm gửi SMS (Gateway)

1. Chuẩn bị 1 điện thoại Android đã lắp SIM có thể gửi SMS (khuyến nghị còn tiền hoặc có gói SMS khuyến mãi).
2. Tải ứng dụng mã nguồn mở **SMSGate (SMS Gateway for Android)** tại:
   - Trang chính thức: `https://sms-gate.app/`
   - Hoặc GitHub releases: `https://github.com/capcom6/android-sms-gateway/releases`
3. Mở app SMSGate và cấp đầy đủ quyền gửi SMS (`Send SMS`).
4. Chọn **1 trong 2 chế độ chạy**:
   - **Chế độ Local Server (Khuyên dùng khi demo trực tiếp cùng Wi-Fi / Hotspot):**
     - Bật **Local Server** trong app.
     - Ghi lại địa chỉ IP & cổng hiển thị trên app (ví dụ `http://192.168.1.105:8080`), `Username` và `Password`.
   - **Chế độ Cloud Server (Dùng khi laptop và máy gửi SMS khác mạng Wi-Fi):**
     - Bật **Cloud Server** trong app.
     - Dùng URL cố định `https://api.sms-gate.app/3rdparty/v1/messages` cùng `Username` và `Password` do app cấp.

---

## 2. Cấu hình Backend (`backend/.env`)

Sao chép file mẫu `backend/.env.example` thành `backend/.env` (file này đã được `.gitignore` loại trừ để không lộ mật khẩu):

```dotenv
SERVER_PORT=8081
DB_URL=jdbc:sqlserver://localhost:1433;databaseName=SmartCook;encrypt=true;trustServerCertificate=true
DB_USER=sa
DB_PASSWORD=MAT_KHAU_SQL_SERVER_CUA_BAN
ACCESS_TOKEN_HOURS=24
AUTH_ALLOW_LEGACY_REGISTER=true

# Cau hinh Android SMS Gateway
SMS_PROVIDER=android-gateway
SMS_GATEWAY_URL=http://192.168.1.105:8080/messages
SMS_GATEWAY_USERNAME=username_trong_app_smsgate
SMS_GATEWAY_PASSWORD=password_trong_app_smsgate
SMS_GATEWAY_TOKEN=
SMS_GATEWAY_SIM_NUMBER=

# Tat che do gia lap de gui SMS that
SMS_DEV_PREVIEW=false

# Khoa bi mat ky HMAC-SHA256 cho ma OTP (doi thanh chuoi ngau nhien bat ky)
OTP_HMAC_SECRET=smartcook-nhom7-secret-key-2026
```

> **Lưu ý:**
> - Nếu chạy chế độ Cloud của SMSGate, đổi `SMS_GATEWAY_URL=https://api.sms-gate.app/3rdparty/v1/messages`.
> - Nếu hôm bảo vệ phòng thi mất sóng SIM hoàn toàn, chỉ cần đổi tạm `SMS_PROVIDER=dev-preview` và `SMS_DEV_PREVIEW=true` rồi khởi động lại Backend để dùng chế độ dự phòng.

---

## 3. Chạy Backend & App Flutter để demo

1. Đảm bảo SQL Server đã có database `SmartCook`. Khi khởi động Backend (`backend/run-local.bat`), Flyway tự chạy migration `V1`..`V6` (tạo bảng `ma_xac_thuc_otp` và các cột theo dõi `nha_cung_cap`, `ma_tham_chieu_sms`, `trang_thai_gui`).
2. Chạy ứng dụng:
   - **Chạy Web / Emulator cùng máy:** Chạy `start-smartcook.bat` ở thư mục gốc.
   - **Chạy trên điện thoại Android thật (nhận SMS ngay trên máy đang bấm app):**
     - Cách 1 (Qua cáp USB, rất ổn định):
       ```powershell
       adb reverse tcp:8081 tcp:8081
       cd frontend
       flutter run --dart-define=API_BASE_URL=http://localhost:8081
       ```
     - Cách 2 (Cùng Wi-Fi với laptop): Lấy IPv4 của laptop bằng `ipconfig` (ví dụ `192.168.1.20`), mở firewall cổng `8081` nếu cần, rồi chạy:
       ```powershell
       cd frontend
       flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8081
       ```

---

## 4. Kịch bản kiểm tra khi demo cho giảng viên

1. Mở màn hình Đăng nhập -> chọn **Đăng ký qua SMS**.
2. Nhập Họ tên, Số điện thoại cần nhận OTP (có thể nhập luôn số của giảng viên hoặc bạn trong nhóm), Email (tùy chọn), Mật khẩu -> tích đồng ý điều khoản -> bấm **Nhận mã xác thực SMS**.
3. Backend chuẩn hóa SĐT -> sinh mã OTP 6 số -> băm `HMAC-SHA256` -> gọi HTTP `POST` tới Android SMS Gateway -> máy Gateway gửi tin nhắn SMS thật có nội dung `"Ma xac thuc SmartCook cua ban la XXXXXX. Hieu luc 5 phut."` tới điện thoại nhận.
4. Nhập 6 chữ số OTP nhận được trong tin nhắn -> bấm **Xác thực và hoàn tất đăng ký**.
5. Hệ thống xác thực thành công, tạo tài khoản (`da_xac_thuc_sdt = 1`), và chuyển về màn Đăng nhập (không tự động đăng nhập) để đăng nhập bằng SĐT + mật khẩu vừa tạo.

---

## 5. Xử lý sự cố thường gặp

- **Lỗi `Không kết nối được tới Android SMS Gateway`:** Kiểm tra laptop và điện thoại Gateway có đang bật cùng mạng Wi-Fi/Hotspot không, địa chỉ IP trong `SMS_GATEWAY_URL` có bị đổi khi kết nối lại Wi-Fi không. Nếu mạng trường chặn giao tiếp LAN giữa 2 thiết bị, chuyển sang **Cloud Server** của SMSGate hoặc bật **Phát Wi-Fi (Hotspot)** từ điện thoại Gateway cho laptop bắt vào.
- **Lỗi `Xác thực với Android SMS Gateway thất bại`:** Kiểm tra lại `SMS_GATEWAY_USERNAME` và `SMS_GATEWAY_PASSWORD` khớp với thông tin trên màn hình app SMSGate.
- **SIM trên máy Gateway không gửi được tin:** Kiểm tra máy Android còn tiền/SMS, chưa hết hạn SIM, và đã cấp quyền `SEND_SMS` cho app SMSGate.
