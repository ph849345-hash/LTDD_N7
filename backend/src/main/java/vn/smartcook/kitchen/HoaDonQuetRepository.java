package vn.smartcook.kitchen;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HoaDonQuetRepository extends JpaRepository<HoaDonQuet, UUID> {
    List<HoaDonQuet> findTop20ByAccountIdOrderByScannedAtDesc(UUID accountId);
    List<HoaDonQuet> findTop20ByFamilyGroupIdOrderByScannedAtDesc(UUID familyGroupId);
}
