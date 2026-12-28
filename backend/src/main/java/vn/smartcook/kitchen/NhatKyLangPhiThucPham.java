package vn.smartcook.kitchen;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "nhat_ky_lang_phi_thuc_pham")
public class NhatKyLangPhiThucPham {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "nhom_gia_dinh_id")
    private UUID familyGroupId;

    @Column(name = "nguyen_lieu_ten", nullable = false, length = 160)
    private String ingredientName;

    @Column(name = "so_luong", nullable = false, precision = 12, scale = 3)
    private BigDecimal quantity = BigDecimal.ONE;

    @Column(name = "don_vi", nullable = false, length = 40)
    private String unit = "phần";

    @Column(name = "trang_thai", nullable = false, length = 30)
    private String status;

    @Column(name = "uoc_tinh_tien_vnd", nullable = false)
    private int estimatedValueVnd;

    @Column(name = "ngay_ghi_nhan", nullable = false)
    private LocalDateTime recordedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (recordedAt == null) recordedAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public UUID getFamilyGroupId() { return familyGroupId; }
    public void setFamilyGroupId(UUID familyGroupId) { this.familyGroupId = familyGroupId; }
    public String getIngredientName() { return ingredientName; }
    public void setIngredientName(String ingredientName) { this.ingredientName = ingredientName; }
    public BigDecimal getQuantity() { return quantity; }
    public void setQuantity(BigDecimal quantity) { this.quantity = quantity; }
    public String getUnit() { return unit; }
    public void setUnit(String unit) { this.unit = unit; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public int getEstimatedValueVnd() { return estimatedValueVnd; }
    public void setEstimatedValueVnd(int estimatedValueVnd) { this.estimatedValueVnd = estimatedValueVnd; }
    public LocalDateTime getRecordedAt() { return recordedAt; }
    public void setRecordedAt(LocalDateTime recordedAt) { this.recordedAt = recordedAt; }
}
