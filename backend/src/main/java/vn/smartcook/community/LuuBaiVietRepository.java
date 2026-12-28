package vn.smartcook.community;

import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface LuuBaiVietRepository extends JpaRepository<LuuBaiViet, LuuBaiViet.BookmarkId> {
    boolean existsByIdPostIdAndIdAccountId(UUID postId, UUID accountId);

    void deleteByIdPostIdAndIdAccountId(UUID postId, UUID accountId);

    void deleteByIdPostId(UUID postId);

    List<LuuBaiViet> findByIdAccountIdOrderByCreatedAtDesc(UUID accountId);

    @Query("SELECT b.id.postId FROM LuuBaiViet b WHERE b.id.accountId = :accountId AND b.id.postId IN :postIds")
    List<UUID> findBookmarkedPostIds(@Param("accountId") UUID accountId, @Param("postIds") Collection<UUID> postIds);
}
