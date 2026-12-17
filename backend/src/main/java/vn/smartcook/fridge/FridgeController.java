package vn.smartcook.fridge;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.text.Normalizer;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.NguyenLieuCongThuc;

@RestController
@RequestMapping("/api/fridge/items")
public class FridgeController {
    private static final BigDecimal ZERO_EPSILON = new BigDecimal("0.0005");

    private final NguyenLieuRepository repository;
    private final CongThucRepository recipeRepository;
    private final GeminiVisionService geminiVisionService;

    @Autowired
    public FridgeController(
            NguyenLieuRepository repository,
            CongThucRepository recipeRepository,
            GeminiVisionService geminiVisionService
    ) {
        this.repository = repository;
        this.recipeRepository = recipeRepository;
        this.geminiVisionService = geminiVisionService;
    }

    @GetMapping
    public Map<String, Object> list(HttpServletRequest request) {
        UUID accountId = accountId(request);
        List<FridgeDto> dtos = repository.findByAccountIdOrderByExpiryDateAsc(accountId)
                .stream()
                .map(FridgeDto::from)
                .toList();
        return Map.of("items", dtos);
    }

    @PostMapping
    public Map<String, Object> create(@Valid @RequestBody IngredientRequest body, HttpServletRequest request) {
        NguyenLieuTuLanh item = new NguyenLieuTuLanh();
        item.setAccountId(accountId(request));
        apply(item, body, true);
        return Map.of("item", FridgeDto.from(repository.save(item)));
    }

    @PatchMapping("/{id}")
    public Map<String, Object> update(
            @PathVariable UUID id,
            @Valid @RequestBody IngredientRequest body,
            HttpServletRequest request
    ) {
        NguyenLieuTuLanh item = repository.findByIdAndAccountId(id, accountId(request))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy nguyên liệu."));
        apply(item, body, false);
        return Map.of("item", FridgeDto.from(repository.save(item)));
    }

    @DeleteMapping("/{id}")
    public Map<String, String> delete(@PathVariable UUID id, HttpServletRequest request) {
        NguyenLieuTuLanh item = repository.findByIdAndAccountId(id, accountId(request))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy nguyên liệu."));
        repository.delete(item);
        return Map.of("message", "Đã xóa nguyên liệu.");
    }

    /**
     * Chức năng 8: Cảnh báo nguyên liệu sắp hết hạn (<= 2 ngày) và đã hết hạn.
     */
    @GetMapping("/alerts")
    public Map<String, Object> expiryAlerts(HttpServletRequest request) {
        UUID accountId = accountId(request);
        List<NguyenLieuTuLanh> all = repository.findByAccountIdOrderByExpiryDateAsc(accountId);
        LocalDate today = LocalDate.now();

        List<FridgeDto> expired = new ArrayList<>();
        List<FridgeDto> expiringSoon = new ArrayList<>();
        List<Map<String, Object>> alerts = new ArrayList<>();

        for (NguyenLieuTuLanh item : all) {
            if (item.getExpiryDate() == null) continue;
            long daysLeft = ChronoUnit.DAYS.between(today, item.getExpiryDate());
            FridgeDto dto = FridgeDto.from(item);
            if (daysLeft < 0) {
                expired.add(dto);
                alerts.add(Map.of(
                        "itemId", dto.id(),
                        "name", dto.name(),
                        "severity", "expired",
                        "daysLeft", daysLeft,
                        "message", dto.name() + " đã hết hạn " + Math.abs(daysLeft) + " ngày. Nên kiểm tra và loại bỏ."
                ));
            } else if (daysLeft <= 2) {
                expiringSoon.add(dto);
                String when = daysLeft == 0 ? "hôm nay" : (daysLeft == 1 ? "ngày mai" : "sau " + daysLeft + " ngày");
                alerts.add(Map.of(
                        "itemId", dto.id(),
                        "name", dto.name(),
                        "severity", "expiring",
                        "daysLeft", daysLeft,
                        "message", dto.name() + " sẽ hết hạn vào " + when + ". Hãy ưu tiên nấu ngay!"
                ));
            }
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("expiringCount", expiringSoon.size());
        res.put("expiredCount", expired.size());
        res.put("expiringItems", expiringSoon);
        res.put("expiredItems", expired);
        res.put("alerts", alerts);
        return res;
    }

    /**
     * Chức năng 9 & 10: Tự cập nhật tủ lạnh và trừ số lượng nguyên liệu đã sử dụng sau khi nấu.
     */
    @PostMapping("/consume")
    @Transactional
    public Map<String, Object> consumeAfterCooking(
            @RequestBody(required = false) ConsumeRequest body,
            HttpServletRequest request
    ) {
        UUID accountId = accountId(request);
        if (body == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu thông tin nguyên liệu cần trừ.");
        }

        List<UsedIngredient> toConsume = new ArrayList<>();
        String recipeName = null;

        if (body.recipeId() != null) {
            CongThuc recipe = recipeRepository.findById(body.recipeId())
                    .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
            recipeName = recipe.getName();
            int baseServings = Math.max(1, recipe.getServings());
            int targetServings = (body.servings() != null && body.servings() > 0) ? body.servings() : baseServings;
            BigDecimal scale = BigDecimal.valueOf(targetServings)
                    .divide(BigDecimal.valueOf(baseServings), 4, RoundingMode.HALF_UP);
            for (NguyenLieuCongThuc ing : recipe.getIngredients()) {
                BigDecimal scaledAmount = ing.getAmount().multiply(scale).setScale(3, RoundingMode.HALF_UP);
                toConsume.add(new UsedIngredient(ing.getName(), scaledAmount, ing.getUnit()));
            }
        }
        if (body.ingredients() != null && !body.ingredients().isEmpty()) {
            toConsume.addAll(body.ingredients());
        }
        if (toConsume.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Không có nguyên liệu nào để trừ khỏi tủ lạnh.");
        }

        // Sắp xếp theo hạn sử dụng sớm nhất (FEFO - dùng đồ sắp hết hạn trước)
        List<NguyenLieuTuLanh> fridgeItems = new ArrayList<>(
                repository.findByAccountIdOrderByExpiryDateAsc(accountId));
        Set<UUID> deletedIds = new HashSet<>();
        Set<UUID> updatedIds = new HashSet<>();
        List<Map<String, Object>> deductedLog = new ArrayList<>();

        for (UsedIngredient used : toConsume) {
            if (used == null || used.name() == null || used.name().isBlank()) continue;
            BigDecimal remainingToDeduct = (used.amount() != null && used.amount().compareTo(BigDecimal.ZERO) > 0)
                    ? used.amount()
                    : BigDecimal.ONE;
            String usedUnit = used.unit() != null ? used.unit().trim() : "";

            for (NguyenLieuTuLanh item : fridgeItems) {
                if (deletedIds.contains(item.getId())) continue;
                if (!matchesIngredientName(item.getName(), used.name())) continue;

                BigDecimal deductInItemUnit = convertToTargetUnit(remainingToDeduct, usedUnit, item.getUnit());
                BigDecimal currentQty = item.getQuantity();
                BigDecimal actualDeducted;

                if (currentQty.compareTo(deductInItemUnit.add(ZERO_EPSILON)) <= 0) {
                    actualDeducted = currentQty;
                    deletedIds.add(item.getId());
                    repository.delete(item);
                    BigDecimal backConverted = convertToTargetUnit(actualDeducted, item.getUnit(), usedUnit);
                    remainingToDeduct = remainingToDeduct.subtract(backConverted).max(BigDecimal.ZERO);
                    deductedLog.add(Map.of(
                            "name", item.getName(),
                            "deducted", actualDeducted,
                            "remaining", BigDecimal.ZERO,
                            "unit", item.getUnit(),
                            "removed", true
                    ));
                } else {
                    actualDeducted = deductInItemUnit;
                    BigDecimal nextQty = currentQty.subtract(actualDeducted).setScale(3, RoundingMode.HALF_UP)
                            .stripTrailingZeros();
                    if (nextQty.scale() < 0) nextQty = nextQty.setScale(0);
                    item.setQuantity(nextQty);
                    repository.save(item);
                    updatedIds.add(item.getId());
                    remainingToDeduct = BigDecimal.ZERO;
                    deductedLog.add(Map.of(
                            "name", item.getName(),
                            "deducted", actualDeducted,
                            "remaining", nextQty,
                            "unit", item.getUnit(),
                            "removed", false
                    ));
                }

                if (remainingToDeduct.compareTo(ZERO_EPSILON) <= 0) {
                    break;
                }
            }
        }

        List<FridgeDto> latestItems = repository.findByAccountIdOrderByExpiryDateAsc(accountId)
                .stream()
                .map(FridgeDto::from)
                .toList();

        String summary = deductedLog.isEmpty()
                ? "Không có nguyên liệu khớp trong tủ lạnh để trừ."
                : "Đã tự động trừ " + deductedLog.size() + " nguyên liệu sau khi nấu"
                        + (recipeName != null ? " món \"" + recipeName + "\"." : ".");

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("updatedCount", updatedIds.size());
        res.put("removedCount", deletedIds.size());
        res.put("deductedItems", deductedLog);
        res.put("items", latestItems);
        res.put("message", summary);
        return res;
    }

    /**
     * Chức năng 11, 12, 13: Gợi ý món ăn từ nguyên liệu có sẵn, ưu tiên nguyên liệu sắp hết hạn,
     * và gợi ý tận dụng thực phẩm còn dư.
     */
    @GetMapping("/suggestions")
    public Map<String, Object> suggestRecipes(
            @RequestParam(defaultValue = "true") boolean prioritizeExpiring,
            @RequestParam(defaultValue = "false") boolean includeLeftoverAi,
            HttpServletRequest request
    ) {
        UUID accountId = accountId(request);
        List<NguyenLieuTuLanh> fridgeItems = repository.findByAccountIdOrderByExpiryDateAsc(accountId);
        LocalDate today = LocalDate.now();

        List<NguyenLieuTuLanh> usableItems = fridgeItems.stream()
                .filter(i -> i.getExpiryDate() == null || ChronoUnit.DAYS.between(today, i.getExpiryDate()) >= 0)
                .toList();

        Set<String> expiringNames = new LinkedHashSet<>();
        for (NguyenLieuTuLanh item : usableItems) {
            if (item.getExpiryDate() != null) {
                long daysLeft = ChronoUnit.DAYS.between(today, item.getExpiryDate());
                if (daysLeft <= 2) {
                    expiringNames.add(item.getName());
                }
            }
        }

        List<CongThuc> visibleRecipes = recipeRepository.findAll().stream()
                .filter(r -> !"private".equalsIgnoreCase(r.getPrivacy())
                        || (r.getAuthor() != null && r.getAuthor().getId().equals(accountId)))
                .toList();

        List<Map<String, Object>> scored = new ArrayList<>();
        for (CongThuc recipe : visibleRecipes) {
            List<String> matched = new ArrayList<>();
            List<String> expiringMatched = new ArrayList<>();
            List<String> missing = new ArrayList<>();

            for (NguyenLieuCongThuc ing : recipe.getIngredients()) {
                NguyenLieuTuLanh matchedFridge = usableItems.stream()
                        .filter(f -> matchesIngredientName(f.getName(), ing.getName()))
                        .findFirst()
                        .orElse(null);
                if (matchedFridge != null) {
                    matched.add(matchedFridge.getName());
                    if (expiringNames.contains(matchedFridge.getName())) {
                        expiringMatched.add(matchedFridge.getName());
                    }
                } else {
                    missing.add(ing.getName());
                }
            }

            if (matched.isEmpty()) continue;

            int totalIng = Math.max(1, recipe.getIngredients().size());
            double ratio = (double) matched.size() / totalIng;
            double score = ratio * 100.0 + matched.size() * 12.0;
            if (prioritizeExpiring && !expiringMatched.isEmpty()) {
                score += expiringMatched.size() * 45.0;
            }

            String badge;
            if (!expiringMatched.isEmpty()) {
                badge = "Ưu tiên dùng nguyên liệu sắp hết hạn";
            } else if (missing.isEmpty()) {
                badge = "Đủ nguyên liệu nấu ngay";
            } else {
                badge = "Tận dụng đồ còn dư (" + matched.size() + "/" + totalIng + " nguyên liệu)";
            }

            Map<String, Object> dto = new LinkedHashMap<>();
            dto.put("recipeId", recipe.getId().toString());
            dto.put("name", recipe.getName());
            dto.put("category", recipe.getCategory());
            dto.put("minutes", recipe.getMinutes());
            dto.put("difficulty", recipe.getDifficulty());
            dto.put("cost", recipe.getCost());
            dto.put("servings", recipe.getServings());
            dto.put("imageUrl", recipe.getImageUrl());
            dto.put("matchedIngredients", matched);
            dto.put("expiringMatchedIngredients", expiringMatched);
            dto.put("missingIngredients", missing);
            dto.put("matchRatio", Math.round(ratio * 100.0) / 100.0);
            dto.put("priorityScore", Math.round(score * 10.0) / 10.0);
            dto.put("badge", badge);
            scored.add(dto);
        }

        scored.sort((a, b) -> Double.compare(
                ((Number) b.get("priorityScore")).doubleValue(),
                ((Number) a.get("priorityScore")).doubleValue()
        ));

        List<Map<String, Object>> leftoverIdeas = List.of();
        if (includeLeftoverAi && !usableItems.isEmpty()) {
            leftoverIdeas = buildLeftoverIdeas(usableItems, expiringNames);
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("fridgeCount", usableItems.size());
        res.put("expiringCount", expiringNames.size());
        res.put("expiringIngredients", new ArrayList<>(expiringNames));
        res.put("suggestions", scored);
        res.put("leftoverIdeas", leftoverIdeas);
        return res;
    }

    /**
     * Chức năng 13: Gợi ý món ăn sáng tạo tận dụng thực phẩm còn dư (dùng Gemini AI + fallback thông minh).
     */
    @PostMapping("/leftover-ideas")
    public Map<String, Object> generateLeftoverIdeas(HttpServletRequest request) {
        UUID accountId = accountId(request);
        List<NguyenLieuTuLanh> fridgeItems = repository.findByAccountIdOrderByExpiryDateAsc(accountId);
        LocalDate today = LocalDate.now();
        List<NguyenLieuTuLanh> usableItems = fridgeItems.stream()
                .filter(i -> i.getExpiryDate() == null || ChronoUnit.DAYS.between(today, i.getExpiryDate()) >= 0)
                .toList();

        if (usableItems.isEmpty()) {
            return Map.of(
                    "ideas", List.of(),
                    "message", "Tủ lạnh chưa có nguyên liệu còn hạn để gợi ý món tận dụng."
            );
        }

        Set<String> expiringNames = new LinkedHashSet<>();
        for (NguyenLieuTuLanh item : usableItems) {
            if (item.getExpiryDate() != null && ChronoUnit.DAYS.between(today, item.getExpiryDate()) <= 2) {
                expiringNames.add(item.getName());
            }
        }

        List<Map<String, Object>> ideas = buildLeftoverIdeas(usableItems, expiringNames);
        return Map.of(
                "ideas", ideas,
                "expiringIngredients", new ArrayList<>(expiringNames),
                "message", "Đã tạo " + ideas.size() + " gợi ý món tận dụng thực phẩm còn dư trong tủ lạnh."
        );
    }

    private List<Map<String, Object>> buildLeftoverIdeas(
            List<NguyenLieuTuLanh> usableItems,
            Set<String> expiringNames
    ) {
        List<String> availableLabels = usableItems.stream()
                .map(i -> {
                    String catTag = "Thức ăn thừa".equalsIgnoreCase(i.getCategory()) ? " - thức ăn thừa đã nấu" : "";
                    return i.getName() + " (" + i.getQuantity().stripTrailingZeros().toPlainString()
                            + " " + i.getUnit() + catTag + ")";
                })
                .toList();
        List<GeminiVisionService.LeftoverDishIdea> aiIdeas =
                geminiVisionService.suggestLeftoverDishes(availableLabels, new ArrayList<>(expiringNames));
        if (!aiIdeas.isEmpty()) {
            return aiIdeas.stream().map(idea -> {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("name", idea.name());
                m.put("reason", idea.reason());
                m.put("usedIngredients", idea.usedIngredients());
                m.put("minutes", idea.minutes());
                m.put("quickSteps", idea.quickSteps());
                m.put("source", "Gemini AI");
                return m;
            }).toList();
        }

        // Fallback nội bộ tận dụng nguyên liệu có sẵn theo nhóm phổ biến
        List<Map<String, Object>> fallback = new ArrayList<>();
        List<String> names = usableItems.stream().map(NguyenLieuTuLanh::getName).toList();
        String joined = normalizeName(String.join(" ", names));

        if (joined.contains("trung") && joined.contains("ca chua")) {
            fallback.add(makeIdea(
                    "Trứng xào cà chua nhanh gọn",
                    "Tận dụng ngay trứng và cà chua đang có sẵn trong tủ lạnh.",
                    List.of("Trứng gà", "Cà chua"),
                    10,
                    "Đánh tan trứng với chút nước mắm, xào cà chua chín mềm rồi đổ trứng vào đảo đều tay."
            ));
        }
        if (joined.contains("chuoi") && joined.contains("trung")) {
            fallback.add(makeIdea(
                    "Bánh pancake chuối trứng gà yến mạch",
                    "Tận dụng chuối chín và trứng gà làm bữa sáng hoặc món ăn vặt không cần bột cầu kỳ.",
                    List.of("Chuối", "Trứng gà"),
                    12,
                    "Dầm nhuyễn chuối chín, trộn đều với trứng gà rồi áp chảo lửa nhỏ mỗi mặt 2 phút."
            ));
        }
        if (fallback.isEmpty()) {
            List<String> topItems = names.stream().limit(3).toList();
            fallback.add(makeIdea(
                    "Món xào/trộn thập cẩm từ " + String.join(", ", topItems),
                    expiringNames.isEmpty()
                            ? "Tận dụng nhanh thực phẩm còn dư trong tủ lạnh."
                            : "Ưu tiên xử lý sớm: " + String.join(", ", expiringNames) + ".",
                    topItems,
                    15,
                    "Sơ chế sạch các nguyên liệu, cắt vừa ăn và đảo nhanh tay trên lửa lớn với tỏi và chút gia vị."
            ));
        }
        return fallback;
    }

    private Map<String, Object> makeIdea(
            String name, String reason, List<String> used, int minutes, String quickSteps) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("name", name);
        m.put("reason", reason);
        m.put("usedIngredients", used);
        m.put("minutes", minutes);
        m.put("quickSteps", quickSteps);
        m.put("source", "SmartCook Rule");
        return m;
    }

    private void apply(NguyenLieuTuLanh item, IngredientRequest body, boolean isCreate) {
        String cleanName = body.name().trim();
        item.setName(cleanName);
        item.setQuantity(body.quantity());
        item.setUnit(body.unit().trim());
        item.setExpiryDate(body.expiryDate());
        if (body.category() != null && !body.category().isBlank()) {
            item.setCategory(body.category().trim());
        } else if (isCreate || item.getCategory() == null || item.getCategory().isBlank()) {
            item.setCategory(inferCategory(cleanName));
        }
        if (body.purchasedDate() != null) {
            item.setPurchasedDate(body.purchasedDate());
        } else if (isCreate && item.getPurchasedDate() == null) {
            item.setPurchasedDate(LocalDate.now());
        }
        if (body.imageUrl() != null) {
            String trimmedUrl = body.imageUrl().trim();
            item.setImageUrl(trimmedUrl.isEmpty() ? null : trimmedUrl);
        }
    }

    public static String inferCategory(String name) {
        String n = normalizeName(name);
        if (n.contains("thuc an thua") || n.contains("do an thua") || n.contains("com nguoi")
                || n.contains("thit kho") || n.contains("ca kho") || n.contains("ca chien")
                || n.contains("canh ") || n.contains(" xao") || n.contains(" luoc")
                || n.contains(" rim") || n.contains(" nuong") || n.contains(" ham ")
                || n.contains("chao ") || n.contains("sup ") || n.contains("mon du")
                || n.contains("hop com")) {
            return "Thức ăn thừa";
        }
        if (n.contains("chuoi") || n.contains("tao") || n.contains("cam") || n.contains("xoai")
                || n.contains("dua hau") || n.contains("nho") || n.contains("dau tay") || n.contains("oi")) {
            return "Trái cây";
        }
        if (n.contains("rau") || n.contains("cai") || n.contains("can o") || n.contains("tan o")
                || n.contains("can tay") || n.contains("mong toi") || n.contains("xa lach")
                || n.contains("ngo ") || n.contains("he ") || n.contains("ca chua") || n.contains("ca rot")
                || n.contains("khoai") || n.contains("bi ") || n.contains("dua leo") || n.contains("hanh")
                || n.contains("nam") || n.contains("toi") || n.contains("gung") || n.contains("ot")) {
            return "Rau củ";
        }
        if (n.contains("sua") || n.contains("pho mai") || n.contains("bo lat")) {
            return "Sữa & Đồ uống";
        }
        if (n.contains("thit") || n.contains("ga") || n.contains("ca ") || n.contains("tom") || n.contains("muc")) {
            return "Thịt & Hải sản";
        }
        if (n.contains("muoi") || n.contains("duong") || n.contains("tieu") || n.contains("mam")
                || n.contains("tuong") || n.contains("dau an") || n.contains("mat ong")) {
            return "Gia vị";
        }
        return "Thực phẩm";
    }

    static boolean matchesIngredientName(String fridgeName, String recipeIngredientName) {
        String a = normalizeName(fridgeName);
        String b = normalizeName(recipeIngredientName);
        if (a.isEmpty() || b.isEmpty()) return false;
        if (a.equals(b) || a.contains(b) || b.contains(a)) return true;
        // So sánh theo cụm từ chính (>= 2 ký tự) để khớp "Trứng gà tươi" với "Trứng gà"
        Set<String> tokensA = new HashSet<>(Arrays.asList(a.split("\\s+")));
        Set<String> tokensB = new HashSet<>(Arrays.asList(b.split("\\s+")));
        tokensA.removeIf(s -> s.length() < 2);
        tokensB.removeIf(s -> s.length() < 2);
        if (tokensA.isEmpty() || tokensB.isEmpty()) return false;
        int overlap = 0;
        for (String t : tokensA) {
            if (tokensB.contains(t)) overlap++;
        }
        return overlap >= Math.min(tokensA.size(), tokensB.size()) && overlap >= 1;
    }

    static BigDecimal convertToTargetUnit(BigDecimal amount, String fromUnit, String toUnit) {
        String f = normalizeName(fromUnit);
        String t = normalizeName(toUnit);
        if (f.equals(t) || f.isEmpty() || t.isEmpty()) return amount;
        if ((f.equals("kg") || f.equals("kilogram")) && (t.equals("g") || t.equals("gr") || t.equals("gram"))) {
            return amount.multiply(BigDecimal.valueOf(1000));
        }
        if ((f.equals("g") || f.equals("gr") || f.equals("gram")) && (t.equals("kg") || t.equals("kilogram"))) {
            return amount.divide(BigDecimal.valueOf(1000), 4, RoundingMode.HALF_UP);
        }
        if ((f.equals("l") || f.equals("lit")) && t.equals("ml")) {
            return amount.multiply(BigDecimal.valueOf(1000));
        }
        if (f.equals("ml") && (t.equals("l") || t.equals("lit"))) {
            return amount.divide(BigDecimal.valueOf(1000), 4, RoundingMode.HALF_UP);
        }
        return amount;
    }

    private static String normalizeName(String raw) {
        if (raw == null) return "";
        String decomposed = Normalizer.normalize(raw.toLowerCase(Locale.ROOT).trim(), Normalizer.Form.NFD);
        return decomposed.replaceAll("\\p{M}", "").replace('đ', 'd').replaceAll("\\s+", " ");
    }

    private UUID accountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Phiên đăng nhập không hợp lệ.");
    }

    public record IngredientRequest(
            @NotBlank @Size(max = 150) String name,
            @NotNull @DecimalMin("0.001") BigDecimal quantity,
            @NotBlank @Size(max = 30) String unit,
            @Size(max = 60) String category,
            LocalDate purchasedDate,
            LocalDate expiryDate,
            @Size(max = 500) String imageUrl
    ) { }

    public record UsedIngredient(String name, BigDecimal amount, String unit) { }

    public record ConsumeRequest(
            UUID recipeId,
            Integer servings,
            List<UsedIngredient> ingredients
    ) { }

    public record FridgeDto(
            String id,
            String name,
            BigDecimal quantity,
            String unit,
            String category,
            LocalDate purchasedDate,
            LocalDate expiryDate,
            Long daysLeft,
            String status,
            String imageUrl
    ) {
        static FridgeDto from(NguyenLieuTuLanh item) {
            Long daysLeft = item.getExpiryDate() != null
                    ? ChronoUnit.DAYS.between(LocalDate.now(), item.getExpiryDate())
                    : null;
            String status = "fresh";
            if (daysLeft != null) {
                if (daysLeft < 0) status = "expired";
                else if (daysLeft <= 2) status = "expiring";
            }
            LocalDate purchased = item.getPurchasedDate() != null
                    ? item.getPurchasedDate()
                    : (item.getCreatedAt() != null ? item.getCreatedAt().toLocalDate() : LocalDate.now());
            String cat = (item.getCategory() != null && !item.getCategory().isBlank())
                    ? item.getCategory()
                    : inferCategory(item.getName());
            return new FridgeDto(
                    item.getId() != null ? item.getId().toString() : "",
                    item.getName(),
                    item.getQuantity(),
                    item.getUnit(),
                    cat,
                    purchased,
                    item.getExpiryDate(),
                    daysLeft,
                    status,
                    item.getImageUrl()
            );
        }
    }
}
