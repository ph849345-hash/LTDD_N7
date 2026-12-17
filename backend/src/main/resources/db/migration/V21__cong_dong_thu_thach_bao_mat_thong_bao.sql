-- V21: Cong dong mo rong (loai bai, chia se, thinh hanh, bao cao, chan, an, ghim, cam xuc binh luan, binh chon),
--      thu thach & huy hieu, nhat ky bep, nau cung nhau, cai dat thong bao, bo suu tap cong khai.

-- 1. Cot moi cho bai viet cong dong
IF COL_LENGTH('dbo.bai_viet_cong_dong', 'loai_bai') IS NULL
    ALTER TABLE dbo.bai_viet_cong_dong ADD loai_bai NVARCHAR(30) NOT NULL CONSTRAINT DF_bv_loai_bai DEFAULT N'post';
GO
IF COL_LENGTH('dbo.bai_viet_cong_dong', 'so_chia_se') IS NULL
    ALTER TABLE dbo.bai_viet_cong_dong ADD so_chia_se INT NOT NULL CONSTRAINT DF_bv_so_chia_se DEFAULT 0;
GO
IF COL_LENGTH('dbo.bai_viet_cong_dong', 'video_url') IS NULL
    ALTER TABLE dbo.bai_viet_cong_dong ADD video_url NVARCHAR(500) NULL;
GO

-- 2. Ghim binh luan
IF COL_LENGTH('dbo.binh_luan_bai_viet', 'ghim') IS NULL
    ALTER TABLE dbo.binh_luan_bai_viet ADD ghim BIT NOT NULL CONSTRAINT DF_bl_ghim DEFAULT 0;
GO

-- 3. Thong bao co lien ket toi bai viet / doi tuong
IF COL_LENGTH('dbo.thong_bao', 'lien_ket_id') IS NULL
    ALTER TABLE dbo.thong_bao ADD lien_ket_id UNIQUEIDENTIFIER NULL;
GO

-- 4. Bo suu tap cong thuc cong khai
IF COL_LENGTH('dbo.bo_suu_tap_cong_thuc', 'cong_khai') IS NULL
    ALTER TABLE dbo.bo_suu_tap_cong_thuc ADD cong_khai BIT NOT NULL CONSTRAINT DF_bst_cong_khai DEFAULT 0;
GO

-- 5. Bao cao vi pham (bai viet / binh luan)
IF OBJECT_ID('dbo.bao_cao_vi_pham', 'U') IS NULL
CREATE TABLE dbo.bao_cao_vi_pham (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    loai_doi_tuong NVARCHAR(20) NOT NULL,
    doi_tuong_id UNIQUEIDENTIFIER NOT NULL,
    ly_do NVARCHAR(300) NOT NULL,
    trang_thai NVARCHAR(20) NOT NULL DEFAULT N'moi',
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_bao_cao UNIQUE (tai_khoan_id, loai_doi_tuong, doi_tuong_id)
);
GO

-- 6. Chan nguoi dung
IF OBJECT_ID('dbo.chan_nguoi_dung', 'U') IS NULL
CREATE TABLE dbo.chan_nguoi_dung (
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    bi_chan_id UNIQUEIDENTIFIER NOT NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (tai_khoan_id, bi_chan_id)
);
GO

-- 7. An bai viet khoi bang tin cua toi
IF OBJECT_ID('dbo.an_bai_viet', 'U') IS NULL
CREATE TABLE dbo.an_bai_viet (
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    bai_viet_id UNIQUEIDENTIFIER NOT NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (tai_khoan_id, bai_viet_id)
);
GO

-- 8. Cam xuc cho binh luan
IF OBJECT_ID('dbo.cam_xuc_binh_luan', 'U') IS NULL
CREATE TABLE dbo.cam_xuc_binh_luan (
    binh_luan_id UNIQUEIDENTIFIER NOT NULL,
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    loai NVARCHAR(20) NOT NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (binh_luan_id, tai_khoan_id)
);
GO

-- 9. Binh chon mon an (bai viet)
IF OBJECT_ID('dbo.binh_chon_bai_viet', 'U') IS NULL
CREATE TABLE dbo.binh_chon_bai_viet (
    bai_viet_id UNIQUEIDENTIFIER NOT NULL,
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (bai_viet_id, tai_khoan_id)
);
GO

-- 10. Thu thach nau an + tham gia + huy hieu
IF OBJECT_ID('dbo.thu_thach_nau_an', 'U') IS NULL
CREATE TABLE dbo.thu_thach_nau_an (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    tieu_de NVARCHAR(200) NOT NULL,
    mo_ta NVARCHAR(600) NULL,
    so_mon_muc_tieu INT NOT NULL DEFAULT 3,
    huy_hieu NVARCHAR(100) NOT NULL DEFAULT N'Đầu bếp chăm chỉ',
    bieu_tuong NVARCHAR(30) NOT NULL DEFAULT N'trophy',
    ngay_bat_dau DATE NOT NULL,
    ngay_ket_thuc DATE NOT NULL,
    tao_boi UNIQUEIDENTIFIER NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

IF OBJECT_ID('dbo.tham_gia_thu_thach', 'U') IS NULL
CREATE TABLE dbo.tham_gia_thu_thach (
    thu_thach_id UNIQUEIDENTIFIER NOT NULL,
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    so_mon_da_nau INT NOT NULL DEFAULT 0,
    hoan_thanh BIT NOT NULL DEFAULT 0,
    ngay_tham_gia DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    ngay_hoan_thanh DATETIME2 NULL,
    PRIMARY KEY (thu_thach_id, tai_khoan_id)
);
GO

IF OBJECT_ID('dbo.huy_hieu_nguoi_dung', 'U') IS NULL
CREATE TABLE dbo.huy_hieu_nguoi_dung (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    thu_thach_id UNIQUEIDENTIFIER NULL,
    ten NVARCHAR(100) NOT NULL,
    bieu_tuong NVARCHAR(30) NOT NULL DEFAULT N'trophy',
    ngay_nhan DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

-- 11. Nhat ky bep ca nhan
IF OBJECT_ID('dbo.nhat_ky_bep', 'U') IS NULL
CREATE TABLE dbo.nhat_ky_bep (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    ten_mon NVARCHAR(200) NOT NULL,
    ghi_chu NVARCHAR(1000) NULL,
    anh_url NVARCHAR(500) NULL,
    danh_gia INT NULL,
    cong_thuc_id UNIQUEIDENTIFIER NULL,
    ngay_nau DATE NOT NULL DEFAULT CAST(SYSUTCDATETIME() AS DATE),
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

-- 12. Hoat dong "Nau cung nhau"
IF OBJECT_ID('dbo.hoat_dong_nau_cung', 'U') IS NULL
CREATE TABLE dbo.hoat_dong_nau_cung (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    tieu_de NVARCHAR(200) NOT NULL,
    mo_ta NVARCHAR(600) NULL,
    ten_mon NVARCHAR(200) NOT NULL,
    thoi_gian_bat_dau DATETIME2 NOT NULL,
    tao_boi UNIQUEIDENTIFIER NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

IF OBJECT_ID('dbo.tham_gia_nau_cung', 'U') IS NULL
CREATE TABLE dbo.tham_gia_nau_cung (
    hoat_dong_id UNIQUEIDENTIFIER NOT NULL,
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    anh_url NVARCHAR(500) NULL,
    ghi_chu NVARCHAR(500) NULL,
    ngay_tham_gia DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (hoat_dong_id, tai_khoan_id)
);
GO

-- 13. Cai dat thong bao
IF OBJECT_ID('dbo.cai_dat_thong_bao', 'U') IS NULL
CREATE TABLE dbo.cai_dat_thong_bao (
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    bat_cam_xuc BIT NOT NULL DEFAULT 1,
    bat_binh_luan BIT NOT NULL DEFAULT 1,
    bat_tra_loi BIT NOT NULL DEFAULT 1,
    bat_chia_se BIT NOT NULL DEFAULT 1,
    bat_theo_doi BIT NOT NULL DEFAULT 1,
    bat_thu_thach BIT NOT NULL DEFAULT 1,
    bat_han_su_dung BIT NOT NULL DEFAULT 1,
    bat_nhac_thuc_don BIT NOT NULL DEFAULT 1
);
GO

-- 14. Du lieu mau: 3 thu thach & 1 hoat dong nau cung
IF NOT EXISTS (SELECT 1 FROM dbo.thu_thach_nau_an WHERE tieu_de = N'7 ngày nấu cơm nhà')
INSERT INTO dbo.thu_thach_nau_an (tieu_de, mo_ta, so_mon_muc_tieu, huy_hieu, bieu_tuong, ngay_bat_dau, ngay_ket_thuc)
VALUES (N'7 ngày nấu cơm nhà', N'Nấu 7 bữa cơm nhà trong vòng 30 ngày và ghi vào Nhật ký bếp để nhận huy hiệu Đầu bếp gia đình.', 7,
        N'Đầu bếp gia đình', N'chef-hat', CAST(DATEADD(DAY, -1, SYSUTCDATETIME()) AS DATE), CAST(DATEADD(DAY, 30, SYSUTCDATETIME()) AS DATE));
GO
IF NOT EXISTS (SELECT 1 FROM dbo.thu_thach_nau_an WHERE tieu_de = N'Tuần lễ ăn rau xanh')
INSERT INTO dbo.thu_thach_nau_an (tieu_de, mo_ta, so_mon_muc_tieu, huy_hieu, bieu_tuong, ngay_bat_dau, ngay_ket_thuc)
VALUES (N'Tuần lễ ăn rau xanh', N'Nấu 3 món canh hoặc món rau củ lành mạnh để nhận huy hiệu Bếp xanh.', 3,
        N'Bếp xanh', N'leaf', CAST(DATEADD(DAY, -1, SYSUTCDATETIME()) AS DATE), CAST(DATEADD(DAY, 14, SYSUTCDATETIME()) AS DATE));
GO
IF NOT EXISTS (SELECT 1 FROM dbo.thu_thach_nau_an WHERE tieu_de = N'Tiết kiệm không lãng phí')
INSERT INTO dbo.thu_thach_nau_an (tieu_de, mo_ta, so_mon_muc_tieu, huy_hieu, bieu_tuong, ngay_bat_dau, ngay_ket_thuc)
VALUES (N'Tiết kiệm không lãng phí', N'Nấu 5 món tận dụng nguyên liệu sắp hết hạn trong tủ lạnh để nhận huy hiệu Bếp tiết kiệm.', 5,
        N'Bếp tiết kiệm', N'trophy', CAST(DATEADD(DAY, -1, SYSUTCDATETIME()) AS DATE), CAST(DATEADD(DAY, 21, SYSUTCDATETIME()) AS DATE));
GO
IF NOT EXISTS (SELECT 1 FROM dbo.hoat_dong_nau_cung WHERE tieu_de = N'Cuối tuần nấu canh chua cùng nhau')
INSERT INTO dbo.hoat_dong_nau_cung (tieu_de, mo_ta, ten_mon, thoi_gian_bat_dau)
VALUES (N'Cuối tuần nấu canh chua cùng nhau', N'Mọi người cùng nấu món canh chua cá và đăng ảnh thành phẩm vào album chung.', N'Canh chua cá',
        DATEADD(DAY, 3, SYSUTCDATETIME()));
GO
