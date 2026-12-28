package vn.smartcook.community;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LuotThichRepository extends JpaRepository<LuotThichBaiViet, LuotThichBaiViet.LikeId> {
    boolean existsByIdPostIdAndIdAccountId(UUID postId, UUID accountId);
    Optional<LuotThichBaiViet> findByIdPostIdAndIdAccountId(UUID postId, UUID accountId);
    List<LuotThichBaiViet> findByIdPostId(UUID postId);
    List<LuotThichBaiViet> findByIdPostIdIn(Collection<UUID> postIds);
    void deleteByIdPostIdAndIdAccountId(UUID postId, UUID accountId);
}
