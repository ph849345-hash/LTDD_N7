package vn.smartcook.learning;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MoKhoaChuDeGiaoDienRepository extends JpaRepository<MoKhoaChuDeGiaoDien, MoKhoaChuDeGiaoDien.Pk> {
    List<MoKhoaChuDeGiaoDien> findByAccountId(UUID accountId);
    Optional<MoKhoaChuDeGiaoDien> findByAccountIdAndThemeKey(UUID accountId, String themeKey);
    boolean existsByAccountIdAndThemeKey(UUID accountId, String themeKey);
}
