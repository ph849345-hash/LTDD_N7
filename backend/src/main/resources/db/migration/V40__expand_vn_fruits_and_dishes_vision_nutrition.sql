-- Bổ sung kho trái cây nhiệt đới, rau củ và món ăn Việt Nam phổ biến
-- giúp AI Camera nhận diện hoa quả/món ăn & tra cứu chuẩn dinh dưỡng chính xác hơn.

DECLARE @MoreVisionFoods TABLE (
    ten_vi NVARCHAR(150),
    ten_en NVARCHAR(150),
    ten_chuan_hoa NVARCHAR(150),
    nhom NVARCHAR(60),
    trang_thai NVARCHAR(20),
    don_vi NVARCHAR(30),
    khau_phan_g DECIMAL(8,2),
    calo DECIMAL(8,2),
    protein DECIMAL(8,2),
    carb DECIMAL(8,2),
    beo DECIMAL(8,2),
    xo DECIMAL(8,2),
    duong DECIMAL(8,2),
    natri DECIMAL(9,2),
    ma_usda NVARCHAR(50),
    tu_khoa NVARCHAR(500)
);

INSERT INTO @MoreVisionFoods VALUES
-- TRAI CAY VIET NAM & NHAP KHAU PHU HOP NHAN DIEN ANH
(N'Sầu riêng', N'Durian, raw or frozen', N'sau rieng', N'Trái cây', N'song', N'g', 150, 147, 1.5, 27.1, 5.3, 3.8, 19.0, 2, N'FDC-168192', N'sau rieng,sau rieng ri6,sau rieng monthong,mui sau rieng'),
(N'Mít', N'Jackfruit, raw', N'mit', N'Trái cây', N'song', N'g', 150, 95, 1.7, 23.3, 0.6, 1.5, 19.1, 2, N'FDC-174687', N'mit,mit to nu,mit thai,mui mit'),
(N'Chôm chôm', N'Rambutan, fresh', N'chom chom', N'Trái cây', N'song', N'g', 150, 82, 0.7, 20.9, 0.2, 0.9, 17.0, 11, N'FDC-168199', N'chom chom,chom chom nhan,chom chom thai'),
(N'Nhãn', N'Longans, raw', N'nhan', N'Trái cây', N'song', N'g', 150, 60, 1.3, 15.1, 0.1, 1.1, 13.5, 0, N'FDC-169908', N'nhan,qua nhan,nhan long,nhan xuong'),
(N'Vải thiều', N'Lychees / Litchis, raw', N'vai thieu', N'Trái cây', N'song', N'g', 150, 66, 0.8, 16.5, 0.4, 1.3, 15.2, 1, N'FDC-169086', N'vai,vai thieu,trai vai'),
(N'Măng cụt', N'Mangosteen, fresh', N'mang cut', N'Trái cây', N'song', N'quả', 90, 73, 0.4, 17.9, 0.6, 1.8, 14.5, 7, N'FDC-168203', N'mang cut,qua mang cut'),
(N'Đu đủ', N'Papayas, raw', N'du du', N'Trái cây', N'song', N'g', 200, 43, 0.5, 10.8, 0.3, 1.7, 7.8, 8, N'FDC-169926', N'du du,du du chin,du du xanh'),
(N'Lê', N'Pears, raw', N'le', N'Trái cây', N'song', N'quả', 180, 57, 0.4, 15.2, 0.1, 3.1, 9.8, 1, N'FDC-169118', N'le,qua le,le han quoc,le duong'),
(N'Lựu', N'Pomegranates, raw', N'luu', N'Trái cây', N'song', N'quả', 180, 83, 1.7, 18.7, 1.2, 4.0, 13.7, 3, N'FDC-169134', N'luu,qua luu,thach luu'),
(N'Kiwi', N'Kiwifruit, green, raw', N'kiwi', N'Trái cây', N'song', N'quả', 85, 61, 1.1, 14.7, 0.5, 3.0, 9.0, 3, N'FDC-168153', N'kiwi,kiwi xanh,kiwi vang'),
(N'Mận Hà Nội / Roi', N'Plums / Java apple (Wax apple), raw', N'man roi', N'Trái cây', N'song', N'g', 150, 46, 0.7, 11.4, 0.3, 1.4, 9.9, 0, N'FDC-169949', N'man,man ha noi,man hau,qua roi,man do'),
(N'Vú sữa', N'Star apple (Vu sua), fresh', N'vu sua', N'Trái cây', N'song', N'quả', 180, 67, 1.0, 15.3, 0.7, 3.3, 11.2, 4, N'VN-VU-SUA', N'vu sua,vu sua lo ren'),
(N'Mãng cầu / Na', N'Soursop / Sugar-apple (Custard apple), raw', N'mang cau na', N'Trái cây', N'song', N'quả', 180, 75, 1.4, 19.0, 0.3, 3.3, 15.0, 14, N'FDC-167761', N'mang cau,qua na,mang cau xiem,mang cau ta'),
(N'Dừa tươi', N'Coconut water & young coconut meat', N'dua tuoi', N'Trái cây', N'song', N'quả', 350, 26, 0.7, 5.2, 0.5, 1.1, 3.2, 65, N'FDC-170174', N'dua tuoi,nuoc dua,com dua non,dua xiem'),
(N'Dưa lưới', N'Melons, cantaloupe / honeydew, raw', N'dua luoi', N'Trái cây', N'song', N'g', 200, 34, 0.8, 8.2, 0.2, 0.9, 7.9, 16, N'FDC-169092', N'dua luoi,dua gang,dua vang'),
(N'Hồng xiêm / Sapoche', N'Sapodilla, raw', N'hong xiem', N'Trái cây', N'song', N'quả', 120, 83, 0.4, 20.0, 1.1, 5.3, 14.0, 12, N'FDC-167758', N'hong xiem,sapoche,sa po che'),
(N'Hồng giòn', N'Persimmons, Japanese, raw', N'hong gion', N'Trái cây', N'song', N'quả', 160, 70, 0.6, 18.6, 0.2, 3.6, 12.5, 1, N'FDC-169939', N'hong gion,hong do,hong da lat'),
(N'Chanh dây / Chanh leo', N'Passion-fruit, purple, raw', N'chanh day', N'Trái cây', N'song', N'quả', 55, 97, 2.2, 23.4, 0.7, 10.4, 11.2, 28, N'FDC-169108', N'chanh day,chanh leo'),
(N'Tắc / Quất', N'Kumquats / Calamondin, raw', N'tac quat', N'Trái cây', N'song', N'quả', 15, 71, 1.9, 15.9, 0.9, 6.5, 9.4, 10, N'FDC-169081', N'tac,quat,trai tac,qua quat'),
(N'Quýt', N'Tangerines / Mandarin oranges, raw', N'quyt', N'Trái cây', N'song', N'quả', 90, 53, 0.8, 13.3, 0.3, 1.8, 10.6, 2, N'FDC-169105', N'quyt,quyt duong,quyt ngot'),
(N'Đào tươi', N'Peaches, yellow, raw', N'dao tuoi', N'Trái cây', N'song', N'quả', 150, 39, 0.9, 9.5, 0.3, 1.5, 8.4, 0, N'FDC-169928', N'dao,qua dao,dao tien'),

-- RAU LA & MON AN VIET PHO BIEN CHO NHAN DIEN MON AN
(N'Rau ngót', N'Sauropus androgynus (Katuk / Rau ngot), raw', N'rau ngot', N'Rau củ', N'song', N'bó', 200, 35, 5.3, 3.4, 0.3, 2.5, 0.5, 25, N'VN-RAU-NGOT', N'rau ngot,bo ngot'),
(N'Củ đậu / Củ sắn', N'Jicama / Yambean, raw', N'cu dau', N'Rau củ', N'song', N'củ', 250, 38, 0.7, 8.8, 0.1, 4.9, 1.8, 4, N'FDC-170072', N'cu dau,cu san'),
(N'Phở bò', N'Vietnamese beef noodle soup (Pho bo)', N'pho bo', N'Thực phẩm', N'chin', N'tô', 550, 92, 6.2, 11.2, 2.4, 0.5, 1.2, 340, N'VN-PHO-BO', N'pho bo,pho tai,pho chin,to pho'),
(N'Bún chả', N'Vietnamese grilled pork with vermicelli (Bun cha)', N'bun cha', N'Thực phẩm', N'chin', N'phần', 420, 148, 8.6, 16.5, 5.2, 0.9, 3.5, 360, N'VN-BUN-CHA', N'bun cha,bun thit nuong'),
(N'Cơm tấm sườn', N'Vietnamese broken rice with grilled pork chop', N'com tam suon', N'Thực phẩm', N'chin', N'đĩa', 450, 168, 8.4, 21.0, 5.5, 0.8, 2.2, 310, N'VN-COM-TAM', N'com tam,com suon,com tam suon bi cha'),
(N'Bánh mì thịt', N'Vietnamese pork sandwich (Banh mi)', N'banh mi thit', N'Thực phẩm', N'chin', N'ổ', 220, 235, 9.8, 29.5, 8.6, 1.8, 3.1, 480, N'VN-BANH-MI', N'banh mi thit,banh mi cha lua,banh mi op la');

INSERT INTO dbo.thuc_pham_dinh_duong (
    id, ten_tieng_viet, ten_tieng_anh, ten_chuan_hoa, nhom_thuc_pham,
    trang_thai_che_bien, don_vi_mac_dinh, khoi_luong_khau_phan_g,
    calo_100g, protein_100g, carb_100g, chat_beo_100g, chat_xo_100g, duong_100g, natri_mg_100g,
    nguon_du_lieu, ma_nguon_ngoai, tu_khoa_tim_kiem
)
SELECT
    NEWID(), f.ten_vi, f.ten_en, f.ten_chuan_hoa, f.nhom,
    f.trang_thai, f.don_vi, f.khau_phan_g,
    f.calo, f.protein, f.carb, f.beo, f.xo, f.duong, f.natri,
    N'USDA FoodData Central', f.ma_usda, f.tu_khoa
FROM @MoreVisionFoods f
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.thuc_pham_dinh_duong t
    WHERE t.ten_chuan_hoa = f.ten_chuan_hoa
      AND t.trang_thai_che_bien = f.trang_thai
);
GO
