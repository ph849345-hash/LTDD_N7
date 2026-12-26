-- V34: Bo sung ngay bat dau tuan cho ke_hoach_bua_an de ho tro lich da tuan thuc te
IF COL_LENGTH('dbo.ke_hoach_bua_an', 'ngay_bat_dau') IS NULL
BEGIN
    ALTER TABLE dbo.ke_hoach_bua_an ADD ngay_bat_dau DATE NULL;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_khba_tuan' AND object_id = OBJECT_ID('dbo.ke_hoach_bua_an'))
BEGIN
    CREATE INDEX IX_khba_tuan ON dbo.ke_hoach_bua_an(tai_khoan_id, ngay_bat_dau);
END;
GO
