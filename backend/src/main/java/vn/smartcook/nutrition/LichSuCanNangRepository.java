package vn.smartcook.nutrition;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LichSuCanNangRepository extends JpaRepository<LichSuCanNang, UUID> {
    List<LichSuCanNang> findByAccountIdOrderByRecordedDateAscCreatedAtAsc(UUID accountId);

    Optional<LichSuCanNang> findTopByAccountIdAndRecordedDateOrderByCreatedAtDesc(UUID accountId, LocalDate recordedDate);

    Optional<LichSuCanNang> findByIdAndAccountId(UUID id, UUID accountId);
}
