-- V4: Bo sung xac thuc so dien thoai qua SMS OTP va tuy chon giao dien theo mua
-- Bao toan 100% du lieu tai khoan cu.

IF COL_LENGTH('tai_khoan', 'so_dien_thoai') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD so_dien_thoai VARCHAR(20) NULL;
END;
GO

IF COL_LENGTH('tai_khoan', 'da_xac_thuc_sdt') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD da_xac_thuc_sdt BIT NOT NULL CONSTRAINT DF_tai_khoan_xac_thuc_sdt DEFAULT 0;
END;
GO

DECLARE @uqName NVARCHAR(200);
SELECT @uqName = kc.name
FROM sys.key_constraints kc
JOIN sys.index_columns ic ON kc.parent_object_id = ic.object_id AND kc.unique_index_id = ic.index_id
JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
WHERE kc.parent_object_id = OBJECT_ID('tai_khoan')
  AND kc.type = 'UQ'
  AND c.name = 'email';

IF @uqName IS NOT NULL
BEGIN
    EXEC('ALTER TABLE tai_khoan DROP CONSTRAINT [' + @uqName + ']');
END;
GO

ALTER TABLE tai_khoan ALTER COLUMN email NVARCHAR(254) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tai_khoan_email' AND object_id = OBJECT_ID('tai_khoan'))
BEGIN
    CREATE UNIQUE INDEX UX_tai_khoan_email ON tai_khoan(email) WHERE email IS NOT NULL;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tai_khoan_so_dien_thoai' AND object_id = OBJECT_ID('tai_khoan'))
BEGIN
    CREATE UNIQUE INDEX UX_tai_khoan_so_dien_thoai ON tai_khoan(so_dien_thoai) WHERE so_dien_thoai IS NOT NULL;
END;
GO

IF OBJECT_ID('ma_xac_thuc_otp', 'U') IS NULL
BEGIN
    CREATE TABLE ma_xac_thuc_otp (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        so_dien_thoai VARCHAR(20) NOT NULL,
        ma_otp_hash VARCHAR(64) NOT NULL,
        loai VARCHAR(30) NOT NULL,
        het_han_luc DATETIME2 NOT NULL,
        so_lan_thu INT NOT NULL DEFAULT 0,
        da_su_dung BIT NOT NULL DEFAULT 0,
        gui_lai_lan_cuoi DATETIME2 NOT NULL,
        so_lan_gui INT NOT NULL DEFAULT 1,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
    );
    CREATE INDEX IX_otp_sdt_loai ON ma_xac_thuc_otp(so_dien_thoai, loai, ngay_tao DESC);
END;
GO

IF OBJECT_ID('tuy_chon_giao_dien', 'U') IS NULL
BEGIN
    CREATE TABLE tuy_chon_giao_dien (
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        chu_de_mua VARCHAR(30) NOT NULL DEFAULT 'classic',
        che_do_hien_thi VARCHAR(20) NOT NULL DEFAULT 'system',
        ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_tuy_chon_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id) ON DELETE CASCADE
    );
END;
GO
