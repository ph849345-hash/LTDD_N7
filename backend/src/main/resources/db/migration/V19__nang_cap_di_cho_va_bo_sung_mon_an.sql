-- V19: Nang cap danh sach di cho (cot ghi_chu nhom theo mon an), sua anh sai & bo sung mon com nha Viet it di ung

-- 1. Them cot ghi_chu cho bang danh_sach_di_cho (de biet nguyen lieu mua cho mon nao)
IF COL_LENGTH('dbo.danh_sach_di_cho', 'ghi_chu') IS NULL
BEGIN
    ALTER TABLE dbo.danh_sach_di_cho ADD ghi_chu NVARCHAR(200) NULL;
END;
GO

-- 2. Go anh lech cua cac mon AI tung bi Wikimedia gan nham (neu co trong DB)
UPDATE dbo.cong_thuc
SET anh_url = N'assets/images/recipes/canh_bi_nau_tom.jpg'
WHERE ten_mon LIKE N'Canh trứng cà chua%' AND anh_url LIKE N'/api/recipes/images/%';
GO

-- 3. Bo sung 8 mon com nha Viet Nam pho bien (nhieu mon tu nhien khong toi / khong hai san / hop me bau & tre em)

-- 3.1 Canh ca chua dau hu nam chay (khong trung, khong toi, chay)
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Canh cà chua đậu hũ nấm chay')
BEGIN
    DECLARE @m1 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@m1, N'Canh cà chua đậu hũ nấm chay', N'Món chay', 15, 5, N'Dễ', 28000, 3,
            N'Món canh chua thanh nhẹ với cà chua chín đỏ, đậu hũ non mềm mịn và nấm rơm ngọt tự nhiên — không cần tỏi, hợp cả gia đình.',
            N'assets/images/recipes/dau_phu_sot_ca.jpg');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @m1, N'Cà chua chín', 3, N'quả'),
    (NEWID(), @m1, N'Đậu hũ non', 200, N'g'),
    (NEWID(), @m1, N'Nấm rơm', 120, N'g'),
    (NEWID(), @m1, N'Hành lá & ngò rí', 20, N'g'),
    (NEWID(), @m1, N'Hạt nêm chay', 1, N'muỗng');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @m1, 1, N'Sơ chế cà chua và nấm', N'Cà chua cắt múi cau, nấm rơm rửa sạch bổ đôi, đậu hũ non cắt khối vuông vừa ăn.', 5),
    (NEWID(), @m1, 2, N'Nấu nước dùng cà chua', N'Xào nhẹ cà chua với chút dầu ăn cho ra màu đỏ đẹp, đổ 800ml nước sôi cùng nấm rơm nấu 5 phút.', 6),
    (NEWID(), @m1, 3, N'Thêm đậu hũ và hoàn thành', N'Nêm hạt nêm chay vừa miệng, nhẹ tay thả đậu hũ non đun sôi lại 2 phút rồi rắc hành ngò tắt bếp.', 4);
END;
GO

-- 3.2 Dau hu sot ca chua thanh dam (khong toi)
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Đậu hũ sốt cà chua thanh đạm')
BEGIN
    DECLARE @m2 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@m2, N'Đậu hũ sốt cà chua thanh đạm', N'Món chay', 18, 6, N'Dễ', 30000, 3,
            N'Đậu hũ áp chảo vàng nhẹ rim cùng sốt cà chua chín mọng thanh dịu, không dùng tỏi, ăn với cơm nóng rất đưa cơm.',
            N'assets/images/recipes/dau_phu_sot_ca.jpg');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @m2, N'Đậu hũ trắng', 3, N'bìa'),
    (NEWID(), @m2, N'Cà chua chín', 3, N'quả'),
    (NEWID(), @m2, N'Hành lá', 20, N'g'),
    (NEWID(), @m2, N'Nước tương', 1.5, N'muỗng');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @m2, 1, N'Áp chảo đậu hũ', N'Cắt đậu hũ thành miếng vuông, áp chảo ít dầu vàng nhẹ hai mặt.', 6),
    (NEWID(), @m2, 2, N'Làm sốt cà chua', N'Băm nhỏ cà chua, rim với 100ml nước và nước tương cho sệt mịn.', 7),
    (NEWID(), @m2, 3, N'Rim đậu thấm sốt', N'Cho đậu hũ vào rim lửa nhỏ 4 phút, rắc hành lá cắt nhỏ rồi dọn ra đĩa.', 5);
END;
GO

-- 3.3 Thit bam sot ca chua (khong toi)
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Thịt bằm sốt cà chua')
BEGIN
    DECLARE @m3 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@m3, N'Thịt bằm sốt cà chua', N'Bữa trưa', 20, 6, N'Dễ', 45000, 3,
            N'Thịt heo bằm mềm ngọt nấu cùng sốt cà chua đậm đà, hợp chấm rau củ luộc hoặc trộn cơm nóng cho trẻ em và mẹ bầu.',
            N'assets/images/recipes/bun_bo.jpg');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @m3, N'Thịt heo băm', 250, N'g'),
    (NEWID(), @m3, N'Cà chua chín', 3, N'quả'),
    (NEWID(), @m3, N'Hành tím', 2, N'củ'),
    (NEWID(), @m3, N'Hành lá', 15, N'g'),
    (NEWID(), @m3, N'Nước mắm', 1, N'muỗng');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @m3, 1, N'Sơ chế nguyên liệu', N'Cà chua bỏ hạt thái hạt lựu, hành tím thái mỏng, ướp thịt băm với chút hạt nêm và tiêu.', 6),
    (NEWID(), @m3, 2, N'Xào cà chua và thịt băm', N'Phi thơm hành tím, cho thịt băm đảo săn rồi thêm cà chua và 100ml nước đun lửa vừa 10 phút.', 10),
    (NEWID(), @m3, 3, N'Hoàn thiện', N'Nêm nước mắm vừa miệng, rắc hành lá cắt nhỏ rồi tắt bếp.', 4);
END;
GO

-- 3.4 Canh suon non ham cu qua (khong toi, hop tre em, nguoi lon tuoi, me bau)
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Canh sườn non hầm củ quả')
BEGIN
    DECLARE @m4 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@m4, N'Canh sườn non hầm củ quả', N'Bữa tối', 35, 10, N'Dễ', 65000, 4,
            N'Nước canh ngọt thanh tự nhiên từ sườn non, cà rốt và khoai tây mềm bùi — bổ dưỡng cho cả trẻ em, người lớn tuổi và phụ nữ mang thai.',
            N'assets/images/recipes/canh_bi_nau_tom.jpg');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @m4, N'Sườn non heo', 350, N'g'),
    (NEWID(), @m4, N'Cà rốt', 1, N'củ'),
    (NEWID(), @m4, N'Khoai tây', 2, N'củ'),
    (NEWID(), @m4, N'Hành tím', 2, N'củ'),
    (NEWID(), @m4, N'Hành lá & ngò rí', 20, N'g');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @m4, 1, N'Chần sườn và cắt củ quả', N'Chần sơ sườn non qua nước sôi cho sạch bọt rồi rửa lại. Gọt vỏ cà rốt, khoai tây cắt khúc vừa ăn.', 10),
    (NEWID(), @m4, 2, N'Hầm sườn ngọt nước', N'Đun sôi 1.2 lít nước với hành tím đập dập, hầm sườn lửa nhỏ 15 phút cho mềm.', 15),
    (NEWID(), @m4, 3, N'Nấu rau củ chín mềm', N'Thả cà rốt, khoai tây vào hầm thêm 10 phút, nêm gia vị vừa ăn rồi rắc hành ngò.', 10);
END;
GO

-- 3.5 Chao thit bam ca rot (khong toi, mem de tieu)
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Cháo thịt bằm cà rốt')
BEGIN
    DECLARE @m5 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@m5, N'Cháo thịt bằm cà rốt', N'Bữa sáng', 30, 8, N'Dễ', 32000, 3,
            N'Tô cháo nóng hổi mềm nhừ nấu cùng thịt heo bằm và cà rốt ngọt thanh, cực kỳ dễ tiêu hóa cho trẻ nhỏ, người lớn tuổi và mẹ bầu.',
            N'assets/images/recipes/chao_ga.jpg');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @m5, N'Gạo tẻ', 150, N'g'),
    (NEWID(), @m5, N'Thịt heo băm', 150, N'g'),
    (NEWID(), @m5, N'Cà rốt', 1, N'củ'),
    (NEWID(), @m5, N'Gừng tươi', 1, N'nhánh'),
    (NEWID(), @m5, N'Hành lá', 15, N'g');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @m5, 1, N'Ninh cháo gạo', N'Vo sạch gạo, nấu cùng 1.2 lít nước trên lửa nhỏ cho hạt gạo nở nhừ.', 18),
    (NEWID(), @m5, 2, N'Cho cà rốt và thịt bằm', N'Thái hạt lựu cà rốt thả vào cháo 7 phút, sau đó cho thịt bằm đã đánh tơi vào khuấy đều.', 8),
    (NEWID(), @m5, 3, N'Nêm nếm và dùng nóng', N'Nêm gia vị vừa ăn, thêm vài sợi gừng và hành lá cắt nhỏ rồi múc ra tô.', 4);
END;
GO

-- 3.6 Canh rau ngot nau thit bam (khong toi)
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Canh rau ngót nấu thịt bằm')
BEGIN
    DECLARE @m6 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@m6, N'Canh rau ngót nấu thịt bằm', N'Bữa tối', 15, 6, N'Dễ', 30000, 3,
            N'Món canh cơm nhà thanh nhiệt, giàu chất xơ và vitamin với lá rau ngót vò mềm nấu cùng thịt bằm ngọt nước.',
            N'assets/images/recipes/real_canh_can_o.jpg');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @m6, N'Rau ngót tươi', 1, N'bó'),
    (NEWID(), @m6, N'Thịt heo băm', 150, N'g'),
    (NEWID(), @m6, N'Hành tím', 1, N'củ'),
    (NEWID(), @m6, N'Hạt nêm', 1, N'muỗng');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @m6, 1, N'Tuốt và vò rau ngót', N'Tuốt lá rau ngót, rửa sạch rồi vò nhẹ cho lá mềm và ra vị ngọt khi nấu.', 6),
    (NEWID(), @m6, 2, N'Xào thịt và nấu canh', N'Phi hành tím xào sơ thịt bằm, đổ 800ml nước đun sôi rồi cho rau ngót vào nấu chín mềm 5 phút, nêm vừa miệng.', 9);
END;
GO

-- 3.7 Ca loc hap gung hanh (khong toi, it dau, giau dam)
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Cá lóc hấp gừng hành')
BEGIN
    DECLARE @m7 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@m7, N'Cá lóc hấp gừng hành', N'Bữa tối', 25, 10, N'Dễ', 72000, 3,
            N'Cá lóc hấp chín mềm thơm lừng hương gừng và hành lá, giữ trọn vị ngọt tự nhiên và cực kỳ ít dầu mỡ.',
            N'assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @m7, N'Cá lóc phi lê', 400, N'g'),
    (NEWID(), @m7, N'Gừng tươi', 1, N'nhánh'),
    (NEWID(), @m7, N'Hành lá', 40, N'g'),
    (NEWID(), @m7, N'Nước tương', 2, N'muỗng');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @m7, 1, N'Sơ chế và ướp cá', N'Rửa sạch cá lóc với nước muối gừng cho hết tanh, xếp lên đĩa cùng gừng thái sợi và rưới nước tương.', 10),
    (NEWID(), @m7, 2, N'Hấp cá chín tới', N'Hấp cách thủy lửa vừa 15 phút đến khi thịt cá chín trắng mềm, rắc hành lá chẻ sợi hấp thêm 1 phút rồi dùng nóng.', 15);
END;
GO

-- 3.8 Thit heo luoc cuon banh trang (khong toi, it dau)
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Thịt heo luộc cuốn bánh tráng')
BEGIN
    DECLARE @m8 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@m8, N'Thịt heo luộc cuốn bánh tráng', N'Bữa trưa', 25, 8, N'Dễ', 68000, 3,
            N'Thịt heo nạc vai luộc mềm ngọt thái lát mỏng, cuốn bánh tráng cùng dưa leo, xà lách và rau sống cực thanh mát.',
            N'assets/images/recipes/goi_cuon.jpg');
    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @m8, N'Thịt heo nạc vai', 350, N'g'),
    (NEWID(), @m8, N'Bánh tráng cuốn', 1, N'gói'),
    (NEWID(), @m8, N'Dưa leo', 2, N'quả'),
    (NEWID(), @m8, N'Xà lách & rau sống', 200, N'g'),
    (NEWID(), @m8, N'Nước mắm chua ngọt', 3, N'muỗng');
    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @m8, 1, N'Luộc thịt heo mềm ngọt', N'Luộc thịt heo với vài lát hành tím và chút muối khoảng 18 phút đến khi chín kỹ, vớt ra ngâm nước nguội rồi thái lát mỏng.', 18),
    (NEWID(), @m8, 2, N'Bày đĩa cuốn', N'Rửa sạch rau sống, cắt que dưa leo, bày ra đĩa cùng bánh tráng và nước chấm.', 7);
END;
GO
