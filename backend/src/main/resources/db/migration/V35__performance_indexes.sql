-- V35: Bo sung chi muc (indexes) toi uu truy van SQL Server cho tat ca bang nong.
-- Moi chi muc duoc kiem tra ton tai truoc khi tao de dam bao idempotent.

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_phien_tai_khoan_active' AND object_id = OBJECT_ID('dbo.phien_dang_nhap'))
    CREATE INDEX IX_phien_tai_khoan_active ON dbo.phien_dang_nhap(tai_khoan_id, da_thu_hoi, het_han_luc);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cong_thuc_privacy_created' AND object_id = OBJECT_ID('dbo.cong_thuc'))
    CREATE INDEX IX_cong_thuc_privacy_created ON dbo.cong_thuc(quyen_rieng_tu, ngay_tao DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cong_thuc_danh_muc' AND object_id = OBJECT_ID('dbo.cong_thuc'))
    CREATE INDEX IX_cong_thuc_danh_muc ON dbo.cong_thuc(danh_muc);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cong_thuc_img_status' AND object_id = OBJECT_ID('dbo.cong_thuc'))
    CREATE INDEX IX_cong_thuc_img_status ON dbo.cong_thuc(trang_thai_anh, anh_url);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_yt_cong_thuc' AND object_id = OBJECT_ID('dbo.yeu_thich_cong_thuc'))
    CREATE INDEX IX_yt_cong_thuc ON dbo.yeu_thich_cong_thuc(cong_thuc_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_bv_cursor_feed' AND object_id = OBJECT_ID('dbo.bai_viet_cong_dong'))
    CREATE INDEX IX_bv_cursor_feed ON dbo.bai_viet_cong_dong(quyen_rieng_tu, ngay_tao DESC, id DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_bv_type_created' AND object_id = OBJECT_ID('dbo.bai_viet_cong_dong'))
    CREATE INDEX IX_bv_type_created ON dbo.bai_viet_cong_dong(loai_bai, quyen_rieng_tu, ngay_tao DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_bl_tai_khoan' AND object_id = OBJECT_ID('dbo.binh_luan_bai_viet'))
    CREATE INDEX IX_bl_tai_khoan ON dbo.binh_luan_bai_viet(tai_khoan_id, ngay_tao DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_lt_tai_khoan' AND object_id = OBJECT_ID('dbo.luot_thich_bai_viet'))
    CREATE INDEX IX_lt_tai_khoan ON dbo.luot_thich_bai_viet(tai_khoan_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_lbv_bai_viet' AND object_id = OBJECT_ID('dbo.luu_bai_viet'))
    CREATE INDEX IX_lbv_bai_viet ON dbo.luu_bai_viet(bai_viet_id, tai_khoan_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_dc_tai_khoan_mua' AND object_id = OBJECT_ID('dbo.danh_sach_di_cho'))
    CREATE INDEX IX_dc_tai_khoan_mua ON dbo.danh_sach_di_cho(tai_khoan_id, da_mua, ngay_tao DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tb_tai_khoan_doc' AND object_id = OBJECT_ID('dbo.thong_bao'))
    CREATE INDEX IX_tb_tai_khoan_doc ON dbo.thong_bao(tai_khoan_id, da_doc, ngay_tao DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cnd_bi_chan' AND object_id = OBJECT_ID('dbo.chan_nguoi_dung'))
    CREATE INDEX IX_cnd_bi_chan ON dbo.chan_nguoi_dung(bi_chan_id, tai_khoan_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_abv_bai_viet' AND object_id = OBJECT_ID('dbo.an_bai_viet'))
    CREATE INDEX IX_abv_bai_viet ON dbo.an_bai_viet(bai_viet_id, tai_khoan_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_bcbv_tai_khoan' AND object_id = OBJECT_ID('dbo.binh_chon_bai_viet'))
    CREATE INDEX IX_bcbv_tai_khoan ON dbo.binh_chon_bai_viet(tai_khoan_id, bai_viet_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cxbl_tai_khoan' AND object_id = OBJECT_ID('dbo.cam_xuc_binh_luan'))
    CREATE INDEX IX_cxbl_tai_khoan ON dbo.cam_xuc_binh_luan(tai_khoan_id, binh_luan_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_hhnd_tai_khoan' AND object_id = OBJECT_ID('dbo.huy_hieu_nguoi_dung'))
    CREATE INDEX IX_hhnd_tai_khoan ON dbo.huy_hieu_nguoi_dung(tai_khoan_id, ngay_nhan DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_nkb_tai_khoan_ngay' AND object_id = OBJECT_ID('dbo.nhat_ky_bep'))
    CREATE INDEX IX_nkb_tai_khoan_ngay ON dbo.nhat_ky_bep(tai_khoan_id, ngay_nau DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ttbh_tai_khoan' AND object_id = OBJECT_ID('dbo.tien_trinh_bai_hoc'))
    CREATE INDEX IX_ttbh_tai_khoan ON dbo.tien_trinh_bai_hoc(tai_khoan_id, trang_thai);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ctkh_cong_thuc' AND object_id = OBJECT_ID('dbo.chi_tiet_ke_hoach_bua_an'))
    CREATE INDEX IX_ctkh_cong_thuc ON dbo.chi_tiet_ke_hoach_bua_an(cong_thuc_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_nkau_tai_khoan_ngay' AND object_id = OBJECT_ID('dbo.nhat_ky_an_uong'))
    CREATE INDEX IX_nkau_tai_khoan_ngay ON dbo.nhat_ky_an_uong(tai_khoan_id, ngay_an DESC);
GO
