package vn.smartcook.mealplan;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface KeHoachBuaAnRepository extends JpaRepository<KeHoachBuaAn, UUID> {
    Optional<KeHoachBuaAn> findFirstByAccountIdAndActiveTrueOrderByUpdatedAtDesc(UUID accountId);
    Optional<KeHoachBuaAn> findFirstByAccountIdAndWeekStartDateOrderByUpdatedAtDesc(UUID accountId, LocalDate weekStartDate);
    List<KeHoachBuaAn> findByAccountIdOrderByUpdatedAtDesc(UUID accountId);
    Optional<KeHoachBuaAn> findByAccountIdAndIdempotencyKey(UUID accountId, String idempotencyKey);
    Optional<KeHoachBuaAn> findFirstByFamilyGroupIdAndActiveTrueOrderByUpdatedAtDesc(UUID familyGroupId);
    Optional<KeHoachBuaAn> findFirstByFamilyGroupIdAndWeekStartDateOrderByUpdatedAtDesc(UUID familyGroupId, LocalDate weekStartDate);
}
