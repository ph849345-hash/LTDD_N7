package vn.smartcook.recipe;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.UUID;
import vn.smartcook.auth.TaiKhoan;

@Entity
@Table(name = "danh_gia_cong_thuc")
public class DanhGiaCongThuc {
    @Id
    private UUID id;

    @Column(name = "cong_thuc_id", nullable = false)
    private UUID recipeId;

    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "tai_khoan_id", nullable = false)
    private TaiKhoan account;

    @Column(name = "so_sao", nullable = false)
    private int rating;

    @Column(name = "noi_dung", nullable = false, length = 1500)
    private String comment = "";

    @Column(name = "da_nau_thu", nullable = false)
    private boolean cookedTested = false;

    @Column(name = "do_chinh_xac")
    private Integer accuracyRating;

    @Column(name = "nhan_xet_dinh_luong", length = 60)
    private String feasibilityNote;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        LocalDateTime now = LocalDateTime.now();
        if (createdAt == null) createdAt = now;
        if (updatedAt == null) updatedAt = now;
        if (comment == null) comment = "";
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getRecipeId() { return recipeId; }
    public void setRecipeId(UUID recipeId) { this.recipeId = recipeId; }
    public TaiKhoan getAccount() { return account; }
    public void setAccount(TaiKhoan account) { this.account = account; }
    public int getRating() { return rating; }
    public void setRating(int rating) { this.rating = rating; }
    public String getComment() { return comment; }
    public void setComment(String comment) { this.comment = comment; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(LocalDateTime updatedAt) { this.updatedAt = updatedAt; }
    public boolean isCookedTested() { return cookedTested; }
    public void setCookedTested(boolean cookedTested) { this.cookedTested = cookedTested; }
    public Integer getAccuracyRating() { return accuracyRating; }
    public void setAccuracyRating(Integer accuracyRating) { this.accuracyRating = accuracyRating; }
    public String getFeasibilityNote() { return feasibilityNote; }
    public void setFeasibilityNote(String feasibilityNote) { this.feasibilityNote = feasibilityNote; }
}
