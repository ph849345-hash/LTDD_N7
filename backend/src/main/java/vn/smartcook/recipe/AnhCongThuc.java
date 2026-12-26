package vn.smartcook.recipe;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Lưu trữ & theo dõi kiểm duyệt từng hình ảnh của công thức nấu ăn (nguồn, bản quyền, AI Vision).
 */
@Entity
@Table(name = "anh_cong_thuc")
public class AnhCongThuc {

    @Id
    private UUID id;

    @Column(name = "cong_thuc_id", nullable = false)
    private UUID recipeId;

    @Column(name = "image_url", nullable = false, length = 500)
    private String imageUrl;

    @Column(name = "thumbnail_url", length = 500)
    private String thumbnailUrl;

    @Column(name = "storage_key", length = 300)
    private String storageKey;

    @Column(name = "image_source", nullable = false, length = 40)
    private String imageSource = "LOCAL_ASSET";

    @Column(name = "image_type", nullable = false, length = 30)
    private String imageType = "VERIFIED_ASSET";

    @Column(name = "source_url", length = 1000)
    private String sourceUrl;

    @Column(name = "attribution", length = 300)
    private String attribution;

    @Column(name = "license_information", length = 300)
    private String licenseInformation;

    @Column(name = "verification_status", nullable = false, length = 20)
    private String verificationStatus = "PENDING";

    @Column(name = "vision_confidence", precision = 5, scale = 2)
    private BigDecimal visionConfidence;

    @Column(name = "detected_dish", length = 255)
    private String detectedDish;

    @Column(name = "detected_ingredients", length = 1000)
    private String detectedIngredients;

    @Column(name = "mismatch_reasons", length = 1000)
    private String mismatchReasons;

    @Column(name = "verified_at")
    private LocalDateTime verifiedAt;

    @Column(name = "is_primary", nullable = false)
    private boolean isPrimary;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        LocalDateTime now = LocalDateTime.now();
        if (createdAt == null) createdAt = now;
        if (updatedAt == null) updatedAt = now;
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getRecipeId() { return recipeId; }
    public void setRecipeId(UUID recipeId) { this.recipeId = recipeId; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public String getThumbnailUrl() { return thumbnailUrl; }
    public void setThumbnailUrl(String thumbnailUrl) { this.thumbnailUrl = thumbnailUrl; }
    public String getStorageKey() { return storageKey; }
    public void setStorageKey(String storageKey) { this.storageKey = storageKey; }
    public String getImageSource() { return imageSource; }
    public void setImageSource(String imageSource) { this.imageSource = imageSource; }
    public String getImageType() { return imageType; }
    public void setImageType(String imageType) { this.imageType = imageType; }
    public String getSourceUrl() { return sourceUrl; }
    public void setSourceUrl(String sourceUrl) { this.sourceUrl = sourceUrl; }
    public String getAttribution() { return attribution; }
    public void setAttribution(String attribution) { this.attribution = attribution; }
    public String getLicenseInformation() { return licenseInformation; }
    public void setLicenseInformation(String licenseInformation) { this.licenseInformation = licenseInformation; }
    public String getVerificationStatus() { return verificationStatus; }
    public void setVerificationStatus(String verificationStatus) { this.verificationStatus = verificationStatus; }
    public BigDecimal getVisionConfidence() { return visionConfidence; }
    public void setVisionConfidence(BigDecimal visionConfidence) { this.visionConfidence = visionConfidence; }
    public String getDetectedDish() { return detectedDish; }
    public void setDetectedDish(String detectedDish) { this.detectedDish = detectedDish; }
    public String getDetectedIngredients() { return detectedIngredients; }
    public void setDetectedIngredients(String detectedIngredients) { this.detectedIngredients = detectedIngredients; }
    public String getMismatchReasons() { return mismatchReasons; }
    public void setMismatchReasons(String mismatchReasons) { this.mismatchReasons = mismatchReasons; }
    public LocalDateTime getVerifiedAt() { return verifiedAt; }
    public void setVerifiedAt(LocalDateTime verifiedAt) { this.verifiedAt = verifiedAt; }
    public boolean isPrimary() { return isPrimary; }
    public void setPrimary(boolean primary) { isPrimary = primary; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(LocalDateTime updatedAt) { this.updatedAt = updatedAt; }
}
