-- V38: Tủ gia vị nền luôn có sẵn & Lịch sử tự học giá đi chợ thực tế từ hóa đơn OCR / mua sắm

IF OBJECT_ID('dbo.gia_vi_nen', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.gia_vi_nen (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        ten_gia_vi NVARCHAR(120) NOT NULL,
        ten_chuan_hoa NVARCHAR(120) NOT NULL,
        danh_muc NVARCHAR(60) NOT NULL DEFAULT N'Gia vị',
        co_san BIT NOT NULL DEFAULT 1,
        don_vi NVARCHAR(30) NOT NULL DEFAULT N'chai',
        gia_tham_khao_vnd INT NOT NULL DEFAULT 0,
        ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
        CONSTRAINT FK_gvn_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id) ON DELETE CASCADE,
        CONSTRAINT UQ_gvn_tai_khoan_ten UNIQUE (tai_khoan_id, ten_chuan_hoa)
    );
    CREATE INDEX IX_gvn_tai_khoan ON dbo.gia_vi_nen(tai_khoan_id, co_san);
END;

IF OBJECT_ID('dbo.lich_su_gia_nguyen_lieu', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.lich_su_gia_nguyen_lieu (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        ten_nguyen_lieu NVARCHAR(150) NOT NULL,
        ten_chuan_hoa NVARCHAR(150) NOT NULL,
        cua_hang NVARCHAR(150) NULL,
        don_gia_vnd INT NOT NULL DEFAULT 0,
        don_vi NVARCHAR(30) NOT NULL DEFAULT N'phần',
        so_luong DECIMAL(12, 3) NOT NULL DEFAULT 1,
        tong_tien_vnd INT NOT NULL DEFAULT 0,
        nguon NVARCHAR(40) NOT NULL DEFAULT N'receipt',
        ngay_mua DATE NOT NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
        CONSTRAINT FK_lsgnl_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id) ON DELETE CASCADE
    );
    CREATE INDEX IX_lsgnl_tai_khoan_ten ON dbo.lich_su_gia_nguyen_lieu(tai_khoan_id, ten_chuan_hoa, ngay_tao DESC);
END;
