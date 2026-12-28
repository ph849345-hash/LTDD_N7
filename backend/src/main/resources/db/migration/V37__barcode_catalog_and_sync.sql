-- V37: Danh mục thực phẩm đóng gói theo mã vạch (Barcode EAN-13/UPC) + Seed phổ biến Việt Nam

IF OBJECT_ID('dbo.danh_muc_ma_vach_thuc_pham', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.danh_muc_ma_vach_thuc_pham (
        barcode VARCHAR(32) NOT NULL PRIMARY KEY,
        ten_san_pham NVARCHAR(180) NOT NULL,
        thuong_hieu NVARCHAR(120) NULL,
        danh_muc NVARCHAR(60) NOT NULL DEFAULT N'Thực phẩm',
        don_vi NVARCHAR(40) NOT NULL DEFAULT N'hộp',
        so_luong_mac_dinh DECIMAL(10, 2) NOT NULL DEFAULT 1,
        khoi_luong_g DECIMAL(10, 2) NULL,
        han_su_dung_ngay INT NOT NULL DEFAULT 30,
        calo_100g DECIMAL(10, 2) NULL,
        dam_100g DECIMAL(10, 2) NULL,
        tinh_bot_100g DECIMAL(10, 2) NULL,
        beo_100g DECIMAL(10, 2) NULL,
        xo_100g DECIMAL(10, 2) NULL,
        duong_100g DECIMAL(10, 2) NULL,
        natri_mg_100g DECIMAL(10, 2) NULL,
        nguon_du_lieu NVARCHAR(80) NOT NULL DEFAULT N'SmartCook Catalog',
        anh_url NVARCHAR(500) NULL,
        tao_boi UNIQUEIDENTIFIER NULL,
        ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSDATETIME()
    );
END;

MERGE dbo.danh_muc_ma_vach_thuc_pham AS t
USING (VALUES
    ('8934673100124', N'Sữa tươi tiệt trùng ít đường Vinamilk 1L', N'Vinamilk', N'Sữa & Đồ uống', N'hộp', 1, 1000, 14, 62, 3.0, 5.2, 3.2, 0.0, 4.8, 45),
    ('8935217400018', N'Sữa tươi TH true MILK nguyên chất 1L', N'TH true MILK', N'Sữa & Đồ uống', N'hộp', 1, 1000, 14, 60, 3.0, 4.7, 3.3, 0.0, 4.7, 42),
    ('8934673501129', N'Sữa chua có đường Vinamilk (lốc 4 hộp)', N'Vinamilk', N'Sữa & Đồ uống', N'lốc', 1, 400, 14, 98, 3.5, 14.5, 2.8, 0.0, 12.0, 55),
    ('8936036740118', N'Trứng gà tươi Ba Huân (hộp 10 quả)', N'Ba Huân', N'Thực phẩm', N'hộp', 10, 550, 14, 143, 12.6, 0.7, 9.5, 0.0, 0.4, 142),
    ('8934563138165', N'Mì ăn liền Hảo Hảo Tôm Chua Cay', N'Acecook', N'Thực phẩm', N'gói', 1, 75, 150, 453, 9.2, 65.0, 17.5, 2.2, 3.5, 1980),
    ('8935049500544', N'Nước mắm Nam Ngư 500ml', N'Masan', N'Gia vị', N'chai', 1, 500, 365, 42, 7.5, 2.8, 0.0, 0.0, 2.0, 7400),
    ('8934988010012', N'Dầu ăn đậu nành Simply 1L', N'Simply', N'Gia vị', N'chai', 1, 920, 365, 884, 0.0, 0.0, 100.0, 0.0, 0.0, 0),
    ('8935049510093', N'Tương ớt Chin-Su 250g', N'Chin-Su', N'Gia vị', N'chai', 1, 250, 180, 95, 1.1, 21.5, 0.3, 1.4, 16.0, 1420),
    ('8936017360113', N'Đậu hũ non Ichiban 300g', N'Ichiban', N'Thực phẩm', N'hộp', 1, 300, 10, 58, 5.8, 1.6, 3.1, 0.5, 0.6, 12),
    ('8934822101121', N'Phô mai Con Bò Cười (hộp 8 miếng)', N'Bel', N'Sữa & Đồ uống', N'hộp', 1, 112, 90, 232, 10.5, 4.0, 19.0, 0.0, 4.0, 790),
    ('8934601001125', N'Cá nục sốt cà 3 Cô Gái 155g', N'3 Cô Gái', N'Thịt & Hải sản', N'hộp', 1, 155, 365, 128, 14.5, 3.2, 6.2, 0.6, 2.1, 480),
    ('8934673600150', N'Sữa đậu nành Fami nguyên chất 200ml', N'Vinasoy', N'Sữa & Đồ uống', N'hộp', 1, 200, 120, 54, 2.7, 7.2, 1.6, 0.4, 6.2, 28),
    ('8934572100127', N'Xúc xích tiệt trùng Vissan gói 5 cây', N'Vissan', N'Thịt & Hải sản', N'gói', 1, 200, 60, 235, 12.0, 9.5, 16.5, 0.0, 1.8, 860),
    ('8934614011128', N'Đường tinh luyện Biên Hòa 1kg', N'Biên Hòa', N'Gia vị', N'gói', 1, 1000, 365, 387, 0.0, 99.8, 0.0, 0.0, 99.8, 1),
    ('8935024110123', N'Nước tương Maggi đậu nành 300ml', N'Maggi', N'Gia vị', N'chai', 1, 300, 365, 65, 6.4, 9.2, 0.1, 0.0, 4.8, 5200),
    ('8936079120015', N'Gạo thơm ST25 túi 5kg', N'SmartCook Rice', N'Thực phẩm', N'túi', 1, 5000, 180, 354, 7.2, 78.5, 0.8, 1.1, 0.1, 5),
    ('8934743001122', N'Bột canh Hải Châu gói 190g', N'Hải Châu', N'Gia vị', N'gói', 1, 190, 365, 58, 2.1, 12.4, 0.1, 0.0, 5.2, 26000),
    ('8934588012126', N'Yến mạch cán dẹt nguyên chất 500g', N'Quaker', N'Thực phẩm', N'hộp', 1, 500, 180, 389, 16.9, 66.3, 6.9, 10.6, 0.0, 2)
) AS s (barcode, ten_san_pham, thuong_hieu, danh_muc, don_vi, so_luong_mac_dinh, khoi_luong_g, han_su_dung_ngay, calo_100g, dam_100g, tinh_bot_100g, beo_100g, xo_100g, duong_100g, natri_mg_100g)
ON t.barcode = s.barcode
WHEN NOT MATCHED THEN
    INSERT (barcode, ten_san_pham, thuong_hieu, danh_muc, don_vi, so_luong_mac_dinh, khoi_luong_g, han_su_dung_ngay, calo_100g, dam_100g, tinh_bot_100g, beo_100g, xo_100g, duong_100g, natri_mg_100g, nguon_du_lieu)
    VALUES (s.barcode, s.ten_san_pham, s.thuong_hieu, s.danh_muc, s.don_vi, s.so_luong_mac_dinh, s.khoi_luong_g, s.han_su_dung_ngay, s.calo_100g, s.dam_100g, s.tinh_bot_100g, s.beo_100g, s.xo_100g, s.duong_100g, s.natri_mg_100g, N'SmartCook Catalog');
