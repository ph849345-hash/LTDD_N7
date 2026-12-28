package vn.smartcook.kitchen;

import jakarta.persistence.*;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "hoa_don_quet")
public class HoaDonQuet {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "nhom_gia_dinh_id")
    private UUID familyGroupId;

    @Column(name = "ten_cua_hang", length = 150)
    private String storeName;

    @Column(name = "ngay_mua")
    private LocalDate purchaseDate;

    @Column(name = "tong_tien", nullable = false)
    private int totalAmount;

    @Column(name = "so_mon", nullable = false)
    private int itemCount;

    @Column(name = "items_json", columnDefinition = "NVARCHAR(MAX)")
    private String itemsJson;

    @Column(name = "da_dong_bo_tu_lanh", nullable = false)
    private boolean syncedToFridge = true;

    @Column(name = "da_dong_bo_di_cho", nullable = false)
    private boolean syncedToShopping = true;

    @Column(name = "ngay_quet", nullable = false)
    private LocalDateTime scannedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (scannedAt == null) scannedAt = LocalDateTime.now();
        if (purchaseDate == null) purchaseDate = LocalDate.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public UUID getFamilyGroupId() { return familyGroupId; }
    public void setFamilyGroupId(UUID familyGroupId) { this.familyGroupId = familyGroupId; }
    public String getStoreName() { return storeName; }
    public void setStoreName(String storeName) { this.storeName = storeName; }
    public LocalDate getPurchaseDate() { return purchaseDate; }
    public void setPurchaseDate(LocalDate purchaseDate) { this.purchaseDate = purchaseDate; }
    public int getTotalAmount() { return totalAmount; }
    public void setTotalAmount(int totalAmount) { this.totalAmount = totalAmount; }
    public int getItemCount() { return itemCount; }
    public void setItemCount(int itemCount) { this.itemCount = itemCount; }
    public String getItemsJson() { return itemsJson; }
    public void setItemsJson(String itemsJson) { this.itemsJson = itemsJson; }
    public boolean isSyncedToFridge() { return syncedToFridge; }
    public void setSyncedToFridge(boolean syncedToFridge) { this.syncedToFridge = syncedToFridge; }
    public boolean isSyncedToShopping() { return syncedToShopping; }
    public void setSyncedToShopping(boolean syncedToShopping) { this.syncedToShopping = syncedToShopping; }
    public LocalDateTime getScannedAt() { return scannedAt; }
    public void setScannedAt(LocalDateTime scannedAt) { this.scannedAt = scannedAt; }
}
