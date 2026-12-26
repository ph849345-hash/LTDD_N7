package vn.smartcook.recipe;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Báo cáo công thức chưa chính xác (cả bản nháp AI chưa lưu và công thức đã lưu).
 */
@Entity
@Table(name = "bao_cao_cong_thuc")
public class BaoCaoCongThuc {
    @Id
    private UUID id;

    @Column(name = "cong_thuc_id")
    private UUID recipeId;

    @Column(name = "tai_khoan_id")
    private UUID accountId;

    @Column(name = "ten_mon", nullable = false, length = 200)
    private String dishName;

    @Column(name = "nguon_cong_thuc", nullable = false, length = 30)
    private String recipeSource = "AI_GENERATED";

    @Column(name = "ly_do", nullable = false, length = 120)
    private String reason;

    @Column(name = "chi_tiet", length = 1500)
    private String details;

    @Lob
    @Column(name = "noi_dung_json", columnDefinition = "NVARCHAR(MAX)")
    private String snapshotJson;

    @Column(name = "trang_thai", nullable = false, length = 30)
    private String status = "PENDING";

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
        if (status == null || status.isBlank()) status = "PENDING";
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getRecipeId() { return recipeId; }
    public void setRecipeId(UUID recipeId) { this.recipeId = recipeId; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getDishName() { return dishName; }
    public void setDishName(String dishName) { this.dishName = dishName; }
    public String getRecipeSource() { return recipeSource; }
    public void setRecipeSource(String recipeSource) { this.recipeSource = recipeSource; }
    public String getReason() { return reason; }
    public void setReason(String reason) { this.reason = reason; }
    public String getDetails() { return details; }
    public void setDetails(String details) { this.details = details; }
    public String getSnapshotJson() { return snapshotJson; }
    public void setSnapshotJson(String snapshotJson) { this.snapshotJson = snapshotJson; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
}
