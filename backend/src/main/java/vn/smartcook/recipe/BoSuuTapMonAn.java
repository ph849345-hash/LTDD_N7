package vn.smartcook.recipe;

import jakarta.persistence.*;
import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.Objects;
import java.util.UUID;

@Entity
@Table(name = "bo_suu_tap_cong_thuc_mon")
@IdClass(BoSuuTapMonAn.Pk.class)
public class BoSuuTapMonAn {
    @Id
    @Column(name = "bo_suu_tap_id", nullable = false)
    private UUID collectionId;

    @Id
    @Column(name = "cong_thuc_id", nullable = false)
    private UUID recipeId;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    public BoSuuTapMonAn() {}

    public BoSuuTapMonAn(UUID collectionId, UUID recipeId) {
        this.collectionId = collectionId;
        this.recipeId = recipeId;
    }

    @PrePersist
    void onCreate() {
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getCollectionId() { return collectionId; }
    public void setCollectionId(UUID collectionId) { this.collectionId = collectionId; }
    public UUID getRecipeId() { return recipeId; }
    public void setRecipeId(UUID recipeId) { this.recipeId = recipeId; }
    public LocalDateTime getCreatedAt() { return createdAt; }

    public static class Pk implements Serializable {
        private static final long serialVersionUID = 1L;
        private UUID collectionId;
        private UUID recipeId;

        public Pk() {}
        public Pk(UUID collectionId, UUID recipeId) {
            this.collectionId = collectionId;
            this.recipeId = recipeId;
        }

        @Override
        public boolean equals(Object o) {
            if (this == o) return true;
            if (!(o instanceof Pk pk)) return false;
            return Objects.equals(collectionId, pk.collectionId) && Objects.equals(recipeId, pk.recipeId);
        }

        @Override
        public int hashCode() {
            return Objects.hash(collectionId, recipeId);
        }
    }
}
