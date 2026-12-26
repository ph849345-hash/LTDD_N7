package vn.smartcook.mealplan;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.util.UUID;

@Entity
@Table(name = "chi_tiet_ke_hoach_bua_an")
public class ChiTietKeHoachBuaAn {
    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "ke_hoach_id", nullable = false)
    private KeHoachBuaAn mealPlan;

    @Column(name = "thu_tu_ngay", nullable = false)
    private int dayOrder;

    @Column(name = "ten_ngay", nullable = false, length = 40)
    private String dayLabel;

    @Column(name = "bua_an", nullable = false, length = 20)
    private String mealType;

    @Column(name = "cong_thuc_id")
    private UUID recipeId;

    @Column(name = "ten_mon", nullable = false, length = 200)
    private String dishName;

    @Column(name = "anh_url", length = 500)
    private String imageUrl;

    @Column(name = "khau_phan", nullable = false)
    private int servings = 2;

    @Column(name = "thoi_gian_phut", nullable = false)
    private int minutes = 20;

    @Column(name = "chi_phi", nullable = false)
    private int cost = 0;

    @Column(name = "calo_uoc_tinh", precision = 8, scale = 2)
    private BigDecimal estimatedCalories;

    @Column(name = "tu_ai", nullable = false)
    private boolean aiGenerated = false;

    @Column(name = "nguyen_lieu_json", columnDefinition = "NVARCHAR(MAX)")
    private String ingredientsJson;

    @Column(name = "cac_buoc_json", columnDefinition = "NVARCHAR(MAX)")
    private String stepsJson;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public KeHoachBuaAn getMealPlan() { return mealPlan; }
    public void setMealPlan(KeHoachBuaAn mealPlan) { this.mealPlan = mealPlan; }
    public int getDayOrder() { return dayOrder; }
    public void setDayOrder(int dayOrder) { this.dayOrder = dayOrder; }
    public String getDayLabel() { return dayLabel; }
    public void setDayLabel(String dayLabel) { this.dayLabel = dayLabel; }
    public String getMealType() { return mealType; }
    public void setMealType(String mealType) { this.mealType = mealType; }
    public UUID getRecipeId() { return recipeId; }
    public void setRecipeId(UUID recipeId) { this.recipeId = recipeId; }
    public String getDishName() { return dishName; }
    public void setDishName(String dishName) { this.dishName = dishName; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public int getServings() { return servings; }
    public void setServings(int servings) { this.servings = servings; }
    public int getMinutes() { return minutes; }
    public void setMinutes(int minutes) { this.minutes = minutes; }
    public int getCost() { return cost; }
    public void setCost(int cost) { this.cost = cost; }
    public BigDecimal getEstimatedCalories() { return estimatedCalories; }
    public void setEstimatedCalories(BigDecimal estimatedCalories) { this.estimatedCalories = estimatedCalories; }
    public boolean isAiGenerated() { return aiGenerated; }
    public void setAiGenerated(boolean aiGenerated) { this.aiGenerated = aiGenerated; }
    public String getIngredientsJson() { return ingredientsJson; }
    public void setIngredientsJson(String ingredientsJson) { this.ingredientsJson = ingredientsJson; }
    public String getStepsJson() { return stepsJson; }
    public void setStepsJson(String stepsJson) { this.stepsJson = stepsJson; }
}
