package vn.smartcook.kitchen;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface GiaViNenRepository extends JpaRepository<GiaViNen, UUID> {
    List<GiaViNen> findByAccountIdOrderByNameAsc(UUID accountId);
    Optional<GiaViNen> findByIdAndAccountId(UUID id, UUID accountId);
    Optional<GiaViNen> findByAccountIdAndNormalizedName(UUID accountId, String normalizedName);
}
