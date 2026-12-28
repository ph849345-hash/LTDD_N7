package vn.smartcook.shopping;

import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.UUID;

public interface DiChoRepository extends JpaRepository<DanhSachDiCho, UUID> {
    List<DanhSachDiCho> findByAccountIdOrderByCreatedAtAsc(UUID accountId);
    List<DanhSachDiCho> findByAccountIdOrderByCreatedAtDesc(UUID accountId);
    List<DanhSachDiCho> findByAccountIdAndBoughtTrue(UUID accountId);
    void deleteByAccountId(UUID accountId);
    void deleteByAccountIdAndBoughtTrue(UUID accountId);
    List<DanhSachDiCho> findByFamilyGroupIdOrderByCreatedAtDesc(UUID familyGroupId);
    List<DanhSachDiCho> findByFamilyGroupIdAndBoughtTrue(UUID familyGroupId);
    void deleteByFamilyGroupId(UUID familyGroupId);
    void deleteByFamilyGroupIdAndBoughtTrue(UUID familyGroupId);
}
