# Quy trình kiểm thử chức năng SMS OTP — SmartCook (Giữa kỳ)

Tài liệu này hướng dẫn **từng bước kiểm thử chức năng gửi, nhận và xác thực mã SMS OTP** trong dự án **SmartCook** (phạm vi báo cáo giữa kỳ).

> **Tài liệu đi kèm:**
> - Hướng dẫn cài đặt & chạy dự án: [HUONGDANCHAY.md](HUONGDANCHAY.md)
> - Giải thích cơ chế SMS OTP & thư viện `pub.dev`: [HUONGDANSMS.md](HUONGDANSMS.md)
> - Hướng dẫn cài đặt Android SMS Gateway: [docs/ANDROID_SMS_GATEWAY_GUIDE.md](docs/ANDROID_SMS_GATEWAY_GUIDE.md)

---

## 1. Chuẩn bị trước khi test SMS

1. **SQL Server** đang chạy và đã có database `SmartCook`.
2. **Điện thoại Android gắn SIM** (còn tiền/gói SMS, đã cấp quyền gửi SMS) cài ứng dụng **Android SMS Gateway (SMSGate)**.
3. **Cấu hình `backend/.env`** *(file này không đẩy lên GitHub)* theo 1 trong 3 cách:

| Chế độ | Khi nào dùng | Dòng cần điền trong `backend/.env` |
| :--- | :--- | :--- |
| **Local Server** *(SMS thật, cùng mạng)* | Laptop và máy SMSGate bắt **cùng 1 Wi-Fi / Hotspot** | `SMS_PROVIDER=android-gateway` / `SMS_GATEWAY_URL=http://<LOCAL_IP>:8080/messages` / `SMS_GATEWAY_USERNAME=<user>` / `SMS_GATEWAY_PASSWORD=<pass>` / `SMS_DEV_PREVIEW=false` |
| **Cloud Server** *(SMS thật, khác mạng)* | Máy SMSGate dùng **4G/5G riêng** hoặc ở Wi-Fi khác | `SMS_PROVIDER=android-gateway` / `SMS_GATEWAY_URL=https://api.sms-gate.app/3rdparty/v1/messages` / `SMS_GATEWAY_USERNAME=<cloud_user>` / `SMS_GATEWAY_PASSWORD=<cloud_pass>` / `SMS_DEV_PREVIEW=false` |
| **Nội bộ (`dev-preview`)** *(không cần SIM)* | Chỉ cần test luồng nhận/nhập OTP trên máy | `SMS_PROVIDER=dev-preview` / `SMS_DEV_PREVIEW=true` |

> **Lưu ý:** Khi dùng **Local Server**, luôn nhập **Local IP** (dạng `192.168.x.x`, `172.16.x.x` hoặc `172.20.10.x`), không nhập Public IP. Sau mỗi lần sửa `backend/.env`, phải bấm **`Ctrl + S`** và **khởi động lại Backend**.

---

## 2. Các bước kiểm thử gửi & nhận SMS OTP

```mermaid
flowchart TD
    A["Bước 1: Bật và kiểm tra Backend (/api/health)"] --> B["Bước 2: Kiểm tra kết nối SMSGate (GET /device = 200)"]
    B --> C["Bước 3: Mở app SmartCook, vào màn hình Đăng ký"]
    C --> D["Bước 4: Nhập SĐT và bấm Nhận mã xác thực SMS"]
    D --> E["Bước 5: Nhận tin nhắn SMS và nhập 6 số OTP"]
    E --> F["Bước 6: Xác thực và kiểm tra bảng ma_xac_thuc_otp"]
```

### Bước 1 — Khởi động và kiểm tra Backend
Chạy Backend:
```powershell
cd backend
.\run-local.bat
```
Kiểm tra Backend đã sẵn sàng (kỳ vọng `status: UP`):
```powershell
Invoke-RestMethod http://localhost:8081/api/health
```

### Bước 2 — Kiểm tra kết nối tới Android SMS Gateway *(bỏ qua nếu dùng `dev-preview`)*
Mở app **SMSGate** trên máy Android, bật **Local Server** (hoặc **Cloud Server**), rồi chạy lệnh sau để kiểm tra đúng IP/tài khoản mà **không tốn tin nhắn**:
```powershell
$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("<USER>:<PASS>"))
Invoke-WebRequest -Uri "http://<LOCAL_IP>:8080/device" -Headers @{ Authorization = "Basic $b64" } -UseBasicParsing
```
- **Kỳ vọng:** Trả về `StatusCode: 200`.

### Bước 3 — Mở ứng dụng SmartCook
- Mở app có truyền `API_BASE_URL=http://localhost:8081` *(nếu chạy trên điện thoại thật hoặc máy ảo Android, chạy thêm `adb reverse tcp:8081 tcp:8081` hoặc file `ket-noi-dien-thoai-usb.bat`)*.
- Chuyển sang màn hình **Đăng ký tài khoản**.

### Bước 4 — Gửi yêu cầu nhận mã SMS OTP
- Nhập một **số điện thoại Việt Nam** chưa đăng ký *(cùng họ tên tối thiểu `2` ký tự và mật khẩu tối thiểu `8` ký tự để form hợp lệ)*.
- Bấm nút **Nhận mã xác thực SMS**.
- **Kỳ vọng:**
  - Log Backend hiển thị `Dispatched OTP via Android SMS Gateway` *(SĐT được che dạng `091****678`)*.
  - Điện thoại gắn SIM (SMSGate) tự gửi tin nhắn chứa **mã OTP 6 chữ số** tới SĐT vừa nhập.
  - Ứng dụng chuyển sang màn hình **Xác thực SMS OTP** và bắt đầu đếm ngược **60 giây**.

### Bước 5 — Nhận tin nhắn và xác thực mã OTP
- Mở tin nhắn SMS trên điện thoại người nhận, đọc **6 chữ số** OTP.
- Nhập thủ công 6 chữ số đó vào ứng dụng *(Flutter không tự đọc hộp thư SMS)* rồi bấm **Xác thực & Hoàn tất**.
- **Kỳ vọng:** Hệ thống thông báo xác thực thành công và chuyển về màn hình đăng nhập.

### Bước 6 — Kiểm tra lại dữ liệu OTP trong SQL Server
Mở SSMS và chạy truy vấn sau để xác nhận mã OTP được lưu an toàn và đánh dấu đã dùng:
```sql
USE SmartCook;
GO

SELECT TOP 5
    so_dien_thoai, ma_otp_hash, so_lan_thu, da_su_dung,
    so_lan_gui, nha_cung_cap, ma_tham_chieu_sms, trang_thai_gui,
    ngay_tao, het_han_luc
FROM dbo.ma_xac_thuc_otp
ORDER BY ngay_tao DESC;
```
- **Kỳ vọng:**
  - `ma_otp_hash` là chuỗi hex **64 ký tự** (đã băm **HMAC-SHA256**, không lưu 6 số OTP gốc).
  - Sau khi nhập đúng OTP, `da_su_dung = 1`.
  - `het_han_luc` bằng `ngay_tao + 5 phút`.
  - `nha_cung_cap` ghi nhận `Android SMS Gateway` *(kèm `ma_tham_chieu_sms` và `trang_thai_gui`)*.

---

## 3. Danh sách kịch bản kiểm thử SMS OTP (10 Test Cases)

*Số `0912345678` bên dưới là số minh họa; khi test thật hãy thay bằng SĐT kiểm thử của nhóm.*

| Mã TC | Kịch bản kiểm thử | Thao tác thực hiện | Kết quả kỳ vọng | HTTP | Kết quả |
| :--- | :--- | :--- | :--- | :-: | :-: |
| `TC-01` | SĐT trống hoặc sai định dạng | Nhập `""`, `"12345"` hoặc `"0123456789"` → bấm gửi OTP | Báo lỗi SĐT Việt Nam không hợp lệ; không gửi SMS, không ghi DB | `400` | `[ ]` |
| `TC-02` | SĐT có `+84` / `84` / dấu cách | Nhập `"+84 912 345 678"` → bấm gửi OTP | Chuẩn hóa về `0912345678` khi lưu DB; gửi sang SMSGate dạng `+84912345678` | `200` | `[ ]` |
| `TC-03` | SĐT đã tồn tại | Nhập SĐT đã từng xác thực trước đó → bấm gửi OTP | Báo *"Số điện thoại này đã được đăng ký."* và không gửi SMS | `409` | `[ ]` |
| `TC-04` | Gửi SMS OTP thành công | Nhập SĐT hợp lệ chưa đăng ký → bấm gửi OTP | Máy nhận nhận được SMS chứa mã 6 số; app hiện màn hình nhập OTP + đếm ngược `60s` | `200` | `[ ]` |
| `TC-05` | Nhập đúng OTP trong hạn `5` phút | Nhập đúng 6 số từ tin nhắn SMS → bấm xác thực | Báo xác thực thành công; `da_su_dung = 1` trong DB | `201` | `[ ]` |
| `TC-06` | Nhập sai OTP (lần 1–4) | Nhập mã sai (VD `000000`) | Báo mã chưa chính xác và còn `4 → 3 → 2 → 1` lần thử; `so_lan_thu` tăng | `400` | `[ ]` |
| `TC-07` | Nhập sai OTP lần thứ 5 | Nhập sai liên tiếp lần thứ 5 | Khóa mã (`da_su_dung = 1`), báo yêu cầu mã mới | `429` | `[ ]` |
| `TC-08` | Gửi lại OTP trước `60` giây | Yêu cầu gửi lại khi chưa hết `60s` đếm ngược | Báo đợi số giây còn lại; không gửi thêm SMS | `429` | `[ ]` |
| `TC-09` | Gửi quá `5` lần / `60` phút hoặc mã hết hạn | Gửi lần thứ 6 trong 1 giờ *(hoặc nhập mã sau khi quá 5 phút / đã dùng)* | Lần thứ 6 báo vượt giới hạn (`429`); mã hết hạn/đã dùng báo bị từ chối (`400`) | `429` / `400` | `[ ]` |
| `TC-10` | Lỗi SMSGate (`401` hoặc timeout) | Điền sai mật khẩu hoặc tắt Local Server trên SMSGate → bấm gửi OTP | Backend báo lỗi kết nối/xác thực SMSGate; không lưu bản ghi OTP mới vào DB | `502` | `[ ]` |

---

## 4. Xóa dữ liệu SĐT test khi muốn thử lại

Nếu muốn test lại bằng **cùng một số điện thoại** vừa thử thành công, chạy lệnh sau trong SSMS *(thay `0912345678` bằng SĐT test)*:
```sql
USE SmartCook;
GO

BEGIN TRAN;
DELETE FROM dbo.ma_xac_thuc_otp WHERE so_dien_thoai IN ('0912345678', '+84912345678');
DELETE FROM dbo.tai_khoan WHERE so_dien_thoai = '0912345678';
COMMIT;
```

---

## 5. Xử lý lỗi thường gặp khi test SMS

| Lỗi gặp phải | Nguyên nhân | Cách sửa |
| :--- | :--- | :--- |
| `Connect timed out` | Đổi Wi-Fi làm đổi IP máy SMSGate, 2 máy khác mạng, dán nhầm **Public IP**, hoặc Wi-Fi trường chặn LAN | Cho 2 máy bắt chung **Hotspot 4G/5G** (hoặc bật **Cloud Server**), cập nhật `SMS_GATEWAY_URL` → `Ctrl + S` → restart Backend |
| Lỗi xác thực SMSGate (`HTTP 401`) | Sai `SMS_GATEWAY_USERNAME` hoặc `SMS_GATEWAY_PASSWORD` (hoặc dư khoảng trắng) | Kiểm tra lại Username/Password trên app SMSGate, để trống `SMS_GATEWAY_TOKEN=`, lưu `.env` → restart Backend |
| Sửa `.env` xong vẫn báo lỗi cũ | Quên bấm `Ctrl + S` hoặc chưa restart Backend | Lưu `.env`, tắt Backend cũ và chạy lại `backend\run-local.bat` |
| Backend báo đã gửi nhưng không có tin nhắn | SIM hết tiền, chọn sai khay SIM (máy 2 SIM), hoặc Android chặn quyền gửi SMS nền | Thử gửi SMS tay trên máy đó, đặt `SMS_GATEWAY_SIM_NUMBER=1` hoặc `2`, kiểm tra mục *Messages* trong app SMSGate |
| Điện thoại không gọi được `localhost:8081` | Lỏng cáp USB làm mất `adb reverse` | Chạy lại `ket-noi-dien-thoai-usb.bat` |

---

## 6. Ghi nhận kết quả kiểm thử

- **Ngày test:** `____ / ____ / 2026`
- **Người test:** `__________________________`
- **Chế độ:** `[ ] Local Server` • `[ ] Cloud Server` • `[ ] dev-preview`
- **Kết quả:** `____ / 10` ca đạt (`Pass`) — `____ / 10` ca lỗi (`Fail`)
