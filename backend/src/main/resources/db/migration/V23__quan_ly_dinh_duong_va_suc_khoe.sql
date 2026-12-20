-- V23: Quan ly dinh duong, ho so suc khoe, lich su can nang, quet dinh duong AI va nhat ky an uong
-- Tai su dung bang dbo.so_thich_an_uong (V17) cho DietaryPreference / FoodAllergy va dong bo 2 chieu voi ho_so_suc_khoe.

-- 1. Ho so suc khoe ca nhan (HealthProfile - quan he 1:1 voi dbo.tai_khoan)
IF OBJECT_ID('dbo.ho_so_suc_khoe', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.ho_so_suc_khoe (
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tuoi INT NOT NULL,
        gioi_tinh NVARCHAR(20) NOT NULL DEFAULT N'khac',
        chieu_cao_cm DECIMAL(5,2) NOT NULL,
        can_nang_kg DECIMAL(5,2) NOT NULL,
        muc_van_dong NVARCHAR(30) NOT NULL DEFAULT N'it_van_dong',
        muc_tieu_can_nang NVARCHAR(30) NOT NULL DEFAULT N'duy_tri',
        can_nang_muc_tieu_kg DECIMAL(5,2) NULL,
        che_do_an NVARCHAR(300) NOT NULL DEFAULT N'can_bang',
        di_ung NVARCHAR(1000) NOT NULL DEFAULT N'',
        khong_thich NVARCHAR(1000) NOT NULL DEFAULT N'',
        mang_thai_hoac_benh_ly BIT NOT NULL DEFAULT 0,
        ghi_chu_suc_khoe NVARCHAR(500) NULL,
        bmi DECIMAL(5,2) NULL,
        phan_loai_bmi NVARCHAR(60) NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_hssk_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id),
        CONSTRAINT CK_hssk_tuoi CHECK (tuoi > 0 AND tuoi <= 120),
        CONSTRAINT CK_hssk_chieu_cao CHECK (chieu_cao_cm > 0 AND chieu_cao_cm <= 300),
        CONSTRAINT CK_hssk_can_nang CHECK (can_nang_kg > 0 AND can_nang_kg <= 500),
        CONSTRAINT CK_hssk_can_nang_mt CHECK (can_nang_muc_tieu_kg IS NULL OR (can_nang_muc_tieu_kg > 0 AND can_nang_muc_tieu_kg <= 500))
    );
END;
GO

-- 2. Lich su thay doi can nang (WeightHistory - quan he 1:N voi dbo.tai_khoan)
IF OBJECT_ID('dbo.lich_su_can_nang', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.lich_su_can_nang (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        ngay_ghi_nhan DATE NOT NULL,
        can_nang_kg DECIMAL(5,2) NOT NULL,
        chieu_cao_cm DECIMAL(5,2) NULL,
        bmi DECIMAL(5,2) NULL,
        ghi_chu NVARCHAR(300) NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_lscn_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id),
        CONSTRAINT CK_lscn_can_nang CHECK (can_nang_kg > 0 AND can_nang_kg <= 500),
        CONSTRAINT CK_lscn_chieu_cao CHECK (chieu_cao_cm IS NULL OR (chieu_cao_cm > 0 AND chieu_cao_cm <= 300))
    );
    CREATE INDEX IX_lscn_tai_khoan_ngay ON dbo.lich_su_can_nang(tai_khoan_id, ngay_ghi_nhan DESC, ngay_tao DESC);
END;
GO

-- 3. Du lieu dinh duong thuc pham chuan tren 100g (NutritionFood - Giai doan 2)
IF OBJECT_ID('dbo.thuc_pham_dinh_duong', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.thuc_pham_dinh_duong (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        ten_tieng_viet NVARCHAR(200) NOT NULL,
        ten_tieng_anh NVARCHAR(200) NULL,
        ten_chuan_hoa NVARCHAR(200) NOT NULL,
        nhom_thuc_pham NVARCHAR(80) NOT NULL,
        trang_thai_che_bien NVARCHAR(20) NOT NULL DEFAULT N'song',
        don_vi_mac_dinh NVARCHAR(30) NOT NULL DEFAULT N'g',
        khoi_luong_khau_phan_g DECIMAL(8,2) NOT NULL DEFAULT 100,
        calo_100g DECIMAL(8,2) NOT NULL,
        protein_100g DECIMAL(8,2) NOT NULL,
        carb_100g DECIMAL(8,2) NOT NULL,
        chat_beo_100g DECIMAL(8,2) NOT NULL,
        chat_xo_100g DECIMAL(8,2) NOT NULL DEFAULT 0,
        duong_100g DECIMAL(8,2) NOT NULL DEFAULT 0,
        natri_mg_100g DECIMAL(9,2) NOT NULL DEFAULT 0,
        nguon_du_lieu NVARCHAR(120) NOT NULL DEFAULT N'USDA FoodData Central',
        ma_nguon_ngoai NVARCHAR(80) NULL,
        anh_url NVARCHAR(500) NULL,
        tu_khoa_tim_kiem NVARCHAR(500) NOT NULL DEFAULT N'',
        ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
    );
    CREATE INDEX IX_tpdd_ten_chuan_hoa ON dbo.thuc_pham_dinh_duong(ten_chuan_hoa, trang_thai_che_bien);
    CREATE INDEX IX_tpdd_nhom ON dbo.thuc_pham_dinh_duong(nhom_thuc_pham);
END;
GO

-- 4. Lich su quet dinh duong AI (NutritionScanHistory - Giai doan 2)
IF OBJECT_ID('dbo.lich_su_quet_dinh_duong', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.lich_su_quet_dinh_duong (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        loai_quet NVARCHAR(20) NOT NULL DEFAULT N'mon_an',
        ten_mon_nhan_dien NVARCHAR(200) NOT NULL,
        anh_url NVARCHAR(500) NULL,
        khoi_luong_uoc_tinh_g DECIMAL(8,2) NULL,
        he_so_khau_phan DECIMAL(5,2) NOT NULL DEFAULT 1.00,
        tong_calo DECIMAL(8,2) NULL,
        tong_protein DECIMAL(8,2) NULL,
        tong_carb DECIMAL(8,2) NULL,
        tong_chat_beo DECIMAL(8,2) NULL,
        tong_chat_xo DECIMAL(8,2) NULL,
        tong_duong DECIMAL(8,2) NULL,
        tong_natri_mg DECIMAL(9,2) NULL,
        da_xac_nhan BIT NOT NULL DEFAULT 0,
        model_ai NVARCHAR(80) NULL,
        ghi_chu_ai NVARCHAR(500) NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_lsqdd_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id)
    );
    CREATE INDEX IX_lsqdd_tai_khoan_ngay ON dbo.lich_su_quet_dinh_duong(tai_khoan_id, ngay_tao DESC);
END;
GO

-- 5. Chi tiet thanh phan trong mot lan quet dinh duong AI (NutritionScanDetail - Giai doan 2)
IF OBJECT_ID('dbo.chi_tiet_quet_dinh_duong', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.chi_tiet_quet_dinh_duong (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        lich_su_quet_id UNIQUEIDENTIFIER NOT NULL,
        thuc_pham_id UNIQUEIDENTIFIER NULL,
        ten_nguyen_lieu NVARCHAR(200) NOT NULL,
        nhom_thuc_pham NVARCHAR(80) NULL,
        trang_thai_che_bien NVARCHAR(20) NOT NULL DEFAULT N'chin',
        khoi_luong_g DECIMAL(8,2) NOT NULL DEFAULT 100,
        co_du_lieu_dinh_duong BIT NOT NULL DEFAULT 0,
        calo DECIMAL(8,2) NULL,
        protein DECIMAL(8,2) NULL,
        carb DECIMAL(8,2) NULL,
        chat_beo DECIMAL(8,2) NULL,
        chat_xo DECIMAL(8,2) NULL,
        duong DECIMAL(8,2) NULL,
        natri_mg DECIMAL(9,2) NULL,
        CONSTRAINT FK_ctqdd_lich_su FOREIGN KEY (lich_su_quet_id) REFERENCES dbo.lich_su_quet_dinh_duong(id) ON DELETE CASCADE,
        CONSTRAINT FK_ctqdd_thuc_pham FOREIGN KEY (thuc_pham_id) REFERENCES dbo.thuc_pham_dinh_duong(id)
    );
    CREATE INDEX IX_ctqdd_lich_su ON dbo.chi_tiet_quet_dinh_duong(lich_su_quet_id);
END;
GO

-- 6. Muc tieu dinh duong hang ngay (NutritionGoal - Giai doan 3 & 4)
IF OBJECT_ID('dbo.muc_tieu_dinh_duong', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.muc_tieu_dinh_duong (
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        calo_ngay INT NOT NULL DEFAULT 2000,
        protein_g DECIMAL(6,1) NOT NULL DEFAULT 75.0,
        carb_g DECIMAL(6,1) NOT NULL DEFAULT 250.0,
        chat_beo_g DECIMAL(6,1) NOT NULL DEFAULT 65.0,
        chat_xo_g DECIMAL(6,1) NOT NULL DEFAULT 25.0,
        duong_toi_da_g DECIMAL(6,1) NOT NULL DEFAULT 50.0,
        natri_toi_da_mg INT NOT NULL DEFAULT 2000,
        tu_dong_tinh BIT NOT NULL DEFAULT 1,
        ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_mtdd_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id)
    );
END;
GO

-- 7. Nhat ky an uong theo ngay va bua (FoodDiary - Giai doan 3)
IF OBJECT_ID('dbo.nhat_ky_an_uong', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.nhat_ky_an_uong (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        ngay_an DATE NOT NULL,
        bua_an NVARCHAR(20) NOT NULL,
        ten_mon NVARCHAR(200) NOT NULL,
        nguon NVARCHAR(30) NOT NULL DEFAULT N'manual',
        cong_thuc_id UNIQUEIDENTIFIER NULL,
        lich_su_quet_id UNIQUEIDENTIFIER NULL,
        anh_url NVARCHAR(500) NULL,
        he_so_khau_phan DECIMAL(5,2) NOT NULL DEFAULT 1.00,
        khoi_luong_g DECIMAL(8,2) NULL,
        calo DECIMAL(8,2) NOT NULL DEFAULT 0,
        protein DECIMAL(8,2) NOT NULL DEFAULT 0,
        carb DECIMAL(8,2) NOT NULL DEFAULT 0,
        chat_beo DECIMAL(8,2) NOT NULL DEFAULT 0,
        chat_xo DECIMAL(8,2) NOT NULL DEFAULT 0,
        duong DECIMAL(8,2) NOT NULL DEFAULT 0,
        natri_mg DECIMAL(9,2) NOT NULL DEFAULT 0,
        ghi_chu NVARCHAR(400) NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_nkau_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id),
        CONSTRAINT FK_nkau_cong_thuc FOREIGN KEY (cong_thuc_id) REFERENCES dbo.cong_thuc(id),
        CONSTRAINT FK_nkau_quet FOREIGN KEY (lich_su_quet_id) REFERENCES dbo.lich_su_quet_dinh_duong(id)
    );
    CREATE INDEX IX_nkau_tai_khoan_ngay ON dbo.nhat_ky_an_uong(tai_khoan_id, ngay_an DESC, bua_an);
END;
GO

-- 8. Chi tiet tung thanh phan trong mot ban ghi nhat ky an uong (FoodDiaryDetail - Giai doan 3)
IF OBJECT_ID('dbo.chi_tiet_nhat_ky_an_uong', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.chi_tiet_nhat_ky_an_uong (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
        nhat_ky_id UNIQUEIDENTIFIER NOT NULL,
        thuc_pham_id UNIQUEIDENTIFIER NULL,
        ten_nguyen_lieu NVARCHAR(200) NOT NULL,
        khoi_luong_g DECIMAL(8,2) NOT NULL,
        calo DECIMAL(8,2) NOT NULL DEFAULT 0,
        protein DECIMAL(8,2) NOT NULL DEFAULT 0,
        carb DECIMAL(8,2) NOT NULL DEFAULT 0,
        chat_beo DECIMAL(8,2) NOT NULL DEFAULT 0,
        chat_xo DECIMAL(8,2) NOT NULL DEFAULT 0,
        duong DECIMAL(8,2) NOT NULL DEFAULT 0,
        natri_mg DECIMAL(9,2) NOT NULL DEFAULT 0,
        CONSTRAINT FK_ctnkau_nhat_ky FOREIGN KEY (nhat_ky_id) REFERENCES dbo.nhat_ky_an_uong(id) ON DELETE CASCADE,
        CONSTRAINT FK_ctnkau_thuc_pham FOREIGN KEY (thuc_pham_id) REFERENCES dbo.thuc_pham_dinh_duong(id)
    );
    CREATE INDEX IX_ctnkau_nhat_ky ON dbo.chi_tiet_nhat_ky_an_uong(nhat_ky_id);
END;
GO
