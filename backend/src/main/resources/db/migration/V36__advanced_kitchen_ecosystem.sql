-- V36: Bổ sung hệ sinh thái bếp nâng cao SmartCook
-- 1. Quét hóa đơn siêu thị (Receipt OCR)
-- 2. Nhật ký chống lãng phí thực phẩm (Zero-Waste & Tiết kiệm)
-- 3. Nhóm gia đình dùng chung Tủ lạnh, Đi chợ & Thực đơn giữa nhiều tài khoản

IF OBJECT_ID('dbo.hoa_don_quet', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.hoa_don_quet (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        nhom_gia_dinh_id UNIQUEIDENTIFIER NULL,
        ten_cua_hang NVARCHAR(150) NULL,
        ngay_mua DATE NULL,
        tong_tien INT NOT NULL DEFAULT 0,
        so_mon INT NOT NULL DEFAULT 0,
        items_json NVARCHAR(MAX) NULL,
        da_dong_bo_tu_lanh BIT NOT NULL DEFAULT 1,
        da_dong_bo_di_cho BIT NOT NULL DEFAULT 1,
        ngay_quet DATETIME2 NOT NULL DEFAULT SYSDATETIME()
    );
    CREATE INDEX idx_hoa_don_quet_acc_date ON dbo.hoa_don_quet (tai_khoan_id, ngay_quet DESC);
END;

IF OBJECT_ID('dbo.nhat_ky_lang_phi_thuc_pham', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.nhat_ky_lang_phi_thuc_pham (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        nhom_gia_dinh_id UNIQUEIDENTIFIER NULL,
        nguyen_lieu_ten NVARCHAR(160) NOT NULL,
        so_luong DECIMAL(12, 3) NOT NULL DEFAULT 1,
        don_vi NVARCHAR(40) NOT NULL DEFAULT N'phần',
        trang_thai NVARCHAR(30) NOT NULL,
        uoc_tinh_tien_vnd INT NOT NULL DEFAULT 0,
        ngay_ghi_nhan DATETIME2 NOT NULL DEFAULT SYSDATETIME()
    );
    CREATE INDEX idx_lang_phi_acc_date ON dbo.nhat_ky_lang_phi_thuc_pham (tai_khoan_id, ngay_ghi_nhan DESC);
    CREATE INDEX idx_lang_phi_status ON dbo.nhat_ky_lang_phi_thuc_pham (tai_khoan_id, trang_thai);
END;

IF OBJECT_ID('dbo.nhom_gia_dinh', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.nhom_gia_dinh (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        ten_nhom NVARCHAR(120) NOT NULL,
        ma_moi NVARCHAR(16) NOT NULL,
        chu_nhom_id UNIQUEIDENTIFIER NOT NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSDATETIME()
    );
    CREATE UNIQUE INDEX uq_nhom_gia_dinh_ma_moi ON dbo.nhom_gia_dinh (ma_moi);
END;

IF OBJECT_ID('dbo.thanh_vien_nhom_gia_dinh', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.thanh_vien_nhom_gia_dinh (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        nhom_id UNIQUEIDENTIFIER NOT NULL,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        vai_tro NVARCHAR(20) NOT NULL DEFAULT 'MEMBER',
        biet_danh NVARCHAR(100) NULL,
        ngay_tham_gia DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
        CONSTRAINT fk_tv_nhom_gd_nhom FOREIGN KEY (nhom_id) REFERENCES dbo.nhom_gia_dinh(id) ON DELETE CASCADE
    );
    CREATE UNIQUE INDEX uq_tv_nhom_gd_acc ON dbo.thanh_vien_nhom_gia_dinh (tai_khoan_id);
    CREATE INDEX idx_tv_nhom_gd_nhom ON dbo.thanh_vien_nhom_gia_dinh (nhom_id);
END;

IF COL_LENGTH('dbo.nguyen_lieu_tu_lanh', 'nhom_gia_dinh_id') IS NULL
BEGIN
    ALTER TABLE dbo.nguyen_lieu_tu_lanh ADD nhom_gia_dinh_id UNIQUEIDENTIFIER NULL;
    CREATE INDEX idx_nguyen_lieu_nhom_gd ON dbo.nguyen_lieu_tu_lanh (nhom_gia_dinh_id, han_su_dung);
END;

IF COL_LENGTH('dbo.danh_sach_di_cho', 'nhom_gia_dinh_id') IS NULL
BEGIN
    ALTER TABLE dbo.danh_sach_di_cho ADD nhom_gia_dinh_id UNIQUEIDENTIFIER NULL;
    CREATE INDEX idx_di_cho_nhom_gd ON dbo.danh_sach_di_cho (nhom_gia_dinh_id, ngay_tao DESC);
END;

IF COL_LENGTH('dbo.ke_hoach_bua_an', 'nhom_gia_dinh_id') IS NULL
BEGIN
    ALTER TABLE dbo.ke_hoach_bua_an ADD nhom_gia_dinh_id UNIQUEIDENTIFIER NULL;
    CREATE INDEX idx_ke_hoach_nhom_gd ON dbo.ke_hoach_bua_an (nhom_gia_dinh_id, ngay_bat_dau DESC);
END;
