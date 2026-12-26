package vn.smartcook.learning;

import jakarta.persistence.*;
import java.util.UUID;

@Entity
@Table(name = "bai_hoc_nau_an")
public class BaiHocNauAn {
    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "chu_de_id", nullable = false)
    private ChuDeHocNauAn topic;

    @Column(name = "thu_tu", nullable = false)
    private int sortOrder;

    @Column(name = "tieu_de", nullable = false, length = 200)
    private String title;

    @Column(name = "tom_tat", nullable = false, length = 500)
    private String summary;

    @Column(name = "noi_dung", nullable = false, length = 3000)
    private String content;

    @Column(name = "ky_nang", nullable = false, length = 120)
    private String skillTag;

    @Column(name = "phut_hoc", nullable = false)
    private int durationMinutes = 10;

    @Column(name = "exp_thuong", nullable = false)
    private int rewardExp = 30;

    @Column(name = "cong_thuc_lien_ket_id")
    private UUID linkedRecipeId;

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

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public ChuDeHocNauAn getTopic() { return topic; }
    public int getSortOrder() { return sortOrder; }
    public void setSortOrder(int sortOrder) { this.sortOrder = sortOrder; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getSummary() { return summary; }
    public void setSummary(String summary) { this.summary = summary; }
    public String getContent() { return content; }
    public String getSkillTag() { return skillTag; }
    public int getDurationMinutes() { return durationMinutes; }
    public int getRewardExp() { return rewardExp; }
    public UUID getLinkedRecipeId() { return linkedRecipeId; }
    public void setLinkedRecipeId(UUID linkedRecipeId) { this.linkedRecipeId = linkedRecipeId; }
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
}
