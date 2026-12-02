package vn.smartcook.auth;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;

class OtpServiceTest {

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
}
