-- V15: Bo sung cac mon an pho bien tai Viet Nam (da dang Banh mi, Com tam, Bun cha, Lau Thai...)

UPDATE dbo.cong_thuc
SET anh_url = N'assets/images/recipes/banh_mi.jpg'
WHERE ten_mon = N'Bánh mì thịt nướng rau củ';
GO

-- 1. Bánh mì chảo pate trứng ốp la
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Bánh mì chảo pate trứng ốp la')
BEGIN
    DECLARE @id1 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id1, N'Bánh mì chảo pate trứng ốp la', N'Bữa sáng', 15, 5, N'Dễ', 42000, 2, N'Chảo nóng thơm lừng với pate béo ngậy, trứng ốp la lòng đào, xúc xích và sốt cà chua đậm đà ăn kèm bánh mì giòn.', N'assets/images/recipes/banh_mi.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id1, N'Bánh mì', 2, N'ổ'),
    (NEWID(), @id1, N'Trứng gà', 2, N'quả'),
    (NEWID(), @id1, N'Pate gan', 100, N'g'),
    (NEWID(), @id1, N'Xúc xích', 2, N'cây'),
    (NEWID(), @id1, N'Cà chua', 2, N'quả'),
    (NEWID(), @id1, N'Hành tây', 0.5, N'củ');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id1, 1, N'Làm sốt cà chua', N'Băm nhỏ cà chua, xào mềm với hành tây, chút tương cà, đường và nước tương tạo sốt sệt.', 5),
    (NEWID(), @id1, 2, N'Áp chảo topping', N'Làm nóng chảo với chút bơ, cho pate và xúc xích cắt lát vào chiên thơm, đập trứng gà ốp la lòng đào.', 7),
    (NEWID(), @id1, 3, N'Rưới sốt và thưởng thức', N'Rưới sốt cà chua quanh chảo, rắc hành ngò tiêu xay và chấm cùng bánh mì nóng giòn.', 3);
END;
GO

-- 2. Bánh mì xíu mại chén Đà Lạt
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Bánh mì xíu mại chén Đà Lạt')
BEGIN
    DECLARE @id2 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id2, N'Bánh mì xíu mại chén Đà Lạt', N'Bữa sáng', 35, 15, N'Trung bình', 58000, 2, N'Xíu mại thịt băm mềm ngọt hầm trong nước dùng xương thanh nhẹ điểm dầu điều đỏ đẹp, chấm bánh mì giòn rụm.', N'assets/images/recipes/banh_mi.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id2, N'Bánh mì', 2, N'ổ'),
    (NEWID(), @id2, N'Thịt heo xay', 250, N'g'),
    (NEWID(), @id2, N'Củ sắn', 80, N'g'),
    (NEWID(), @id2, N'Hành tím', 2, N'củ'),
    (NEWID(), @id2, N'Hành lá', 2, N'nhánh');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id2, 1, N'Trộn nhân xíu mại', N'Băm nhỏ củ sắn vắt ráo, trộn cùng thịt heo xay, hành tím băm, nước mắm, tiêu và vo thành viên tròn vừa ăn.', 12),
    (NEWID(), @id2, 2, N'Nấu nước dùng', N'Đun sôi 600ml nước dùng, cho chút dầu điều phi thơm rồi thả viên xíu mại vào hầm lửa nhỏ 18 phút.', 18),
    (NEWID(), @id2, 3, N'Dọn chén nóng', N'Múc xíu mại ra chén nhỏ, thêm hành lá và chút sa tế, chấm cùng bánh mì nướng giòn.', 5);
END;
GO

-- 3. Bánh mì bơ tỏi phô mai nướng giòn
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Bánh mì bơ tỏi phô mai nướng giòn')
BEGIN
    DECLARE @id3 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id3, N'Bánh mì bơ tỏi phô mai nướng giòn', N'Bữa sáng', 15, 5, N'Dễ', 36000, 2, N'Bánh mì cắt lát phết sốt bơ tỏi thơm lừng phủ lớp phô mai kéo sợi béo ngậy, nướng bằng nồi chiên không dầu siêu nhanh.', N'assets/images/recipes/banh_mi.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id3, N'Bánh mì', 2, N'ổ'),
    (NEWID(), @id3, N'Bơ lạt', 40, N'g'),
    (NEWID(), @id3, N'Tỏi băm', 3, N'tép'),
    (NEWID(), @id3, N'Phô mai sợi', 60, N'g'),
    (NEWID(), @id3, N'Mật ong', 1, N'muỗng');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id3, 1, N'Trộn sốt bơ tỏi', N'Đun chảy bơ lạt, trộn đều cùng tỏi băm nhuyễn, mật ong và chút lá ngò băm nhỏ.', 4),
    (NEWID(), @id3, 2, N'Phết sốt và thêm phô mai', N'Cắt bánh mì thành khoanh xéo, phết đều sốt bơ tỏi lên hai mặt và rắc phô mai sợi lên trên.', 4),
    (NEWID(), @id3, 3, N'Nướng giòn', N'Nướng nồi chiên không dầu 175°C trong 6-7 phút đến khi bánh vàng giòn và phô mai tan chảy.', 7);
END;
GO

-- 4. Bánh mì gà xé sốt bơ trứng
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Bánh mì gà xé sốt bơ trứng')
BEGIN
    DECLARE @id4 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id4, N'Bánh mì gà xé sốt bơ trứng', N'Bữa sáng', 20, 8, N'Dễ', 48000, 2, N'Thịt gà xé sợi mềm ngọt kết hợp sốt bơ trứng béo mịn, đồ chua giòn và rau răm thơm đúng chuẩn tiệm bánh mì nổi tiếng.', N'assets/images/recipes/banh_mi.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id4, N'Bánh mì', 2, N'ổ'),
    (NEWID(), @id4, N'Ức gà', 200, N'g'),
    (NEWID(), @id4, N'Trứng gà', 1, N'quả'),
    (NEWID(), @id4, N'Dưa leo', 1, N'quả'),
    (NEWID(), @id4, N'Rau thơm', 30, N'g');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id4, 1, N'Luộc và xé gà', N'Luộc chín ức gà với gừng muối, để nguội rồi xé sợi, trộn nhẹ với muối tiêu chanh.', 12),
    (NEWID(), @id4, 2, N'Kẹp bánh mì', N'Rạch dọc ổ bánh mì giòn, phết sốt bơ trứng, xếp gà xé, dưa leo, rau thơm và rưới chút nước tương ớt.', 8);
END;
GO

-- 5. Cơm tấm sườn nướng bì chả
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Cơm tấm sườn nướng bì chả')
BEGIN
    DECLARE @id5 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id5, N'Cơm tấm sườn nướng bì chả', N'Bữa trưa', 40, 15, N'Trung bình', 85000, 2, N'Sườn cốt lết ướp mật ong sữa đặc nướng mềm thơm, ăn cùng cơm tấm tơi, mỡ hành và nước mắm kẹo chua ngọt.', N'assets/images/recipes/com_tam.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id5, N'Sườn cốt lết', 350, N'g'),
    (NEWID(), @id5, N'Gạo tấm', 250, N'g'),
    (NEWID(), @id5, N'Mật ong', 2, N'muỗng'),
    (NEWID(), @id5, N'Nước mắm', 3, N'muỗng'),
    (NEWID(), @id5, N'Hành lá', 3, N'nhánh'),
    (NEWID(), @id5, N'Cà chua', 1, N'quả');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id5, 1, N'Ướp sườn cốt lết', N'Dần mềm sườn, ướp với tỏi hành băm, nước mắm, mật ong và chút dầu ăn tối thiểu 20 phút.', 15),
    (NEWID(), @id5, 2, N'Nướng sườn và nấu cơm tấm', N'Nấu chín cơm tấm; nướng sườn trên than hoặc nồi chiên không dầu 180°C mỗi mặt 10 phút, phết thêm nước ướp.', 20),
    (NEWID(), @id5, 3, N'Làm mỡ hành và dọn đĩa', N'Trụng dầu nóng vào hành lá cắt nhỏ, bày sườn lên cơm kèm cà chua dưa leo và chén nước mắm kẹo.', 5);
END;
GO

-- 6. Bún chả Hà Nội nước mắm chua ngọt
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Bún chả Hà Nội nước mắm chua ngọt')
BEGIN
    DECLARE @id6 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id6, N'Bún chả Hà Nội nước mắm chua ngọt', N'Bữa trưa', 35, 15, N'Trung bình', 78000, 2, N'Chả viên và ba chỉ nướng xém cạnh thơm mùi nước hàng, thả vào bát nước mắm đu đủ cà rốt chua ngọt ăn kèm bún tươi.', N'assets/images/recipes/bun_cha.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id6, N'Thịt ba chỉ', 250, N'g'),
    (NEWID(), @id6, N'Thịt heo xay', 150, N'g'),
    (NEWID(), @id6, N'Bún tươi', 300, N'g'),
    (NEWID(), @id6, N'Cà rốt', 1, N'củ'),
    (NEWID(), @id6, N'Rau thơm', 80, N'g');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id6, 1, N'Ướp thịt và nặn chả', N'Ướp ba chỉ thái lát và thịt xay với hành tỏi băm, nước mắm, mật ong, tiêu; nặn thịt xay thành miếng dẹt.', 15),
    (NEWID(), @id6, 2, N'Nướng chả', N'Nướng thịt và chả viên ở 190°C khoảng 15 phút đến khi vàng thơm, hơi xém cạnh.', 15),
    (NEWID(), @id6, 3, N'Pha nước chấm ấm', N'Đun ấm hỗn hợp nước mắm, đường, giấm, nước lọc; thả dưa góp cà rốt và chả nướng vào ăn cùng bún và rau sống.', 5);
END;
GO

-- 7. Gỏi cuốn tôm thịt chấm tương đậu
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Gỏi cuốn tôm thịt chấm tương đậu')
BEGIN
    DECLARE @id7 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id7, N'Gỏi cuốn tôm thịt chấm tương đậu', N'Bữa trưa', 25, 15, N'Dễ', 65000, 2, N'Món cuốn thanh mát ít dầu mỡ với tôm luộc đỏ au, thịt ba chỉ mềm, bún tươi và rau sống chấm sốt tương đậu phộng.', N'assets/images/recipes/goi_cuon.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id7, N'Tôm tươi', 200, N'g'),
    (NEWID(), @id7, N'Thịt heo', 150, N'g'),
    (NEWID(), @id7, N'Bún tươi', 150, N'g'),
    (NEWID(), @id7, N'Bánh tráng', 1, N'gói'),
    (NEWID(), @id7, N'Xà lách', 100, N'g'),
    (NEWID(), @id7, N'Đậu phộng rang', 30, N'g');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id7, 1, N'Luộc tôm thịt', N'Luộc chín thịt heo thái lát mỏng; luộc tôm chín đỏ rồi bóc vỏ, chẻ đôi theo chiều dọc.', 12),
    (NEWID(), @id7, 2, N'Cuốn gỏi chặt tay', N'Làm ẩm bánh tráng, xếp xà lách, rau thơm, bún, thịt và tôm rồi cuốn tròn đều tay.', 8),
    (NEWID(), @id7, 3, N'Làm nước chấm tương đậu', N'Đun nhẹ tương đen với bơ đậu phộng và chút nước ấm, rắc đậu phộng giã và đồ chua lên trên.', 5);
END;
GO

-- 8. Lẩu Thái Tom Yum hải sản chua cay
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Lẩu Thái Tom Yum hải sản chua cay')
BEGIN
    DECLARE @id8 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id8, N'Lẩu Thái Tom Yum hải sản chua cay', N'Bữa tối', 45, 20, N'Trung bình', 165000, 4, N'Nước lẩu chua cay nồng hương sả, riềng, lá chanh hòa quyện nước cốt dừa béo nhẹ nhúng tôm mực và nấm tươi.', N'assets/images/recipes/lau_thai.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id8, N'Tôm tươi', 350, N'g'),
    (NEWID(), @id8, N'Mực tươi', 250, N'g'),
    (NEWID(), @id8, N'Cà chua', 3, N'quả'),
    (NEWID(), @id8, N'Nấm kim châm', 200, N'g'),
    (NEWID(), @id8, N'Sả cây', 4, N'cây'),
    (NEWID(), @id8, N'Rau muống', 1, N'bó');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id8, 1, N'Sơ chế hải sản và rau', N'Rửa sạch tôm mực để ráo, nhặt rau muống và nấm, đập dập sả và cắt múi cà chua.', 15),
    (NEWID(), @id8, 2, N'Nấu nước lẩu Thái', N'Xào thơm sả, cà chua với sa tế và gia vị Tom Yum, châm 1.8 lít nước dùng đun sôi 15 phút, nêm chua cay vừa miệng.', 20),
    (NEWID(), @id8, 3, N'Nhúng lẩu và thưởng thức', N'Dọn nồi lẩu sôi sục, nhúng tôm, mực, nấm, rau muống ăn kèm bún hoặc mì.', 10);
END;
GO

-- 9. Thịt kho tàu trứng vịt nước dừa
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Thịt kho tàu trứng vịt nước dừa')
BEGIN
    DECLARE @id9 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id9, N'Thịt kho tàu trứng vịt nước dừa', N'Bữa tối', 60, 15, N'Trung bình', 98000, 4, N'Món cơm nhà kinh điển với ba chỉ kho mềm rục màu cánh gián đẹp mắt, trứng thấm vị ngọt thanh từ nước dừa tươi.', N'assets/images/recipes/thit_kho.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id9, N'Thịt ba chỉ', 500, N'g'),
    (NEWID(), @id9, N'Trứng gà', 4, N'quả'),
    (NEWID(), @id9, N'Nước dừa tươi', 500, N'ml'),
    (NEWID(), @id9, N'Nước mắm', 4, N'muỗng'),
    (NEWID(), @id9, N'Tỏi băm', 3, N'tép');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id9, 1, N'Sơ chế và ướp thịt', N'Cắt ba chỉ miếng vuông lớn, chần sơ nước sôi rồi ướp nước mắm, đường, tỏi băm và chút nước màu 20 phút.', 15),
    (NEWID(), @id9, 2, N'Kho với nước dừa', N'Xào săn thịt rồi đổ nước dừa tươi ngập mặt, thả trứng đã luộc bóc vỏ vào kho lửa liu riu 40 phút đến khi thịt mềm rục.', 45);
END;
GO

-- 10. Sườn non xào chua ngọt
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Sườn non xào chua ngọt')
BEGIN
    DECLARE @id10 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id10, N'Sườn non xào chua ngọt', N'Bữa tối', 35, 10, N'Dễ', 88000, 3, N'Sườn non chiên vàng bên ngoài mềm ngọt bên trong, áo đều sốt chua ngọt bóng đẹp cực kỳ bắt cơm.', N'assets/images/recipes/suon_xao_chua_ngot.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id10, N'Sườn non', 450, N'g'),
    (NEWID(), @id10, N'Cà chua', 2, N'quả'),
    (NEWID(), @id10, N'Hành tây', 0.5, N'củ'),
    (NEWID(), @id10, N'Tỏi băm', 2, N'tép'),
    (NEWID(), @id10, N'Nước mắm', 2, N'muỗng');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id10, 1, N'Chần và chiên sườn', N'Chặt sườn khúc vừa ăn, luộc sơ 5 phút rồi chiên vàng nhẹ hai mặt.', 15),
    (NEWID(), @id10, 2, N'Rim sốt chua ngọt', N'Pha sốt gồm nước mắm, giấm, đường và tương cà; phi thơm tỏi cho sườn vào rim lửa nhỏ 15 phút cho sốt sánh bóng.', 20);
END;
GO

-- 11. Gà nướng sa tế mật ong
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Gà nướng sa tế mật ong')
BEGIN
    DECLARE @id11 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id11, N'Gà nướng sa tế mật ong', N'Bữa tối', 40, 15, N'Dễ', 92000, 3, N'Đùi gà ướp sa tế cay nhẹ cùng mật ong nướng vàng óng da giòn, thịt bên trong mọng nước.', N'assets/images/recipes/ga_nuong_sa_te.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id11, N'Đùi gà', 500, N'g'),
    (NEWID(), @id11, N'Mật ong', 2, N'muỗng'),
    (NEWID(), @id11, N'Tỏi băm', 3, N'tép'),
    (NEWID(), @id11, N'Ớt tươi', 1, N'quả'),
    (NEWID(), @id11, N'Dưa leo', 1, N'quả');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id11, 1, N'Khứa và ướp gà', N'Khứa nhẹ đùi gà, ướp cùng sa tế, mật ong, tỏi băm và chút nước tương trong 20 phút.', 15),
    (NEWID(), @id11, 2, N'Nướng vàng giòn', N'Nướng nồi chiên không dầu 180°C trong 22 phút, trở mặt giữa chừng và phết thêm mật ong 5 phút cuối.', 25);
END;
GO

-- 12. Đậu hũ chiên sả ớt chay
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Đậu hũ chiên sả ớt chay')
BEGIN
    DECLARE @id12 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id12, N'Đậu hũ chiên sả ớt chay', N'Món chay', 17, 5, N'Dễ', 28000, 2, N'Đậu hũ giòn rụm bên ngoài mềm mịn bên trong, phủ lớp sả ớt phi thơm lừng ăn cùng cơm trắng rất đưa cơm.', N'assets/images/recipes/dau_hu_chien.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id12, N'Đậu hũ trắng', 3, N'miếng'),
    (NEWID(), @id12, N'Sả băm', 3, N'muỗng'),
    (NEWID(), @id12, N'Ớt tươi', 1, N'quả'),
    (NEWID(), @id12, N'Nước tương', 1, N'muỗng');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id12, 1, N'Chiên giòn đậu hũ', N'Cắt đậu hũ miếng vuông vừa ăn, chiên ngập dầu lửa vừa đến khi vàng giòn các mặt rồi vớt ra giấy thấm dầu.', 10),
    (NEWID(), @id12, 2, N'Xóc sả ớt', N'Phi thơm sả ớt với chút muối và nước tương, cho đậu hũ vào đảo nhanh tay rồi bày ra đĩa.', 7);
END;
GO
