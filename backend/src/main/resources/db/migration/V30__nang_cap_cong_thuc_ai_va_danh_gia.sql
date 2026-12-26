-- V30: Nang cap he thong cong thuc AI minh bach, kiem soat chat luong, bao cao cong thuc sai
-- va danh gia cong thuc sau khi nau thu (khong xoa du lieu cu).

-- 1. Bo sung metadata nguon goc, trang thai kiem duyet noi dung, dung cu, meo, an toan va dinh duong uoc tinh cho cong_thuc
IF COL_LENGTH('dbo.cong_thuc', 'nguon_cong_thuc') IS NULL
    ALTER TABLE dbo.cong_thuc ADD nguon_cong_thuc VARCHAR(30) NOT NULL CONSTRAINT DF_ct_nguon_cong_thuc DEFAULT 'VERIFIED_LIBRARY';
GO
IF COL_LENGTH('dbo.cong_thuc', 'trang_thai_noi_dung') IS NULL
    ALTER TABLE dbo.cong_thuc ADD trang_thai_noi_dung VARCHAR(30) NOT NULL CONSTRAINT DF_ct_trang_thai_noi_dung DEFAULT 'VERIFIED';
GO
IF COL_LENGTH('dbo.cong_thuc', 'dung_cu_json') IS NULL
    ALTER TABLE dbo.cong_thuc ADD dung_cu_json NVARCHAR(2000) NULL;
GO
IF COL_LENGTH('dbo.cong_thuc', 'meo_che_bien') IS NULL
    ALTER TABLE dbo.cong_thuc ADD meo_che_bien NVARCHAR(2000) NULL;
GO
IF COL_LENGTH('dbo.cong_thuc', 'luu_y_an_toan') IS NULL
    ALTER TABLE dbo.cong_thuc ADD luu_y_an_toan NVARCHAR(1000) NULL;
GO
IF COL_LENGTH('dbo.cong_thuc', 'dinh_duong_uoc_tinh_json') IS NULL
    ALTER TABLE dbo.cong_thuc ADD dinh_duong_uoc_tinh_json NVARCHAR(2000) NULL;
GO
IF COL_LENGTH('dbo.cong_thuc', 'ghi_chu_bien_the') IS NULL
    ALTER TABLE dbo.cong_thuc ADD ghi_chu_bien_the NVARCHAR(1000) NULL;
GO

-- Phan loai cac cong thuc nguoi dung da dang truoc day
UPDATE dbo.cong_thuc
SET nguon_cong_thuc = 'USER_SHARED',
    trang_thai_noi_dung = CASE
        WHEN COALESCE(quyen_rieng_tu, 'public') = 'private' THEN 'VERIFIED'
        ELSE 'PENDING_MODERATION'
    END
WHERE tai_khoan_id IS NOT NULL
  AND nguon_cong_thuc = 'VERIFIED_LIBRARY';
GO

-- Giu nguyen lich su 3 ban nhap "Banh tai yen" do AI tu sinh truoc khi nang cap (khong xoa du lieu),
-- nhung gan dung nhan AI_UNVERIFIED / AI_PERSONAL va dua ve pham vi khong tu cong khai trong thu vien chuan.
UPDATE dbo.cong_thuc
SET nguon_cong_thuc = 'AI_PERSONAL',
    trang_thai_noi_dung = 'AI_UNVERIFIED'
WHERE id IN (
    '19fb7cef-a7b1-4398-8ba2-0f232b8b2909',
    'b71fa3da-12db-4e73-afb5-4fb806523778',
    '90785e8d-71c2-4fcb-9ca7-56760eada8bb'
);
GO

-- 2. Mo rong bang danh_gia_cong_thuc cho danh gia sau khi nau thu (do chinh xac, muc do phu hop)
IF COL_LENGTH('dbo.danh_gia_cong_thuc', 'da_nau_thu') IS NULL
    ALTER TABLE dbo.danh_gia_cong_thuc ADD da_nau_thu BIT NOT NULL CONSTRAINT DF_dgct_da_nau_thu DEFAULT 0;
GO
IF COL_LENGTH('dbo.danh_gia_cong_thuc', 'do_chinh_xac') IS NULL
    ALTER TABLE dbo.danh_gia_cong_thuc ADD do_chinh_xac INT NULL;
GO
IF COL_LENGTH('dbo.danh_gia_cong_thuc', 'nhan_xet_dinh_luong') IS NULL
    ALTER TABLE dbo.danh_gia_cong_thuc ADD nhan_xet_dinh_luong NVARCHAR(60) NULL;
GO

-- 3. Tao bang bao_cao_cong_thuc de nguoi dung bao cao cong thuc AI hoac cong thuc sai
IF OBJECT_ID('dbo.bao_cao_cong_thuc', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.bao_cao_cong_thuc (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
        cong_thuc_id UNIQUEIDENTIFIER NULL,
        tai_khoan_id UNIQUEIDENTIFIER NULL,
        ten_mon NVARCHAR(200) NOT NULL,
        nguon_cong_thuc VARCHAR(30) NOT NULL DEFAULT 'AI_GENERATED',
        ly_do NVARCHAR(120) NOT NULL,
        chi_tiet NVARCHAR(1500) NULL,
        noi_dung_json NVARCHAR(MAX) NULL,
        trang_thai VARCHAR(30) NOT NULL DEFAULT 'PENDING',
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
    );
    CREATE INDEX IX_bcct_cong_thuc ON dbo.bao_cao_cong_thuc(cong_thuc_id, ngay_tao DESC);
END;
GO
