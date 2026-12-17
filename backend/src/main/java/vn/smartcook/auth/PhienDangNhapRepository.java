package vn.smartcook.auth;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PhienDangNhapRepository extends JpaRepository<PhienDangNhap, String> {
    Optional<PhienDangNhap> findByTokenHashAndRevokedFalseAndExpiresAtAfter(String tokenHash, LocalDateTime now);
    List<PhienDangNhap> findByAccountIdAndRevokedFalse(UUID accountId);
}
