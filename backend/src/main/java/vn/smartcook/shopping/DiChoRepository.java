package vn.smartcook.shopping;

import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.UUID;

public interface DiChoRepository extends JpaRepository<DanhSachDiCho, UUID> {
    List<DanhSachDiCho> findByAccountIdOrderByCreatedAtAsc(UUID accountId);
    List<DanhSachDiCho> findByAccountIdAndBoughtTrue(UUID accountId);
}
