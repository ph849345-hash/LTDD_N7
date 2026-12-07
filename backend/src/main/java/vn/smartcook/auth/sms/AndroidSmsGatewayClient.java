package vn.smartcook.auth.sms;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.URI;
import java.net.URISyntaxException;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;
import org.springframework.web.server.ResponseStatusException;

/**
 * Adapter gửi tin nhắn SMS OTP thông qua ứng dụng Android SMS Gateway (SMSGate: Local Server hoặc Cloud API).
 */
public class AndroidSmsGatewayClient {
    private static final Logger log = LoggerFactory.getLogger(AndroidSmsGatewayClient.class);
    private static final MediaType JSON_UTF8 = new MediaType(MediaType.APPLICATION_JSON, StandardCharsets.UTF_8);

    private final RestClient restClient;
    private final ObjectMapper mapper;

    public AndroidSmsGatewayClient(RestClient restClient, ObjectMapper mapper) {
        this.restClient = restClient;
        this.mapper = mapper;
    }

    public SmsSendResult send(String normalizedPhone, String content, SmsProperties.Gateway cfg) {
        if (cfg == null || isBlank(cfg.getUrl())) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Thiếu cấu hình SMS_GATEWAY_URL cho Android SMS Gateway."
            );
        }
        String authHeader = buildAuthHeader(cfg);
        URI endpoint = resolveMessagesUri(cfg.getUrl());
        String e164Phone = SmsPhoneUtils.toE164Vietnam(normalizedPhone);

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("phoneNumbers", List.of(e164Phone));
        payload.put("textMessage", Map.of("text", content));
        if (cfg.getSimNumber() != null && cfg.getSimNumber() > 0) {
            payload.put("simNumber", cfg.getSimNumber());
        }

        try {
            String rawJson = mapper.writeValueAsString(payload);
            String responseBody = restClient.post()
                    .uri(endpoint)
                    .header(HttpHeaders.AUTHORIZATION, authHeader)
                    .contentType(JSON_UTF8)
                    .body(rawJson)
                    .retrieve()
                    .body(String.class);

            String messageId = null;
            String state = "Pending";
            if (!isBlank(responseBody)) {
                JsonNode json = mapper.readTree(responseBody);
                String idVal = json.path("id").asText("").trim();
                if (!idVal.isEmpty()) {
                    messageId = idVal;
                }
                String stateVal = json.path("state").asText("").trim();
                if (!stateVal.isEmpty()) {
                    state = stateVal;
                }
            }

            log.info(
                    "Dispatched OTP via Android SMS Gateway to {} (host={}, messageId={}, state={})",
                    SmsPhoneUtils.maskPhone(normalizedPhone),
                    endpoint.getHost(),
                    messageId,
                    state
            );

            return new SmsSendResult(
                    true,
                    "SMS_PROVIDER",
                    "Android SMS Gateway",
                    "Mã OTP đã được gửi qua SMS tới số điện thoại của bạn.",
                    null,
                    messageId,
                    state
            );
        } catch (RestClientResponseException ex) {
            int status = ex.getStatusCode().value();
            log.warn(
                    "Android SMS Gateway returned HTTP {} for {}",
                    status,
                    SmsPhoneUtils.maskPhone(normalizedPhone)
            );
            if (status == 401 || status == 403) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_GATEWAY,
                        "Xác thực với Android SMS Gateway thất bại (kiểm tra SMS_GATEWAY_USERNAME/PASSWORD hoặc TOKEN)."
                );
            }
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Android SMS Gateway từ chối yêu cầu gửi tin (HTTP " + status + ")."
            );
        } catch (ResourceAccessException ex) {
            log.warn(
                    "Cannot reach Android SMS Gateway at host={} for {}: {}",
                    endpoint.getHost(),
                    SmsPhoneUtils.maskPhone(normalizedPhone),
                    ex.getMessage()
            );
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Không kết nối được tới Android SMS Gateway. Hãy kiểm tra điện thoại gắn SIM đã bật Local/Cloud Server và cùng mạng với Backend."
            );
        } catch (ResponseStatusException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Lỗi xử lý phản hồi từ Android SMS Gateway."
            );
        }
    }

    static URI resolveMessagesUri(String rawUrl) {
        try {
            URI uri = URI.create(rawUrl.trim());
            String scheme = uri.getScheme();
            if (scheme == null || (!"http".equalsIgnoreCase(scheme) && !"https".equalsIgnoreCase(scheme))) {
                throw new ResponseStatusException(
                        HttpStatus.SERVICE_UNAVAILABLE,
                        "SMS_GATEWAY_URL phải bắt đầu bằng http:// hoặc https://"
                );
            }
            if (isBlank(uri.getHost())) {
                throw new ResponseStatusException(
                        HttpStatus.SERVICE_UNAVAILABLE,
                        "SMS_GATEWAY_URL thiếu địa chỉ máy chủ."
                );
            }
            String path = uri.getPath() == null ? "" : uri.getPath();
            if (path.isEmpty() || "/".equals(path)) {
                path = "/messages";
            } else if ("/3rdparty/v1".equals(path) || "/3rdparty/v1/".equals(path)) {
                path = "/3rdparty/v1/messages";
            }
            return new URI(
                    uri.getScheme(),
                    uri.getUserInfo(),
                    uri.getHost(),
                    uri.getPort(),
                    path,
                    uri.getQuery(),
                    null
            );
        } catch (URISyntaxException | IllegalArgumentException ex) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "SMS_GATEWAY_URL không đúng định dạng URL."
            );
        }
    }

    private static String buildAuthHeader(SmsProperties.Gateway cfg) {
        if (!isBlank(cfg.getToken())) {
            return "Bearer " + cfg.getToken().trim();
        }
        if (!isBlank(cfg.getUsername()) && !isBlank(cfg.getPassword())) {
            String raw = cfg.getUsername().trim() + ":" + cfg.getPassword();
            return "Basic " + Base64.getEncoder().encodeToString(raw.getBytes(StandardCharsets.UTF_8));
        }
        throw new ResponseStatusException(
                HttpStatus.SERVICE_UNAVAILABLE,
                "Thiếu thông tin xác thực Android SMS Gateway (SMS_GATEWAY_USERNAME và SMS_GATEWAY_PASSWORD, hoặc SMS_GATEWAY_TOKEN)."
        );
    }

    private static boolean isBlank(String val) {
        return val == null || val.trim().isEmpty();
    }
}
