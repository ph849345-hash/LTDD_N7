package vn.smartcook.auth;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface TaiKhoanRepository extends JpaRepository<TaiKhoan, UUID> {
    Optional<TaiKhoan> findByEmailIgnoreCase(String email);
    boolean existsByEmailIgnoreCase(String email);
    Optional<TaiKhoan> findByPhoneNumber(String phoneNumber);
    boolean existsByPhoneNumber(String phoneNumber);
    Optional<TaiKhoan> findByUsernameIgnoreCase(String username);
    boolean existsByUsernameIgnoreCase(String username);

    @Query("""
            SELECT t FROM TaiKhoan t
            WHERE t.active = true AND t.discoverable = true
              AND (:excludeId IS NULL OR t.id <> :excludeId)
            ORDER BY t.createdAt DESC
            """)
    List<TaiKhoan> findNewestDiscoverable(@Param("excludeId") UUID excludeId, Pageable pageable);

    @Query("""
            SELECT t FROM TaiKhoan t
            WHERE t.active = true AND t.discoverable = true
              AND (:excludeId IS NULL OR t.id <> :excludeId)
              AND (
                   LOWER(t.fullName) LIKE LOWER(CONCAT('%', :q, '%'))
                OR (t.username IS NOT NULL AND LOWER(t.username) LIKE LOWER(CONCAT('%', :q, '%')))
                OR (t.bio IS NOT NULL AND LOWER(t.bio) LIKE LOWER(CONCAT('%', :q, '%')))
                OR (t.specialty IS NOT NULL AND LOWER(t.specialty) LIKE LOWER(CONCAT('%', :q, '%')))
                OR (t.roleBadge IS NOT NULL AND LOWER(t.roleBadge) LIKE LOWER(CONCAT('%', :q, '%')))
              )
            ORDER BY t.createdAt DESC
            """)
    List<TaiKhoan> searchDiscoverable(
            @Param("q") String q,
            @Param("excludeId") UUID excludeId,
            Pageable pageable);
}
