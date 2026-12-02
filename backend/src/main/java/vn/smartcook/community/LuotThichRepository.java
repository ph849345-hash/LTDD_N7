package vn.smartcook.community;

import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LuotThichRepository extends JpaRepository<LuotThichBaiViet, LuotThichBaiViet.LikeId> {
    boolean existsByIdPostIdAndIdAccountId(UUID postId, UUID accountId);
    void deleteByIdPostIdAndIdAccountId(UUID postId, UUID accountId);
}
