package vn.smartcook.kitchen;

import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NhomGiaDinhRepository extends JpaRepository<NhomGiaDinh, UUID> {
    Optional<NhomGiaDinh> findByInviteCodeIgnoreCase(String inviteCode);
}
