package vn.smartcook.ai;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.*;

@Entity
@Table(name = "phien_hoi_thoai_ai")
public class PhienHoiThoaiAi {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "tieu_de", nullable = false, length = 200)
    private String title = "Trợ lý SmartCook AI";

    @Column(name = "ngu_canh_cuoi_json", columnDefinition = "NVARCHAR(MAX)")
    private String workingContextJson;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        LocalDateTime now = LocalDateTime.now();
        if (createdAt == null) createdAt = now;
        updatedAt = now;
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getWorkingContextJson() { return workingContextJson; }
    public void setWorkingContextJson(String workingContextJson) { this.workingContextJson = workingContextJson; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}
