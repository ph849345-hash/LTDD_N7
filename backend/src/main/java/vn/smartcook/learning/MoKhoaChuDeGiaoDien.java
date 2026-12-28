package vn.smartcook.learning;

import jakarta.persistence.*;
import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.Objects;
import java.util.UUID;

@Entity
@Table(name = "mo_khoa_chu_de_giao_dien")
@IdClass(MoKhoaChuDeGiaoDien.Pk.class)
public class MoKhoaChuDeGiaoDien {
    public static class Pk implements Serializable {
        private static final long serialVersionUID = 1L;
        private UUID accountId;
        private String themeKey;

        public Pk() { }
        public Pk(UUID accountId, String themeKey) {
            this.accountId = accountId;
            this.themeKey = themeKey;
        }

        @Override
        public boolean equals(Object o) {
            if (this == o) return true;
            if (!(o instanceof Pk pk)) return false;
            return Objects.equals(accountId, pk.accountId) && Objects.equals(themeKey, pk.themeKey);
        }

        @Override
        public int hashCode() {
            return Objects.hash(accountId, themeKey);
        }
    }

    @Id
    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Id
    @Column(name = "ma_chu_de", nullable = false, length = 40)
    private String themeKey;

    @Column(name = "nguon_mo_khoa", nullable = false, length = 30)
    private String source = "condition";

    @Column(name = "ngay_mo_khoa", nullable = false)
    private LocalDateTime unlockedAt;

    @PrePersist
    void onCreate() {
        if (unlockedAt == null) unlockedAt = LocalDateTime.now();
    }

    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getThemeKey() { return themeKey; }
    public void setThemeKey(String themeKey) { this.themeKey = themeKey; }
    public String getSource() { return source; }
    public void setSource(String source) { this.source = source; }
    public LocalDateTime getUnlockedAt() { return unlockedAt; }
}
