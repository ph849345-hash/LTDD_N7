package vn.smartcook.fridge;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NguyenLieuRepository extends JpaRepository<NguyenLieuTuLanh, UUID> {
    List<NguyenLieuTuLanh> findByAccountIdOrderByExpiryDateAsc(UUID accountId);
    Optional<NguyenLieuTuLanh> findByIdAndAccountId(UUID id, UUID accountId);
    List<NguyenLieuTuLanh> findByFamilyGroupIdOrderByExpiryDateAsc(UUID familyGroupId);
    Optional<NguyenLieuTuLanh> findByIdAndFamilyGroupId(UUID id, UUID familyGroupId);
}
