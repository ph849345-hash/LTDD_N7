-- V13: Bo sung anh tuy chon (anh_url) cho nguyen lieu tu lanh
IF COL_LENGTH('dbo.nguyen_lieu_tu_lanh', 'anh_url') IS NULL
BEGIN
    ALTER TABLE dbo.nguyen_lieu_tu_lanh
        ADD anh_url NVARCHAR(500) NULL;
END;
