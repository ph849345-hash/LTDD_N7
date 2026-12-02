CREATE TABLE tai_khoan (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    ho_ten NVARCHAR(100) NOT NULL,
    email NVARCHAR(254) NOT NULL UNIQUE,
    mat_khau_hash NVARCHAR(100) NOT NULL,
    anh_dai_dien_url NVARCHAR(500) NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE phien_dang_nhap (
    token_hash VARCHAR(64) NOT NULL PRIMARY KEY,
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    het_han_luc DATETIME2 NOT NULL,
    da_thu_hoi BIT NOT NULL DEFAULT 0,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_phien_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id)
);
CREATE INDEX IX_phien_tai_khoan ON phien_dang_nhap(tai_khoan_id, het_han_luc);

CREATE TABLE nguyen_lieu_tu_lanh (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    ten_nguyen_lieu NVARCHAR(150) NOT NULL,
    so_luong DECIMAL(12,3) NOT NULL,
    don_vi NVARCHAR(30) NOT NULL,
    han_su_dung DATE NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_nguyen_lieu_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id)
);
CREATE INDEX IX_nguyen_lieu_tai_khoan ON nguyen_lieu_tu_lanh(tai_khoan_id, han_su_dung);
