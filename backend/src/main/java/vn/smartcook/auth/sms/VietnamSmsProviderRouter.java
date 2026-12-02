package vn.smartcook.auth.sms;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

/**
 * Abstraction gui SMS OTP cho cac nha cung cap tai Viet Nam (eSMS, SpeedSMS).
 * Khong hardcode key trong code; toan bo cau hinh lay tu bien moi truong.
 */
@Service
public class VietnamSmsProviderRouter implements SmsProvider {
    private final ObjectMapper mapper = new ObjectMapper();
    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(10))
            .build();

    @Value("${smartcook.sms.provider:unconfigured}")
    private String provider;

    @Value("${smartcook.sms.api-key:}")
    private String apiKey;

    @Value("${smartcook.sms.secret-key:}")
    private String secretKey;

    @Value("${smartcook.sms.sender-id:SmartCook}")
    private String senderId;

    @Value("${smartcook.sms.dev-preview-enabled:false}")
    private boolean devPreviewEnabled;

    @Override
    public SmsSendResult sendOtp(String phoneNumber, String otpCode, int expiryMinutes) {
        String p = provider == null ? "unconfigured" : provider.trim().toLowerCase();
        String content = "Ma xac thuc SmartCook cua ban la " + otpCode + ". Hieu luc " + expiryMinutes + " phut.";

        if ("esms".equals(p) && isNotBlank(apiKey) && isNotBlank(secretKey)) {
            return sendViaEsms(phoneNumber, content);
        }
        if ("speedsms".equals(p) && isNotBlank(apiKey)) {
            return sendViaSpeedSms(phoneNumber, content);
        }

        if (devPreviewEnabled) {
            return new SmsSendResult(
                    false,
                    "DEV_PREVIEW",
                    "Development Preview (Chưa gắn SIM Gateway)",
                    "Chế độ phát triển nội bộ: chưa kết nối nhà cung cấp SMS thực tế.",
                    otpCode
            );
        }

        throw new ResponseStatusException(
                HttpStatus.SERVICE_UNAVAILABLE,
                "Dịch vụ gửi SMS OTP chưa được cấu hình nhà cung cấp (SMS_PROVIDER, SMS_API_KEY, SMS_SECRET_KEY, SMS_SENDER_ID). Vui lòng bổ sung biến môi trường ở Backend."
        );
    }

    private SmsSendResult sendViaEsms(String phone, String content) {
        try {
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("ApiKey", apiKey);
            payload.put("SecretKey", secretKey);
            payload.put("Phone", phone);
            payload.put("Content", content);
            payload.put("Brandname", senderId);
            payload.put("SmsType", "2");

            HttpRequest req = HttpRequest.newBuilder()
                    .uri(URI.create("https://rest.esms.vn/MainService.svc/json/SendMultipleMessage_V4_post_json/"))
                    .timeout(Duration.ofSeconds(12))
                    .header("Content-Type", "application/json; charset=UTF-8")
                    .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(payload)))
                    .build();

            HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
            JsonNode json = mapper.readTree(resp.body());
            String codeResult = json.path("CodeResult").asText("");
            if (resp.statusCode() < 300 && "100".equals(codeResult)) {
                return new SmsSendResult(true, "SMS_PROVIDER", "eSMS.vn", "Mã OTP đã được gửi tới số điện thoại của bạn.", null);
            }
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Không thể gửi SMS qua eSMS (mã lỗi: " + codeResult + ").");
        } catch (ResponseStatusException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Lỗi kết nối tới nhà cung cấp eSMS.");
        }
    }

    private SmsSendResult sendViaSpeedSms(String phone, String content) {
        try {
            String auth = Base64.getEncoder().encodeToString((apiKey + ":x").getBytes(StandardCharsets.UTF_8));
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("to", List.of(phone));
            payload.put("content", content);
            payload.put("sms_type", 2);
            if (isNotBlank(senderId)) {
                payload.put("sender", senderId);
            }

            HttpRequest req = HttpRequest.newBuilder()
                    .uri(URI.create("https://api.speedsms.vn/index.php/sms/send"))
                    .timeout(Duration.ofSeconds(12))
                    .header("Authorization", "Basic " + auth)
                    .header("Content-Type", "application/json; charset=UTF-8")
                    .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(payload)))
                    .build();

            HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
            JsonNode json = mapper.readTree(resp.body());
            if (resp.statusCode() < 300 && "success".equalsIgnoreCase(json.path("status").asText())) {
                return new SmsSendResult(true, "SMS_PROVIDER", "SpeedSMS.vn", "Mã OTP đã được gửi tới số điện thoại của bạn.", null);
            }
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Không thể gửi SMS qua SpeedSMS.");
        } catch (ResponseStatusException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Lỗi kết nối tới nhà cung cấp SpeedSMS.");
        }
    }

    private static boolean isNotBlank(String val) {
        return val != null && !val.trim().isEmpty();
    }
}
