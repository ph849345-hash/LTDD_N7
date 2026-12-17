-- V18: Cap nhat anh chuan xac cho cac mon an Viet Nam va bo sung cac mon Canh can o (tan o / cai cuc)

-- 1. Sua lai duong dan anh dung cho cac mon bi lech anh hoac dang dung anh mac dinh food_hero.png
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/real_bun_dau_chay.jpg' WHERE ten_mon = N'Bún Đậu Chay Thanh Đạm';
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/real_bun_dau.jpg' WHERE ten_mon LIKE N'Bún Đậu%' AND ten_mon <> N'Bún Đậu Chay Thanh Đạm';
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/real_bun_ga_tron.jpg' WHERE ten_mon = N'Bún gà trộn thanh mát';
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg' WHERE ten_mon = N'Cá hồi sốt mật ong';
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/real_canh_bi_xanh.jpg' WHERE ten_mon = N'Canh bí xanh nấu tôm';
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/canh_bi_nau_tom.jpg' WHERE ten_mon LIKE N'Canh bí đỏ%';
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/real_cai_xanh_xao.jpg' WHERE ten_mon = N'Cải xanh xào tỏi';
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/real_com_ga_nuong.jpg' WHERE ten_mon = N'Cơm gà nướng chanh';
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/real_sup_nam.jpg' WHERE ten_mon = N'Súp nấm kem';
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/chao_ga.jpg' WHERE ten_mon LIKE N'Cháo cá%';
UPDATE dbo.cong_thuc SET anh_url = N'assets/images/recipes/ca_tim_nuong.jpg' WHERE ten_mon = N'Bánh mì thịt nướng rau củ';
GO

-- 2. Bo sung 3 mon Canh can o (tan o / cai cuc) pho bien trong bua com gia dinh Viet Nam

-- 2.1. Canh can o nau thit bam
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Canh cần ô nấu thịt bằm')
BEGIN
    DECLARE @c1 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@c1, N'Canh cần ô nấu thịt bằm', N'Bữa tối', 15, 5, N'Dễ', 35000, 3,
            N'Món canh gia đình thanh mát, thơm dịu mùi rau cần ô (tần ô) nấu cùng thịt heo bằm ngọt nước và vài lát gừng ấm bụng, hợp cho cả trẻ em, người lớn tuổi và phụ nữ mang thai.',
            N'assets/images/recipes/real_canh_can_o.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @c1, N'Rau cần ô (tần ô)', 1, N'bó'),
    (NEWID(), @c1, N'Thịt heo băm', 150, N'g'),
    (NEWID(), @c1, N'Gừng tươi', 1, N'nhánh'),
    (NEWID(), @c1, N'Hành tím', 2, N'củ'),
    (NEWID(), @c1, N'Hạt nêm & tiêu xay', 1, N'muỗng');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @c1, 1, N'Sơ chế rau cần ô và ướp thịt', N'Nhặt sạch rau cần ô (tần ô), rửa nhiều lần nước sạch và cắt khúc vừa ăn. Ướp thịt heo băm với chút hành tím băm, hạt nêm và tiêu xay trong 5 phút.', 5),
    (NEWID(), @c1, 2, N'Nấu nước dùng thịt bằm', N'Phi thơm hành tím với chút dầu ăn, xào sơ thịt băm rồi đổ 800ml nước sôi cùng vài lát gừng đập dập, hớt bọt cho nước dùng trong.', 6),
    (NEWID(), @c1, 3, N'Cho rau cần ô và hoàn thành', N'Nêm nếm vừa miệng, thả rau cần ô vào trụng chín tới khoảng 1-2 phút cho rau giữ màu xanh giòn rồi tắt bếp múc ra tô dùng nóng.', 4);
END;
GO

-- 2.2. Canh can o ca thac lac
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Canh cần ô cá thác lác')
BEGIN
    DECLARE @c2 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@c2, N'Canh cần ô cá thác lác', N'Bữa trưa', 20, 8, N'Dễ', 48000, 3,
            N'Chả cá thác lác quết dai giòn nấu cùng rau cần ô xanh mướt thơm nức mùi gừng, ít dầu mỡ và giàu đạm.',
            N'assets/images/recipes/real_canh_can_o_ca.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @c2, N'Rau cần ô (tần ô)', 1, N'bó'),
    (NEWID(), @c2, N'Chả cá thác lác', 200, N'g'),
    (NEWID(), @c2, N'Gừng tươi', 1, N'nhánh'),
    (NEWID(), @c2, N'Hành lá', 20, N'g'),
    (NEWID(), @c2, N'Nước mắm & tiêu xay', 1, N'muỗng');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @c2, 1, N'Quết chả cá và rửa rau', N'Quết chả cá thác lác với đầu hành băm, chút hạt nêm và tiêu xay cho thật dai. Rửa sạch rau cần ô cắt khúc.', 8),
    (NEWID(), @c2, 2, N'Nấu nước canh cá', N'Đun sôi 900ml nước với vài lát gừng sợi, dùng muỗng múc từng viên chả cá thả vào nồi nấu 6 phút đến khi cá nổi lên.', 8),
    (NEWID(), @c2, 3, N'Thêm rau cần ô', N'Nêm gia vị vừa ăn, cho rau cần ô vào đảo nhẹ 1 phút rồi tắt bếp, rắc thêm hành lá tiêu xay.', 4);
END;
GO

-- 2.3. Canh can o dau hu nam chay
IF NOT EXISTS (SELECT 1 FROM dbo.cong_thuc WHERE ten_mon = N'Canh cần ô đậu hũ nấm chay')
BEGIN
    DECLARE @c3 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.cong_thuc (id, ten_mon, danh_muc, thoi_gian_phut, thoi_gian_chuan_bi_phut, do_kho, chi_phi, khau_phan, mo_ta, anh_url)
    VALUES (@c3, N'Canh cần ô đậu hũ nấm chay', N'Món chay', 15, 5, N'Dễ', 28000, 2,
            N'Món canh chay thanh đạm, ít dầu mỡ với rau cần ô tươi, đậu hũ non mềm mịn và nấm rơm ngọt tự nhiên.',
            N'assets/images/recipes/real_canh_can_o_chay.jpg');

    INSERT INTO dbo.nguyen_lieu_cong_thuc (id, cong_thuc_id, ten_nguyen_lieu, so_luong, don_vi) VALUES
    (NEWID(), @c3, N'Rau cần ô (tần ô)', 1, N'bó'),
    (NEWID(), @c3, N'Đậu hũ non', 200, N'g'),
    (NEWID(), @c3, N'Nấm rơm', 100, N'g'),
    (NEWID(), @c3, N'Gừng lát', 1, N'nhánh'),
    (NEWID(), @c3, N'Hạt nêm chay', 1, N'muỗng');

    INSERT INTO dbo.buoc_nau (id, cong_thuc_id, so_thu_tu, tieu_de, noi_dung, phut_thuc_hien) VALUES
    (NEWID(), @c3, 1, N'Sơ chế nguyên liệu chay', N'Rửa sạch rau cần ô cắt khúc, nấm rơm rửa nước muối loãng bổ đôi, đậu hũ non cắt khối vuông vừa ăn.', 5),
    (NEWID(), @c3, 2, N'Nấu nước dùng nấm đậu hũ', N'Đun sôi 750ml nước cùng gừng lát và nấm rơm trong 5 phút cho ngọt nước, nêm hạt nêm chay rồi nhẹ tay thả đậu hũ non vào.', 6),
    (NEWID(), @c3, 3, N'Thả rau cần ô và thưởng thức', N'Cho rau cần ô vào nồi canh đun sôi lại 1 phút rồi tắt bếp để giữ trọn hương thơm và vitamin.', 4);
END;
GO
