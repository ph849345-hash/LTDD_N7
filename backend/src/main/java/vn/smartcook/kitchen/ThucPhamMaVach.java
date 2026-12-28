package vn.smartcook.kitchen;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "danh_muc_ma_vach_thuc_pham")
public class ThucPhamMaVach {
    @Id
    @Column(name = "barcode", nullable = false, length = 32)
    private String barcode;

    @Column(name = "ten_san_pham", nullable = false, length = 180)
    private String productName;

    @Column(name = "thuong_hieu", length = 120)
    private String brand;

    @Column(name = "danh_muc", nullable = false, length = 60)
    private String category = "Thực phẩm";

    @Column(name = "don_vi", nullable = false, length = 40)
    private String unit = "hộp";

    @Column(name = "so_luong_mac_dinh", nullable = false, precision = 10, scale = 2)
    private BigDecimal defaultQuantity = BigDecimal.ONE;

    @Column(name = "khoi_luong_g", precision = 10, scale = 2)
    private BigDecimal weightGrams;

    @Column(name = "han_su_dung_ngay", nullable = false)
    private int shelfLifeDays = 30;

    @Column(name = "calo_100g", precision = 10, scale = 2)
    private BigDecimal caloriesPer100g;

    @Column(name = "dam_100g", precision = 10, scale = 2)
    private BigDecimal proteinPer100g;

    @Column(name = "tinh_bot_100g", precision = 10, scale = 2)
    private BigDecimal carbPer100g;

    @Column(name = "beo_100g", precision = 10, scale = 2)
    private BigDecimal fatPer100g;

    @Column(name = "xo_100g", precision = 10, scale = 2)
    private BigDecimal fiberPer100g;

    @Column(name = "duong_100g", precision = 10, scale = 2)
    private BigDecimal sugarPer100g;

    @Column(name = "natri_mg_100g", precision = 10, scale = 2)
    private BigDecimal sodiumMgPer100g;

    @Column(name = "nguon_du_lieu", nullable = false, length = 80)
    private String dataSource = "SmartCook Catalog";

    @Column(name = "anh_url", length = 500)
    private String imageUrl;

    @Column(name = "tao_boi")
    private UUID createdBy;

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt = LocalDateTime.now();

    public String getBarcode() { return barcode; }
    public void setBarcode(String barcode) { this.barcode = barcode; }
    public String getProductName() { return productName; }
    public void setProductName(String productName) { this.productName = productName; }
    public String getBrand() { return brand; }
    public void setBrand(String brand) { this.brand = brand; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public String getUnit() { return unit; }
    public void setUnit(String unit) { this.unit = unit; }
    public BigDecimal getDefaultQuantity() { return defaultQuantity; }
    public void setDefaultQuantity(BigDecimal defaultQuantity) { this.defaultQuantity = defaultQuantity; }
    public BigDecimal getWeightGrams() { return weightGrams; }
    public void setWeightGrams(BigDecimal weightGrams) { this.weightGrams = weightGrams; }
    public int getShelfLifeDays() { return shelfLifeDays; }
    public void setShelfLifeDays(int shelfLifeDays) { this.shelfLifeDays = shelfLifeDays; }
    public BigDecimal getCaloriesPer100g() { return caloriesPer100g; }
    public void setCaloriesPer100g(BigDecimal caloriesPer100g) { this.caloriesPer100g = caloriesPer100g; }
    public BigDecimal getProteinPer100g() { return proteinPer100g; }
    public void setProteinPer100g(BigDecimal proteinPer100g) { this.proteinPer100g = proteinPer100g; }
    public BigDecimal getCarbPer100g() { return carbPer100g; }
    public void setCarbPer100g(BigDecimal carbPer100g) { this.carbPer100g = carbPer100g; }
    public BigDecimal getFatPer100g() { return fatPer100g; }
    public void setFatPer100g(BigDecimal fatPer100g) { this.fatPer100g = fatPer100g; }
    public BigDecimal getFiberPer100g() { return fiberPer100g; }
    public void setFiberPer100g(BigDecimal fiberPer100g) { this.fiberPer100g = fiberPer100g; }
    public BigDecimal getSugarPer100g() { return sugarPer100g; }
    public void setSugarPer100g(BigDecimal sugarPer100g) { this.sugarPer100g = sugarPer100g; }
    public BigDecimal getSodiumMgPer100g() { return sodiumMgPer100g; }
    public void setSodiumMgPer100g(BigDecimal sodiumMgPer100g) { this.sodiumMgPer100g = sodiumMgPer100g; }
    public String getDataSource() { return dataSource; }
    public void setDataSource(String dataSource) { this.dataSource = dataSource; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public UUID getCreatedBy() { return createdBy; }
    public void setCreatedBy(UUID createdBy) { this.createdBy = createdBy; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(LocalDateTime updatedAt) { this.updatedAt = updatedAt; }
}
