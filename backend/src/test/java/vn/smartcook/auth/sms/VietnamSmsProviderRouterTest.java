package vn.smartcook.auth.sms;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.*;
import static org.springframework.test.web.client.response.MockRestResponseCreators.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;
import org.springframework.web.server.ResponseStatusException;

class VietnamSmsProviderRouterTest {
    private final ObjectMapper mapper = new ObjectMapper();

    @Test
    void androidGatewaySendsE164AndBasicAuthAndParsesMessageId() {
        SmsProperties props = new SmsProperties();
        props.setProvider("android-gateway");
        props.getGateway().setUrl("http://192.168.1.50:8080");
        props.getGateway().setUsername("smartcook");
        props.getGateway().setPassword("secret123");
        props.getGateway().setSimNumber(1);

        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        String expectedAuth = "Basic " + Base64.getEncoder()
                .encodeToString("smartcook:secret123".getBytes(StandardCharsets.UTF_8));

        server.expect(requestTo("http://192.168.1.50:8080/messages"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(header(HttpHeaders.AUTHORIZATION, expectedAuth))
                .andExpect(jsonPath("$.phoneNumbers[0]").value("+84912345678"))
                .andExpect(jsonPath("$.textMessage.text").value("Ma xac thuc SmartCook cua ban la 654321. Hieu luc 5 phut."))
                .andExpect(jsonPath("$.simNumber").value(1))
                .andRespond(withSuccess("{\"id\":\"gate-msg-99\",\"state\":\"Pending\"}", MediaType.APPLICATION_JSON));

        VietnamSmsProviderRouter router = new VietnamSmsProviderRouter(builder, mapper, props);
        SmsSendResult result = router.sendOtp("0912345678", "654321", 5);

        server.verify();
        assertTrue(result.deliveredToCarrier());
        assertEquals("SMS_PROVIDER", result.deliveryMode());
        assertEquals("Android SMS Gateway", result.providerName());
        assertEquals("gate-msg-99", result.providerMessageId());
        assertEquals("Pending", result.deliveryStatus());
        assertNull(result.devOtpPreview());
    }

    @Test
    void androidGatewaySupportsCloudUrlAndBearerToken() {
        SmsProperties props = new SmsProperties();
        props.setProvider("smsgate");
        props.getGateway().setUrl("https://api.sms-gate.app/3rdparty/v1");
        props.getGateway().setToken("jwt-token-xyz");

        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();

        server.expect(requestTo("https://api.sms-gate.app/3rdparty/v1/messages"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(header(HttpHeaders.AUTHORIZATION, "Bearer jwt-token-xyz"))
                .andExpect(jsonPath("$.phoneNumbers[0]").value("+84987654321"))
                .andRespond(withStatus(HttpStatus.CREATED)
                        .contentType(MediaType.APPLICATION_JSON)
                        .body("{\"id\":\"cloud-1\",\"state\":\"Processed\"}"));

        VietnamSmsProviderRouter router = new VietnamSmsProviderRouter(builder, mapper, props);
        SmsSendResult result = router.sendOtp("0987654321", "112233", 5);

        server.verify();
        assertTrue(result.deliveredToCarrier());
        assertEquals("cloud-1", result.providerMessageId());
        assertEquals("Processed", result.deliveryStatus());
    }

    @Test
    void androidGatewayMapsAuthFailureToBadGatewayAndMissingConfigToServiceUnavailable() {
        SmsProperties missingProps = new SmsProperties();
        missingProps.setProvider("android-gateway");
        missingProps.setDevPreviewEnabled(true); // Không được âm thầm rơi về dev preview khi đã chọn gateway
        VietnamSmsProviderRouter missingRouter = new VietnamSmsProviderRouter(RestClient.builder(), mapper, missingProps);

        ResponseStatusException missingEx = assertThrows(
                ResponseStatusException.class,
                () -> missingRouter.sendOtp("0912345678", "123456", 5)
        );
        assertEquals(HttpStatus.SERVICE_UNAVAILABLE, missingEx.getStatusCode());

        SmsProperties authFailProps = new SmsProperties();
        authFailProps.setProvider("android-gateway");
        authFailProps.getGateway().setUrl("http://192.168.1.50:8080/messages");
        authFailProps.getGateway().setUsername("wrong");
        authFailProps.getGateway().setPassword("wrong");

        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        server.expect(requestTo("http://192.168.1.50:8080/messages"))
                .andRespond(withUnauthorizedRequest());

        VietnamSmsProviderRouter failRouter = new VietnamSmsProviderRouter(builder, mapper, authFailProps);
        ResponseStatusException badGatewayEx = assertThrows(
                ResponseStatusException.class,
                () -> failRouter.sendOtp("0912345678", "123456", 5)
        );
        assertEquals(HttpStatus.BAD_GATEWAY, badGatewayEx.getStatusCode());
        server.verify();
    }

    @Test
    void devPreviewOnlyWorksWhenUnconfiguredAndEnabled() {
        SmsProperties enabledProps = new SmsProperties();
        enabledProps.setProvider("unconfigured");
        enabledProps.setDevPreviewEnabled(true);

        VietnamSmsProviderRouter previewRouter = new VietnamSmsProviderRouter(RestClient.builder(), mapper, enabledProps);
        SmsSendResult preview = previewRouter.sendOtp("0912345678", "246810", 5);
        assertFalse(preview.deliveredToCarrier());
        assertEquals("DEV_PREVIEW", preview.deliveryMode());
        assertEquals("246810", preview.devOtpPreview());

        enabledProps.setDevPreviewEnabled(false);
        ResponseStatusException disabledEx = assertThrows(
                ResponseStatusException.class,
                () -> previewRouter.sendOtp("0912345678", "246810", 5)
        );
        assertEquals(HttpStatus.SERVICE_UNAVAILABLE, disabledEx.getStatusCode());
    }

    @Test
    void esmsUsesConfiguredSmsTypeAndCapturesSmsId() {
        SmsProperties props = new SmsProperties();
        props.setProvider("esms");
        props.setApiKey("key-1");
        props.setSecretKey("sec-1");
        props.setSenderId("SmartCook");
        props.setEsmsSmsType("8");

        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        server.expect(requestTo("https://rest.esms.vn/MainService.svc/json/SendMultipleMessage_V4_post_json/"))
                .andExpect(jsonPath("$.SmsType").value("8"))
                .andExpect(jsonPath("$.Phone").value("0912345678"))
                .andRespond(withSuccess("{\"CodeResult\":\"100\",\"SMSID\":\"esms-77\"}", MediaType.APPLICATION_JSON));

        VietnamSmsProviderRouter router = new VietnamSmsProviderRouter(builder, mapper, props);
        SmsSendResult result = router.sendOtp("0912345678", "123456", 5);

        server.verify();
        assertTrue(result.deliveredToCarrier());
        assertEquals("eSMS.vn", result.providerName());
        assertEquals("esms-77", result.providerMessageId());
    }
}
