package vn.smartcook.personalization;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ThanhVienGiaDinhRepository extends JpaRepository<ThanhVienGiaDinh, UUID> {
    List<ThanhVienGiaDinh> findByAccountIdOrderByCreatedAtAsc(UUID accountId);
    Optional<ThanhVienGiaDinh> findByIdAndAccountId(UUID id, UUID accountId);
}
