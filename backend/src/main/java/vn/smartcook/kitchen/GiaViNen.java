package vn.smartcook.kitchen;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "gia_vi_nen")
public class GiaViNen {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "ten_gia_vi", nullable = false, length = 120)
    private String name;

    @Column(name = "ten_chuan_hoa", nullable = false, length = 120)
    private String normalizedName;

    @Column(name = "danh_muc", nullable = false, length = 60)
    private String category = "Gia vị";

    @Column(name = "co_san", nullable = false)
    private boolean inStock = true;

    @Column(name = "don_vi", nullable = false, length = 30)
    private String unit = "chai";

    @Column(name = "gia_tham_khao_vnd", nullable = false)
    private int defaultPriceVnd = 0;

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (updatedAt == null) updatedAt = LocalDateTime.now();
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getNormalizedName() { return normalizedName; }
    public void setNormalizedName(String normalizedName) { this.normalizedName = normalizedName; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public boolean isInStock() { return inStock; }
    public void setInStock(boolean inStock) { this.inStock = inStock; }
    public String getUnit() { return unit; }
    public void setUnit(String unit) { this.unit = unit; }
    public int getDefaultPriceVnd() { return defaultPriceVnd; }
    public void setDefaultPriceVnd(int defaultPriceVnd) { this.defaultPriceVnd = defaultPriceVnd; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(LocalDateTime updatedAt) { this.updatedAt = updatedAt; }
}
