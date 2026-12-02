# HƯỚNG DẪN TÀI NGUYÊN HÌNH ẢNH & THƯƠNG HIỆU SMARTCOOK (`ASSET_GUIDE.md`)

Tài liệu này mô tả đầy đủ cấu trúc thư mục `frontend/assets/`, các tài nguyên đã có sẵn và danh sách hình ảnh món ăn / nguyên liệu / bước nấu thực tế bạn có thể bổ sung để ứng dụng hiển thị hình ảnh chân thực 100%.

> **Nguyên tắc hiển thị của SmartCook:**  
> Widget `SmartCookFoodImage` (`lib/widgets/smartcook_food_image.dart`) tự động kiểm tra từng file ảnh theo đúng đường dẫn riêng của món ăn/nguyên liệu.  
> Nếu ảnh chưa được chép vào thư mục, ứng dụng **không bao giờ dùng emoji hoặc gắn nhầm ảnh của món khác**, mà hiển thị khung chờ đồng bộ Theme ghi rõ tên món và đường dẫn cần bổ sung.

---

## 1. Cấu trúc thư mục `frontend/assets/`

```text
frontend/assets/
├── fonts/
│   ├── BeVietnamPro-Regular.ttf      (Đã có sẵn)
│   ├── BeVietnamPro-Medium.ttf       (Đã có sẵn)
│   ├── BeVietnamPro-SemiBold.ttf     (Đã có sẵn)
│   ├── BeVietnamPro-Bold.ttf         (Đã có sẵn)
│   └── BeVietnamPro-ExtraBold.ttf    (Đã có sẵn)
├── icons/                             (67 SVG icons tùy chỉnh SmartCook - Đã có sẵn)
└── images/
    ├── branding/                      (4 file SVG logo: mark, full_light, full_dark, mono - Đã có sẵn)
    ├── banners/                       (home_hero.png - Đã có sẵn)
    ├── recipes/                       (Ảnh từng món ăn)
    ├── ingredients/                   (Ảnh từng nguyên liệu trong Tủ lạnh & Đi chợ)
    ├── cooking_steps/                 (Ảnh minh họa từng bước nấu ăn)
    ├── community/                     (Ảnh thành phẩm cộng đồng)
    ├── avatars/                       (Ảnh đại diện mẫu)
    └── themes/                        (Ảnh preview 5 chủ đề mùa)
```

---

## 2. Bảng danh sách tài nguyên hình ảnh cần bổ sung

### 2.1. Ảnh Công thức món ăn (`assets/images/recipes/`)

| Tên file | Nội dung ảnh | Đường dẫn | Màn hình sử dụng |
|---|---|---|---|
| `ca_hoi_sot_mat_ong.jpg` | Cá hồi áp chảo sốt mật ong vàng óng, rau xanh | `assets/images/recipes/ca_hoi_sot_mat_ong.jpg` | Trang chủ, Công thức, Chi tiết món, Thực đơn, Cộng đồng |
| `bun_ga_tron.jpg` | Tô bún gà xé trộn thanh mát cùng dưa leo, rau thơm | `assets/images/recipes/bun_ga_tron.jpg` | Trang chủ, Công thức, Chi tiết món, Thực đơn |
| `canh_bi_nau_tom.jpg` | Tô canh bí xanh nấu tôm tươi hành lá nóng hổi | `assets/images/recipes/canh_bi_nau_tom.jpg` | Trang chủ, Công thức, Chi tiết món, Thực đơn |
| `salad_bo_trung.jpg` | Đĩa salad bơ sáp, cà chua bi và trứng lòng đào | `assets/images/recipes/salad_bo_trung.jpg` | Công thức, Chi tiết món, Thực đơn |
| `com_chien.jpg` | Đĩa cơm chiên dương châu / trứng vàng tơi | `assets/images/recipes/com_chien.jpg` | Công thức mở rộng |
| `pho_bo.jpg` | Tô phở bò nước dùng trong, thịt bò tái nạm | `assets/images/recipes/pho_bo.jpg` | Công thức mở rộng |
| `bun_bo.jpg` | Tô bún bò Huế đậm đà rau sống | `assets/images/recipes/bun_bo.jpg` | Công thức mở rộng |
| `ga_chien.jpg` | Đĩa gà chiên giòn vàng ruộm | `assets/images/recipes/ga_chien.jpg` | Công thức mở rộng |
| `ca_kho.jpg` | Nồi cá kho tộ màu cánh gián | `assets/images/recipes/ca_kho.jpg` | Công thức mở rộng |
| `mi_y.jpg` | Đĩa mì Ý sốt cà chua thịt bằm | `assets/images/recipes/mi_y.jpg` | Công thức mở rộng |

### 2.2. Ảnh Nguyên liệu (`assets/images/ingredients/`)

| Tên file | Nội dung ảnh | Đường dẫn | Màn hình sử dụng |
|---|---|---|---|
| `ca_chua.jpg` | Cà chua bi / cà chua đỏ tươi | `assets/images/ingredients/ca_chua.jpg` | Tủ lạnh AI, Chi tiết công thức, Đi chợ |
| `trung_ga.jpg` | Trứng gà tươi vỏ nâu/trắng sạch | `assets/images/ingredients/trung_ga.jpg` | Tủ lạnh AI, Chi tiết công thức, Đi chợ |
| `rau_cai.jpg` | Rau cải thìa / cải ngọt xanh tươi | `assets/images/ingredients/rau_cai.jpg` | Tủ lạnh AI, Chi tiết công thức, Đi chợ |
| `sua_tuoi.jpg` | Hộp hoặc ly sữa tươi nguyên chất | `assets/images/ingredients/sua_tuoi.jpg` | Tủ lạnh AI, Đi chợ |
| `thit_bo.jpg` | Thịt bò thăn tươi thái lát | `assets/images/ingredients/thit_bo.jpg` | Tủ lạnh AI, Đi chợ |
| `thit_heo.jpg` | Thịt heo nạc / ba rọi tươi | `assets/images/ingredients/thit_heo.jpg` | Tủ lạnh AI, Đi chợ |
| `thit_ga.jpg` | Ức gà tươi sạch | `assets/images/ingredients/thit_ga.jpg` | Tủ lạnh AI, Chi tiết công thức, Đi chợ |
| `ca_tuoi.jpg` | Phi lê cá hồi / cá tươi | `assets/images/ingredients/ca_tuoi.jpg` | Tủ lạnh AI, Chi tiết công thức, Đi chợ |
| `tom_tuoi.jpg` | Tôm thẻ tươi sạch | `assets/images/ingredients/tom_tuoi.jpg` | Tủ lạnh AI, Chi tiết công thức |
| `ca_rot.jpg` | Củ cà rốt tươi | `assets/images/ingredients/ca_rot.jpg` | Tủ lạnh AI, Đi chợ |
| `khoai_tay.jpg` | Khoai tây vàng tươi | `assets/images/ingredients/khoai_tay.jpg` | Tủ lạnh AI, Đi chợ |
| `hanh.jpg` | Hành lá / hành tím | `assets/images/ingredients/hanh.jpg` | Tủ lạnh AI, Chi tiết công thức |
| `toi.jpg` | Tỏi củ trắng tím | `assets/images/ingredients/toi.jpg` | Tủ lạnh AI, Chi tiết công thức |
| `gung.jpg` | Củ gừng tươi | `assets/images/ingredients/gung.jpg` | Tủ lạnh AI, Chi tiết công thức |
| `nam.jpg` | Nấm tươi các loại | `assets/images/ingredients/nam.jpg` | Tủ lạnh AI, Đi chợ |
| `bo_sap.jpg` | Quả bơ sáp chín | `assets/images/ingredients/bo_sap.jpg` | Chi tiết công thức, Tủ lạnh AI |
| `bi_xanh.jpg` | Trái bí xanh tươi | `assets/images/ingredients/bi_xanh.jpg` | Chi tiết công thức, Tủ lạnh AI |

### 2.3. Ảnh Hướng dẫn nấu ăn (`assets/images/cooking_steps/`)

| Tên file | Nội dung ảnh | Đường dẫn | Màn hình sử dụng |
|---|---|---|---|
| `so_che.jpg` | Rửa sạch và thấm khô nguyên liệu trên thớt sạch | `assets/images/cooking_steps/so_che.jpg` | Hướng dẫn nấu từng bước |
| `uop_nguyen_lieu.jpg` | Ướp thịt/cá với gia vị trong tô | `assets/images/cooking_steps/uop_nguyen_lieu.jpg` | Hướng dẫn nấu từng bước |
| `cat_thai.jpg` | Thái lát rau củ đều đặn trên thớt gỗ | `assets/images/cooking_steps/cat_thai.jpg` | Hướng dẫn nấu từng bước |
| `xao.jpg` | Xào nguyên liệu trên chảo lửa vừa | `assets/images/cooking_steps/xao.jpg` | Hướng dẫn nấu từng bước |
| `chien.jpg` | Áp chảo / chiên vàng giòn | `assets/images/cooking_steps/chien.jpg` | Hướng dẫn nấu từng bước |
| `nau.jpg` | Nấu canh / rim nước sốt trong nồi | `assets/images/cooking_steps/nau.jpg` | Hướng dẫn nấu từng bước |
| `trinh_bay.jpg` | Trình bày món ăn hoàn chỉnh ra đĩa | `assets/images/cooking_steps/trinh_bay.jpg` | Hướng dẫn nấu từng bước |

### 2.4. Ảnh Banner & Chủ đề (`assets/images/banners/`, `assets/images/themes/`)

| Tên file | Nội dung ảnh | Đường dẫn | Màn hình sử dụng |
|---|---|---|---|
| `home_hero.png` | Bàn ăn gia đình ấm cúng, ánh sáng tự nhiên (Đã có sẵn) | `assets/images/banners/home_hero.png` | Trang chủ, Đăng nhập |
| `classic.jpg` | Bếp hiện đại tông xanh lá & gỗ ấm | `assets/images/themes/classic.jpg` | Kho chủ đề (tùy chọn) |
| `spring.jpg` | Bếp sáng thoáng với rau thơm tươi | `assets/images/themes/spring.jpg` | Kho chủ đề (tùy chọn) |
| `summer.jpg` | Món salad trái cây mùa hè nắng nhẹ | `assets/images/themes/summer.jpg` | Kho chủ đề (tùy chọn) |
| `autumn.jpg` | Món hầm gốm nung ấm áp mùa thu | `assets/images/themes/autumn.jpg` | Kho chủ đề (tùy chọn) |
| `winter.jpg` | Nồi canh/súp nóng hổi ngày đông | `assets/images/themes/winter.jpg` | Kho chủ đề (tùy chọn) |

---

## 3. Quy chuẩn chèn ảnh & Nguồn ảnh gợi ý

1. **Kích thước khuyến nghị:**
   - Ảnh món ăn / bước nấu: tỷ lệ `4:3` hoặc `16:10`, chiều rộng `800px – 1200px`, dung lượng dưới `250 KB/ảnh` (`.jpg` nén `80%`).
   - Ảnh nguyên liệu: tỷ lệ `1:1`, kích thước `400px × 400px`, dung lượng dưới `80 KB/ảnh`.
2. **Nguồn ảnh miễn phí bản quyền thương mại:**
   - **Unsplash** (https://unsplash.com) – Giấy phép Unsplash License (miễn phí thương mại, không bắt buộc ghi nguồn).
   - **Pexels** (https://www.pexels.com) – Giấy phép Pexels License (miễn phí thương mại).
   - Ảnh tự chụp thực tế từ căn bếp của nhóm phát triển.
3. **Sau khi chép ảnh vào thư mục:**
   - Không cần sửa bất kỳ dòng code Dart nào nếu đặt đúng tên file trong bảng trên.
   - Chạy `flutter clean && flutter pub get && flutter run` để cập nhật bundle asset vào app.
