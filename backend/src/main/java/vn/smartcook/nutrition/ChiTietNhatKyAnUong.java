package vn.smartcook.nutrition;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.util.UUID;

@Entity
@Table(name = "chi_tiet_nhat_ky_an_uong")
public class ChiTietNhatKyAnUong {
    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "nhat_ky_id", nullable = false)
    private NhatKyAnUong diary;

    @Column(name = "thuc_pham_id")
    private UUID foodId;

    @Column(name = "ten_nguyen_lieu", nullable = false, length = 200)
    private String ingredientName;

    @Column(name = "khoi_luong_g", nullable = false, precision = 8, scale = 2)
    private BigDecimal weightGrams = BigDecimal.ZERO;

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

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public NhatKyAnUong getDiary() { return diary; }
    public void setDiary(NhatKyAnUong diary) { this.diary = diary; }
    public UUID getFoodId() { return foodId; }
    public void setFoodId(UUID foodId) { this.foodId = foodId; }
    public String getIngredientName() { return ingredientName; }
    public void setIngredientName(String ingredientName) { this.ingredientName = ingredientName; }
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
}
