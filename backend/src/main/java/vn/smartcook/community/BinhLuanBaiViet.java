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

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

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
    public LocalDateTime getCreatedAt() { return createdAt; }
}
