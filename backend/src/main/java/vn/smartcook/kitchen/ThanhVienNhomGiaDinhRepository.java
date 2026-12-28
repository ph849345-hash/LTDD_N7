package vn.smartcook.kitchen;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ThanhVienNhomGiaDinhRepository extends JpaRepository<ThanhVienNhomGiaDinh, UUID> {
    Optional<ThanhVienNhomGiaDinh> findByAccountId(UUID accountId);
    List<ThanhVienNhomGiaDinh> findByGroupIdOrderByJoinedAtAsc(UUID groupId);
    void deleteByGroupId(UUID groupId);
}
