package vn.smartcook.ai;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "tin_nhan_hoi_thoai_ai")
public class TinNhanHoiThoaiAi {
    @Id
    private UUID id;

    @Column(name = "phien_id", nullable = false)
    private UUID sessionId;

    @Column(name = "vai_tro", nullable = false, length = 20)
    private String role; // user | assistant

    @Column(name = "intent", length = 60)
    private String intent;

    @Column(name = "noi_dung", nullable = false, columnDefinition = "NVARCHAR(MAX)")
    private String content;

    @Column(name = "noi_dung_giau", columnDefinition = "NVARCHAR(MAX)")
    private String richContent;

    @Column(name = "hanh_dong_id")
    private UUID actionId;

    @Column(name = "metadata_json", columnDefinition = "NVARCHAR(MAX)")
    private String metadataJson;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getSessionId() { return sessionId; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public String getRole() { return role; }
    public void setRole(String role) { this.role = role; }
    public String getIntent() { return intent; }
    public void setIntent(String intent) { this.intent = intent; }
    public String getContent() { return content; }
    public void setContent(String content) { this.content = content; }
    public String getRichContent() { return richContent; }
    public void setRichContent(String richContent) { this.richContent = richContent; }
    public UUID getActionId() { return actionId; }
    public void setActionId(UUID actionId) { this.actionId = actionId; }
    public String getMetadataJson() { return metadataJson; }
    public void setMetadataJson(String metadataJson) { this.metadataJson = metadataJson; }
    public LocalDateTime getCreatedAt() { return createdAt; }
}
