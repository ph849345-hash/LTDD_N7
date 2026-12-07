package vn.smartcook.auth;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MaXacThucOtpRepository extends JpaRepository<MaXacThucOtp, UUID> {
    Optional<MaXacThucOtp> findTopByPhoneNumberAndPurposeOrderByCreatedAtDesc(String phoneNumber, String purpose);
    List<MaXacThucOtp> findByPhoneNumberAndPurposeAndCreatedAtAfter(String phoneNumber, String purpose, LocalDateTime after);
    long deleteByExpiresAtBefore(LocalDateTime cutoff);
}
