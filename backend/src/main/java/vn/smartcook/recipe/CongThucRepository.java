package vn.smartcook.recipe;

import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.UUID;

public interface CongThucRepository extends JpaRepository<CongThuc, UUID> {
    List<CongThuc> findByCategoryIgnoreCase(String category);
    List<CongThuc> findByNameContainingIgnoreCase(String keyword);
    List<CongThuc> findByAuthorIdOrderByCreatedAtDesc(UUID authorId);
    List<CongThuc> findByAuthorIdAndPrivacyOrderByCreatedAtDesc(UUID authorId, String privacy);
    long countByAuthorId(UUID authorId);
    long countByAuthorIdAndPrivacy(UUID authorId, String privacy);
}
