package vn.smartcook.recipe;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface CongThucRepository extends JpaRepository<CongThuc, UUID> {
    List<CongThuc> findByCategoryIgnoreCase(String category);
    List<CongThuc> findByNameContainingIgnoreCase(String keyword);
    List<CongThuc> findByAuthorIdOrderByCreatedAtDesc(UUID authorId);
    List<CongThuc> findByAuthorIdAndPrivacyOrderByCreatedAtDesc(UUID authorId, String privacy);
    long countByAuthorId(UUID authorId);
    long countByAuthorIdAndPrivacy(UUID authorId, String privacy);

    @Query("SELECT c.author.id, COUNT(c) FROM CongThuc c WHERE c.privacy = 'public' AND c.author.id IN :authorIds GROUP BY c.author.id")
    List<Object[]> countPublicRecipesGrouped(@Param("authorIds") Collection<UUID> authorIds);
}
