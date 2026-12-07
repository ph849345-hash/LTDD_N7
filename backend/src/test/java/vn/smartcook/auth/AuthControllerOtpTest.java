package vn.smartcook.auth;

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(AuthController.class)
class AuthControllerOtpTest {
    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @MockitoBean
    private AuthService authService;

    @MockitoBean
    private PhienDangNhapRepository sessionRepository;

    @Test
    void requestRegisterOtpReturnsDispatchInfo() throws Exception {
        when(authService.requestPhoneRegistrationOtp("Nguyễn Minh Anh", "0912345678", "Password123", null))
                .thenReturn(new OtpService.OtpDispatchResponse(
                        "0912345678",
                        "091****678",
                        true,
                        "SMS_PROVIDER",
                        "Android SMS Gateway",
                        "msg-1",
                        60,
                        300,
                        "Mã OTP đã được gửi qua SMS tới số điện thoại của bạn.",
                        null
                ));

        mockMvc.perform(post("/api/auth/register/request-otp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Nguyễn Minh Anh",
                                "phone", "0912345678",
                                "password", "Password123"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.phone").value("0912345678"))
                .andExpect(jsonPath("$.maskedPhone").value("091****678"))
                .andExpect(jsonPath("$.providerName").value("Android SMS Gateway"))
                .andExpect(jsonPath("$.deliveredToCarrier").value(true));
    }

    @Test
    void requestRegisterOtpRejectsShortPassword() throws Exception {
        mockMvc.perform(post("/api/auth/register/request-otp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "An",
                                "phone", "0912345678",
                                "password", "123"
                        ))))
                .andExpect(status().isBadRequest());

        verifyNoInteractions(authService);
    }

    @Test
    void verifyRegisterOtpReturnsCreatedWithoutAutoLoginToken() throws Exception {
        when(authService.verifyPhoneRegistrationOtp("Nguyễn Minh Anh", "0912345678", "Password123", "123456", null))
                .thenReturn(new AuthService.RegisterVerifiedResponse(
                        true,
                        "0912345678",
                        "Xác thực số điện thoại và tạo tài khoản thành công. Vui lòng đăng nhập để tiếp tục."
                ));

        mockMvc.perform(post("/api/auth/register/verify-otp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Nguyễn Minh Anh",
                                "phone", "0912345678",
                                "password", "Password123",
                                "otp", "123456"
                        ))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.registered").value(true))
                .andExpect(jsonPath("$.phone").value("0912345678"))
                .andExpect(jsonPath("$.accessToken").doesNotExist());
    }
}
