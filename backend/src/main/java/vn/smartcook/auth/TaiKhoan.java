package vn.smartcook.auth;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

@Entity
@Table(name = "tai_khoan")
public class TaiKhoan {
    @Id
    private UUID id;

    @Column(name = "ho_ten", nullable = false, length = 100)
    private String fullName;

    @Column(name = "ten_tai_khoan", length = 50)
    private String username;

    @Column(length = 254)
    private String email;

    @Column(name = "so_dien_thoai", length = 20)
    private String phoneNumber;

    @Column(name = "da_xac_thuc_sdt", nullable = false)
    private boolean phoneVerified = false;

    @Column(name = "mat_khau_hash", nullable = false, length = 100)
    private String passwordHash;

    @Column(name = "anh_dai_dien_url", length = 500)
    private String avatarUrl;

    @Column(name = "anh_bia_url", length = 500)
    private String coverUrl;

    @Column(name = "gioi_thieu", length = 500)
    private String bio;

    @Column(name = "ngay_sinh")
    private LocalDate birthday;

    /**
     * Giá trị hợp lệ: 'hidden' (mặc định), 'day_month', 'full'.
     */
    @Column(name = "hien_thi_ngay_sinh", nullable = false, length = 20)
    private String birthdayVisibility = "hidden";

    @Column(name = "hien_thi_cung_hoang_dao", nullable = false)
    private boolean showZodiac = true;

    @Column(name = "doi_ten_gan_nhat")
    private LocalDateTime lastRenamedAt;

    @Column(name = "cho_phep_doi_ten_tu")
    private LocalDateTime nextRenameAllowedAt;

    @Column(name = "cho_phep_goi_y", nullable = false)
    private boolean discoverable = true;

    @Column(name = "trang_thai_hoat_dong", nullable = false)
    private boolean active = true;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
        if (birthdayVisibility == null || birthdayVisibility.isBlank()) {
            birthdayVisibility = "hidden";
        }
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public String getFullName() { return fullName; }
    public void setFullName(String fullName) { this.fullName = fullName; }
    public String getUsername() { return username; }
    public void setUsername(String username) { this.username = username; }
    public String getEmail() { return email; }
    public void setEmail(String email) { this.email = email; }
    public String getPhoneNumber() { return phoneNumber; }
    public void setPhoneNumber(String phoneNumber) { this.phoneNumber = phoneNumber; }
    public boolean isPhoneVerified() { return phoneVerified; }
    public void setPhoneVerified(boolean phoneVerified) { this.phoneVerified = phoneVerified; }
    public String getPasswordHash() { return passwordHash; }
    public void setPasswordHash(String passwordHash) { this.passwordHash = passwordHash; }
    public String getAvatarUrl() { return avatarUrl; }
    public void setAvatarUrl(String avatarUrl) { this.avatarUrl = avatarUrl; }
    public String getCoverUrl() { return coverUrl; }
    public void setCoverUrl(String coverUrl) { this.coverUrl = coverUrl; }
    public String getBio() { return bio; }
    public void setBio(String bio) { this.bio = bio; }
    public LocalDate getBirthday() { return birthday; }
    public void setBirthday(LocalDate birthday) { this.birthday = birthday; }
    public String getBirthdayVisibility() { return birthdayVisibility; }
    public void setBirthdayVisibility(String birthdayVisibility) { this.birthdayVisibility = birthdayVisibility; }
    public boolean isShowZodiac() { return showZodiac; }
    public void setShowZodiac(boolean showZodiac) { this.showZodiac = showZodiac; }
    public LocalDateTime getLastRenamedAt() { return lastRenamedAt; }
    public void setLastRenamedAt(LocalDateTime lastRenamedAt) { this.lastRenamedAt = lastRenamedAt; }
    public LocalDateTime getNextRenameAllowedAt() { return nextRenameAllowedAt; }
    public void setNextRenameAllowedAt(LocalDateTime nextRenameAllowedAt) { this.nextRenameAllowedAt = nextRenameAllowedAt; }
    public boolean isDiscoverable() { return discoverable; }
    public void setDiscoverable(boolean discoverable) { this.discoverable = discoverable; }
    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }
    public LocalDateTime getCreatedAt() { return createdAt; }
}
