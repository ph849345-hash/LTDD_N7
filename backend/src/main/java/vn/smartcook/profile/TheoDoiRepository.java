package vn.smartcook.profile;

import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface TheoDoiRepository extends JpaRepository<TheoDoiNguoiDung, TheoDoiNguoiDung.TheoDoiId> {
    boolean existsByIdFollowerIdAndIdFollowingId(UUID followerId, UUID followingId);

    void deleteByIdFollowerIdAndIdFollowingId(UUID followerId, UUID followingId);

    long countByIdFollowingId(UUID userId);

    long countByIdFollowerId(UUID userId);

    @Query("SELECT t.id.followingId FROM TheoDoiNguoiDung t WHERE t.id.followerId = :followerId")
    List<UUID> findFollowingIds(@Param("followerId") UUID followerId);

    @Query("SELECT t.id.followerId FROM TheoDoiNguoiDung t WHERE t.id.followingId = :userId ORDER BY t.createdAt DESC")
    List<UUID> findFollowerIds(@Param("userId") UUID userId);

    @Query("SELECT t.id.followingId FROM TheoDoiNguoiDung t WHERE t.id.followerId = :userId ORDER BY t.createdAt DESC")
    List<UUID> findFollowingIdsOrdered(@Param("userId") UUID userId);

    @Query("SELECT t.id.followingId, COUNT(t) FROM TheoDoiNguoiDung t WHERE t.id.followingId IN :userIds GROUP BY t.id.followingId")
    List<Object[]> countFollowersGrouped(@Param("userIds") Collection<UUID> userIds);

    @Query("SELECT t.id.followingId FROM TheoDoiNguoiDung t WHERE t.id.followerId = :viewerId AND t.id.followingId IN :targetIds")
    List<UUID> findViewerFollowingAmong(@Param("viewerId") UUID viewerId, @Param("targetIds") Collection<UUID> targetIds);

    @Query("SELECT t.id.followerId FROM TheoDoiNguoiDung t WHERE t.id.followingId = :viewerId AND t.id.followerId IN :targetIds")
    List<UUID> findMutualFollowerIds(@Param("viewerId") UUID viewerId, @Param("targetIds") Collection<UUID> targetIds);
}
