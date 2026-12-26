package vn.smartcook.recipe;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AnhCongThucRepository extends JpaRepository<AnhCongThuc, UUID> {
    List<AnhCongThuc> findByRecipeIdOrderByIsPrimaryDescUpdatedAtDesc(UUID recipeId);
    Optional<AnhCongThuc> findFirstByRecipeIdAndIsPrimaryTrue(UUID recipeId);
    Optional<AnhCongThuc> findFirstByRecipeIdAndVerificationStatusAndIsPrimaryTrue(UUID recipeId, String verificationStatus);
    List<AnhCongThuc> findByVerificationStatus(String verificationStatus);
    boolean existsByImageUrlAndRecipeIdNotAndVerificationStatusIn(
            String imageUrl,
            UUID recipeId,
            Collection<String> statuses
    );
    void deleteByRecipeId(UUID recipeId);
}
