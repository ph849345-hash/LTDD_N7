package vn.smartcook.nutrition;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "thuc_pham_dinh_duong")
public class ThucPhamDinhDuong {
    @Id
    private UUID id;

    @Column(name = "ten_tieng_viet", nullable = false, length = 200)
    private String nameVi;

    @Column(name = "ten_tieng_anh", length = 200)
    private String nameEn;

    @Column(name = "ten_chuan_hoa", nullable = false, length = 200)
    private String normalizedName;

    @Column(name = "nhom_thuc_pham", nullable = false, length = 80)
    private String foodGroup;

    @Column(name = "trang_thai_che_bien", nullable = false, length = 20)
    private String cookingState = "song";

    @Column(name = "don_vi_mac_dinh", nullable = false, length = 30)
    private String defaultUnit = "g";

    @Column(name = "khoi_luong_khau_phan_g", nullable = false, precision = 8, scale = 2)
    private BigDecimal servingWeightGrams = BigDecimal.valueOf(100);

    @Column(name = "calo_100g", nullable = false, precision = 8, scale = 2)
    private BigDecimal caloriesPer100g = BigDecimal.ZERO;

    @Column(name = "protein_100g", nullable = false, precision = 8, scale = 2)
    private BigDecimal proteinPer100g = BigDecimal.ZERO;

    @Column(name = "carb_100g", nullable = false, precision = 8, scale = 2)
    private BigDecimal carbPer100g = BigDecimal.ZERO;

    @Column(name = "chat_beo_100g", nullable = false, precision = 8, scale = 2)
    private BigDecimal fatPer100g = BigDecimal.ZERO;

    @Column(name = "chat_xo_100g", nullable = false, precision = 8, scale = 2)
    private BigDecimal fiberPer100g = BigDecimal.ZERO;

    @Column(name = "duong_100g", nullable = false, precision = 8, scale = 2)
    private BigDecimal sugarPer100g = BigDecimal.ZERO;

    @Column(name = "natri_mg_100g", nullable = false, precision = 9, scale = 2)
    private BigDecimal sodiumMgPer100g = BigDecimal.ZERO;

    @Column(name = "nguon_du_lieu", nullable = false, length = 120)
    private String dataSource = "USDA FoodData Central";

    @Column(name = "ma_nguon_ngoai", length = 80)
    private String externalSourceId;

    @Column(name = "anh_url", length = 500)
    private String imageUrl;

    @Column(name = "tu_khoa_tim_kiem", nullable = false, length = 500)
    private String searchKeywords = "";

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    @PreUpdate
    void touch() {
        if (id == null) id = UUID.randomUUID();
        updatedAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public String getNameVi() { return nameVi; }
    public void setNameVi(String nameVi) { this.nameVi = nameVi; }
    public String getNameEn() { return nameEn; }
    public void setNameEn(String nameEn) { this.nameEn = nameEn; }
    public String getNormalizedName() { return normalizedName; }
    public void setNormalizedName(String normalizedName) { this.normalizedName = normalizedName; }
    public String getFoodGroup() { return foodGroup; }
    public void setFoodGroup(String foodGroup) { this.foodGroup = foodGroup; }
    public String getCookingState() { return cookingState; }
    public void setCookingState(String cookingState) { this.cookingState = cookingState; }
    public String getDefaultUnit() { return defaultUnit; }
    public void setDefaultUnit(String defaultUnit) { this.defaultUnit = defaultUnit; }
    public BigDecimal getServingWeightGrams() { return servingWeightGrams; }
    public void setServingWeightGrams(BigDecimal servingWeightGrams) { this.servingWeightGrams = servingWeightGrams; }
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
    public String getDataSource() { return dataSource; }
    public void setDataSource(String dataSource) { this.dataSource = dataSource; }
    public String getExternalSourceId() { return externalSourceId; }
    public void setExternalSourceId(String externalSourceId) { this.externalSourceId = externalSourceId; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public String getSearchKeywords() { return searchKeywords; }
    public void setSearchKeywords(String searchKeywords) { this.searchKeywords = searchKeywords; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}
