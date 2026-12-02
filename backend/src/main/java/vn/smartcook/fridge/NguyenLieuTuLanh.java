package vn.smartcook.fridge;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

@Entity
@Table(name = "nguyen_lieu_tu_lanh")
public class NguyenLieuTuLanh {
    @Id private UUID id;
    @Column(name = "tai_khoan_id", nullable = false) private UUID accountId;
    @Column(name = "ten_nguyen_lieu", nullable = false, length = 150) private String name;
    @Column(name = "so_luong", nullable = false, precision = 12, scale = 3) private BigDecimal quantity;
    @Column(name = "don_vi", nullable = false, length = 30) private String unit;
    @Column(name = "han_su_dung") private LocalDate expiryDate;
    @Column(name = "ngay_tao", nullable = false) private LocalDateTime createdAt;

    @PrePersist void onCreate() { if (id == null) id = UUID.randomUUID(); if (createdAt == null) createdAt = LocalDateTime.now(); }
    public UUID getId() { return id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public BigDecimal getQuantity() { return quantity; }
    public void setQuantity(BigDecimal quantity) { this.quantity = quantity; }
    public String getUnit() { return unit; }
    public void setUnit(String unit) { this.unit = unit; }
    public LocalDate getExpiryDate() { return expiryDate; }
    public void setExpiryDate(LocalDate expiryDate) { this.expiryDate = expiryDate; }
    public LocalDateTime getCreatedAt() { return createdAt; }
}
