package vn.smartcook.learning;

import jakarta.persistence.*;
import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.Objects;
import java.util.UUID;

@Entity
@Table(name = "tien_trinh_bai_hoc")
@IdClass(TienTrinhBaiHoc.Pk.class)
public class TienTrinhBaiHoc {
    public static class Pk implements Serializable {
        private static final long serialVersionUID = 1L;
        private UUID accountId;
        private UUID lessonId;

        public Pk() { }
        public Pk(UUID accountId, UUID lessonId) {
            this.accountId = accountId;
            this.lessonId = lessonId;
        }

        @Override
        public boolean equals(Object o) {
            if (this == o) return true;
            if (!(o instanceof Pk pk)) return false;
            return Objects.equals(accountId, pk.accountId) && Objects.equals(lessonId, pk.lessonId);
        }

        @Override
        public int hashCode() {
            return Objects.hash(accountId, lessonId);
        }
    }

    @Id
    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Id
    @Column(name = "bai_hoc_id", nullable = false)
    private UUID lessonId;

    @Column(name = "trang_thai", nullable = false, length = 20)
    private String status = "COMPLETED";

    @Column(name = "diem_quiz")
    private Integer quizScore;

    @Column(name = "ngay_hoan_thanh", nullable = false)
    private LocalDateTime completedAt;

    @PrePersist
    void onCreate() {
        if (completedAt == null) completedAt = LocalDateTime.now();
    }

    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public UUID getLessonId() { return lessonId; }
    public void setLessonId(UUID lessonId) { this.lessonId = lessonId; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public Integer getQuizScore() { return quizScore; }
    public void setQuizScore(Integer quizScore) { this.quizScore = quizScore; }
    public LocalDateTime getCompletedAt() { return completedAt; }
}
