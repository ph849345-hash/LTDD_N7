-- V8: Bo sung bang luu_bai_viet de luu tru danh sach bai viet cong dong da danh dau cua nguoi dung

IF OBJECT_ID('luu_bai_viet', 'U') IS NULL
BEGIN
    CREATE TABLE luu_bai_viet (
        bai_viet_id UNIQUEIDENTIFIER NOT NULL,
        tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
        ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_luu_bai_viet PRIMARY KEY (bai_viet_id, tai_khoan_id),
        CONSTRAINT FK_lbv_bai_viet FOREIGN KEY (bai_viet_id) REFERENCES bai_viet_cong_dong(id) ON DELETE CASCADE,
        CONSTRAINT FK_lbv_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES tai_khoan(id)
    );
    CREATE INDEX IX_lbv_tai_khoan ON luu_bai_viet(tai_khoan_id, ngay_tao DESC);
END;
GO
