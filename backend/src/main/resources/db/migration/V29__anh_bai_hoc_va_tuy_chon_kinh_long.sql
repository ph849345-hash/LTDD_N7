-- V29: Bo sung metadata hinh anh bai hoc nau an (bai_hoc_nau_an), tuy chon Liquid Glass (tuy_chon_giao_dien)
-- va dong bo lien ket cong thuc chuan 1-1 cho cac bai hoc da co mon thuc hanh tuong ung.

-- 1. Cot hinh anh xac minh rieng cho bai_hoc_nau_an (khong lam mat du lieu cu)
IF COL_LENGTH('dbo.bai_hoc_nau_an', 'anh_url') IS NULL
    ALTER TABLE dbo.bai_hoc_nau_an ADD anh_url NVARCHAR(500) NULL;
GO
IF COL_LENGTH('dbo.bai_hoc_nau_an', 'anh_thumbnail_url') IS NULL
    ALTER TABLE dbo.bai_hoc_nau_an ADD anh_thumbnail_url NVARCHAR(500) NULL;
GO
IF COL_LENGTH('dbo.bai_hoc_nau_an', 'loai_anh') IS NULL
    ALTER TABLE dbo.bai_hoc_nau_an ADD loai_anh VARCHAR(30) NULL;
GO
IF COL_LENGTH('dbo.bai_hoc_nau_an', 'trang_thai_anh') IS NULL
    ALTER TABLE dbo.bai_hoc_nau_an ADD trang_thai_anh VARCHAR(20) NOT NULL CONSTRAINT DF_bhna_trang_thai_anh DEFAULT 'PENDING';
GO
IF COL_LENGTH('dbo.bai_hoc_nau_an', 'nguon_anh') IS NULL
    ALTER TABLE dbo.bai_hoc_nau_an ADD nguon_anh NVARCHAR(100) NULL;
GO
IF COL_LENGTH('dbo.bai_hoc_nau_an', 'ghi_chu_ban_quyen') IS NULL
    ALTER TABLE dbo.bai_hoc_nau_an ADD ghi_chu_ban_quyen NVARCHAR(300) NULL;
GO

-- 2. Cot dong bo trang thai Liquid Glass toan ung dung theo tai khoan
IF COL_LENGTH('dbo.tuy_chon_giao_dien', 'hieu_ung_kinh_long') IS NULL
    ALTER TABLE dbo.tuy_chon_giao_dien ADD hieu_ung_kinh_long BIT NOT NULL CONSTRAINT DF_tcgd_kinh_long DEFAULT 1;
GO

-- 3. Chuan hoa lien ket cong_thuc_lien_ket_id cho cac bai hoc co mon thuc hanh dung 1-1
-- Bai hoc "Nghe thuat thang nuoc mau & kho thit mem" -> Thit kho to (dung voi "kho thit mem")
UPDATE dbo.bai_hoc_nau_an
SET cong_thuc_lien_ket_id = (SELECT TOP 1 id FROM dbo.cong_thuc WHERE ten_mon = N'Thịt kho tộ')
WHERE tieu_de LIKE N'%thắng nước màu%'
  AND EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Thịt kho tộ');
GO

-- Bai hoc "So che rau cu & khu tanh thit ca" -> Ca loc hap gung hanh (khop ky thuat khu tanh bang gung hanh)
UPDATE dbo.bai_hoc_nau_an
SET cong_thuc_lien_ket_id = (SELECT TOP 1 id FROM dbo.cong_thuc WHERE ten_mon = N'Cá lóc hấp gừng hành')
WHERE cong_thuc_lien_ket_id IS NULL
  AND tieu_de LIKE N'%khử tanh thịt cá%'
  AND EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Cá lóc hấp gừng hành');
GO

-- Bai hoc "Can dong chuan & nhan biet nhiet lo / chao" -> Banh pancake trai cay
UPDATE dbo.bai_hoc_nau_an
SET cong_thuc_lien_ket_id = (SELECT TOP 1 id FROM dbo.cong_thuc WHERE ten_mon = N'Bánh pancake trái cây')
WHERE cong_thuc_lien_ket_id IS NULL
  AND tieu_de LIKE N'%Cân đong chuẩn%'
  AND EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Bánh pancake trái cây');
GO

-- Bai hoc "Quy tac dia an can bang (Healthy Plate)" -> Salad bo trung long dao
UPDATE dbo.bai_hoc_nau_an
SET cong_thuc_lien_ket_id = (SELECT TOP 1 id FROM dbo.cong_thuc WHERE ten_mon = N'Salad bơ trứng lòng đào')
WHERE cong_thuc_lien_ket_id IS NULL
  AND tieu_de LIKE N'%đĩa ăn cân bằng%'
  AND EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Salad bơ trứng lòng đào');
GO

-- 4. Sao chep thong tin anh da xac minh tu cong thuc lien ket (chi khi cong thuc dat chuan VERIFIED)
UPDATE b
SET
    b.anh_url = c.anh_url,
    b.anh_thumbnail_url = COALESCE(c.anh_thumbnail_url, c.anh_url),
    b.loai_anh = COALESCE(c.loai_anh, 'REAL_PHOTO'),
    b.trang_thai_anh = 'VERIFIED',
    b.nguon_anh = COALESCE(c.nguon_anh, 'LINKED_RECIPE'),
    b.ghi_chu_ban_quyen = c.ghi_chu_ban_quyen
FROM dbo.bai_hoc_nau_an b
JOIN dbo.cong_thuc c ON b.cong_thuc_lien_ket_id = c.id
WHERE (b.anh_url IS NULL OR b.trang_thai_anh <> 'VERIFIED')
  AND c.anh_url IS NOT NULL
  AND LTRIM(RTRIM(c.anh_url)) <> N''
  AND UPPER(COALESCE(c.trang_thai_anh, 'PENDING')) = 'VERIFIED';
GO
