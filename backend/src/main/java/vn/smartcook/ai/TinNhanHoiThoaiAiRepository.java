package vn.smartcook.ai;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface TinNhanHoiThoaiAiRepository extends JpaRepository<TinNhanHoiThoaiAi, UUID> {
    List<TinNhanHoiThoaiAi> findBySessionIdOrderByCreatedAtAsc(UUID sessionId);

    List<TinNhanHoiThoaiAi> findTop9BySessionIdOrderByCreatedAtDesc(UUID sessionId);
}
