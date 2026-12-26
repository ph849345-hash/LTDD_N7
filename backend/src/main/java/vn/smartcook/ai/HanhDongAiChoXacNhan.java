package vn.smartcook.ai;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "hanh_dong_ai_cho_xac_nhan")
public class HanhDongAiChoXacNhan {
    public static final String STATUS_PENDING = "PENDING_CONFIRMATION";
    public static final String STATUS_CONFIRMED = "CONFIRMED";
    public static final String STATUS_CANCELLED = "CANCELLED";
    public static final String STATUS_EXPIRED = "EXPIRED";
    public static final String STATUS_FAILED = "FAILED";

    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "phien_id")
    private UUID sessionId;

    @Column(name = "loai_hanh_dong", nullable = false, length = 50)
    private String actionType;

    @Column(name = "tieu_de", nullable = false, length = 200)
    private String title;

    @Column(name = "tom_tat", nullable = false, length = 500)
    private String summary;

    @Column(name = "du_lieu_json", nullable = false, columnDefinition = "NVARCHAR(MAX)")
    private String payloadJson;

    @Column(name = "trang_thai", nullable = false, length = 30)
    private String status = STATUS_PENDING;

    @Column(name = "ket_qua_json", columnDefinition = "NVARCHAR(MAX)")
    private String resultJson;

    @Column(name = "loi_nhan", length = 500)
    private String errorMessage;

    @Column(name = "thoi_diem_tao", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "thoi_diem_het_han", nullable = false)
    private LocalDateTime expiresAt;

    @Column(name = "thoi_diem_xu_ly")
    private LocalDateTime processedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
        if (expiresAt == null) expiresAt = createdAt.plusMinutes(30);
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public UUID getSessionId() { return sessionId; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public String getActionType() { return actionType; }
    public void setActionType(String actionType) { this.actionType = actionType; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getSummary() { return summary; }
    public void setSummary(String summary) { this.summary = summary; }
    public String getPayloadJson() { return payloadJson; }
    public void setPayloadJson(String payloadJson) { this.payloadJson = payloadJson; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public String getResultJson() { return resultJson; }
    public void setResultJson(String resultJson) { this.resultJson = resultJson; }
    public String getErrorMessage() { return errorMessage; }
    public void setErrorMessage(String errorMessage) { this.errorMessage = errorMessage; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public LocalDateTime getExpiresAt() { return expiresAt; }
    public void setExpiresAt(LocalDateTime expiresAt) { this.expiresAt = expiresAt; }
    public LocalDateTime getProcessedAt() { return processedAt; }
    public void setProcessedAt(LocalDateTime processedAt) { this.processedAt = processedAt; }
}
