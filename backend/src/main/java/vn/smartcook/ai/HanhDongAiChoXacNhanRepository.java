package vn.smartcook.ai;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HanhDongAiChoXacNhanRepository extends JpaRepository<HanhDongAiChoXacNhan, UUID> {
    Optional<HanhDongAiChoXacNhan> findByIdAndAccountId(UUID id, UUID accountId);
    List<HanhDongAiChoXacNhan> findTop20ByAccountIdOrderByCreatedAtDesc(UUID accountId);
}
