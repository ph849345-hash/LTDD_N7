package vn.smartcook.kitchen;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LichSuGiaNguyenLieuRepository extends JpaRepository<LichSuGiaNguyenLieu, UUID> {
    List<LichSuGiaNguyenLieu> findTop200ByAccountIdOrderByCreatedAtDesc(UUID accountId);
    List<LichSuGiaNguyenLieu> findTop20ByAccountIdAndNormalizedNameOrderByCreatedAtDesc(UUID accountId, String normalizedName);
}
