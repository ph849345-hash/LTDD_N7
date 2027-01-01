package vn.smartcook.mealplan;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.kitchen.FamilyGroupService;
import vn.smartcook.kitchen.FamilySyncEventService;
import vn.smartcook.kitchen.LearnedPriceService;
import vn.smartcook.nutrition.FoodDiaryService;
import vn.smartcook.nutrition.HoSoSucKhoe;
import vn.smartcook.nutrition.HoSoSucKhoeRepository;
import vn.smartcook.nutrition.NutritionWorkflowDtos.DailyNutritionGoalDto;
import vn.smartcook.nutrition.NutritionWorkflowDtos.RecipeNutritionSummary;
import vn.smartcook.nutrition.RecipeNutritionService;
import vn.smartcook.personalization.DietaryTagClassifier;
import vn.smartcook.personalization.SoThichAnUongRepository;
import vn.smartcook.personalization.ThanhVienGiaDinh;
import vn.smartcook.personalization.ThanhVienGiaDinhRepository;
import vn.smartcook.recipe.BuocNau;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.NguyenLieuCongThuc;
import vn.smartcook.shopping.ShoppingController;

/**
 * Dịch vụ lập, cá nhân hóa và lưu trữ bền vững Thực đơn cá nhân theo ngày/tuần.
 * Tận dụng thư viện CongThuc, Tủ lạnh, Hồ sơ gia đình, Hồ sơ sức khỏe (BMI/TDEE)
 * và kết nối đồng bộ nguyên liệu với Danh sách đi chợ thông minh.
 */
@Service
public class MealPlanService {
    private static final List<String> DAY_NAMES = List.of(
            "Thứ 2", "Thứ 3", "Thứ 4", "Thứ 5", "Thứ 6", "Thứ 7", "Chủ nhật"
    );
    private static final List<String> SLOT_ORDER = List.of("sang", "trua", "toi", "phu");

    private final KeHoachBuaAnRepository planRepo;
    private final CongThucRepository recipeRepo;
    private final NguyenLieuRepository fridgeRepo;
    private final HoSoSucKhoeRepository healthRepo;
    private final SoThichAnUongRepository prefRepo;
    private final ThanhVienGiaDinhRepository memberRepo;
    private final FoodDiaryService foodDiaryService;
    private final RecipeNutritionService recipeNutritionService;
    private final ShoppingController shoppingController;
    private final ObjectMapper objectMapper;
    private FamilyGroupService familyGroupService;
    private FamilySyncEventService syncEventService;
    private LearnedPriceService learnedPriceService;

    @Autowired(required = false)
    public void setLearnedPriceService(LearnedPriceService learnedPriceService) {
        this.learnedPriceService = learnedPriceService;
    }

    @Autowired(required = false)
    public void setSyncEventService(FamilySyncEventService syncEventService) {
        this.syncEventService = syncEventService;
    }

    private void publishPlanSync(UUID actorId, KeHoachBuaAn plan, String action, String summary) {
        if (syncEventService == null || plan == null) return;
        UUID ch = plan.getFamilyGroupId() != null ? plan.getFamilyGroupId() : actorId;
        syncEventService.publishToChannel(ch, actorId, "meal_plan", action, summary);
    }

    @Autowired(required = false)
    public void setFamilyGroupService(FamilyGroupService familyGroupService) {
        this.familyGroupService = familyGroupService;
    }

    @Autowired
    public MealPlanService(
            KeHoachBuaAnRepository planRepo,
            CongThucRepository recipeRepo,
            NguyenLieuRepository fridgeRepo,
            HoSoSucKhoeRepository healthRepo,
            SoThichAnUongRepository prefRepo,
            ThanhVienGiaDinhRepository memberRepo,
            FoodDiaryService foodDiaryService,
            RecipeNutritionService recipeNutritionService,
            ShoppingController shoppingController,
            ObjectMapper objectMapper
    ) {
        this.planRepo = planRepo;
        this.recipeRepo = recipeRepo;
        this.fridgeRepo = fridgeRepo;
        this.healthRepo = healthRepo;
        this.prefRepo = prefRepo;
        this.memberRepo = memberRepo;
        this.foodDiaryService = foodDiaryService;
        this.recipeNutritionService = recipeNutritionService;
        this.shoppingController = shoppingController;
        this.objectMapper = objectMapper;
    }

    public record PlanGenerationRequest(
            String title,
            String scope,
            Integer daysCount,
            Integer mealsPerDay,
            Integer members,
            Integer budget,
            Integer maxMinutes,
            Boolean preferFridge,
            Boolean budgetSaver,
            Boolean applyFamilyFilter,
            String dietFocus,
            String cuisineFocus,
            Boolean healthyMode,
            String idempotencyKey,
            LocalDate weekStart
    ) {
        public PlanGenerationRequest(
                String title,
                String scope,
                Integer daysCount,
                Integer mealsPerDay,
                Integer members,
                Integer budget,
                Integer maxMinutes,
                Boolean preferFridge,
                Boolean budgetSaver,
                Boolean applyFamilyFilter,
                String dietFocus,
                String cuisineFocus,
                Boolean healthyMode,
                String idempotencyKey
        ) {
            this(title, scope, daysCount, mealsPerDay, members, budget, maxMinutes,
                    preferFridge, budgetSaver, applyFamilyFilter, dietFocus, cuisineFocus,
                    healthyMode, idempotencyKey, null);
        }
    }

    public record SlotSwapRequest(
            String mealType,
            Integer dayOrder,
            Integer members,
            Integer budget,
            Integer maxMinutes,
            Boolean preferFridge,
            Boolean budgetSaver,
            Boolean applyFamilyFilter,
            String dietFocus,
            Boolean healthyMode,
            String currentRecipeId,
            List<String> excludeRecipeIds
    ) { }

    private record DietaryConstraints(
            Set<String> excludedTerms,
            Set<String> requiredAudiences,
            Set<String> preferredDiets
    ) { }

    public Map<String, Object> getActivePlan(UUID accountId) {
        return getActivePlan(accountId, null);
    }

    public Map<String, Object> getActivePlan(UUID accountId, LocalDate requestedWeekStart) {
        UUID groupId = familyGroupService != null
                ? familyGroupService.resolveActiveGroupId(accountId).orElse(null)
                : null;
        if (requestedWeekStart != null) {
            LocalDate normalizedMonday = requestedWeekStart.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
            Optional<KeHoachBuaAn> weekPlan = groupId != null
                    ? planRepo.findFirstByFamilyGroupIdAndWeekStartDateOrderByUpdatedAtDesc(groupId, normalizedMonday)
                    : Optional.empty();
            if (weekPlan.isEmpty()) {
                weekPlan = planRepo.findFirstByAccountIdAndWeekStartDateOrderByUpdatedAtDesc(
                        accountId, normalizedMonday);
            }
            if (weekPlan.isPresent()) {
                return Map.of("hasPlan", true, "weekStart", normalizedMonday.toString(), "plan", toDto(weekPlan.get()));
            }
            LocalDate currentMonday = LocalDate.now().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
            if (normalizedMonday.equals(currentMonday)) {
                Optional<KeHoachBuaAn> legacyActive = (groupId != null
                        ? planRepo.findFirstByFamilyGroupIdAndActiveTrueOrderByUpdatedAtDesc(groupId)
                        : planRepo.findFirstByAccountIdAndActiveTrueOrderByUpdatedAtDesc(accountId))
                        .filter(p -> p.getWeekStartDate() == null);
                if (legacyActive.isPresent()) {
                    return Map.of("hasPlan", true, "weekStart", normalizedMonday.toString(), "plan", toDto(legacyActive.get()));
                }
            }
            return Map.of("hasPlan", false, "weekStart", normalizedMonday.toString());
        }
        Optional<KeHoachBuaAn> active = groupId != null
                ? planRepo.findFirstByFamilyGroupIdAndActiveTrueOrderByUpdatedAtDesc(groupId)
                : Optional.empty();
        if (active.isEmpty()) {
            active = planRepo.findFirstByAccountIdAndActiveTrueOrderByUpdatedAtDesc(accountId);
        }
        return active.map(p -> Map.<String, Object>of("hasPlan", true, "plan", toDto(p)))
                .orElseGet(() -> Map.of("hasPlan", false));
    }

    public List<Map<String, Object>> listPlans(UUID accountId) {
        return planRepo.findByAccountIdOrderByUpdatedAtDesc(accountId).stream()
                .map(this::toDto)
                .toList();
    }

    /** Sinh đề xuất thực đơn cá nhân hóa dựa trên DB thật (chưa ghi đè DB cho đến khi lưu). */
    public Map<String, Object> generateDraftPlan(UUID accountId, PlanGenerationRequest req) {
        String scope = (req != null && "day".equalsIgnoreCase(req.scope())) ? "day" : "week";
        int days = req != null && req.daysCount() != null
                ? Math.max(1, Math.min(7, req.daysCount()))
                : ("day".equals(scope) ? 1 : 7);
        int mealsPerDay = req != null && req.mealsPerDay() != null
                ? Math.max(1, Math.min(4, req.mealsPerDay()))
                : 3;
        int members = req != null && req.members() != null
                ? Math.max(1, Math.min(12, req.members()))
                : 2;
        int budget = req != null && req.budget() != null && req.budget() > 0
                ? req.budget()
                : (days * 110_000);
        boolean preferFridge = req == null || req.preferFridge() == null || req.preferFridge();
        boolean budgetSaver = req != null && Boolean.TRUE.equals(req.budgetSaver());
        boolean applyFamily = req == null || req.applyFamilyFilter() == null || req.applyFamilyFilter();
        boolean healthy = req != null && Boolean.TRUE.equals(req.healthyMode());
        Integer maxMinutes = (req != null && req.maxMinutes() != null && req.maxMinutes() > 0) ? req.maxMinutes() : null;

        LocalDate today = LocalDate.now();
        List<NguyenLieuTuLanh> fridgeItems = fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId).stream()
                .filter(f -> f.getExpiryDate() == null || !f.getExpiryDate().isBefore(today))
                .toList();

        DailyNutritionGoalDto goal = foodDiaryService.resolveDailyGoal(accountId);
        DietaryConstraints constraints = resolveConstraints(
                accountId,
                applyFamily,
                healthy,
                req != null ? req.dietFocus() : null
        );
        List<CongThuc> visible = filterSafeRecipes(accountId, constraints, maxMinutes, false);
        if (visible.isEmpty() && constraints.excludedTerms().isEmpty() && constraints.requiredAudiences().isEmpty()) {
            visible = filterSafeRecipes(accountId, constraints, null, true);
        }

        List<String> slots = SLOT_ORDER.subList(0, mealsPerDay);
        Map<UUID, Integer> usageCount = new HashMap<>();
        Map<UUID, Double> kcalCache = new HashMap<>();
        List<Map<String, Object>> draftSlots = new ArrayList<>();
        int totalCost = 0;

        for (int d = 0; d < days; d++) {
            String dayLabel = d < DAY_NAMES.size() ? DAY_NAMES.get(d) : ("Ngày " + (d + 1));
            for (String slot : slots) {
                CongThuc chosen = pickBestRecipe(
                        visible, slot, fridgeItems, usageCount, members,
                        (double) budget / days / mealsPerDay,
                        maxMinutes, preferFridge, budgetSaver, constraints.preferredDiets(), goal, accountId
                );
                if (chosen == null) continue;
                usageCount.put(chosen.getId(), usageCount.getOrDefault(chosen.getId(), 0) + 1);
                Map<String, Object> sm = buildSlotMap(
                        d, dayLabel, slot, chosen, members, fridgeItems, kcalCache, accountId
                );
                totalCost += intVal(sm.get("cost"), 0);
                draftSlots.add(sm);
            }
        }

        LocalDate weekStart = (req != null && req.weekStart() != null)
                ? req.weekStart().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
                : LocalDate.now().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        String title = (req != null && req.title() != null && !req.title().isBlank())
                ? req.title().trim()
                : ("day".equals(scope) ? "Thực đơn trong ngày" : "Thực đơn " + days + " ngày (" + members + " người)");

        Map<String, Object> planDto = new LinkedHashMap<>();
        planDto.put("title", title);
        planDto.put("scope", scope);
        planDto.put("daysCount", days);
        planDto.put("members", members);
        planDto.put("budget", budget);
        planDto.put("totalCost", totalCost);
        planDto.put("budgetSaver", budgetSaver);
        planDto.put("preferFridge", preferFridge);
        planDto.put("applyFamilyFilter", applyFamily);
        planDto.put("maxMinutes", maxMinutes);
        planDto.put("weekStartDate", weekStart.toString());
        planDto.put("dailyCalorieTarget", goal.dailyCalories());
        planDto.put("overBudget", budget > 0 && totalCost > budget);
        planDto.put("slots", draftSlots);
        planDto.put("safetyNote", draftSlots.isEmpty()
                ? "Không tìm thấy công thức phù hợp hoàn toàn với bộ lọc dị ứng, thời gian hoặc chế độ ăn hiện tại."
                : goal.guidanceNote());
        return planDto;
    }

    /** Đổi riêng 1 bữa theo đúng ngân sách, thời gian nấu, dị ứng và không trùng các món còn lại. */
    public Map<String, Object> generateSingleSlot(UUID accountId, SlotSwapRequest req) {
        String slot = normalizeSlot(req != null ? req.mealType() : "trua");
        int dayOrder = req != null && req.dayOrder() != null ? clampInt(req.dayOrder(), 0, 0, 6) : 0;
        int members = req != null && req.members() != null ? clampInt(req.members(), 2, 1, 12) : 2;
        int weeklyOrDailyBudget = req != null && req.budget() != null && req.budget() > 0 ? req.budget() : 500_000;
        boolean preferFridge = req == null || req.preferFridge() == null || req.preferFridge();
        boolean budgetSaver = req != null && Boolean.TRUE.equals(req.budgetSaver());
        boolean applyFamily = req == null || req.applyFamilyFilter() == null || req.applyFamilyFilter();
        boolean healthy = req != null && Boolean.TRUE.equals(req.healthyMode());
        Integer maxMinutes = (req != null && req.maxMinutes() != null && req.maxMinutes() > 0) ? req.maxMinutes() : null;

        LocalDate today = LocalDate.now();
        List<NguyenLieuTuLanh> fridgeItems = fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId).stream()
                .filter(f -> f.getExpiryDate() == null || !f.getExpiryDate().isBefore(today))
                .toList();
        DailyNutritionGoalDto goal = foodDiaryService.resolveDailyGoal(accountId);
        DietaryConstraints constraints = resolveConstraints(accountId, applyFamily, healthy, req != null ? req.dietFocus() : null);

        Set<UUID> excludedRecipeIds = new HashSet<>();
        if (req != null && req.currentRecipeId() != null && !req.currentRecipeId().isBlank()) {
            try { excludedRecipeIds.add(UUID.fromString(req.currentRecipeId().trim())); } catch (IllegalArgumentException ignored) { }
        }
        if (req != null && req.excludeRecipeIds() != null) {
            for (String raw : req.excludeRecipeIds()) {
                if (raw == null || raw.isBlank()) continue;
                try { excludedRecipeIds.add(UUID.fromString(raw.trim())); } catch (IllegalArgumentException ignored) { }
            }
        }

        List<CongThuc> strictPool = filterSafeRecipes(accountId, constraints, maxMinutes, false).stream()
                .filter(r -> !excludedRecipeIds.contains(r.getId()))
                .filter(r -> maxMinutes == null || r.getMinutes() <= maxMinutes)
                .toList();
        if (strictPool.isEmpty() && req != null && req.currentRecipeId() != null && !req.currentRecipeId().isBlank()) {
            try {
                UUID curId = UUID.fromString(req.currentRecipeId().trim());
                strictPool = filterSafeRecipes(accountId, constraints, maxMinutes, false).stream()
                        .filter(r -> !r.getId().equals(curId))
                        .filter(r -> maxMinutes == null || r.getMinutes() <= maxMinutes)
                        .toList();
            } catch (IllegalArgumentException ignored) { }
        }
        if (strictPool.isEmpty()) {
            return Map.of(
                    "found", false,
                    "message", "Không tìm thấy món thay thế phù hợp với bộ lọc dị ứng, thời gian và ngân sách hiện tại."
            );
        }

        double targetMealBudget = weeklyOrDailyBudget / 7.0 / 3.0;
        CongThuc chosen = pickBestRecipe(
                strictPool, slot, fridgeItems, Map.of(), members,
                targetMealBudget, maxMinutes, preferFridge, budgetSaver, constraints.preferredDiets(), goal, accountId
        );
        if (chosen == null) {
            return Map.of(
                    "found", false,
                    "message", "Không tìm thấy món thay thế phù hợp với tiêu chí hiện tại."
            );
        }
        String dayLabel = dayOrder < DAY_NAMES.size() ? DAY_NAMES.get(dayOrder) : ("Ngày " + (dayOrder + 1));
        Map<String, Object> slotMap = buildSlotMap(dayOrder, dayLabel, slot, chosen, members, fridgeItems, new HashMap<>(), accountId);
        return Map.of("found", true, "slot", slotMap);
    }

    private DietaryConstraints resolveConstraints(
            UUID accountId, boolean applyFamily, boolean healthy, String dietFocus
    ) {
        Set<String> excluded = new LinkedHashSet<>();
        Set<String> requiredAudiences = new LinkedHashSet<>();
        Set<String> preferredDiets = new LinkedHashSet<>();
        if (healthy) {
            preferredDiets.add(DietaryTagClassifier.DIET_LOW_OIL);
        }
        if (dietFocus != null && !dietFocus.isBlank()) {
            for (String d : DietaryTagClassifier.splitCsv(dietFocus)) {
                String nd = DietaryTagClassifier.normalizeDiet(d);
                if (!nd.isEmpty()) preferredDiets.add(nd);
            }
        }
        if (applyFamily) {
            prefRepo.findById(accountId).ifPresent(pref -> {
                excluded.addAll(DietaryTagClassifier.splitCsv(pref.getAllergies()));
                excluded.addAll(DietaryTagClassifier.splitCsv(pref.getDislikes()));
                for (String d : DietaryTagClassifier.splitCsv(pref.getDiets())) {
                    String nd = DietaryTagClassifier.normalizeDiet(d);
                    if (!nd.isEmpty()) preferredDiets.add(nd);
                }
            });
            for (ThanhVienGiaDinh tv : memberRepo.findByAccountIdOrderByCreatedAtAsc(accountId)) {
                excluded.addAll(DietaryTagClassifier.splitCsv(tv.getAllergies()));
                excluded.addAll(DietaryTagClassifier.splitCsv(tv.getDislikes()));
                String gt = DietaryTagClassifier.normalizeAudience(tv.getGroupType());
                if (!gt.isEmpty() && !DietaryTagClassifier.AUDIENCE_ADULT.equals(gt)) {
                    requiredAudiences.add(gt);
                }
            }
            HoSoSucKhoe health = healthRepo.findById(accountId).orElse(null);
            if (health != null) {
                excluded.addAll(DietaryTagClassifier.splitCsv(health.getAllergies()));
                excluded.addAll(DietaryTagClassifier.splitCsv(health.getDislikes()));
                if (health.isPregnantOrMedicalCondition()) {
                    requiredAudiences.add(DietaryTagClassifier.AUDIENCE_PREGNANT);
                }
            }
        }
        return new DietaryConstraints(excluded, requiredAudiences, preferredDiets);
    }

    private List<CongThuc> filterSafeRecipes(
            UUID accountId, DietaryConstraints constraints, Integer maxMinutes, boolean ignoreTime
    ) {
        return recipeRepo.findAll().stream()
                .filter(r -> !"private".equalsIgnoreCase(r.getPrivacy())
                        || (r.getAuthor() != null && r.getAuthor().getId().equals(accountId)))
                .filter(r -> constraints.excludedTerms().isEmpty()
                        || DietaryTagClassifier.findConflictingTerms(r, constraints.excludedTerms()).isEmpty())
                .filter(r -> constraints.requiredAudiences().isEmpty()
                        || DietaryTagClassifier.computeSuitableAudiences(r).containsAll(constraints.requiredAudiences()))
                .filter(r -> ignoreTime || maxMinutes == null || r.getMinutes() <= maxMinutes * 2)
                .toList();
    }

    private Map<String, Object> buildSlotMap(
            int dayOrder,
            String dayLabel,
            String slot,
            CongThuc chosen,
            int members,
            List<NguyenLieuTuLanh> fridgeItems,
            Map<UUID, Double> kcalCache,
            UUID accountId
    ) {
        double kcalPerServ = kcalCache.computeIfAbsent(chosen.getId(), id -> {
            RecipeNutritionSummary summary = recipeNutritionService.calculateForRecipe(chosen, chosen.getServings());
            return summary.matchedIngredientCount() > 0 ? summary.perServing().calories() : 380.0;
        });
        int scaledCost = estimateCost(chosen, members, accountId);
        double scale = (double) members / Math.max(1, chosen.getServings());
        List<Map<String, Object>> ings = chosen.getIngredients().stream().map(i -> {
            Map<String, Object> im = new LinkedHashMap<>();
            im.put("name", i.getName());
            im.put("amount", Math.round(i.getAmount().doubleValue() * scale * 10.0) / 10.0);
            im.put("unit", i.getUnit());
            return im;
        }).toList();
        List<String> fridgeMatches = chosen.getIngredients().stream()
                .map(NguyenLieuCongThuc::getName)
                .filter(n -> fridgeItems.stream().anyMatch(f -> FridgeController.matchesIngredientName(f.getName(), n)))
                .distinct()
                .toList();

        Map<String, Object> sm = new LinkedHashMap<>();
        sm.put("dayOrder", dayOrder);
        sm.put("dayLabel", dayLabel);
        sm.put("mealType", slot);
        sm.put("mealLabel", mealLabel(slot));
        sm.put("recipeId", chosen.getId().toString());
        sm.put("dishName", chosen.getName());
        String safeImg = sanitizeRecipeImageUrl(chosen);
        sm.put("imageUrl", safeImg);
        sm.put("thumbnailUrl", safeImg != null
                ? (chosen.getThumbnailUrl() != null ? chosen.getThumbnailUrl() : safeImg) : null);
        sm.put("imageType", chosen.getImageType());
        sm.put("verificationStatus", chosen.getVerificationStatus());
        sm.put("isAiGeneratedImage", "AI_GENERATED".equalsIgnoreCase(chosen.getImageType()));
        sm.put("servings", members);
        sm.put("minutes", chosen.getMinutes());
        sm.put("difficulty", chosen.getDifficulty());
        sm.put("cost", scaledCost);
        sm.put("estimatedCalories", Math.round(kcalPerServ));
        sm.put("aiGenerated", false);
        sm.put("fridgeMatches", fridgeMatches);
        sm.put("ingredients", ings);
        sm.put("steps", chosen.getSteps().stream().map(BuocNau::getContent).toList());
        return sm;
    }

    /** Lưu thực đơn vào DB (idempotent theo idempotencyKey để nhấn Lưu nhiều lần không trùng). */
    @Transactional
    public Map<String, Object> savePlan(UUID accountId, Map<String, Object> payload) {
        if (payload == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu dữ liệu thực đơn cần lưu.");
        }
        String idemKey = payload.get("idempotencyKey") != null ? payload.get("idempotencyKey").toString().trim() : null;
        if (idemKey != null && idemKey.isEmpty()) idemKey = null;
        if (idemKey != null && idemKey.length() > 100) idemKey = idemKey.substring(0, 100);

        if (idemKey != null) {
            Optional<KeHoachBuaAn> dup = planRepo.findByAccountIdAndIdempotencyKey(accountId, idemKey);
            if (dup.isPresent()) {
                return Map.of("plan", toDto(dup.get()), "duplicateSkipped", true, "message", "Thực đơn này đã được lưu trước đó.");
            }
        }

        // Hủy cờ dang_su_dung ở thực đơn cũ của tài khoản
        List<KeHoachBuaAn> oldPlans = planRepo.findByAccountIdOrderByUpdatedAtDesc(accountId);
        for (KeHoachBuaAn old : oldPlans) {
            if (old.isActive()) {
                old.setActive(false);
                planRepo.save(old);
            }
        }

        KeHoachBuaAn plan = new KeHoachBuaAn();
        plan.setAccountId(accountId);
        if (familyGroupService != null) {
            plan.setFamilyGroupId(familyGroupService.resolveActiveGroupId(accountId).orElse(null));
        }
        plan.setTitle(clip(strOrDefault(payload.get("title"), "Thực đơn SmartCook"), 200));
        plan.setScope("day".equalsIgnoreCase(strOrDefault(payload.get("scope"), "week")) ? "day" : "week");
        plan.setDaysCount(clampInt(payload.get("daysCount"), 7, 1, 14));
        plan.setMembers(clampInt(payload.get("members"), 2, 1, 12));
        plan.setBudget(Math.max(0, intVal(payload.get("budget"), 0)));
        plan.setBudgetSaver(Boolean.TRUE.equals(payload.get("budgetSaver")));
        plan.setPreferFridge(payload.get("preferFridge") == null || Boolean.TRUE.equals(payload.get("preferFridge")));
        plan.setApplyFamilyFilter(payload.get("applyFamilyFilter") == null || Boolean.TRUE.equals(payload.get("applyFamilyFilter")));
        if (payload.get("maxMinutes") instanceof Number n && n.intValue() > 0) {
            plan.setMaxMinutes(n.intValue());
        }
        if (payload.get("dailyCalorieTarget") instanceof Number n && n.intValue() > 0) {
            plan.setDailyCalorieTarget(n.intValue());
        }
        plan.setSource(clip(strOrDefault(payload.get("source"), "planner"), 30));
        plan.setIdempotencyKey(idemKey);
        Object rawWeek = payload.get("weekStartDate") != null ? payload.get("weekStartDate") : payload.get("weekStart");
        if (rawWeek != null && !rawWeek.toString().isBlank()) {
            try {
                LocalDate parsed = LocalDate.parse(rawWeek.toString().trim());
                plan.setWeekStartDate(parsed.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)));
            } catch (Exception ignored) { }
        }
        if (plan.getWeekStartDate() == null && "week".equals(plan.getScope())) {
            plan.setWeekStartDate(LocalDate.now().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)));
        }
        plan.setActive(true);

        List<ChiTietKeHoachBuaAn> items = new ArrayList<>();
        Object rawSlots = payload.get("slots");
        if (rawSlots instanceof List<?> list) {
            for (Object o : list) {
                if (!(o instanceof Map<?, ?> row)) continue;
                String dishName = row.get("dishName") != null ? row.get("dishName").toString().trim() : "";
                if (dishName.isEmpty()) continue;

                ChiTietKeHoachBuaAn detail = new ChiTietKeHoachBuaAn();
                detail.setDayOrder(clampInt(row.get("dayOrder"), 0, 0, 13));
                detail.setDayLabel(clip(strOrDefault(row.get("dayLabel"),
                        detail.getDayOrder() < DAY_NAMES.size() ? DAY_NAMES.get(detail.getDayOrder()) : "Ngày " + (detail.getDayOrder() + 1)), 40));
                detail.setMealType(normalizeSlot(strOrDefault(row.get("mealType"), "trua")));
                if (row.get("recipeId") != null && !row.get("recipeId").toString().isBlank()) {
                    try {
                        detail.setRecipeId(UUID.fromString(row.get("recipeId").toString().trim()));
                    } catch (IllegalArgumentException ignored) { }
                }
                detail.setDishName(clip(dishName, 200));
                detail.setImageUrl(row.get("imageUrl") != null ? clip(row.get("imageUrl").toString(), 500) : null);
                detail.setServings(clampInt(row.get("servings"), plan.getMembers(), 1, 20));
                detail.setMinutes(clampInt(row.get("minutes"), 20, 1, 360));
                detail.setCost(Math.max(0, intVal(row.get("cost"), 0)));
                if (row.get("estimatedCalories") instanceof Number calN) {
                    detail.setEstimatedCalories(BigDecimal.valueOf(calN.doubleValue()).setScale(2, RoundingMode.HALF_UP));
                }
                detail.setAiGenerated(Boolean.TRUE.equals(row.get("aiGenerated")));
                try {
                    if (row.get("ingredients") != null) {
                        detail.setIngredientsJson(objectMapper.writeValueAsString(row.get("ingredients")));
                    }
                    if (row.get("steps") != null) {
                        detail.setStepsJson(objectMapper.writeValueAsString(row.get("steps")));
                    }
                } catch (Exception ignored) { }
                items.add(detail);
            }
        }
        if (items.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thực đơn cần có ít nhất 1 bữa ăn để lưu.");
        }
        plan.setItems(items);
        KeHoachBuaAn saved = planRepo.save(plan);
        publishPlanSync(accountId, saved, "save", "Đã cập nhật thực đơn \"" + saved.getTitle() + "\"");
        return Map.of(
                "plan", toDto(saved),
                "duplicateSkipped", false,
                "message", "Đã lưu thực đơn \"" + saved.getTitle() + "\" vào tài khoản của bạn."
        );
    }

    @Transactional
    public Map<String, Object> updateSlot(UUID accountId, UUID planId, UUID slotId, Map<String, Object> body) {
        KeHoachBuaAn plan = findOwnedPlan(accountId, planId);
        ChiTietKeHoachBuaAn target = plan.getItems().stream()
                .filter(s -> s.getId().equals(slotId))
                .findFirst()
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bữa ăn cần sửa."));

        if (body.get("recipeId") != null && !body.get("recipeId").toString().isBlank()) {
            UUID newRid = UUID.fromString(body.get("recipeId").toString().trim());
            CongThuc r = recipeRepo.findById(newRid)
                    .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức mới."));
            target.setRecipeId(r.getId());
            target.setDishName(r.getName());
            target.setImageUrl(sanitizeRecipeImageUrl(r));
            target.setMinutes(r.getMinutes());
            int serv = body.get("servings") instanceof Number n ? clampInt(n, plan.getMembers(), 1, 20) : target.getServings();
            target.setServings(serv);
            target.setCost(estimateCost(r, serv));
            RecipeNutritionSummary summary = recipeNutritionService.calculateForRecipe(r, r.getServings());
            if (summary.matchedIngredientCount() > 0) {
                target.setEstimatedCalories(BigDecimal.valueOf(summary.perServing().calories()).setScale(2, RoundingMode.HALF_UP));
            }
            double scale = (double) serv / Math.max(1, r.getServings());
            try {
                target.setIngredientsJson(objectMapper.writeValueAsString(r.getIngredients().stream()
                        .map(i -> Map.of(
                                "name", i.getName(),
                                "amount", Math.round(i.getAmount().doubleValue() * scale * 10.0) / 10.0,
                                "unit", i.getUnit()))
                        .toList()));
                target.setStepsJson(objectMapper.writeValueAsString(r.getSteps().stream().map(BuocNau::getContent).toList()));
            } catch (Exception ignored) { }
        } else {
            if (body.get("dishName") instanceof String dn && !dn.trim().isEmpty()) {
                target.setDishName(clip(dn.trim(), 200));
            }
            if (body.get("servings") instanceof Number n) {
                target.setServings(clampInt(n, target.getServings(), 1, 20));
            }
        }
        planRepo.save(plan);
        publishPlanSync(accountId, plan, "swap", "Đã đổi món " + target.getDishName());
        return Map.of("plan", toDto(plan), "message", "Đã cập nhật bữa ăn.");
    }

    @Transactional
    public Map<String, Object> addSlot(UUID accountId, UUID planId, Map<String, Object> body) {
        KeHoachBuaAn plan = findOwnedPlan(accountId, planId);
        int dayOrder = clampInt(body != null ? body.get("dayOrder") : null, 0, 0, 6);
        String slot = normalizeSlot(body != null && body.get("mealType") != null ? body.get("mealType").toString() : "phu");
        ChiTietKeHoachBuaAn detail = new ChiTietKeHoachBuaAn();
        detail.setMealPlan(plan);
        detail.setDayOrder(dayOrder);
        detail.setDayLabel(dayOrder < DAY_NAMES.size() ? DAY_NAMES.get(dayOrder) : ("Ngày " + (dayOrder + 1)));
        detail.setMealType(slot);

        int serv = body != null && body.get("servings") instanceof Number n
                ? clampInt(n, plan.getMembers(), 1, 20)
                : plan.getMembers();
        detail.setServings(serv);

        if (body != null && body.get("recipeId") != null && !body.get("recipeId").toString().isBlank()) {
            UUID rid = UUID.fromString(body.get("recipeId").toString().trim());
            CongThuc r = recipeRepo.findById(rid)
                    .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức cần thêm."));
            detail.setRecipeId(r.getId());
            detail.setDishName(clip(r.getName(), 200));
            detail.setImageUrl(sanitizeRecipeImageUrl(r));
            detail.setMinutes(r.getMinutes());
            detail.setCost(estimateCost(r, serv));
            detail.setAiGenerated(false);
            RecipeNutritionSummary summary = recipeNutritionService.calculateForRecipe(r, r.getServings());
            if (summary.matchedIngredientCount() > 0) {
                detail.setEstimatedCalories(BigDecimal.valueOf(summary.perServing().calories()).setScale(2, RoundingMode.HALF_UP));
            }
            double scale = (double) serv / Math.max(1, r.getServings());
            try {
                detail.setIngredientsJson(objectMapper.writeValueAsString(r.getIngredients().stream()
                        .map(i -> Map.of(
                                "name", i.getName(),
                                "amount", Math.round(i.getAmount().doubleValue() * scale * 10.0) / 10.0,
                                "unit", i.getUnit()))
                        .toList()));
                detail.setStepsJson(objectMapper.writeValueAsString(r.getSteps().stream().map(BuocNau::getContent).toList()));
            } catch (Exception ignored) { }
        } else {
            if (body == null) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng chọn hoặc nhập tên món ăn.");
            }
            String dishName = body.get("dishName") != null ? body.get("dishName").toString().trim() : "";
            if (dishName.isEmpty()) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng chọn hoặc nhập tên món ăn.");
            }
            detail.setDishName(clip(dishName, 200));
            detail.setMinutes(clampInt(body.get("minutes"), 20, 1, 360));
            detail.setCost(Math.max(0, intVal(body.get("cost"), 0)));
            detail.setAiGenerated(Boolean.TRUE.equals(body.get("aiGenerated")));
        }

        plan.getItems().add(detail);
        KeHoachBuaAn saved = planRepo.save(plan);
        publishPlanSync(accountId, saved, "add_slot", "Đã thêm món " + detail.getDishName());
        return Map.of("plan", toDto(saved), "message", "Đã thêm món \"" + detail.getDishName() + "\" vào kế hoạch.");
    }

    @Transactional
    public Map<String, Object> deleteSlot(UUID accountId, UUID planId, UUID slotId) {
        KeHoachBuaAn plan = findOwnedPlan(accountId, planId);
        boolean removed = plan.getItems().removeIf(s -> s.getId().equals(slotId));
        if (!removed) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bữa ăn cần xóa.");
        }
        planRepo.save(plan);
        publishPlanSync(accountId, plan, "delete_slot", "Đã xóa 1 món khỏi thực đơn");
        return Map.of("plan", toDto(plan), "message", "Đã xóa món khỏi thực đơn.");
    }

    @Transactional
    public Map<String, Object> syncToShopping(UUID accountId, UUID planId, boolean deductFridge) {
        KeHoachBuaAn plan = findOwnedPlan(accountId, planId);
        List<ShoppingController.SmartIngredientInput> inputs = new ArrayList<>();
        for (ChiTietKeHoachBuaAn slot : plan.getItems()) {
            List<Map<String, Object>> ings = parseListOfMaps(slot.getIngredientsJson());
            if (ings.isEmpty() && slot.getRecipeId() != null) {
                Optional<CongThuc> rOpt = recipeRepo.findById(slot.getRecipeId());
                if (rOpt.isPresent()) {
                    CongThuc r = rOpt.get();
                    double scale = (double) Math.max(1, slot.getServings()) / Math.max(1, r.getServings());
                    for (NguyenLieuCongThuc i : r.getIngredients()) {
                        inputs.add(new ShoppingController.SmartIngredientInput(
                                i.getName(),
                                i.getAmount().doubleValue() * scale,
                                i.getUnit(),
                                0,
                                plan.getTitle()
                        ));
                    }
                    continue;
                }
            }
            for (Map<String, Object> im : ings) {
                String name = im.get("name") != null ? im.get("name").toString().trim() : "";
                if (name.isEmpty()) continue;
                double amt = im.get("amount") instanceof Number n ? n.doubleValue() : 1.0;
                String unit = im.get("unit") != null ? im.get("unit").toString().trim() : "phần";
                inputs.add(new ShoppingController.SmartIngredientInput(name, amt, unit, 0, plan.getTitle()));
            }
        }
        return shoppingController.applySmartSync(accountId, inputs, "meal_plan", true, deductFridge);
    }

    public Map<String, Object> toDto(KeHoachBuaAn plan) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", plan.getId().toString());
        m.put("title", plan.getTitle());
        m.put("scope", plan.getScope());
        m.put("daysCount", plan.getDaysCount());
        m.put("members", plan.getMembers());
        m.put("budget", plan.getBudget());
        m.put("budgetSaver", plan.isBudgetSaver());
        m.put("preferFridge", plan.isPreferFridge());
        m.put("applyFamilyFilter", plan.isApplyFamilyFilter());
        m.put("maxMinutes", plan.getMaxMinutes());
        m.put("dailyCalorieTarget", plan.getDailyCalorieTarget());
        m.put("source", plan.getSource());
        m.put("active", plan.isActive());
        m.put("weekStartDate", plan.getWeekStartDate() != null ? plan.getWeekStartDate().toString() : null);

        int totalCost = plan.getItems().stream().mapToInt(ChiTietKeHoachBuaAn::getCost).sum();
        m.put("totalCost", totalCost);
        m.put("overBudget", plan.getBudget() > 0 && totalCost > plan.getBudget());

        Map<UUID, CongThuc> liveRecipesById = new HashMap<>();
        List<UUID> linkedIds = plan.getItems().stream()
                .map(ChiTietKeHoachBuaAn::getRecipeId)
                .filter(Objects::nonNull)
                .distinct()
                .toList();
        if (!linkedIds.isEmpty()) {
            for (CongThuc r : recipeRepo.findAllById(linkedIds)) {
                liveRecipesById.put(r.getId(), r);
            }
        }

        List<Map<String, Object>> slotDtos = new ArrayList<>();
        for (ChiTietKeHoachBuaAn s : plan.getItems()) {
            CongThuc linked = s.getRecipeId() != null ? liveRecipesById.get(s.getRecipeId()) : null;
            String liveImg = linked != null ? sanitizeRecipeImageUrl(linked) : sanitizeRawImageUrl(s.getImageUrl());
            String liveThumb = linked != null && liveImg != null
                    ? (linked.getThumbnailUrl() != null ? linked.getThumbnailUrl() : liveImg)
                    : liveImg;

            Map<String, Object> sm = new LinkedHashMap<>();
            sm.put("id", s.getId().toString());
            sm.put("dayOrder", s.getDayOrder());
            sm.put("dayLabel", s.getDayLabel());
            sm.put("mealType", s.getMealType());
            sm.put("mealLabel", mealLabel(s.getMealType()));
            sm.put("recipeId", s.getRecipeId() != null ? s.getRecipeId().toString() : null);
            sm.put("dishName", s.getDishName());
            sm.put("imageUrl", liveImg);
            sm.put("thumbnailUrl", liveThumb);
            sm.put("imageType", linked != null ? linked.getImageType() : null);
            sm.put("verificationStatus", linked != null ? linked.getVerificationStatus() : null);
            sm.put("isAiGeneratedImage", linked != null && "AI_GENERATED".equalsIgnoreCase(linked.getImageType()));
            sm.put("servings", s.getServings());
            sm.put("minutes", s.getMinutes());
            sm.put("difficulty", linked != null ? linked.getDifficulty() : "Vừa");
            sm.put("cost", s.getCost());
            sm.put("estimatedCalories", s.getEstimatedCalories() != null ? s.getEstimatedCalories().doubleValue() : null);
            sm.put("aiGenerated", s.isAiGenerated());
            sm.put("ingredients", parseListOfMaps(s.getIngredientsJson()));
            sm.put("steps", parseStringList(s.getStepsJson()));
            slotDtos.add(sm);
        }
        m.put("slots", slotDtos);
        m.put("updatedAt", plan.getUpdatedAt() != null ? plan.getUpdatedAt().toString() : null);
        return m;
    }

    private CongThuc pickBestRecipe(
            List<CongThuc> pool,
            String slot,
            List<NguyenLieuTuLanh> fridge,
            Map<UUID, Integer> usageCount,
            int members,
            double targetMealBudget,
            Integer maxMinutes,
            boolean preferFridge,
            boolean budgetSaver,
            Set<String> preferredDiets,
            DailyNutritionGoalDto goal,
            UUID accountId
    ) {
        CongThuc best = null;
        double bestScore = Double.NEGATIVE_INFINITY;
        for (CongThuc r : pool) {
            if (r.getIngredients().isEmpty() || r.getSteps().isEmpty()) continue;
            double score = 50.0;
            String cat = r.getCategory() != null ? r.getCategory().toLowerCase(Locale.ROOT) : "";
            if ("sang".equals(slot) && cat.contains("sáng")) score += 32;
            else if ("trua".equals(slot) && (cat.contains("trưa") || cat.contains("chay"))) score += 26;
            else if ("toi".equals(slot) && (cat.contains("tối") || cat.contains("chay"))) score += 26;
            else if ("phu".equals(slot) && (r.getMinutes() <= 15 || cat.contains("chay"))) score += 20;

            int used = usageCount.getOrDefault(r.getId(), 0);
            score -= used * 45.0;

            if (maxMinutes != null && r.getMinutes() > maxMinutes) score -= 28.0;

        int estCost = estimateCost(r, members, accountId);
            // Không thưởng nhầm món chưa có giá (cost == 0) là "rẻ nhất"
            if (r.getCost() > 0) {
                if (budgetSaver) {
                    score += Math.max(-25.0, (55_000.0 - estCost) / 2500.0);
                } else if (estCost > targetMealBudget * 1.4) {
                    score -= Math.min(30.0, (estCost - targetMealBudget) / 4000.0);
                }
            } else if (budgetSaver) {
                score -= 10.0;
            }

            if (preferFridge && !fridge.isEmpty()) {
                long matchCount = r.getIngredients().stream()
                        .filter(ing -> fridge.stream().anyMatch(f -> FridgeController.matchesIngredientName(f.getName(), ing.getName())))
                        .count();
                score += matchCount * 16.0;
            }

            if (!preferredDiets.isEmpty()) {
                List<String> tags = DietaryTagClassifier.computeDietaryTags(r);
                for (String d : preferredDiets) {
                    if (tags.contains(d)) score += 15.0;
                }
            }
            if (goal.adultEstimateApplicable() && goal.dailyCalories() < 1850 && r.getMinutes() <= 25) {
                score += 6.0;
            }

            if (score > bestScore) {
                bestScore = score;
                best = r;
            }
        }
        return best;
    }

    private int estimateCost(CongThuc r, int members) {
        return estimateCost(r, members, null);
    }

    private int estimateCost(CongThuc r, int members, UUID accountId) {
        double ratio = (double) Math.max(1, members) / Math.max(1, r.getServings());
        if (accountId != null && learnedPriceService != null && r.getIngredients() != null && !r.getIngredients().isEmpty()) {
            int learnedSum = 0;
            int learnedMatched = 0;
            for (NguyenLieuCongThuc ing : r.getIngredients()) {
                double amt = ing.getAmount() != null ? ing.getAmount().doubleValue() * ratio : ratio;
                int p = learnedPriceService.estimatePriceForIngredient(accountId, ing.getName(), amt, ing.getUnit());
                if (p > 0) {
                    learnedSum += p;
                    learnedMatched++;
                }
            }
            if (learnedMatched >= Math.max(2, r.getIngredients().size() / 2)) {
                return (int) Math.round(learnedSum / 1000.0) * 1000;
            }
        }
        if (r.getCost() <= 0) return 0;
        return (int) Math.round(r.getCost() * ratio / 1000.0) * 1000;
    }

    private KeHoachBuaAn findOwnedPlan(UUID accountId, UUID planId) {
        return planRepo.findById(planId)
                .filter(p -> p.getAccountId().equals(accountId))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy thực đơn."));
    }

    private List<Map<String, Object>> parseListOfMaps(String json) {
        if (json == null || json.isBlank()) return List.of();
        try {
            return objectMapper.readValue(json, new TypeReference<>() { });
        } catch (Exception e) {
            return List.of();
        }
    }

    private List<String> parseStringList(String json) {
        if (json == null || json.isBlank()) return List.of();
        try {
            return objectMapper.readValue(json, new TypeReference<>() { });
        } catch (Exception e) {
            return List.of();
        }
    }

    private static String normalizeSlot(String raw) {
        String s = raw == null ? "trua" : raw.trim().toLowerCase(Locale.ROOT);
        if (SLOT_ORDER.contains(s)) return s;
        if (s.contains("sang") || s.contains("sáng")) return "sang";
        if (s.contains("toi") || s.contains("tối")) return "toi";
        if (s.contains("phu") || s.contains("phụ")) return "phu";
        return "trua";
    }

    public static String mealLabel(String slot) {
        return switch (slot) {
            case "sang" -> "Bữa sáng";
            case "trua" -> "Bữa trưa";
            case "toi" -> "Bữa tối";
            case "phu" -> "Bữa phụ";
            default -> "Bữa ăn";
        };
    }

    private static String strOrDefault(Object raw, String def) {
        if (raw == null) return def;
        String s = raw.toString().trim();
        return s.isEmpty() ? def : s;
    }

    private static String clip(String s, int max) {
        if (s == null) return "";
        return s.length() > max ? s.substring(0, max) : s;
    }

    private static int intVal(Object raw, int def) {
        return raw instanceof Number n ? n.intValue() : def;
    }

    private static int clampInt(Object raw, int def, int min, int max) {
        int val = raw instanceof Number n ? n.intValue() : def;
        return Math.max(min, Math.min(max, val));
    }

    private static String sanitizeRecipeImageUrl(CongThuc r) {
        if (r == null) return null;
        if ("BROKEN".equalsIgnoreCase(r.getVerificationStatus())
                || "REJECTED".equalsIgnoreCase(r.getVerificationStatus())
                || "EXPIRED".equalsIgnoreCase(r.getVerificationStatus())) {
            return null;
        }
        return sanitizeRawImageUrl(r.getImageUrl());
    }

    private static String sanitizeRawImageUrl(String raw) {
        if (raw == null || raw.isBlank()) return null;
        String trimmed = raw.trim();
        if (trimmed.endsWith("food_hero.png") || trimmed.endsWith("home_hero.png")) {
            return null;
        }
        return trimmed;
    }
}
