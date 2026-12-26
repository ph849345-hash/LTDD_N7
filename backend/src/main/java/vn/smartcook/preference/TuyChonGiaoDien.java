package vn.smartcook.preference;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "tuy_chon_giao_dien")
public class TuyChonGiaoDien {
    @Id
    @Column(name = "tai_khoan_id")
    private UUID accountId;

    @Column(name = "chu_de_mua", nullable = false, length = 30)
    private String seasonalTheme = "classic";

    @Column(name = "che_do_hien_thi", nullable = false, length = 20)
    private String themeMode = "system";

    @Column(name = "hieu_ung_kinh_long", nullable = false)
    private boolean liquidGlassEnabled = true;

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    @PreUpdate
    void touch() {
        updatedAt = LocalDateTime.now();
    }

    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getSeasonalTheme() { return seasonalTheme; }
    public void setSeasonalTheme(String seasonalTheme) { this.seasonalTheme = seasonalTheme; }
    public String getThemeMode() { return themeMode; }
    public void setThemeMode(String themeMode) { this.themeMode = themeMode; }
    public boolean isLiquidGlassEnabled() { return liquidGlassEnabled; }
    public void setLiquidGlassEnabled(boolean liquidGlassEnabled) { this.liquidGlassEnabled = liquidGlassEnabled; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}
