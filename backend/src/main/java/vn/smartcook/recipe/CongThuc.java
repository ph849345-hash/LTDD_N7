package vn.smartcook.recipe;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import vn.smartcook.auth.TaiKhoan;

@Entity
@Table(name = "cong_thuc")
public class CongThuc {
    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "tai_khoan_id")
    private TaiKhoan author;

    @Column(name = "ten_mon", nullable = false, length = 200)
    private String name;

    @Column(name = "danh_muc", nullable = false, length = 100)
    private String category;

    @Column(name = "thoi_gian_phut", nullable = false)
    private int minutes;

    @Column(name = "thoi_gian_chuan_bi_phut")
    private Integer prepMinutes;

    @Column(name = "do_kho", nullable = false, length = 50)
    private String difficulty;

    @Column(name = "chi_phi", nullable = false)
    private int cost;

    @Column(name = "khau_phan", nullable = false)
    private int servings = 2;

    @Column(name = "mo_ta", nullable = false, length = 1000)
    private String description;

    @Column(name = "anh_url", length = 500)
    private String imageUrl;

    /**
     * 'public' = Công khai, 'private' = Chỉ mình tôi.
     */
    @Column(name = "quyen_rieng_tu", nullable = false, length = 30)
    private String privacy = "public";

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @OneToMany(mappedBy = "recipe", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    @OrderBy("id ASC")
    private List<NguyenLieuCongThuc> ingredients = new ArrayList<>();

    @OneToMany(mappedBy = "recipe", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    @OrderBy("stepNumber ASC")
    private List<BuocNau> steps = new ArrayList<>();

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public TaiKhoan getAuthor() { return author; }
    public void setAuthor(TaiKhoan author) { this.author = author; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public int getMinutes() { return minutes; }
    public void setMinutes(int minutes) { this.minutes = minutes; }
    public Integer getPrepMinutes() { return prepMinutes; }
    public void setPrepMinutes(Integer prepMinutes) { this.prepMinutes = prepMinutes; }

    public int effectivePrepMinutes() {
        if (prepMinutes != null && prepMinutes >= 0) {
            return Math.min(prepMinutes, Math.max(0, minutes - 1));
        }
        if (minutes <= 10) return Math.max(1, minutes / 3);
        if (minutes <= 20) return 5;
        if (minutes <= 35) return 10;
        return 15;
    }

    public int effectiveCookMinutes() {
        int prep = effectivePrepMinutes();
        return Math.max(1, minutes - prep);
    }
    public String getDifficulty() { return difficulty; }
    public void setDifficulty(String difficulty) { this.difficulty = difficulty; }
    public int getCost() { return cost; }
    public void setCost(int cost) { this.cost = cost; }
    public int getServings() { return servings; }
    public void setServings(int servings) { this.servings = servings; }
    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public String getPrivacy() { return privacy; }
    public void setPrivacy(String privacy) { this.privacy = privacy; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public List<NguyenLieuCongThuc> getIngredients() { return ingredients; }
    public void setIngredients(List<NguyenLieuCongThuc> ingredients) { this.ingredients = ingredients; }
    public List<BuocNau> getSteps() { return steps; }
    public void setSteps(List<BuocNau> steps) { this.steps = steps; }
}
