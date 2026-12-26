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
@Table(name = "luot_thich_bai_viet")
public class LuotThichBaiViet {
    @EmbeddedId
    private LikeId id;

    @Column(name = "loai_cam_xuc", nullable = false, length = 20)
    private String reactionType = "love";

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    public LuotThichBaiViet() {}

    public LuotThichBaiViet(UUID postId, UUID accountId) {
        this(postId, accountId, "love");
    }

    public LuotThichBaiViet(UUID postId, UUID accountId, String reactionType) {
        this.id = new LikeId(postId, accountId);
        this.reactionType = (reactionType == null || reactionType.isBlank()) ? "love" : reactionType;
    }

    @PrePersist
    void onCreate() {
        if (createdAt == null) createdAt = LocalDateTime.now();
        if (reactionType == null || reactionType.isBlank()) reactionType = "love";
    }

    public LikeId getId() { return id; }
    public String getReactionType() { return reactionType; }
    public void setReactionType(String reactionType) {
        this.reactionType = (reactionType == null || reactionType.isBlank()) ? "love" : reactionType;
    }

    @Embeddable
    public static class LikeId implements Serializable {
        private static final long serialVersionUID = 1L;
        @Column(name = "bai_viet_id", nullable = false)
        private UUID postId;

        @Column(name = "tai_khoan_id", nullable = false)
        private UUID accountId;

        public LikeId() {}

        public LikeId(UUID postId, UUID accountId) {
            this.postId = postId;
            this.accountId = accountId;
        }

        public UUID getPostId() { return postId; }
        public UUID getAccountId() { return accountId; }

        @Override
        public boolean equals(Object o) {
            if (this == o) return true;
            if (!(o instanceof LikeId that)) return false;
            return Objects.equals(postId, that.postId)
                    && Objects.equals(accountId, that.accountId);
        }

        @Override
        public int hashCode() {
            return Objects.hash(postId, accountId);
        }
    }
}
