package vn.smartcook.nutrition;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "nhat_ky_hoat_dong")
public class NhatKyHoatDong {
    @Id
    @Column(name = "id", nullable = false)
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "loai_hoat_dong", nullable = false, length = 40)
    private String activityType = "di_bo";

    @Column(name = "ngay_tap", nullable = false)
    private LocalDate activityDate;

    @Column(name = "thoi_luong_phut", nullable = false)
    private int durationMinutes;

    @Column(name = "cuong_do", nullable = false, length = 20)
    private String intensity = "trung_binh";

    @Column(name = "calo_uoc_tinh_kcal", precision = 7, scale = 1)
    private BigDecimal estimatedCaloriesKcal;

    @Column(name = "ghi_chu", length = 300)
    private String note;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (activityDate == null) activityDate = LocalDate.now();
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getActivityType() { return activityType; }
    public void setActivityType(String activityType) { this.activityType = activityType; }
    public LocalDate getActivityDate() { return activityDate; }
    public void setActivityDate(LocalDate activityDate) { this.activityDate = activityDate; }
    public int getDurationMinutes() { return durationMinutes; }
    public void setDurationMinutes(int durationMinutes) { this.durationMinutes = durationMinutes; }
    public String getIntensity() { return intensity; }
    public void setIntensity(String intensity) { this.intensity = intensity; }
    public BigDecimal getEstimatedCaloriesKcal() { return estimatedCaloriesKcal; }
    public void setEstimatedCaloriesKcal(BigDecimal estimatedCaloriesKcal) { this.estimatedCaloriesKcal = estimatedCaloriesKcal; }
    public String getNote() { return note; }
    public void setNote(String note) { this.note = note; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
}
