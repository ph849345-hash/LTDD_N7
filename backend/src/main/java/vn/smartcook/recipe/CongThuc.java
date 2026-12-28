package vn.smartcook.recipe;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.hibernate.annotations.BatchSize;
import org.hibernate.annotations.Fetch;
import org.hibernate.annotations.FetchMode;
import vn.smartcook.auth.TaiKhoan;

@Entity
@Table(name = "cong_thuc")
public class CongThuc {
    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "tai_khoan_id")
    private TaiKhoan author;

    @Column(name = "ten_mon", nullable = false, length = 200)
    private String name;

    @Column(name = "danh_muc", nullable = false, length = 100)
    private String category;

    @Column(name = "thoi_gian_phut", nullable = false)
    private int minutes;

    @Column(name = "thoi_gian_chuan_bi_phut")
    private Integer prepMinutes;

    @Column(name = "do_kho", nullable = false, length = 50)
    private String difficulty;

    @Column(name = "chi_phi", nullable = false)
    private int cost;

    @Column(name = "khau_phan", nullable = false)
    private int servings = 2;

    @Column(name = "mo_ta", nullable = false, length = 1000)
    private String description;

    @Column(name = "anh_url", length = 500)
    private String imageUrl;

    @Column(name = "anh_thumbnail_url", length = 500)
    private String thumbnailUrl;

    @Column(name = "loai_anh", length = 30)
    private String imageType;

    @Column(name = "trang_thai_anh", nullable = false, length = 20)
    private String verificationStatus = "PENDING";

    @Column(name = "nguon_anh", length = 100)
    private String imageSource;

    @Column(name = "ghi_chu_ban_quyen", length = 300)
    private String licenseInformation;

    /**
     * 'public' = Công khai, 'private' = Chỉ mình tôi.
     */
    @Column(name = "quyen_rieng_tu", nullable = false, length = 30)
    private String privacy = "public";

    @Column(name = "nguon_cong_thuc", nullable = false, length = 30)
    private String recipeSource = "VERIFIED_LIBRARY";

    @Column(name = "trang_thai_noi_dung", nullable = false, length = 30)
    private String contentVerificationStatus = "VERIFIED";

    @Column(name = "dung_cu_json", length = 2000)
    private String toolsJson;

    @Column(name = "meo_che_bien", length = 2000)
    private String tips;

    @Column(name = "luu_y_an_toan", length = 1000)
    private String safetyNotes;

    @Column(name = "dinh_duong_uoc_tinh_json", length = 2000)
    private String nutritionEstimateJson;

    @Column(name = "ghi_chu_bien_the", length = 1000)
    private String regionVariantsNote;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @OneToMany(mappedBy = "recipe", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    @Fetch(FetchMode.SUBSELECT)
    @BatchSize(size = 32)
    @OrderBy("id ASC")
    private List<NguyenLieuCongThuc> ingredients = new ArrayList<>();

    @OneToMany(mappedBy = "recipe", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    @Fetch(FetchMode.SUBSELECT)
    @BatchSize(size = 32)
    @OrderBy("stepNumber ASC")
    private List<BuocNau> steps = new ArrayList<>();

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public TaiKhoan getAuthor() { return author; }
    public void setAuthor(TaiKhoan author) { this.author = author; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public int getMinutes() { return minutes; }
    public void setMinutes(int minutes) { this.minutes = minutes; }
    public Integer getPrepMinutes() { return prepMinutes; }
    public void setPrepMinutes(Integer prepMinutes) { this.prepMinutes = prepMinutes; }

    public int effectivePrepMinutes() {
        if (prepMinutes != null && prepMinutes >= 0) {
            return Math.min(prepMinutes, Math.max(0, minutes - 1));
        }
        if (minutes <= 10) return Math.max(1, minutes / 3);
        if (minutes <= 20) return 5;
        if (minutes <= 35) return 10;
        return 15;
    }

    public int effectiveCookMinutes() {
        int prep = effectivePrepMinutes();
        return Math.max(1, minutes - prep);
    }
    public String getDifficulty() { return difficulty; }
    public void setDifficulty(String difficulty) { this.difficulty = difficulty; }
    public int getCost() { return cost; }
    public void setCost(int cost) { this.cost = cost; }
    public int getServings() { return servings; }
    public void setServings(int servings) { this.servings = servings; }
    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public String getThumbnailUrl() { return thumbnailUrl; }
    public void setThumbnailUrl(String thumbnailUrl) { this.thumbnailUrl = thumbnailUrl; }
    public String getImageType() { return imageType; }
    public void setImageType(String imageType) { this.imageType = imageType; }
    public String getVerificationStatus() { return verificationStatus; }
    public void setVerificationStatus(String verificationStatus) { this.verificationStatus = verificationStatus; }
    public String getImageSource() { return imageSource; }
    public void setImageSource(String imageSource) { this.imageSource = imageSource; }
    public String getLicenseInformation() { return licenseInformation; }
    public void setLicenseInformation(String licenseInformation) { this.licenseInformation = licenseInformation; }
    public String getPrivacy() { return privacy; }
    public void setPrivacy(String privacy) { this.privacy = privacy; }
    public String getRecipeSource() { return recipeSource; }
    public void setRecipeSource(String recipeSource) { this.recipeSource = recipeSource; }
    public String getContentVerificationStatus() { return contentVerificationStatus; }
    public void setContentVerificationStatus(String contentVerificationStatus) { this.contentVerificationStatus = contentVerificationStatus; }
    public String getToolsJson() { return toolsJson; }
    public void setToolsJson(String toolsJson) { this.toolsJson = toolsJson; }
    public String getTips() { return tips; }
    public void setTips(String tips) { this.tips = tips; }
    public String getSafetyNotes() { return safetyNotes; }
    public void setSafetyNotes(String safetyNotes) { this.safetyNotes = safetyNotes; }
    public String getNutritionEstimateJson() { return nutritionEstimateJson; }
    public void setNutritionEstimateJson(String nutritionEstimateJson) { this.nutritionEstimateJson = nutritionEstimateJson; }
    public String getRegionVariantsNote() { return regionVariantsNote; }
    public void setRegionVariantsNote(String regionVariantsNote) { this.regionVariantsNote = regionVariantsNote; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public List<NguyenLieuCongThuc> getIngredients() { return ingredients; }
    public void setIngredients(List<NguyenLieuCongThuc> ingredients) { this.ingredients = ingredients; }
    public List<BuocNau> getSteps() { return steps; }
    public void setSteps(List<BuocNau> steps) { this.steps = steps; }
}
