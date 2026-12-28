package vn.smartcook.kitchen;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.learning.LearningAndProgressionService;

/**
 * Thống kê & ghi nhận nhật ký Chống lãng phí thực phẩm (Zero-Waste Impact & Savings).
 */
@Service
public class ZeroWasteService {
    public static final String STATUS_USED_TIMELY = "used_timely";
    public static final String STATUS_RESCUED_EXPIRING = "rescued_expiring";
    public static final String STATUS_EXPIRED_WASTED = "expired_wasted";

    private final NhatKyLangPhiRepository wasteRepo;
    private final NguyenLieuRepository fridgeRepo;
    private final FamilyGroupService familyGroupService;
    private final LearningAndProgressionService learningService;

    @Autowired
    public ZeroWasteService(
            NhatKyLangPhiRepository wasteRepo,
            NguyenLieuRepository fridgeRepo,
            @Autowired(required = false) FamilyGroupService familyGroupService,
            @Autowired(required = false) LearningAndProgressionService learningService
    ) {
        this.wasteRepo = wasteRepo;
        this.fridgeRepo = fridgeRepo;
        this.familyGroupService = familyGroupService;
        this.learningService = learningService;
    }

    @Transactional
    public void recordConsumedIngredient(
            UUID accountId,
            UUID familyGroupId,
            NguyenLieuTuLanh item,
            BigDecimal consumedQty
    ) {
        if (accountId == null || item == null) return;
        boolean wasExpiringSoon = item.getExpiryDate() != null
                && ChronoUnit.DAYS.between(LocalDate.now(), item.getExpiryDate()) <= 2;
        String status = wasExpiringSoon ? STATUS_RESCUED_EXPIRING : STATUS_USED_TIMELY;
        BigDecimal qty = (consumedQty != null && consumedQty.compareTo(BigDecimal.ZERO) > 0)
                ? consumedQty : BigDecimal.ONE;

        NhatKyLangPhiThucPham row = new NhatKyLangPhiThucPham();
        row.setAccountId(accountId);
        row.setFamilyGroupId(familyGroupId);
        row.setIngredientName(item.getName());
        row.setQuantity(qty);
        row.setUnit(item.getUnit() != null ? item.getUnit() : "phần");
        row.setStatus(status);
        row.setEstimatedValueVnd(estimateValueVnd(item.getName(), item.getCategory(), qty, item.getUnit()));
        wasteRepo.save(row);

        if (wasExpiringSoon && learningService != null) {
            learningService.recordZeroWasteRescued(accountId, 1);
        }
    }

    @Transactional
    public void recordExpiredWaste(UUID accountId, UUID familyGroupId, NguyenLieuTuLanh expiredItem) {
        if (accountId == null || expiredItem == null) return;
        BigDecimal qty = expiredItem.getQuantity() != null && expiredItem.getQuantity().compareTo(BigDecimal.ZERO) > 0
                ? expiredItem.getQuantity() : BigDecimal.ONE;
        NhatKyLangPhiThucPham row = new NhatKyLangPhiThucPham();
        row.setAccountId(accountId);
        row.setFamilyGroupId(familyGroupId);
        row.setIngredientName(expiredItem.getName());
        row.setQuantity(qty);
        row.setUnit(expiredItem.getUnit() != null ? expiredItem.getUnit() : "phần");
        row.setStatus(STATUS_EXPIRED_WASTED);
        row.setEstimatedValueVnd(estimateValueVnd(expiredItem.getName(), expiredItem.getCategory(), qty, expiredItem.getUnit()));
        wasteRepo.save(row);
    }

    public Map<String, Object> getSummary(UUID accountId, int days) {
        int safeDays = Math.max(7, Math.min(days, 365));
        LocalDateTime since = LocalDateTime.now().minusDays(safeDays);
        Optional<UUID> groupOpt = familyGroupService != null
                ? familyGroupService.resolveActiveGroupId(accountId)
                : Optional.empty();

        List<NhatKyLangPhiThucPham> logs = groupOpt.isPresent()
                ? wasteRepo.findByFamilyGroupIdAndRecordedAtAfterOrderByRecordedAtDesc(groupOpt.get(), since)
                : wasteRepo.findByAccountIdAndRecordedAtAfterOrderByRecordedAtDesc(accountId, since);

        int timelyCount = 0;
        int rescuedCount = 0;
        int wastedCount = 0;
        long savedVnd = 0;
        long wastedVnd = 0;

        for (NhatKyLangPhiThucPham row : logs) {
            if (STATUS_RESCUED_EXPIRING.equals(row.getStatus())) {
                rescuedCount++;
                savedVnd += row.getEstimatedValueVnd();
            } else if (STATUS_USED_TIMELY.equals(row.getStatus())) {
                timelyCount++;
                savedVnd += row.getEstimatedValueVnd();
            } else if (STATUS_EXPIRED_WASTED.equals(row.getStatus())) {
                wastedCount++;
                wastedVnd += row.getEstimatedValueVnd();
            }
        }

        int totalSavedItems = timelyCount + rescuedCount;
        int totalTracked = totalSavedItems + wastedCount;
        int savedRatePercent = totalTracked == 0
                ? 100
                : (int) Math.round((totalSavedItems * 100.0) / totalTracked);

        List<NguyenLieuTuLanh> currentFridge = groupOpt.isPresent()
                ? fridgeRepo.findByFamilyGroupIdOrderByExpiryDateAsc(groupOpt.get())
                : fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId);
        LocalDate today = LocalDate.now();
        int expiringReadyCount = 0;
        long potentialAtRiskVnd = 0;
        for (NguyenLieuTuLanh item : currentFridge) {
            if (item.getExpiryDate() == null) continue;
            long d = ChronoUnit.DAYS.between(today, item.getExpiryDate());
            if (d >= 0 && d <= 2) {
                expiringReadyCount++;
                potentialAtRiskVnd += estimateValueVnd(
                        item.getName(), item.getCategory(), item.getQuantity(), item.getUnit());
            }
        }

        String impactTitle;
        if (rescuedCount >= 8) impactTitle = "Đại sứ Bếp Xanh SmartCook";
        else if (rescuedCount >= 3 || savedRatePercent >= 90) impactTitle = "Người giữ bếp tiết kiệm";
        else impactTitle = "Đang xây thói quen Zero-Waste";

        List<Map<String, Object>> recentEntries = logs.stream().limit(25).map(r -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", r.getId() != null ? r.getId().toString() : "");
            m.put("ingredientName", r.getIngredientName());
            m.put("quantity", r.getQuantity() != null ? r.getQuantity().doubleValue() : 1.0);
            m.put("unit", r.getUnit());
            m.put("status", r.getStatus());
            m.put("estimatedValueVnd", r.getEstimatedValueVnd());
            m.put("recordedAt", r.getRecordedAt() != null ? r.getRecordedAt().toString() : "");
            return m;
        }).toList();

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("days", safeDays);
        res.put("usedTimelyCount", timelyCount);
        res.put("rescuedExpiringCount", rescuedCount);
        res.put("expiredWastedCount", wastedCount);
        res.put("totalSavedItems", totalSavedItems);
        res.put("savedRatePercent", savedRatePercent);
        res.put("estimatedSavedVnd", savedVnd);
        res.put("estimatedWastedVnd", wastedVnd);
        res.put("expiringReadyCount", expiringReadyCount);
        res.put("potentialAtRiskVnd", potentialAtRiskVnd);
        res.put("impactLevel", impactTitle);
        res.put("recentEntries", recentEntries);
        return res;
    }

    public static int estimateValueVnd(String name, String category, BigDecimal qty, String unit) {
        String n = FridgeController.normalizeName(name);
        String c = FridgeController.normalizeName(category);
        String u = FridgeController.normalizeName(unit);
        double q = qty != null && qty.doubleValue() > 0 ? qty.doubleValue() : 1.0;

        int unitPrice;
        if (n.contains("ca hoi") || n.contains("thit bo") || n.contains("tom")) {
            unitPrice = 65_000;
        } else if (c.contains("thit") || c.contains("hai san") || n.contains("thit") || n.contains("ca ") || n.contains("ga")) {
            unitPrice = 42_000;
        } else if (c.contains("sua") || n.contains("sua") || n.contains("pho mai") || n.contains("trung")) {
            unitPrice = 24_000;
        } else if (c.contains("trai cay") || n.contains("dau tay") || n.contains("cam")) {
            unitPrice = 26_000;
        } else if (c.contains("gia vi")) {
            unitPrice = 10_000;
        } else {
            unitPrice = 16_000;
        }

        if (u.equals("g") || u.equals("gr") || u.equals("gram") || u.equals("ml")) {
            double k = Math.max(0.25, q / 250.0);
            return Math.max(3_000, (int) Math.round((unitPrice * k) / 1000.0) * 1000);
        }
        if (u.equals("kg") || u.equals("l") || u.equals("lit")) {
            return Math.max(10_000, (int) Math.round((unitPrice * q * 3.0) / 1000.0) * 1000);
        }
        double clampedQty = Math.min(q, 12.0);
        return Math.max(5_000, (int) Math.round((unitPrice * (0.65 * clampedQty)) / 1000.0) * 1000);
    }
}
