# SmartCook — Ứng dụng trợ lý nấu ăn thông minh (Nhóm 7)

Đồ án môn **Lập trình trên thiết bị di động (Flutter)** — Nhóm 7 (`LTDD_N7`).  
Nhánh nộp bài: **`SMS-OTP`** *(tích hợp gửi/nhận & xác thực mã SMS OTP qua Android SMS Gateway cùng hệ thống trợ lý nấu ăn SmartCook)*.

## Danh mục 4 thành phần nộp bài

| STT | Thành phần | Đường dẫn / Liên kết | Trạng thái |
| :-: | :--- | :--- | :--- |
| 1 | **Source code trên Flutter** *(kèm Backend)* | [frontend/](frontend/) *(Flutter/Dart)* • [backend/](backend/) *(Java 21 / Spring Boot)* | Đã đầy đủ |
| 2 | **Slide thuyết trình** | [SMS_N7.pdf](docs/SMS_N7.pdf) *(4,2 MB — xem trực tiếp trên GitHub)* | Đã đầy đủ |
| 3 | **Tài liệu hướng dẫn** | [HUONGDANCHAY.md](HUONGDANCHAY.md) • [HUONGDANSMS.md](HUONGDANSMS.md) • [QUYTRINHKIEMTHU_SMS OTP.md](QUYTRINHKIEMTHU_SMS%20OTP.md) • [docs/ANDROID_SMS_GATEWAY_GUIDE.md](docs/ANDROID_SMS_GATEWAY_GUIDE.md) | Đã đầy đủ |
| 4 | **Link video demo trên YouTube** | [SMS OTP_N7_LTDD (YouTube Shorts)](https://youtube.com/shorts/t_Jd7W7kFmw) • [Xem trình phát thường (desktop)](https://www.youtube.com/watch?v=t_Jd7W7kFmw) • [Link dự phòng (Google Drive)](https://drive.google.com/file/d/1TkOVO1C_4t1JOVoVbmWN4m3sKEHsws62/view?usp=sharing) | Đã đầy đủ *(Unlisted, 1:42 + Drive dự phòng)* |

---

## Công nghệ sử dụng

- **Frontend (`frontend/`):** Flutter / Dart (`sdk: '>=3.10.0 <4.0.0'`), hỗ trợ Android và Web (`55` file `.dart`, `7` bộ test, `206` tài nguyên ảnh/icon/font).
  - Các gói chính trong [frontend/pubspec.yaml](frontend/pubspec.yaml): `http` (`^1.5.0`), `flutter_svg`, `image_picker`, `intl` (`^0.20.2`), `shared_preferences` (`^2.3.0`), `web` (`^1.1.0`).
  - *Lưu ý:* Ứng dụng Flutter **không** tự gửi SMS trực tiếp từ máy khách; mọi yêu cầu OTP đều gọi REST API qua gói `http` tới Backend Spring Boot (xem phân tích chi tiết tại [HUONGDANSMS.md](HUONGDANSMS.md)).
- **Backend (`backend/`):** Java 21 + Spring Boot `3.5.16` (`81` file `.java`, `13` bộ test), Maven `3.6.3+`, Spring Data JPA, Spring Security Crypto (BCrypt).
- **Cơ sở dữ liệu:** Microsoft SQL Server, quản lý schema tự động bằng Flyway (`22` script migration `V1`–`V22` trong `backend/src/main/resources/db/migration/`).
- **SMS OTP:** Backend sinh mã OTP 6 số, lưu mã băm **HMAC-SHA256**, giới hạn tần suất gửi/nhập sai, và gửi SMS thật qua **Android SMS Gateway (SMSGate)** (hỗ trợ cả **Local Server** cùng Wi-Fi/Hotspot và **Cloud Server**; ngoài ra có chế độ `dev-preview` nội bộ khi chưa gắn SIM).
- **AI & Tìm ảnh món ăn:**
  - Google Gemini API (`AI_API_KEY`) cho nhận diện nguyên liệu/thức ăn thừa từ ảnh tủ lạnh, tìm công thức AI và trợ lý bếp.
  - Tự động tải & lưu cache ảnh món ăn tại `backend/uploads/recipes/` (mỗi món chỉ gọi 1 lần): ưu tiên **Serper.dev Google Images API** (`SERPER_API_KEY`), dự phòng **Wikipedia tiếng Việt** → **TheMealDB** → **Wikimedia Commons**, và thẻ minh họa SVG theo nhóm món khi chưa có ảnh thật.

---

## Các nhóm chức năng chính

1. **Tài khoản & SMS OTP:** Đăng ký xác thực SMS OTP, đăng nhập/đăng xuất (token lưu băm SHA-256), quên & đặt lại mật khẩu qua SMS OTP, đổi mật khẩu, cập nhật hồ sơ, ảnh đại diện, theo dõi người dùng, xem dữ liệu cá nhân.
2. **Công thức nấu ăn:** Danh sách, tìm kiếm theo tên/nguyên liệu, lọc loại món/độ khó, chi tiết nguyên liệu & định lượng, đánh giá, yêu thích, bộ sưu tập cá nhân, đăng công thức mới, tìm thêm công thức bằng AI.
3. **Khẩu phần & cá nhân hóa:** Tự động tính lại định lượng & chi phí theo số người ăn, hồ sơ thành viên gia đình (trẻ em, người lớn tuổi, phụ nữ mang thai), lọc chế độ ăn & nguyên liệu dị ứng.
4. **Tủ lạnh thông minh AI:** Chụp/chọn ảnh nguyên liệu & thức ăn thừa, AI nhận diện qua Gemini Vision, xác nhận trước khi lưu, theo dõi hạn sử dụng, tự trừ nguyên liệu sau khi nấu, gợi ý món ưu tiên đồ sắp hết hạn.
5. **Thực đơn & đi chợ:** Lập thực đơn ngày/tuần theo ngân sách/thành viên/thời gian nấu, tạo danh sách đi chợ tự động trừ đồ đã có trong tủ, nhập giá thực tế và so sánh chênh lệch.
6. **Hướng dẫn nấu từng bước:** Hiển thị từng bước kèm minh họa SVG theo thao tác nấu (ảnh thành phẩm ở bước cuối), đếm ngược hẹn giờ, mẹo nấu ăn, chế độ toàn màn hình.
7. **Trợ lý AI nấu ăn:** Hỏi đáp theo ngữ cảnh tủ lạnh, ngân sách và sở thích gia đình.
8. **Cộng đồng, thông báo & bảo mật:** Đăng bài/ảnh/phân loại bài (*Hỏi đáp & Giải cứu*...), thả nhiều cảm xúc, bình luận & trả lời, lưu/chia sẻ/ẩn/xóa bài, đổi quyền riêng tư, thử thách nấu ăn, hoạt động *Nấu cùng nhau*, nhật ký bếp, thông báo.

---

## Các endpoint SMS OTP & API chính

| Method | Endpoint | Mô tả |
| :--- | :--- | :--- |
| `GET` | `/api/health` | Kiểm tra trạng thái Backend |
| `POST` | `/api/auth/register/request-otp` | Gửi mã SMS OTP đăng ký tài khoản |
| `POST` | `/api/auth/register/verify-otp` | Xác thực OTP và tạo tài khoản |
| `POST` | `/api/auth/forgot-password/request-otp` | Gửi mã SMS OTP đặt lại mật khẩu |
| `POST` | `/api/auth/forgot-password/reset` | Xác thực OTP và cập nhật mật khẩu mới |
| `POST` | `/api/auth/login` | Đăng nhập, trả về Bearer token |
| `POST` | `/api/auth/logout` | Thu hồi phiên đăng nhập |
| `POST` | `/api/auth/change-password` | Đổi mật khẩu tài khoản hiện tại |
| `GET` | `/api/recipes` | Danh sách & tìm kiếm công thức |
| `POST` | `/api/ai/ingredients/recognize` | Nhận diện nguyên liệu từ ảnh (Gemini Vision) |
| `POST` | `/api/ai/chat` | Trợ lý AI nấu ăn theo ngữ cảnh |
| `GET` | `/api/community/posts` | Bảng tin cộng đồng |

---

## Hướng dẫn chạy nhanh (xem chi tiết tại [HUONGDANCHAY.md](HUONGDANCHAY.md))

### Bước 1: Tạo cơ sở dữ liệu SQL Server
Tạo một database trống tên `SmartCook` trong SSMS:
```sql
CREATE DATABASE SmartCook;
GO
```
Flyway sẽ tự động chạy toàn bộ migration `V1`–`V22` khi Backend khởi động.

### Bước 2: Cấu hình biến môi trường Backend
Sao chép file mẫu `backend/.env.example` thành `backend/.env` và điền thông tin máy bạn *(file `backend/.env` đã được đưa vào `.gitignore`, không đẩy lên GitHub)*:
- `DB_URL`, `DB_USER`, `DB_PASSWORD` (thông tin SQL Server).
- `SMS_PROVIDER=android-gateway`, `SMS_GATEWAY_URL`, `SMS_GATEWAY_USERNAME`, `SMS_GATEWAY_PASSWORD` *(hoặc đặt `SMS_PROVIDER=dev-preview` và `SMS_DEV_PREVIEW=true` nếu muốn test nội bộ không cần SIM)*.
- `AI_ENABLED=true`, `AI_API_KEY` *(Gemini API Key miễn phí tại Google AI Studio — tùy chọn)*.
- `SERPER_API_KEY` *(tùy chọn, dùng để kéo ảnh món ăn tự động từ Google Images và lưu cache)*.

### Bước 3: Chạy Backend
```powershell
cd backend
.\run-local.bat
```
Kiểm tra Backend đã chạy tại: `http://localhost:8081/api/health`

### Bước 4: Chạy ứng dụng Flutter
```powershell
cd frontend
flutter pub get
```
- **Chạy trên Web (nhanh, nhẹ, có khung xem thử điện thoại):**
  ```powershell
  flutter run -d web-server --web-port=5500 --web-hostname=localhost --dart-define=API_BASE_URL=http://localhost:8081 --dart-define=PHONE_PREVIEW=true
  ```
- **Chạy trên máy ảo Android:**
  ```powershell
  flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8081
  ```
- **Chạy trên điện thoại Android thật qua cáp USB:**
  Chạy `ket-noi-dien-thoai-usb.bat` ở thư mục gốc (tự động giữ `adb reverse tcp:8081 tcp:8081`), sau đó chạy/build với `--dart-define=API_BASE_URL=http://localhost:8081`.
- *(Tùy chọn)* Nếu muốn đồng bộ lại ảnh món ăn cache vào `backend/uploads/recipes/` sau khi điền `SERPER_API_KEY`:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\tools\refresh-recipe-images.ps1 -Mode non-real
  ```

---

## Cấu trúc thư mục

```text
LTDD_N7/
├── frontend/                  # Mã nguồn Flutter / Dart
│   ├── lib/                   # core, models, services, state, widgets, screens
│   ├── android/               # Cấu hình Android Native (Kotlin MainActivity, Gradle, Manifest)
│   ├── web/                   # Cấu hình chạy Flutter Web
│   ├── assets/                # Ảnh món ăn, nguyên liệu, icon SVG, font chữ
│   ├── test/                  # Unit & widget test Flutter
│   └── pubspec.yaml           # Khai báo thư viện & tài nguyên
├── backend/                   # Mã nguồn Java 21 / Spring Boot 3.5.16
│   ├── src/main/java/         # auth (+ sms/), recipe/, fridge/, shopping/, community/, engagement/, personalization/, common/...
│   ├── src/main/resources/    # application.yml & Flyway SQL (V1–V22)
│   ├── src/test/java/         # Unit & controller test Backend
│   ├── .env.example           # File mẫu biến môi trường
│   ├── pom.xml                # Cấu hình Maven
│   └── run-local.bat          # Script chạy Backend cục bộ
├── docs/                      # Slide thuyết trình (SMS_N7.pdf), tài liệu đặc tả & hướng dẫn SMS Gateway
├── tools/                     # Script hỗ trợ đồng bộ ảnh món ăn
├── HUONGDANCHAY.md             # Hướng dẫn cài đặt & chạy từ A → Z
├── HUONGDANSMS.md              # Giải thích chi tiết quy trình SMS OTP & thư viện pub.dev
├── QUYTRINHKIEMTHU_SMS OTP.md  # Quy trình & 10 kịch bản kiểm thử chức năng SMS OTP
└── ket-noi-dien-thoai-usb.bat  # Tự động nối cổng adb reverse cho điện thoại thật
```
