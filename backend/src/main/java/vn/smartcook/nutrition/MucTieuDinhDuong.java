package vn.smartcook.nutrition;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "muc_tieu_dinh_duong")
public class MucTieuDinhDuong {
    @Id
    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "calo_ngay", nullable = false)
    private int dailyCalories = 2000;

    @Column(name = "protein_g", nullable = false, precision = 6, scale = 1)
    private BigDecimal proteinG = BigDecimal.valueOf(75.0);

    @Column(name = "carb_g", nullable = false, precision = 6, scale = 1)
    private BigDecimal carbG = BigDecimal.valueOf(250.0);

    @Column(name = "chat_beo_g", nullable = false, precision = 6, scale = 1)
    private BigDecimal fatG = BigDecimal.valueOf(65.0);

    @Column(name = "chat_xo_g", nullable = false, precision = 6, scale = 1)
    private BigDecimal fiberG = BigDecimal.valueOf(25.0);

    @Column(name = "duong_toi_da_g", nullable = false, precision = 6, scale = 1)
    private BigDecimal maxSugarG = BigDecimal.valueOf(50.0);

    @Column(name = "natri_toi_da_mg", nullable = false)
    private int maxSodiumMg = 2000;

    @Column(name = "tu_dong_tinh", nullable = false)
    private boolean autoCalculated = true;

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    @PreUpdate
    void touch() {
        updatedAt = LocalDateTime.now();
    }

    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public int getDailyCalories() { return dailyCalories; }
    public void setDailyCalories(int dailyCalories) { this.dailyCalories = dailyCalories; }
    public BigDecimal getProteinG() { return proteinG; }
    public void setProteinG(BigDecimal proteinG) { this.proteinG = proteinG; }
    public BigDecimal getCarbG() { return carbG; }
    public void setCarbG(BigDecimal carbG) { this.carbG = carbG; }
    public BigDecimal getFatG() { return fatG; }
    public void setFatG(BigDecimal fatG) { this.fatG = fatG; }
    public BigDecimal getFiberG() { return fiberG; }
    public void setFiberG(BigDecimal fiberG) { this.fiberG = fiberG; }
    public BigDecimal getMaxSugarG() { return maxSugarG; }
    public void setMaxSugarG(BigDecimal maxSugarG) { this.maxSugarG = maxSugarG; }
    public int getMaxSodiumMg() { return maxSodiumMg; }
    public void setMaxSodiumMg(int maxSodiumMg) { this.maxSodiumMg = maxSodiumMg; }
    public boolean isAutoCalculated() { return autoCalculated; }
    public void setAutoCalculated(boolean autoCalculated) { this.autoCalculated = autoCalculated; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}
