-- V7: Bo sung tac gia va quyen rieng tu cho cong thuc de ho tro "Cong thuc da dang" tren trang ca nhan.
-- Bao toan 100% cong thuc he thong hien co (tai_khoan_id = NULL duoc xem la cong thuc he thong SmartCook).

IF COL_LENGTH('cong_thuc', 'tai_khoan_id') IS NULL
BEGIN
    ALTER TABLE cong_thuc ADD tai_khoan_id UNIQUEIDENTIFIER NULL;
    ALTER TABLE cong_thuc ADD CONSTRAINT FK_cong_thuc_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id);
END;
GO

IF COL_LENGTH('cong_thuc', 'quyen_rieng_tu') IS NULL
BEGIN
    ALTER TABLE cong_thuc ADD quyen_rieng_tu VARCHAR(30) NOT NULL CONSTRAINT DF_cong_thuc_quyen_rieng_tu DEFAULT 'public';
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cong_thuc_tai_khoan_ngay_tao' AND object_id = OBJECT_ID('cong_thuc'))
BEGIN
    CREATE INDEX IX_cong_thuc_tai_khoan_ngay_tao ON cong_thuc(tai_khoan_id, quyen_rieng_tu, ngay_tao DESC);
END;
GO
