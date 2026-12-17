package vn.smartcook.personalization;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "so_thich_an_uong")
public class SoThichAnUong {
    @Id
    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    /** Danh sách sở thích ăn uống phân tách bằng dấu phẩy (vd: "Thanh đạm,Không cay,Món nước"). */
    @Column(name = "so_thich", nullable = false, length = 1000)
    private String likes = "";

    /** Danh sách chế độ ăn chuẩn hóa: chay, it_dau, it_duong, giau_dam. */
    @Column(name = "che_do_an", nullable = false, length = 500)
    private String diets = "";

    /** Danh sách nguyên liệu dị ứng phân tách bằng dấu phẩy. */
    @Column(name = "di_ung", nullable = false, length = 1000)
    private String allergies = "";

    /** Danh sách nguyên liệu không thích phân tách bằng dấu phẩy. */
    @Column(name = "khong_thich", nullable = false, length = 1000)
    private String dislikes = "";

    @Column(name = "tu_dong_loc_gia_dinh", nullable = false)
    private boolean autoApplyFamilyFilter = true;

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    @PreUpdate
    void onSave() {
        if (likes == null) likes = "";
        if (diets == null) diets = "";
        if (allergies == null) allergies = "";
        if (dislikes == null) dislikes = "";
        updatedAt = LocalDateTime.now();
    }

    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getLikes() { return likes; }
    public void setLikes(String likes) { this.likes = likes; }
    public String getDiets() { return diets; }
    public void setDiets(String diets) { this.diets = diets; }
    public String getAllergies() { return allergies; }
    public void setAllergies(String allergies) { this.allergies = allergies; }
    public String getDislikes() { return dislikes; }
    public void setDislikes(String dislikes) { this.dislikes = dislikes; }
    public boolean isAutoApplyFamilyFilter() { return autoApplyFamilyFilter; }
    public void setAutoApplyFamilyFilter(boolean autoApplyFamilyFilter) { this.autoApplyFamilyFilter = autoApplyFamilyFilter; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}
