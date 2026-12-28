package vn.smartcook.nutrition;

import jakarta.persistence.*;
import org.hibernate.annotations.BatchSize;
import org.hibernate.annotations.Fetch;
import org.hibernate.annotations.FetchMode;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Entity
@Table(name = "nhat_ky_an_uong")
public class NhatKyAnUong {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "ngay_an", nullable = false)
    private LocalDate mealDate;

    @Column(name = "bua_an", nullable = false, length = 20)
    private String mealType;

    @Column(name = "ten_mon", nullable = false, length = 200)
    private String dishName;

    @Column(name = "nguon", nullable = false, length = 30)
    private String source = "manual";

    @Column(name = "cong_thuc_id")
    private UUID recipeId;

    @Column(name = "lich_su_quet_id")
    private UUID scanHistoryId;

    @Column(name = "ma_phien_nau", length = 80)
    private String cookingSessionId;

    @Column(name = "anh_url", length = 500)
    private String imageUrl;

    @Column(name = "he_so_khau_phan", nullable = false, precision = 5, scale = 2)
    private BigDecimal servingMultiplier = BigDecimal.ONE;

    @Column(name = "khoi_luong_g", precision = 8, scale = 2)
    private BigDecimal weightGrams;

    @Column(name = "calo", nullable = false, precision = 8, scale = 2)
    private BigDecimal calories = BigDecimal.ZERO;

    @Column(name = "protein", nullable = false, precision = 8, scale = 2)
    private BigDecimal protein = BigDecimal.ZERO;

    @Column(name = "carb", nullable = false, precision = 8, scale = 2)
    private BigDecimal carb = BigDecimal.ZERO;

    @Column(name = "chat_beo", nullable = false, precision = 8, scale = 2)
    private BigDecimal fat = BigDecimal.ZERO;

    @Column(name = "chat_xo", nullable = false, precision = 8, scale = 2)
    private BigDecimal fiber = BigDecimal.ZERO;

    @Column(name = "duong", nullable = false, precision = 8, scale = 2)
    private BigDecimal sugar = BigDecimal.ZERO;

    @Column(name = "natri_mg", nullable = false, precision = 9, scale = 2)
    private BigDecimal sodiumMg = BigDecimal.ZERO;

    @Column(name = "ghi_chu", length = 400)
    private String note;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @OneToMany(mappedBy = "diary", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    @Fetch(FetchMode.SUBSELECT)
    @BatchSize(size = 32)
    private List<ChiTietNhatKyAnUong> details = new ArrayList<>();

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
        if (mealDate == null) mealDate = LocalDate.now();
        if (mealType == null || mealType.isBlank()) mealType = "trua";
        if (servingMultiplier == null) servingMultiplier = BigDecimal.ONE;
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public LocalDate getMealDate() { return mealDate; }
    public void setMealDate(LocalDate mealDate) { this.mealDate = mealDate; }
    public String getMealType() { return mealType; }
    public void setMealType(String mealType) { this.mealType = mealType; }
    public String getDishName() { return dishName; }
    public void setDishName(String dishName) { this.dishName = dishName; }
    public String getSource() { return source; }
    public void setSource(String source) { this.source = source; }
    public UUID getRecipeId() { return recipeId; }
    public void setRecipeId(UUID recipeId) { this.recipeId = recipeId; }
    public UUID getScanHistoryId() { return scanHistoryId; }
    public void setScanHistoryId(UUID scanHistoryId) { this.scanHistoryId = scanHistoryId; }
    public String getCookingSessionId() { return cookingSessionId; }
    public void setCookingSessionId(String cookingSessionId) { this.cookingSessionId = cookingSessionId; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public BigDecimal getServingMultiplier() { return servingMultiplier; }
    public void setServingMultiplier(BigDecimal servingMultiplier) { this.servingMultiplier = servingMultiplier; }
    public BigDecimal getWeightGrams() { return weightGrams; }
    public void setWeightGrams(BigDecimal weightGrams) { this.weightGrams = weightGrams; }
    public BigDecimal getCalories() { return calories; }
    public void setCalories(BigDecimal calories) { this.calories = calories; }
    public BigDecimal getProtein() { return protein; }
    public void setProtein(BigDecimal protein) { this.protein = protein; }
    public BigDecimal getCarb() { return carb; }
    public void setCarb(BigDecimal carb) { this.carb = carb; }
    public BigDecimal getFat() { return fat; }
    public void setFat(BigDecimal fat) { this.fat = fat; }
    public BigDecimal getFiber() { return fiber; }
    public void setFiber(BigDecimal fiber) { this.fiber = fiber; }
    public BigDecimal getSugar() { return sugar; }
    public void setSugar(BigDecimal sugar) { this.sugar = sugar; }
    public BigDecimal getSodiumMg() { return sodiumMg; }
    public void setSodiumMg(BigDecimal sodiumMg) { this.sodiumMg = sodiumMg; }
    public String getNote() { return note; }
    public void setNote(String note) { this.note = note; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public List<ChiTietNhatKyAnUong> getDetails() { return details; }
    public void setDetails(List<ChiTietNhatKyAnUong> details) { this.details = details; }
}
