package vn.smartcook.kitchen;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "lich_su_gia_nguyen_lieu")
public class LichSuGiaNguyenLieu {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "ten_nguyen_lieu", nullable = false, length = 150)
    private String name;

    @Column(name = "ten_chuan_hoa", nullable = false, length = 150)
    private String normalizedName;

    @Column(name = "cua_hang", length = 150)
    private String storeName;

    @Column(name = "don_gia_vnd", nullable = false)
    private int unitPriceVnd;

    @Column(name = "don_vi", nullable = false, length = 30)
    private String unit = "phần";

    @Column(name = "so_luong", nullable = false, precision = 12, scale = 3)
    private BigDecimal quantity = BigDecimal.ONE;

    @Column(name = "tong_tien_vnd", nullable = false)
    private int totalPriceVnd;

    @Column(name = "nguon", nullable = false, length = 40)
    private String source = "receipt";

    @Column(name = "ngay_mua", nullable = false)
    private LocalDate purchaseDate;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (purchaseDate == null) purchaseDate = LocalDate.now();
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getNormalizedName() { return normalizedName; }
    public void setNormalizedName(String normalizedName) { this.normalizedName = normalizedName; }
    public String getStoreName() { return storeName; }
    public void setStoreName(String storeName) { this.storeName = storeName; }
    public int getUnitPriceVnd() { return unitPriceVnd; }
    public void setUnitPriceVnd(int unitPriceVnd) { this.unitPriceVnd = unitPriceVnd; }
    public String getUnit() { return unit; }
    public void setUnit(String unit) { this.unit = unit; }
    public BigDecimal getQuantity() { return quantity; }
    public void setQuantity(BigDecimal quantity) { this.quantity = quantity; }
    public int getTotalPriceVnd() { return totalPriceVnd; }
    public void setTotalPriceVnd(int totalPriceVnd) { this.totalPriceVnd = totalPriceVnd; }
    public String getSource() { return source; }
    public void setSource(String source) { this.source = source; }
    public LocalDate getPurchaseDate() { return purchaseDate; }
    public void setPurchaseDate(LocalDate purchaseDate) { this.purchaseDate = purchaseDate; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
}
