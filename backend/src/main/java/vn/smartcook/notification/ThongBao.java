package vn.smartcook.notification;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "thong_bao")
public class ThongBao {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "tieu_de", nullable = false, length = 200)
    private String title;

    @Column(name = "noi_dung", nullable = false, length = 1000)
    private String content;

    @Column(name = "loai", nullable = false, length = 50)
    private String type;

    @Column(name = "da_doc", nullable = false)
    private boolean read = false;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "lien_ket_id")
    private UUID refId;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getContent() { return content; }
    public void setContent(String content) { this.content = content; }
    public String getType() { return type; }
    public void setType(String type) { this.type = type; }
    public boolean isRead() { return read; }
    public void setRead(boolean read) { this.read = read; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public UUID getRefId() { return refId; }
    public void setRefId(UUID refId) { this.refId = refId; }
}
