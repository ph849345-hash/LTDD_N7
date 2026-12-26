-- Bổ sung cột lưu liên kết hình ảnh cho bình luận bài viết cộng đồng
IF COL_LENGTH('dbo.binh_luan_bai_viet', 'anh_url') IS NULL
BEGIN
    ALTER TABLE dbo.binh_luan_bai_viet ADD anh_url NVARCHAR(1000) NULL;
END
GO
