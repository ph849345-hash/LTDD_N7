-- V2: Them cac bang Cong thuc, Di cho, Cong dong va Thong bao

CREATE TABLE cong_thuc (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    ten_mon NVARCHAR(200) NOT NULL,
    danh_muc NVARCHAR(100) NOT NULL,
    thoi_gian_phut INT NOT NULL,
    do_kho NVARCHAR(50) NOT NULL,
    chi_phi INT NOT NULL,
    khau_phan INT NOT NULL DEFAULT 2,
    mo_ta NVARCHAR(1000) NOT NULL,
    anh_url NVARCHAR(500) NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE nguyen_lieu_cong_thuc (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    cong_thuc_id UNIQUEIDENTIFIER NOT NULL,
    ten_nguyen_lieu NVARCHAR(150) NOT NULL,
    so_luong DECIMAL(12,3) NOT NULL,
    don_vi NVARCHAR(30) NOT NULL,
    CONSTRAINT FK_nl_cong_thuc FOREIGN KEY (cong_thuc_id) REFERENCES cong_thuc(id) ON DELETE CASCADE
);
CREATE INDEX IX_nl_cong_thuc ON nguyen_lieu_cong_thuc(cong_thuc_id);

CREATE TABLE buoc_nau (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    cong_thuc_id UNIQUEIDENTIFIER NOT NULL,
    so_thu_tu INT NOT NULL,
    tieu_de NVARCHAR(200) NULL,
    noi_dung NVARCHAR(2000) NOT NULL,
    phut_thuc_hien INT NOT NULL DEFAULT 5,
    CONSTRAINT FK_buoc_cong_thuc FOREIGN KEY (cong_thuc_id) REFERENCES cong_thuc(id) ON DELETE CASCADE
);
CREATE INDEX IX_buoc_cong_thuc ON buoc_nau(cong_thuc_id, so_thu_tu);

CREATE TABLE yeu_thich_cong_thuc (
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    cong_thuc_id UNIQUEIDENTIFIER NOT NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (tai_khoan_id, cong_thuc_id),
    CONSTRAINT FK_yt_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id),
    CONSTRAINT FK_yt_cong_thuc FOREIGN KEY (cong_thuc_id) REFERENCES cong_thuc(id)
);

CREATE TABLE danh_sach_di_cho (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    ten_nguyen_lieu NVARCHAR(150) NOT NULL,
    so_luong DECIMAL(12,3) NOT NULL,
    don_vi NVARCHAR(30) NOT NULL,
    gia_du_kien INT NOT NULL DEFAULT 0,
    da_mua BIT NOT NULL DEFAULT 0,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_dc_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id)
);
CREATE INDEX IX_dc_tai_khoan ON danh_sach_di_cho(tai_khoan_id);

CREATE TABLE bai_viet_cong_dong (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    tieu_de NVARCHAR(250) NOT NULL,
    noi_dung NVARCHAR(3000) NOT NULL,
    anh_url NVARCHAR(500) NULL,
    ten_mon_thanh_pham NVARCHAR(200) NULL,
    so_tim INT NOT NULL DEFAULT 0,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_bv_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id)
);
CREATE INDEX IX_bv_tai_khoan ON bai_viet_cong_dong(tai_khoan_id, ngay_tao DESC);

CREATE TABLE binh_luan_bai_viet (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    bai_viet_id UNIQUEIDENTIFIER NOT NULL,
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    noi_dung NVARCHAR(1000) NOT NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_bl_bai_viet FOREIGN KEY (bai_viet_id) REFERENCES bai_viet_cong_dong(id) ON DELETE CASCADE,
    CONSTRAINT FK_bl_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id)
);
CREATE INDEX IX_bl_bai_viet ON binh_luan_bai_viet(bai_viet_id, ngay_tao ASC);

CREATE TABLE thong_bao (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    tieu_de NVARCHAR(200) NOT NULL,
    noi_dung NVARCHAR(1000) NOT NULL,
    loai NVARCHAR(50) NOT NULL,
    da_doc BIT NOT NULL DEFAULT 0,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_tb_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id)
);
CREATE INDEX IX_tb_tai_khoan ON thong_bao(tai_khoan_id, ngay_tao DESC);
