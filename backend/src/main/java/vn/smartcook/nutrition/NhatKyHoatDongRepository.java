package vn.smartcook.nutrition;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NhatKyHoatDongRepository extends JpaRepository<NhatKyHoatDong, UUID> {
    List<NhatKyHoatDong> findByAccountIdOrderByActivityDateDescCreatedAtDesc(UUID accountId);

    List<NhatKyHoatDong> findByAccountIdAndActivityDateGreaterThanEqualOrderByActivityDateDescCreatedAtDesc(
            UUID accountId,
            LocalDate fromDate
    );

    Optional<NhatKyHoatDong> findByIdAndAccountId(UUID id, UUID accountId);
}
