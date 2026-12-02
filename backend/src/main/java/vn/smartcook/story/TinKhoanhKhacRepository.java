package vn.smartcook.story;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface TinKhoanhKhacRepository extends JpaRepository<TinKhoanhKhac, UUID> {
    @Query("""
            SELECT s FROM TinKhoanhKhac s
            WHERE s.expiresAt > :now
              AND (s.privacy = 'public' OR (:viewerId IS NOT NULL AND s.author.id = :viewerId))
            ORDER BY s.createdAt DESC
            """)
    List<TinKhoanhKhac> findActiveStoriesVisibleTo(
            @Param("now") LocalDateTime now,
            @Param("viewerId") UUID viewerId);

    @Query("""
            SELECT s FROM TinKhoanhKhac s
            WHERE s.expiresAt > :now
              AND s.author.id = :authorId
              AND (s.privacy = 'public' OR (:viewerId IS NOT NULL AND s.author.id = :viewerId))
            ORDER BY s.createdAt DESC
            """)
    List<TinKhoanhKhac> findActiveByAuthorVisibleTo(
            @Param("now") LocalDateTime now,
            @Param("authorId") UUID authorId,
            @Param("viewerId") UUID viewerId);
}
