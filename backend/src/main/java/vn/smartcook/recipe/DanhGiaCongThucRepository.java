package vn.smartcook.recipe;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface DanhGiaCongThucRepository extends JpaRepository<DanhGiaCongThuc, UUID> {
    List<DanhGiaCongThuc> findByRecipeIdOrderByUpdatedAtDesc(UUID recipeId);
    Optional<DanhGiaCongThuc> findByRecipeIdAndAccount_Id(UUID recipeId, UUID accountId);
    void deleteByRecipeId(UUID recipeId);

    @Query("""
            SELECT r.recipeId,
                   COUNT(r),
                   AVG(CAST(r.rating AS double)),
                   SUM(CASE WHEN r.cookedTested = true THEN 1 ELSE 0 END),
                   AVG(CASE WHEN r.accuracyRating IS NOT NULL THEN CAST(r.accuracyRating AS double) ELSE NULL END)
            FROM DanhGiaCongThuc r
            WHERE r.recipeId IN :recipeIds
            GROUP BY r.recipeId
            """)
    List<Object[]> summarizeByRecipeIds(@Param("recipeIds") Collection<UUID> recipeIds);
}
