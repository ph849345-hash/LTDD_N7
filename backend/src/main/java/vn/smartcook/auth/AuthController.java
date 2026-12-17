package vn.smartcook.auth;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/auth")
public class AuthController {
    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/register")
    ResponseEntity<AuthService.AuthResponse> register(@Valid @RequestBody RegisterRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(authService.register(request.fullName(), request.email(), request.password()));
    }

    @PostMapping("/register/request-otp")
    ResponseEntity<OtpService.OtpDispatchResponse> requestRegisterOtp(@Valid @RequestBody PhoneOtpRequest request) {
        return ResponseEntity.ok(
                authService.requestPhoneRegistrationOtp(
                        request.fullName(),
                        request.phone(),
                        request.password(),
                        request.email()
                )
        );
    }

    @PostMapping("/register/verify-otp")
    ResponseEntity<AuthService.RegisterVerifiedResponse> verifyRegisterOtp(@Valid @RequestBody VerifyPhoneRegisterRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(authService.verifyPhoneRegistrationOtp(
                        request.fullName(),
                        request.phone(),
                        request.password(),
                        request.otp(),
                        request.email()
                ));
    }

    @PostMapping("/login")
    AuthService.AuthResponse login(@Valid @RequestBody LoginRequest request) {
        String id = (request.identifier() != null && !request.identifier().isBlank())
                ? request.identifier()
                : request.email();
        return authService.login(id, request.password());
    }

    @PostMapping("/logout")
    Map<String, String> logout(@RequestHeader(value = "Authorization", required = false) String authorization) {
        authService.logout(authorization);
        return Map.of("message", "Đã đăng xuất.");
    }

    @PostMapping("/forgot-password/request-otp")
    ResponseEntity<OtpService.OtpDispatchResponse> requestPasswordResetOtp(@Valid @RequestBody ForgotPasswordOtpRequest request) {
        return ResponseEntity.ok(authService.requestPasswordResetOtp(request.identifier()));
    }

    @PostMapping("/forgot-password/reset")
    ResponseEntity<AuthService.PasswordResetResponse> resetPassword(@Valid @RequestBody ResetPasswordRequest request) {
        return ResponseEntity.ok(
                authService.resetPasswordWithOtp(request.identifier(), request.otp(), request.newPassword())
        );
    }

    @PostMapping("/change-password")
    ResponseEntity<Map<String, Object>> changePassword(
            @RequestHeader(value = "Authorization", required = false) String authorization,
            @Valid @RequestBody ChangePasswordRequest request) {
        return ResponseEntity.ok(
                authService.changePassword(authorization, request.currentPassword(), request.newPassword())
        );
    }

    public record RegisterRequest(
            @NotBlank @Size(min = 2, max = 100) String fullName,
            @NotBlank @Email @Size(max = 254) String email,
            @NotBlank @Size(min = 8, max = 72) String password
    ) { }

    public record PhoneOtpRequest(
            @NotBlank @Size(min = 2, max = 100) String fullName,
            @NotBlank @Size(min = 9, max = 20) String phone,
            @NotBlank @Size(min = 8, max = 72) String password,
            @Email @Size(max = 254) String email
    ) { }

    public record VerifyPhoneRegisterRequest(
            @NotBlank @Size(min = 2, max = 100) String fullName,
            @NotBlank @Size(min = 9, max = 20) String phone,
            @NotBlank @Size(min = 8, max = 72) String password,
            @NotBlank @Size(min = 4, max = 10) String otp,
            @Email @Size(max = 254) String email
    ) { }

    public record LoginRequest(
            String identifier,
            String email,
            @NotBlank String password
    ) { }

    public record ForgotPasswordOtpRequest(
            @NotBlank @Size(min = 3, max = 254) String identifier
    ) { }

    public record ResetPasswordRequest(
            @NotBlank @Size(min = 3, max = 254) String identifier,
            @NotBlank @Size(min = 4, max = 10) String otp,
            @NotBlank @Size(min = 8, max = 72) String newPassword
    ) { }

    public record ChangePasswordRequest(
            @NotBlank String currentPassword,
            @NotBlank @Size(min = 8, max = 72) String newPassword
    ) { }
}
