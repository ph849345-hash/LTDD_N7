package vn.smartcook.auth;

import java.time.LocalDateTime;
import java.util.UUID;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "phien_dang_nhap")
public class PhienDangNhap {
    @Id
    @Column(name = "token_hash", length = 64)
    private String tokenHash;
    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;
    @Column(name = "het_han_luc", nullable = false)
    private LocalDateTime expiresAt;
    @Column(name = "da_thu_hoi", nullable = false)
    private boolean revoked;
    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    protected PhienDangNhap() { }
    public PhienDangNhap(String tokenHash, UUID accountId, LocalDateTime expiresAt) {
        this.tokenHash = tokenHash; this.accountId = accountId; this.expiresAt = expiresAt; this.createdAt = LocalDateTime.now(); this.revoked = false;
    }
    public String getTokenHash() { return tokenHash; }
    public UUID getAccountId() { return accountId; }
    public LocalDateTime getExpiresAt() { return expiresAt; }
    public boolean isRevoked() { return revoked; }
    public void setRevoked(boolean revoked) { this.revoked = revoked; }
}
