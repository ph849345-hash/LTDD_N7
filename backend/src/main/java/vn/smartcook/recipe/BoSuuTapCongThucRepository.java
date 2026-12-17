package vn.smartcook.recipe;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface BoSuuTapCongThucRepository extends JpaRepository<BoSuuTapCongThuc, UUID> {
    List<BoSuuTapCongThuc> findByAccountIdOrderByCreatedAtAsc(UUID accountId);
    Optional<BoSuuTapCongThuc> findByIdAndAccountId(UUID id, UUID accountId);
    List<BoSuuTapCongThuc> findByIsPublicTrueOrderByCreatedAtDesc();
}
