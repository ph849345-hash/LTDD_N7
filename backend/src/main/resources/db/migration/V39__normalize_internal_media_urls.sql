-- Chuẩn hóa các đường dẫn ảnh nội bộ (/api/...) đã từng lưu kèm host tạm (localhost, 127.0.0.1, 10.0.2.2, IP LAN, hoặc ngrok)
-- về dạng đường dẫn tương đối di động /api/... để hiển thị ổn định trên mọi thiết bị thật khi đổi URL kết nối.

UPDATE dbo.tai_khoan
SET anh_dai_dien_url = SUBSTRING(anh_dai_dien_url, CHARINDEX('/api/', anh_dai_dien_url), LEN(anh_dai_dien_url))
WHERE anh_dai_dien_url IS NOT NULL
  AND (anh_dai_dien_url LIKE 'http://%/api/%' OR anh_dai_dien_url LIKE 'https://%/api/%')
  AND (
      anh_dai_dien_url LIKE 'http://localhost%'
      OR anh_dai_dien_url LIKE 'http://127.0.0.1%'
      OR anh_dai_dien_url LIKE 'http://10.%'
      OR anh_dai_dien_url LIKE 'http://192.168.%'
      OR anh_dai_dien_url LIKE '%ngrok%'
      OR anh_dai_dien_url LIKE '%/api/community/media/%'
      OR anh_dai_dien_url LIKE '%/api/recipes/images/%'
      OR anh_dai_dien_url LIKE '%/api/learning/images/%'
      OR anh_dai_dien_url LIKE '%/api/fridge/images/%'
      OR anh_dai_dien_url LIKE '%/api/ai/media/%'
  );

UPDATE dbo.tai_khoan
SET anh_bia_url = SUBSTRING(anh_bia_url, CHARINDEX('/api/', anh_bia_url), LEN(anh_bia_url))
WHERE anh_bia_url IS NOT NULL
  AND (anh_bia_url LIKE 'http://%/api/%' OR anh_bia_url LIKE 'https://%/api/%')
  AND (
      anh_bia_url LIKE 'http://localhost%'
      OR anh_bia_url LIKE 'http://127.0.0.1%'
      OR anh_bia_url LIKE 'http://10.%'
      OR anh_bia_url LIKE 'http://192.168.%'
      OR anh_bia_url LIKE '%ngrok%'
      OR anh_bia_url LIKE '%/api/community/media/%'
      OR anh_bia_url LIKE '%/api/recipes/images/%'
      OR anh_bia_url LIKE '%/api/learning/images/%'
      OR anh_bia_url LIKE '%/api/fridge/images/%'
      OR anh_bia_url LIKE '%/api/ai/media/%'
  );

UPDATE dbo.bai_viet_cong_dong
SET anh_url = SUBSTRING(anh_url, CHARINDEX('/api/', anh_url), LEN(anh_url))
WHERE anh_url IS NOT NULL
  AND CHARINDEX('|', anh_url) = 0
  AND (anh_url LIKE 'http://%/api/%' OR anh_url LIKE 'https://%/api/%')
  AND (
      anh_url LIKE 'http://localhost%'
      OR anh_url LIKE 'http://127.0.0.1%'
      OR anh_url LIKE 'http://10.%'
      OR anh_url LIKE 'http://192.168.%'
      OR anh_url LIKE '%ngrok%'
      OR anh_url LIKE '%/api/community/media/%'
      OR anh_url LIKE '%/api/recipes/images/%'
      OR anh_url LIKE '%/api/learning/images/%'
      OR anh_url LIKE '%/api/fridge/images/%'
      OR anh_url LIKE '%/api/ai/media/%'
  );

UPDATE dbo.binh_luan_bai_viet
SET anh_url = SUBSTRING(anh_url, CHARINDEX('/api/', anh_url), LEN(anh_url))
WHERE anh_url IS NOT NULL
  AND CHARINDEX('|', anh_url) = 0
  AND (anh_url LIKE 'http://%/api/%' OR anh_url LIKE 'https://%/api/%')
  AND (
      anh_url LIKE 'http://localhost%'
      OR anh_url LIKE 'http://127.0.0.1%'
      OR anh_url LIKE 'http://10.%'
      OR anh_url LIKE 'http://192.168.%'
      OR anh_url LIKE '%ngrok%'
      OR anh_url LIKE '%/api/community/media/%'
      OR anh_url LIKE '%/api/recipes/images/%'
      OR anh_url LIKE '%/api/learning/images/%'
      OR anh_url LIKE '%/api/fridge/images/%'
      OR anh_url LIKE '%/api/ai/media/%'
  );

UPDATE dbo.tin_khoanh_khac
SET anh_url = SUBSTRING(anh_url, CHARINDEX('/api/', anh_url), LEN(anh_url))
WHERE anh_url IS NOT NULL
  AND (anh_url LIKE 'http://%/api/%' OR anh_url LIKE 'https://%/api/%')
  AND (
      anh_url LIKE 'http://localhost%'
      OR anh_url LIKE 'http://127.0.0.1%'
      OR anh_url LIKE 'http://10.%'
      OR anh_url LIKE 'http://192.168.%'
      OR anh_url LIKE '%ngrok%'
      OR anh_url LIKE '%/api/community/media/%'
      OR anh_url LIKE '%/api/recipes/images/%'
      OR anh_url LIKE '%/api/learning/images/%'
      OR anh_url LIKE '%/api/fridge/images/%'
      OR anh_url LIKE '%/api/ai/media/%'
  );

UPDATE dbo.nguyen_lieu_tu_lanh
SET anh_url = SUBSTRING(anh_url, CHARINDEX('/api/', anh_url), LEN(anh_url))
WHERE anh_url IS NOT NULL
  AND (anh_url LIKE 'http://%/api/%' OR anh_url LIKE 'https://%/api/%')
  AND (
      anh_url LIKE 'http://localhost%'
      OR anh_url LIKE 'http://127.0.0.1%'
      OR anh_url LIKE 'http://10.%'
      OR anh_url LIKE 'http://192.168.%'
      OR anh_url LIKE '%ngrok%'
      OR anh_url LIKE '%/api/community/media/%'
      OR anh_url LIKE '%/api/recipes/images/%'
      OR anh_url LIKE '%/api/learning/images/%'
      OR anh_url LIKE '%/api/fridge/images/%'
      OR anh_url LIKE '%/api/ai/media/%'
  );
