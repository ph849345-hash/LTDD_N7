package vn.smartcook.story;

import jakarta.persistence.*;
import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.Objects;
import java.util.UUID;

@Entity
@Table(name = "luot_xem_tin")
public class LuotXemTin {
    @EmbeddedId
    private StoryViewId id;

    @Column(name = "ngay_xem", nullable = false)
    private LocalDateTime viewedAt;

    public LuotXemTin() {}

    public LuotXemTin(UUID storyId, UUID viewerId) {
        this.id = new StoryViewId(storyId, viewerId);
    }

    @PrePersist
    void onCreate() {
        if (viewedAt == null) viewedAt = LocalDateTime.now();
    }

    public StoryViewId getId() { return id; }

    @Embeddable
    public static class StoryViewId implements Serializable {
        private static final long serialVersionUID = 1L;
        @Column(name = "tin_id", nullable = false)
        private UUID storyId;

        @Column(name = "nguoi_xem_id", nullable = false)
        private UUID viewerId;

        public StoryViewId() {}

        public StoryViewId(UUID storyId, UUID viewerId) {
            this.storyId = storyId;
            this.viewerId = viewerId;
        }

        public UUID getStoryId() { return storyId; }
        public UUID getViewerId() { return viewerId; }

        @Override
        public boolean equals(Object o) {
            if (this == o) return true;
            if (!(o instanceof StoryViewId that)) return false;
            return Objects.equals(storyId, that.storyId)
                    && Objects.equals(viewerId, that.viewerId);
        }

        @Override
        public int hashCode() {
            return Objects.hash(storyId, viewerId);
        }
    }
}
