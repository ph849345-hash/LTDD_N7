package vn.smartcook.nutrition;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.*;

@Entity
@Table(name = "lich_su_quet_dinh_duong")
public class LichSuQuetDinhDuong {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "loai_quet", nullable = false, length = 20)
    private String scanType = "mon_an";

    @Column(name = "ten_mon_nhan_dien", nullable = false, length = 200)
    private String detectedDishName;

    @Column(name = "anh_url", length = 500)
    private String imageUrl;

    @Column(name = "khoi_luong_uoc_tinh_g", precision = 8, scale = 2)
    private BigDecimal estimatedWeightGrams;

    @Column(name = "he_so_khau_phan", nullable = false, precision = 5, scale = 2)
    private BigDecimal servingMultiplier = BigDecimal.ONE;

    @Column(name = "tong_calo", precision = 8, scale = 2)
    private BigDecimal totalCalories;

    @Column(name = "tong_protein", precision = 8, scale = 2)
    private BigDecimal totalProtein;

    @Column(name = "tong_carb", precision = 8, scale = 2)
    private BigDecimal totalCarb;

    @Column(name = "tong_chat_beo", precision = 8, scale = 2)
    private BigDecimal totalFat;

    @Column(name = "tong_chat_xo", precision = 8, scale = 2)
    private BigDecimal totalFiber;

    @Column(name = "tong_duong", precision = 8, scale = 2)
    private BigDecimal totalSugar;

    @Column(name = "tong_natri_mg", precision = 9, scale = 2)
    private BigDecimal totalSodiumMg;

    @Column(name = "da_xac_nhan", nullable = false)
    private boolean confirmed = false;

    @Column(name = "model_ai", length = 80)
    private String modelUsed;

    @Column(name = "ghi_chu_ai", length = 500)
    private String aiNote;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @OneToMany(mappedBy = "scanHistory", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    private List<ChiTietQuetDinhDuong> details = new ArrayList<>();

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getScanType() { return scanType; }
    public void setScanType(String scanType) { this.scanType = scanType; }
    public String getDetectedDishName() { return detectedDishName; }
    public void setDetectedDishName(String detectedDishName) { this.detectedDishName = detectedDishName; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public BigDecimal getEstimatedWeightGrams() { return estimatedWeightGrams; }
    public void setEstimatedWeightGrams(BigDecimal estimatedWeightGrams) { this.estimatedWeightGrams = estimatedWeightGrams; }
    public BigDecimal getServingMultiplier() { return servingMultiplier; }
    public void setServingMultiplier(BigDecimal servingMultiplier) { this.servingMultiplier = servingMultiplier; }
    public BigDecimal getTotalCalories() { return totalCalories; }
    public void setTotalCalories(BigDecimal totalCalories) { this.totalCalories = totalCalories; }
    public BigDecimal getTotalProtein() { return totalProtein; }
    public void setTotalProtein(BigDecimal totalProtein) { this.totalProtein = totalProtein; }
    public BigDecimal getTotalCarb() { return totalCarb; }
    public void setTotalCarb(BigDecimal totalCarb) { this.totalCarb = totalCarb; }
    public BigDecimal getTotalFat() { return totalFat; }
    public void setTotalFat(BigDecimal totalFat) { this.totalFat = totalFat; }
    public BigDecimal getTotalFiber() { return totalFiber; }
    public void setTotalFiber(BigDecimal totalFiber) { this.totalFiber = totalFiber; }
    public BigDecimal getTotalSugar() { return totalSugar; }
    public void setTotalSugar(BigDecimal totalSugar) { this.totalSugar = totalSugar; }
    public BigDecimal getTotalSodiumMg() { return totalSodiumMg; }
    public void setTotalSodiumMg(BigDecimal totalSodiumMg) { this.totalSodiumMg = totalSodiumMg; }
    public boolean isConfirmed() { return confirmed; }
    public void setConfirmed(boolean confirmed) { this.confirmed = confirmed; }
    public String getModelUsed() { return modelUsed; }
    public void setModelUsed(String modelUsed) { this.modelUsed = modelUsed; }
    public String getAiNote() { return aiNote; }
    public void setAiNote(String aiNote) { this.aiNote = aiNote; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public List<ChiTietQuetDinhDuong> getDetails() { return details; }
    public void setDetails(List<ChiTietQuetDinhDuong> details) {
        this.details.clear();
        if (details != null) {
            for (ChiTietQuetDinhDuong d : details) {
                d.setScanHistory(this);
                this.details.add(d);
            }
        }
    }
}
