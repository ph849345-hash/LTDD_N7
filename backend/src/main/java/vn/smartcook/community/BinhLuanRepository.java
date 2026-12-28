package vn.smartcook.community;

import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.UUID;

public interface BinhLuanRepository extends JpaRepository<BinhLuanBaiViet, UUID> {
    List<BinhLuanBaiViet> findByPostIdOrderByCreatedAtAsc(UUID postId);

    List<BinhLuanBaiViet> findByAuthorIdOrderByCreatedAtDesc(UUID authorId);
}
