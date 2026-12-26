package vn.smartcook.recipe;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface BaoCaoCongThucRepository extends JpaRepository<BaoCaoCongThuc, UUID> {
    List<BaoCaoCongThuc> findByRecipeIdOrderByCreatedAtDesc(UUID recipeId);
    List<BaoCaoCongThuc> findByAccountIdOrderByCreatedAtDesc(UUID accountId);
}
