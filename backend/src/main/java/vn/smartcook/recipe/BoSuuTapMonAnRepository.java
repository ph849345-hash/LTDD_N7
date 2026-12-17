package vn.smartcook.recipe;

import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface BoSuuTapMonAnRepository extends JpaRepository<BoSuuTapMonAn, BoSuuTapMonAn.Pk> {
    List<BoSuuTapMonAn> findByCollectionIdOrderByCreatedAtDesc(UUID collectionId);
    List<BoSuuTapMonAn> findByCollectionIdIn(Collection<UUID> collectionIds);
    boolean existsByCollectionIdAndRecipeId(UUID collectionId, UUID recipeId);
    void deleteByCollectionIdAndRecipeId(UUID collectionId, UUID recipeId);
    void deleteByCollectionId(UUID collectionId);
    void deleteByRecipeId(UUID recipeId);
}
