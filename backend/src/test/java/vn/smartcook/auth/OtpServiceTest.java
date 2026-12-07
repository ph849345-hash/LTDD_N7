package vn.smartcook.auth;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.sms.SmsProvider;
import vn.smartcook.auth.sms.SmsSendResult;

class OtpServiceTest {
    private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    private MaXacThucOtpRepository otpRepository;
    private SmsProvider smsProvider;
    private MutableClock clock;
    private OtpService otpService;

    @BeforeEach
    void setUp() {
        otpRepository = mock(MaXacThucOtpRepository.class);
        smsProvider = mock(SmsProvider.class);
        clock = new MutableClock(Instant.parse("2026-12-07T04:00:00Z"), ZONE);
        otpService = new OtpService(otpRepository, smsProvider, clock);
    }

    @Test
    void normalizeVietnamesePhoneFormatsCorrectly() {
        assertEquals("0912345678", OtpService.normalizeVietnamesePhone("0912345678"));
        assertEquals("0912345678", OtpService.normalizeVietnamesePhone("+84912345678"));
        assertEquals("0387654321", OtpService.normalizeVietnamesePhone("84 387-654-321"));
    }

    @Test
    void normalizeVietnamesePhoneRejectsInvalidNumbers() {
        assertThrows(ResponseStatusException.class, () -> OtpService.normalizeVietnamesePhone("12345"));
        assertThrows(ResponseStatusException.class, () -> OtpService.normalizeVietnamesePhone("0123456789"));
    }

    @Test
    void issueOtpSavesHmacAndMetadataAndEnforcesCooldown() {
        AtomicReference<String> sentCode = new AtomicReference<>();
        when(otpRepository.findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc("0912345678", "REGISTER"))
                .thenReturn(Optional.empty());
        when(otpRepository.findByPhoneNumberAndPurposeAndCreatedAtAfter(eq("0912345678"), eq("REGISTER"), any()))
                .thenReturn(List.of());
        when(smsProvider.sendOtp(eq("0912345678"), anyString(), eq(5))).thenAnswer(inv -> {
            sentCode.set(inv.getArgument(1));
            return new SmsSendResult(
                    true,
                    "SMS_PROVIDER",
                    "Android SMS Gateway",
                    "Đã gửi SMS",
                    null,
                    "msg-123",
                    "Pending"
            );
        });
        when(otpRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        OtpService.OtpDispatchResponse response = otpService.issueOtp("+84 912 345 678", "REGISTER");
        assertEquals("0912345678", response.phone());
        assertEquals("091****678", response.maskedPhone());
        assertEquals("msg-123", response.providerMessageId());
        assertNull(response.devOtpPreview());
        assertTrue(sentCode.get().matches("\\d{6}"));

        ArgumentCaptor<MaXacThucOtp> captor = ArgumentCaptor.forClass(MaXacThucOtp.class);
        verify(otpRepository).save(captor.capture());
        MaXacThucOtp saved = captor.getValue();
        assertEquals("Android SMS Gateway", saved.getProviderName());
        assertEquals("msg-123", saved.getProviderMessageId());
        assertEquals("Pending", saved.getDeliveryStatus());
        assertNotEquals(sentCode.get(), saved.getOtpHash());
        assertEquals(64, saved.getOtpHash().length());

        // Cooldown: gửi lại sau 30s phải bị chặn 429
        clock.advanceSeconds(30);
        when(otpRepository.findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc("0912345678", "REGISTER"))
                .thenReturn(Optional.of(saved));
        ResponseStatusException cooldownEx = assertThrows(
                ResponseStatusException.class,
                () -> otpService.issueOtp("0912345678", "REGISTER")
        );
        assertEquals(HttpStatus.TOO_MANY_REQUESTS, cooldownEx.getStatusCode());
    }

    @Test
    void issueOtpDoesNotMutateDbWhenSmsGatewayFails() {
        MaXacThucOtp existing = new MaXacThucOtp();
        existing.setPhoneNumber("0912345678");
        existing.setPurpose("REGISTER");
        existing.setLastSentAt(LocalDateTime.now(clock).minusMinutes(2));
        existing.setCreatedAt(LocalDateTime.now(clock).minusMinutes(2));
        existing.setExpiresAt(LocalDateTime.now(clock).plusMinutes(3));
        existing.setUsed(false);

        when(otpRepository.findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc("0912345678", "REGISTER"))
                .thenReturn(Optional.of(existing));
        when(otpRepository.findByPhoneNumberAndPurposeAndCreatedAtAfter(eq("0912345678"), eq("REGISTER"), any()))
                .thenReturn(List.of(existing));
        when(smsProvider.sendOtp(eq("0912345678"), anyString(), eq(5)))
                .thenThrow(new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Gateway offline"));

        ResponseStatusException ex = assertThrows(
                ResponseStatusException.class,
                () -> otpService.issueOtp("0912345678", "REGISTER")
        );
        assertEquals(HttpStatus.BAD_GATEWAY, ex.getStatusCode());
        assertFalse(existing.isUsed());
        verify(otpRepository, never()).save(any());
    }

    @Test
    void issueOtpEnforcesMaxSendsPerWindow() {
        List<MaXacThucOtp> history = new ArrayList<>();
        for (int i = 0; i < 5; i++) {
            MaXacThucOtp row = new MaXacThucOtp();
            row.setUsed(true);
            row.setLastSentAt(LocalDateTime.now(clock).minusMinutes(10 - i));
            row.setCreatedAt(LocalDateTime.now(clock).minusMinutes(10 - i));
            history.add(row);
        }
        when(otpRepository.findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc("0912345678", "REGISTER"))
                .thenReturn(Optional.of(history.get(4)));
        when(otpRepository.findByPhoneNumberAndPurposeAndCreatedAtAfter(eq("0912345678"), eq("REGISTER"), any()))
                .thenReturn(history);

        ResponseStatusException ex = assertThrows(
                ResponseStatusException.class,
                () -> otpService.issueOtp("0912345678", "REGISTER")
        );
        assertEquals(HttpStatus.TOO_MANY_REQUESTS, ex.getStatusCode());
        verify(smsProvider, never()).sendOtp(anyString(), anyString(), anyInt());
    }

    @Test
    void verifyOtpAcceptsCorrectCodeAndLocksAfterMaxWrongAttempts() {
        AtomicReference<String> issuedCode = new AtomicReference<>();
        AtomicReference<MaXacThucOtp> stored = new AtomicReference<>();

        when(otpRepository.findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc("0912345678", "REGISTER"))
                .thenAnswer(inv -> Optional.ofNullable(stored.get()));
        when(otpRepository.findByPhoneNumberAndPurposeAndCreatedAtAfter(eq("0912345678"), eq("REGISTER"), any()))
                .thenReturn(List.of());
        when(smsProvider.sendOtp(eq("0912345678"), anyString(), eq(5))).thenAnswer(inv -> {
            issuedCode.set(inv.getArgument(1));
            return new SmsSendResult(true, "SMS_PROVIDER", "Android SMS Gateway", "OK", null, "id-1", "Pending");
        });
        when(otpRepository.save(any())).thenAnswer(inv -> {
            MaXacThucOtp arg = inv.getArgument(0);
            stored.set(arg);
            return arg;
        });

        otpService.issueOtp("0912345678", "REGISTER");
        String wrongCode = "000000".equals(issuedCode.get()) ? "999999" : "000000";

        // 4 lần sai đầu trả 400
        for (int i = 1; i <= 4; i++) {
            ResponseStatusException ex = assertThrows(
                    ResponseStatusException.class,
                    () -> otpService.verifyOtp("0912345678", "REGISTER", wrongCode)
            );
            assertEquals(HttpStatus.BAD_REQUEST, ex.getStatusCode());
            assertEquals(i, stored.get().getAttempts());
            assertFalse(stored.get().isUsed());
        }

        // Lần sai thứ 5 khóa OTP với 429
        ResponseStatusException lockEx = assertThrows(
                ResponseStatusException.class,
                () -> otpService.verifyOtp("0912345678", "REGISTER", wrongCode)
        );
        assertEquals(HttpStatus.TOO_MANY_REQUESTS, lockEx.getStatusCode());
        assertTrue(stored.get().isUsed());

        // Thử lại mã đúng sau khi bị khóa vẫn phải fail
        assertThrows(
                ResponseStatusException.class,
                () -> otpService.verifyOtp("0912345678", "REGISTER", issuedCode.get())
        );
    }

    @Test
    void verifyOtpSucceedsWithinExpiryAndRejectsAfterExpiry() {
        AtomicReference<String> issuedCode = new AtomicReference<>();
        AtomicReference<MaXacThucOtp> stored = new AtomicReference<>();

        when(otpRepository.findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc("0912345678", "REGISTER"))
                .thenAnswer(inv -> Optional.ofNullable(stored.get()));
        when(otpRepository.findByPhoneNumberAndPurposeAndCreatedAtAfter(eq("0912345678"), eq("REGISTER"), any()))
                .thenReturn(List.of());
        when(smsProvider.sendOtp(eq("0912345678"), anyString(), eq(5))).thenAnswer(inv -> {
            issuedCode.set(inv.getArgument(1));
            return new SmsSendResult(true, "SMS_PROVIDER", "Android SMS Gateway", "OK", null, "id-2", "Pending");
        });
        when(otpRepository.save(any())).thenAnswer(inv -> {
            MaXacThucOtp arg = inv.getArgument(0);
            stored.set(arg);
            return arg;
        });

        otpService.issueOtp("0912345678", "REGISTER");
        // Mã chứa ký tự chữ bị từ chối trước khi chạm DB
        assertThrows(ResponseStatusException.class, () -> otpService.verifyOtp("0912345678", "REGISTER", "12ab56"));

        // Quá 5 phút + 1 giây -> hết hạn
        clock.advanceSeconds(301);
        ResponseStatusException expiredEx = assertThrows(
                ResponseStatusException.class,
                () -> otpService.verifyOtp("0912345678", "REGISTER", issuedCode.get())
        );
        assertEquals(HttpStatus.BAD_REQUEST, expiredEx.getStatusCode());

        // Nếu reset hạn về còn hiệu lực -> xác thực thành công và đánh dấu đã dùng
        stored.get().setExpiresAt(LocalDateTime.now(clock).plusMinutes(2));
        otpService.verifyOtp("0912345678", "REGISTER", issuedCode.get());
        assertTrue(stored.get().isUsed());
    }

    private static final class MutableClock extends Clock {
        private Instant current;
        private final ZoneId zone;

        private MutableClock(Instant initial, ZoneId zone) {
            this.current = initial;
            this.zone = zone;
        }

        void advanceSeconds(long seconds) {
            this.current = this.current.plusSeconds(seconds);
        }

        @Override
        public ZoneId getZone() { return zone; }

        @Override
        public Clock withZone(ZoneId zone) { return new MutableClock(current, zone); }

        @Override
        public Instant instant() { return current; }
    }
}
