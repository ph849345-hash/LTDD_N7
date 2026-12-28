package vn.smartcook.shopping;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "danh_sach_di_cho")
public class DanhSachDiCho {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "nhom_gia_dinh_id")
    private UUID familyGroupId;

    @Column(name = "ten_nguyen_lieu", nullable = false, length = 150)
    private String name;

    @Column(name = "so_luong", nullable = false, precision = 12, scale = 3)
    private BigDecimal amount;

    @Column(name = "don_vi", nullable = false, length = 30)
    private String unit;

    @Column(name = "gia_du_kien", nullable = false)
    private int price;

    @Column(name = "gia_thuc_te")
    private Integer actualPrice;

    @Column(name = "da_mua", nullable = false)
    private boolean bought = false;

    @Column(name = "ghi_chu", length = 200)
    private String sourceNote;

    @Column(name = "nguon_tao", nullable = false, length = 30)
    private String sourceType = "manual";

    @Column(name = "phan_loai", nullable = false, length = 60)
    private String category = "Thực phẩm khác";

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
    public UUID getFamilyGroupId() { return familyGroupId; }
    public void setFamilyGroupId(UUID familyGroupId) { this.familyGroupId = familyGroupId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public BigDecimal getAmount() { return amount; }
    public void setAmount(BigDecimal amount) { this.amount = amount; }
    public String getUnit() { return unit; }
    public void setUnit(String unit) { this.unit = unit; }
    public int getPrice() { return price; }
    public void setPrice(int price) { this.price = price; }
    public Integer getActualPrice() { return actualPrice; }
    public void setActualPrice(Integer actualPrice) { this.actualPrice = actualPrice; }
    public boolean isBought() { return bought; }
    public void setBought(boolean bought) { this.bought = bought; }
    public String getSourceNote() { return sourceNote; }
    public void setSourceNote(String sourceNote) { this.sourceNote = sourceNote; }
    public String getSourceType() { return sourceType; }
    public void setSourceType(String sourceType) { this.sourceType = sourceType; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public LocalDateTime getCreatedAt() { return createdAt; }
}
