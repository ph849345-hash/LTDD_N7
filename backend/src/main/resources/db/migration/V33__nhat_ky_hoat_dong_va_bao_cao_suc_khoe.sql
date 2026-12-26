-- V33: Nhat ky hoat dong van dong va moc can nang ban dau cho Health Dashboard & Bao cao suc khoe

IF OBJECT_ID('dbo.nhat_ky_hoat_dong', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.nhat_ky_hoat_dong (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        loai_hoat_dong NVARCHAR(40) NOT NULL DEFAULT N'di_bo',
        ngay_tap DATE NOT NULL,
        thoi_luong_phut INT NOT NULL,
        cuong_do NVARCHAR(20) NOT NULL DEFAULT N'trung_binh',
        calo_uoc_tinh_kcal DECIMAL(7,1) NULL,
        ghi_chu NVARCHAR(300) NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_nkhd_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id),
        CONSTRAINT CK_nkhd_thoi_luong CHECK (thoi_luong_phut >= 1 AND thoi_luong_phut <= 600)
    );
    CREATE INDEX IX_nkhd_tai_khoan_ngay ON dbo.nhat_ky_hoat_dong(tai_khoan_id, ngay_tap DESC, ngay_tao DESC);
END;
GO

IF COL_LENGTH('dbo.ho_so_suc_khoe', 'can_nang_ban_dau_kg') IS NULL
BEGIN
    ALTER TABLE dbo.ho_so_suc_khoe ADD can_nang_ban_dau_kg DECIMAL(5,2) NULL;
END;
GO

IF COL_LENGTH('dbo.ho_so_suc_khoe', 'ngay_bat_dau_muc_tieu') IS NULL
BEGIN
    ALTER TABLE dbo.ho_so_suc_khoe ADD ngay_bat_dau_muc_tieu DATE NULL;
END;
GO
