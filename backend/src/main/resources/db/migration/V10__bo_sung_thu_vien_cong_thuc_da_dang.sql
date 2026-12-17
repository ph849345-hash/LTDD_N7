-- V10: Bo sung thu vien cong thuc da dang (sang / trua / toi / mon chay).
-- Nguon du lieu: tools/generate_recipe_catalog.py (khong sua tay tep nay).
-- Moi cong thuc duoc chen o dang idempotent (chi them khi chua ton tai).

-- Bánh mì thịt nướng rau củ
DECLARE @id UNIQUEIDENTIFIER = '41b05cce-6191-5161-8c18-ec754a39f5aa';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Bánh mì thịt nướng rau củ', N'Bữa sáng', 25, N'Dễ', 45000, 2, N'Ổ bánh mì giòn kẹp thịt heo nướng thơm, đồ chua, dưa leo và rau thơm – bữa sáng nhanh gọn, no lâu.', N'assets/images/recipes/ca_tim_nuong.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Bánh mì', 2, N'ổ'),
    (NEWID(), @id, N'Thịt heo thăn', 150, N'g'),
    (NEWID(), @id, N'Cà rốt', 1, N'củ'),
    (NEWID(), @id, N'Dưa leo', 1, N'quả'),
    (NEWID(), @id, N'Rau thơm', 30, N'g'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép'),
    (NEWID(), @id, N'Nước tương', 2, N'muỗng');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp thịt', N'Thái thịt heo thành lát mỏng, ướp với tỏi băm, nước tương, 1 muỗng đường và chút tiêu trong 15 phút.', 15),
    (NEWID(), @id, 2, N'Làm đồ chua', N'Bào cà rốt thành sợi, bóp nhẹ với chút muối, đường và giấm rồi để ráo.', 5),
    (NEWID(), @id, 3, N'Nướng thịt', N'Áp chảo hoặc nướng thịt trên lửa vừa đến khi chín vàng, hơi xém cạnh.', 6),
    (NEWID(), @id, 4, N'Kẹp bánh mì', N'Nướng giòn bánh mì, rạch dọc, xếp thịt, đồ chua, dưa leo và rau thơm rồi thưởng thức nóng.', 3);
END;
GO

-- Trứng sốt cà chua
DECLARE @id UNIQUEIDENTIFIER = '9c17fe06-344f-506b-9496-4ac68e7ec7f5';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Trứng sốt cà chua', N'Bữa sáng', 15, N'Rất dễ', 28000, 2, N'Trứng gà chần mềm trong sốt cà chua đậm vị, ăn cùng bánh mì hoặc cơm nóng đều ngon.', N'assets/images/recipes/mi_quang.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Trứng gà', 4, N'quả'),
    (NEWID(), @id, N'Cà chua', 3, N'quả'),
    (NEWID(), @id, N'Hành tây', 0.5, N'củ'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép'),
    (NEWID(), @id, N'Rau thơm', 20, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Sơ chế', N'Cà chua cắt múi cau, hành tây thái mỏng, tỏi băm nhỏ.', 4),
    (NEWID(), @id, 2, N'Làm sốt', N'Phi thơm tỏi và hành tây, cho cà chua vào xào đến khi mềm, nêm muối, đường và chút tiêu.', 6),
    (NEWID(), @id, 3, N'Chần trứng', N'Dùng muỗng tạo hố nhỏ trong sốt, đập từng quả trứng vào, đậy nắp 3–4 phút đến khi lòng trắng đông.', 4),
    (NEWID(), @id, 4, N'Hoàn thiện', N'Rắc rau thơm, dùng nóng cùng bánh mì hoặc cơm.', 1);
END;
GO

-- Trứng chiên hành lá
DECLARE @id UNIQUEIDENTIFIER = '298d22a9-e8df-585a-9b84-741a8bf19810';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Trứng chiên hành lá', N'Bữa sáng', 10, N'Rất dễ', 18000, 2, N'Trứng chiên vàng ươm, thơm hành lá, ăn kèm cơm nguội hoặc bánh mì cho bữa sáng gọn nhẹ.', N'assets/images/recipes/trung_chien.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Trứng gà', 4, N'quả'),
    (NEWID(), @id, N'Hành lá', 20, N'g'),
    (NEWID(), @id, N'Nước mắm', 1, N'muỗng'),
    (NEWID(), @id, N'Dầu ăn', 2, N'muỗng');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Đánh trứng', N'Đập trứng vào tô, thêm hành lá thái nhỏ, nước mắm và chút tiêu rồi đánh đều.', 3),
    (NEWID(), @id, 2, N'Chiên trứng', N'Làm nóng dầu, đổ hỗn hợp trứng vào chảo, chiên lửa vừa đến khi mặt dưới vàng.', 4),
    (NEWID(), @id, 3, N'Lật và hoàn thành', N'Lật mặt, chiên thêm 1–2 phút rồi cắt miếng, dùng nóng.', 3);
END;
GO

-- Bánh pancake trái cây
DECLARE @id UNIQUEIDENTIFIER = '79d6b3d9-a144-5747-9422-378aa71292e6';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Bánh pancake trái cây', N'Bữa sáng', 20, N'Dễ', 40000, 2, N'Bánh pancake xốp mềm phủ trái cây tươi và mật ong, phù hợp bữa sáng cuối tuần của cả nhà.', N'assets/images/recipes/banh_xeo.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Bột mì', 150, N'g'),
    (NEWID(), @id, N'Trứng gà', 2, N'quả'),
    (NEWID(), @id, N'Sữa tươi', 200, N'ml'),
    (NEWID(), @id, N'Mật ong', 2, N'muỗng'),
    (NEWID(), @id, N'Dâu tây hoặc việt quất', 100, N'g'),
    (NEWID(), @id, N'Bơ lạt', 10, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Trộn bột', N'Trộn bột mì, 1 muỗng đường và chút muối. Thêm trứng, sữa tươi, khuấy nhẹ đến khi vừa mịn.', 5),
    (NEWID(), @id, 2, N'Nghỉ bột', N'Để bột nghỉ 5 phút cho bánh xốp hơn.', 5),
    (NEWID(), @id, 3, N'Chiên bánh', N'Làm chảo nóng với chút bơ, múc một vá bột, chiên lửa nhỏ đến khi nổi bọt rồi lật mặt vàng đều.', 8),
    (NEWID(), @id, 4, N'Trang trí', N'Xếp bánh thành chồng, thêm trái cây tươi và rưới mật ong.', 2);
END;
GO

-- Khoai tây xào thịt bò
DECLARE @id UNIQUEIDENTIFIER = 'd12026fd-a832-5a4b-9688-4f88f372a030';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Khoai tây xào thịt bò', N'Bữa sáng', 20, N'Dễ', 55000, 2, N'Khoai tây vàng giòn xào cùng thịt bò băm đậm đà, ăn kèm trứng ốp la hoặc bánh mì nướng.', N'assets/images/recipes/bap_xao_bo.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Khoai tây', 2, N'củ'),
    (NEWID(), @id, N'Thịt bò băm', 150, N'g'),
    (NEWID(), @id, N'Hành tây', 0.5, N'củ'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép'),
    (NEWID(), @id, N'Trứng gà', 2, N'quả');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Sơ chế khoai', N'Gọt vỏ, cắt khoai tây hạt lựu, ngâm nước muối loãng 5 phút rồi để ráo.', 7),
    (NEWID(), @id, 2, N'Chiên khoai', N'Chiên khoai với ít dầu đến khi vàng giòn bên ngoài, vớt ra để ráo dầu.', 8),
    (NEWID(), @id, 3, N'Xào bò', N'Phi thơm tỏi, hành tây, cho bò băm vào xào săn, nêm muối, tiêu rồi cho khoai tây vào đảo đều.', 5),
    (NEWID(), @id, 4, N'Ốp trứng', N'Chiên trứng ốp la, dọn cùng khoai tây xào bò.', 3);
END;
GO

-- Phở gà
DECLARE @id UNIQUEIDENTIFIER = 'ab0ab729-5e4b-525c-995e-65174e654052';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Phở gà', N'Bữa sáng', 40, N'Trung bình', 75000, 3, N'Nước dùng gà trong, ngọt thanh cùng bánh phở mềm và rau thơm – bữa sáng truyền thống ấm bụng.', N'assets/images/recipes/pho_ga.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Đùi gà', 500, N'g'),
    (NEWID(), @id, N'Bánh phở', 400, N'g'),
    (NEWID(), @id, N'Hành tây', 1, N'củ'),
    (NEWID(), @id, N'Gừng', 1, N'củ'),
    (NEWID(), @id, N'Hành lá', 30, N'g'),
    (NEWID(), @id, N'Rau thơm', 30, N'g'),
    (NEWID(), @id, N'Chanh', 1, N'quả');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ninh nước dùng', N'Nướng gừng và hành tây cho thơm, cho vào nồi cùng gà và 2 lít nước, ninh lửa nhỏ 25 phút, vớt bọt thường xuyên.', 25),
    (NEWID(), @id, 2, N'Xé gà', N'Vớt gà ra ngâm nước lạnh, xé sợi. Nêm nước dùng với muối, nước mắm, chút đường.', 5),
    (NEWID(), @id, 3, N'Trụng bánh phở', N'Trụng bánh phở qua nước sôi cho mềm, cho vào tô.', 3),
    (NEWID(), @id, 4, N'Hoàn thiện', N'Xếp gà xé, hành lá, rau thơm lên bánh phở, chan nước dùng thật nóng và vắt chanh.', 3);
END;
GO

-- Hủ tiếu cá hồi
DECLARE @id UNIQUEIDENTIFIER = 'b507f839-3ffa-5806-a9fd-dcb991979944';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Hủ tiếu cá hồi', N'Bữa sáng', 25, N'Dễ', 95000, 2, N'Hủ tiếu nước dùng thanh nhẹ với cá hồi áp chảo béo ngậy, thêm ớt và ngò thơm.', N'assets/images/recipes/hu_tieu.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Cá hồi fillet', 250, N'g'),
    (NEWID(), @id, N'Hủ tiếu', 300, N'g'),
    (NEWID(), @id, N'Hành lá', 20, N'g'),
    (NEWID(), @id, N'Ớt', 1, N'quả'),
    (NEWID(), @id, N'Gừng', 1, N'lát'),
    (NEWID(), @id, N'Rau thơm', 20, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Nấu nước dùng', N'Đun 1 lít nước cùng gừng và hành lá, nêm muối và chút nước mắm.', 8),
    (NEWID(), @id, 2, N'Áp chảo cá', N'Ướp cá hồi với muối, tiêu, áp chảo mỗi mặt 2–3 phút đến khi vàng nhẹ.', 6),
    (NEWID(), @id, 3, N'Trụng hủ tiếu', N'Trụng hủ tiếu qua nước sôi, xếp vào tô.', 3),
    (NEWID(), @id, 4, N'Hoàn thiện', N'Đặt cá hồi lên trên, chan nước dùng nóng, thêm ớt và rau thơm.', 3);
END;
GO

-- Bánh bắp kẹp thịt xé đậu đen
DECLARE @id UNIQUEIDENTIFIER = '31681431-9fa2-5fb0-9413-23c607328b8e';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Bánh bắp kẹp thịt xé đậu đen', N'Bữa sáng', 30, N'Trung bình', 50000, 2, N'Bánh bắp nướng giòn nhẹ kẹp thịt gà xé, đậu đen và phô mai bào – đủ chất cho buổi sáng bận rộn.', N'assets/images/recipes/bo_luc_lac.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Bột bắp', 200, N'g'),
    (NEWID(), @id, N'Ức gà', 200, N'g'),
    (NEWID(), @id, N'Đậu đen đã nấu', 100, N'g'),
    (NEWID(), @id, N'Phô mai bào', 50, N'g'),
    (NEWID(), @id, N'Hành tây', 0.5, N'củ');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Nhào bột', N'Trộn bột bắp với 250ml nước ấm và chút muối, nhào đến khi mịn rồi chia thành 4 phần, ép dẹt.', 8),
    (NEWID(), @id, 2, N'Luộc và xé gà', N'Luộc ức gà chín, để nguội rồi xé sợi, trộn cùng hành tây thái nhỏ và gia vị.', 10),
    (NEWID(), @id, 3, N'Nướng bánh', N'Áp chảo bánh bắp hai mặt đến khi vàng, nướng thêm trong lò 5 phút cho phồng.', 8),
    (NEWID(), @id, 4, N'Kẹp nhân', N'Rạch bánh, nhồi gà xé, đậu đen và phô mai bào.', 3);
END;
GO

-- Bánh bắp phô mai bò xé
DECLARE @id UNIQUEIDENTIFIER = '7a0ec5a2-fd8f-50f1-95d9-d2d586747f95';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Bánh bắp phô mai bò xé', N'Bữa sáng', 35, N'Trung bình', 65000, 2, N'Bánh bắp nóng hổi kẹp thịt bò hầm xé sợi và phô mai chảy – ăn một lần là nhớ.', N'assets/images/recipes/pho_bo.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Bột bắp', 200, N'g'),
    (NEWID(), @id, N'Thịt bò bắp', 250, N'g'),
    (NEWID(), @id, N'Phô mai bào', 60, N'g'),
    (NEWID(), @id, N'Hành tây', 0.5, N'củ'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Hầm bò', N'Luộc bò với hành tây, tỏi và chút muối khoảng 20 phút đến khi mềm rồi xé sợi.', 20),
    (NEWID(), @id, 2, N'Nhào bột', N'Trộn bột bắp với nước ấm và muối, nặn thành 4 bánh dẹt.', 7),
    (NEWID(), @id, 3, N'Nướng bánh', N'Áp chảo mỗi mặt đến khi vàng giòn nhẹ.', 6),
    (NEWID(), @id, 4, N'Kẹp nhân', N'Rạch bánh, cho bò xé và phô mai vào, ép nóng 1 phút cho phô mai chảy.', 2);
END;
GO

-- Cơm chiên gà rau củ
DECLARE @id UNIQUEIDENTIFIER = 'd5f1f050-2957-5b3d-8211-4cef017f54e4';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Cơm chiên gà rau củ', N'Bữa trưa', 20, N'Dễ', 45000, 2, N'Cơm chiên tơi hạt cùng gà, trứng và rau củ nhiều màu sắc – món trưa nhanh cho cả nhà.', N'assets/images/recipes/com_chien.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Cơm nguội', 400, N'g'),
    (NEWID(), @id, N'Ức gà', 150, N'g'),
    (NEWID(), @id, N'Trứng gà', 2, N'quả'),
    (NEWID(), @id, N'Cà rốt', 0.5, N'củ'),
    (NEWID(), @id, N'Đậu Hà Lan', 50, N'g'),
    (NEWID(), @id, N'Hành lá', 20, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Sơ chế', N'Thái gà và cà rốt hạt lựu, hành lá cắt nhỏ, tách riêng phần trắng.', 6),
    (NEWID(), @id, 2, N'Xào gà', N'Phi thơm phần trắng hành lá, cho gà vào xào chín, thêm cà rốt và đậu Hà Lan.', 5),
    (NEWID(), @id, 3, N'Chiên cơm', N'Đẩy nguyên liệu sang một bên, đánh trứng vào chảo, cho cơm nguội vào đảo tơi.', 6),
    (NEWID(), @id, 4, N'Nêm nếm', N'Nêm nước tương, tiêu, rắc hành lá và tắt bếp.', 2);
END;
GO

-- Mì Ý sốt cà chua
DECLARE @id UNIQUEIDENTIFIER = '5d3c27c6-f01c-52c9-bd38-e8fe6a2c0455';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Mì Ý sốt cà chua', N'Bữa trưa', 20, N'Dễ', 40000, 2, N'Mì Ý sợi dai quyện sốt cà chua chua ngọt thơm húng quế, đơn giản mà ngon.', N'assets/images/recipes/mi_y.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Mì Ý', 200, N'g'),
    (NEWID(), @id, N'Cà chua', 4, N'quả'),
    (NEWID(), @id, N'Hành tây', 0.5, N'củ'),
    (NEWID(), @id, N'Tỏi băm', 3, N'tép'),
    (NEWID(), @id, N'Húng quế', 10, N'g'),
    (NEWID(), @id, N'Dầu olive', 2, N'muỗng');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Luộc mì', N'Luộc mì với nước sôi có muối theo thời gian trên bao bì, vớt ra để ráo.', 10),
    (NEWID(), @id, 2, N'Nấu sốt', N'Phi thơm tỏi và hành tây với dầu olive, cho cà chua cắt hạt lựu vào xào đến khi nhuyễn.', 8),
    (NEWID(), @id, 3, N'Trộn mì', N'Cho mì vào chảo sốt, đảo đều 1–2 phút, nêm muối, tiêu.', 2),
    (NEWID(), @id, 4, N'Trang trí', N'Rắc húng quế tươi và thưởng thức nóng.', 1);
END;
GO

-- Bún thịt nướng chả giò
DECLARE @id UNIQUEIDENTIFIER = '8dfe22b0-e898-59c5-b595-cdfdf5b5125e';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Bún thịt nướng chả giò', N'Bữa trưa', 35, N'Trung bình', 80000, 2, N'Bún tươi ăn kèm thịt heo nướng thơm lừng, chả giò giòn, rau sống và nước mắm chua ngọt.', N'assets/images/recipes/bun_cha.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Thịt heo ba chỉ', 250, N'g'),
    (NEWID(), @id, N'Bún tươi', 300, N'g'),
    (NEWID(), @id, N'Chả giò', 4, N'cuốn'),
    (NEWID(), @id, N'Dưa leo', 1, N'quả'),
    (NEWID(), @id, N'Rau thơm', 50, N'g'),
    (NEWID(), @id, N'Nước mắm', 3, N'muỗng'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp thịt', N'Ướp thịt heo thái lát với tỏi, nước mắm, đường, tiêu trong 20 phút.', 20),
    (NEWID(), @id, 2, N'Nướng thịt', N'Nướng thịt trên vỉ hoặc chảo đến khi vàng xém hai mặt.', 8),
    (NEWID(), @id, 3, N'Chiên chả giò', N'Chiên chả giò vàng giòn, để ráo dầu.', 5),
    (NEWID(), @id, 4, N'Pha nước chấm và dọn', N'Pha nước mắm với đường, chanh, tỏi ớt. Dọn bún cùng thịt, chả giò, dưa leo, rau thơm.', 3);
END;
GO

-- Cơm sườn trứng
DECLARE @id UNIQUEIDENTIFIER = '5bcfe1a7-e0dd-5ddd-a0b3-6434e6c8c623';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Cơm sườn trứng', N'Bữa trưa', 35, N'Trung bình', 70000, 2, N'Sườn heo ướp mật ong nướng thơm, ăn cùng cơm nóng, trứng ốp la và dưa leo.', N'assets/images/recipes/suon_xao_chua_ngot.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Sườn heo', 300, N'g'),
    (NEWID(), @id, N'Gạo', 200, N'g'),
    (NEWID(), @id, N'Trứng gà', 2, N'quả'),
    (NEWID(), @id, N'Dưa leo', 1, N'quả'),
    (NEWID(), @id, N'Mật ong', 1, N'muỗng'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp sườn', N'Ướp sườn với tỏi, nước mắm, mật ong và tiêu ít nhất 20 phút.', 20),
    (NEWID(), @id, 2, N'Nấu cơm', N'Vo gạo và nấu cơm trong lúc ướp sườn.', 15),
    (NEWID(), @id, 3, N'Nướng sườn', N'Nướng hoặc áp chảo sườn lửa vừa, lật đều đến khi chín vàng thơm.', 12),
    (NEWID(), @id, 4, N'Chiên trứng và dọn', N'Chiên trứng ốp la, dọn cơm cùng sườn, trứng và dưa leo.', 4);
END;
GO

-- Burger gà giòn
DECLARE @id UNIQUEIDENTIFIER = '0eddbc82-e0f8-5fa7-af12-230f7855831e';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Burger gà giòn', N'Bữa trưa', 30, N'Trung bình', 70000, 2, N'Bánh burger mềm kẹp gà chiên giòn, rau xà lách, cà chua và sốt kem chua nhẹ.', N'assets/images/recipes/ga_hap_gung.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Bánh burger', 2, N'cái'),
    (NEWID(), @id, N'Ức gà', 250, N'g'),
    (NEWID(), @id, N'Bột chiên giòn', 80, N'g'),
    (NEWID(), @id, N'Xà lách', 40, N'g'),
    (NEWID(), @id, N'Cà chua', 1, N'quả'),
    (NEWID(), @id, N'Sốt mayonnaise', 2, N'muỗng');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp gà', N'Cắt ức gà thành miếng dày vừa, ướp muối, tiêu, tỏi 15 phút.', 15),
    (NEWID(), @id, 2, N'Chiên gà', N'Nhúng gà vào trứng rồi lăn bột chiên giòn, chiên vàng đến khi chín.', 8),
    (NEWID(), @id, 3, N'Nướng bánh', N'Nướng nhẹ hai nửa bánh burger cho thơm.', 2),
    (NEWID(), @id, 4, N'Lắp burger', N'Phết sốt, xếp xà lách, cà chua, gà giòn rồi úp nắp bánh.', 3);
END;
GO

-- Gà chiên giòn
DECLARE @id UNIQUEIDENTIFIER = 'c11c024f-6024-5df3-b8d5-b54d0716fd83';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Gà chiên giòn', N'Bữa trưa', 35, N'Trung bình', 85000, 3, N'Đùi gà chiên vàng giòn rụm bên ngoài, mềm ngọt bên trong, chấm tương ớt hoặc sốt chua ngọt.', N'assets/images/recipes/ga_chien.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Đùi gà', 600, N'g'),
    (NEWID(), @id, N'Bột chiên giòn', 120, N'g'),
    (NEWID(), @id, N'Sữa tươi', 100, N'ml'),
    (NEWID(), @id, N'Tỏi băm', 3, N'tép'),
    (NEWID(), @id, N'Dầu ăn', 500, N'ml');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp gà', N'Ướp gà với muối, tiêu, tỏi băm và sữa tươi trong 20 phút cho mềm.', 20),
    (NEWID(), @id, 2, N'Áo bột', N'Lăn gà qua bột chiên giòn, ép nhẹ cho bột bám đều.', 4),
    (NEWID(), @id, 3, N'Chiên gà', N'Chiên ngập dầu lửa vừa 10–12 phút đến khi chín vàng, vớt ra để ráo.', 12),
    (NEWID(), @id, 4, N'Thưởng thức', N'Dùng nóng cùng sốt chua ngọt hoặc tương ớt.', 1);
END;
GO

-- Cơm gà nướng chanh
DECLARE @id UNIQUEIDENTIFIER = '81627789-f8c2-5bb4-8fd9-a320bdfff149';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Cơm gà nướng chanh', N'Bữa trưa', 45, N'Trung bình', 90000, 3, N'Gà nướng cùng cơm thơm, chanh và ớt chuông, tất cả nấu chung một nồi nên rất tiện.', N'assets/images/recipes/chao_ga.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Đùi gà', 500, N'g'),
    (NEWID(), @id, N'Gạo', 250, N'g'),
    (NEWID(), @id, N'Ớt chuông', 1, N'quả'),
    (NEWID(), @id, N'Chanh', 1, N'quả'),
    (NEWID(), @id, N'Tỏi băm', 3, N'tép'),
    (NEWID(), @id, N'Hành tây', 0.5, N'củ');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp gà', N'Ướp gà với tỏi, nước cốt nửa quả chanh, muối và tiêu trong 20 phút.', 20),
    (NEWID(), @id, 2, N'Áp chảo gà', N'Áp chảo gà cho da vàng rồi lấy ra.', 6),
    (NEWID(), @id, 3, N'Xào gạo', N'Dùng chính chảo đó xào hành tây, ớt chuông, đảo gạo cho thấm mỡ, thêm 450ml nước.', 6),
    (NEWID(), @id, 4, N'Nướng chín', N'Xếp gà lên trên cơm, đậy nắp nấu lửa nhỏ 15 phút đến khi cơm chín, vắt thêm chanh.', 15);
END;
GO

-- Thịt viên sốt cà chua
DECLARE @id UNIQUEIDENTIFIER = '17b11d25-f0a6-5f6c-b18d-14d3eb90455e';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Thịt viên sốt cà chua', N'Bữa trưa', 35, N'Dễ', 70000, 3, N'Thịt viên mềm mọng sốt cà chua đậm đà, ăn với cơm hoặc bánh mì đều hợp.', N'assets/images/recipes/bun_bo.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Thịt heo xay', 300, N'g'),
    (NEWID(), @id, N'Cà chua', 4, N'quả'),
    (NEWID(), @id, N'Hành tây', 0.5, N'củ'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép'),
    (NEWID(), @id, N'Khoai tây', 2, N'củ'),
    (NEWID(), @id, N'Hành lá', 15, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Vo viên', N'Trộn thịt xay với hành lá, tỏi, muối, tiêu, vo thành viên vừa ăn.', 10),
    (NEWID(), @id, 2, N'Làm sốt', N'Phi tỏi, hành tây, xào cà chua đến khi mềm nhuyễn, thêm 300ml nước.', 8),
    (NEWID(), @id, 3, N'Nấu thịt viên', N'Thả thịt viên và khoai tây cắt khối vào sốt, nấu lửa nhỏ 15 phút.', 15),
    (NEWID(), @id, 4, N'Nêm nếm', N'Nêm lại muối, đường cho vừa miệng rồi rắc hành lá.', 2);
END;
GO

-- Gà cuộn phô mai chiên
DECLARE @id UNIQUEIDENTIFIER = 'dce403de-cef8-5b3c-8f3c-2cd0ba1f1ed8';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Gà cuộn phô mai chiên', N'Bữa trưa', 40, N'Khó', 85000, 2, N'Ức gà cuộn phô mai chiên vàng giòn, cắt ra phô mai chảy béo ngậy.', N'assets/images/recipes/bun_rieu.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Ức gà', 300, N'g'),
    (NEWID(), @id, N'Phô mai lát', 4, N'lát'),
    (NEWID(), @id, N'Trứng gà', 1, N'quả'),
    (NEWID(), @id, N'Bột chiên xù', 80, N'g'),
    (NEWID(), @id, N'Rau thơm', 15, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Cán gà', N'Rạch đôi ức gà, cán mỏng, ướp muối và tiêu.', 8),
    (NEWID(), @id, 2, N'Cuộn nhân', N'Đặt phô mai và rau thơm lên miếng gà, cuộn chặt, cố định bằng tăm.', 8),
    (NEWID(), @id, 3, N'Áo bột', N'Lăn gà qua trứng đánh tan rồi bột chiên xù.', 4),
    (NEWID(), @id, 4, N'Chiên', N'Chiên ngập dầu lửa vừa 8–10 phút đến khi vàng giòn, để ráo dầu và cắt khúc.', 12);
END;
GO

-- Gà nướng bơ tỏi
DECLARE @id UNIQUEIDENTIFIER = '7365a257-2d71-5db7-b49c-242e582b3ac0';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Gà nướng bơ tỏi', N'Bữa trưa', 50, N'Dễ', 95000, 3, N'Đùi gà nướng bơ tỏi vàng óng, thơm lừng, ăn kèm khoai tây hoặc salad.', N'assets/images/recipes/com_ga_hoi_an.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Đùi gà', 600, N'g'),
    (NEWID(), @id, N'Bơ lạt', 30, N'g'),
    (NEWID(), @id, N'Tỏi băm', 4, N'tép'),
    (NEWID(), @id, N'Khoai tây', 2, N'củ'),
    (NEWID(), @id, N'Rau thơm', 10, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp gà', N'Trộn bơ mềm với tỏi băm, muối, tiêu, xoa đều lên đùi gà, ướp 20 phút.', 20),
    (NEWID(), @id, 2, N'Xếp khay', N'Xếp khoai tây cắt khối cùng gà vào khay nướng.', 5),
    (NEWID(), @id, 3, N'Nướng', N'Nướng ở 200°C khoảng 30 phút, lật gà một lần cho vàng đều.', 30),
    (NEWID(), @id, 4, N'Hoàn thiện', N'Rắc rau thơm, rưới nước tiết ra từ gà lên trên.', 2);
END;
GO

-- Thịt kho tộ
DECLARE @id UNIQUEIDENTIFIER = 'ade6c333-79ad-5e79-83cb-c10041a85f1e';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Thịt kho tộ', N'Bữa tối', 60, N'Dễ', 95000, 4, N'Thịt ba chỉ kho đậm đà với nước màu, thơm mùi tiêu hành, ăn với cơm trắng cực kỳ hao cơm.', N'assets/images/recipes/thit_kho.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Thịt heo ba chỉ', 500, N'g'),
    (NEWID(), @id, N'Trứng gà', 4, N'quả'),
    (NEWID(), @id, N'Hành tím', 3, N'củ'),
    (NEWID(), @id, N'Nước mắm', 3, N'muỗng'),
    (NEWID(), @id, N'Đường', 2, N'muỗng');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Luộc sơ thịt', N'Cắt thịt ba chỉ miếng vuông, luộc sơ 3 phút rồi rửa sạch.', 6),
    (NEWID(), @id, 2, N'Làm nước màu', N'Thắng đường đến khi vàng cánh gián, cho thịt vào đảo cho săn lại.', 6),
    (NEWID(), @id, 3, N'Kho thịt', N'Thêm hành tím, nước mắm, nước dừa hoặc nước lọc ngập thịt, kho lửa nhỏ 40 phút.', 40),
    (NEWID(), @id, 4, N'Thêm trứng', N'Cho trứng luộc đã bóc vỏ vào, kho thêm 10 phút đến khi nước sánh.', 10);
END;
GO

-- Cá nướng lá chuối
DECLARE @id UNIQUEIDENTIFIER = '2c0c9066-89e5-5d04-96cf-8dd92c978711';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Cá nướng lá chuối', N'Bữa tối', 40, N'Trung bình', 110000, 3, N'Cá phi lê ướp nghệ, sả, ớt gói lá chuối nướng, giữ trọn vị ngọt và hương thơm đặc trưng.', N'assets/images/recipes/canh_chua.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Cá phi lê', 500, N'g'),
    (NEWID(), @id, N'Lá chuối', 2, N'tờ'),
    (NEWID(), @id, N'Sả', 2, N'cây'),
    (NEWID(), @id, N'Ớt', 2, N'quả'),
    (NEWID(), @id, N'Nghệ', 1, N'lát'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp cá', N'Ướp cá với sả băm, ớt, nghệ, tỏi, muối, nước mắm trong 20 phút.', 20),
    (NEWID(), @id, 2, N'Gói lá chuối', N'Trụng sơ lá chuối cho mềm, đặt cá lên và gói chặt.', 5),
    (NEWID(), @id, 3, N'Nướng', N'Nướng trên vỉ hoặc lò 200°C khoảng 15 phút, lật một lần giữa chừng.', 15),
    (NEWID(), @id, 4, N'Dọn món', N'Mở lá, rắc thêm rau thơm và dùng nóng với cơm.', 2);
END;
GO

-- Hải sản sốt cà chua
DECLARE @id UNIQUEIDENTIFIER = 'b731b1b1-ac1b-5e3f-9bca-8929e1e9af6f';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Hải sản sốt cà chua', N'Bữa tối', 30, N'Trung bình', 150000, 3, N'Mực, nghêu và tôm ninh trong sốt cà chua thơm tỏi, chấm bánh mì nóng giòn.', N'assets/images/recipes/ca_kho.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Mực ống', 200, N'g'),
    (NEWID(), @id, N'Nghêu', 300, N'g'),
    (NEWID(), @id, N'Tôm thẻ', 200, N'g'),
    (NEWID(), @id, N'Cà chua', 4, N'quả'),
    (NEWID(), @id, N'Tỏi băm', 3, N'tép'),
    (NEWID(), @id, N'Rau thơm', 15, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Sơ chế hải sản', N'Ngâm nghêu cho nhả cát, làm sạch mực và tôm, cắt mực khoanh.', 10),
    (NEWID(), @id, 2, N'Nấu sốt', N'Phi tỏi, xào cà chua băm đến nhuyễn, thêm 200ml nước, nêm muối, đường.', 8),
    (NEWID(), @id, 3, N'Thả hải sản', N'Cho nghêu vào trước, khi mở miệng thì thêm mực và tôm, nấu thêm 4–5 phút.', 7),
    (NEWID(), @id, 4, N'Hoàn thiện', N'Rắc rau thơm, dùng nóng cùng bánh mì.', 1);
END;
GO

-- Gà xào cà chua
DECLARE @id UNIQUEIDENTIFIER = '46eeee5a-a542-5661-ab8e-fc8768bf221a';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Gà xào cà chua', N'Bữa tối', 25, N'Dễ', 70000, 3, N'Gà xào cà chua chua ngọt vừa vặn, hành lá thơm, ăn với cơm nóng rất đưa cơm.', N'assets/images/recipes/rau_muong_xao.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Ức gà', 350, N'g'),
    (NEWID(), @id, N'Cà chua', 4, N'quả'),
    (NEWID(), @id, N'Hành lá', 20, N'g'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép'),
    (NEWID(), @id, N'Nước mắm', 2, N'muỗng');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp gà', N'Thái gà miếng vừa ăn, ướp tỏi, nước mắm, tiêu 10 phút.', 10),
    (NEWID(), @id, 2, N'Xào gà', N'Xào gà lửa lớn đến khi săn, vớt ra đĩa.', 5),
    (NEWID(), @id, 3, N'Xào cà chua', N'Phi tỏi, xào cà chua đến khi mềm nhưng còn nguyên hình.', 5),
    (NEWID(), @id, 4, N'Gộp lại', N'Cho gà vào đảo đều, nêm đường, muối, rắc hành lá rồi tắt bếp.', 4);
END;
GO

-- Đùi gà quay đậu Hà Lan
DECLARE @id UNIQUEIDENTIFIER = '20b0f491-94ba-53b0-a2d5-3a78b4626303';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Đùi gà quay đậu Hà Lan', N'Bữa tối', 45, N'Trung bình', 80000, 2, N'Đùi gà quay da giòn vàng, ăn cùng đậu Hà Lan xào thịt xông khói, bữa tối đầy đủ chất.', N'assets/images/recipes/banh_cuon.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Đùi gà', 2, N'cái'),
    (NEWID(), @id, N'Đậu Hà Lan', 150, N'g'),
    (NEWID(), @id, N'Thịt xông khói', 50, N'g'),
    (NEWID(), @id, N'Bơ lạt', 15, N'g'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp gà', N'Xoa muối, tiêu, tỏi và chút bơ lên đùi gà, để 20 phút.', 20),
    (NEWID(), @id, 2, N'Quay gà', N'Quay trong lò 200°C khoảng 30 phút đến khi da vàng giòn.', 30),
    (NEWID(), @id, 3, N'Xào đậu', N'Xào thịt xông khói cho ra mỡ, thêm đậu Hà Lan, nêm nhẹ.', 5),
    (NEWID(), @id, 4, N'Dọn món', N'Bày đùi gà cạnh đậu Hà Lan, rưới nước tiết gà lên.', 2);
END;
GO

-- Thịt nướng BBQ kiểu Việt
DECLARE @id UNIQUEIDENTIFIER = 'b8679838-a3cf-5abe-b819-17e5b100c6f4';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Thịt nướng BBQ kiểu Việt', N'Bữa tối', 40, N'Trung bình', 120000, 3, N'Thịt heo, xúc xích ướp sả, mật ong nướng than thơm lừng, ăn kèm rau sống và nước chấm.', N'assets/images/recipes/ga_nuong_sa_te.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Thịt heo nạc vai', 400, N'g'),
    (NEWID(), @id, N'Xúc xích', 3, N'cây'),
    (NEWID(), @id, N'Sả', 2, N'cây'),
    (NEWID(), @id, N'Mật ong', 2, N'muỗng'),
    (NEWID(), @id, N'Tỏi băm', 3, N'tép'),
    (NEWID(), @id, N'Rau sống', 100, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Ướp thịt', N'Ướp thịt thái miếng với sả, tỏi, mật ong, nước mắm và tiêu ít nhất 30 phút.', 30),
    (NEWID(), @id, 2, N'Chuẩn bị rau', N'Rửa sạch rau sống, để ráo.', 5),
    (NEWID(), @id, 3, N'Nướng', N'Nướng thịt và xúc xích trên than hoặc lò đến khi chín xém đều.', 12),
    (NEWID(), @id, 4, N'Thưởng thức', N'Dùng nóng cùng rau sống, bún hoặc cơm và nước chấm.', 2);
END;
GO

-- Đậu trắng hầm cà chua xúc xích
DECLARE @id UNIQUEIDENTIFIER = '444cd8a5-ed94-51cc-b1bb-10897206c685';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Đậu trắng hầm cà chua xúc xích', N'Bữa tối', 35, N'Dễ', 55000, 3, N'Đậu trắng mềm hầm trong sốt cà chua cùng xúc xích, ăn với khoai tây nghiền hoặc bánh mì.', N'assets/images/recipes/banh_canh.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Đậu trắng đã nấu', 300, N'g'),
    (NEWID(), @id, N'Xúc xích', 3, N'cây'),
    (NEWID(), @id, N'Cà chua', 3, N'quả'),
    (NEWID(), @id, N'Hành tây', 1, N'củ'),
    (NEWID(), @id, N'Khoai tây', 2, N'củ');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Xào hành và xúc xích', N'Phi hành tây, cho xúc xích cắt khoanh vào xào thơm.', 6),
    (NEWID(), @id, 2, N'Thêm cà chua', N'Cho cà chua băm vào xào nhuyễn, thêm 200ml nước.', 6),
    (NEWID(), @id, 3, N'Hầm đậu', N'Cho đậu trắng vào hầm lửa nhỏ 15 phút đến khi sốt sệt.', 15),
    (NEWID(), @id, 4, N'Nghiền khoai', N'Luộc và nghiền khoai tây cùng chút bơ để ăn kèm.', 8);
END;
GO

-- Đậu hũ sốt cà chua
DECLARE @id UNIQUEIDENTIFIER = 'ac4ba6a4-6305-5f42-ae05-4f645b4505a9';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Đậu hũ sốt cà chua', N'Món chay', 20, N'Rất dễ', 35000, 3, N'Đậu hũ non sốt cà chua đậm vị, thơm hành lá, món chay đơn giản ăn với cơm trắng.', N'assets/images/recipes/dau_phu_sot_ca.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Đậu hũ', 4, N'bìa'),
    (NEWID(), @id, N'Cà chua', 3, N'quả'),
    (NEWID(), @id, N'Hành lá', 20, N'g'),
    (NEWID(), @id, N'Tỏi băm', 2, N'tép'),
    (NEWID(), @id, N'Nước tương', 1, N'muỗng');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Chiên đậu hũ', N'Cắt đậu hũ miếng vuông, chiên vàng nhẹ các mặt rồi vớt ra.', 8),
    (NEWID(), @id, 2, N'Xào sốt', N'Phi tỏi, xào cà chua đến khi mềm, nêm nước tương, chút đường và muối.', 6),
    (NEWID(), @id, 3, N'Om đậu', N'Cho đậu hũ vào, om lửa nhỏ 4–5 phút cho thấm sốt.', 5),
    (NEWID(), @id, 4, N'Hoàn thiện', N'Rắc hành lá, tiêu rồi dùng nóng.', 1);
END;
GO

-- Cải xanh xào tỏi
DECLARE @id UNIQUEIDENTIFIER = '9e23e25d-83d9-5df5-9144-3782b4dc59eb';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Cải xanh xào tỏi', N'Món chay', 10, N'Rất dễ', 22000, 3, N'Cải xanh xào tỏi giòn ngọt, giữ màu xanh bắt mắt, món rau thanh đạm cho bữa cơm gia đình.', N'assets/images/recipes/banh_mi.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Cải xanh', 400, N'g'),
    (NEWID(), @id, N'Tỏi băm', 4, N'tép'),
    (NEWID(), @id, N'Dầu ăn', 2, N'muỗng'),
    (NEWID(), @id, N'Nước tương', 1, N'muỗng');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Sơ chế rau', N'Nhặt, rửa sạch cải, cắt khúc vừa ăn rồi để ráo.', 4),
    (NEWID(), @id, 2, N'Phi tỏi', N'Làm nóng dầu, phi thơm tỏi băm.', 2),
    (NEWID(), @id, 3, N'Xào rau', N'Cho cải vào xào lửa lớn 2–3 phút, nêm muối, nước tương và chút đường.', 4);
END;
GO

-- Súp nấm kem
DECLARE @id UNIQUEIDENTIFIER = '1c8c786e-c0b9-52f7-a31e-9c0891a5ed71';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @id)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@id, N'Súp nấm kem', N'Món chay', 25, N'Dễ', 45000, 2, N'Súp nấm kem béo mịn, thơm bơ và hành tây, dùng kèm bánh mì nướng giòn.', N'assets/images/recipes/goi_cuon.jpg');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @id, N'Nấm mỡ', 250, N'g'),
    (NEWID(), @id, N'Hành tây', 0.5, N'củ'),
    (NEWID(), @id, N'Sữa tươi', 250, N'ml'),
    (NEWID(), @id, N'Bơ lạt', 15, N'g'),
    (NEWID(), @id, N'Hành lá', 10, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @id, 1, N'Xào nấm', N'Thái nấm lát mỏng, phi hành tây với bơ rồi xào nấm đến khi tiết nước.', 8),
    (NEWID(), @id, 2, N'Nấu súp', N'Thêm 300ml nước, nấu sôi 8 phút rồi xay nhuyễn bằng máy xay cầm tay.', 10),
    (NEWID(), @id, 3, N'Thêm sữa', N'Đổ sữa tươi vào, đun lửa nhỏ 3–4 phút, nêm muối và tiêu.', 4),
    (NEWID(), @id, 4, N'Dọn súp', N'Múc ra tô, rắc hành lá thái nhỏ và tiêu xay.', 1);
END;
GO
