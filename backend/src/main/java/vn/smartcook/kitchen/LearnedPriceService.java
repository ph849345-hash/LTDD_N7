package vn.smartcook.kitchen;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.smartcook.fridge.FridgeController;

/**
 * Tự học giá đi chợ thực tế từ Hóa đơn OCR & Danh sách đi chợ:
 * - Lưu đơn giá, cửa hàng, đơn vị và tổng tiền mỗi lần người dùng xác nhận hóa đơn hoặc cập nhật giá thực tế.
 * - Tính đơn giá trung bình theo từng nguyên liệu để dự toán ngân sách Thực đơn tuần & Đi chợ sát thực tế.
 */
@Service
public class LearnedPriceService {
    private final LichSuGiaNguyenLieuRepository priceRepo;

    public LearnedPriceService(LichSuGiaNguyenLieuRepository priceRepo) {
        this.priceRepo = priceRepo;
    }

    @Transactional
    public void recordPurchasePrice(
            UUID accountId,
            String rawName,
            double quantity,
            String unit,
            int totalPriceVnd,
            String storeName,
            String source,
            LocalDate purchaseDate
    ) {
        if (accountId == null || rawName == null || rawName.isBlank() || totalPriceVnd <= 0) {
            return;
        }
        String norm = FridgeController.normalizeName(rawName);
        if (norm.isEmpty()) return;

        double safeQty = (Double.isFinite(quantity) && quantity > 0) ? quantity : 1.0;
        String safeUnit = (unit != null && !unit.isBlank()) ? unit.trim() : "phần";
        if (safeUnit.length() > 30) safeUnit = safeUnit.substring(0, 30);

        int unitPrice = (int) Math.max(100, Math.round(totalPriceVnd / safeQty));

        LichSuGiaNguyenLieu entry = new LichSuGiaNguyenLieu();
        entry.setAccountId(accountId);
        entry.setName(rawName.trim().length() > 150 ? rawName.trim().substring(0, 150) : rawName.trim());
        entry.setNormalizedName(norm.length() > 150 ? norm.substring(0, 150) : norm);
        if (storeName != null && !storeName.isBlank()) {
            String s = storeName.trim();
            entry.setStoreName(s.length() > 150 ? s.substring(0, 150) : s);
        }
        entry.setUnit(safeUnit);
        entry.setQuantity(BigDecimal.valueOf(safeQty).setScale(3, RoundingMode.HALF_UP));
        entry.setUnitPriceVnd(unitPrice);
        entry.setTotalPriceVnd(totalPriceVnd);
        entry.setSource(source != null && !source.isBlank() ? source : "receipt");
        entry.setPurchaseDate(purchaseDate != null ? purchaseDate : LocalDate.now());
        priceRepo.save(entry);
    }

    @Transactional(readOnly = true)
    public List<Map<String, Object>> getLearnedPricesSummary(UUID accountId) {
        if (accountId == null) return List.of();
        List<LichSuGiaNguyenLieu> rows = priceRepo.findTop200ByAccountIdOrderByCreatedAtDesc(accountId);
        if (rows.isEmpty()) return List.of();

        Map<String, List<LichSuGiaNguyenLieu>> grouped = new LinkedHashMap<>();
        for (LichSuGiaNguyenLieu row : rows) {
            grouped.computeIfAbsent(row.getNormalizedName(), k -> new ArrayList<>()).add(row);
        }

        List<Map<String, Object>> summary = new ArrayList<>();
        for (Map.Entry<String, List<LichSuGiaNguyenLieu>> entry : grouped.entrySet()) {
            List<LichSuGiaNguyenLieu> list = entry.getValue();
            LichSuGiaNguyenLieu latest = list.get(0);
            int minUnit = list.stream().mapToInt(LichSuGiaNguyenLieu::getUnitPriceVnd).min().orElse(latest.getUnitPriceVnd());
            int maxUnit = list.stream().mapToInt(LichSuGiaNguyenLieu::getUnitPriceVnd).max().orElse(latest.getUnitPriceVnd());
            long sumTotal = 0;
            for (LichSuGiaNguyenLieu r : list) {
                sumTotal += r.getUnitPriceVnd();
            }
            int avgUnit = (int) Math.round(sumTotal / (double) list.size());

            Map<String, Object> m = new LinkedHashMap<>();
            m.put("name", latest.getName());
            m.put("normalizedName", entry.getKey());
            m.put("unit", latest.getUnit());
            m.put("latestUnitPriceVnd", latest.getUnitPriceVnd());
            m.put("avgUnitPriceVnd", avgUnit);
            m.put("minUnitPriceVnd", minUnit);
            m.put("maxUnitPriceVnd", maxUnit);
            m.put("latestTotalPriceVnd", latest.getTotalPriceVnd());
            m.put("latestQuantity", latest.getQuantity().doubleValue());
            m.put("preferredStore", latest.getStoreName() != null ? latest.getStoreName() : "Siêu thị / Chợ");
            m.put("sampleCount", list.size());
            m.put("lastPurchasedDate", latest.getPurchaseDate().toString());
            summary.add(m);
        }
        return summary;
    }

    @Transactional(readOnly = true)
    public int estimatePriceForIngredient(UUID accountId, String rawName, double quantity, String unit) {
        if (accountId == null || rawName == null || rawName.isBlank()) return 0;
        String norm = FridgeController.normalizeName(rawName);
        if (norm.isEmpty()) return 0;

        List<LichSuGiaNguyenLieu> exact = priceRepo.findTop20ByAccountIdAndNormalizedNameOrderByCreatedAtDesc(accountId, norm);
        List<LichSuGiaNguyenLieu> candidates = !exact.isEmpty()
                ? exact
                : priceRepo.findTop200ByAccountIdOrderByCreatedAtDesc(accountId).stream()
                        .filter(r -> FridgeController.matchesIngredientName(r.getName(), rawName))
                        .toList();
        if (candidates.isEmpty()) return 0;

        LichSuGiaNguyenLieu ref = candidates.get(0);
        double safeQty = (Double.isFinite(quantity) && quantity > 0) ? quantity : 1.0;
        String targetUnit = unit != null && !unit.isBlank() ? unit.trim() : ref.getUnit();

        Optional<BigDecimal> inRefUnit = FridgeController.tryConvertToTargetUnit(
                BigDecimal.valueOf(safeQty), targetUnit, ref.getUnit()
        );
        if (inRefUnit.isPresent()) {
            long est = Math.round(inRefUnit.get().doubleValue() * ref.getUnitPriceVnd());
            return (int) Math.max(1000, Math.min(5_000_000, est));
        }
        return Math.max(1000, ref.getTotalPriceVnd());
    }
}
