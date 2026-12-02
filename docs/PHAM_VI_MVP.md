# Phạm vi và trạng thái MVP SmartCook

Tài liệu gốc chia chức năng thành 3 mức ưu tiên: Mức 1 (cốt lõi), Mức 2 (khác biệt) và Mức 3 (nâng cao). Bản mã nguồn hiện tại là nền tảng MVP: có thể chạy UI và thử các luồng cốt lõi bằng dữ liệu demo; backend mới kết nối thật cho tài khoản và tủ lạnh.

| Phân hệ | Đã có trong MVP | Trạng thái dữ liệu |
|---|---|---|
| Đăng nhập / đăng ký | Có màn hình và API register/login/logout | API + SQL Server khi cấu hình; Demo Mode khi không cấu hình |
| Công thức | Tìm kiếm, lọc cơ bản, chi tiết, khẩu phần, lưu yêu thích, bước nấu | Dữ liệu mẫu cục bộ |
| Cá nhân hóa | Bộ điều chỉnh số người; khung ngân sách/thời gian/nguyên liệu | Phần gợi ý còn là quy tắc demo |
| Tủ lạnh | CRUD, hạn sử dụng, chọn ảnh nhận diện | CRUD API + SQL Server; AI chưa tích hợp provider |
| Thực đơn | Tạo gợi ý tuần | Dữ liệu mẫu cục bộ |
| Đi chợ | Checkbox, tổng tiền mẫu, cộng nguyên liệu vào tủ lạnh demo | Dữ liệu mẫu cục bộ |
| Hướng dẫn nấu | Điều hướng từng bước, hẹn giờ, tiến độ | Chạy cục bộ trong app |
| Trợ lý AI | Giao diện chat và điểm kết nối API | Chưa có AI provider |
| Cộng đồng | Feed mẫu, đăng bài cục bộ, reaction, sao chép liên kết | Dữ liệu mẫu cục bộ |
| Thông báo | Danh sách thông báo minh họa | Chưa có push/realtime/backend |
| Hồ sơ & bảo mật | Hồ sơ, thiết lập mẫu, đăng xuất | Đăng xuất API; thiết lập còn placeholder |

## Không nên trình bày phần nào là đã hoàn thiện

- Không gọi nội dung chat demo là phản hồi AI thật.
- Không gọi các giá mẫu là giá thị trường hiện hành.
- Không kết luận tính phù hợp y tế/dinh dưỡng chỉ từ nhãn bộ lọc.
- Không tự động trừ kho sau khi nấu; phải có màn hình xác nhận lượng nguyên liệu đã sử dụng ở giai đoạn tiếp theo.
- Không cho rằng cộng đồng, thông báo, thực đơn và danh sách đi chợ đã đồng bộ nhiều thiết bị; backend cho các phân hệ này chưa được triển khai.
