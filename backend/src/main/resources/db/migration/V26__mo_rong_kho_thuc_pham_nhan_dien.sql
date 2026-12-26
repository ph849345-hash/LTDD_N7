-- Mở rộng kho thực phẩm & đồ ăn chế biến phổ biến trong tủ lạnh Việt Nam để AI Camera nhận diện
-- và tự động tra cứu chuẩn dinh dưỡng / khối lượng khẩu phần sát thực tế.

DECLARE @MoreFoods TABLE (
    ten_vi NVARCHAR(150),
    ten_en NVARCHAR(150),
    ten_chuan_hoa NVARCHAR(150),
    nhom NVARCHAR(60),
    trang_thai NVARCHAR(20),
    don_vi NVARCHAR(30),
    khau_phan_g DECIMAL(8,2),
    calo DECIMAL(8,2),
    protein DECIMAL(8,2),
    carb DECIMAL(8,2),
    beo DECIMAL(8,2),
    xo DECIMAL(8,2),
    duong DECIMAL(8,2),
    natri DECIMAL(9,2),
    ma_usda NVARCHAR(50),
    tu_khoa NVARCHAR(500)
);

INSERT INTO @MoreFoods VALUES
-- TRUNG & DAM CHE BIEN SAN TRONG TU LANH
(N'Trứng vịt', N'Egg, duck, whole, fresh, raw', N'trung vit', N'Thực phẩm', N'song', N'quả', 70, 185, 12.8, 1.5, 13.8, 0, 0.9, 146, N'FDC-172185', N'trung vit,hot vit,trung vit lon'),
(N'Trứng cút', N'Egg, quail, whole, fresh, raw', N'trung cut', N'Thực phẩm', N'song', N'quả', 10, 158, 13.1, 0.4, 11.1, 0, 0.4, 141, N'FDC-172191', N'trung cut,hot cut'),
(N'Giò lụa / Chả lụa', N'Vietnamese pork sausage (Gio lua)', N'gio lua', N'Thịt & Hải sản', N'chin', N'g', 100, 180, 17.5, 2.0, 11.5, 0, 0.5, 780, N'VN-GIO-LUA', N'gio lua,cha lua,cha que,gio thu'),
(N'Chả cá thác lác', N'Fish cake / Fish paste, cooked', N'cha ca', N'Thịt & Hải sản', N'chin', N'g', 100, 142, 16.2, 4.5, 6.4, 0, 0.8, 560, N'VN-CHA-CA', N'cha ca,cha ca thac lac,ca vien'),
(N'Xúc xích', N'Frankfurter / Sausage, pork/beef', N'xuc xich', N'Thịt & Hải sản', N'chin', N'cây', 50, 290, 12.0, 3.5, 25.5, 0, 1.2, 920, N'FDC-174575', N'xuc xich,xuc xich tiet trung,ham,jambon'),
(N'Lạp xưởng', N'Chinese pork sausage (Lap cheong)', N'lap xuong', N'Thịt & Hải sản', N'chin', N'cây', 45, 440, 18.0, 12.0, 36.0, 0, 10.0, 1150, N'VN-LAP-XUONG', N'lap xuong,lap cheong'),
(N'Đùi gà', N'Chicken, drumsticks, meat only, raw', N'dui ga', N'Thịt & Hải sản', N'song', N'g', 150, 155, 19.6, 0, 7.8, 0, 0, 88, N'FDC-171116', N'dui ga,canh ga,thit ga'),
(N'Cá thu / Cá nục', N'Mackerel, fresh, raw', N'ca thu', N'Thịt & Hải sản', N'song', N'g', 120, 189, 19.0, 0, 11.9, 0, 0, 89, N'FDC-175119', N'ca thu,ca nuc,ca cam,ca moi'),
(N'Nghêu / Sò / Hến', N'Clams, mixed species, raw', N'ngheu so', N'Thịt & Hải sản', N'song', N'g', 150, 74, 12.8, 2.6, 1.0, 0, 0, 56, N'FDC-174185', N'ngheu,so,hen,ngao'),
(N'Thịt vịt', N'Duck, meat only, raw', N'thit vit', N'Thịt & Hải sản', N'song', N'g', 150, 135, 18.3, 0, 5.9, 0, 0, 74, N'FDC-171494', N'thit vit,vit'),
(N'Thức ăn thừa / Món mặn nấu sẵn', N'Mixed cooked meat dish leftovers', N'thuc an thua', N'Thức ăn thừa', N'chin', N'phần', 180, 185, 13.5, 10.0, 10.2, 0.8, 2.5, 480, N'VN-LEFTOVER', N'thuc an thua,do an thua,mon kho,thit kho,ca kho,ca chien,do xao'),

-- RAU LA, CU QUA, NAM VIET NAM
(N'Bắp cải', N'Cabbage, raw', N'bap cai', N'Rau củ', N'song', N'g', 150, 25, 1.3, 5.8, 0.1, 2.5, 3.2, 18, N'FDC-169975', N'bap cai,bap cai tim,cai thao'),
(N'Mồng tơi / Rau đay / Rau dền', N'Malabar spinach / Amaranth leaves, raw', N'rau mong toi', N'Rau củ', N'song', N'bó', 200, 19, 1.8, 3.4, 0.3, 2.1, 0, 42, N'FDC-169254', N'mong toi,rau mong toi,rau den,rau day,rau ngot'),
(N'Mướp đắng / Khổ qua', N'Bitter melon / Balsam-pear, raw', N'muop dang', N'Rau củ', N'song', N'quả', 130, 17, 1.0, 3.7, 0.2, 2.8, 0, 5, N'FDC-168393', N'muop dang,kho qua'),
(N'Mướp hương / Bầu xanh', N'Bottle gourd / Luffa, raw', N'muop bau', N'Rau củ', N'song', N'quả', 220, 15, 0.7, 3.4, 0.1, 1.0, 1.8, 2, N'FDC-169232', N'muop,muop huong,bau,qua bau'),
(N'Đậu bắp', N'Okra, raw', N'dau bap', N'Rau củ', N'song', N'g', 100, 33, 1.9, 7.5, 0.2, 3.2, 1.5, 7, N'FDC-169260', N'dau bap,muop tay'),
(N'Su su', N'Chayote fruit, raw', N'su su', N'Rau củ', N'song', N'quả', 180, 19, 0.8, 4.5, 0.1, 1.7, 1.7, 2, N'FDC-170400', N'su su,ngon su su'),
(N'Củ cải trắng', N'Radishes, oriental / Daikon, raw', N'cu cai trang', N'Rau củ', N'song', N'củ', 180, 18, 0.6, 4.1, 0.1, 1.6, 2.5, 21, N'FDC-169276', N'cu cai trang,cu cai,su hao'),
(N'Ớt chuông', N'Peppers, sweet, red/green, raw', N'ot chuong', N'Rau củ', N'song', N'quả', 140, 26, 1.0, 6.0, 0.3, 2.1, 4.2, 4, N'FDC-170108', N'ot chuong,ot da lat'),
(N'Hành tím', N'Shallots, raw', N'hanh tim', N'Gia vị', N'song', N'củ', 15, 72, 2.5, 16.8, 0.1, 3.2, 7.9, 12, N'FDC-170499', N'hanh tim,hanh kho,cu hanh tim'),
(N'Nấm kim châm / Nấm đùi gà', N'Mushrooms, enoki / king oyster, raw', N'nam kim cham', N'Rau củ', N'song', N'gói', 150, 37, 2.7, 7.8, 0.3, 2.7, 0.2, 3, N'FDC-168436', N'nam kim cham,nam dui ga,nam tui'),

-- TRAI CAY BO SUNG
(N'Thanh long', N'Dragon fruit (Pitaya), raw', N'thanh long', N'Trái cây', N'song', N'quả', 250, 51, 1.1, 12.4, 0.4, 3.0, 7.8, 1, N'VN-PITAYA', N'thanh long,thanh long do'),
(N'Ổi', N'Guavas, common, raw', N'oi', N'Trái cây', N'song', N'quả', 150, 68, 2.6, 14.3, 1.0, 5.4, 8.9, 2, N'FDC-173044', N'oi,qua oi'),
(N'Nho tươi', N'Grapes, red or green, raw', N'nho', N'Trái cây', N'song', N'g', 150, 69, 0.7, 18.1, 0.2, 0.9, 15.5, 2, N'FDC-174682', N'nho,nho tuoi,nho den,nho xanh'),
(N'Bưởi', N'Pomelo / Pummelo, raw', N'buoi', N'Trái cây', N'song', N'g', 150, 38, 0.8, 9.6, 0.0, 1.0, 7.0, 1, N'FDC-169116', N'buoi,mui buoi'),

-- SUA, DO UONG & GIA VI CHAI/LO TRONG CANH TU
(N'Sữa đặc có đường', N'Milk, condensed, sweetened', N'sua dac', N'Sữa & Đồ uống', N'chin', N'ml', 20, 321, 7.9, 54.4, 8.7, 0, 54.4, 127, N'FDC-171269', N'sua dac,sua ong tho,ngoi sao phuong nam'),
(N'Sữa đậu nành', N'Soymilk, original', N'sua dau nanh', N'Sữa & Đồ uống', N'chin', N'ml', 200, 45, 2.9, 3.9, 1.8, 0.5, 2.5, 42, N'FDC-175215', N'sua dau nanh,fami,sua hat'),
(N'Sốt Mayonnaise', N'Mayonnaise dressing', N'sot mayonnaise', N'Gia vị', N'chin', N'muỗng canh', 15, 680, 1.0, 0.6, 75.0, 0, 0.6, 635, N'FDC-171009', N'mayonnaise,sot mayonnaise,kewpie'),
(N'Sa tế', N'Chili oil / Satay paste (Sa te)', N'sa te', N'Gia vị', N'chin', N'muỗng cà phê', 5, 450, 2.0, 14.0, 42.0, 3.0, 4.0, 1650, N'VN-SA-TE', N'sa te,sot sa te,ot chung dau'),
(N'Nước tương me / Mè rang / Nước chấm', N'Sesame / Dipping sauce', N'nuoc cham', N'Gia vị', N'chin', N'ml', 15, 110, 1.5, 14.0, 5.2, 0.5, 10.0, 1800, N'VN-SAUCE', N'nuoc cham,sot me rang,nuoc mam chua ngot'),
(N'Cà phê sữa / Trà sữa hộp', N'Ready-to-drink coffee/milk tea', N'do uong dong chai', N'Sữa & Đồ uống', N'chin', N'chai', 240, 62, 1.2, 10.5, 1.6, 0, 9.8, 38, N'VN-RTD-DRINK', N'ca phe,tra sua,nuoc ngot,tra xanh,nuoc ep');

INSERT INTO dbo.thuc_pham_dinh_duong (
    id, ten_tieng_viet, ten_tieng_anh, ten_chuan_hoa, nhom_thuc_pham,
    trang_thai_che_bien, don_vi_mac_dinh, khoi_luong_khau_phan_g,
    calo_100g, protein_100g, carb_100g, chat_beo_100g, chat_xo_100g, duong_100g, natri_mg_100g,
    nguon_du_lieu, ma_nguon_ngoai, tu_khoa_tim_kiem
)
SELECT
    NEWID(), f.ten_vi, f.ten_en, f.ten_chuan_hoa, f.nhom,
    f.trang_thai, f.don_vi, f.khau_phan_g,
    f.calo, f.protein, f.carb, f.beo, f.xo, f.duong, f.natri,
    N'USDA FoodData Central', f.ma_usda, f.tu_khoa
FROM @MoreFoods f
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.thuc_pham_dinh_duong t
    WHERE t.ten_chuan_hoa = f.ten_chuan_hoa
      AND t.trang_thai_che_bien = f.trang_thai
);
GO
