#!/usr/bin/env python3
"""Sinh thư viện công thức mẫu cho SmartCook từ MỘT nguồn dữ liệu duy nhất.

Kết quả (chạy từ thư mục gốc dự án):
  * backend/src/main/resources/db/migration/V10__bo_sung_thu_vien_cong_thuc_da_dang.sql
  * frontend/lib/core/recipe_catalog.dart   (dùng cho chế độ Demo không cần Backend)

Ảnh món ăn dùng lại bộ ảnh sẵn có trong frontend/assets/images/recipes, chọn theo NỘI DUNG
bức ảnh (không theo tên tệp) để món và ảnh khớp nhau.
"""
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NS = uuid.UUID("6ba7b810-9dad-11d1-80b4-00c04fd430c8")
IMG = "assets/images/recipes/{}.jpg"


def S(title, text, minutes):
    return (title, text, minutes)


R = []


def add(key, name, cat, minutes, diff, cost, servings, desc, img, ing, steps):
    R.append(dict(key=key, name=name, cat=cat, minutes=minutes, diff=diff, cost=cost,
                  servings=servings, desc=desc, img=IMG.format(img), ing=ing, steps=steps))


# ───────────────────────── BỮA SÁNG ─────────────────────────
add("banh_mi_thit_nuong", "Bánh mì thịt nướng rau củ", "Bữa sáng", 25, "Dễ", 45000, 2,
    "Ổ bánh mì giòn kẹp thịt heo nướng thơm, đồ chua, dưa leo và rau thơm – bữa sáng nhanh gọn, no lâu.",
    "ca_tim_nuong",
    [("Bánh mì", 2, "ổ"), ("Thịt heo thăn", 150, "g"), ("Cà rốt", 1, "củ"), ("Dưa leo", 1, "quả"),
     ("Rau thơm", 30, "g"), ("Tỏi băm", 2, "tép"), ("Nước tương", 2, "muỗng")],
    [S("Ướp thịt", "Thái thịt heo thành lát mỏng, ướp với tỏi băm, nước tương, 1 muỗng đường và chút tiêu trong 15 phút.", 15),
     S("Làm đồ chua", "Bào cà rốt thành sợi, bóp nhẹ với chút muối, đường và giấm rồi để ráo.", 5),
     S("Nướng thịt", "Áp chảo hoặc nướng thịt trên lửa vừa đến khi chín vàng, hơi xém cạnh.", 6),
     S("Kẹp bánh mì", "Nướng giòn bánh mì, rạch dọc, xếp thịt, đồ chua, dưa leo và rau thơm rồi thưởng thức nóng.", 3)])

add("trung_sot_ca_chua", "Trứng sốt cà chua", "Bữa sáng", 15, "Rất dễ", 28000, 2,
    "Trứng gà chần mềm trong sốt cà chua đậm vị, ăn cùng bánh mì hoặc cơm nóng đều ngon.",
    "mi_quang",
    [("Trứng gà", 4, "quả"), ("Cà chua", 3, "quả"), ("Hành tây", 0.5, "củ"), ("Tỏi băm", 2, "tép"),
     ("Rau thơm", 20, "g")],
    [S("Sơ chế", "Cà chua cắt múi cau, hành tây thái mỏng, tỏi băm nhỏ.", 4),
     S("Làm sốt", "Phi thơm tỏi và hành tây, cho cà chua vào xào đến khi mềm, nêm muối, đường và chút tiêu.", 6),
     S("Chần trứng", "Dùng muỗng tạo hố nhỏ trong sốt, đập từng quả trứng vào, đậy nắp 3–4 phút đến khi lòng trắng đông.", 4),
     S("Hoàn thiện", "Rắc rau thơm, dùng nóng cùng bánh mì hoặc cơm.", 1)])

add("trung_chien_hanh", "Trứng chiên hành lá", "Bữa sáng", 10, "Rất dễ", 18000, 2,
    "Trứng chiên vàng ươm, thơm hành lá, ăn kèm cơm nguội hoặc bánh mì cho bữa sáng gọn nhẹ.",
    "trung_chien",
    [("Trứng gà", 4, "quả"), ("Hành lá", 20, "g"), ("Nước mắm", 1, "muỗng"), ("Dầu ăn", 2, "muỗng")],
    [S("Đánh trứng", "Đập trứng vào tô, thêm hành lá thái nhỏ, nước mắm và chút tiêu rồi đánh đều.", 3),
     S("Chiên trứng", "Làm nóng dầu, đổ hỗn hợp trứng vào chảo, chiên lửa vừa đến khi mặt dưới vàng.", 4),
     S("Lật và hoàn thành", "Lật mặt, chiên thêm 1–2 phút rồi cắt miếng, dùng nóng.", 3)])

add("pancake_trai_cay", "Bánh pancake trái cây", "Bữa sáng", 20, "Dễ", 40000, 2,
    "Bánh pancake xốp mềm phủ trái cây tươi và mật ong, phù hợp bữa sáng cuối tuần của cả nhà.",
    "banh_xeo",
    [("Bột mì", 150, "g"), ("Trứng gà", 2, "quả"), ("Sữa tươi", 200, "ml"), ("Mật ong", 2, "muỗng"),
     ("Dâu tây hoặc việt quất", 100, "g"), ("Bơ lạt", 10, "g")],
    [S("Trộn bột", "Trộn bột mì, 1 muỗng đường và chút muối. Thêm trứng, sữa tươi, khuấy nhẹ đến khi vừa mịn.", 5),
     S("Nghỉ bột", "Để bột nghỉ 5 phút cho bánh xốp hơn.", 5),
     S("Chiên bánh", "Làm chảo nóng với chút bơ, múc một vá bột, chiên lửa nhỏ đến khi nổi bọt rồi lật mặt vàng đều.", 8),
     S("Trang trí", "Xếp bánh thành chồng, thêm trái cây tươi và rưới mật ong.", 2)])

add("khoai_tay_xao_bo", "Khoai tây xào thịt bò", "Bữa sáng", 20, "Dễ", 55000, 2,
    "Khoai tây vàng giòn xào cùng thịt bò băm đậm đà, ăn kèm trứng ốp la hoặc bánh mì nướng.",
    "bap_xao_bo",
    [("Khoai tây", 2, "củ"), ("Thịt bò băm", 150, "g"), ("Hành tây", 0.5, "củ"), ("Tỏi băm", 2, "tép"),
     ("Trứng gà", 2, "quả")],
    [S("Sơ chế khoai", "Gọt vỏ, cắt khoai tây hạt lựu, ngâm nước muối loãng 5 phút rồi để ráo.", 7),
     S("Chiên khoai", "Chiên khoai với ít dầu đến khi vàng giòn bên ngoài, vớt ra để ráo dầu.", 8),
     S("Xào bò", "Phi thơm tỏi, hành tây, cho bò băm vào xào săn, nêm muối, tiêu rồi cho khoai tây vào đảo đều.", 5),
     S("Ốp trứng", "Chiên trứng ốp la, dọn cùng khoai tây xào bò.", 3)])

add("pho_ga", "Phở gà", "Bữa sáng", 40, "Trung bình", 75000, 3,
    "Nước dùng gà trong, ngọt thanh cùng bánh phở mềm và rau thơm – bữa sáng truyền thống ấm bụng.",
    "pho_ga",
    [("Đùi gà", 500, "g"), ("Bánh phở", 400, "g"), ("Hành tây", 1, "củ"), ("Gừng", 1, "củ"),
     ("Hành lá", 30, "g"), ("Rau thơm", 30, "g"), ("Chanh", 1, "quả")],
    [S("Ninh nước dùng", "Nướng gừng và hành tây cho thơm, cho vào nồi cùng gà và 2 lít nước, ninh lửa nhỏ 25 phút, vớt bọt thường xuyên.", 25),
     S("Xé gà", "Vớt gà ra ngâm nước lạnh, xé sợi. Nêm nước dùng với muối, nước mắm, chút đường.", 5),
     S("Trụng bánh phở", "Trụng bánh phở qua nước sôi cho mềm, cho vào tô.", 3),
     S("Hoàn thiện", "Xếp gà xé, hành lá, rau thơm lên bánh phở, chan nước dùng thật nóng và vắt chanh.", 3)])

add("hu_tieu_ca_hoi", "Hủ tiếu cá hồi", "Bữa sáng", 25, "Dễ", 95000, 2,
    "Hủ tiếu nước dùng thanh nhẹ với cá hồi áp chảo béo ngậy, thêm ớt và ngò thơm.",
    "hu_tieu",
    [("Cá hồi fillet", 250, "g"), ("Hủ tiếu", 300, "g"), ("Hành lá", 20, "g"), ("Ớt", 1, "quả"),
     ("Gừng", 1, "lát"), ("Rau thơm", 20, "g")],
    [S("Nấu nước dùng", "Đun 1 lít nước cùng gừng và hành lá, nêm muối và chút nước mắm.", 8),
     S("Áp chảo cá", "Ướp cá hồi với muối, tiêu, áp chảo mỗi mặt 2–3 phút đến khi vàng nhẹ.", 6),
     S("Trụng hủ tiếu", "Trụng hủ tiếu qua nước sôi, xếp vào tô.", 3),
     S("Hoàn thiện", "Đặt cá hồi lên trên, chan nước dùng nóng, thêm ớt và rau thơm.", 3)])

add("banh_bap_thit_xe_dau_den", "Bánh bắp kẹp thịt xé đậu đen", "Bữa sáng", 30, "Trung bình", 50000, 2,
    "Bánh bắp nướng giòn nhẹ kẹp thịt gà xé, đậu đen và phô mai bào – đủ chất cho buổi sáng bận rộn.",
    "bo_luc_lac",
    [("Bột bắp", 200, "g"), ("Ức gà", 200, "g"), ("Đậu đen đã nấu", 100, "g"), ("Phô mai bào", 50, "g"),
     ("Hành tây", 0.5, "củ")],
    [S("Nhào bột", "Trộn bột bắp với 250ml nước ấm và chút muối, nhào đến khi mịn rồi chia thành 4 phần, ép dẹt.", 8),
     S("Luộc và xé gà", "Luộc ức gà chín, để nguội rồi xé sợi, trộn cùng hành tây thái nhỏ và gia vị.", 10),
     S("Nướng bánh", "Áp chảo bánh bắp hai mặt đến khi vàng, nướng thêm trong lò 5 phút cho phồng.", 8),
     S("Kẹp nhân", "Rạch bánh, nhồi gà xé, đậu đen và phô mai bào.", 3)])

add("banh_bap_pho_mai_bo_xe", "Bánh bắp phô mai bò xé", "Bữa sáng", 35, "Trung bình", 65000, 2,
    "Bánh bắp nóng hổi kẹp thịt bò hầm xé sợi và phô mai chảy – ăn một lần là nhớ.",
    "pho_bo",
    [("Bột bắp", 200, "g"), ("Thịt bò bắp", 250, "g"), ("Phô mai bào", 60, "g"), ("Hành tây", 0.5, "củ"),
     ("Tỏi băm", 2, "tép")],
    [S("Hầm bò", "Luộc bò với hành tây, tỏi và chút muối khoảng 20 phút đến khi mềm rồi xé sợi.", 20),
     S("Nhào bột", "Trộn bột bắp với nước ấm và muối, nặn thành 4 bánh dẹt.", 7),
     S("Nướng bánh", "Áp chảo mỗi mặt đến khi vàng giòn nhẹ.", 6),
     S("Kẹp nhân", "Rạch bánh, cho bò xé và phô mai vào, ép nóng 1 phút cho phô mai chảy.", 2)])

# ───────────────────────── BỮA TRƯA ─────────────────────────
add("com_chien_ga_rau_cu", "Cơm chiên gà rau củ", "Bữa trưa", 20, "Dễ", 45000, 2,
    "Cơm chiên tơi hạt cùng gà, trứng và rau củ nhiều màu sắc – món trưa nhanh cho cả nhà.",
    "com_chien",
    [("Cơm nguội", 400, "g"), ("Ức gà", 150, "g"), ("Trứng gà", 2, "quả"), ("Cà rốt", 0.5, "củ"),
     ("Đậu Hà Lan", 50, "g"), ("Hành lá", 20, "g")],
    [S("Sơ chế", "Thái gà và cà rốt hạt lựu, hành lá cắt nhỏ, tách riêng phần trắng.", 6),
     S("Xào gà", "Phi thơm phần trắng hành lá, cho gà vào xào chín, thêm cà rốt và đậu Hà Lan.", 5),
     S("Chiên cơm", "Đẩy nguyên liệu sang một bên, đánh trứng vào chảo, cho cơm nguội vào đảo tơi.", 6),
     S("Nêm nếm", "Nêm nước tương, tiêu, rắc hành lá và tắt bếp.", 2)])

add("mi_y_sot_ca_chua", "Mì Ý sốt cà chua", "Bữa trưa", 20, "Dễ", 40000, 2,
    "Mì Ý sợi dai quyện sốt cà chua chua ngọt thơm húng quế, đơn giản mà ngon.",
    "mi_y",
    [("Mì Ý", 200, "g"), ("Cà chua", 4, "quả"), ("Hành tây", 0.5, "củ"), ("Tỏi băm", 3, "tép"),
     ("Húng quế", 10, "g"), ("Dầu olive", 2, "muỗng")],
    [S("Luộc mì", "Luộc mì với nước sôi có muối theo thời gian trên bao bì, vớt ra để ráo.", 10),
     S("Nấu sốt", "Phi thơm tỏi và hành tây với dầu olive, cho cà chua cắt hạt lựu vào xào đến khi nhuyễn.", 8),
     S("Trộn mì", "Cho mì vào chảo sốt, đảo đều 1–2 phút, nêm muối, tiêu.", 2),
     S("Trang trí", "Rắc húng quế tươi và thưởng thức nóng.", 1)])

add("bun_thit_nuong_cha_gio", "Bún thịt nướng chả giò", "Bữa trưa", 35, "Trung bình", 80000, 2,
    "Bún tươi ăn kèm thịt heo nướng thơm lừng, chả giò giòn, rau sống và nước mắm chua ngọt.",
    "bun_cha",
    [("Thịt heo ba chỉ", 250, "g"), ("Bún tươi", 300, "g"), ("Chả giò", 4, "cuốn"), ("Dưa leo", 1, "quả"),
     ("Rau thơm", 50, "g"), ("Nước mắm", 3, "muỗng"), ("Tỏi băm", 2, "tép")],
    [S("Ướp thịt", "Ướp thịt heo thái lát với tỏi, nước mắm, đường, tiêu trong 20 phút.", 20),
     S("Nướng thịt", "Nướng thịt trên vỉ hoặc chảo đến khi vàng xém hai mặt.", 8),
     S("Chiên chả giò", "Chiên chả giò vàng giòn, để ráo dầu.", 5),
     S("Pha nước chấm và dọn", "Pha nước mắm với đường, chanh, tỏi ớt. Dọn bún cùng thịt, chả giò, dưa leo, rau thơm.", 3)])

add("com_suon_trung", "Cơm sườn trứng", "Bữa trưa", 35, "Trung bình", 70000, 2,
    "Sườn heo ướp mật ong nướng thơm, ăn cùng cơm nóng, trứng ốp la và dưa leo.",
    "suon_xao_chua_ngot",
    [("Sườn heo", 300, "g"), ("Gạo", 200, "g"), ("Trứng gà", 2, "quả"), ("Dưa leo", 1, "quả"),
     ("Mật ong", 1, "muỗng"), ("Tỏi băm", 2, "tép")],
    [S("Ướp sườn", "Ướp sườn với tỏi, nước mắm, mật ong và tiêu ít nhất 20 phút.", 20),
     S("Nấu cơm", "Vo gạo và nấu cơm trong lúc ướp sườn.", 15),
     S("Nướng sườn", "Nướng hoặc áp chảo sườn lửa vừa, lật đều đến khi chín vàng thơm.", 12),
     S("Chiên trứng và dọn", "Chiên trứng ốp la, dọn cơm cùng sườn, trứng và dưa leo.", 4)])

add("burger_ga_gion", "Burger gà giòn", "Bữa trưa", 30, "Trung bình", 70000, 2,
    "Bánh burger mềm kẹp gà chiên giòn, rau xà lách, cà chua và sốt kem chua nhẹ.",
    "ga_hap_gung",
    [("Bánh burger", 2, "cái"), ("Ức gà", 250, "g"), ("Bột chiên giòn", 80, "g"), ("Xà lách", 40, "g"),
     ("Cà chua", 1, "quả"), ("Sốt mayonnaise", 2, "muỗng")],
    [S("Ướp gà", "Cắt ức gà thành miếng dày vừa, ướp muối, tiêu, tỏi 15 phút.", 15),
     S("Chiên gà", "Nhúng gà vào trứng rồi lăn bột chiên giòn, chiên vàng đến khi chín.", 8),
     S("Nướng bánh", "Nướng nhẹ hai nửa bánh burger cho thơm.", 2),
     S("Lắp burger", "Phết sốt, xếp xà lách, cà chua, gà giòn rồi úp nắp bánh.", 3)])

add("ga_chien_gion", "Gà chiên giòn", "Bữa trưa", 35, "Trung bình", 85000, 3,
    "Đùi gà chiên vàng giòn rụm bên ngoài, mềm ngọt bên trong, chấm tương ớt hoặc sốt chua ngọt.",
    "ga_chien",
    [("Đùi gà", 600, "g"), ("Bột chiên giòn", 120, "g"), ("Sữa tươi", 100, "ml"), ("Tỏi băm", 3, "tép"),
     ("Dầu ăn", 500, "ml")],
    [S("Ướp gà", "Ướp gà với muối, tiêu, tỏi băm và sữa tươi trong 20 phút cho mềm.", 20),
     S("Áo bột", "Lăn gà qua bột chiên giòn, ép nhẹ cho bột bám đều.", 4),
     S("Chiên gà", "Chiên ngập dầu lửa vừa 10–12 phút đến khi chín vàng, vớt ra để ráo.", 12),
     S("Thưởng thức", "Dùng nóng cùng sốt chua ngọt hoặc tương ớt.", 1)])

add("com_ga_nuong_chanh", "Cơm gà nướng chanh", "Bữa trưa", 45, "Trung bình", 90000, 3,
    "Gà nướng cùng cơm thơm, chanh và ớt chuông, tất cả nấu chung một nồi nên rất tiện.",
    "chao_ga",
    [("Đùi gà", 500, "g"), ("Gạo", 250, "g"), ("Ớt chuông", 1, "quả"), ("Chanh", 1, "quả"),
     ("Tỏi băm", 3, "tép"), ("Hành tây", 0.5, "củ")],
    [S("Ướp gà", "Ướp gà với tỏi, nước cốt nửa quả chanh, muối và tiêu trong 20 phút.", 20),
     S("Áp chảo gà", "Áp chảo gà cho da vàng rồi lấy ra.", 6),
     S("Xào gạo", "Dùng chính chảo đó xào hành tây, ớt chuông, đảo gạo cho thấm mỡ, thêm 450ml nước.", 6),
     S("Nướng chín", "Xếp gà lên trên cơm, đậy nắp nấu lửa nhỏ 15 phút đến khi cơm chín, vắt thêm chanh.", 15)])

add("thit_vien_sot_ca_chua", "Thịt viên sốt cà chua", "Bữa trưa", 35, "Dễ", 70000, 3,
    "Thịt viên mềm mọng sốt cà chua đậm đà, ăn với cơm hoặc bánh mì đều hợp.",
    "bun_bo",
    [("Thịt heo xay", 300, "g"), ("Cà chua", 4, "quả"), ("Hành tây", 0.5, "củ"), ("Tỏi băm", 2, "tép"),
     ("Khoai tây", 2, "củ"), ("Hành lá", 15, "g")],
    [S("Vo viên", "Trộn thịt xay với hành lá, tỏi, muối, tiêu, vo thành viên vừa ăn.", 10),
     S("Làm sốt", "Phi tỏi, hành tây, xào cà chua đến khi mềm nhuyễn, thêm 300ml nước.", 8),
     S("Nấu thịt viên", "Thả thịt viên và khoai tây cắt khối vào sốt, nấu lửa nhỏ 15 phút.", 15),
     S("Nêm nếm", "Nêm lại muối, đường cho vừa miệng rồi rắc hành lá.", 2)])

add("ga_cuon_pho_mai_chien", "Gà cuộn phô mai chiên", "Bữa trưa", 40, "Khó", 85000, 2,
    "Ức gà cuộn phô mai chiên vàng giòn, cắt ra phô mai chảy béo ngậy.",
    "bun_rieu",
    [("Ức gà", 300, "g"), ("Phô mai lát", 4, "lát"), ("Trứng gà", 1, "quả"), ("Bột chiên xù", 80, "g"),
     ("Rau thơm", 15, "g")],
    [S("Cán gà", "Rạch đôi ức gà, cán mỏng, ướp muối và tiêu.", 8),
     S("Cuộn nhân", "Đặt phô mai và rau thơm lên miếng gà, cuộn chặt, cố định bằng tăm.", 8),
     S("Áo bột", "Lăn gà qua trứng đánh tan rồi bột chiên xù.", 4),
     S("Chiên", "Chiên ngập dầu lửa vừa 8–10 phút đến khi vàng giòn, để ráo dầu và cắt khúc.", 12)])

add("ga_nuong_bo_toi", "Gà nướng bơ tỏi", "Bữa trưa", 50, "Dễ", 95000, 3,
    "Đùi gà nướng bơ tỏi vàng óng, thơm lừng, ăn kèm khoai tây hoặc salad.",
    "com_ga_hoi_an",
    [("Đùi gà", 600, "g"), ("Bơ lạt", 30, "g"), ("Tỏi băm", 4, "tép"), ("Khoai tây", 2, "củ"),
     ("Rau thơm", 10, "g")],
    [S("Ướp gà", "Trộn bơ mềm với tỏi băm, muối, tiêu, xoa đều lên đùi gà, ướp 20 phút.", 20),
     S("Xếp khay", "Xếp khoai tây cắt khối cùng gà vào khay nướng.", 5),
     S("Nướng", "Nướng ở 200°C khoảng 30 phút, lật gà một lần cho vàng đều.", 30),
     S("Hoàn thiện", "Rắc rau thơm, rưới nước tiết ra từ gà lên trên.", 2)])

# ───────────────────────── BỮA TỐI ─────────────────────────
add("thit_kho_to", "Thịt kho tộ", "Bữa tối", 60, "Dễ", 95000, 4,
    "Thịt ba chỉ kho đậm đà với nước màu, thơm mùi tiêu hành, ăn với cơm trắng cực kỳ hao cơm.",
    "thit_kho",
    [("Thịt heo ba chỉ", 500, "g"), ("Trứng gà", 4, "quả"), ("Hành tím", 3, "củ"), ("Nước mắm", 3, "muỗng"),
     ("Đường", 2, "muỗng")],
    [S("Luộc sơ thịt", "Cắt thịt ba chỉ miếng vuông, luộc sơ 3 phút rồi rửa sạch.", 6),
     S("Làm nước màu", "Thắng đường đến khi vàng cánh gián, cho thịt vào đảo cho săn lại.", 6),
     S("Kho thịt", "Thêm hành tím, nước mắm, nước dừa hoặc nước lọc ngập thịt, kho lửa nhỏ 40 phút.", 40),
     S("Thêm trứng", "Cho trứng luộc đã bóc vỏ vào, kho thêm 10 phút đến khi nước sánh.", 10)])

add("ca_nuong_la_chuoi", "Cá nướng lá chuối", "Bữa tối", 40, "Trung bình", 110000, 3,
    "Cá phi lê ướp nghệ, sả, ớt gói lá chuối nướng, giữ trọn vị ngọt và hương thơm đặc trưng.",
    "canh_chua",
    [("Cá phi lê", 500, "g"), ("Lá chuối", 2, "tờ"), ("Sả", 2, "cây"), ("Ớt", 2, "quả"), ("Nghệ", 1, "lát"),
     ("Tỏi băm", 2, "tép")],
    [S("Ướp cá", "Ướp cá với sả băm, ớt, nghệ, tỏi, muối, nước mắm trong 20 phút.", 20),
     S("Gói lá chuối", "Trụng sơ lá chuối cho mềm, đặt cá lên và gói chặt.", 5),
     S("Nướng", "Nướng trên vỉ hoặc lò 200°C khoảng 15 phút, lật một lần giữa chừng.", 15),
     S("Dọn món", "Mở lá, rắc thêm rau thơm và dùng nóng với cơm.", 2)])

add("hai_san_sot_ca_chua", "Hải sản sốt cà chua", "Bữa tối", 30, "Trung bình", 150000, 3,
    "Mực, nghêu và tôm ninh trong sốt cà chua thơm tỏi, chấm bánh mì nóng giòn.",
    "ca_kho",
    [("Mực ống", 200, "g"), ("Nghêu", 300, "g"), ("Tôm thẻ", 200, "g"), ("Cà chua", 4, "quả"),
     ("Tỏi băm", 3, "tép"), ("Rau thơm", 15, "g")],
    [S("Sơ chế hải sản", "Ngâm nghêu cho nhả cát, làm sạch mực và tôm, cắt mực khoanh.", 10),
     S("Nấu sốt", "Phi tỏi, xào cà chua băm đến nhuyễn, thêm 200ml nước, nêm muối, đường.", 8),
     S("Thả hải sản", "Cho nghêu vào trước, khi mở miệng thì thêm mực và tôm, nấu thêm 4–5 phút.", 7),
     S("Hoàn thiện", "Rắc rau thơm, dùng nóng cùng bánh mì.", 1)])

add("ga_xao_ca_chua", "Gà xào cà chua", "Bữa tối", 25, "Dễ", 70000, 3,
    "Gà xào cà chua chua ngọt vừa vặn, hành lá thơm, ăn với cơm nóng rất đưa cơm.",
    "rau_muong_xao",
    [("Ức gà", 350, "g"), ("Cà chua", 4, "quả"), ("Hành lá", 20, "g"), ("Tỏi băm", 2, "tép"),
     ("Nước mắm", 2, "muỗng")],
    [S("Ướp gà", "Thái gà miếng vừa ăn, ướp tỏi, nước mắm, tiêu 10 phút.", 10),
     S("Xào gà", "Xào gà lửa lớn đến khi săn, vớt ra đĩa.", 5),
     S("Xào cà chua", "Phi tỏi, xào cà chua đến khi mềm nhưng còn nguyên hình.", 5),
     S("Gộp lại", "Cho gà vào đảo đều, nêm đường, muối, rắc hành lá rồi tắt bếp.", 4)])

add("dui_ga_quay_dau_ha_lan", "Đùi gà quay đậu Hà Lan", "Bữa tối", 45, "Trung bình", 80000, 2,
    "Đùi gà quay da giòn vàng, ăn cùng đậu Hà Lan xào thịt xông khói, bữa tối đầy đủ chất.",
    "banh_cuon",
    [("Đùi gà", 2, "cái"), ("Đậu Hà Lan", 150, "g"), ("Thịt xông khói", 50, "g"), ("Bơ lạt", 15, "g"),
     ("Tỏi băm", 2, "tép")],
    [S("Ướp gà", "Xoa muối, tiêu, tỏi và chút bơ lên đùi gà, để 20 phút.", 20),
     S("Quay gà", "Quay trong lò 200°C khoảng 30 phút đến khi da vàng giòn.", 30),
     S("Xào đậu", "Xào thịt xông khói cho ra mỡ, thêm đậu Hà Lan, nêm nhẹ.", 5),
     S("Dọn món", "Bày đùi gà cạnh đậu Hà Lan, rưới nước tiết gà lên.", 2)])

add("thit_nuong_bbq", "Thịt nướng BBQ kiểu Việt", "Bữa tối", 40, "Trung bình", 120000, 3,
    "Thịt heo, xúc xích ướp sả, mật ong nướng than thơm lừng, ăn kèm rau sống và nước chấm.",
    "ga_nuong_sa_te",
    [("Thịt heo nạc vai", 400, "g"), ("Xúc xích", 3, "cây"), ("Sả", 2, "cây"), ("Mật ong", 2, "muỗng"),
     ("Tỏi băm", 3, "tép"), ("Rau sống", 100, "g")],
    [S("Ướp thịt", "Ướp thịt thái miếng với sả, tỏi, mật ong, nước mắm và tiêu ít nhất 30 phút.", 30),
     S("Chuẩn bị rau", "Rửa sạch rau sống, để ráo.", 5),
     S("Nướng", "Nướng thịt và xúc xích trên than hoặc lò đến khi chín xém đều.", 12),
     S("Thưởng thức", "Dùng nóng cùng rau sống, bún hoặc cơm và nước chấm.", 2)])

add("dau_trang_ham_ca_chua", "Đậu trắng hầm cà chua xúc xích", "Bữa tối", 35, "Dễ", 55000, 3,
    "Đậu trắng mềm hầm trong sốt cà chua cùng xúc xích, ăn với khoai tây nghiền hoặc bánh mì.",
    "banh_canh",
    [("Đậu trắng đã nấu", 300, "g"), ("Xúc xích", 3, "cây"), ("Cà chua", 3, "quả"), ("Hành tây", 1, "củ"),
     ("Khoai tây", 2, "củ")],
    [S("Xào hành và xúc xích", "Phi hành tây, cho xúc xích cắt khoanh vào xào thơm.", 6),
     S("Thêm cà chua", "Cho cà chua băm vào xào nhuyễn, thêm 200ml nước.", 6),
     S("Hầm đậu", "Cho đậu trắng vào hầm lửa nhỏ 15 phút đến khi sốt sệt.", 15),
     S("Nghiền khoai", "Luộc và nghiền khoai tây cùng chút bơ để ăn kèm.", 8)])

# ───────────────────────── MÓN CHAY ─────────────────────────
add("dau_hu_sot_ca_chua", "Đậu hũ sốt cà chua", "Món chay", 20, "Rất dễ", 35000, 3,
    "Đậu hũ non sốt cà chua đậm vị, thơm hành lá, món chay đơn giản ăn với cơm trắng.",
    "dau_phu_sot_ca",
    [("Đậu hũ", 4, "bìa"), ("Cà chua", 3, "quả"), ("Hành lá", 20, "g"), ("Tỏi băm", 2, "tép"),
     ("Nước tương", 1, "muỗng")],
    [S("Chiên đậu hũ", "Cắt đậu hũ miếng vuông, chiên vàng nhẹ các mặt rồi vớt ra.", 8),
     S("Xào sốt", "Phi tỏi, xào cà chua đến khi mềm, nêm nước tương, chút đường và muối.", 6),
     S("Om đậu", "Cho đậu hũ vào, om lửa nhỏ 4–5 phút cho thấm sốt.", 5),
     S("Hoàn thiện", "Rắc hành lá, tiêu rồi dùng nóng.", 1)])

add("cai_xanh_xao_toi", "Cải xanh xào tỏi", "Món chay", 10, "Rất dễ", 22000, 3,
    "Cải xanh xào tỏi giòn ngọt, giữ màu xanh bắt mắt, món rau thanh đạm cho bữa cơm gia đình.",
    "banh_mi",
    [("Cải xanh", 400, "g"), ("Tỏi băm", 4, "tép"), ("Dầu ăn", 2, "muỗng"), ("Nước tương", 1, "muỗng")],
    [S("Sơ chế rau", "Nhặt, rửa sạch cải, cắt khúc vừa ăn rồi để ráo.", 4),
     S("Phi tỏi", "Làm nóng dầu, phi thơm tỏi băm.", 2),
     S("Xào rau", "Cho cải vào xào lửa lớn 2–3 phút, nêm muối, nước tương và chút đường.", 4)])

add("sup_nam_kem", "Súp nấm kem", "Món chay", 25, "Dễ", 45000, 2,
    "Súp nấm kem béo mịn, thơm bơ và hành tây, dùng kèm bánh mì nướng giòn.",
    "goi_cuon",
    [("Nấm mỡ", 250, "g"), ("Hành tây", 0.5, "củ"), ("Sữa tươi", 250, "ml"), ("Bơ lạt", 15, "g"),
     ("Hành lá", 10, "g")],
    [S("Xào nấm", "Thái nấm lát mỏng, phi hành tây với bơ rồi xào nấm đến khi tiết nước.", 8),
     S("Nấu súp", "Thêm 300ml nước, nấu sôi 8 phút rồi xay nhuyễn bằng máy xay cầm tay.", 10),
     S("Thêm sữa", "Đổ sữa tươi vào, đun lửa nhỏ 3–4 phút, nêm muối và tiêu.", 4),
     S("Dọn súp", "Múc ra tô, rắc hành lá thái nhỏ và tiêu xay.", 1)])


# ───────────────────────── SINH TỆP ─────────────────────────
def rid(key):
    return str(uuid.uuid5(NS, "smartcook-recipe-" + key))


def sql_str(value):
    return "N'" + str(value).replace("'", "''") + "'"


def num(value):
    return str(value).rstrip("0").rstrip(".") if isinstance(value, float) else str(value)


def build_sql():
    out = [
        "-- V10: Bo sung thu vien cong thuc da dang (sang / trua / toi / mon chay).",
        "-- Nguon du lieu: tools/generate_recipe_catalog.py (khong sua tay tep nay).",
        "-- Moi cong thuc duoc chen o dang idempotent (chi them khi chua ton tai).",
        "",
    ]
    for r in R:
        out.append(f"-- {r['name']}")
        out.append(f"DECLARE @id UNIQUEIDENTIFIER = '{rid(r['key'])}';")
        out.append("IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)")
        out.append("BEGIN")
        out.append("    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)")
        out.append(f"    VALUES (@id, {sql_str(r['name'])}, {sql_str(r['cat'])}, {r['minutes']}, {sql_str(r['diff'])}, "
                   f"{r['cost']}, {r['servings']}, {sql_str(r['desc'])}, {sql_str(r['img'])});")
        out.append("")
        out.append("    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES")
        rows = [f"    (NEWID(), @id, {sql_str(n)}, {num(a)}, {sql_str(u)})" for n, a, u in r["ing"]]
        out.append(",\n".join(rows) + ";")
        out.append("")
        out.append("    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES")
        rows = [f"    (NEWID(), @id, {i}, {sql_str(t)}, {sql_str(c)}, {m})"
                for i, (t, c, m) in enumerate(r["steps"], 1)]
        out.append(",\n".join(rows) + ";")
        out.append("END;")
        out.append("GO")
        out.append("")
    return "\n".join(out)


def dart_str(value):
    return "'" + str(value).replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$") + "'"


def build_dart():
    out = [
        "// GENERATED FILE — không sửa tay. Nguồn: tools/generate_recipe_catalog.py",
        "import '../models/app_models.dart';",
        "",
        "/// Thư viện công thức mẫu (sáng / trưa / tối / món chay) dùng cho chế độ Demo",
        "/// không cần Backend, trùng với dữ liệu seed V10 của Backend.",
        "List<Recipe> buildSampleRecipeCatalog() => [",
    ]
    for r in R:
        out.append("      Recipe(")
        out.append(f"        id: {dart_str(rid(r['key']))},")
        out.append(f"        name: {dart_str(r['name'])},")
        out.append(f"        category: {dart_str(r['cat'])},")
        out.append(f"        minutes: {r['minutes']},")
        out.append(f"        difficulty: {dart_str(r['diff'])},")
        out.append(f"        cost: {r['cost']},")
        out.append(f"        servings: {r['servings']},")
        out.append(f"        description: {dart_str(r['desc'])},")
        out.append(f"        imageUrl: {dart_str(r['img'])},")
        out.append("        ingredients: [")
        for n, a, u in r["ing"]:
            out.append(f"          RecipeIngredient({dart_str(n)}, {float(a)}, {dart_str(u)}),")
        out.append("        ],")
        out.append("        steps: [")
        for _, c, _m in r["steps"]:
            out.append(f"          {dart_str(c)},")
        out.append("        ],")
        out.append("      ),")
    out.append("    ];")
    out.append("")
    return "\n".join(out)


if __name__ == "__main__":
    sql_path = ROOT / "backend/src/main/resources/db/migration/V10__bo_sung_thu_vien_cong_thuc_da_dang.sql"
    dart_path = ROOT / "frontend/lib/core/recipe_catalog.dart"
    sql_path.write_text(build_sql(), encoding="utf-8", newline="\n")
    dart_path.write_text(build_dart(), encoding="utf-8", newline="\n")
    from collections import Counter
    print("Tổng công thức mới:", len(R))
    print(dict(Counter(r["cat"] for r in R)))
    print("Khóa trùng:", len(R) - len({r['key'] for r in R}))
