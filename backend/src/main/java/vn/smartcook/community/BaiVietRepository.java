package vn.smartcook.community;

import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

public interface BaiVietRepository extends JpaRepository<BaiVietCongDong, UUID> {
    List<BaiVietCongDong> findAllByOrderByCreatedAtDesc();

    Page<BaiVietCongDong> findByPrivacyOrderByCreatedAtDesc(String privacy, Pageable pageable);

    Page<BaiVietCongDong> findByAuthorIdOrderByCreatedAtDesc(UUID authorId, Pageable pageable);

    Page<BaiVietCongDong> findByAuthorIdAndPrivacyOrderByCreatedAtDesc(UUID authorId, String privacy, Pageable pageable);

    long countByAuthorId(UUID authorId);

    long countByAuthorIdAndPrivacy(UUID authorId, String privacy);
}
