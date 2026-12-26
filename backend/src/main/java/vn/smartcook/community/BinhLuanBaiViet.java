package vn.smartcook.community;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.UUID;
import vn.smartcook.auth.TaiKhoan;

@Entity
@Table(name = "binh_luan_bai_viet")
public class BinhLuanBaiViet {
    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "bai_viet_id", nullable = false)
    @JsonIgnore
    private BaiVietCongDong post;

    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "tai_khoan_id", nullable = false)
    private TaiKhoan author;

    @Column(name = "noi_dung", nullable = false, length = 1000)
    private String content;

    @Column(name = "binh_luan_cha_id")
    private UUID parentId;

    @Column(name = "tra_loi_tac_gia", length = 120)
    private String replyToAuthor;

    @Column(name = "anh_url", length = 1000)
    private String imageUrl;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "ghim", nullable = false)
    private boolean pinned = false;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public BaiVietCongDong getPost() { return post; }
    public void setPost(BaiVietCongDong post) { this.post = post; }
    public TaiKhoan getAuthor() { return author; }
    public void setAuthor(TaiKhoan author) { this.author = author; }
    public String getContent() { return content; }
    public void setContent(String content) { this.content = content; }
    public UUID getParentId() { return parentId; }
    public void setParentId(UUID parentId) { this.parentId = parentId; }
    public String getReplyToAuthor() { return replyToAuthor; }
    public void setReplyToAuthor(String replyToAuthor) { this.replyToAuthor = replyToAuthor; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public boolean isPinned() { return pinned; }
    public void setPinned(boolean pinned) { this.pinned = pinned; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
}
