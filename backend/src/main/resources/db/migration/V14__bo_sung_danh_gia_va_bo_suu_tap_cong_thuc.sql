-- V14: Bo sung thoi gian chuan bi, danh gia mon an va bo suu tap cong thuc ca nhan

IF COL_LENGTH('dbo.cong_thuc', 'thoi_gian_chuan_bi_phut') IS NULL
BEGIN
    ALTER TABLE dbo.cong_thuc
        ADD thoi_gian_chuan_bi_phut INT NULL;
END;
GO

UPDATE dbo.cong_thuc
SET thoi_gian_chuan_bi_phut = CASE
    WHEN thoi_gian_phut <= 10 THEN 3
    WHEN thoi_gian_phut <= 20 THEN 5
    WHEN thoi_gian_phut <= 35 THEN 10
    ELSE 15
END
WHERE thoi_gian_chuan_bi_phut IS NULL;
GO

IF OBJECT_ID('dbo.danh_gia_cong_thuc', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.danh_gia_cong_thuc (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        cong_thuc_id UNIQUEIDENTIFIER NOT NULL,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        so_sao INT NOT NULL CHECK (so_sao >= 1 AND so_sao <= 5),
        noi_dung NVARCHAR(1500) NOT NULL DEFAULT N'',
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_dg_cong_thuc FOREIGN KEY (cong_thuc_id) REFERENCES dbo.cong_thuc(id) ON DELETE CASCADE,
        CONSTRAINT FK_dg_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id),
        CONSTRAINT UQ_dg_cong_thuc_tai_khoan UNIQUE (cong_thuc_id, tai_khoan_id)
    );
    CREATE INDEX IX_dg_cong_thuc ON dbo.danh_gia_cong_thuc(cong_thuc_id, ngay_tao DESC);
END;
GO

IF OBJECT_ID('dbo.bo_suu_tap_cong_thuc', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.bo_suu_tap_cong_thuc (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        ten_bo_suu_tap NVARCHAR(120) NOT NULL,
        mo_ta NVARCHAR(400) NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_bst_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id)
    );
    CREATE INDEX IX_bst_tai_khoan ON dbo.bo_suu_tap_cong_thuc(tai_khoan_id, ngay_tao DESC);
END;
GO

IF OBJECT_ID('dbo.bo_suu_tap_cong_thuc_mon', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.bo_suu_tap_cong_thuc_mon (
        bo_suu_tap_id UNIQUEIDENTIFIER NOT NULL,
        cong_thuc_id UNIQUEIDENTIFIER NOT NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        PRIMARY KEY (bo_suu_tap_id, cong_thuc_id),
        CONSTRAINT FK_bstm_bo_suu_tap FOREIGN KEY (bo_suu_tap_id) REFERENCES dbo.bo_suu_tap_cong_thuc(id) ON DELETE CASCADE,
        CONSTRAINT FK_bstm_cong_thuc FOREIGN KEY (cong_thuc_id) REFERENCES dbo.cong_thuc(id) ON DELETE CASCADE
    );
    CREATE INDEX IX_bstm_cong_thuc ON dbo.bo_suu_tap_cong_thuc_mon(cong_thuc_id);
END;
GO
