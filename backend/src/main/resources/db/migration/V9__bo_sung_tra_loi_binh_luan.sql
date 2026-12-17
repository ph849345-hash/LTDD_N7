-- V9: Bo sung cot binh_luan_cha_id va tra_loi_tac_gia de ho tro tra loi (reply) binh luan

IF COL_LENGTH('binh_luan_bai_viet', 'binh_luan_cha_id') IS NULL
BEGIN
    ALTER TABLE binh_luan_bai_viet ADD binh_luan_cha_id UNIQUEIDENTIFIER NULL;
END;
GO

IF COL_LENGTH('binh_luan_bai_viet', 'tra_loi_tac_gia') IS NULL
BEGIN
    ALTER TABLE binh_luan_bai_viet ADD tra_loi_tac_gia NVARCHAR(120) NULL;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_bl_binh_luan_cha' AND object_id = OBJECT_ID('binh_luan_bai_viet'))
BEGIN
    CREATE INDEX IX_bl_binh_luan_cha ON binh_luan_bai_viet(binh_luan_cha_id, ngay_tao ASC);
END;
GO
