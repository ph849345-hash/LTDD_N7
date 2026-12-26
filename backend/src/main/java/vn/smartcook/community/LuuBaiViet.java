package vn.smartcook.community;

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
@Table(name = "luu_bai_viet")
public class LuuBaiViet {
    @EmbeddedId
    private BookmarkId id;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    public LuuBaiViet() {}

    public LuuBaiViet(UUID postId, UUID accountId) {
        this.id = new BookmarkId(postId, accountId);
    }

    @PrePersist
    void onCreate() {
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public BookmarkId getId() { return id; }
    public LocalDateTime getCreatedAt() { return createdAt; }

    @Embeddable
    public static class BookmarkId implements Serializable {
        private static final long serialVersionUID = 1L;
        @Column(name = "bai_viet_id", nullable = false)
        private UUID postId;

        @Column(name = "tai_khoan_id", nullable = false)
        private UUID accountId;

        public BookmarkId() {}

        public BookmarkId(UUID postId, UUID accountId) {
            this.postId = postId;
            this.accountId = accountId;
        }

        public UUID getPostId() { return postId; }
        public UUID getAccountId() { return accountId; }

        @Override
        public boolean equals(Object o) {
            if (this == o) return true;
            if (!(o instanceof BookmarkId that)) return false;
            return Objects.equals(postId, that.postId)
                    && Objects.equals(accountId, that.accountId);
        }

        @Override
        public int hashCode() {
            return Objects.hash(postId, accountId);
        }
    }
}
