package vn.smartcook.ai;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PhienHoiThoaiAiRepository extends JpaRepository<PhienHoiThoaiAi, UUID> {
    List<PhienHoiThoaiAi> findByAccountIdOrderByUpdatedAtDesc(UUID accountId);
    Optional<PhienHoiThoaiAi> findByIdAndAccountId(UUID id, UUID accountId);
}
