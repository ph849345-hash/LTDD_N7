-- V28: He thong quan ly va kiem duyet hinh anh mon an thong minh SmartCook.
-- 1. Bang anh_cong_thuc luu nhieu anh + metadata nguon, ban quyen va ket qua AI Vision.
-- 2. Bo sung cac cot trang thai xac minh anh tren cong_thuc de tra cuu nhanh & bao toan tuong thich.
-- 3. Loai bo anh sai mon / trung lap trong du lieu hien tai & bo sung 6 mon kiem thu Viet Nam con thieu.

-- 1. Bang luu tru & kiem duyet anh cong thuc
IF OBJECT_ID('dbo.anh_cong_thuc', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.anh_cong_thuc (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
        cong_thuc_id UNIQUEIDENTIFIER NOT NULL,
        image_url NVARCHAR(500) NOT NULL,
        thumbnail_url NVARCHAR(500) NULL,
        storage_key NVARCHAR(300) NULL,
        image_source VARCHAR(40) NOT NULL DEFAULT 'LOCAL_ASSET',
        image_type VARCHAR(30) NOT NULL DEFAULT 'VERIFIED_ASSET',
        source_url NVARCHAR(1000) NULL,
        attribution NVARCHAR(300) NULL,
        license_information NVARCHAR(300) NULL,
        verification_status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
        vision_confidence DECIMAL(5,2) NULL,
        detected_dish NVARCHAR(255) NULL,
        detected_ingredients NVARCHAR(1000) NULL,
        mismatch_reasons NVARCHAR(1000) NULL,
        verified_at DATETIME2 NULL,
        is_primary BIT NOT NULL DEFAULT 0,
        created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_act_cong_thuc FOREIGN KEY (cong_thuc_id) REFERENCES dbo.cong_thuc(id) ON DELETE CASCADE
    );
    CREATE INDEX IX_act_cong_thuc_primary
        ON dbo.anh_cong_thuc(cong_thuc_id, is_primary, verification_status);
END;
GO

-- 2. Cot metadata anh dai dien tren cong_thuc
IF COL_LENGTH('dbo.cong_thuc', 'anh_thumbnail_url') IS NULL
    ALTER TABLE dbo.cong_thuc ADD anh_thumbnail_url NVARCHAR(500) NULL;
GO
IF COL_LENGTH('dbo.cong_thuc', 'loai_anh') IS NULL
    ALTER TABLE dbo.cong_thuc ADD loai_anh VARCHAR(30) NULL;
GO
IF COL_LENGTH('dbo.cong_thuc', 'trang_thai_anh') IS NULL
    ALTER TABLE dbo.cong_thuc ADD trang_thai_anh VARCHAR(20) NOT NULL CONSTRAINT DF_ct_trang_thai_anh DEFAULT 'PENDING';
GO
IF COL_LENGTH('dbo.cong_thuc', 'nguon_anh') IS NULL
    ALTER TABLE dbo.cong_thuc ADD nguon_anh NVARCHAR(100) NULL;
GO
IF COL_LENGTH('dbo.cong_thuc', 'ghi_chu_ban_quyen') IS NULL
    ALTER TABLE dbo.cong_thuc ADD ghi_chu_ban_quyen NVARCHAR(300) NULL;
GO

-- 3. Lam sach cac anh sai mon / trung lap trong cong_thuc
-- Giu lai duy nhat cac anh real_* va banh_mi.jpg da duoc kiem chung dung 1-1 voi ten mon.
UPDATE dbo.cong_thuc
SET anh_url = N'assets/images/recipes/banh_mi.jpg',
    anh_thumbnail_url = N'assets/images/recipes/banh_mi.jpg',
    loai_anh = 'VERIFIED_ASSET',
    trang_thai_anh = 'VERIFIED',
    nguon_anh = N'LOCAL_ASSET',
    ghi_chu_ban_quyen = N'Ảnh món Bánh mì thịt nướng đã xác minh SmartCook'
WHERE id = '41b05cce-6191-5161-8c18-ec754a39f5aa'
   OR ten_mon = N'Bánh mì thịt nướng rau củ';
GO

UPDATE dbo.cong_thuc
SET anh_thumbnail_url = anh_url,
    loai_anh = 'VERIFIED_ASSET',
    trang_thai_anh = 'VERIFIED',
    nguon_anh = N'LOCAL_ASSET',
    ghi_chu_ban_quyen = N'Ảnh thực tế đã xác minh 1-1 SmartCook'
WHERE (ten_mon = N'Canh cần ô cá thác lác' AND anh_url = N'assets/images/recipes/real_canh_can_o_ca.jpg')
   OR (ten_mon = N'Cá hồi sốt mật ong' AND anh_url = N'assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg')
   OR (ten_mon = N'Bún gà trộn thanh mát' AND anh_url = N'assets/images/recipes/real_bun_ga_tron.jpg')
   OR (ten_mon = N'Canh bí xanh nấu tôm' AND anh_url = N'assets/images/recipes/real_canh_bi_xanh.jpg')
   OR (ten_mon = N'Cải xanh xào tỏi' AND anh_url = N'assets/images/recipes/real_cai_xanh_xao.jpg')
   OR (ten_mon = N'Canh cần ô nấu thịt bằm' AND anh_url = N'assets/images/recipes/real_canh_can_o.jpg')
   OR (ten_mon = N'Súp nấm kem' AND anh_url = N'assets/images/recipes/real_sup_nam.jpg')
   OR (ten_mon = N'Cơm gà nướng chanh' AND anh_url = N'assets/images/recipes/real_com_ga_nuong.jpg')
   OR (ten_mon = N'Canh cần ô đậu hũ nấm chay' AND anh_url = N'assets/images/recipes/real_canh_can_o_chay.jpg');
GO

-- Go bo cac anh cu sai mon (vi du mi_quang.jpg tren Trung sot ca chua, food_hero.png tren Salad bo, v.v.)
-- va dua ve PENDING de pipeline Tim kiem + AI Vision xac minh anh dung mon.
UPDATE dbo.cong_thuc
SET anh_url = NULL,
    anh_thumbnail_url = NULL,
    loai_anh = NULL,
    trang_thai_anh = 'PENDING',
    nguon_anh = NULL,
    ghi_chu_ban_quyen = NULL
WHERE trang_thai_anh <> 'VERIFIED'
  AND (anh_url IS NULL OR anh_url LIKE N'assets/%');
GO

-- 4. Bo sung 6 mon Viet Nam thiet yeu con thieu trong nhom 10 mon kiem thu
-- 4.1. Ga chien nuoc mam
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Gà chiên nước mắm')
BEGIN
    DECLARE @idGaChien UNIQUEIDENTIFIER = '55555555-5555-5555-5555-555555550001';
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url, trang_thai_anh, quyen_rieng_tu)
    VALUES (@idGaChien, N'Gà chiên nước mắm', N'Bữa tối', 25, 10, N'Dễ', 65000, 2,
            N'Cánh gà chiên vàng giòn bên ngoài, mọng thịt bên trong, áo đều lớp sốt nước mắm tỏi ớt sánh kẹo thơm lừng.',
            NULL, 'PENDING', 'public');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @idGaChien, N'Cánh gà', 500, N'g'),
    (NEWID(), @idGaChien, N'Nước mắm ngon', 2.5, N'muỗng canh'),
    (NEWID(), @idGaChien, N'Đường', 1.5, N'muỗng canh'),
    (NEWID(), @idGaChien, N'Tỏi băm', 3, N'tép'),
    (NEWID(), @idGaChien, N'Ớt băm & hành lá', 1, N'phần');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @idGaChien, 1, N'Bước 1', N'Rửa sạch cánh gà với nước muối loãng, thấm thật khô rồi ướp nhẹ chút tiêu xay trong 10 phút.', 8),
    (NEWID(), @idGaChien, 2, N'Bước 2', N'Chiên cánh gà ngập dầu ở lửa vừa tới khi da vàng giòn đều hai mặt rồi vớt ra giấy thấm dầu.', 10),
    (NEWID(), @idGaChien, 3, N'Bước 3', N'Pha hỗn hợp nước mắm, đường và 1 muỗng nước lọc. Phi thơm tỏi trên chảo sạch rồi đổ sốt vào đun sủi nhẹ.', 4),
    (NEWID(), @idGaChien, 4, N'Bước 4', N'Cho gà đã chiên vào đảo đều trên lửa nhỏ đến khi lớp sốt nước mắm áo bóng đẹp quanh miếng gà, rắc hành lá và dùng nóng.', 3);
END;
GO

-- 4.2. Pho bo
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Phở bò')
BEGIN
    DECLARE @idPhoBo UNIQUEIDENTIFIER = '55555555-5555-5555-5555-555555550002';
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url, trang_thai_anh, quyen_rieng_tu)
    VALUES (@idPhoBo, N'Phở bò', N'Bữa sáng', 45, 15, N'Trung bình', 78000, 2,
            N'Tô phở bò truyền thống nước dùng trong ngọt từ xương, thoảng hương quế hồi thảo quả, bánh phở mềm và thịt bò thái mỏng.',
            NULL, 'PENDING', 'public');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @idPhoBo, N'Bánh phở tươi', 350, N'g'),
    (NEWID(), @idPhoBo, N'Thịt bò thăn / nạm bò', 250, N'g'),
    (NEWID(), @idPhoBo, N'Nước dùng xương bò', 900, N'ml'),
    (NEWID(), @idPhoBo, N'Gừng nướng & hành tây', 4, N'lát'),
    (NEWID(), @idPhoBo, N'Hoa hồi & thanh quế', 1, N'gói'),
    (NEWID(), @idPhoBo, N'Hành lá, ngò gai & giá sống', 80, N'g');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @idPhoBo, 1, N'Bước 1', N'Nướng sơ gừng, hành tây và rang thơm hoa hồi, quế thanh trên chảo khô.', 8),
    (NEWID(), @idPhoBo, 2, N'Bước 2', N'Hầm nước dùng xương bò cùng gia vị thảo mộc nướng trên lửa nhỏ để nước trong ngọt dịu, nêm muối và nước mắm vừa ăn.', 25),
    (NEWID(), @idPhoBo, 3, N'Bước 3', N'Thái mỏng thịt bò thăn, trụng nhanh bánh phở qua nước sôi rồi cho vào tô.', 6),
    (NEWID(), @idPhoBo, 4, N'Bước 4', N'Xếp thịt bò, hành tây thái mỏng, hành ngò lên trên rồi chan ngập nước dùng phở đang sôi, thưởng thức kèm chanh ớt.', 6);
END;
GO

-- 4.3. Ca kho to
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Cá kho tộ')
BEGIN
    DECLARE @idCaKho UNIQUEIDENTIFIER = '55555555-5555-5555-5555-555555550003';
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url, trang_thai_anh, quyen_rieng_tu)
    VALUES (@idCaKho, N'Cá kho tộ', N'Bữa tối', 35, 10, N'Trung bình', 68000, 3,
            N'Cá kho tộ truyền thống trong nồi đất, nước sốt màu cánh gián sánh đậm vị nước mắm tiêu tỏi, cực kỳ đưa cơm.',
            NULL, 'PENDING', 'public');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @idCaKho, N'Cá lóc hoặc cá basa cắt khúc', 500, N'g'),
    (NEWID(), @idCaKho, N'Nước mắm', 3, N'muỗng canh'),
    (NEWID(), @idCaKho, N'Đường thắng nước màu', 1.5, N'muỗng canh'),
    (NEWID(), @idCaKho, N'Hành tím & tỏi băm', 2, N'củ'),
    (NEWID(), @idCaKho, N'Tiêu xay, ớt trái & hành lá', 1, N'phần');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @idCaKho, 1, N'Bước 1', N'Làm sạch khứa cá, ướp với hành tím băm, nước mắm, tiêu và đường khoảng 15 phút cho săn thịt.', 12),
    (NEWID(), @idCaKho, 2, N'Bước 2', N'Thắng đường với chút dầu ăn trong tộ đất đến khi chuyển màu cánh gián đẹp mắt rồi cho cá vào trở đều.', 6),
    (NEWID(), @idCaKho, 3, N'Bước 3', N'Thêm nước ấm xâm xấp mặt cá, kho lửa vừa sôi bùng rồi hạ lửa nhỏ liu riu đến khi nước kho sánh kẹo.', 14),
    (NEWID(), @idCaKho, 4, N'Bước 4', N'Rắc tiêu đen xay, vài lát ớt và hành lá cắt khúc lên trên, dùng nóng cùng cơm trắng và canh chua.', 3);
END;
GO

-- 4.4. Com ga ap chao
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Cơm gà áp chảo')
BEGIN
    DECLARE @idComGaApChao UNIQUEIDENTIFIER = '55555555-5555-5555-5555-555555550004';
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url, trang_thai_anh, quyen_rieng_tu)
    VALUES (@idComGaApChao, N'Cơm gà áp chảo', N'Bữa trưa', 30, 10, N'Dễ', 58000, 2,
            N'Má đùi gà áp chảo vàng giòn da, mọng nước, ăn kèm cơm trắng nóng hổi, xà lách và dưa leo tươi mát.',
            NULL, 'PENDING', 'public');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @idComGaApChao, N'Má đùi gà lọc xương', 350, N'g'),
    (NEWID(), @idComGaApChao, N'Cơm trắng nấu chín', 2, N'chén'),
    (NEWID(), @idComGaApChao, N'Nước tương', 2, N'muỗng canh'),
    (NEWID(), @idComGaApChao, N'Tỏi băm & mật ong', 1, N'muỗng canh'),
    (NEWID(), @idComGaApChao, N'Dưa leo & cà chua ăn kèm', 100, N'g');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @idComGaApChao, 1, N'Bước 1', N'Thấm khô miếng gà và ướp cùng nước tương, tỏi băm, tiêu xay và chút mật ong khoảng 15 phút.', 8),
    (NEWID(), @idComGaApChao, 2, N'Bước 2', N'Làm nóng chảo chống dính với ít dầu ăn, đặt mặt da gà xuống trước và áp chảo lửa vừa đến khi da vàng giòn.', 12),
    (NEWID(), @idComGaApChao, 3, N'Bước 3', N'Lật mặt thịt áp chảo chín đều rồi rưới phần nước ướp gà còn lại vào rim nhẹ 2 phút cho thấm vị.', 6),
    (NEWID(), @idComGaApChao, 4, N'Bước 4', N'Thái miếng gà vừa ăn, bày lên đĩa cùng cơm nóng, dưa leo và cà chua cắt lát.', 4);
END;
GO

-- 4.5. Canh chua ca
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Canh chua cá')
BEGIN
    DECLARE @idCanhChua UNIQUEIDENTIFIER = '55555555-5555-5555-5555-555555550005';
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url, trang_thai_anh, quyen_rieng_tu)
    VALUES (@idCanhChua, N'Canh chua cá', N'Bữa trưa', 30, 10, N'Dễ', 62000, 3,
            N'Nồi canh chua cá thanh mát chuẩn vị miền Nam với nước dùng chua dịu từ me, cá tươi ngọt thịt, thơm, cà chua và rau om thơm lừng.',
            NULL, 'PENDING', 'public');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @idCanhChua, N'Cá lóc hoặc cá hú cắt lát', 400, N'g'),
    (NEWID(), @idCanhChua, N'Cà chua chín', 2, N'quả'),
    (NEWID(), @idCanhChua, N'Thơm (dứa) cắt miếng', 120, N'g'),
    (NEWID(), @idCanhChua, N'Me chín dầm lấy nước cốt', 40, N'g'),
    (NEWID(), @idCanhChua, N'Dọc mùng (bạc hà) & đậu bắp', 150, N'g'),
    (NEWID(), @idCanhChua, N'Rau om, ngò gai & giá đỗ', 80, N'g');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @idCanhChua, 1, N'Bước 1', N'Sơ chế sạch cá với muối, cắt lát cà chua, thơm và thái xéo dọc mùng, đậu bắp.', 10),
    (NEWID(), @idCanhChua, 2, N'Bước 2', N'Đun sôi nước cùng nước cốt me và thơm trong 5 phút, sau đó thả cá vào nấu chín vừa không để nát.', 10),
    (NEWID(), @idCanhChua, 3, N'Bước 3', N'Cho cà chua, đậu bắp và dọc mùng vào đun thêm 3 phút, nêm nước mắm và đường cho hài hòa vị chua ngọt.', 6),
    (NEWID(), @idCanhChua, 4, N'Bước 4', N'Tắt bếp, thêm giá đỗ, rau om và ngò gai thái nhỏ cùng tỏi phi thơm rồi múc ra tô dùng nóng.', 4);
END;
GO

-- 4.6. Bun bo Hue
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Bún bò Huế')
BEGIN
    DECLARE @idBunBo UNIQUEIDENTIFIER = '55555555-5555-5555-5555-555555550006';
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url, anh_thumbnail_url, loai_anh, trang_thai_anh, nguon_anh, ghi_chu_ban_quyen, quyen_rieng_tu)
    VALUES (@idBunBo, N'Bún bò Huế', N'Bữa sáng', 45, 15, N'Trung bình', 82000, 2,
            N'Tô bún bò Huế đậm đà hương sả và mắm ruốc, nước dùng ánh sắc điều đỏ cam bắt mắt, thịt bò thái lát mềm thơm và rau sống ăn kèm.',
            N'assets/images/recipes/real_bun_bo.jpg', N'assets/images/recipes/real_bun_bo.jpg', 'VERIFIED_ASSET', 'VERIFIED', N'LOCAL_ASSET', N'Ảnh thực tế món Bún bò Huế đã xác minh SmartCook', 'public');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @idBunBo, N'Bún tươi sợi to', 350, N'g'),
    (NEWID(), @idBunBo, N'Thịt bắp bò', 250, N'g'),
    (NEWID(), @idBunBo, N'Sả cây đập dập', 4, N'cây'),
    (NEWID(), @idBunBo, N'Mắm ruốc Huế pha loãng', 1.5, N'muỗng canh'),
    (NEWID(), @idBunBo, N'Sa tế sả ớt & dầu màu điều', 1.5, N'muỗng canh'),
    (NEWID(), @idBunBo, N'Hành lá, ngò rí & chanh ớt', 60, N'g');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @idBunBo, 1, N'Bước 1', N'Luộc và hầm thịt bắp bò cùng sả cây đập dập và chút gừng cho thịt chín mềm, vớt ra để nguội rồi thái lát.', 25),
    (NEWID(), @idBunBo, 2, N'Bước 2', N'Chắt phần nước mắm ruốc pha loãng đã lắng cặn cho vào nồi nước dùng cùng dầu màu điều và sa tế.', 8),
    (NEWID(), @idBunBo, 3, N'Bước 3', N'Nêm lại nước dùng đậm vị mặn ngọt cay dịu đặc trưng xứ Huế rồi giữ nóng trên lửa nhỏ.', 6),
    (NEWID(), @idBunBo, 4, N'Bước 4', N'Trụng bún ra tô, xếp thịt bò thái lát, rắc hành ngò và chan ngập nước dùng nóng hổi.', 6);
END;
GO

-- 5. Dong bo cac anh da xac minh vao bang anh_cong_thuc
INSERT INTO dbo.anh_cong_thuc (
    id, cong_thuc_id, image_url, thumbnail_url, storage_key,
    image_source, image_type, source_url, attribution, license_information,
    verification_status, vision_confidence, detected_dish, verified_at, is_primary
)
SELECT
    NEWID(), c.id, c.anh_url, COALESCE(c.anh_thumbnail_url, c.anh_url), c.anh_url,
    'LOCAL_ASSET', COALESCE(c.loai_anh, 'VERIFIED_ASSET'), NULL, N'SmartCook Curated Media',
    COALESCE(c.ghi_chu_ban_quyen, N'Tài nguyên ảnh món ăn đã xác minh SmartCook'),
    'VERIFIED', 1.00, c.ten_mon, SYSUTCDATETIME(), 1
FROM dbo.cong_thuc c
WHERE c.trang_thai_anh = 'VERIFIED'
  AND c.anh_url IS NOT NULL
  AND NOT EXISTS (
      SELECT 1 FROM dbo.anh_cong_thuc a WHERE a.cong_thuc_id = c.id AND a.is_primary = 1
  );
GO

-- 6. Lien ket cac bai hoc nau an voi cong thuc thuc hanh tuong ung trong thu vien
UPDATE b
SET b.cong_thuc_lien_ket_id = (SELECT TOP 1 c.id FROM dbo.cong_thuc c WHERE c.ten_mon = N'Cải xanh xào tỏi')
FROM dbo.bai_hoc_nau_an b
WHERE b.tieu_de LIKE N'%Xào giòn rau xanh%' AND b.cong_thuc_lien_ket_id IS NULL;

UPDATE b
SET b.cong_thuc_lien_ket_id = (SELECT TOP 1 c.id FROM dbo.cong_thuc c WHERE c.ten_mon = N'Cá kho tộ')
FROM dbo.bai_hoc_nau_an b
WHERE b.tieu_de LIKE N'%thắng nước màu%' AND b.cong_thuc_lien_ket_id IS NULL;

UPDATE b
SET b.cong_thuc_lien_ket_id = (SELECT TOP 1 c.id FROM dbo.cong_thuc c WHERE c.ten_mon = N'Canh bí xanh nấu tôm')
FROM dbo.bai_hoc_nau_an b
WHERE b.tieu_de LIKE N'%Nấu nước canh trong%' AND b.cong_thuc_lien_ket_id IS NULL;

UPDATE b
SET b.cong_thuc_lien_ket_id = (SELECT TOP 1 c.id FROM dbo.cong_thuc c WHERE c.ten_mon = N'Đậu hũ sốt cà chua')
FROM dbo.bai_hoc_nau_an b
WHERE b.tieu_de LIKE N'%đậu hũ%' AND b.cong_thuc_lien_ket_id IS NULL;

UPDATE b
SET b.cong_thuc_lien_ket_id = (SELECT TOP 1 c.id FROM dbo.cong_thuc c WHERE c.ten_mon = N'Cá hồi sốt mật ong')
FROM dbo.bai_hoc_nau_an b
WHERE b.tieu_de LIKE N'%Maillard%' AND b.cong_thuc_lien_ket_id IS NULL;

UPDATE b
SET b.cong_thuc_lien_ket_id = (SELECT TOP 1 c.id FROM dbo.cong_thuc c WHERE c.ten_mon = N'Cơm gà áp chảo')
FROM dbo.bai_hoc_nau_an b
WHERE b.tieu_de LIKE N'%thịt gia cầm%' AND b.cong_thuc_lien_ket_id IS NULL;
GO
