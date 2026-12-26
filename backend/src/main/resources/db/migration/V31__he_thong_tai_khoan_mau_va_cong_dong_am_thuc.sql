-- V31: He thong tai khoan mau cong dong am thuc (5 Dau bep chuyen mon + 5 Thanh vien yeu nau an),
-- an tai khoan QA/kiem thu ky thuat (khong xoa du lieu), bo sung vai tro/chuyen mon/co isDemo.

-- 1. Bo sung metadata vai tro, chuyen mon va co nhan dien tai khoan mau cho tai_khoan
IF COL_LENGTH('dbo.tai_khoan', 'vai_tro_cong_dong') IS NULL
    ALTER TABLE dbo.tai_khoan ADD vai_tro_cong_dong VARCHAR(30) NOT NULL CONSTRAINT DF_tk_vai_tro_cd DEFAULT 'MEMBER';
GO
IF COL_LENGTH('dbo.tai_khoan', 'chuyen_mon') IS NULL
    ALTER TABLE dbo.tai_khoan ADD chuyen_mon NVARCHAR(120) NULL;
GO
IF COL_LENGTH('dbo.tai_khoan', 'huy_hieu') IS NULL
    ALTER TABLE dbo.tai_khoan ADD huy_hieu NVARCHAR(80) NULL;
GO
IF COL_LENGTH('dbo.tai_khoan', 'nhom_chuyen_mon') IS NULL
    ALTER TABLE dbo.tai_khoan ADD nhom_chuyen_mon VARCHAR(40) NULL;
GO
IF COL_LENGTH('dbo.tai_khoan', 'la_tai_khoan_mau') IS NULL
    ALTER TABLE dbo.tai_khoan ADD la_tai_khoan_mau BIT NOT NULL CONSTRAINT DF_tk_la_tai_khoan_mau DEFAULT 0;
GO

-- 2. Bo sung co noi dung mau va cong thuc lien ket cho bai_viet_cong_dong
IF COL_LENGTH('dbo.bai_viet_cong_dong', 'la_noi_dung_mau') IS NULL
    ALTER TABLE dbo.bai_viet_cong_dong ADD la_noi_dung_mau BIT NOT NULL CONSTRAINT DF_bv_la_noi_dung_mau DEFAULT 0;
GO
IF COL_LENGTH('dbo.bai_viet_cong_dong', 'cong_thuc_lien_ket_id') IS NULL
    ALTER TABLE dbo.bai_viet_cong_dong ADD cong_thuc_lien_ket_id UNIQUEIDENTIFIER NULL;
GO

-- 3. An toan khoa & goi y cac tai khoan QA/kiem thu ky thuat cu khoi danh sach Kham pha moi nguoi
-- (Giu nguyen toan ven du lieu DB va bao toan 100% tai khoan nguoi dung that)
UPDATE dbo.tai_khoan
SET cho_phep_goi_y = 0,
    trang_thai_hoat_dong = 0
WHERE la_tai_khoan_mau = 0
  AND (
       ho_ten LIKE N'QA %'
    OR ho_ten = N'Audit'
    OR ho_ten = N'Learning QA'
    OR ho_ten LIKE N'Quiz Check %'
    OR ho_ten LIKE N'Final E2E %'
    OR ho_ten LIKE N'BMI Diag %'
    OR ho_ten LIKE N'E2E Tester %'
  );
GO
