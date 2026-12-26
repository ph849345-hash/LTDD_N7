package vn.smartcook.profile;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import jakarta.persistence.EmbeddedId;
import jakarta.persistence.Entity;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.Objects;
import java.util.UUID;

@Entity
@Table(name = "theo_doi_nguoi_dung")
public class TheoDoiNguoiDung {
    @EmbeddedId
    private TheoDoiId id;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    public TheoDoiNguoiDung() {}

    public TheoDoiNguoiDung(UUID followerId, UUID followingId) {
        this.id = new TheoDoiId(followerId, followingId);
    }

    @PrePersist
    void onCreate() {
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public TheoDoiId getId() { return id; }
    public LocalDateTime getCreatedAt() { return createdAt; }

    @Embeddable
    public static class TheoDoiId implements Serializable {
        private static final long serialVersionUID = 1L;
        @Column(name = "nguoi_theo_doi_id", nullable = false)
        private UUID followerId;

        @Column(name = "nguoi_duoc_theo_doi_id", nullable = false)
        private UUID followingId;

        public TheoDoiId() {}

        public TheoDoiId(UUID followerId, UUID followingId) {
            this.followerId = followerId;
            this.followingId = followingId;
        }

        public UUID getFollowerId() { return followerId; }
        public UUID getFollowingId() { return followingId; }

        @Override
        public boolean equals(Object o) {
            if (this == o) return true;
            if (!(o instanceof TheoDoiId that)) return false;
            return Objects.equals(followerId, that.followerId)
                    && Objects.equals(followingId, that.followingId);
        }

        @Override
        public int hashCode() {
            return Objects.hash(followerId, followingId);
        }
    }
}
