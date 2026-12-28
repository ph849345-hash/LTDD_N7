package vn.smartcook.mealplan;

import jakarta.persistence.*;
import org.hibernate.annotations.BatchSize;
import org.hibernate.annotations.Fetch;
import org.hibernate.annotations.FetchMode;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;

@Entity
@Table(name = "ke_hoach_bua_an")
public class KeHoachBuaAn {
    @Id
    private UUID id;

    @Column(name = "tai_khoan_id", nullable = false)
    private UUID accountId;

    @Column(name = "nhom_gia_dinh_id")
    private UUID familyGroupId;

    @Column(name = "tieu_de", nullable = false, length = 200)
    private String title = "Thực đơn cá nhân";

    @Column(name = "pham_vi", nullable = false, length = 20)
    private String scope = "week";

    @Column(name = "so_ngay", nullable = false)
    private int daysCount = 7;

    @Column(name = "so_nguoi", nullable = false)
    private int members = 2;

    @Column(name = "ngan_sach", nullable = false)
    private int budget = 0;

    @Column(name = "ngan_sach_tiet_kiem", nullable = false)
    private boolean budgetSaver = false;

    @Column(name = "uu_tien_tu_lanh", nullable = false)
    private boolean preferFridge = true;

    @Column(name = "loc_gia_dinh", nullable = false)
    private boolean applyFamilyFilter = true;

    @Column(name = "thoi_gian_toi_da_phut")
    private Integer maxMinutes;

    @Column(name = "muc_tieu_dinh_duong_ngay")
    private Integer dailyCalorieTarget;

    @Column(name = "nguon_tao", nullable = false, length = 30)
    private String source = "planner";

    @Column(name = "ma_idempotency", length = 100)
    private String idempotencyKey;

    @Column(name = "dang_su_dung", nullable = false)
    private boolean active = true;

    @Column(name = "ngay_bat_dau")
    private LocalDate weekStartDate;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "ngay_cap_nhat", nullable = false)
    private LocalDateTime updatedAt;

    @OneToMany(mappedBy = "mealPlan", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    @Fetch(FetchMode.SUBSELECT)
    @BatchSize(size = 32)
    @OrderBy("dayOrder ASC, mealType ASC")
    private List<ChiTietKeHoachBuaAn> items = new ArrayList<>();

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        LocalDateTime now = LocalDateTime.now();
        if (createdAt == null) createdAt = now;
        updatedAt = now;
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public UUID getFamilyGroupId() { return familyGroupId; }
    public void setFamilyGroupId(UUID familyGroupId) { this.familyGroupId = familyGroupId; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getScope() { return scope; }
    public void setScope(String scope) { this.scope = scope; }
    public int getDaysCount() { return daysCount; }
    public void setDaysCount(int daysCount) { this.daysCount = daysCount; }
    public int getMembers() { return members; }
    public void setMembers(int members) { this.members = members; }
    public int getBudget() { return budget; }
    public void setBudget(int budget) { this.budget = budget; }
    public boolean isBudgetSaver() { return budgetSaver; }
    public void setBudgetSaver(boolean budgetSaver) { this.budgetSaver = budgetSaver; }
    public boolean isPreferFridge() { return preferFridge; }
    public void setPreferFridge(boolean preferFridge) { this.preferFridge = preferFridge; }
    public boolean isApplyFamilyFilter() { return applyFamilyFilter; }
    public void setApplyFamilyFilter(boolean applyFamilyFilter) { this.applyFamilyFilter = applyFamilyFilter; }
    public Integer getMaxMinutes() { return maxMinutes; }
    public void setMaxMinutes(Integer maxMinutes) { this.maxMinutes = maxMinutes; }
    public Integer getDailyCalorieTarget() { return dailyCalorieTarget; }
    public void setDailyCalorieTarget(Integer dailyCalorieTarget) { this.dailyCalorieTarget = dailyCalorieTarget; }
    public String getSource() { return source; }
    public void setSource(String source) { this.source = source; }
    public String getIdempotencyKey() { return idempotencyKey; }
    public void setIdempotencyKey(String idempotencyKey) { this.idempotencyKey = idempotencyKey; }
    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }
    public LocalDate getWeekStartDate() { return weekStartDate; }
    public void setWeekStartDate(LocalDate weekStartDate) { this.weekStartDate = weekStartDate; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
    public List<ChiTietKeHoachBuaAn> getItems() { return items; }
    public void setItems(List<ChiTietKeHoachBuaAn> items) {
        this.items.clear();
        if (items != null) {
            for (ChiTietKeHoachBuaAn item : items) {
                item.setMealPlan(this);
                this.items.add(item);
            }
        }
    }
}
