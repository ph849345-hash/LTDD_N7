package vn.smartcook.nutrition;

import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NhatKyTruTuLanhRepository extends JpaRepository<NhatKyTruTuLanh, UUID> {
    Optional<NhatKyTruTuLanh> findByAccountIdAndCookingSessionId(UUID accountId, String cookingSessionId);
}
