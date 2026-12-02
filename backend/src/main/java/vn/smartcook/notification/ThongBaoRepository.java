package vn.smartcook.notification;

import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.UUID;

public interface ThongBaoRepository extends JpaRepository<ThongBao, UUID> {
    List<ThongBao> findByAccountIdOrderByCreatedAtDesc(UUID accountId);
}
