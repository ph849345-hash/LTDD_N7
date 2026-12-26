package vn.smartcook.learning;

import jakarta.persistence.*;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "tien_trinh_nguoi_dung")
public class TienTrinhNguoiDung {
    @Id
    @Column(name = "tai_khoan_id")
    private UUID accountId;

    @Column(name = "exp", nullable = false)
    private int exp = 0;

    @Column(name = "chuoi_ngay", nullable = false)
    private int streakDays = 0;

    @Column(name = "ngay_diem_danh_cuoi")
    private LocalDate lastCheckInDate;

    @Column(name = "diem_quiz_cao_nhat", nullable = false)
    private int quizBestScore = 0;

    @Column(name = "so_mon_da_nau", nullable = false)
    private int completedRecipesCount = 0;

    @Column(name = "so_bai_hoc_hoan_thanh", nullable = false)
    private int completedLessonsCount = 0;

    @Column(name = "tong_nguyen_lieu_thu_thap", nullable = false)
    private int collectedIngredientsTotal = 0;

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    @PreUpdate
    void touch() {
        updatedAt = LocalDateTime.now();
    }

    public int getLevel() {
        return (Math.max(0, exp) / 100) + 1;
    }

    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public int getExp() { return exp; }
    public void setExp(int exp) { this.exp = Math.max(0, exp); }
    public int getStreakDays() { return streakDays; }
    public void setStreakDays(int streakDays) { this.streakDays = Math.max(0, streakDays); }
    public LocalDate getLastCheckInDate() { return lastCheckInDate; }
    public void setLastCheckInDate(LocalDate lastCheckInDate) { this.lastCheckInDate = lastCheckInDate; }
    public int getQuizBestScore() { return quizBestScore; }
    public void setQuizBestScore(int quizBestScore) { this.quizBestScore = Math.max(0, Math.min(100, quizBestScore)); }
    public int getCompletedRecipesCount() { return completedRecipesCount; }
    public void setCompletedRecipesCount(int completedRecipesCount) { this.completedRecipesCount = Math.max(0, completedRecipesCount); }
    public int getCompletedLessonsCount() { return completedLessonsCount; }
    public void setCompletedLessonsCount(int completedLessonsCount) { this.completedLessonsCount = Math.max(0, completedLessonsCount); }
    public int getCollectedIngredientsTotal() { return collectedIngredientsTotal; }
    public void setCollectedIngredientsTotal(int collectedIngredientsTotal) { this.collectedIngredientsTotal = Math.max(0, collectedIngredientsTotal); }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}
