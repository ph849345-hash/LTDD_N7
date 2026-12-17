-- V22: Bo sung gia_thuc_te cho bang danh_sach_di_cho

IF COL_LENGTH('dbo.danh_sach_di_cho', 'gia_thuc_te') IS NULL
BEGIN
    ALTER TABLE dbo.danh_sach_di_cho ADD gia_thuc_te INT NULL;
END;
GO
