package vn.smartcook.recipe;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface DanhGiaCongThucRepository extends JpaRepository<DanhGiaCongThuc, UUID> {
    List<DanhGiaCongThuc> findByRecipeIdOrderByUpdatedAtDesc(UUID recipeId);
    Optional<DanhGiaCongThuc> findByRecipeIdAndAccount_Id(UUID recipeId, UUID accountId);
    void deleteByRecipeId(UUID recipeId);
}
