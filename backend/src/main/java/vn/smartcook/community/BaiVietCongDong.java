package vn.smartcook.community;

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
@Table(name = "bai_viet_cong_dong")
public class BaiVietCongDong {
    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "tai_khoan_id", nullable = false)
    private TaiKhoan author;

    @Column(name = "tieu_de", nullable = false, length = 250)
    private String title = "";

    @Column(name = "noi_dung", nullable = false, length = 3000)
    private String content;

    @Column(name = "anh_url", length = 500)
    private String imageUrl;

    @Column(name = "ten_mon_thanh_pham", length = 200)
    private String dishName;

    @Column(name = "so_tim", nullable = false)
    private int likes = 0;

    /**
     * 'public' = Công khai, 'private' = Chỉ mình tôi.
     */
    @Column(name = "quyen_rieng_tu", nullable = false, length = 30)
    private String privacy = "public";

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "loai_bai", nullable = false, length = 30)
    private String postType = "post";

    @Column(name = "so_chia_se", nullable = false)
    private int shares = 0;

    @Column(name = "video_url", length = 500)
    private String videoUrl;

    @Column(name = "la_noi_dung_mau", nullable = false)
    private boolean isDemo = false;

    @Column(name = "cong_thuc_lien_ket_id")
    private UUID linkedRecipeId;

    @OneToMany(mappedBy = "post", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    @Fetch(FetchMode.SUBSELECT)
    @BatchSize(size = 32)
    @OrderBy("createdAt ASC")
    private List<BinhLuanBaiViet> comments = new ArrayList<>();

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public TaiKhoan getAuthor() { return author; }
    public void setAuthor(TaiKhoan author) { this.author = author; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getContent() { return content; }
    public void setContent(String content) { this.content = content; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public String getDishName() { return dishName; }
    public void setDishName(String dishName) { this.dishName = dishName; }
    public int getLikes() { return likes; }
    public void setLikes(int likes) { this.likes = likes; }
    public String getPrivacy() { return privacy; }
    public void setPrivacy(String privacy) { this.privacy = privacy; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
    public String getPostType() { return postType == null || postType.isBlank() ? "post" : postType; }
    public void setPostType(String postType) { this.postType = postType; }
    public int getShares() { return shares; }
    public void setShares(int shares) { this.shares = shares; }
    public String getVideoUrl() { return videoUrl; }
    public void setVideoUrl(String videoUrl) { this.videoUrl = videoUrl; }
    public boolean isDemo() { return isDemo; }
    public void setDemo(boolean demo) { isDemo = demo; }
    public UUID getLinkedRecipeId() { return linkedRecipeId; }
    public void setLinkedRecipeId(UUID linkedRecipeId) { this.linkedRecipeId = linkedRecipeId; }
    public List<BinhLuanBaiViet> getComments() { return comments; }
}
