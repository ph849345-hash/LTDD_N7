package vn.smartcook.recipe;

import jakarta.persistence.*;
import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.Objects;
import java.util.UUID;

@Entity
@Table(name = "yeu_thich_cong_thuc")
@IdClass(YeuThichCongThuc.YeuThichId.class)
public class YeuThichCongThuc {
    @Id
    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Id
    @Column(name = "cong_thuc_id", nullable = false)
    private UUID recipeId;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt = LocalDateTime.now();

    public YeuThichCongThuc() { }
    public YeuThichCongThuc(UUID accountId, UUID recipeId) {
        this.accountId = accountId;
        this.recipeId = recipeId;
        this.createdAt = LocalDateTime.now();
    }

    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public UUID getRecipeId() { return recipeId; }
    public void setRecipeId(UUID recipeId) { this.recipeId = recipeId; }
    public LocalDateTime getCreatedAt() { return createdAt; }

    public static class YeuThichId implements Serializable {
        private static final long serialVersionUID = 1L;
        private UUID accountId;
        private UUID recipeId;
        public YeuThichId() {}
        public YeuThichId(UUID accountId, UUID recipeId) { this.accountId = accountId; this.recipeId = recipeId; }
        @Override
        public boolean equals(Object o) {
            if (this == o) return true;
            if (!(o instanceof YeuThichId that)) return false;
            return Objects.equals(accountId, that.accountId) && Objects.equals(recipeId, that.recipeId);
        }
        @Override
        public int hashCode() { return Objects.hash(accountId, recipeId); }
    }
}
