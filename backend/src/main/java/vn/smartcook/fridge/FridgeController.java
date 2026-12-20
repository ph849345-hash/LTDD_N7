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
import vn.smartcook.nutrition.HoSoSucKhoe;
import vn.smartcook.nutrition.HoSoSucKhoeRepository;
import vn.smartcook.nutrition.NhatKyTruTuLanh;
import vn.smartcook.nutrition.NhatKyTruTuLanhRepository;
import vn.smartcook.nutrition.NutritionFoodService;
import vn.smartcook.nutrition.NutritionWorkflowDtos.IngredientLookupInput;
import vn.smartcook.nutrition.NutritionWorkflowDtos.IngredientNutritionBreakdown;
import vn.smartcook.nutrition.NutritionWorkflowDtos.RecipeNutritionSummary;
import vn.smartcook.nutrition.RecipeNutritionService;
import vn.smartcook.personalization.DietaryTagClassifier;
import vn.smartcook.personalization.SoThichAnUong;
import vn.smartcook.personalization.SoThichAnUongRepository;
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
    private final NutritionFoodService nutritionFoodService;
    private final RecipeNutritionService recipeNutritionService;
    private final HoSoSucKhoeRepository healthProfileRepo;
    private final SoThichAnUongRepository foodPrefRepo;
    private final NhatKyTruTuLanhRepository deductionLogRepo;

    public FridgeController(
            NguyenLieuRepository repository,
            CongThucRepository recipeRepository,
            GeminiVisionService geminiVisionService
    ) {
        this(repository, recipeRepository, geminiVisionService, null, null, null, null, null);
    }

    @Autowired
    public FridgeController(
            NguyenLieuRepository repository,
            CongThucRepository recipeRepository,
            GeminiVisionService geminiVisionService,
            NutritionFoodService nutritionFoodService,
            RecipeNutritionService recipeNutritionService,
            HoSoSucKhoeRepository healthProfileRepo,
            SoThichAnUongRepository foodPrefRepo,
            NhatKyTruTuLanhRepository deductionLogRepo
    ) {
        this.repository = repository;
        this.recipeRepository = recipeRepository;
        this.geminiVisionService = geminiVisionService;
        this.nutritionFoodService = nutritionFoodService;
        this.recipeNutritionService = recipeNutritionService;
        this.healthProfileRepo = healthProfileRepo;
        this.foodPrefRepo = foodPrefRepo;
        this.deductionLogRepo = deductionLogRepo;
    }

    private record PurgeOutcome(List<NguyenLieuTuLanh> activeItems, List<String> removedExpiredNames) { }

    private PurgeOutcome purgeExpiredItems(UUID accountId) {
        List<NguyenLieuTuLanh> all = repository.findByAccountIdOrderByExpiryDateAsc(accountId);
        LocalDate today = LocalDate.now();
        List<NguyenLieuTuLanh> active = new ArrayList<>();
        List<String> removedNames = new ArrayList<>();

        for (NguyenLieuTuLanh item : all) {
            if (item.getExpiryDate() != null && item.getExpiryDate().isBefore(today)) {
                repository.delete(item);
                removedNames.add(item.getName());
            } else {
                active.add(item);
            }
        }
        return new PurgeOutcome(active, removedNames);
    }

    @GetMapping
    @Transactional
    public Map<String, Object> list(HttpServletRequest request) {
        UUID accountId = accountId(request);
        PurgeOutcome outcome = purgeExpiredItems(accountId);
        List<FridgeDto> dtos = outcome.activeItems().stream()
                .map(FridgeDto::from)
                .toList();

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("items", dtos);
        res.put("autoRemovedExpiredCount", outcome.removedExpiredNames().size());
        res.put("autoRemovedExpiredNames", outcome.removedExpiredNames());
        return res;
    }

    @PostMapping
    public Map<String, Object> create(@Valid @RequestBody IngredientRequest body, HttpServletRequest request) {
        if (body.expiryDate() != null && body.expiryDate().isBefore(LocalDate.now())) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Nguyên liệu đã quá hạn sử dụng — hệ thống không lưu thực phẩm đã hết hạn vào tủ lạnh."
            );
        }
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
        if (body.expiryDate() != null && body.expiryDate().isBefore(LocalDate.now())) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Nguyên liệu đã quá hạn sử dụng — vui lòng xóa hoặc chọn hạn sử dụng từ hôm nay trở đi."
            );
        }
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
     * Chức năng 8: Cảnh báo nguyên liệu sắp hết hạn (<= 2 ngày) và tự động dọn nguyên liệu đã quá hạn.
     */
    @GetMapping("/alerts")
    @Transactional
    public Map<String, Object> expiryAlerts(HttpServletRequest request) {
        UUID accountId = accountId(request);
        PurgeOutcome outcome = purgeExpiredItems(accountId);
        LocalDate today = LocalDate.now();

        List<FridgeDto> expiringSoon = new ArrayList<>();
        List<Map<String, Object>> alerts = new ArrayList<>();

        for (NguyenLieuTuLanh item : outcome.activeItems()) {
            if (item.getExpiryDate() == null) continue;
            long daysLeft = ChronoUnit.DAYS.between(today, item.getExpiryDate());
            FridgeDto dto = FridgeDto.from(item);
            if (daysLeft >= 0 && daysLeft <= 2) {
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
        res.put("expiredCount", 0);
        res.put("autoRemovedExpiredCount", outcome.removedExpiredNames().size());
        res.put("autoRemovedExpiredNames", outcome.removedExpiredNames());
        res.put("expiringItems", expiringSoon);
        res.put("expiredItems", List.of());
        res.put("alerts", alerts);
        return res;
    }

    /**
     * Chức năng 9 & 10: Tự cập nhật tủ lạnh và trừ số lượng nguyên liệu đã sử dụng sau khi nấu
     * (bảo vệ chống trừ trùng lặp khi truyền cookingSessionId).
     */
    @PostMapping("/consume")
    @Transactional
    public Map<String, Object> consumeAfterCooking(
            @RequestBody(required = false) ConsumeRequest body,
            HttpServletRequest request
    ) {
        return consumeForAccount(accountId(request), body);
    }

    @Transactional
    public Map<String, Object> consumeForAccount(UUID accountId, ConsumeRequest body) {
        if (body == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu thông tin nguyên liệu cần trừ.");
        }

        String sessionId = (body.cookingSessionId() != null && !body.cookingSessionId().isBlank())
                ? body.cookingSessionId().trim()
                : null;
        if (sessionId != null && deductionLogRepo != null) {
            Optional<NhatKyTruTuLanh> prev = deductionLogRepo.findByAccountIdAndCookingSessionId(accountId, sessionId);
            if (prev.isPresent()) {
                List<FridgeDto> currentItems = repository.findByAccountIdOrderByExpiryDateAsc(accountId)
                        .stream()
                        .map(FridgeDto::from)
                        .toList();
                Map<String, Object> dupRes = new LinkedHashMap<>();
                dupRes.put("alreadyDeducted", true);
                dupRes.put("updatedCount", 0);
                dupRes.put("removedCount", 0);
                dupRes.put("deductedItems", List.of());
                dupRes.put("items", currentItems);
                dupRes.put("message", "Nguyên liệu cho phiên nấu này đã được trừ trước đó (không trừ trùng lặp).");
                return dupRes;
            }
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
                    // Cập nhật lại khối lượng thực tế (g) tỷ lệ thuận nếu nguyên liệu có lưu khối lượng
                    if (item.getWeightGrams() != null && currentQty.compareTo(BigDecimal.ZERO) > 0) {
                        BigDecimal ratio = nextQty.divide(currentQty, 4, RoundingMode.HALF_UP);
                        item.setWeightGrams(item.getWeightGrams().multiply(ratio).setScale(2, RoundingMode.HALF_UP));
                    }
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

        if (sessionId != null && deductionLogRepo != null) {
            NhatKyTruTuLanh record = new NhatKyTruTuLanh();
            record.setAccountId(accountId);
            record.setCookingSessionId(sessionId);
            record.setRecipeId(body.recipeId());
            record.setDishName(recipeName);
            record.setCookedServings(BigDecimal.valueOf(
                    body.servings() != null && body.servings() > 0 ? body.servings() : 1));
            record.setDeductedCount(deductedLog.size());
            deductionLogRepo.save(record);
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
        res.put("alreadyDeducted", false);
        res.put("updatedCount", updatedIds.size());
        res.put("removedCount", deletedIds.size());
        res.put("deductedItems", deductedLog);
        res.put("items", latestItems);
        res.put("message", summary);
        return res;
    }

    /**
     * Chức năng 11, 12, 13 + Kết nối Hồ sơ sức khỏe & Dinh dưỡng:
     * Tự xóa nguyên liệu quá hạn, ưu tiên nguyên liệu sắp hết hạn, loại trừ tuyệt đối dị ứng,
     * chấm điểm phù hợp BMI/mục tiêu/chế độ ăn và gắn thông tin dinh dưỡng tham khảo trên từng món.
     */
    @GetMapping("/suggestions")
    @Transactional
    public Map<String, Object> suggestRecipes(
            @RequestParam(defaultValue = "true") boolean prioritizeExpiring,
            @RequestParam(defaultValue = "false") boolean includeLeftoverAi,
            HttpServletRequest request
    ) {
        UUID accountId = accountId(request);
        PurgeOutcome purge = purgeExpiredItems(accountId);
        List<NguyenLieuTuLanh> usableItems = purge.activeItems();
        LocalDate today = LocalDate.now();

        Set<String> expiringNames = new LinkedHashSet<>();
        for (NguyenLieuTuLanh item : usableItems) {
            if (item.getExpiryDate() != null) {
                long daysLeft = ChronoUnit.DAYS.between(today, item.getExpiryDate());
                if (daysLeft <= 2) {
                    expiringNames.add(item.getName());
                }
            }
        }

        HoSoSucKhoe healthProfile = healthProfileRepo != null
                ? healthProfileRepo.findById(accountId).orElse(null)
                : null;
        SoThichAnUong foodPref = foodPrefRepo != null
                ? foodPrefRepo.findById(accountId).orElse(null)
                : null;

        Set<String> allergies = new LinkedHashSet<>();
        Set<String> dislikes = new LinkedHashSet<>();
        Set<String> dietModes = new LinkedHashSet<>();
        if (healthProfile != null) {
            allergies.addAll(splitCsv(healthProfile.getAllergies()));
            dislikes.addAll(splitCsv(healthProfile.getDislikes()));
            dietModes.addAll(splitCsv(healthProfile.getDietModes()));
        }
        if (foodPref != null) {
            allergies.addAll(splitCsv(foodPref.getAllergies()));
            dislikes.addAll(splitCsv(foodPref.getDislikes()));
            dietModes.addAll(splitCsv(foodPref.getDiets()));
        }

        boolean safeAdultGoal = healthProfile != null
                && healthProfile.getAge() >= 18
                && !healthProfile.isPregnantOrMedicalCondition();
        String activeGoal = safeAdultGoal ? healthProfile.getWeightGoal() : null;

        List<CongThuc> visibleRecipes = recipeRepository.findAll().stream()
                .filter(r -> !"private".equalsIgnoreCase(r.getPrivacy())
                        || (r.getAuthor() != null && r.getAuthor().getId().equals(accountId)))
                .toList();

        int excludedAllergyCount = 0;
        List<Map<String, Object>> scored = new ArrayList<>();

        for (CongThuc recipe : visibleRecipes) {
            // 1. Loại trừ tuyệt đối món chứa nguyên liệu dị ứng
            if (!allergies.isEmpty() && !DietaryTagClassifier.findConflictingTerms(recipe, allergies).isEmpty()) {
                excludedAllergyCount++;
                continue;
            }
            // Với phụ nữ mang thai / bệnh lý đặc biệt, tránh món sống/tái/cay nồng không an toàn
            if (healthProfile != null && healthProfile.isPregnantOrMedicalCondition()) {
                List<String> audiences = DietaryTagClassifier.computeSuitableAudiences(recipe);
                if (!audiences.contains(DietaryTagClassifier.AUDIENCE_PREGNANT)) {
                    continue;
                }
            }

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

            // Giảm ưu tiên món chứa nguyên liệu không thích
            boolean hasDislike = !dislikes.isEmpty()
                    && !DietaryTagClassifier.findConflictingTerms(recipe, dislikes).isEmpty();
            if (hasDislike) {
                score -= 28.0;
            }

            // Chấm điểm theo chế độ ăn & mục tiêu sức khỏe (an toàn, không cực đoan)
            List<String> recipeDietTags = DietaryTagClassifier.computeDietaryTags(recipe);
            List<String> healthReasons = new ArrayList<>();
            boolean wantsVeg = dietModes.contains("an_chay") || dietModes.contains("chay");
            if (wantsVeg && !recipeDietTags.contains(DietaryTagClassifier.DIET_VEGETARIAN)) {
                score -= 40.0;
            } else if (wantsVeg && recipeDietTags.contains(DietaryTagClassifier.DIET_VEGETARIAN)) {
                score += 18.0;
                healthReasons.add("Phù hợp ăn chay");
            }
            if ((dietModes.contains("it_chat_beo") || dietModes.contains("it_dau"))
                    && recipeDietTags.contains(DietaryTagClassifier.DIET_LOW_OIL)) {
                score += 12.0;
                healthReasons.add("Ít dầu mỡ");
            }
            if (dietModes.contains("it_duong") && recipeDietTags.contains(DietaryTagClassifier.DIET_LOW_SUGAR)) {
                score += 10.0;
                healthReasons.add("Ít đường");
            }
            if ((dietModes.contains("giau_protein") || dietModes.contains("giau_dam"))
                    && recipeDietTags.contains(DietaryTagClassifier.DIET_HIGH_PROTEIN)) {
                score += 12.0;
                healthReasons.add("Giàu protein");
            }

            RecipeNutritionSummary nutrition = null;
            if (recipeNutritionService != null) {
                nutrition = recipeNutritionService.calculateForRecipe(recipe, recipe.getServings());
                double kcalPerServing = nutrition.perServing().calories();
                if (nutrition.matchedIngredientCount() > 0) {
                    if ("giam_can".equals(activeGoal) && kcalPerServing >= 120 && kcalPerServing <= 480) {
                        score += 14.0;
                        healthReasons.add("Calo vừa phải cho mục tiêu giảm cân");
                    } else if ("tang_can".equals(activeGoal) && kcalPerServing >= 420) {
                        score += 14.0;
                        healthReasons.add("Giàu năng lượng cho mục tiêu tăng cân");
                    } else if (("duy_tri".equals(activeGoal) || "lanh_manh".equals(activeGoal))
                            && kcalPerServing >= 180 && kcalPerServing <= 620) {
                        score += 8.0;
                        healthReasons.add("Cân bằng dinh dưỡng");
                    }
                    if (dietModes.contains("han_che_muoi") && nutrition.perServing().sodiumMg() <= 600) {
                        score += 10.0;
                        healthReasons.add("Ít natri");
                    }
                }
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
            dto.put("healthFitBadge", healthReasons.isEmpty() ? null : healthReasons.get(0));
            dto.put("healthReasons", healthReasons);
            dto.put("containsDislike", hasDislike);
            if (nutrition != null && nutrition.matchedIngredientCount() > 0) {
                dto.put("caloriesPerServing", nutrition.perServing().calories());
                dto.put("proteinPerServing", nutrition.perServing().protein());
                dto.put("carbPerServing", nutrition.perServing().carb());
                dto.put("fatPerServing", nutrition.perServing().fat());
                dto.put("nutritionCoverage", nutrition.matchedIngredientCount() + "/" + nutrition.totalIngredientCount());
            }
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

        Map<String, Object> healthContext = new LinkedHashMap<>();
        healthContext.put("hasHealthProfile", healthProfile != null);
        healthContext.put("excludedAllergyCount", excludedAllergyCount);
        healthContext.put("allergies", new ArrayList<>(allergies));
        if (healthProfile != null) {
            healthContext.put("bmi", healthProfile.getBmi());
            healthContext.put("weightGoal", activeGoal != null ? activeGoal : "an_toan");
            healthContext.put("dietModes", new ArrayList<>(dietModes));
            if (!safeAdultGoal) {
                healthContext.put("safetyNote",
                        "Hồ sơ thuộc nhóm trẻ em/mang thai/bệnh lý đặc biệt — hệ thống ưu tiên món cân bằng, không áp dụng chế độ giảm cân hay điều trị.");
            }
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("fridgeCount", usableItems.size());
        res.put("expiringCount", expiringNames.size());
        res.put("autoRemovedExpiredCount", purge.removedExpiredNames().size());
        res.put("expiringIngredients", new ArrayList<>(expiringNames));
        res.put("healthContext", healthContext);
        res.put("suggestions", scored);
        res.put("leftoverIdeas", leftoverIdeas);
        return res;
    }

    /**
     * Chức năng 13: Gợi ý món ăn sáng tạo tận dụng thực phẩm còn dư (dùng Gemini AI + fallback thông minh).
     */
    @PostMapping("/leftover-ideas")
    @Transactional
    public Map<String, Object> generateLeftoverIdeas(HttpServletRequest request) {
        UUID accountId = accountId(request);
        PurgeOutcome purge = purgeExpiredItems(accountId);
        List<NguyenLieuTuLanh> usableItems = purge.activeItems();
        LocalDate today = LocalDate.now();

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

        // Lưu thông tin dinh dưỡng & khối lượng thực tế (nếu người dùng đã xác nhận hoặc tự tra kho USDA)
        String preferredState = body.cookingState() != null && !body.cookingState().isBlank()
                ? body.cookingState().trim()
                : ("Thức ăn thừa".equalsIgnoreCase(item.getCategory()) ? "chin" : "song");
        item.setCookingState(preferredState);

        if (body.weightGrams() != null && body.weightGrams().compareTo(BigDecimal.ZERO) > 0) {
            item.setWeightGrams(body.weightGrams().setScale(2, RoundingMode.HALF_UP));
        }
        if (body.foodId() != null) {
            item.setFoodId(body.foodId());
        }

        if (body.caloriesPer100g() != null) {
            item.setCaloriesPer100g(body.caloriesPer100g());
            item.setProteinPer100g(body.proteinPer100g());
            item.setCarbPer100g(body.carbPer100g());
            item.setFatPer100g(body.fatPer100g());
            item.setFiberPer100g(body.fiberPer100g());
            item.setSugarPer100g(body.sugarPer100g());
            item.setSodiumMgPer100g(body.sodiumMgPer100g());
        } else if (nutritionFoodService != null) {
            IngredientNutritionBreakdown matched = nutritionFoodService.evaluateIngredient(
                    new IngredientLookupInput(
                            cleanName,
                            body.quantity().doubleValue(),
                            body.unit(),
                            body.weightGrams() != null ? body.weightGrams().doubleValue() : null,
                            preferredState,
                            body.foodId()
                    )
            );
            if (item.getWeightGrams() == null && matched.weightGrams() > 0) {
                item.setWeightGrams(BigDecimal.valueOf(matched.weightGrams()).setScale(2, RoundingMode.HALF_UP));
            }
            if (matched.hasNutritionData() && matched.per100g() != null) {
                item.setFoodId(matched.foodId());
                item.setCookingState(matched.cookingState());
                item.setCaloriesPer100g(bd2(matched.per100g().calories()));
                item.setProteinPer100g(bd2(matched.per100g().protein()));
                item.setCarbPer100g(bd2(matched.per100g().carb()));
                item.setFatPer100g(bd2(matched.per100g().fat()));
                item.setFiberPer100g(bd2(matched.per100g().fiber()));
                item.setSugarPer100g(bd2(matched.per100g().sugar()));
                item.setSodiumMgPer100g(bd2(matched.per100g().sodiumMg()));
            }
        }
    }

    private BigDecimal bd2(double v) {
        return BigDecimal.valueOf(v).setScale(2, RoundingMode.HALF_UP);
    }

    private List<String> splitCsv(String raw) {
        if (raw == null || raw.isBlank()) return List.of();
        List<String> out = new ArrayList<>();
        for (String part : raw.split(",")) {
            String trimmed = part.trim();
            if (!trimmed.isEmpty()) out.add(trimmed);
        }
        return out;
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
            @Size(max = 500) String imageUrl,
            UUID foodId,
            BigDecimal weightGrams,
            String cookingState,
            BigDecimal caloriesPer100g,
            BigDecimal proteinPer100g,
            BigDecimal carbPer100g,
            BigDecimal fatPer100g,
            BigDecimal fiberPer100g,
            BigDecimal sugarPer100g,
            BigDecimal sodiumMgPer100g
    ) {
        public IngredientRequest(
                String name, BigDecimal quantity, String unit, String category,
                LocalDate purchasedDate, LocalDate expiryDate, String imageUrl
        ) {
            this(name, quantity, unit, category, purchasedDate, expiryDate, imageUrl,
                    null, null, null, null, null, null, null, null, null, null);
        }
    }

    public record UsedIngredient(String name, BigDecimal amount, String unit) { }

    public record ConsumeRequest(
            UUID recipeId,
            Integer servings,
            List<UsedIngredient> ingredients,
            String cookingSessionId
    ) {
        public ConsumeRequest(UUID recipeId, Integer servings, List<UsedIngredient> ingredients) {
            this(recipeId, servings, ingredients, null);
        }
    }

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
            String imageUrl,
            String foodId,
            Double weightGrams,
            String cookingState,
            Double caloriesPer100g,
            Double proteinPer100g,
            Double carbPer100g,
            Double fatPer100g,
            Double fiberPer100g,
            Double sugarPer100g,
            Double sodiumMgPer100g,
            Double totalCalories,
            boolean hasNutritionData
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
            Double cal100 = item.getCaloriesPer100g() != null ? item.getCaloriesPer100g().doubleValue() : null;
            Double wGrams = item.getWeightGrams() != null ? item.getWeightGrams().doubleValue() : null;
            Double totalCal = (cal100 != null && wGrams != null && wGrams > 0)
                    ? Math.round((cal100 * wGrams / 100.0) * 10.0) / 10.0
                    : null;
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
                    item.getImageUrl(),
                    item.getFoodId() != null ? item.getFoodId().toString() : null,
                    wGrams,
                    item.getCookingState() != null ? item.getCookingState() : "song",
                    cal100,
                    item.getProteinPer100g() != null ? item.getProteinPer100g().doubleValue() : null,
                    item.getCarbPer100g() != null ? item.getCarbPer100g().doubleValue() : null,
                    item.getFatPer100g() != null ? item.getFatPer100g().doubleValue() : null,
                    item.getFiberPer100g() != null ? item.getFiberPer100g().doubleValue() : null,
                    item.getSugarPer100g() != null ? item.getSugarPer100g().doubleValue() : null,
                    item.getSodiumMgPer100g() != null ? item.getSodiumMgPer100g().doubleValue() : null,
                    totalCal,
                    cal100 != null
            );
        }
    }
}
