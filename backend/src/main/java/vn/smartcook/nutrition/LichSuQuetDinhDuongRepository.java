package vn.smartcook.nutrition;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LichSuQuetDinhDuongRepository extends JpaRepository<LichSuQuetDinhDuong, UUID> {
    List<LichSuQuetDinhDuong> findByAccountIdOrderByCreatedAtDesc(UUID accountId);
}
