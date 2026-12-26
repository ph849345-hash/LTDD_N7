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

    @Column(name = "la_vip", nullable = false)
    private boolean vip = false;

    @Column(name = "vip_het_han_luc")
    private LocalDateTime vipExpiresAt;

    @Column(name = "vai_tro_cong_dong", nullable = false, length = 30)
    private String communityRole = "MEMBER";

    @Column(name = "chuyen_mon", length = 120)
    private String specialty;

    @Column(name = "huy_hieu", length = 80)
    private String roleBadge;

    @Column(name = "nhom_chuyen_mon", length = 40)
    private String specialtyGroup;

    @Column(name = "la_tai_khoan_mau", nullable = false)
    private boolean isDemo = false;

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
    public boolean isVip() { return vip; }
    public void setVip(boolean vip) { this.vip = vip; }
    public LocalDateTime getVipExpiresAt() { return vipExpiresAt; }
    public void setVipExpiresAt(LocalDateTime vipExpiresAt) { this.vipExpiresAt = vipExpiresAt; }
    public boolean isVipActive() {
        if (!vip) return false;
        return vipExpiresAt == null || vipExpiresAt.isAfter(LocalDateTime.now());
    }
    public String getCommunityRole() { return communityRole; }
    public void setCommunityRole(String communityRole) { this.communityRole = communityRole; }
    public String getSpecialty() { return specialty; }
    public void setSpecialty(String specialty) { this.specialty = specialty; }
    public String getRoleBadge() { return roleBadge; }
    public void setRoleBadge(String roleBadge) { this.roleBadge = roleBadge; }
    public String getSpecialtyGroup() { return specialtyGroup; }
    public void setSpecialtyGroup(String specialtyGroup) { this.specialtyGroup = specialtyGroup; }
    public boolean isDemo() { return isDemo; }
    public void setDemo(boolean demo) { isDemo = demo; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
}
