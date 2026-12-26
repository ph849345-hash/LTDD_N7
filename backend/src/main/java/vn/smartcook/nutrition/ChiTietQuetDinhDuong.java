package vn.smartcook.nutrition;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.util.UUID;

@Entity
@Table(name = "chi_tiet_quet_dinh_duong")
public class ChiTietQuetDinhDuong {
    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "lich_su_quet_id", nullable = false)
    private LichSuQuetDinhDuong scanHistory;

    @Column(name = "thuc_pham_id")
    private UUID foodId;

    @Column(name = "ten_nguyen_lieu", nullable = false, length = 200)
    private String ingredientName;

    @Column(name = "nhom_thuc_pham", length = 80)
    private String foodGroup;

    @Column(name = "trang_thai_che_bien", nullable = false, length = 20)
    private String cookingState = "chin";

    @Column(name = "khoi_luong_g", nullable = false, precision = 8, scale = 2)
    private BigDecimal weightGrams = BigDecimal.valueOf(100);

    @Column(name = "co_du_lieu_dinh_duong", nullable = false)
    private boolean hasNutritionData = false;

    @Column(name = "calo", precision = 8, scale = 2)
    private BigDecimal calories;

    @Column(name = "protein", precision = 8, scale = 2)
    private BigDecimal protein;

    @Column(name = "carb", precision = 8, scale = 2)
    private BigDecimal carb;

    @Column(name = "chat_beo", precision = 8, scale = 2)
    private BigDecimal fat;

    @Column(name = "chat_xo", precision = 8, scale = 2)
    private BigDecimal fiber;

    @Column(name = "duong", precision = 8, scale = 2)
    private BigDecimal sugar;

    @Column(name = "natri_mg", precision = 9, scale = 2)
    private BigDecimal sodiumMg;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public LichSuQuetDinhDuong getScanHistory() { return scanHistory; }
    public void setScanHistory(LichSuQuetDinhDuong scanHistory) { this.scanHistory = scanHistory; }
    public UUID getFoodId() { return foodId; }
    public void setFoodId(UUID foodId) { this.foodId = foodId; }
    public String getIngredientName() { return ingredientName; }
    public void setIngredientName(String ingredientName) { this.ingredientName = ingredientName; }
    public String getFoodGroup() { return foodGroup; }
    public void setFoodGroup(String foodGroup) { this.foodGroup = foodGroup; }
    public String getCookingState() { return cookingState; }
    public void setCookingState(String cookingState) { this.cookingState = cookingState; }
    public BigDecimal getWeightGrams() { return weightGrams; }
    public void setWeightGrams(BigDecimal weightGrams) { this.weightGrams = weightGrams; }
    public boolean isHasNutritionData() { return hasNutritionData; }
    public void setHasNutritionData(boolean hasNutritionData) { this.hasNutritionData = hasNutritionData; }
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
}
