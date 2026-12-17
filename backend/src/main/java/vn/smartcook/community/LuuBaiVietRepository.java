package vn.smartcook.community;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LuuBaiVietRepository extends JpaRepository<LuuBaiViet, LuuBaiViet.BookmarkId> {
    boolean existsByIdPostIdAndIdAccountId(UUID postId, UUID accountId);

    void deleteByIdPostIdAndIdAccountId(UUID postId, UUID accountId);

    void deleteByIdPostId(UUID postId);

    List<LuuBaiViet> findByIdAccountIdOrderByCreatedAtDesc(UUID accountId);
}
