IF COL_LENGTH('nguyen_lieu_tu_lanh', 'phan_loai') IS NULL
BEGIN
    ALTER TABLE nguyen_lieu_tu_lanh
        ADD phan_loai NVARCHAR(60) NOT NULL CONSTRAINT DF_nguyen_lieu_phan_loai DEFAULT N'Thực phẩm';
END;

IF COL_LENGTH('nguyen_lieu_tu_lanh', 'ngay_mua') IS NULL
BEGIN
    ALTER TABLE nguyen_lieu_tu_lanh
        ADD ngay_mua DATE NULL;
END;
GO

UPDATE nguyen_lieu_tu_lanh
SET ngay_mua = CAST(ngay_tao AS DATE)
WHERE ngay_mua IS NULL;
