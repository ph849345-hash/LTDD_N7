package vn.smartcook.fridge;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "nguyen_lieu_tu_lanh")
public class NguyenLieuTuLanh {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "nhom_gia_dinh_id")
    private UUID familyGroupId;

    @Column(name = "ten_nguyen_lieu", nullable = false, length = 150)
    private String name;

    @Column(name = "so_luong", nullable = false, precision = 12, scale = 3)
    private BigDecimal quantity;

    @Column(name = "don_vi", nullable = false, length = 30)
    private String unit;

    @Column(name = "phan_loai", nullable = false, length = 60)
    private String category = "Thực phẩm";

    @Column(name = "ngay_mua")
    private LocalDate purchasedDate;

    @Column(name = "han_su_dung")
    private LocalDate expiryDate;

    @Column(name = "anh_url", length = 500)
    private String imageUrl;

    @Column(name = "thuc_pham_id")
    private UUID foodId;

    @Column(name = "khoi_luong_g", precision = 8, scale = 2)
    private BigDecimal weightGrams;

    @Column(name = "trang_thai_che_bien", nullable = false, length = 20)
    private String cookingState = "song";

    @Column(name = "calo_100g", precision = 8, scale = 2)
    private BigDecimal caloriesPer100g;

    @Column(name = "protein_100g", precision = 8, scale = 2)
    private BigDecimal proteinPer100g;

    @Column(name = "carb_100g", precision = 8, scale = 2)
    private BigDecimal carbPer100g;

    @Column(name = "chat_beo_100g", precision = 8, scale = 2)
    private BigDecimal fatPer100g;

    @Column(name = "chat_xo_100g", precision = 8, scale = 2)
    private BigDecimal fiberPer100g;

    @Column(name = "duong_100g", precision = 8, scale = 2)
    private BigDecimal sugarPer100g;

    @Column(name = "natri_mg_100g", precision = 9, scale = 2)
    private BigDecimal sodiumMgPer100g;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
        if (purchasedDate == null) purchasedDate = LocalDate.now();
        if (category == null || category.isBlank()) category = "Thực phẩm";
        if (cookingState == null || cookingState.isBlank()) cookingState = "song";
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public UUID getFamilyGroupId() { return familyGroupId; }
    public void setFamilyGroupId(UUID familyGroupId) { this.familyGroupId = familyGroupId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public BigDecimal getQuantity() { return quantity; }
    public void setQuantity(BigDecimal quantity) { this.quantity = quantity; }
    public String getUnit() { return unit; }
    public void setUnit(String unit) { this.unit = unit; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public LocalDate getPurchasedDate() { return purchasedDate; }
    public void setPurchasedDate(LocalDate purchasedDate) { this.purchasedDate = purchasedDate; }
    public LocalDate getExpiryDate() { return expiryDate; }
    public void setExpiryDate(LocalDate expiryDate) { this.expiryDate = expiryDate; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public UUID getFoodId() { return foodId; }
    public void setFoodId(UUID foodId) { this.foodId = foodId; }
    public BigDecimal getWeightGrams() { return weightGrams; }
    public void setWeightGrams(BigDecimal weightGrams) { this.weightGrams = weightGrams; }
    public String getCookingState() { return cookingState; }
    public void setCookingState(String cookingState) { this.cookingState = cookingState; }
    public BigDecimal getCaloriesPer100g() { return caloriesPer100g; }
    public void setCaloriesPer100g(BigDecimal caloriesPer100g) { this.caloriesPer100g = caloriesPer100g; }
    public BigDecimal getProteinPer100g() { return proteinPer100g; }
    public void setProteinPer100g(BigDecimal proteinPer100g) { this.proteinPer100g = proteinPer100g; }
    public BigDecimal getCarbPer100g() { return carbPer100g; }
    public void setCarbPer100g(BigDecimal carbPer100g) { this.carbPer100g = carbPer100g; }
    public BigDecimal getFatPer100g() { return fatPer100g; }
    public void setFatPer100g(BigDecimal fatPer100g) { this.fatPer100g = fatPer100g; }
    public BigDecimal getFiberPer100g() { return fiberPer100g; }
    public void setFiberPer100g(BigDecimal fiberPer100g) { this.fiberPer100g = fiberPer100g; }
    public BigDecimal getSugarPer100g() { return sugarPer100g; }
    public void setSugarPer100g(BigDecimal sugarPer100g) { this.sugarPer100g = sugarPer100g; }
    public BigDecimal getSodiumMgPer100g() { return sodiumMgPer100g; }
    public void setSodiumMgPer100g(BigDecimal sodiumMgPer100g) { this.sodiumMgPer100g = sodiumMgPer100g; }
    public LocalDateTime getCreatedAt() { return createdAt; }
}
