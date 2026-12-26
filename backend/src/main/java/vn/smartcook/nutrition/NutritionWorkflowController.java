package vn.smartcook.nutrition;

import jakarta.servlet.http.HttpServletRequest;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.learning.LearningAndProgressionService;
import vn.smartcook.nutrition.NutritionWorkflowDtos.*;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;

@RestController
@RequestMapping("/api/nutrition")
public class NutritionWorkflowController {
    private final NutritionFoodService foodService;
    private final RecipeNutritionService recipeNutritionService;
    private final FoodDiaryService foodDiaryService;
    private final FridgeController fridgeController;
    private final CongThucRepository recipeRepo;
    private LearningAndProgressionService learningService;

    @Autowired(required = false)
    public void setLearningService(LearningAndProgressionService learningService) {
        this.learningService = learningService;
    }

    public NutritionWorkflowController(
            NutritionFoodService foodService,
            RecipeNutritionService recipeNutritionService,
            FoodDiaryService foodDiaryService,
            FridgeController fridgeController,
            CongThucRepository recipeRepo
    ) {
        this.foodService = foodService;
        this.recipeNutritionService = recipeNutritionService;
        this.foodDiaryService = foodDiaryService;
        this.fridgeController = fridgeController;
        this.recipeRepo = recipeRepo;
    }

    @GetMapping("/foods/search")
    public Map<String, Object> searchFoods(
            @RequestParam(defaultValue = "") String q,
            @RequestParam(required = false) String state,
            @RequestParam(defaultValue = "20") int limit
    ) {
        List<NutritionFoodDto> foods = foodService.searchFoods(q, state, limit);
        return Map.of("foods", foods, "count", foods.size());
    }

    @PostMapping("/foods/lookup")
    public Map<String, Object> lookupIngredients(@RequestBody(required = false) Map<String, List<IngredientLookupInput>> body) {
        List<IngredientLookupInput> inputs = body != null ? body.get("ingredients") : List.of();
        List<IngredientNutritionBreakdown> results = foodService.evaluateBatch(inputs);
        return Map.of("items", results);
    }

    @GetMapping("/recipes/{recipeId}")
    public RecipeNutritionSummary getRecipeNutrition(
            @PathVariable UUID recipeId,
            @RequestParam(required = false) Integer servings
    ) {
        return recipeNutritionService.calculateForRecipeId(recipeId, servings);
    }

    @PostMapping("/recipes/calculate")
    public RecipeNutritionSummary calculateCustomRecipeNutrition(
            @RequestBody CustomRecipeCalculationRequest req
    ) {
        return recipeNutritionService.calculateCustom(req);
    }

    /**
     * Hoàn thành món ăn: tính tổng dinh dưỡng & dinh dưỡng theo khẩu phần thực tế đã ăn,
     * tùy chọn trừ nguyên liệu trong tủ lạnh và lưu Nhật ký dinh dưỡng — bảo vệ chống trùng lặp
     * theo cookingSessionId.
     */
    @PostMapping("/cooking/complete")
    @Transactional
    public Map<String, Object> completeCooking(
            @RequestBody CompleteCookingRequest req,
            HttpServletRequest request
    ) {
        UUID accountId = accountId(request);
        if (req == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu thông tin hoàn thành món ăn.");
        }

        String sessionId = (req.cookingSessionId() != null && !req.cookingSessionId().isBlank())
                ? req.cookingSessionId().trim()
                : UUID.randomUUID().toString();

        CongThuc recipe = req.recipeId() != null ? recipeRepo.findById(req.recipeId()).orElse(null) : null;
        int cookedServings = (req.cookedServings() != null && req.cookedServings() > 0)
                ? req.cookedServings()
                : (recipe != null ? Math.max(1, recipe.getServings()) : 1);
        double eatenServings = (req.eatenServings() != null && req.eatenServings() > 0)
                ? req.eatenServings()
                : 1.0;

        RecipeNutritionSummary fullNutrition;
        if (req.customIngredients() != null && !req.customIngredients().isEmpty()) {
            fullNutrition = recipeNutritionService.calculateCustom(new CustomRecipeCalculationRequest(
                    req.recipeId(),
                    req.recipeName() != null ? req.recipeName() : (recipe != null ? recipe.getName() : "Món ăn"),
                    cookedServings,
                    req.customIngredients()
            ));
        } else if (recipe != null) {
            fullNutrition = recipeNutritionService.calculateForRecipe(recipe, cookedServings);
        } else {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Cần mã công thức hoặc danh sách nguyên liệu.");
        }

        MacroValues eatenNutrition = fullNutrition.perServing().scale(eatenServings);
        double eatenWeightGrams = NutritionWorkflowDtos.round1(
                (fullNutrition.totalWeightGrams() / Math.max(1, cookedServings)) * eatenServings);

        boolean doDeduct = Boolean.TRUE.equals(req.deductFridge());
        boolean doDiary = Boolean.TRUE.equals(req.saveToDiary());

        boolean fridgeDeducted = false;
        boolean alreadyDeducted = false;
        String fridgeMessage = null;
        Object latestFridgeItems = null;

        if (doDeduct) {
            List<FridgeController.UsedIngredient> customUsed = null;
            if (req.customIngredients() != null && !req.customIngredients().isEmpty()) {
                customUsed = req.customIngredients().stream()
                        .filter(i -> i != null && i.name() != null && !i.name().isBlank())
                        .map(i -> new FridgeController.UsedIngredient(
                                i.name(),
                                BigDecimal.valueOf(i.quantity() != null && i.quantity() > 0 ? i.quantity() : 1.0),
                                i.unit() != null ? i.unit() : "g"))
                        .toList();
            }
            FridgeController.ConsumeRequest consumeReq = new FridgeController.ConsumeRequest(
                    customUsed == null ? req.recipeId() : null,
                    cookedServings,
                    customUsed,
                    sessionId
            );
            Map<String, Object> consumeRes = fridgeController.consumeForAccount(accountId, consumeReq);
            alreadyDeducted = Boolean.TRUE.equals(consumeRes.get("alreadyDeducted"));
            fridgeDeducted = !alreadyDeducted;
            fridgeMessage = Objects.toString(consumeRes.get("message"), null);
            latestFridgeItems = consumeRes.get("items");
        }

        boolean diarySaved = false;
        boolean alreadySavedToDiary = false;
        FoodDiaryEntryDto diaryEntry = null;

        if (doDiary) {
            double eatenRatio = eatenServings / Math.max(1, cookedServings);
            List<IngredientNutritionBreakdown> eatenDetails = fullNutrition.ingredients().stream()
                    .map(ing -> new IngredientNutritionBreakdown(
                            ing.ingredientName(),
                            NutritionWorkflowDtos.round1(ing.amount() * eatenRatio),
                            ing.unit(),
                            NutritionWorkflowDtos.round1(ing.weightGrams() * eatenRatio),
                            ing.weightEstimatedFromUnit(),
                            ing.hasNutritionData(),
                            ing.foodId(),
                            ing.matchedFoodName(),
                            ing.foodGroup(),
                            ing.cookingState(),
                            ing.cookingStateLabel(),
                            ing.dataSource(),
                            ing.per100g(),
                            ing.total() != null ? ing.total().scale(eatenRatio) : MacroValues.ZERO,
                            ing.notice()
                    ))
                    .toList();

            FoodDiaryService.DiarySaveOutcome outcome = foodDiaryService.addEntry(
                    accountId,
                    new CreateDiaryEntryRequest(
                            req.mealDate() != null ? req.mealDate() : LocalDate.now(),
                            req.mealType(),
                            fullNutrition.recipeName(),
                            "recipe_cooking",
                            req.recipeId(),
                            sessionId,
                            recipe != null ? recipe.getImageUrl() : null,
                            eatenServings,
                            eatenWeightGrams,
                            eatenNutrition,
                            req.note(),
                            eatenDetails
                    )
            );
            alreadySavedToDiary = outcome.duplicateSkipped();
            diarySaved = !alreadySavedToDiary;
            diaryEntry = outcome.entry();
        }

        List<String> parts = new ArrayList<>();
        if (doDeduct) {
            parts.add(alreadyDeducted ? "Nguyên liệu tủ lạnh đã được trừ trước đó (không trừ trùng)." : fridgeMessage);
        }
        if (doDiary) {
            parts.add(alreadySavedToDiary
                    ? "Món ăn đã có trong Nhật ký dinh dưỡng cho phiên nấu này (không lưu trùng)."
                    : "Đã lưu " + Math.round(eatenNutrition.calories()) + " kcal (" + eatenServings + " khẩu phần) vào Nhật ký dinh dưỡng.");
        }
        if (parts.isEmpty()) {
            parts.add("Đã hoàn thành món \"" + fullNutrition.recipeName() + "\".");
        }

        if (doDiary && diarySaved && learningService != null) {
            learningService.recordRecipeCompleted(accountId);
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("cookingSessionId", sessionId);
        res.put("recipeNutrition", fullNutrition);
        res.put("eatenServings", eatenServings);
        res.put("eatenWeightGrams", eatenWeightGrams);
        res.put("eatenNutrition", eatenNutrition);
        res.put("fridgeDeducted", fridgeDeducted);
        res.put("alreadyDeducted", alreadyDeducted);
        res.put("diarySaved", diarySaved);
        res.put("alreadySavedToDiary", alreadySavedToDiary);
        res.put("diaryEntry", diaryEntry);
        if (latestFridgeItems != null) {
            res.put("fridgeItems", latestFridgeItems);
        }
        res.put("message", String.join(" ", parts.stream().filter(Objects::nonNull).toList()));
        return res;
    }

    @GetMapping("/diary")
    public Map<String, Object> getDailyDiary(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            HttpServletRequest request
    ) {
        return foodDiaryService.getDailyDiary(accountId(request), date);
    }

    @GetMapping("/diary/summary")
    public Map<String, Object> getWeeklySummary(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate endDate,
            HttpServletRequest request
    ) {
        return foodDiaryService.getWeeklySummary(accountId(request), endDate);
    }

    @PostMapping("/diary")
    public Map<String, Object> addDiaryEntry(
            @RequestBody CreateDiaryEntryRequest req,
            HttpServletRequest request
    ) {
        FoodDiaryService.DiarySaveOutcome outcome = foodDiaryService.addEntry(accountId(request), req);
        return Map.of(
                "entry", outcome.entry(),
                "duplicateSkipped", outcome.duplicateSkipped(),
                "message", outcome.duplicateSkipped()
                        ? "Bản ghi này đã tồn tại trong nhật ký dinh dưỡng."
                        : "Đã thêm vào nhật ký dinh dưỡng."
        );
    }

    @PatchMapping("/diary/{id}")
    public Map<String, Object> updateDiaryEntry(
            @PathVariable UUID id,
            @RequestBody UpdateDiaryEntryRequest req,
            HttpServletRequest request
    ) {
        FoodDiaryEntryDto updated = foodDiaryService.updateEntry(accountId(request), id, req);
        return Map.of("entry", updated, "message", "Đã cập nhật mục nhật ký dinh dưỡng.");
    }

    @DeleteMapping("/diary/{id}")
    public Map<String, Object> deleteDiaryEntry(@PathVariable UUID id, HttpServletRequest request) {
        foodDiaryService.deleteEntry(accountId(request), id);
        return Map.of("message", "Đã xóa mục khỏi nhật ký dinh dưỡng.");
    }

    @GetMapping("/goal")
    public Map<String, Object> getDailyGoal(HttpServletRequest request) {
        DailyNutritionGoalDto goal = foodDiaryService.resolveDailyGoal(accountId(request));
        return Map.of("goal", goal);
    }

    @PutMapping("/goal")
    public Map<String, Object> updateDailyGoal(
            @RequestBody(required = false) DailyGoalUpdateRequest req,
            HttpServletRequest request
    ) {
        DailyNutritionGoalDto goal = foodDiaryService.saveDailyGoal(accountId(request), req);
        return Map.of("goal", goal, "message", "Đã cập nhật mục tiêu dinh dưỡng hàng ngày.");
    }

    private UUID accountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Phiên đăng nhập không hợp lệ.");
    }
}
