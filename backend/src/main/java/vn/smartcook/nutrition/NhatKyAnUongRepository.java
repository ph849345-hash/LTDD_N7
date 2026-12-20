package vn.smartcook.nutrition;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NhatKyAnUongRepository extends JpaRepository<NhatKyAnUong, UUID> {
    List<NhatKyAnUong> findByAccountIdAndMealDateOrderByCreatedAtAsc(UUID accountId, LocalDate mealDate);
    List<NhatKyAnUong> findByAccountIdAndMealDateBetweenOrderByMealDateAscCreatedAtAsc(
            UUID accountId, LocalDate start, LocalDate end);
    Optional<NhatKyAnUong> findByIdAndAccountId(UUID id, UUID accountId);
    Optional<NhatKyAnUong> findByAccountIdAndCookingSessionId(UUID accountId, String cookingSessionId);
}
