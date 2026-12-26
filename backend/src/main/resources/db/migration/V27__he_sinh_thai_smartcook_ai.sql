-- V27: Ha tang du lieu cho He sinh thai SmartCook AI:
-- 1. Quyen VIP tren tai khoan + tien trinh nguoi dung + mo khoa chu de giao dien (thay vi chi luu client).
-- 2. He thong Chu de & Bai hoc nau an + tien trinh bai hoc (FREE / CONDITION / VIP).
-- 3. Ke hoach bua an luu tru ben vung trong SQL Server + chi tiet tung bua.
-- 4. Phan loai & phan biet nguon tao (manual vs meal_plan vs recipe) cho Danh sach di cho.
-- 5. Hoi thoai SmartCook AI + Action Preview cho xac nhan & chong luu trung.
-- Bao toan 100% du lieu va bang hien co.

-- 1. Quyen VIP tren tai_khoan (Backend la nguon xac thuc duy nhat)
IF COL_LENGTH('dbo.tai_khoan', 'la_vip') IS NULL
    ALTER TABLE dbo.tai_khoan ADD la_vip BIT NOT NULL CONSTRAINT DF_tk_la_vip DEFAULT 0;
GO
IF COL_LENGTH('dbo.tai_khoan', 'vip_het_han_luc') IS NULL
    ALTER TABLE dbo.tai_khoan ADD vip_het_han_luc DATETIME2 NULL;
GO

-- 2. Nguon tao va nhom phan loai thuc pham trong danh_sach_di_cho
IF COL_LENGTH('dbo.danh_sach_di_cho', 'nguon_tao') IS NULL
    ALTER TABLE dbo.danh_sach_di_cho ADD nguon_tao NVARCHAR(30) NOT NULL CONSTRAINT DF_dc_nguon_tao DEFAULT N'manual';
GO
IF COL_LENGTH('dbo.danh_sach_di_cho', 'phan_loai') IS NULL
    ALTER TABLE dbo.danh_sach_di_cho ADD phan_loai NVARCHAR(60) NOT NULL CONSTRAINT DF_dc_phan_loai DEFAULT N'Thực phẩm khác';
GO

-- 3. Tien trinh nguoi dung & Mo khoa chu de giao dien (Backend-backed)
IF OBJECT_ID('dbo.tien_trinh_nguoi_dung', 'U') IS NULL
CREATE TABLE dbo.tien_trinh_nguoi_dung (
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    exp INT NOT NULL DEFAULT 0,
    chuoi_ngay INT NOT NULL DEFAULT 0,
    ngay_diem_danh_cuoi DATE NULL,
    diem_quiz_cao_nhat INT NOT NULL DEFAULT 0,
    so_mon_da_nau INT NOT NULL DEFAULT 0,
    so_bai_hoc_hoan_thanh INT NOT NULL DEFAULT 0,
    tong_nguyen_lieu_thu_thap INT NOT NULL DEFAULT 0,
    ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ttnd_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id) ON DELETE CASCADE
);
GO

IF OBJECT_ID('dbo.mo_khoa_chu_de_giao_dien', 'U') IS NULL
CREATE TABLE dbo.mo_khoa_chu_de_giao_dien (
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    ma_chu_de VARCHAR(40) NOT NULL,
    nguon_mo_khoa NVARCHAR(30) NOT NULL DEFAULT N'condition',
    ngay_mo_khoa DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (tai_khoan_id, ma_chu_de),
    CONSTRAINT FK_mkcd_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id) ON DELETE CASCADE
);
GO

-- 4. He thong Chu de & Bai hoc nau an co cau truc
IF OBJECT_ID('dbo.chu_de_hoc_nau_an', 'U') IS NULL
CREATE TABLE dbo.chu_de_hoc_nau_an (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    ma_chu_de VARCHAR(50) NOT NULL UNIQUE,
    ten_chu_de NVARCHAR(150) NOT NULL,
    mo_ta NVARCHAR(500) NOT NULL,
    cap_do NVARCHAR(40) NOT NULL DEFAULT N'Cơ bản',
    loai_truy_cap VARCHAR(20) NOT NULL DEFAULT 'FREE', -- FREE | CONDITION | VIP
    dieu_kien_loai VARCHAR(40) NULL, -- COMPLETED_RECIPES | COMPLETED_LESSONS | QUIZ_SCORE | HEALTH_PROFILE | USER_LEVEL | PREREQUISITE_TOPIC
    dieu_kien_gia_tri INT NOT NULL DEFAULT 0,
    chu_de_tien_quyet VARCHAR(50) NULL,
    thu_tu INT NOT NULL DEFAULT 0,
    bieu_tuong VARCHAR(40) NOT NULL DEFAULT 'book'
);
GO

IF OBJECT_ID('dbo.bai_hoc_nau_an', 'U') IS NULL
BEGIN
CREATE TABLE dbo.bai_hoc_nau_an (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    chu_de_id UNIQUEIDENTIFIER NOT NULL,
    thu_tu INT NOT NULL DEFAULT 1,
    tieu_de NVARCHAR(200) NOT NULL,
    tom_tat NVARCHAR(500) NOT NULL,
    noi_dung NVARCHAR(3000) NOT NULL,
    ky_nang NVARCHAR(120) NOT NULL,
    phut_hoc INT NOT NULL DEFAULT 10,
    exp_thuong INT NOT NULL DEFAULT 30,
    cong_thuc_lien_ket_id UNIQUEIDENTIFIER NULL,
    CONSTRAINT FK_bh_chu_de FOREIGN KEY (chu_de_id) REFERENCES dbo.chu_de_hoc_nau_an(id) ON DELETE CASCADE
);
CREATE INDEX IX_bh_chu_de ON dbo.bai_hoc_nau_an(chu_de_id, thu_tu);
END;
GO

IF OBJECT_ID('dbo.tien_trinh_bai_hoc', 'U') IS NULL
CREATE TABLE dbo.tien_trinh_bai_hoc (
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    bai_hoc_id UNIQUEIDENTIFIER NOT NULL,
    trang_thai VARCHAR(20) NOT NULL DEFAULT 'COMPLETED',
    diem_quiz INT NULL,
    ngay_hoan_thanh DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (tai_khoan_id, bai_hoc_id),
    CONSTRAINT FK_ttbh_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id) ON DELETE CASCADE,
    CONSTRAINT FK_ttbh_bai_hoc FOREIGN KEY (bai_hoc_id) REFERENCES dbo.bai_hoc_nau_an(id) ON DELETE CASCADE
);
GO

-- 5. Ke hoach bua an luu tru ben vung
IF OBJECT_ID('dbo.ke_hoach_bua_an', 'U') IS NULL
BEGIN
CREATE TABLE dbo.ke_hoach_bua_an (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    tieu_de NVARCHAR(200) NOT NULL,
    pham_vi VARCHAR(20) NOT NULL DEFAULT 'week',
    so_ngay INT NOT NULL DEFAULT 7,
    so_nguoi INT NOT NULL DEFAULT 2,
    ngan_sach INT NOT NULL DEFAULT 0,
    ngan_sach_tiet_kiem BIT NOT NULL DEFAULT 0,
    uu_tien_tu_lanh BIT NOT NULL DEFAULT 1,
    loc_gia_dinh BIT NOT NULL DEFAULT 1,
    thoi_gian_toi_da_phut INT NULL,
    muc_tieu_dinh_duong_ngay INT NULL,
    nguon_tao VARCHAR(30) NOT NULL DEFAULT 'planner',
    ma_idempotency VARCHAR(100) NULL,
    dang_su_dung BIT NOT NULL DEFAULT 1,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_khba_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id) ON DELETE CASCADE
);
CREATE INDEX IX_khba_tai_khoan ON dbo.ke_hoach_bua_an(tai_khoan_id, dang_su_dung, ngay_cap_nhat DESC);
END;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_khba_idempotency' AND object_id = OBJECT_ID('dbo.ke_hoach_bua_an'))
CREATE UNIQUE INDEX UX_khba_idempotency ON dbo.ke_hoach_bua_an(tai_khoan_id, ma_idempotency) WHERE ma_idempotency IS NOT NULL;
GO

IF OBJECT_ID('dbo.chi_tiet_ke_hoach_bua_an', 'U') IS NULL
BEGIN
CREATE TABLE dbo.chi_tiet_ke_hoach_bua_an (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    ke_hoach_id UNIQUEIDENTIFIER NOT NULL,
    thu_tu_ngay INT NOT NULL,
    ten_ngay NVARCHAR(40) NOT NULL,
    bua_an VARCHAR(20) NOT NULL,
    cong_thuc_id UNIQUEIDENTIFIER NULL,
    ten_mon NVARCHAR(200) NOT NULL,
    anh_url NVARCHAR(500) NULL,
    khau_phan INT NOT NULL DEFAULT 2,
    thoi_gian_phut INT NOT NULL DEFAULT 20,
    chi_phi INT NOT NULL DEFAULT 0,
    calo_uoc_tinh DECIMAL(8,2) NULL,
    tu_ai BIT NOT NULL DEFAULT 0,
    nguyen_lieu_json NVARCHAR(MAX) NULL,
    cac_buoc_json NVARCHAR(MAX) NULL,
    CONSTRAINT FK_ctkh_ke_hoach FOREIGN KEY (ke_hoach_id) REFERENCES dbo.ke_hoach_bua_an(id) ON DELETE CASCADE
);
CREATE INDEX IX_ctkh_ke_hoach ON dbo.chi_tiet_ke_hoach_bua_an(ke_hoach_id, thu_tu_ngay, bua_an);
END;
GO

-- 6. Phien hoi thoai AI & Tin nhan & Action Preview cho xac nhan
IF OBJECT_ID('dbo.phien_hoi_thoai_ai', 'U') IS NULL
BEGIN
CREATE TABLE dbo.phien_hoi_thoai_ai (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    tieu_de NVARCHAR(200) NOT NULL DEFAULT N'Trợ lý SmartCook AI',
    ngu_canh_cuoi_json NVARCHAR(MAX) NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    ngay_cap_nhat DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_pht_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id) ON DELETE CASCADE
);
CREATE INDEX IX_pht_tai_khoan ON dbo.phien_hoi_thoai_ai(tai_khoan_id, ngay_cap_nhat DESC);
END;
GO

IF OBJECT_ID('dbo.tin_nhan_hoi_thoai_ai', 'U') IS NULL
BEGIN
CREATE TABLE dbo.tin_nhan_hoi_thoai_ai (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    phien_id UNIQUEIDENTIFIER NOT NULL,
    vai_tro VARCHAR(20) NOT NULL, -- user | assistant
    intent VARCHAR(60) NULL,
    noi_dung NVARCHAR(MAX) NOT NULL,
    noi_dung_giau NVARCHAR(MAX) NULL,
    hanh_dong_id UNIQUEIDENTIFIER NULL,
    metadata_json NVARCHAR(MAX) NULL,
    ngay_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_tmht_phien FOREIGN KEY (phien_id) REFERENCES dbo.phien_hoi_thoai_ai(id) ON DELETE CASCADE
);
CREATE INDEX IX_tmht_phien ON dbo.tin_nhan_hoi_thoai_ai(phien_id, ngay_tao ASC);
END;
GO

IF OBJECT_ID('dbo.hanh_dong_ai_cho_xac_nhan', 'U') IS NULL
BEGIN
CREATE TABLE dbo.hanh_dong_ai_cho_xac_nhan (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    tai_khoan_id UNIQUEIDENTIFIER NOT NULL,
    phien_id UNIQUEIDENTIFIER NULL,
    loai_hanh_dong VARCHAR(50) NOT NULL,
    tieu_de NVARCHAR(200) NOT NULL,
    tom_tat NVARCHAR(500) NOT NULL,
    du_lieu_json NVARCHAR(MAX) NOT NULL,
    trang_thai VARCHAR(30) NOT NULL DEFAULT 'PENDING_CONFIRMATION', -- PENDING_CONFIRMATION | CONFIRMED | CANCELLED | EXPIRED | FAILED
    ket_qua_json NVARCHAR(MAX) NULL,
    loi_nhan NVARCHAR(500) NULL,
    thoi_diem_tao DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    thoi_diem_het_han DATETIME2 NOT NULL,
    thoi_diem_xu_ly DATETIME2 NULL,
    CONSTRAINT FK_hdai_tai_khoan FOREIGN KEY (tai_khoan_id) REFERENCES dbo.tai_khoan(id) ON DELETE CASCADE
);
CREATE INDEX IX_hdai_tai_khoan ON dbo.hanh_dong_ai_cho_xac_nhan(tai_khoan_id, trang_thai, thoi_diem_tao DESC);
END;
GO

-- 7. Du lieu mau: 6 chu de hoc nau an (FREE, CONDITION, VIP) + 18 bai hoc thuc te
IF NOT EXISTS (SELECT 1 FROM dbo.chu_de_hoc_nau_an WHERE ma_chu_de = 'basic_prep')
BEGIN
    DECLARE @t1 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.chu_de_hoc_nau_an (id, ma_chu_de, ten_chu_de, mo_ta, cap_do, loai_truy_cap, dieu_kien_loai, dieu_kien_gia_tri, thu_tu, bieu_tuong)
    VALUES (@t1, 'basic_prep', N'Nền tảng sơ chế & Dao bếp', N'Làm chủ kỹ năng dùng dao an toàn, rửa và bảo quản rau củ, pha gia vị cơ bản.', N'Cơ bản', 'FREE', NULL, 0, 1, 'book');

    INSERT INTO dbo.bai_hoc_nau_an (id, chu_de_id, thu_tu, tieu_de, tom_tat, noi_dung, ky_nang, phut_hoc, exp_thuong) VALUES
    (NEWID(), @t1, 1, N'Kỹ thuật cầm dao & cắt thái an toàn', N'Tư thế tay vuốt mèo và phân biệt thái lát, thái hạt lựu, băm nhuyễn.', N'Luôn giữ đầu ngón tay thu vào trong như hình vuốt mèo để bảo vệ khớp tay. Dùng thớt sạch riêng cho đồ sống và đồ chín để tránh nhiễm chéo vi khuẩn.', N'Kỹ thuật dao', 8, 30),
    (NEWID(), @t1, 2, N'Sơ chế rau củ & khử tanh thịt cá', N'Ngâm rửa đúng cách giúp giữ vitamin và khử mùi tanh tự nhiên bằng gừng, muối.', N'Rau lá chỉ rửa nhẹ tay, không vò nát trước khi nấu. Cá và thịt rửa nhanh bằng nước muối pha loãng cùng vài lát gừng tươi để khử mùi tanh mà không làm mất vị ngọt.', N'Sơ chế nguyên liệu', 10, 30),
    (NEWID(), @t1, 3, N'Kiểm soát nhiệt & nêm nếm cơ bản', N'Phân biệt lửa lớn, lửa vừa, lửa liu riu và thứ tự nêm nước mắm, muối, đường.', N'Khi xào rau xanh cần lửa lớn và đảo nhanh tay để rau giòn không ra nước. Nước mắm nên cho ở cuối quá trình nấu canh để giữ hương thơm và tránh vị gắt.', N'Điều chỉnh nhiệt', 10, 35);
END;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.chu_de_hoc_nau_an WHERE ma_chu_de = 'family_meals')
BEGIN
    DECLARE @t2 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.chu_de_hoc_nau_an (id, ma_chu_de, ten_chu_de, mo_ta, cap_do, loai_truy_cap, dieu_kien_loai, dieu_kien_gia_tri, thu_tu, bieu_tuong)
    VALUES (@t2, 'family_meals', N'Món ăn gia đình hằng ngày', N'Cân đối bữa cơm Việt 3 món: canh thanh mát, món mặn đậm đà và món xào giòn ngon.', N'Cơ bản', 'CONDITION', 'COMPLETED_RECIPES', 2, 2, 'chef');

    INSERT INTO dbo.bai_hoc_nau_an (id, chu_de_id, thu_tu, tieu_de, tom_tat, noi_dung, ky_nang, phut_hoc, exp_thuong) VALUES
    (NEWID(), @t2, 1, N'Nghệ thuật thắng nước màu & kho thịt mềm', N'Thắng đường màu cánh gián đẹp mắt, không đắng, thịt kho thấm vị mềm mọng.', N'Đun đường ở lửa nhỏ không khuấy mạnh khi đường mới tan, hạ lửa ngay khi chuyển sang nâu hổ phách và thêm nước ấm. Kho thịt lửa nhỏ liu riu giúp sợi cơ mềm mà không khô xác.', N'Kho rim', 12, 40),
    (NEWID(), @t2, 2, N'Nấu nước canh trong & ngọt tự nhiên', N'Hớt bọt đúng thời điểm và tận dụng rau củ tạo vị ngọt thanh không cần nhiều bột ngọt.', N'Đun sôi nhẹ nước dùng rồi hớt bọt ngay trước khi thả rau củ. Rau lá như cải thìa, rau ngót chỉ nấu 2–3 phút sau khi nước sôi lại để giữ màu xanh đẹp.', N'Nấu canh', 10, 35),
    (NEWID(), @t2, 3, N'Xào giòn rau xanh không bị thâm nước', N'Chần sơ, để ráo và đảo nhanh trên chảo nóng dầu vừa đủ.', N'Rau cần ráo nước hoàn toàn trước khi cho vào chảo. Chảo thật nóng, cho tỏi phi dậy mùi rồi thả rau đảo liên tục khoảng 90 giây là đạt độ giòn ngọt.', N'Chiên xào', 8, 35);
END;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.chu_de_hoc_nau_an WHERE ma_chu_de = 'plant_based')
BEGIN
    DECLARE @t3 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.chu_de_hoc_nau_an (id, ma_chu_de, ten_chu_de, mo_ta, cap_do, loai_truy_cap, dieu_kien_loai, dieu_kien_gia_tri, chu_de_tien_quyet, thu_tu, bieu_tuong)
    VALUES (@t3, 'plant_based', N'Món chay thanh đạm & Rau củ', N'Khám phá nguồn đạm thực vật từ đậu hũ, nấm và cách nấu nước dùng rau củ ngọt thanh.', N'Trung cấp', 'CONDITION', 'PREREQUISITE_TOPIC', 1, 'basic_prep', 3, 'leaf');

    INSERT INTO dbo.bai_hoc_nau_an (id, chu_de_id, thu_tu, tieu_de, tom_tat, noi_dung, ky_nang, phut_hoc, exp_thuong) VALUES
    (NEWID(), @t3, 1, N'Nước dùng rau củ (Dashi chay) ngọt thanh', N'Kết hợp củ cải trắng, cà rốt, bắp ngọt và nấm hương tạo nền canh đậm đà.', N'Hầm nhẹ củ cải, cà rốt, lõi ngô trong 30 phút với lửa liu riu; không đậy nắp quá kín và không đun sôi bùng để nước dùng trong vắt và thơm dịu.', N'Nước dùng chay', 12, 40),
    (NEWID(), @t3, 2, N'Chế biến đậu hũ giòn ngoài mềm trong', N'Thấm khô nước trước khi áp chảo để không bắn dầu và giữ form miếng đậu.', N'Dùng khăn giấy bếp ép nhẹ đậu hũ 5 phút trước khi chiên/áp chảo ít dầu. Khi sốt cà chua, chỉ rim 3–4 phút cho bề mặt thấm sốt.', N'Đạm thực vật', 10, 35),
    (NEWID(), @t3, 3, N'Xào nấm săn ngọt không ra nước', N'Không rửa ngâm nấm quá lâu; làm nóng chảo trước khi đảo nấm.', N'Lau hoặc rửa nhanh nấm dưới vòi nước rồi thấm ráo. Áp chảo nấm ở lửa vừa cao trước khi thêm gia vị mặn để nấm không tiết nước và giữ trọn vị umami.', N'Xử lý nấm', 9, 40);
END;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.chu_de_hoc_nau_an WHERE ma_chu_de = 'bakery_craft')
BEGIN
    DECLARE @t4 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.chu_de_hoc_nau_an (id, ma_chu_de, ten_chu_de, mo_ta, cap_do, loai_truy_cap, dieu_kien_loai, dieu_kien_gia_tri, thu_tu, bieu_tuong)
    VALUES (@t4, 'bakery_craft', N'Kỹ thuật làm bánh cơ bản', N'Hiểu tỉ lệ bột – lỏng – nở, đánh bông trứng và xử lý sự cố bánh không nở hoặc khô.', N'Trung cấp', 'CONDITION', 'QUIZ_SCORE', 70, 4, 'sparkle');

    INSERT INTO dbo.bai_hoc_nau_an (id, chu_de_id, thu_tu, tieu_de, tom_tat, noi_dung, ky_nang, phut_hoc, exp_thuong) VALUES
    (NEWID(), @t4, 1, N'Kỹ thuật đánh bông trứng & trộn bột Fold', N'Giữ bọt khí mịn giúp bánh bông lan, pancake xốp nhẹ tự nhiên.', N'Tô đánh lòng trắng phải hoàn toàn khô, không dính dầu mỡ hoặc lòng đỏ. Khi trộn với bột, dùng kỹ thuật hất từ đáy tô lên (fold) theo một chiều nhẹ nhàng.', N'Đánh bông & Fold', 12, 45),
    (NEWID(), @t4, 2, N'Cân đong chuẩn & nhận biết nhiệt lò / chảo', N'Sai lệch tỉ lệ nước bột là nguyên nhân chính khiến bánh chai cứng hoặc xẹp.', N'Ưu tiên cân bằng gram khi làm bánh. Với pancake trên chảo chống dính, thử độ nóng bằng vài giọt nước trước khi múc bột, lật mặt ngay khi bọt khí nổ đều trên mặt.', N'Cân đong & Nhiệt độ', 10, 40),
    (NEWID(), @t4, 3, N'Khắc phục lỗi bánh không nở hoặc sụt mặt', N'Kiểm tra hạn bột nở, độ tươi trứng và tránh mở lò quá sớm.', N'Bột nở (baking powder) quá hạn mất tác dụng tạo khí CO2. Không mở cửa lò nướng trước 2/3 thời gian nướng để tránh sụt nhiệt làm xẹp kết cấu bánh.', N'Sửa lỗi bánh', 11, 45);
END;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.chu_de_hoc_nau_an WHERE ma_chu_de = 'healthy_nutrition')
BEGIN
    DECLARE @t5 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.chu_de_hoc_nau_an (id, ma_chu_de, ten_chu_de, mo_ta, cap_do, loai_truy_cap, dieu_kien_loai, dieu_kien_gia_tri, thu_tu, bieu_tuong)
    VALUES (@t5, 'healthy_nutrition', N'Dinh dưỡng & Cơm nhà Healthy', N'Thiết kế bữa ăn cân bằng Protein – Carb – Chất béo tốt, ít dầu, kiểm soát muối và đường.', N'Trung cấp', 'CONDITION', 'HEALTH_PROFILE', 1, 5, 'heart');

    INSERT INTO dbo.bai_hoc_nau_an (id, chu_de_id, thu_tu, tieu_de, tom_tat, noi_dung, ky_nang, phut_hoc, exp_thuong) VALUES
    (NEWID(), @t5, 1, N'Quy tắc đĩa ăn cân bằng (Healthy Plate)', N'1/2 đĩa rau củ nhiều màu, 1/4 đạm nạc và 1/4 tinh bột hấp thu chậm.', N'Chia đĩa ăn hợp lý giúp ổn định đường huyết, no lâu và dễ kiểm soát tổng calo ngày mà không cần nhịn ăn cực đoan.', N'Cân bằng đĩa ăn', 10, 40),
    (NEWID(), @t5, 2, N'Thay thế gia vị & giảm dầu thông minh', N'Áp chảo chống dính, hấp, nướng giấy bạc thay cho chiên ngập dầu.', N'Một muỗng canh dầu ăn (~15ml) cung cấp khoảng 120–130 kcal. Dùng chảo chống dính tốt, nồi chiên không dầu hoặc hấp gừng hành giúp giữ hương vị mà giảm 40–60% chất béo thừa.', N'Giảm dầu muối', 10, 40),
    (NEWID(), @t5, 3, N'An toàn thực phẩm & đọc nhãn dinh dưỡng', N'Kiểm tra nhiệt độ tâm an toàn cho thịt gia cầm/thịt xay và bảo quản thực phẩm thừa.', N'Thịt gia cầm nên nấu chín kỹ hoàn toàn (nhiệt độ tâm khuyến nghị từ 74°C trở lên), thức ăn chín không để quá 2 giờ ở nhiệt độ phòng và bảo quản lạnh tối đa 1–2 ngày.', N'An toàn thực phẩm', 10, 45);
END;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.chu_de_hoc_nau_an WHERE ma_chu_de = 'vip_master_chef')
BEGIN
    DECLARE @t6 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.chu_de_hoc_nau_an (id, ma_chu_de, ten_chu_de, mo_ta, cap_do, loai_truy_cap, dieu_kien_loai, dieu_kien_gia_tri, thu_tu, bieu_tuong)
    VALUES (@t6, 'vip_master_chef', N'Đầu bếp nâng cao & Món Âu VIP', N'Chủ đề VIP chuyên sâu về kỹ thuật áp chảo chuẩn nhiệt, sốt nhũ tương cổ điển và trình bày món Âu.', N'Nâng cao', 'VIP', 'VIP_MEMBERSHIP', 1, 6, 'crown');

    INSERT INTO dbo.bai_hoc_nau_an (id, chu_de_id, thu_tu, tieu_de, tom_tat, noi_dung, ky_nang, phut_hoc, exp_thuong) VALUES
    (NEWID(), @t6, 1, N'Phản ứng Maillard & Áp chảo chuẩn nhiệt độ', N'Làm khô bề mặt cá hồi/thịt bò để tạo lớp vỏ vàng nâu thơm phức.', N'Nước trên bề mặt thực phẩm hấp thụ nhiệt và cản trở phản ứng Maillard. Thấm thật khô cá hồi trước khi áp chảo mặt da giúp lớp da giòn rụm mà bên trong vẫn mọng ẩm.', N'Áp chảo nâng cao', 15, 60),
    (NEWID(), @t6, 2, N'Sốt nhũ tương & Deglaze chảo chuyên nghiệp', N'Tận dụng lớp cặn thơm dưới đáy chảo tạo sốt bóng mượt không tách dầu.', N'Sau khi áp chảo, hạ lửa nhỏ, thêm nước dùng hoặc nước cốt chanh để hòa tan phần tinh túy bám đáy chảo, khuấy bơ lạnh từng chút để tạo độ sánh nhũ tương.', N'Kỹ thuật sốt', 15, 60),
    (NEWID(), @t6, 3, N'Cân bằng hương vị Umami – Chua – Béo & Plating', N'Cách dùng chanh, thảo mộc tươi và bố cục đĩa hài hòa như nhà hàng.', N'Một vài giọt acid tươi (chanh/giấm) ở cuối món ăn giúp cân bằng độ béo ngậy và làm bật hương vị nguyên bản. Trình bày theo chiều cao và giữ khoảng thở trên đĩa trắng.', N'Trình bày món ăn', 12, 60);
END;
GO
