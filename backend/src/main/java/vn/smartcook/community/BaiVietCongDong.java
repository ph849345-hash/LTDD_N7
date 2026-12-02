package vn.smartcook.community;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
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

    @OneToMany(mappedBy = "post", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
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
    public List<BinhLuanBaiViet> getComments() { return comments; }
}
