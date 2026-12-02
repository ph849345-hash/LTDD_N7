package vn.smartcook.recipe;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import java.math.BigDecimal;
import java.util.UUID;

@Entity
@Table(name = "nguyen_lieu_cong_thuc")
public class NguyenLieuCongThuc {
    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "cong_thuc_id", nullable = false)
    @JsonIgnore
    private CongThuc recipe;

    @Column(name = "ten_nguyen_lieu", nullable = false, length = 150)
    private String name;

    @Column(name = "so_luong", nullable = false, precision = 12, scale = 3)
    private BigDecimal amount;

    @Column(name = "don_vi", nullable = false, length = 30)
    private String unit;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public CongThuc getRecipe() { return recipe; }
    public void setRecipe(CongThuc recipe) { this.recipe = recipe; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public BigDecimal getAmount() { return amount; }
    public void setAmount(BigDecimal amount) { this.amount = amount; }
    public String getUnit() { return unit; }
    public void setUnit(String unit) { this.unit = unit; }
}
