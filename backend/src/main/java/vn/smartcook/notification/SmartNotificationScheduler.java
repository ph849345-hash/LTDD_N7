package vn.smartcook.notification;

import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.*;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.smartcook.engagement.EngagementService;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.learning.LearningAndProgressionService;
import vn.smartcook.mealplan.ChiTietKeHoachBuaAn;
import vn.smartcook.mealplan.KeHoachBuaAn;
import vn.smartcook.mealplan.KeHoachBuaAnRepository;

/**
 * Bộ lập lịch đồng bộ thông báo thông minh:
 * 1. Cảnh báo nguyên liệu tủ lạnh còn 0–2 ngày hết hạn.
 * 2. Nhắc chuẩn bị nguyên liệu cho thực đơn hôm nay theo kế hoạch tuần.
 * 3. Nhắc giữ chuỗi điểm danh học nấu ăn nếu chưa điểm danh hôm nay.
 */
@Service
public class SmartNotificationScheduler {
    private static final Logger log = LoggerFactory.getLogger(SmartNotificationScheduler.class);

    private final ThongBaoRepository notifRepo;
    private final NguyenLieuRepository fridgeRepo;
    private final KeHoachBuaAnRepository mealPlanRepo;
    private final EngagementService engagementService;
    private final LearningAndProgressionService learningService;

    @Autowired
    public SmartNotificationScheduler(
            ThongBaoRepository notifRepo,
            NguyenLieuRepository fridgeRepo,
            KeHoachBuaAnRepository mealPlanRepo,
            @Autowired(required = false) EngagementService engagementService,
            @Autowired(required = false) LearningAndProgressionService learningService
    ) {
        this.notifRepo = notifRepo;
        this.fridgeRepo = fridgeRepo;
        this.mealPlanRepo = mealPlanRepo;
        this.engagementService = engagementService;
        this.learningService = learningService;
    }

    /** Chạy định kỳ mỗi 6 giờ để tạo sẵn nhắc nhở mới nhất cho các tài khoản đang có nguyên liệu/lịch ăn. */
    @Scheduled(fixedDelayString = "${smartcook.notifications.sync-interval-ms:21600000}", initialDelay = 120000)
    public void runScheduledDigest() {
        try {
            Set<UUID> activeAccounts = new LinkedHashSet<>();
            for (NguyenLieuTuLanh item : fridgeRepo.findAll()) {
                if (item.getAccountId() != null) activeAccounts.add(item.getAccountId());
            }
            for (KeHoachBuaAn plan : mealPlanRepo.findAll()) {
                if (plan.isActive() && plan.getAccountId() != null) activeAccounts.add(plan.getAccountId());
            }
            int created = 0;
            for (UUID accId : activeAccounts) {
                created += syncSmartRemindersForAccount(accId).size();
            }
            if (created > 0) {
                log.info("SmartNotificationScheduler created {} reminder notifications across {} accounts",
                        created, activeAccounts.size());
            }
        } catch (Exception e) {
            log.warn("SmartNotificationScheduler run skipped: {}", e.getMessage());
        }
    }

    @Transactional
    public List<ThongBao> syncSmartRemindersForAccount(UUID accountId) {
        if (accountId == null) return List.of();
        List<ThongBao> existing = notifRepo.findByAccountIdOrderByCreatedAtDesc(accountId);
        Set<String> seenKeys = new HashSet<>();
        LocalDate today = LocalDate.now();
        for (ThongBao tb : existing) {
            if (tb.getContent() != null) {
                boolean sameDay = tb.getCreatedAt() != null && tb.getCreatedAt().toLocalDate().equals(today);
                if (sameDay) {
                    seenKeys.add(tb.getType() + "|" + tb.getContent().trim());
                }
            }
        }

        List<ThongBao> toCreate = new ArrayList<>();

        // 1. Nhắc nguyên liệu sắp hết hạn
        if (engagementService == null || engagementService.isNotificationEnabled(accountId, "expiry")) {
            List<NguyenLieuTuLanh> items = fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId);
            List<String> soonNames = new ArrayList<>();
            for (NguyenLieuTuLanh item : items) {
                if (item.getExpiryDate() == null) continue;
                long daysLeft = ChronoUnit.DAYS.between(today, item.getExpiryDate());
                if (daysLeft >= 0 && daysLeft <= 2) {
                    soonNames.add(item.getName());
                }
            }
            if (!soonNames.isEmpty()) {
                String preview = String.join(", ", soonNames.stream().limit(3).toList())
                        + (soonNames.size() > 3 ? " (+" + (soonNames.size() - 3) + " món)" : "");
                String content = "Có " + soonNames.size() + " nguyên liệu cần dùng trong 48h tới: " + preview + ".";
                if (seenKeys.add("expiry|" + content)) {
                    toCreate.add(buildNotif(accountId, "expiry", "Nhắc sử dụng nguyên liệu cận hạn", content));
                }
            }
        }

        // 2. Nhắc thực đơn hôm nay
        if (engagementService == null || engagementService.isNotificationEnabled(accountId, "meal_plan")) {
            mealPlanRepo.findFirstByAccountIdAndActiveTrueOrderByUpdatedAtDesc(accountId).ifPresent(plan -> {
                int dayIdx = today.getDayOfWeek().getValue() - DayOfWeek.MONDAY.getValue();
                List<String> todayDishes = new ArrayList<>();
                if (plan.getItems() != null) {
                    for (ChiTietKeHoachBuaAn slot : plan.getItems()) {
                        if (slot.getDayOrder() == dayIdx && slot.getDishName() != null) {
                            todayDishes.add(slot.getDishName());
                        }
                    }
                }
                if (!todayDishes.isEmpty()) {
                    String listText = String.join(", ", todayDishes.stream().limit(3).toList());
                    String content = "Thực đơn hôm nay của bạn gồm: " + listText
                            + ". Hãy kiểm tra tủ lạnh trước giờ nấu nhé!";
                    if (seenKeys.add("meal_plan|" + content)) {
                        toCreate.add(buildNotif(accountId, "meal_plan", "Thực đơn nấu ăn hôm nay", content));
                    }
                }
            });
        }

        // 3. Nhắc chuỗi điểm danh học nấu ăn (nếu có tiến trình & chưa điểm danh hôm nay)
        if (learningService != null && (engagementService == null || engagementService.isNotificationEnabled(accountId, "system"))) {
            try {
                var snap = learningService.getProgressionSnapshot(accountId);
                if (!snap.checkedInToday() && snap.streakDays() > 0) {
                    String content = "Bạn đang giữ chuỗi " + snap.streakDays()
                            + " ngày bếp liên tiếp. Vào điểm danh hôm nay để nhận EXP và giữ chuỗi nhé!";
                    if (seenKeys.add("system|" + content)) {
                        toCreate.add(buildNotif(accountId, "system", "Đừng để mất chuỗi " + snap.streakDays() + " ngày!", content));
                    }
                }
            } catch (Exception ignored) {
            }
        }

        return toCreate.isEmpty() ? List.of() : notifRepo.saveAll(toCreate);
    }

    private ThongBao buildNotif(UUID accountId, String type, String title, String content) {
        ThongBao tb = new ThongBao();
        tb.setAccountId(accountId);
        tb.setType(type);
        tb.setTitle(title);
        tb.setContent(content);
        tb.setRead(false);
        return tb;
    }
}
