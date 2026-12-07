package vn.smartcook.auth;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.List;
import java.util.regex.Pattern;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.sms.SmsPhoneUtils;
import vn.smartcook.auth.sms.SmsProvider;
import vn.smartcook.auth.sms.SmsSendResult;

@Service
public class OtpService {
    private static final Pattern VN_PHONE = Pattern.compile("^(0|\\+84|84)(3|5|7|8|9)\\d{8}$");
    private final SecureRandom random = new SecureRandom();
    private final MaXacThucOtpRepository otpRepository;
    private final SmsProvider smsProvider;
    private final Clock clock;

    @Value("${smartcook.otp.length:6}")
    private int otpLength = 6;

    @Value("${smartcook.otp.expiry-minutes:5}")
    private int expiryMinutes = 5;

    @Value("${smartcook.otp.resend-cooldown-seconds:60}")
    private int resendCooldownSeconds = 60;

    @Value("${smartcook.otp.max-verify-attempts:5}")
    private int maxVerifyAttempts = 5;

    @Value("${smartcook.otp.max-sends-per-window:5}")
    private int maxSendsPerWindow = 5;

    @Value("${smartcook.otp.send-window-minutes:60}")
    private int sendWindowMinutes = 60;

    @Value("${smartcook.otp.hmac-secret:smartcook-dev-otp-secret-change-in-prod}")
    private String hmacSecret = "smartcook-dev-otp-secret-change-in-prod";

    @Autowired
    public OtpService(MaXacThucOtpRepository otpRepository, SmsProvider smsProvider, Clock clock) {
        this.otpRepository = otpRepository;
        this.smsProvider = smsProvider;
        this.clock = clock;
    }

    public OtpService(MaXacThucOtpRepository otpRepository, SmsProvider smsProvider) {
        this(otpRepository, smsProvider, Clock.systemDefaultZone());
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
        LocalDateTime now = LocalDateTime.now(clock);

        otpRepository.findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc(phone, purpose).ifPresent(latest -> {
            long elapsed = Duration.between(latest.getLastSentAt(), now).getSeconds();
            if (!latest.isUsed() && elapsed >= 0 && elapsed < resendCooldownSeconds) {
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

        // Gửi SMS trước khi vô hiệu hóa mã cũ và lưu bản ghi mới để không mất trạng thái nếu cổng SMS lỗi
        String otpCode = generateNumericOtp(otpLength);
        SmsSendResult smsResult = smsProvider.sendOtp(phone, otpCode, expiryMinutes);

        for (MaXacThucOtp old : recentSends) {
            if (!old.isUsed()) {
                old.setUsed(true);
                otpRepository.save(old);
            }
        }

        MaXacThucOtp record = new MaXacThucOtp();
        record.setPhoneNumber(phone);
        record.setPurpose(purpose);
        record.setOtpHash(hmacOtp(phone, purpose, otpCode));
        record.setExpiresAt(now.plusMinutes(expiryMinutes));
        record.setLastSentAt(now);
        record.setCreatedAt(now);
        record.setSendCount(recentSends.size() + 1);
        record.setProviderName(smsResult.providerName());
        record.setProviderMessageId(smsResult.providerMessageId());
        record.setDeliveryStatus(smsResult.deliveryStatus());
        otpRepository.save(record);

        return new OtpDispatchResponse(
                phone,
                SmsPhoneUtils.maskPhone(phone),
                smsResult.deliveredToCarrier(),
                smsResult.deliveryMode(),
                smsResult.providerName(),
                smsResult.providerMessageId(),
                resendCooldownSeconds,
                expiryMinutes * 60,
                smsResult.message(),
                smsResult.devOtpPreview()
        );
    }

    @Transactional(noRollbackFor = ResponseStatusException.class)
    public void verifyOtp(String rawPhone, String purpose, String code) {
        String phone = normalizeVietnamesePhone(rawPhone);
        String trimmedCode = code == null ? "" : code.trim();
        if (!trimmedCode.matches("\\d{" + otpLength + "}")) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã OTP phải gồm đúng " + otpLength + " chữ số.");
        }
        MaXacThucOtp record = otpRepository.findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc(phone, purpose)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Chưa có mã OTP nào được gửi tới số này."));

        if (record.isUsed()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã OTP đã được sử dụng. Vui lòng yêu cầu mã mới.");
        }
        if (record.getExpiresAt().isBefore(LocalDateTime.now(clock))) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã OTP đã hết hạn. Vui lòng gửi lại mã mới.");
        }
        if (record.getAttempts() >= maxVerifyAttempts) {
            record.setUsed(true);
            otpRepository.save(record);
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS, "Bạn đã nhập sai quá số lần cho phép. Vui lòng yêu cầu mã OTP mới.");
        }

        String candidateHash = hmacOtp(phone, purpose, trimmedCode);
        boolean matched = MessageDigest.isEqual(
                record.getOtpHash().getBytes(StandardCharsets.UTF_8),
                candidateHash.getBytes(StandardCharsets.UTF_8)
        );
        if (!matched) {
            int nextAttempts = record.getAttempts() + 1;
            record.setAttempts(nextAttempts);
            if (nextAttempts >= maxVerifyAttempts) {
                record.setUsed(true);
            }
            otpRepository.save(record);
            int remaining = Math.max(0, maxVerifyAttempts - nextAttempts);
            throw new ResponseStatusException(
                    remaining > 0 ? HttpStatus.BAD_REQUEST : HttpStatus.TOO_MANY_REQUESTS,
                    remaining > 0
                            ? "Mã OTP chưa chính xác. Bạn còn " + remaining + " lần thử."
                            : "Bạn đã nhập sai quá số lần cho phép. Vui lòng yêu cầu mã mới."
            );
        }

        record.setUsed(true);
        otpRepository.save(record);
    }

    @Transactional
    public long purgeExpiredOtps() {
        LocalDateTime cutoff = LocalDateTime.now(clock).minusHours(24);
        return otpRepository.deleteByExpiresAtBefore(cutoff);
    }

    private String hmacOtp(String phone, String purpose, String otpCode) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            SecretKeySpec keySpec = new SecretKeySpec(hmacSecret.getBytes(StandardCharsets.UTF_8), "HmacSHA256");
            mac.init(keySpec);
            byte[] digest = mac.doFinal((phone + ":" + purpose + ":" + otpCode).getBytes(StandardCharsets.UTF_8));
            StringBuilder result = new StringBuilder(digest.length * 2);
            for (byte b : digest) {
                result.append(String.format("%02x", b));
            }
            return result.toString();
        } catch (Exception ex) {
            throw new IllegalStateException("Không thể xử lý mã OTP.", ex);
        }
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
            String maskedPhone,
            boolean deliveredToCarrier,
            String deliveryMode,
            String providerName,
            String providerMessageId,
            int cooldownSeconds,
            int expiresInSeconds,
            String message,
            String devOtpPreview
    ) {
        public OtpDispatchResponse(
                String phone,
                boolean deliveredToCarrier,
                String deliveryMode,
                String providerName,
                int cooldownSeconds,
                int expiresInSeconds,
                String message,
                String devOtpPreview
        ) {
            this(
                    phone,
                    SmsPhoneUtils.maskPhone(phone),
                    deliveredToCarrier,
                    deliveryMode,
                    providerName,
                    null,
                    cooldownSeconds,
                    expiresInSeconds,
                    message,
                    devOtpPreview
            );
        }
    }
}
