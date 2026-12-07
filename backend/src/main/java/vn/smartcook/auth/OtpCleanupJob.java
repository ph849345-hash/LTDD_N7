package vn.smartcook.auth;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

/**
 * Tự động dọn dẹp các bản ghi OTP đã hết hạn quá 24 giờ.
 */
@Service
@EnableScheduling
@ConditionalOnProperty(name = "smartcook.otp.cleanup-enabled", havingValue = "true", matchIfMissing = true)
public class OtpCleanupJob {
    private static final Logger log = LoggerFactory.getLogger(OtpCleanupJob.class);
    private final OtpService otpService;

    public OtpCleanupJob(OtpService otpService) {
        this.otpService = otpService;
    }

    @Scheduled(fixedDelayString = "${smartcook.otp.cleanup-interval-ms:3600000}")
    public void cleanupExpiredOtps() {
        long deleted = otpService.purgeExpiredOtps();
        if (deleted > 0) {
            log.info("Purged {} expired OTP records.", deleted);
        }
    }
}
