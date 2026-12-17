-- V17: Ho so so thich an uong, di ung/khong thich va ho so tung thanh vien gia dinh

IF OBJECT_ID('dbo.so_thich_an_uong', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.so_thich_an_uong (
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        so_thich NVARCHAR(1000) NOT NULL DEFAULT N'',
        che_do_an NVARCHAR(500) NOT NULL DEFAULT N'',
        di_ung NVARCHAR(1000) NOT NULL DEFAULT N'',
        khong_thich NVARCHAR(1000) NOT NULL DEFAULT N'',
        tu_dong_loc_gia_dinh BIT NOT NULL DEFAULT 1,
        ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_stau_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id)
    );
END;
GO

IF OBJECT_ID('dbo.ho_so_thanh_vien_gia_dinh', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.ho_so_thanh_vien_gia_dinh (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        ten_thanh_vien NVARCHAR(100) NOT NULL,
        nhom_doi_tuong NVARCHAR(40) NOT NULL DEFAULT N'nguoi_lon',
        tuoi INT NULL,
        che_do_an NVARCHAR(500) NOT NULL DEFAULT N'',
        di_ung NVARCHAR(500) NOT NULL DEFAULT N'',
        khong_thich NVARCHAR(500) NOT NULL DEFAULT N'',
        ghi_chu NVARCHAR(400) NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_tvgd_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id)
    );
    CREATE INDEX IX_tvgd_tai_khoan ON dbo.ho_so_thanh_vien_gia_dinh(tai_khoan_id, ngay_tao ASC);
END;
GO
