package vn.smartcook.nutrition;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "ho_so_suc_khoe")
public class HoSoSucKhoe {
    @Id
    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "tuoi", nullable = false)
    private int age;

    @Column(name = "gioi_tinh", nullable = false, length = 20)
    private String gender = "khac";

    @Column(name = "chieu_cao_cm", nullable = false, precision = 5, scale = 2)
    private BigDecimal heightCm;

    @Column(name = "can_nang_kg", nullable = false, precision = 5, scale = 2)
    private BigDecimal weightKg;

    @Column(name = "muc_van_dong", nullable = false, length = 30)
    private String activityLevel = "it_van_dong";

    @Column(name = "muc_tieu_can_nang", nullable = false, length = 30)
    private String weightGoal = "duy_tri";

    @Column(name = "can_nang_muc_tieu_kg", precision = 5, scale = 2)
    private BigDecimal targetWeightKg;

    @Column(name = "che_do_an", nullable = false, length = 300)
    private String dietModes = "can_bang";

    @Column(name = "di_ung", nullable = false, length = 1000)
    private String allergies = "";

    @Column(name = "khong_thich", nullable = false, length = 1000)
    private String dislikes = "";

    @Column(name = "mang_thai_hoac_benh_ly", nullable = false)
    private boolean pregnantOrMedicalCondition = false;

    @Column(name = "ghi_chu_suc_khoe", length = 500)
    private String healthNote;

    @Column(name = "bmi", precision = 5, scale = 2)
    private BigDecimal bmi;

    @Column(name = "phan_loai_bmi", length = 60)
    private String bmiCategory;

    @Column(name = "can_nang_ban_dau_kg", precision = 5, scale = 2)
    private BigDecimal startWeightKg;

    @Column(name = "ngay_bat_dau_muc_tieu")
    private LocalDate goalStartDate;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    void onCreate() {
        LocalDateTime now = LocalDateTime.now();
        if (createdAt == null) createdAt = now;
        if (updatedAt == null) updatedAt = now;
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = LocalDateTime.now();
    }

    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public int getAge() { return age; }
    public void setAge(int age) { this.age = age; }
    public String getGender() { return gender; }
    public void setGender(String gender) { this.gender = gender; }
    public BigDecimal getHeightCm() { return heightCm; }
    public void setHeightCm(BigDecimal heightCm) { this.heightCm = heightCm; }
    public BigDecimal getWeightKg() { return weightKg; }
    public void setWeightKg(BigDecimal weightKg) { this.weightKg = weightKg; }
    public String getActivityLevel() { return activityLevel; }
    public void setActivityLevel(String activityLevel) { this.activityLevel = activityLevel; }
    public String getWeightGoal() { return weightGoal; }
    public void setWeightGoal(String weightGoal) { this.weightGoal = weightGoal; }
    public BigDecimal getTargetWeightKg() { return targetWeightKg; }
    public void setTargetWeightKg(BigDecimal targetWeightKg) { this.targetWeightKg = targetWeightKg; }
    public String getDietModes() { return dietModes; }
    public void setDietModes(String dietModes) { this.dietModes = dietModes; }
    public String getAllergies() { return allergies; }
    public void setAllergies(String allergies) { this.allergies = allergies; }
    public String getDislikes() { return dislikes; }
    public void setDislikes(String dislikes) { this.dislikes = dislikes; }
    public boolean isPregnantOrMedicalCondition() { return pregnantOrMedicalCondition; }
    public void setPregnantOrMedicalCondition(boolean pregnantOrMedicalCondition) { this.pregnantOrMedicalCondition = pregnantOrMedicalCondition; }
    public String getHealthNote() { return healthNote; }
    public void setHealthNote(String healthNote) { this.healthNote = healthNote; }
    public BigDecimal getBmi() { return bmi; }
    public void setBmi(BigDecimal bmi) { this.bmi = bmi; }
    public String getBmiCategory() { return bmiCategory; }
    public void setBmiCategory(String bmiCategory) { this.bmiCategory = bmiCategory; }
    public BigDecimal getStartWeightKg() { return startWeightKg; }
    public void setStartWeightKg(BigDecimal startWeightKg) { this.startWeightKg = startWeightKg; }
    public LocalDate getGoalStartDate() { return goalStartDate; }
    public void setGoalStartDate(LocalDate goalStartDate) { this.goalStartDate = goalStartDate; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(LocalDateTime updatedAt) { this.updatedAt = updatedAt; }
}
