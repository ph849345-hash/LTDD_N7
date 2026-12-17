-- V16: Chuan hoa do kho 'Rat de' -> 'De' va cap nhat anh dung cho cac mon pho bien
UPDATE dbo.cong_thuc
SET do_kho = N'Dễ'
WHERE do_kho = N'Rất dễ';
GO

UPDATE dbo.cong_thuc
SET anh_url = N'assets/images/recipes/banh_mi.jpg'
WHERE ten_mon LIKE N'Bánh mì%';
GO
