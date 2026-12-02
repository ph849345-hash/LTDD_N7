package vn.smartcook.auth;

import java.time.LocalDateTime;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PhienDangNhapRepository extends JpaRepository<PhienDangNhap, String> {
    Optional<PhienDangNhap> findByTokenHashAndRevokedFalseAndExpiresAtAfter(String tokenHash, LocalDateTime now);
}
