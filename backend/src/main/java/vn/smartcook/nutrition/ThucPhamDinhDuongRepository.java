package vn.smartcook.nutrition;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ThucPhamDinhDuongRepository extends JpaRepository<ThucPhamDinhDuong, UUID> {
    Optional<ThucPhamDinhDuong> findFirstByNormalizedNameAndCookingState(String normalizedName, String cookingState);
    List<ThucPhamDinhDuong> findAllByOrderByNameViAsc();
}
