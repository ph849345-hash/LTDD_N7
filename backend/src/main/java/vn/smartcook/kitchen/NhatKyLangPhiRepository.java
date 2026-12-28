package vn.smartcook.kitchen;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NhatKyLangPhiRepository extends JpaRepository<NhatKyLangPhiThucPham, UUID> {
    List<NhatKyLangPhiThucPham> findByAccountIdAndRecordedAtAfterOrderByRecordedAtDesc(
            UUID accountId, LocalDateTime after);
    List<NhatKyLangPhiThucPham> findByFamilyGroupIdAndRecordedAtAfterOrderByRecordedAtDesc(
            UUID familyGroupId, LocalDateTime after);
}
