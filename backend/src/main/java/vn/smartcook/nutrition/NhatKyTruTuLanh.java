package vn.smartcook.nutrition;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "nhat_ky_tru_tu_lanh")
public class NhatKyTruTuLanh {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "ma_phien_nau", nullable = false, length = 80)
    private String cookingSessionId;

    @Column(name = "cong_thuc_id")
    private UUID recipeId;

    @Column(name = "ten_mon", length = 200)
    private String dishName;

    @Column(name = "khau_phan_nau", nullable = false, precision = 5, scale = 2)
    private BigDecimal cookedServings = BigDecimal.ONE;

    @Column(name = "so_nguyen_lieu_tru", nullable = false)
    private int deductedCount = 0;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getCookingSessionId() { return cookingSessionId; }
    public void setCookingSessionId(String cookingSessionId) { this.cookingSessionId = cookingSessionId; }
    public UUID getRecipeId() { return recipeId; }
    public void setRecipeId(UUID recipeId) { this.recipeId = recipeId; }
    public String getDishName() { return dishName; }
    public void setDishName(String dishName) { this.dishName = dishName; }
    public BigDecimal getCookedServings() { return cookedServings; }
    public void setCookedServings(BigDecimal cookedServings) { this.cookedServings = cookedServings; }
    public int getDeductedCount() { return deductedCount; }
    public void setDeductedCount(int deductedCount) { this.deductedCount = deductedCount; }
    public LocalDateTime getCreatedAt() { return createdAt; }
}
