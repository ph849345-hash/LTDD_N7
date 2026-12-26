package vn.smartcook.learning;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface TienTrinhBaiHocRepository extends JpaRepository<TienTrinhBaiHoc, TienTrinhBaiHoc.Pk> {
    List<TienTrinhBaiHoc> findByAccountId(UUID accountId);
    boolean existsByAccountIdAndLessonId(UUID accountId, UUID lessonId);
}
