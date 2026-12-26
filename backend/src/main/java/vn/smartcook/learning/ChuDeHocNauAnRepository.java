package vn.smartcook.learning;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ChuDeHocNauAnRepository extends JpaRepository<ChuDeHocNauAn, UUID> {
    List<ChuDeHocNauAn> findAllByOrderBySortOrderAsc();
    Optional<ChuDeHocNauAn> findByCode(String code);
}
