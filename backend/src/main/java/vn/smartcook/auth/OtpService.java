package vn.smartcook.auth;

import java.security.SecureRandom;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.List;
import java.util.regex.Pattern;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.sms.SmsProvider;
import vn.smartcook.auth.sms.SmsSendResult;

@Service
public class OtpService {
    private static final Pattern VN_PHONE = Pattern.compile("^(0|\\+84|84)(3|5|7|8|9)\\d{8}$");
    private final SecureRandom random = new SecureRandom();
    private final MaXacThucOtpRepository otpRepository;
    private final SmsProvider smsProvider;

    @Value("${smartcook.otp.length:6}")
    private int otpLength;

    @Value("${smartcook.otp.expiry-minutes:5}")
    private int expiryMinutes;

    @Value("${smartcook.otp.resend-cooldown-seconds:60}")
    private int resendCooldownSeconds;

    @Value("${smartcook.otp.max-verify-attempts:5}")
    private int maxVerifyAttempts;

    @Value("${smartcook.otp.max-sends-per-window:5}")
    private int maxSendsPerWindow;

    @Value("${smartcook.otp.send-window-minutes:60}")
    private int sendWindowMinutes;

    public OtpService(MaXacThucOtpRepository otpRepository, SmsProvider smsProvider) {
        this.otpRepository = otpRepository;
        this.smsProvider = smsProvider;
    }

    public static String normalizeVietnamesePhone(String raw) {
        if (raw == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Số điện thoại không được để trống.");
        }
        String cleaned = raw.replaceAll("[\\s.\\-()]", "");
        if (!VN_PHONE.matcher(cleaned).matches()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Số điện thoại Việt Nam không hợp lệ (ví dụ: 0912345678).");
        }
        if (cleaned.startsWith("+84")) return "0" + cleaned.substring(3);
        if (cleaned.startsWith("84")) return "0" + cleaned.substring(2);
        return cleaned;
    }

    @Transactional
    public OtpDispatchResponse issueOtp(String rawPhone, String purpose) {
        String phone = normalizeVietnamesePhone(rawPhone);
        LocalDateTime now = LocalDateTime.now();

        otpRepository.findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc(phone, purpose).ifPresent(latest -> {
            long elapsed = Duration.between(latest.getLastSentAt(), now).getSeconds();
            if (!latest.isUsed() && elapsed < resendCooldownSeconds) {
                long wait = resendCooldownSeconds - elapsed;
                throw new ResponseStatusException(
                        HttpStatus.TOO_MANY_REQUESTS,
                        "Vui lòng đợi " + wait + " giây trước khi yêu cầu gửi lại mã OTP."
                );
            }
        });

        List<MaXacThucOtp> recentSends = otpRepository.findByPhoneNumberAndPurposeAndCreatedAtAfter(
                phone, purpose, now.minusMinutes(sendWindowMinutes));
        if (recentSends.size() >= maxSendsPerWindow) {
            throw new ResponseStatusException(
                    HttpStatus.TOO_MANY_REQUESTS,
                    "Bạn đã yêu cầu gửi OTP quá số lần cho phép. Vui lòng thử lại sau."
            );
        }

        // Vô hiệu hóa mã cũ chưa dùng
        for (MaXacThucOtp old : recentSends) {
            if (!old.isUsed()) {
                old.setUsed(true);
                otpRepository.save(old);
            }
        }

        String otpCode = generateNumericOtp(otpLength);
        SmsSendResult smsResult = smsProvider.sendOtp(phone, otpCode, expiryMinutes);

        MaXacThucOtp record = new MaXacThucOtp();
        record.setPhoneNumber(phone);
        record.setPurpose(purpose);
        record.setOtpHash(AuthService.sha256(phone + ":" + purpose + ":" + otpCode));
        record.setExpiresAt(now.plusMinutes(expiryMinutes));
        record.setLastSentAt(now);
        record.setSendCount(recentSends.size() + 1);
        otpRepository.save(record);

        return new OtpDispatchResponse(
                phone,
                smsResult.deliveredToCarrier(),
                smsResult.deliveryMode(),
                smsResult.providerName(),
                resendCooldownSeconds,
                expiryMinutes * 60,
                smsResult.message(),
                smsResult.devOtpPreview()
        );
    }

    @Transactional(noRollbackFor = ResponseStatusException.class)
    public void verifyOtp(String rawPhone, String purpose, String code) {
        String phone = normalizeVietnamesePhone(rawPhone);
        if (code == null || code.trim().length() != otpLength) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã OTP phải gồm đúng " + otpLength + " chữ số.");
        }
        MaXacThucOtp record = otpRepository.findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc(phone, purpose)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Chưa có mã OTP nào được gửi tới số này."));

        if (record.isUsed()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã OTP đã được sử dụng. Vui lòng yêu cầu mã mới.");
        }
        if (record.getExpiresAt().isBefore(LocalDateTime.now())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã OTP đã hết hạn. Vui lòng gửi lại mã mới.");
        }
        if (record.getAttempts() >= maxVerifyAttempts) {
            record.setUsed(true);
            otpRepository.save(record);
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS, "Bạn đã nhập sai quá số lần cho phép. Vui lòng yêu cầu mã OTP mới.");
        }

        String candidateHash = AuthService.sha256(phone + ":" + purpose + ":" + code.trim());
        if (!record.getOtpHash().equals(candidateHash)) {
            int nextAttempts = record.getAttempts() + 1;
            record.setAttempts(nextAttempts);
            if (nextAttempts >= maxVerifyAttempts) {
                record.setUsed(true);
            }
            otpRepository.save(record);
            int remaining = Math.max(0, maxVerifyAttempts - nextAttempts);
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    remaining > 0
                            ? "Mã OTP chưa chính xác. Bạn còn " + remaining + " lần thử."
                            : "Bạn đã nhập sai quá số lần cho phép. Vui lòng yêu cầu mã mới."
            );
        }

        record.setUsed(true);
        otpRepository.save(record);
    }

    private String generateNumericOtp(int length) {
        StringBuilder sb = new StringBuilder(length);
        for (int i = 0; i < length; i++) {
            sb.append(random.nextInt(10));
        }
        return sb.toString();
    }

    public record OtpDispatchResponse(
            String phone,
            boolean deliveredToCarrier,
            String deliveryMode,
            String providerName,
            int cooldownSeconds,
            int expiresInSeconds,
            String message,
            String devOtpPreview
    ) { }
}
