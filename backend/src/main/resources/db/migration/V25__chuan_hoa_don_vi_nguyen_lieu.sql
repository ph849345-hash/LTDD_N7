-- Chuẩn hóa đơn vị nguyên liệu trong thư viện công thức theo thói quen bếp Việt:
--  * Gừng / Nghệ chuyển từ "1 nhánh" / "1 lát" sang số lát thực tế (3–5 lát) hoặc nửa củ
--  * Nước mắm, nước tương, dầu ăn, mật ong, sốt chuẩn hóa từ "muỗng" chung sang "muỗng canh" / "muỗng cà phê"
--  * Hạt nêm, tiêu gia vị nhỏ chuẩn hóa sang "muỗng cà phê"
--  * Hành lá "nhánh" chuyển sang "cây"

-- 1. Gừng & Nghệ
UPDATE dbo.nguyen_lieu_cong_thuc
SET ten_nguyen_lieu = N'Gừng thái lát',
    so_luong = 4,
    don_vi = N'lát'
WHERE ten_nguyen_lieu = N'Gừng lát' AND don_vi = N'nhánh';

UPDATE n
SET n.so_luong = CASE
        WHEN c.ten_mon LIKE N'Cá lóc hấp%' THEN 5
        WHEN c.ten_mon LIKE N'Cháo%' THEN 3
        ELSE 4
    END,
    n.don_vi = N'lát'
FROM dbo.nguyen_lieu_cong_thuc n
JOIN dbo.cong_thuc c ON c.id = n.cong_thuc_id
WHERE n.ten_nguyen_lieu = N'Gừng tươi'
  AND n.don_vi = N'nhánh';

UPDATE n
SET n.so_luong = 3,
    n.don_vi = N'lát'
FROM dbo.nguyen_lieu_cong_thuc n
JOIN dbo.cong_thuc c ON c.id = n.cong_thuc_id
WHERE n.ten_nguyen_lieu = N'Gừng'
  AND n.don_vi = N'lát'
  AND n.so_luong <= 1;

UPDATE n
SET n.so_luong = 4,
    n.don_vi = N'lát'
FROM dbo.nguyen_lieu_cong_thuc n
JOIN dbo.cong_thuc c ON c.id = n.cong_thuc_id
WHERE n.ten_nguyen_lieu = N'Nghệ'
  AND n.don_vi = N'lát'
  AND n.so_luong <= 1;

-- 2. Hành lá dùng "cây" thay cho "nhánh"
UPDATE dbo.nguyen_lieu_cong_thuc
SET don_vi = N'cây'
WHERE ten_nguyen_lieu = N'Hành lá' AND don_vi = N'nhánh';

-- 3. Gia vị dạng bột / ít dùng "muỗng cà phê"
UPDATE dbo.nguyen_lieu_cong_thuc
SET don_vi = N'muỗng cà phê'
WHERE don_vi = N'muỗng'
  AND ten_nguyen_lieu IN (N'Hạt nêm', N'Hạt nêm chay', N'Hạt nêm & tiêu xay', N'Muối', N'Tiêu', N'Bột ngọt');

-- Nước mắm ướp trứng chiên dùng 1 muỗng cà phê cho vừa vị
UPDATE n
SET n.don_vi = N'muỗng cà phê'
FROM dbo.nguyen_lieu_cong_thuc n
JOIN dbo.cong_thuc c ON c.id = n.cong_thuc_id
WHERE c.ten_mon = N'Trứng chiên hành lá'
  AND n.ten_nguyen_lieu = N'Nước mắm'
  AND n.don_vi = N'muỗng';

-- 4. Các loại nước chấm, dầu, mật ong, đường còn lại từ "muỗng" -> "muỗng canh"
UPDATE dbo.nguyen_lieu_cong_thuc
SET don_vi = N'muỗng canh'
WHERE don_vi = N'muỗng';
GO
