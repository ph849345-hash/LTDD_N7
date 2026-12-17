-- V11: Bo sung cot loai_cam_xuc cho bang luot_thich_bai_viet de ho tro bieu tuong cam xuc kieu Facebook

IF COL_LENGTH('luot_thich_bai_viet', 'loai_cam_xuc') IS NULL
BEGIN
    ALTER TABLE luot_thich_bai_viet
        ADD loai_cam_xuc VARCHAR(20) NOT NULL CONSTRAINT DF_lt_loai_cam_xuc DEFAULT 'love';
END;
GO
