-- V24: Ket noi dinh duong voi Tu lanh thong minh, Cong thuc nau an, Hoan thanh mon an chong trung lap
-- va nap kho du lieu dinh duong chuan tu USDA FoodData Central (phan biet song / chin).

-- 1. Bo sung thong tin dinh duong luu kem nguyen lieu trong tu lanh thong minh
IF COL_LENGTH('dbo.nguyen_lieu_tu_lanh', 'thuc_pham_id') IS NULL
BEGIN
    ALTER TABLE dbo.nguyen_lieu_tu_lanh ADD
        thuc_pham_id UNIQUEIDENTIFIER NULL,
        khoi_luong_g DECIMAL(8,2) NULL,
        trang_thai_che_bien NVARCHAR(20) NOT NULL CONSTRAINT DF_nltl_trang_thai DEFAULT N'song',
        calo_100g DECIMAL(8,2) NULL,
        protein_100g DECIMAL(8,2) NULL,
        carb_100g DECIMAL(8,2) NULL,
        chat_beo_100g DECIMAL(8,2) NULL,
        chat_xo_100g DECIMAL(8,2) NULL,
        duong_100g DECIMAL(8,2) NULL,
        natri_mg_100g DECIMAL(9,2) NULL;

    ALTER TABLE dbo.nguyen_lieu_tu_lanh
        ADD CONSTRAINT FK_nltl_thuc_pham FOREIGN KEY (thuc_pham_id) REFERENCES dbo.thuc_pham_dinh_duong(id);
END;
GO

-- 2. Chong luu trung lap nhat ky an uong theo ma phien nau (cookingSessionId)
IF COL_LENGTH('dbo.nhat_ky_an_uong', 'ma_phien_nau') IS NULL
BEGIN
    ALTER TABLE dbo.nhat_ky_an_uong ADD ma_phien_nau NVARCHAR(80) NULL;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'UX_nkau_tai_khoan_phien_nau'
      AND object_id = OBJECT_ID('dbo.nhat_ky_an_uong')
)
BEGIN
    CREATE UNIQUE INDEX UX_nkau_tai_khoan_phien_nau
        ON dbo.nhat_ky_an_uong(tai_khoan_id, ma_phien_nau)
        WHERE ma_phien_nau IS NOT NULL;
END;
GO

-- 3. Bang theo doi phien tru nguyen lieu tu lanh de chong tru trung lap khi bam "Hoan thanh mon an"
IF OBJECT_ID('dbo.nhat_ky_tru_tu_lanh', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.nhat_ky_tru_tu_lanh (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        ma_phien_nau NVARCHAR(80) NOT NULL,
        cong_thuc_id UNIQUEIDENTIFIER NULL,
        ten_mon NVARCHAR(200) NULL,
        khau_phan_nau DECIMAL(5,2) NOT NULL DEFAULT 1.00,
        so_nguyen_lieu_tru INT NOT NULL DEFAULT 0,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_nkttl_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id),
        CONSTRAINT UQ_nkttl_tai_khoan_phien UNIQUE (tai_khoan_id, ma_phien_nau)
    );
END;
GO

-- 4. Nap kho du lieu dinh duong chuan (USDA FoodData Central SR Legacy / Foundation Foods)
-- Phan biet ro trang_thai_che_bien: 'song' (thuc pham song/tuoi) va 'chin' (da nau chin/che bien).
DECLARE @Foods TABLE (
    ten_vi NVARCHAR(200),
    ten_en NVARCHAR(200),
    ten_chuan_hoa NVARCHAR(200),
    nhom NVARCHAR(80),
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
    ma_usda NVARCHAR(80),
    tu_khoa NVARCHAR(500)
);

INSERT INTO @Foods VALUES
-- THIT, GIA CAM, HAI SAN, TRUNG, DAU HU (SONG & CHIN)
(N'Thịt bò nạc', N'Beef, lean, raw', N'thit bo', N'Thịt & Hải sản', N'song', N'g', 100, 143, 21.4, 0, 5.9, 0, 0, 58, N'FDC-174036', N'thit bo,bo nac,thit bo tuoi,bo thai lat,bap bo,thit bo phi le'),
(N'Thịt bò (đã nấu chín)', N'Beef, lean, cooked', N'thit bo', N'Thịt & Hải sản', N'chin', N'g', 100, 217, 26.1, 0, 11.8, 0, 0, 66, N'FDC-174037', N'thit bo chin,bo xao,bo luoc,bo kho,bo nuong'),
(N'Thịt heo nạc', N'Pork, lean, raw', N'thit heo', N'Thịt & Hải sản', N'song', N'g', 100, 143, 21.4, 0, 5.7, 0, 0, 52, N'FDC-167820', N'thit heo,thit lon,thit nac,thit bam,thit heo bam,thit lon bam,thit nac vai,suon non'),
(N'Thịt heo (đã nấu chín)', N'Pork, lean, cooked', N'thit heo', N'Thịt & Hải sản', N'chin', N'g', 100, 212, 27.3, 0, 10.6, 0, 0, 62, N'FDC-167821', N'thit heo chin,thit kho,thit luoc,thit nuong,thit ram'),
(N'Thịt ba chỉ heo', N'Pork belly, raw', N'thit ba chi', N'Thịt & Hải sản', N'song', N'g', 100, 518, 9.3, 0, 53.0, 0, 0, 32, N'FDC-167812', N'thit ba chi,ba roi,thit ba roi,ba chi heo'),
(N'Thịt ba chỉ heo (đã nấu chín)', N'Pork belly, cooked', N'thit ba chi', N'Thịt & Hải sản', N'chin', N'g', 100, 393, 21.5, 0, 33.4, 0, 0, 60, N'FDC-167813', N'ba chi chin,thit kho tau,ba chi rang'),
(N'Ức gà không da', N'Chicken breast, raw', N'uc ga', N'Thịt & Hải sản', N'song', N'g', 100, 120, 22.5, 0, 2.6, 0, 0, 45, N'FDC-171077', N'uc ga,phi le ga,thit uc ga'),
(N'Ức gà (đã nấu chín)', N'Chicken breast, cooked', N'uc ga', N'Thịt & Hải sản', N'chin', N'g', 100, 165, 31.0, 0, 3.6, 0, 0, 74, N'FDC-171477', N'uc ga chin,uc ga luoc,uc ga ap chao,uc ga nuong'),
(N'Thịt gà', N'Chicken meat with skin, raw', N'thit ga', N'Thịt & Hải sản', N'song', N'g', 100, 172, 18.6, 0, 10.2, 0, 0, 77, N'FDC-171057', N'thit ga,dui ga,canh ga,ga ta,ga cong nghiep'),
(N'Thịt gà (đã nấu chín)', N'Chicken meat, cooked', N'thit ga', N'Thịt & Hải sản', N'chin', N'g', 100, 219, 24.7, 0, 12.6, 0, 0, 82, N'FDC-171450', N'ga luoc,ga nuong,ga kho,ga chien,thit ga chin'),
(N'Trứng gà', N'Egg, whole, raw', N'trung ga', N'Thực phẩm', N'song', N'quả', 50, 143, 12.6, 0.7, 9.5, 0, 0.4, 142, N'FDC-171287', N'trung ga,trung,trung ga ta,trung ga tuoi,trung vit'),
(N'Trứng gà (luộc/chín)', N'Egg, whole, hard-boiled', N'trung ga', N'Thực phẩm', N'chin', N'quả', 50, 155, 12.6, 1.1, 10.6, 0, 1.1, 124, N'FDC-173424', N'trung luoc,trung chien,trung op la,trung chin'),
(N'Cá hồi', N'Salmon, Atlantic, raw', N'ca hoi', N'Thịt & Hải sản', N'song', N'g', 100, 208, 20.4, 0, 13.4, 0, 0, 59, N'FDC-175167', N'ca hoi,ca hoi phi le,ca hoi fillet'),
(N'Cá hồi (đã nấu chín)', N'Salmon, Atlantic, cooked', N'ca hoi', N'Thịt & Hải sản', N'chin', N'g', 100, 206, 22.1, 0, 12.4, 0, 0, 61, N'FDC-175168', N'ca hoi nuong,ca hoi ap chao,ca hoi chin'),
(N'Cá phi lê / Cá basa', N'White fish fillet, raw', N'ca phi le', N'Thịt & Hải sản', N'song', N'g', 100, 90, 15.0, 0, 2.9, 0, 0, 65, N'FDC-173686', N'ca phi le,ca basa,ca tra,ca loc,ca dieu hong,ca tuoi,ca ro phi,ca'),
(N'Cá phi lê (đã nấu chín)', N'White fish fillet, cooked', N'ca phi le', N'Thịt & Hải sản', N'chin', N'g', 100, 118, 19.2, 0, 4.0, 0, 0, 78, N'FDC-173687', N'ca nuong,ca kho,ca hap,ca chien,ca chin'),
(N'Cá thu', N'Mackerel, raw', N'ca thu', N'Thịt & Hải sản', N'song', N'g', 100, 205, 18.6, 0, 13.9, 0, 0, 90, N'FDC-175119', N'ca thu,ca nuc,ca moi'),
(N'Tôm tươi', N'Shrimp, raw', N'tom tuoi', N'Thịt & Hải sản', N'song', N'g', 100, 85, 20.1, 0, 0.5, 0, 0, 119, N'FDC-175180', N'tom,tom tuoi,tom su,tom the,tom boc vo'),
(N'Tôm (đã nấu chín)', N'Shrimp, cooked', N'tom tuoi', N'Thịt & Hải sản', N'chin', N'g', 100, 99, 24.0, 0.2, 0.3, 0, 0, 111, N'FDC-175181', N'tom luoc,tom hap,tom rang,tom chin'),
(N'Mực tươi', N'Squid, raw', N'muc tuoi', N'Thịt & Hải sản', N'song', N'g', 100, 92, 15.6, 3.1, 1.4, 0, 0, 44, N'FDC-174222', N'muc,muc tuoi,muc ong,bach tuoc'),
(N'Chả cá', N'Fish cake, cooked', N'cha ca', N'Thịt & Hải sản', N'chin', N'g', 100, 135, 14.5, 10.2, 3.8, 0.3, 1.5, 580, N'FDC-174208', N'cha ca,cha ca thac lac,cha ca chien'),
(N'Chả lụa / Giò lụa', N'Vietnamese pork roll, cooked', N'cha lua', N'Thịt & Hải sản', N'chin', N'g', 100, 185, 16.5, 3.0, 11.8, 0, 1.0, 740, N'FDC-174570', N'cha lua,gio lua,cha que,nem chua,cha com'),
(N'Pate gan', N'Liver pate', N'pate gan', N'Thực phẩm', N'chin', N'g', 30, 319, 14.2, 1.5, 28.0, 0, 0.5, 697, N'FDC-174587', N'pate,pate gan,pa te'),
(N'Đậu hũ trắng / Đậu phụ', N'Tofu, raw, regular', N'dau hu', N'Thực phẩm', N'song', N'miếng', 120, 76, 8.1, 1.9, 4.8, 0.3, 0.6, 7, N'FDC-172475', N'dau hu,dau phu,dau hu non,dau hu trang'),
(N'Đậu hũ chiên', N'Tofu, fried', N'dau hu chien', N'Thực phẩm', N'chin', N'miếng', 100, 270, 17.2, 10.5, 20.2, 3.9, 0.8, 16, N'FDC-172448', N'dau hu chien,dau phu ran,dau chien'),

-- TINH BOT, COM, BUN, PHO, BANH MI, KHOAI (SONG & CHIN)
(N'Gạo tẻ (chưa nấu)', N'Rice, white, raw', N'gao te', N'Thực phẩm', N'song', N'g', 100, 365, 7.1, 80.0, 0.7, 1.3, 0.1, 5, N'FDC-169756', N'gao,gao te,gao trang,gao nep'),
(N'Cơm trắng (đã nấu)', N'Rice, white, cooked', N'com trang', N'Thức ăn thừa', N'chin', N'chén', 150, 130, 2.7, 28.2, 0.3, 0.4, 0.1, 1, N'FDC-169757', N'com,com trang,com nguoi,com chin'),
(N'Bún tươi', N'Rice vermicelli, cooked', N'bun tuoi', N'Thực phẩm', N'chin', N'g', 150, 109, 1.8, 24.9, 0.2, 1.0, 0.1, 19, N'FDC-169747', N'bun,bun tuoi,bun la,bun roi'),
(N'Bánh phở tươi', N'Rice noodles (pho), cooked', N'banh pho', N'Thực phẩm', N'chin', N'g', 150, 109, 1.8, 24.9, 0.2, 1.0, 0.1, 19, N'FDC-169747', N'pho,banh pho,banh pho tuoi,hu tieu,banh canh'),
(N'Bánh mì trắng', N'Bread, baguette/white', N'banh mi', N'Thực phẩm', N'chin', N'ổ', 90, 272, 10.8, 51.9, 2.4, 2.2, 4.6, 602, N'FDC-172686', N'banh mi,banh my,banh mi o,banh mi sandwich'),
(N'Mì trứng / Mì sợi (khô)', N'Egg noodles, dry', N'mi soi', N'Thực phẩm', N'song', N'g', 80, 384, 14.2, 71.3, 4.4, 3.3, 1.6, 21, N'FDC-169738', N'mi,mi trung,mi quang,mi y,spaghetti,nui'),
(N'Mì sợi (đã luộc chín)', N'Noodles, cooked', N'mi soi', N'Thực phẩm', N'chin', N'g', 150, 138, 4.5, 25.2, 2.1, 1.2, 0.4, 5, N'FDC-169739', N'mi chin,mi xao,mi y chin,mi tron'),
(N'Yến mạch', N'Oats, rolled, dry', N'yen mach', N'Thực phẩm', N'song', N'g', 50, 389, 16.9, 66.3, 6.9, 10.6, 0.9, 2, N'FDC-173904', N'yen mach,oatmeal'),
(N'Khoai tây', N'Potatoes, raw', N'khoai tay', N'Rau củ', N'song', N'củ', 150, 77, 2.0, 17.5, 0.1, 2.2, 0.8, 6, N'FDC-170026', N'khoai tay'),
(N'Khoai tây (đã nấu chín)', N'Potatoes, boiled', N'khoai tay', N'Rau củ', N'chin', N'củ', 150, 87, 1.9, 20.1, 0.1, 1.8, 0.9, 4, N'FDC-170028', N'khoai tay luoc,khoai tay chin'),
(N'Khoai lang', N'Sweet potato, raw', N'khoai lang', N'Rau củ', N'song', N'củ', 150, 86, 1.6, 20.1, 0.1, 3.0, 4.2, 55, N'FDC-168482', N'khoai lang'),
(N'Bột mì', N'Wheat flour, all-purpose', N'bot mi', N'Thực phẩm', N'song', N'g', 100, 364, 10.3, 76.3, 1.0, 2.7, 0.3, 2, N'FDC-169761', N'bot mi,bot banh,bot chien gion,bot gao'),
(N'Bột báng / Bột năng', N'Tapioca pearls / starch, dry', N'bot bang', N'Thực phẩm', N'song', N'g', 50, 358, 0.2, 88.7, 0.0, 0.9, 3.3, 1, N'FDC-169717', N'bot bang,bot nang,tran chau,bot loc'),
(N'Bắp ngọt / Ngô', N'Corn, sweet, raw', N'bap ngot', N'Rau củ', N'song', N'trái', 150, 86, 3.3, 18.7, 1.4, 2.0, 6.3, 15, N'FDC-169998', N'bap,ngo,bap ngot,bap my'),

-- RAU CU, NAM, RAU THOM (SONG & CHIN)
(N'Cà chua', N'Tomatoes, red, raw', N'ca chua', N'Rau củ', N'song', N'quả', 100, 18, 0.9, 3.9, 0.2, 1.2, 2.6, 5, N'FDC-170457', N'ca chua,ca chua bi'),
(N'Cà chua (đã nấu chín)', N'Tomatoes, cooked', N'ca chua', N'Rau củ', N'chin', N'quả', 100, 21, 1.0, 4.5, 0.2, 1.0, 3.1, 11, N'FDC-170458', N'ca chua chin,sot ca chua'),
(N'Rau cần ô / Cải cúc', N'Chrysanthemum, garland, raw', N'can o', N'Rau củ', N'song', N'bó', 200, 24, 3.4, 3.0, 0.6, 3.0, 0.2, 55, N'FDC-168406', N'can o,tan o,cai cuc,rau can o,rau tan o'),
(N'Rau cần ô / Cải cúc (chín)', N'Chrysanthemum, garland, cooked', N'can o', N'Rau củ', N'chin', N'bó', 200, 20, 2.0, 3.1, 0.2, 2.2, 0.2, 46, N'FDC-169221', N'canh can o,can o chin'),
(N'Rau cải thìa / Cải ngọt', N'Bok choy / Pak-choi, raw', N'rau cai', N'Rau củ', N'song', N'bó', 200, 13, 1.5, 2.2, 0.2, 1.0, 1.2, 65, N'FDC-170390', N'rau cai,cai thia,cai ngot,cai xanh,cai be xanh,cai thao,bap cai'),
(N'Rau cải (đã luộc/xào)', N'Bok choy, cooked', N'rau cai', N'Rau củ', N'chin', N'bó', 200, 12, 1.6, 1.8, 0.2, 1.0, 0.8, 34, N'FDC-170391', N'rau cai chin,cai luoc,cai xao'),
(N'Rau muống', N'Water spinach, raw', N'rau muong', N'Rau củ', N'song', N'bó', 250, 19, 2.6, 3.1, 0.2, 2.1, 0.5, 113, N'FDC-169297', N'rau muong'),
(N'Xà lách', N'Lettuce, green leaf, raw', N'xa lach', N'Rau củ', N'song', N'cây', 150, 15, 1.4, 2.9, 0.2, 1.3, 0.8, 28, N'FDC-169247', N'xa lach,rau song,rau xa lach'),
(N'Dưa leo / Dưa chuột', N'Cucumber, raw', N'dua leo', N'Rau củ', N'song', N'quả', 150, 15, 0.7, 3.6, 0.1, 0.5, 1.7, 2, N'FDC-168409', N'dua leo,dua chuot'),
(N'Cà rốt', N'Carrots, raw', N'ca rot', N'Rau củ', N'song', N'củ', 100, 41, 0.9, 9.6, 0.2, 2.8, 4.7, 69, N'FDC-170393', N'ca rot'),
(N'Bí đỏ', N'Pumpkin, raw', N'bi do', N'Rau củ', N'song', N'g', 200, 26, 1.0, 6.5, 0.1, 0.5, 2.8, 1, N'FDC-168448', N'bi do,bi ngo'),
(N'Bí xanh / Bí đao', N'Waxgourd / Winter melon, raw', N'bi xanh', N'Rau củ', N'song', N'g', 200, 13, 0.4, 3.0, 0.2, 2.9, 1.2, 111, N'FDC-170492', N'bi xanh,bi dao,bau,muop'),
(N'Bông cải xanh / Súp lơ', N'Broccoli, raw', N'bong cai xanh', N'Rau củ', N'song', N'g', 150, 34, 2.8, 6.6, 0.4, 2.6, 1.7, 33, N'FDC-170379', N'bong cai xanh,sup lo xanh,bong cai,sup lo'),
(N'Cà tím', N'Eggplant, raw', N'ca tim', N'Rau củ', N'song', N'quả', 150, 25, 1.0, 5.9, 0.2, 3.0, 3.5, 2, N'FDC-169228', N'ca tim'),
(N'Đậu que / Đậu cô ve', N'Green beans, raw', N'dau que', N'Rau củ', N'song', N'g', 100, 31, 1.8, 7.0, 0.2, 2.7, 3.3, 6, N'FDC-169961', N'dau que,dau co ve,dau dua,dau bap'),
(N'Giá đỗ', N'Mung bean sprouts, raw', N'gia do', N'Rau củ', N'song', N'g', 100, 30, 3.0, 5.9, 0.2, 1.8, 4.1, 6, N'FDC-169225', N'gia do,gia'),
(N'Nấm tươi (nấm mỡ / nấm hương / nấm rơm)', N'Mushrooms, white, raw', N'nam tuoi', N'Rau củ', N'song', N'g', 100, 22, 3.1, 3.3, 0.3, 1.0, 2.0, 5, N'FDC-169251', N'nam,nam mo,nam huong,nam rom,nam kim cham,nam bao ngu,nam dui ga'),
(N'Hành tây', N'Onions, raw', N'hanh tay', N'Rau củ', N'song', N'củ', 110, 40, 1.1, 9.3, 0.1, 1.7, 4.2, 4, N'FDC-170000', N'hanh tay,hanh tim,cu hanh'),
(N'Hành lá', N'Scallions / Spring onions, raw', N'hanh la', N'Rau củ', N'song', N'nhánh', 15, 32, 1.8, 7.3, 0.2, 2.6, 2.3, 16, N'FDC-170005', N'hanh la,hanh hoa,he'),
(N'Rau thơm / Ngò rí / Kinh giới', N'Coriander / Cilantro, raw', N'rau thom', N'Rau củ', N'song', N'nhánh', 20, 23, 2.1, 3.7, 0.5, 2.8, 0.9, 46, N'FDC-169997', N'rau thom,ngo ri,rau mui,kinh gioi,tia to,hung que,rau ram,thi la,la lot'),
(N'Tỏi', N'Garlic, raw', N'toi', N'Gia vị', N'song', N'củ', 10, 149, 6.4, 33.1, 0.5, 2.1, 1.0, 17, N'FDC-169230', N'toi,tep toi,toi bam'),
(N'Gừng tươi', N'Ginger root, raw', N'gung tuoi', N'Gia vị', N'song', N'nhánh', 15, 80, 1.8, 17.8, 0.8, 2.0, 1.7, 13, N'FDC-169231', N'gung,gung tuoi,cu gung'),
(N'Sả', N'Lemongrass, raw', N'sa', N'Gia vị', N'song', N'nhánh', 15, 99, 1.8, 25.3, 0.5, 0, 0, 6, N'FDC-168573', N'sa,cu sa,sa cay'),
(N'Nghệ tươi', N'Turmeric, raw/ground', N'nghe', N'Gia vị', N'song', N'nhánh', 10, 80, 2.0, 17.0, 0.9, 2.1, 0.5, 10, N'FDC-172231', N'nghe,nghe tuoi,bot nghe'),
(N'Ớt tươi', N'Chili peppers, raw', N'ot tuoi', N'Gia vị', N'song', N'quả', 10, 40, 1.9, 8.8, 0.4, 1.5, 5.3, 9, N'FDC-170106', N'ot,ot tuoi,ot hiem,ot sung,ot chuong'),

-- TRAI CAY
(N'Chuối', N'Bananas, raw', N'chuoi', N'Trái cây', N'song', N'trái', 118, 89, 1.1, 22.8, 0.3, 2.6, 12.2, 1, N'FDC-173944', N'chuoi,chuoi chin,chuoi su,chuoi tieu,chuoi gia'),
(N'Táo', N'Apples, raw, with skin', N'tao', N'Trái cây', N'song', N'quả', 180, 52, 0.3, 13.8, 0.2, 2.4, 10.4, 1, N'FDC-171688', N'tao,tao do,tao xanh'),
(N'Cam', N'Oranges, raw', N'cam', N'Trái cây', N'song', N'quả', 150, 47, 0.9, 11.8, 0.1, 2.4, 9.4, 0, N'FDC-169097', N'cam,quyt'),
(N'Bơ trái', N'Avocados, raw', N'bo trai', N'Trái cây', N'song', N'quả', 150, 160, 2.0, 8.5, 14.7, 6.7, 0.7, 7, N'FDC-171705', N'bo,qua bo,trai bo,bo sap'),
(N'Chanh tươi', N'Limes / Lemons, raw', N'chanh', N'Trái cây', N'song', N'quả', 45, 30, 0.7, 10.5, 0.2, 2.8, 1.7, 2, N'FDC-168155', N'chanh,nuoc cot chanh,tac,quat'),
(N'Xoài', N'Mangos, raw', N'xoai', N'Trái cây', N'song', N'quả', 200, 60, 0.8, 15.0, 0.4, 1.6, 13.7, 1, N'FDC-169910', N'xoai,xoai chin,xoai xanh'),
(N'Dưa hấu', N'Watermelon, raw', N'dua hau', N'Trái cây', N'song', N'g', 200, 30, 0.6, 7.6, 0.2, 0.4, 6.2, 1, N'FDC-167765', N'dua hau'),
(N'Dâu tây', N'Strawberries, raw', N'dau tay', N'Trái cây', N'song', N'g', 100, 32, 0.7, 7.7, 0.3, 2.0, 4.9, 1, N'FDC-167762', N'dau tay,dau'),
(N'Dứa / Thơm', N'Pineapple, raw', N'dua thom', N'Trái cây', N'song', N'g', 150, 50, 0.5, 13.1, 0.1, 1.4, 9.9, 1, N'FDC-169124', N'dua,thom,khom'),

-- SUA, HAT, NUOC COT DUA
(N'Sữa tươi không đường', N'Milk, whole, unsweetened', N'sua tuoi khong duong', N'Sữa & Đồ uống', N'chin', N'ml', 200, 61, 3.2, 4.8, 3.3, 0, 5.1, 43, N'FDC-171265', N'sua tuoi khong duong,sua tuoi,sua bo'),
(N'Sữa tươi có đường', N'Milk, sweetened', N'sua tuoi co duong', N'Sữa & Đồ uống', N'chin', N'ml', 200, 76, 3.0, 8.8, 3.2, 0, 8.8, 42, N'FDC-171266', N'sua tuoi co duong,sua hop'),
(N'Sữa chua không đường', N'Yogurt, plain', N'sua chua', N'Sữa & Đồ uống', N'chin', N'hộp', 100, 61, 3.5, 4.7, 3.3, 0, 4.7, 46, N'FDC-171284', N'sua chua,yaourt'),
(N'Phô mai', N'Cheese, cheddar', N'pho mai', N'Sữa & Đồ uống', N'chin', N'miếng', 20, 403, 24.9, 1.3, 33.1, 0, 0.5, 621, N'FDC-173414', N'pho mai,cheese,mozzarella'),
(N'Bơ đậu phộng', N'Peanut butter, smooth', N'bo dau phong', N'Thực phẩm', N'chin', N'muỗng canh', 16, 588, 25.1, 20.0, 50.4, 6.0, 9.2, 429, N'FDC-172470', N'bo dau phong,bo lac'),
(N'Đậu phộng / Lạc', N'Peanuts, raw/roasted', N'dau phong', N'Thực phẩm', N'chin', N'g', 30, 567, 25.8, 16.1, 49.2, 8.5, 4.7, 18, N'FDC-172430', N'dau phong,lac,dau phong rang'),
(N'Nước cốt dừa', N'Coconut milk, canned', N'nuoc cot dua', N'Sữa & Đồ uống', N'chin', N'ml', 100, 197, 2.0, 2.8, 21.3, 0, 2.0, 13, N'FDC-170172', N'nuoc cot dua,cot dua,dua nao'),
(N'Bơ lạt', N'Butter, unsalted', N'bo lat', N'Thực phẩm', N'chin', N'g', 14, 717, 0.9, 0.1, 81.1, 0, 0.1, 11, N'FDC-173430', N'bo lat,bo dong vat,bo thuc vat'),

-- GIA VI, DAU AN, NUOC CHAM
(N'Dầu ăn', N'Vegetable oil', N'dau an', N'Gia vị', N'song', N'ml', 15, 884, 0, 0, 100.0, 0, 0, 0, N'FDC-172336', N'dau an,dau thuc vat,dau me,dau dau nanh'),
(N'Dầu ô liu', N'Olive oil', N'dau o liu', N'Gia vị', N'song', N'ml', 15, 884, 0, 0, 100.0, 0, 0, 2, N'FDC-171413', N'dau o liu,dau olive'),
(N'Đường cát', N'Sugar, granulated', N'duong', N'Gia vị', N'song', N'g', 10, 387, 0, 100.0, 0, 0, 99.8, 1, N'FDC-169655', N'duong,duong cat,duong trang,duong phen'),
(N'Đường thốt nốt', N'Palm / brown sugar', N'duong thot not', N'Gia vị', N'song', N'g', 15, 380, 0.1, 98.1, 0, 0, 97.0, 28, N'FDC-168833', N'duong thot not,duong nau'),
(N'Mật ong', N'Honey', N'mat ong', N'Gia vị', N'song', N'ml', 20, 304, 0.3, 82.4, 0, 0.2, 82.1, 4, N'FDC-169640', N'mat ong'),
(N'Muối ăn', N'Salt, table', N'muoi', N'Gia vị', N'song', N'g', 5, 0, 0, 0, 0, 0, 0, 38758, N'FDC-173468', N'muoi,muoi an,muoi bien,muoi hat'),
(N'Nước mắm', N'Fish sauce', N'nuoc mam', N'Gia vị', N'chin', N'ml', 15, 35, 5.1, 3.6, 0, 0, 3.6, 7851, N'FDC-174534', N'nuoc mam,mam'),
(N'Nước tương / Xì dầu', N'Soy sauce', N'nuoc tuong', N'Gia vị', N'chin', N'ml', 15, 53, 8.1, 4.9, 0.6, 0.8, 0.4, 5493, N'FDC-174277', N'nuoc tuong,xi dau'),
(N'Hạt nêm / Bột nêm', N'Seasoning powder / Bouillon', N'hat nem', N'Gia vị', N'chin', N'g', 5, 220, 12.0, 38.0, 2.0, 0, 12.0, 18500, N'FDC-171580', N'hat nem,bot nem,bot ngot,mi chinh'),
(N'Dầu hào', N'Oyster sauce', N'dau hao', N'Gia vị', N'chin', N'ml', 15, 51, 1.4, 10.9, 0.3, 0.1, 8.5, 2733, N'FDC-172882', N'dau hao,sot dau hao'),
(N'Tương ớt / Tương cà', N'Chili / Tomato sauce', N'tuong ot', N'Gia vị', N'chin', N'ml', 15, 93, 1.3, 21.8, 0.5, 1.2, 17.0, 1340, N'FDC-174533', N'tuong ot,tuong ca,ketchup,sot cay'),
(N'Giấm ăn', N'Vinegar', N'giam', N'Gia vị', N'chin', N'ml', 15, 18, 0, 0.04, 0, 0, 0.04, 2, N'FDC-172235', N'giam,giam gao,giam tao'),
(N'Tiêu xay', N'Pepper, black', N'tieu', N'Gia vị', N'song', N'g', 2, 251, 10.4, 64.0, 3.3, 25.3, 0.6, 20, N'FDC-170931', N'tieu,tieu xay,hat tieu'),
(N'Mắm tôm', N'Fermented shrimp paste', N'mam tom', N'Gia vị', N'chin', N'g', 15, 105, 16.5, 4.2, 2.1, 0, 0.5, 8600, N'FDC-174212', N'mam tom,mam ruoc'),
(N'Nước dừa tươi', N'Coconut water', N'nuoc dua', N'Sữa & Đồ uống', N'song', N'ml', 240, 19, 0.7, 3.7, 0.2, 1.1, 2.6, 105, N'FDC-170174', N'nuoc dua,nuoc dua tuoi');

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
FROM @Foods f
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.thuc_pham_dinh_duong t
    WHERE t.ten_chuan_hoa = f.ten_chuan_hoa
      AND t.trang_thai_che_bien = f.trang_thai
);
GO
