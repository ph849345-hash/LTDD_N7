package vn.smartcook.auth;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.web.server.ResponseStatusException;

class AuthServicePasswordTest {
    private TaiKhoanRepository accountRepo;
    private PhienDangNhapRepository sessionRepo;
    private OtpService otpService;
    private AuthService authService;
    private final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder(12);

    @BeforeEach
    void setUp() {
        accountRepo = mock(TaiKhoanRepository.class);
        sessionRepo = mock(PhienDangNhapRepository.class);
        otpService = mock(OtpService.class);
        authService = new AuthService(accountRepo, sessionRepo, otpService);
    }

    @Test
    void requestPasswordResetOtpResolvesEmailAndRequiresLinkedPhone() {
        TaiKhoan emailOnly = new TaiKhoan();
        emailOnly.setId(UUID.randomUUID());
        emailOnly.setEmail("no-phone@smartcook.vn");
        emailOnly.setActive(true);
        when(accountRepo.findByEmailIgnoreCase("no-phone@smartcook.vn")).thenReturn(Optional.of(emailOnly));

        assertThrows(ResponseStatusException.class,
                () -> authService.requestPasswordResetOtp("no-phone@smartcook.vn"));

        TaiKhoan full = new TaiKhoan();
        full.setId(UUID.randomUUID());
        full.setEmail("anh@smartcook.vn");
        full.setPhoneNumber("0912345678");
        full.setActive(true);
        when(accountRepo.findByEmailIgnoreCase("anh@smartcook.vn")).thenReturn(Optional.of(full));
        when(otpService.issueOtp("0912345678", "RESET_PASSWORD")).thenReturn(
                new OtpService.OtpDispatchResponse("0912345678", true, "SMS_PROVIDER", "Android SMS Gateway", 60, 300, "OK", null));

        var resp = authService.requestPasswordResetOtp("anh@smartcook.vn");
        assertEquals("0912345678", resp.phone());
        verify(otpService).issueOtp("0912345678", "RESET_PASSWORD");
    }

    @Test
    void resetPasswordVerifiesOtpUpdatesHashAndRevokesSessions() {
        UUID uid = UUID.randomUUID();
        TaiKhoan account = new TaiKhoan();
        account.setId(uid);
        account.setPhoneNumber("0912345678");
        account.setPasswordHash(encoder.encode("OldPass123"));
        account.setActive(true);

        PhienDangNhap oldSession = new PhienDangNhap("hash1", uid, LocalDateTime.now().plusHours(1));
        when(accountRepo.findByPhoneNumber("0912345678")).thenReturn(Optional.of(account));
        when(sessionRepo.findByAccountIdAndRevokedFalse(uid)).thenReturn(List.of(oldSession));

        var res = authService.resetPasswordWithOtp("0912345678", "123456", "BrandNewPass1");
        assertTrue(res.reset());
        assertTrue(encoder.matches("BrandNewPass1", account.getPasswordHash()));
        assertTrue(oldSession.isRevoked());
        verify(otpService).verifyOtp("0912345678", "RESET_PASSWORD", "123456");
    }

    @Test
    void changePasswordValidatesOldPasswordAndKeepsCurrentSession() {
        UUID uid = UUID.randomUUID();
        TaiKhoan account = new TaiKhoan();
        account.setId(uid);
        account.setPasswordHash(encoder.encode("Current123"));
        account.setActive(true);

        String keepHash = AuthService.sha256("active-tok");
        PhienDangNhap activeSession = new PhienDangNhap(keepHash, uid, LocalDateTime.now().plusHours(5));
        PhienDangNhap otherSession = new PhienDangNhap("other-hash", uid, LocalDateTime.now().plusHours(5));

        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(keepHash), any()))
                .thenReturn(Optional.of(activeSession));
        when(accountRepo.findById(uid)).thenReturn(Optional.of(account));
        when(sessionRepo.findByAccountIdAndRevokedFalse(uid)).thenReturn(List.of(activeSession, otherSession));

        assertThrows(ResponseStatusException.class,
                () -> authService.changePassword("Bearer active-tok", "WrongPass", "NewPassword9"));

        var ok = authService.changePassword("Bearer active-tok", "Current123", "NewPassword9");
        assertEquals(true, ok.get("changed"));
        assertTrue(encoder.matches("NewPassword9", account.getPasswordHash()));
        assertFalse(activeSession.isRevoked());
        assertTrue(otherSession.isRevoked());
    }
}
