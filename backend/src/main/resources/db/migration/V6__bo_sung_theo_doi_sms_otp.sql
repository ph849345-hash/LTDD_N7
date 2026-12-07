-- V6: Bo sung thong tin theo doi nha cung cap SMS cho bang ma_xac_thuc_otp

IF COL_LENGTH('ma_xac_thuc_otp', 'nha_cung_cap') IS NULL
BEGIN
    ALTER TABLE ma_xac_thuc_otp ADD nha_cung_cap VARCHAR(40) NULL;
END;
GO

IF COL_LENGTH('ma_xac_thuc_otp', 'ma_tham_chieu_sms') IS NULL
BEGIN
    ALTER TABLE ma_xac_thuc_otp ADD ma_tham_chieu_sms VARCHAR(120) NULL;
END;
GO

IF COL_LENGTH('ma_xac_thuc_otp', 'trang_thai_gui') IS NULL
BEGIN
    ALTER TABLE ma_xac_thuc_otp ADD trang_thai_gui VARCHAR(30) NULL;
END;
GO
