package vn.smartcook.personalization;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "ho_so_thanh_vien_gia_dinh")
public class ThanhVienGiaDinh {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "ten_thanh_vien", nullable = false, length = 100)
    private String name;

    /**
     * Nhóm đối tượng: nguoi_lon | tre_em | nguoi_lon_tuoi | phu_nu_mang_thai.
     */
    @Column(name = "nhom_doi_tuong", nullable = false, length = 40)
    private String groupType = "nguoi_lon";

    @Column(name = "tuoi")
    private Integer age;

    /** Chế độ ăn riêng (vd: chay, it_dau, it_duong, giau_dam). */
    @Column(name = "che_do_an", nullable = false, length = 500)
    private String diets = "";

    @Column(name = "di_ung", nullable = false, length = 500)
    private String allergies = "";

    @Column(name = "khong_thich", nullable = false, length = 500)
    private String dislikes = "";

    @Column(name = "ghi_chu", length = 400)
    private String note;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
        if (groupType == null || groupType.isBlank()) groupType = "nguoi_lon";
        if (diets == null) diets = "";
        if (allergies == null) allergies = "";
        if (dislikes == null) dislikes = "";
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getGroupType() { return groupType; }
    public void setGroupType(String groupType) { this.groupType = groupType; }
    public Integer getAge() { return age; }
    public void setAge(Integer age) { this.age = age; }
    public String getDiets() { return diets; }
    public void setDiets(String diets) { this.diets = diets; }
    public String getAllergies() { return allergies; }
    public void setAllergies(String allergies) { this.allergies = allergies; }
    public String getDislikes() { return dislikes; }
    public void setDislikes(String dislikes) { this.dislikes = dislikes; }
    public String getNote() { return note; }
    public void setNote(String note) { this.note = note; }
    public LocalDateTime getCreatedAt() { return createdAt; }
}
