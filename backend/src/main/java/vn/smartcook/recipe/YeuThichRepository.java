package vn.smartcook.recipe;

import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.UUID;

public interface YeuThichRepository extends JpaRepository<YeuThichCongThuc, YeuThichCongThuc.YeuThichId> {
    List<YeuThichCongThuc> findByAccountId(UUID accountId);
    long countByAccountId(UUID accountId);
    boolean existsByAccountIdAndRecipeId(UUID accountId, UUID recipeId);
    void deleteByAccountIdAndRecipeId(UUID accountId, UUID recipeId);
    void deleteByRecipeId(UUID recipeId);
}
