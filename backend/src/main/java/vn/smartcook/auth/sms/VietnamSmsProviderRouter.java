package vn.smartcook.auth.sms;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;
import org.springframework.web.server.ResponseStatusException;

/**
 * Bộ định tuyến gửi SMS OTP hỗ trợ Android SMS Gateway (SMSGate), eSMS, SpeedSMS và chế độ DEV_PREVIEW.
 * Toàn bộ cấu hình lấy từ biến môi trường; không hardcode bí mật trong mã nguồn.
 */
@Service
public class VietnamSmsProviderRouter implements SmsProvider {
    private static final Logger log = LoggerFactory.getLogger(VietnamSmsProviderRouter.class);
    private static final MediaType JSON_UTF8 = new MediaType(MediaType.APPLICATION_JSON, StandardCharsets.UTF_8);

    private final RestClient restClient;
    private final ObjectMapper mapper;
    private final SmsProperties props;
    private final AndroidSmsGatewayClient androidGatewayClient;

    @Autowired
    public VietnamSmsProviderRouter(
            RestClient.Builder restClientBuilder,
            ObjectMapper objectMapper,
            SmsProperties props
    ) {
        this.restClient = restClientBuilder.build();
        this.mapper = objectMapper;
        this.props = props;
        this.androidGatewayClient = new AndroidSmsGatewayClient(this.restClient, this.mapper);
    }

    @Override
    public SmsSendResult sendOtp(String phoneNumber, String otpCode, int expiryMinutes) {
        String p = props.getProvider() == null ? "unconfigured" : props.getProvider().trim().toLowerCase();
        String content = "Ma xac thuc SmartCook cua ban la " + otpCode + ". Hieu luc " + expiryMinutes + " phut.";

        return switch (p) {
            case "android-gateway", "smsgate", "android_gateway" ->
                    androidGatewayClient.send(phoneNumber, content, props.getGateway());
            case "esms" -> sendViaEsms(phoneNumber, content);
            case "speedsms" -> sendViaSpeedSms(phoneNumber, content);
            case "", "unconfigured", "dev-preview", "dev" -> sendDevPreviewOrThrow(phoneNumber, otpCode);
            default -> throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "SMS_PROVIDER '" + props.getProvider() + "' không được hỗ trợ. Hỗ trợ: android-gateway, esms, speedsms, dev-preview."
            );
        };
    }

    private SmsSendResult sendDevPreviewOrThrow(String phoneNumber, String otpCode) {
        if (props.isDevPreviewEnabled()) {
            log.warn("SMS_DEV_PREVIEW đang bật: không gửi tin nhắn thật tới {}", SmsPhoneUtils.maskPhone(phoneNumber));
            return new SmsSendResult(
                    false,
                    "DEV_PREVIEW",
                    "Development Preview (Chưa gắn SIM Gateway)",
                    "Chế độ phát triển nội bộ: chưa kết nối nhà cung cấp SMS thực tế.",
                    otpCode,
                    null,
                    "DEV_PREVIEW"
            );
        }

        throw new ResponseStatusException(
                HttpStatus.SERVICE_UNAVAILABLE,
                "Dịch vụ gửi SMS OTP chưa được cấu hình (SMS_PROVIDER=android-gateway, SMS_GATEWAY_URL, SMS_GATEWAY_USERNAME, SMS_GATEWAY_PASSWORD). Vui lòng bổ sung biến môi trường ở Backend."
        );
    }

    private SmsSendResult sendViaEsms(String phone, String content) {
        if (isBlank(props.getApiKey()) || isBlank(props.getSecretKey())) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Thiếu SMS_API_KEY hoặc SMS_SECRET_KEY cho nhà cung cấp eSMS."
            );
        }
        try {
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("ApiKey", props.getApiKey());
            payload.put("SecretKey", props.getSecretKey());
            payload.put("Phone", phone);
            payload.put("Content", content);
            payload.put("Brandname", props.getSenderId());
            payload.put("SmsType", isBlank(props.getEsmsSmsType()) ? "2" : props.getEsmsSmsType().trim());

            String body = restClient.post()
                    .uri("https://rest.esms.vn/MainService.svc/json/SendMultipleMessage_V4_post_json/")
                    .contentType(JSON_UTF8)
                    .body(mapper.writeValueAsString(payload))
                    .retrieve()
                    .body(String.class);

            JsonNode json = mapper.readTree(body == null ? "{}" : body);
            String codeResult = json.path("CodeResult").asText("");
            if ("100".equals(codeResult)) {
                String smsid = json.path("SMSID").asText("").trim();
                log.info("Dispatched OTP via eSMS to {} (smsId={})", SmsPhoneUtils.maskPhone(phone), smsid);
                return new SmsSendResult(
                        true,
                        "SMS_PROVIDER",
                        "eSMS.vn",
                        "Mã OTP đã được gửi tới số điện thoại của bạn.",
                        null,
                        smsid.isEmpty() ? null : smsid,
                        "Sent"
                );
            }
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Không thể gửi SMS qua eSMS (mã lỗi: " + codeResult + ")."
            );
        } catch (ResponseStatusException ex) {
            throw ex;
        } catch (RestClientResponseException | ResourceAccessException ex) {
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Lỗi kết nối tới nhà cung cấp eSMS.");
        } catch (Exception ex) {
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Không thể gửi SMS qua eSMS.");
        }
    }

    private SmsSendResult sendViaSpeedSms(String phone, String content) {
        if (isBlank(props.getApiKey())) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Thiếu SMS_API_KEY cho nhà cung cấp SpeedSMS."
            );
        }
        try {
            String auth = Base64.getEncoder().encodeToString((props.getApiKey() + ":x").getBytes(StandardCharsets.UTF_8));
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("to", List.of(phone));
            payload.put("content", content);
            payload.put("sms_type", 2);
            if (!isBlank(props.getSenderId())) {
                payload.put("sender", props.getSenderId());
            }

            String body = restClient.post()
                    .uri("https://api.speedsms.vn/index.php/sms/send")
                    .header(HttpHeaders.AUTHORIZATION, "Basic " + auth)
                    .contentType(JSON_UTF8)
                    .body(mapper.writeValueAsString(payload))
                    .retrieve()
                    .body(String.class);

            JsonNode json = mapper.readTree(body == null ? "{}" : body);
            if ("success".equalsIgnoreCase(json.path("status").asText())) {
                String tranId = json.path("data").path("tranId").asText("").trim();
                log.info("Dispatched OTP via SpeedSMS to {} (tranId={})", SmsPhoneUtils.maskPhone(phone), tranId);
                return new SmsSendResult(
                        true,
                        "SMS_PROVIDER",
                        "SpeedSMS.vn",
                        "Mã OTP đã được gửi tới số điện thoại của bạn.",
                        null,
                        tranId.isEmpty() ? null : tranId,
                        "Sent"
                );
            }
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Không thể gửi SMS qua SpeedSMS.");
        } catch (ResponseStatusException ex) {
            throw ex;
        } catch (RestClientResponseException | ResourceAccessException ex) {
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Lỗi kết nối tới nhà cung cấp SpeedSMS.");
        } catch (Exception ex) {
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Không thể gửi SMS qua SpeedSMS.");
        }
    }

    private static boolean isBlank(String val) {
        return val == null || val.trim().isEmpty();
    }
}
