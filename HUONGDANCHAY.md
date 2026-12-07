# Hướng dẫn cài đặt và chạy dự án SmartCook (Từ A → Z)

Tài liệu này dành cho người mới hoàn toàn với dự án **SmartCook**, hướng dẫn từng bước từ chuẩn bị môi trường, tạo cơ sở dữ liệu, bật Backend đến mở ứng dụng lên chạy thử (trên Web giả lập điện thoại, Máy ảo Android hoặc Điện thoại thật).

---

## 1. Dự án này gồm những phần nào?

| Thành phần | Thư mục | Công nghệ | Vai trò |
|---|---|---|---|
| **Frontend (App)** | `frontend/` | Flutter / Dart | Giao diện người dùng (Đăng ký SMS OTP, Đăng nhập, Công thức, Tủ lạnh, Thực đơn, Cộng đồng...) |
| **Backend (API)** | `backend/` | Java 21 + Spring Boot `3.5.16` | Xử lý đăng ký, xác thực OTP, kết nối SMS Gateway, quản lý tài khoản và dữ liệu |
| **Database** | SQL Server | Microsoft SQL Server + Flyway | Lưu tài khoản, mã OTP, nguyên liệu tủ lạnh, công thức, bài viết (tự động tạo 18 bảng khi Backend chạy) |

---

## 2. Công cụ cần chuẩn bị trên máy Windows

1. **Java JDK 21** (khuyên dùng Eclipse Adoptium / Temurin 21). *(Lưu ý: nếu máy có cài thêm JDK 24/25, các script của dự án đã cấu hình tự ưu tiên JDK 21).*
2. **Apache Maven** (`3.6.3` trở lên).
3. **Microsoft SQL Server** (Express hoặc Developer) kèm **SSMS (SQL Server Management Studio)**.
4. **Flutter SDK:** Dự án đã tích hợp sẵn Flutter `3.50.1` trong thư mục `.tools/flutter/`, không bắt buộc cài rời.
5. **Trình duyệt Chrome hoặc Edge** (để chạy giao diện máy ảo nhẹ trên Web) **hoặc** **Android SDK / Android Emulator (`Medium_Phone`)** nếu muốn chạy trên máy ảo Android.
6. *(Khuyên dùng)* **VS Code** có cài sẵn extension **Flutter** và **Dart**.

---

## 3. Bước 1: Tạo Database trống trên SQL Server

1. Mở **SQL Server Management Studio (SSMS)** và đăng nhập vào SQL Server (nếu máy có nhiều instance, chọn instance đang chạy cổng **`1433`** — ví dụ `.\SQLEXPRESS`).
2. Chạy câu lệnh SQL sau để tạo database trống tên `SmartCook`:
   ```sql
   CREATE DATABASE SmartCook;
   GO
   ```
3. Kiểm tra 2 thiết lập bảo mật để Backend đăng nhập được bằng tài khoản `sa`:
   * Chuột phải tên Server trong SSMS → **Properties** → **Security** → chọn **SQL Server and Windows Authentication mode** (nếu mới đổi thì Restart lại SQL Server service).
   * Mở mục **Security → Logins → `sa` → Properties**: đặt mật khẩu cho `sa` và đảm bảo ở tab **Status** đang chọn **Enabled**.

---

## 4. Bước 2: Tạo file cấu hình `backend/.env`

1. Vào thư mục `backend/`, sao chép file `.env.example` thành file mới tên `.env` (cùng thư mục `backend/.env`).
2. Mở `backend/.env` và điền thông tin của bạn (không để dấu cách quanh dấu `=`, không thêm dấu ngoặc kép):

```dotenv
SERVER_PORT=8081
DB_URL=jdbc:sqlserver://localhost:1433;databaseName=SmartCook;encrypt=true;trustServerCertificate=true
DB_USER=sa
DB_PASSWORD=MAT_KHAU_SA_CUA_BAN
ACCESS_TOKEN_HOURS=24
AUTH_ALLOW_LEGACY_REGISTER=true

# Chọn 1 trong 2 chế độ gửi OTP:
# --- CHẾ ĐỘ A: Gửi SMS thật qua điện thoại Android (SMSGate) ---
SMS_PROVIDER=android-gateway
SMS_GATEWAY_URL=http://192.168.x.x:8080/messages
SMS_GATEWAY_USERNAME=username_tren_app_smsgate
SMS_GATEWAY_PASSWORD=password_tren_app_smsgate
SMS_DEV_PREVIEW=false

# --- CHẾ ĐỘ B: Test nội bộ không cần điện thoại/SIM ---
# (Nếu dùng chế độ này, sửa lại 2 dòng sau và bỏ qua 3 dòng SMS_GATEWAY ở trên)
# SMS_PROVIDER=dev-preview
# SMS_DEV_PREVIEW=true

# Chuỗi bí mật bất kỳ tự đặt để mã hóa OTP
OTP_HMAC_SECRET=smartcook-secret-key-2026
```

> **Mẹo:** Nếu chưa có điện thoại Android chạy SMSGate, hãy dùng tạm **Chế độ B (`SMS_PROVIDER=dev-preview`, `SMS_DEV_PREVIEW=true`)** — hệ thống vẫn chạy đủ luồng đăng ký và hiển thị sẵn mã OTP thử nghiệm ngay trên màn hình app. Để gửi SMS thật về điện thoại, xem chi tiết tại [HUONGDANSMS.md](file:///D:/LTDD/LTDD_N7/HUONGDANSMS.md).

---

## 5. Bước 3: Khởi động Backend (Spring Boot)

1. Mở thư mục `backend/` và chạy file **`run-local.bat`** (double-click hoặc chạy trong terminal).
2. Ở lần chạy đầu tiên, **Flyway** sẽ tự động thực thi từ `V1` đến `V6` để tạo toàn bộ **18 bảng** và dữ liệu công thức mẫu vào database `SmartCook`.
3. Khi màn hình đen hiện dòng `Started SmartCookApiApplication`, mở trình duyệt vào đường dẫn:
   * `http://localhost:8081/api/health`
   * Nếu thấy `{"service":"SmartCook API","status":"UP"}` là Backend đã chạy thành công. *(Giữ cửa sổ này mở trong suốt lúc sử dụng app).*

---

## 6. Bước 4: Mở ứng dụng SmartCook (Chọn 1 trong 4 cách)

### Cách 1: Chạy bằng nút bấm 1 click trên Web giả lập điện thoại (Nhẹ nhất)
* Double-click file **`frontend/run-web.bat`** (hoặc **`start-smartcook.bat`** ở thư mục gốc).
* Chrome hoặc Edge sẽ tự mở tại `http://localhost:5500`. Giao diện app nằm gọn trong **khung máy ảo điện thoại** (có thể đổi giữa `Pixel 8`, `iPhone 15`, `360×800` hoặc bấm `Toàn màn hình`).

### Cách 2: Chạy bằng VS Code trên Chrome/Edge (Nhẹ, tiện sửa code & debug)
1. Mở thư mục gốc `D:\LTDD\LTDD_N7` bằng **VS Code**.
2. Nếu là lần đầu mở hoặc vừa đổi cấu hình SDK: nhấn `Ctrl + Shift + P` → chạy **`Developer: Reload Window`**.
3. Ở góc trên bên trái mục **Run and Debug**, chọn **`SmartCook - Máy ảo Web (Chrome)`** (hoặc **`Edge`**) → nhấn **`F5`**.

### Cách 3: Chạy trên Máy ảo Android Emulator từ VS Code (Không cần mở Android Studio)
1. Trong **VS Code**, nhìn xuống **góc dưới bên phải** thanh trạng thái (chỗ tên thiết bị hiện tại, ví dụ `Chrome`) → bấm vào đó → chọn **`Start Medium Phone`** để bật máy ảo Android.
2. Đợi màn hình máy ảo Android khởi động xong.
3. Ở mục **Run and Debug** chọn **`SmartCook - Máy ảo Android (Emulator)`** (tự kết nối Backend qua `http://10.0.2.2:8081`) → nhấn **`F5`**.

### Cách 4: Chạy trên Điện thoại Android thật (Cắm cáp USB)
1. Trên điện thoại bật **Tùy chọn nhà phát triển → Gỡ lỗi USB (USB Debugging)** và cắm cáp vào máy tính.
2. Mở Terminal/PowerShell chạy lệnh mở cổng USB:
   ```powershell
   adb reverse tcp:8081 tcp:8081
   ```
3. Trong VS Code chọn cấu hình **`SmartCook - Điện thoại Android thật (USB adb reverse)`** → nhấn **`F5`** (hoặc vào thư mục `frontend/` chạy `..\.tools\flutter\bin\flutter.bat run --no-pub --dart-define=API_BASE_URL=http://localhost:8081`).

*(Lưu ý: Nếu chỉ muốn xem giao diện mẫu mà chưa cần bật SQL Server/Backend, có thể chạy `frontend/run-web.bat demo` hoặc chọn `SmartCook - Demo Mode` trong VS Code. Ở chế độ Demo sẽ không gửi được SMS OTP thật.)*

---

## 7. Bước 5: Kiểm tra app đã kết nối thành công

1. Khi app mở lên, lướt qua 3 màn hình giới thiệu để vào màn hình **Đăng nhập**.
2. Kiểm tra góc trên bên phải màn hình có nhãn xanh **`API CONNECTED`** (thay vì `DEMO MODE`) là toàn bộ Frontend ↔ Backend ↔ SQL Server đã thông suốt.
3. Bạn có thể bấm **`Đăng nhập`** ngay với tài khoản mẫu điền sẵn (hoặc bấm **`Đăng ký qua SMS`** để tạo tài khoản mới bằng số điện thoại).

---

## 8. Chạy bộ kiểm thử tự động (Dành cho kiểm tra/báo cáo)

* **Kiểm thử Backend (Maven):**
  ```powershell
  cd backend
  mvn test
  ```
* **Kiểm thử Frontend (Flutter):**
  ```powershell
  cd frontend
  $env:NO_PROXY="127.0.0.1,localhost"; $env:HTTP_PROXY=""; $env:HTTPS_PROXY=""
  ..\.tools\flutter\bin\flutter.bat test --no-pub
  ```

---

## 9. Xử lý nhanh các lỗi hay gặp

| Hiện tượng | Nguyên nhân | Cách khắc phục |
|---|---|---|
| Màn hình app hiện chữ **`DEMO MODE`** | App chạy thiếu `--dart-define=API_BASE_URL=...` hoặc Backend chưa bật | Chạy qua `frontend/run-web.bat` hoặc cấu hình trong VS Code (`F5`) và kiểm tra `http://localhost:8081/api/health` |
| Backend không kết nối được SQL Server | Sai `DB_PASSWORD`, chưa tạo DB `SmartCook`, hoặc SQL Server chưa bật cổng `1433` / Mixed Mode | Kiểm tra lại Bước 1 và Bước 2; xác nhận `SQL Server (SQLEXPRESS)` đang Running ở cổng `1433` |
| Lỗi `Không kết nối được tới Android SMS Gateway` | Đổi mạng Wi-Fi làm đổi IP điện thoại hoặc Wi-Fi trường chặn thiết bị LAN | Xem lại IP mới trên app SMSGate cập nhật vào `backend/.env`, hoặc phát Hotspot từ điện thoại / dùng Cloud mode |
| Lỗi build Android do Java 24/25 | Máy dùng JDK hệ thống quá mới không khớp Gradle | Đảm bảo chạy từ VS Code (đã trỏ JDK 21 trong `.vscode/settings.json`) hoặc cấu hình `flutter config --jdk-dir` về JDK 21 |
