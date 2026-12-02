-- V3: Du lieu mau khoi tao cho SmartCook

-- 1. Cong thuc Ca hoi sot mat ong
DECLARE @r1 UNIQUEIDENTIFIER = '11111111-1111-1111-1111-111111111111';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @r1)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@r1, N'Cá hồi sốt mật ong', N'Bữa tối', 25, N'Dễ', 68000, 2, N'Cá hồi áp chảo vàng nhẹ, phủ sốt mật ong thơm dịu, ăn kèm rau xanh và cơm nóng.', N'assets/images/food_hero.png');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @r1, N'Cá hồi fillet', 300, N'g'),
    (NEWID(), @r1, N'Mật ong nguyên chất', 2, N'muỗng'),
    (NEWID(), @r1, N'Tỏi băm', 2, N'tép'),
    (NEWID(), @r1, N'Chanh vàng', 0.5, N'quả'),
    (NEWID(), @r1, N'Rau bina hoặc xà lách', 100, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @r1, 1, N'Sơ chế cá hồi', N'Rửa nhẹ cá hồi với nước muối loãng, dùng khăn giấy bếp thấm thật khô hai mặt. Ướp nhẹ với một chút muối hồng và tiêu đen xay.', 5),
    (NEWID(), @r1, 2, N'Pha sốt mật ong chanh', N'Khuấy đều 2 muỗng mật ong, 1 muỗng nước cốt chanh, 1 muỗng nước tương và tỏi băm nhuyễn trong chén nhỏ.', 3),
    (NEWID(), @r1, 3, N'Áp chảo cá hồi', N'Làm nóng chảo chống dính với 1 muỗng dầu ô liu. Đặt mặt da xuống áp chảo lửa vừa trong 3-4 phút đến khi vàng giòn, lật mặt còn lại nấu thêm 2 phút.', 6),
    (NEWID(), @r1, 4, N'Rim sốt mật ong', N'Hạ nhỏ lửa, rưới phần sốt mật ong vào chảo. Đảo nhẹ chảo để sốt sánh lại và áo đều quanh miếng cá hồi trong khoảng 1-2 phút.', 3),
    (NEWID(), @r1, 5, N'Bày trí và thưởng thức', N'Dọn cá hồi ra đĩa cùng rau xanh, rắc thêm chút hành lá hoặc hạt mè rang. Dùng kèm cơm trắng khi còn nóng.', 2);
END;

-- 2. Cong thuc Bun ga tron thanh mat
DECLARE @r2 UNIQUEIDENTIFIER = '22222222-2222-2222-2222-222222222222';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @r2)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@r2, N'Bún gà trộn thanh mát', N'Bữa trưa', 20, N'Dễ', 42000, 2, N'Món trộn thanh nhẹ giải nhiệt với thịt gà xé mềm ngọt, rau thơm giòn và nước mắm chua ngọt đậm đà.', N'assets/images/food_hero.png');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @r2, N'Ức gà tươi', 250, N'g'),
    (NEWID(), @r2, N'Bún tươi', 300, N'g'),
    (NEWID(), @r2, N'Dưa leo', 1, N'quả'),
    (NEWID(), @r2, N'Rau thơm các loại', 50, N'g'),
    (NEWID(), @r2, N'Đậu phộng rang', 20, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @r2, 1, N'Luộc và xé gà', N'Luộc ức gà chín tới cùng vài lát gừng để khử mùi, vớt ra ngâm nước lạnh cho thịt săn lại rồi xé sợi vừa ăn.', 10),
    (NEWID(), @r2, 2, N'Chuẩn bị rau ăn kèm', N'Rửa sạch dưa leo thái lát mỏng, rau thơm nhặt sạch để ráo nước.', 5),
    (NEWID(), @r2, 3, N'Pha nước sốt trộn', N'Pha nước mắm, đường, tỏi ớt băm và nước cốt chanh theo tỉ lệ 2:2:1:1 tạo vị chua ngọt hài hòa.', 3),
    (NEWID(), @r2, 4, N'Trộn bún và hoàn thành', N'Xếp bún vào tô, thêm gà xé, dưa leo, rau thơm, rắc đậu phộng rang và rưới nước sốt lên trên khi dùng.', 2);
END;

-- 3. Cong thuc Canh bi xanh nau tom
DECLARE @r3 UNIQUEIDENTIFIER = '33333333-3333-3333-3333-333333333333';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @r3)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@r3, N'Canh bí xanh nấu tôm', N'Bữa tối', 18, N'Rất dễ', 35000, 3, N'Canh bí xanh nấu tôm ngọt thanh tự nhiên, thanh nhiệt cơ thể, phù hợp mọi lứa tuổi trong gia đình.', N'assets/images/food_hero.png');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @r3, N'Bí xanh', 400, N'g'),
    (NEWID(), @r3, N'Tôm thẻ tươi', 150, N'g'),
    (NEWID(), @r3, N'Hành lá & ngò gai', 20, N'g');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @r3, 1, N'Sơ chế nguyên liệu', N'Bí xanh gọt vỏ, bỏ ruột, rửa sạch và thái lát mỏng vừa ăn. Tôm bóc vỏ, rút chỉ lưng rồi giã giập nhẹ cùng đầu hành lá và xíu hạt nêm.', 6),
    (NEWID(), @r3, 2, N'Xào săn tôm', N'Phi thơm chút hành tím, cho tôm vào xào nhanh 1 phút cho thịt tôm săn và dậy mùi thơm.', 2),
    (NEWID(), @r3, 3, N'Nấu canh', N'Thêm 700ml nước đun sôi, cho bí xanh vào nấu chín tới trong 4-5 phút. Nêm gia vị vừa miệng.', 5),
    (NEWID(), @r3, 4, N'Hoàn tất', N'Tắt bếp, rắc hành lá, ngò gai thái nhỏ và chút tiêu xay. Múc ra tô dùng nóng.', 2);
END;

-- 4. Cong thuc Salad bo trung long dao
DECLARE @r4 UNIQUEIDENTIFIER = '44444444-4444-4444-4444-444444444444';
IF NOT EXISTS (SELECT 1 FROM cong_thuc WHERE id = @r4)
BEGIN
    INSERT INTO cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@r4, N'Salad bơ trứng lòng đào', N'Món chay', 12, N'Rất dễ', 39000, 1, N'Salad tươi mát nhiều vitamin với bơ sáp béo bùi, trứng gà luộc lòng đào mềm ngậy và sốt chanh mật ong.', N'assets/images/food_hero.png');

    INSERT INTO nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @r4, N'Bơ sáp chín', 1, N'quả'),
    (NEWID(), @r4, N'Trứng gà', 1, N'quả'),
    (NEWID(), @r4, N'Xà lách Romaine', 100, N'g'),
    (NEWID(), @r4, N'Cà chua bi', 5, N'quả');

    INSERT INTO buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @r4, 1, N'Luộc trứng lòng đào', N'Đun sôi nước, thả trứng gà vào luộc đúng 6 phút 30 giây rồi vớt ngay ra bát nước đá để dễ bóc vỏ.', 7),
    (NEWID(), @r4, 2, N'Cắt rau củ quả', N'Xà lách cắt khúc vừa ăn, cà chua bi bổ đôi, bơ lột vỏ cắt miếng vuông đẹp mắt.', 3),
    (NEWID(), @r4, 3, N'Trộn sốt dầu giấm', N'Trộn đều dầu ô liu, giấm táo, mật ong và muối tiêu.', 2),
    (NEWID(), @r4, 4, N'Hoàn thành đĩa salad', N'Xếp xà lách, cà chua, bơ ra đĩa, đặt trứng bổ đôi ở giữa và rưới đều sốt trước khi thưởng thức.', 1);
END;
