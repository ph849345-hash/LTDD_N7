-- V5: Ho so ca nhan, ngay sinh & cung hoang dao, khoa doi ten 7 ngay,
-- he thong theo doi (follow), quyen rieng tu bai viet va Tin (Story) 24 gio.
-- Bao toan 100% du lieu va bang hien co.

IF COL_LENGTH('tai_khoan', 'ten_tai_khoan') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD ten_tai_khoan NVARCHAR(50) NULL;
END;
GO

IF COL_LENGTH('tai_khoan', 'anh_bia_url') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD anh_bia_url NVARCHAR(500) NULL;
END;
GO

IF COL_LENGTH('tai_khoan', 'gioi_thieu') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD gioi_thieu NVARCHAR(500) NULL;
END;
GO

IF COL_LENGTH('tai_khoan', 'ngay_sinh') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD ngay_sinh DATE NULL;
END;
GO

IF COL_LENGTH('tai_khoan', 'hien_thi_ngay_sinh') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD hien_thi_ngay_sinh VARCHAR(20) NOT NULL CONSTRAINT DF_tk_hien_thi_ngay_sinh DEFAULT 'hidden';
END;
GO

IF COL_LENGTH('tai_khoan', 'hien_thi_cung_hoang_dao') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD hien_thi_cung_hoang_dao BIT NOT NULL CONSTRAINT DF_tk_hien_thi_cung DEFAULT 1;
END;
GO

IF COL_LENGTH('tai_khoan', 'doi_ten_gan_nhat') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD doi_ten_gan_nhat DATETIME2 NULL;
END;
GO

IF COL_LENGTH('tai_khoan', 'cho_phep_doi_ten_tu') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD cho_phep_doi_ten_tu DATETIME2 NULL;
END;
GO

IF COL_LENGTH('tai_khoan', 'cho_phep_goi_y') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD cho_phep_goi_y BIT NOT NULL CONSTRAINT DF_tk_cho_phep_goi_y DEFAULT 1;
END;
GO

IF COL_LENGTH('tai_khoan', 'trang_thai_hoat_dong') IS NULL
BEGIN
    ALTER TABLE tai_khoan ADD trang_thai_hoat_dong BIT NOT NULL CONSTRAINT DF_tk_trang_thai DEFAULT 1;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tai_khoan_ten_tai_khoan' AND object_id = OBJECT_ID('tai_khoan'))
BEGIN
    CREATE UNIQUE INDEX UX_tai_khoan_ten_tai_khoan ON tai_khoan(ten_tai_khoan) WHERE ten_tai_khoan IS NOT NULL;
END;
GO

IF COL_LENGTH('bai_viet_cong_dong', 'quyen_rieng_tu') IS NULL
BEGIN
    ALTER TABLE bai_viet_cong_dong ADD quyen_rieng_tu VARCHAR(30) NOT NULL CONSTRAINT DF_bv_quyen_rieng_tu DEFAULT 'public';
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_bv_quyen_rieng_tu_ngay_tao' AND object_id = OBJECT_ID('bai_viet_cong_dong'))
BEGIN
    CREATE INDEX IX_bv_quyen_rieng_tu_ngay_tao ON bai_viet_cong_dong(quyen_rieng_tu, ngay_tao DESC);
END;
GO

IF OBJECT_ID('theo_doi_nguoi_dung', 'U') IS NULL
BEGIN
    CREATE TABLE theo_doi_nguoi_dung (
        nguoi_theo_doi_id UNIQUEIDENTIFIER NOT NULL,
        nguoi_duoc_theo_doi_id UNIQUEIDENTIFIER NOT NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_theo_doi_nguoi_dung PRIMARY KEY (nguoi_theo_doi_id, nguoi_duoc_theo_doi_id),
        CONSTRAINT CK_theo_doi_khong_tu_follow CHECK (nguoi_theo_doi_id <> nguoi_duoc_theo_doi_id),
        CONSTRAINT FK_td_follower FOREIGN KEY (nguoi_theo_doi_id) REFERENCES tai_khoan(id),
        CONSTRAINT FK_td_following FOREIGN KEY (nguoi_duoc_theo_doi_id) REFERENCES tai_khoan(id)
    );
    CREATE INDEX IX_td_follower ON theo_doi_nguoi_dung(nguoi_theo_doi_id, ngay_tao DESC);
    CREATE INDEX IX_td_following ON theo_doi_nguoi_dung(nguoi_duoc_theo_doi_id, ngay_tao DESC);
END;
GO

IF OBJECT_ID('luot_thich_bai_viet', 'U') IS NULL
BEGIN
    CREATE TABLE luot_thich_bai_viet (
        bai_viet_id UNIQUEIDENTIFIER NOT NULL,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_luot_thich_bai_viet PRIMARY KEY (bai_viet_id, tai_khoan_id),
        CONSTRAINT FK_lt_bai_viet FOREIGN KEY (bai_viet_id) REFERENCES bai_viet_cong_dong(id) ON DELETE CASCADE,
        CONSTRAINT FK_lt_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id)
    );
END;
GO

IF OBJECT_ID('tin_khoanh_khac', 'U') IS NULL
BEGIN
    CREATE TABLE tin_khoanh_khac (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        noi_dung NVARCHAR(1000) NULL,
        anh_url NVARCHAR(500) NULL,
        thumbnail_url NVARCHAR(500) NULL,
        mau_nen VARCHAR(20) NULL,
        quyen_rieng_tu VARCHAR(30) NOT NULL CONSTRAINT DF_tin_quyen_rieng_tu DEFAULT 'public',
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        het_han_luc DATETIME2 NOT NULL,
        CONSTRAINT FK_tin_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id)
    );
    CREATE INDEX IX_tin_het_han ON tin_khoanh_khac(het_han_luc DESC, tai_khoan_id);
END;
GO

IF OBJECT_ID('luot_xem_tin', 'U') IS NULL
BEGIN
    CREATE TABLE luot_xem_tin (
        tin_id UNIQUEIDENTIFIER NOT NULL,
        nguoi_xem_id UNIQUEIDENTIFIER NOT NULL,
        ngay_xem DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_luot_xem_tin PRIMARY KEY (tin_id, nguoi_xem_id),
        CONSTRAINT FK_lxt_tin FOREIGN KEY (tin_id) REFERENCES tin_khoanh_khac(id) ON DELETE CASCADE,
        CONSTRAINT FK_lxt_tai_khoan FOREIGN KEY (nguoi_xem_id) REFERENCES tai_khoan(id)
    );
END;
GO
