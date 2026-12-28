package vn.smartcook.community;

import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface BaiVietRepository extends JpaRepository<BaiVietCongDong, UUID> {
    List<BaiVietCongDong> findAllByOrderByCreatedAtDesc();

    List<BaiVietCongDong> findAllByOrderByCreatedAtDescIdDesc();

    Page<BaiVietCongDong> findByPrivacyOrderByCreatedAtDesc(String privacy, Pageable pageable);

    Page<BaiVietCongDong> findByPrivacyOrderByCreatedAtDescIdDesc(String privacy, Pageable pageable);

    @Query("""
            SELECT b FROM BaiVietCongDong b
            WHERE b.privacy = :privacy
              AND (b.createdAt < :beforeCreatedAt
                   OR (b.createdAt = :beforeCreatedAt AND b.id < :beforeId))
            ORDER BY b.createdAt DESC, b.id DESC
            """)
    List<BaiVietCongDong> findPublicBeforeCursor(
            @Param("privacy") String privacy,
            @Param("beforeCreatedAt") LocalDateTime beforeCreatedAt,
            @Param("beforeId") UUID beforeId,
            Pageable pageable);

    @Query("""
            SELECT b FROM BaiVietCongDong b
            WHERE b.privacy = :privacy
              AND (b.createdAt > :afterCreatedAt
                   OR (b.createdAt = :afterCreatedAt AND b.id > :afterId))
            ORDER BY b.createdAt DESC, b.id DESC
            """)
    List<BaiVietCongDong> findPublicAfterCursor(
            @Param("privacy") String privacy,
            @Param("afterCreatedAt") LocalDateTime afterCreatedAt,
            @Param("afterId") UUID afterId,
            Pageable pageable);

    Page<BaiVietCongDong> findByAuthorIdOrderByCreatedAtDesc(UUID authorId, Pageable pageable);

    Page<BaiVietCongDong> findByAuthorIdAndPrivacyOrderByCreatedAtDesc(UUID authorId, String privacy, Pageable pageable);

    long countByAuthorId(UUID authorId);

    long countByAuthorIdAndPrivacy(UUID authorId, String privacy);

    @Query("SELECT b.author.id, COUNT(b) FROM BaiVietCongDong b WHERE b.privacy = 'public' AND b.author.id IN :authorIds GROUP BY b.author.id")
    List<Object[]> countPublicPostsGrouped(@Param("authorIds") Collection<UUID> authorIds);
}
