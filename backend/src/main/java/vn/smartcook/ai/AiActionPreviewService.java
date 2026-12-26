package vn.smartcook.ai;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.Date;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.community.BaiVietCongDong;
import vn.smartcook.community.BaiVietRepository;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.learning.LearningAndProgressionService;
import vn.smartcook.mealplan.MealPlanService;
import vn.smartcook.nutrition.FoodDiaryService;
import vn.smartcook.nutrition.HealthProfileService;
import vn.smartcook.nutrition.HoSoSucKhoe;
import vn.smartcook.nutrition.HoSoSucKhoeRepository;
import vn.smartcook.nutrition.LichSuQuetDinhDuongRepository;
import vn.smartcook.nutrition.NutritionFoodService;
import vn.smartcook.nutrition.NutritionWorkflowDtos;
import vn.smartcook.nutrition.NutritionHealthDtos.HealthProfileRequest;
import vn.smartcook.nutrition.NutritionWorkflowDtos.*;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.RecipeImageService;
import vn.smartcook.shopping.ShoppingController;

/**
 * Cơ chế Action Preview bắt buộc cho mọi thao tác ghi/thay đổi dữ liệu của SmartCook AI.
 * Mọi hành động sinh ra ở trạng thái PENDING_CONFIRMATION và CHỈ ghi nghiệp vụ khi
 * chủ sở hữu tài khoản xác nhận hợp lệ (chống IDOR, chống lưu trùng, kiểm tra hạn).
 */
@Service
public class AiActionPreviewService {
    public static final String ACTION_ADD_FRIDGE_ITEMS = "ADD_FRIDGE_ITEMS";
    public static final String ACTION_SAVE_MEAL_PLAN = "SAVE_MEAL_PLAN";
    public static final String ACTION_ADD_TO_MEAL_PLAN = "ADD_TO_MEAL_PLAN";
    public static final String ACTION_ADD_SHOPPING_ITEMS = "ADD_SHOPPING_ITEMS";
    public static final String ACTION_SAVE_NUTRITION_LOG = "SAVE_NUTRITION_LOG";
    public static final String ACTION_SAVE_BMI_PROFILE = "SAVE_BMI_PROFILE";
    public static final String ACTION_CREATE_COMMUNITY_POST = "CREATE_COMMUNITY_POST";
    public static final String ACTION_SAVE_COOKING_TIP = "SAVE_COOKING_TIP";

    private static final Set<String> ALLOWED_TYPES = Set.of(
            ACTION_ADD_FRIDGE_ITEMS,
            ACTION_SAVE_MEAL_PLAN,
            ACTION_ADD_TO_MEAL_PLAN,
            ACTION_ADD_SHOPPING_ITEMS,
            ACTION_SAVE_NUTRITION_LOG,
            ACTION_SAVE_BMI_PROFILE,
            ACTION_CREATE_COMMUNITY_POST,
            ACTION_SAVE_COOKING_TIP
    );

    private final HanhDongAiChoXacNhanRepository actionRepo;
    private final ObjectMapper objectMapper;
    private final NguyenLieuRepository fridgeRepo;
    private final NutritionFoodService nutritionFoodService;
    private final MealPlanService mealPlanService;
    private final ShoppingController shoppingController;
    private final FoodDiaryService foodDiaryService;
    private final HealthProfileService healthProfileService;
    private final HoSoSucKhoeRepository healthProfileRepo;
    private final LichSuQuetDinhDuongRepository scanHistoryRepo;
    private final BaiVietRepository postRepo;
    private final TaiKhoanRepository accountRepo;
    private final CongThucRepository recipeRepo;
    private final LearningAndProgressionService learningService;
    private final JdbcTemplate jdbc;
    private RecipeImageService recipeImageService;

    @Autowired(required = false)
    public void setRecipeImageService(RecipeImageService recipeImageService) {
        this.recipeImageService = recipeImageService;
    }

    @Autowired
    public AiActionPreviewService(
            HanhDongAiChoXacNhanRepository actionRepo,
            ObjectMapper objectMapper,
            NguyenLieuRepository fridgeRepo,
            NutritionFoodService nutritionFoodService,
            MealPlanService mealPlanService,
            ShoppingController shoppingController,
            FoodDiaryService foodDiaryService,
            HealthProfileService healthProfileService,
            HoSoSucKhoeRepository healthProfileRepo,
            LichSuQuetDinhDuongRepository scanHistoryRepo,
            BaiVietRepository postRepo,
            TaiKhoanRepository accountRepo,
            CongThucRepository recipeRepo,
            LearningAndProgressionService learningService,
            JdbcTemplate jdbc
    ) {
        this.actionRepo = actionRepo;
        this.objectMapper = objectMapper.copy().findAndRegisterModules();
        this.fridgeRepo = fridgeRepo;
        this.nutritionFoodService = nutritionFoodService;
        this.mealPlanService = mealPlanService;
        this.shoppingController = shoppingController;
        this.foodDiaryService = foodDiaryService;
        this.healthProfileService = healthProfileService;
        this.healthProfileRepo = healthProfileRepo;
        this.scanHistoryRepo = scanHistoryRepo;
        this.postRepo = postRepo;
        this.accountRepo = accountRepo;
        this.recipeRepo = recipeRepo;
        this.learningService = learningService;
        this.jdbc = jdbc;
    }

    @Transactional
    public HanhDongAiChoXacNhan stageAction(
            UUID accountId,
            UUID sessionId,
            String actionType,
            String title,
            String summary,
            Map<String, Object> payload
    ) {
        if (!ALLOWED_TYPES.contains(actionType)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Loại hành động AI không được hỗ trợ.");
        }
        HanhDongAiChoXacNhan entity = new HanhDongAiChoXacNhan();
        entity.setAccountId(accountId);
        entity.setSessionId(sessionId);
        entity.setActionType(actionType);
        entity.setTitle(clip(title, 200));
        entity.setSummary(clip(summary, 500));
        try {
            entity.setPayloadJson(objectMapper.writeValueAsString(payload != null ? payload : Map.of()));
        } catch (Exception e) {
            throw new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "Không thể đóng gói bản xem trước hành động.");
        }
        entity.setStatus(HanhDongAiChoXacNhan.STATUS_PENDING);
        entity.setExpiresAt(LocalDateTime.now().plusMinutes(30));
        return actionRepo.save(entity);
    }

    @Transactional(readOnly = true)
    public List<Map<String, Object>> listRecentActions(UUID accountId) {
        return actionRepo.findTop20ByAccountIdOrderByCreatedAtDesc(accountId).stream()
                .map(this::toDto)
                .toList();
    }

    @Transactional
    public HanhDongAiChoXacNhan saveAction(HanhDongAiChoXacNhan action) {
        return actionRepo.save(action);
    }

    @Transactional(readOnly = true)
    public Map<String, Object> findOptionalActionDto(UUID accountId, UUID actionId) {
        if (accountId == null || actionId == null) return null;
        return actionRepo.findByIdAndAccountId(actionId, accountId)
                .map(a -> {
                    if (HanhDongAiChoXacNhan.STATUS_PENDING.equals(a.getStatus())
                            && a.getExpiresAt() != null
                            && LocalDateTime.now().isAfter(a.getExpiresAt())) {
                        a.setStatus(HanhDongAiChoXacNhan.STATUS_EXPIRED);
                    }
                    return toDto(a);
                })
                .orElse(null);
    }

    @Transactional
    public Map<String, Object> getAction(UUID accountId, UUID actionId) {
        HanhDongAiChoXacNhan action = findOwned(accountId, actionId);
        checkExpiration(action);
        return Map.of("action", toDto(action));
    }

    @Transactional
    public Map<String, Object> cancelAction(UUID accountId, UUID actionId) {
        HanhDongAiChoXacNhan action = findOwned(accountId, actionId);
        if (HanhDongAiChoXacNhan.STATUS_CONFIRMED.equals(action.getStatus())) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Hành động này đã được xác nhận lưu trước đó.");
        }
        if (!HanhDongAiChoXacNhan.STATUS_CANCELLED.equals(action.getStatus())) {
            action.setStatus(HanhDongAiChoXacNhan.STATUS_CANCELLED);
            action.setProcessedAt(LocalDateTime.now());
            actionRepo.save(action);
        }
        return Map.of(
                "action", toDto(action),
                "message", "Đã hủy hành động xem trước, không có dữ liệu nào bị thay đổi."
        );
    }

    @Transactional
    public Map<String, Object> confirmAction(UUID accountId, UUID actionId, Map<String, Object> overrides) {
        HanhDongAiChoXacNhan action = findOwned(accountId, actionId);
        if (HanhDongAiChoXacNhan.STATUS_CONFIRMED.equals(action.getStatus())) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Hành động này đã được xác nhận trước đó (chống lưu trùng).");
        }
        if (HanhDongAiChoXacNhan.STATUS_CANCELLED.equals(action.getStatus())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Hành động này đã bị hủy.");
        }
        if (checkExpiration(action)) {
            throw new ResponseStatusException(HttpStatus.GONE, "Bản xem trước hành động đã hết hạn. Vui lòng yêu cầu AI tạo lại.");
        }

        Map<String, Object> payload = parseJsonMap(action.getPayloadJson());
        if (overrides != null && !overrides.isEmpty()) {
            payload.putAll(overrides);
            try {
                action.setPayloadJson(objectMapper.writeValueAsString(payload));
            } catch (Exception ignored) { }
        }

        try {
            Map<String, Object> execResult = executeValidatedAction(accountId, action, payload);
            action.setStatus(HanhDongAiChoXacNhan.STATUS_CONFIRMED);
            action.setProcessedAt(LocalDateTime.now());
            action.setErrorMessage(null);
            action.setResultJson(objectMapper.writeValueAsString(execResult));
            actionRepo.save(action);

            Map<String, Object> resp = new LinkedHashMap<>();
            resp.put("action", toDto(action));
            resp.put("result", execResult);
            resp.put("message", execResult.getOrDefault("message", "Đã xác nhận và lưu dữ liệu thành công!"));
            return resp;
        } catch (ResponseStatusException ex) {
            action.setStatus(HanhDongAiChoXacNhan.STATUS_FAILED);
            action.setProcessedAt(LocalDateTime.now());
            action.setErrorMessage(clip(ex.getReason(), 500));
            actionRepo.save(action);
            throw ex;
        } catch (Exception e) {
            action.setStatus(HanhDongAiChoXacNhan.STATUS_FAILED);
            action.setProcessedAt(LocalDateTime.now());
            action.setErrorMessage("Không thể thực thi hành động: dữ liệu không hợp lệ.");
            actionRepo.save(action);
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Không thể xác nhận hành động: " + e.getMessage());
        }
    }

    private Map<String, Object> executeValidatedAction(
            UUID accountId,
            HanhDongAiChoXacNhan action,
            Map<String, Object> payload
    ) {
        return switch (action.getActionType()) {
            case ACTION_ADD_FRIDGE_ITEMS -> executeAddFridgeItems(accountId, payload);
            case ACTION_SAVE_MEAL_PLAN -> executeSaveMealPlan(accountId, action.getId(), payload);
            case ACTION_ADD_TO_MEAL_PLAN -> executeAddToMealPlan(accountId, payload);
            case ACTION_ADD_SHOPPING_ITEMS -> executeAddShoppingItems(accountId, payload);
            case ACTION_SAVE_NUTRITION_LOG -> executeSaveNutritionLog(accountId, action.getId(), payload);
            case ACTION_SAVE_BMI_PROFILE -> executeSaveBmiProfile(accountId, payload);
            case ACTION_CREATE_COMMUNITY_POST -> executeCreateCommunityPost(accountId, payload);
            case ACTION_SAVE_COOKING_TIP -> executeSaveCookingTip(accountId, payload);
            default -> throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Loại hành động không hợp lệ.");
        };
    }

    private Map<String, Object> executeAddFridgeItems(UUID accountId, Map<String, Object> payload) {
        Object rawItems = payload.get("items");
        if (!(rawItems instanceof List<?> list) || list.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Danh sách nguyên liệu thêm vào tủ lạnh đang trống.");
        }
        LocalDate today = LocalDate.now();
        int added = 0;
        List<FridgeController.FridgeDto> savedDtos = new ArrayList<>();
        for (Object o : list) {
            if (!(o instanceof Map<?, ?> row)) continue;
            if (Boolean.FALSE.equals(row.get("selected"))) continue;
            String name = row.get("name") != null ? row.get("name").toString().trim() : "";
            if (name.isEmpty()) continue;

            double qty = row.get("quantity") instanceof Number n && Double.isFinite(n.doubleValue()) && n.doubleValue() > 0
                    ? n.doubleValue() : 1.0;
            String unit = row.get("unit") != null ? row.get("unit").toString().trim() : "phần";
            if (unit.isEmpty()) unit = "phần";
            String category = row.get("category") != null ? row.get("category").toString().trim()
                    : FridgeController.inferCategory(name);
            LocalDate expiry = today.plusDays(4);
            if (row.get("expiryDate") != null) {
                try {
                    LocalDate parsed = LocalDate.parse(row.get("expiryDate").toString().trim());
                    if (!parsed.isBefore(today)) expiry = parsed;
                } catch (Exception ignored) { }
            }

            NguyenLieuTuLanh item = new NguyenLieuTuLanh();
            item.setAccountId(accountId);
            item.setName(clip(name, 150));
            item.setQuantity(BigDecimal.valueOf(qty).setScale(3, RoundingMode.HALF_UP));
            item.setUnit(clip(unit, 30));
            item.setCategory(clip(category, 60));
            item.setPurchasedDate(today);
            item.setExpiryDate(expiry);
            if (row.get("weightGrams") instanceof Number wg && wg.doubleValue() > 0) {
                item.setWeightGrams(BigDecimal.valueOf(wg.doubleValue()).setScale(2, RoundingMode.HALF_UP));
            }
            if (row.get("imageUrl") != null && !row.get("imageUrl").toString().isBlank()) {
                item.setImageUrl(clip(row.get("imageUrl").toString().trim(), 500));
            } else if (recipeImageService != null) {
                String resolvedUrl = recipeImageService.resolveOrFetchIngredientPhoto(
                        item.getName(), item.getCategory(), true);
                if (resolvedUrl != null && !resolvedUrl.isBlank()) {
                    item.setImageUrl(clip(resolvedUrl, 500));
                }
            }
            FridgeController.enrichItemNutrition(item, nutritionFoodService);
            item = fridgeRepo.save(item);
            savedDtos.add(FridgeController.FridgeDto.from(item));
            learningService.recordIngredientCollected(accountId);
            added++;
        }
        if (added == 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Không có nguyên liệu hợp lệ được chọn để lưu.");
        }
        return Map.of(
                "addedCount", added,
                "items", savedDtos,
                "message", "Đã lưu " + added + " nguyên liệu vào Tủ lạnh thông minh."
        );
    }

    private Map<String, Object> executeSaveMealPlan(UUID accountId, UUID actionId, Map<String, Object> payload) {
        Map<String, Object> saveReq = new LinkedHashMap<>(payload);
        saveReq.put("idempotencyKey", "ai-action-" + actionId);
        saveReq.putIfAbsent("source", "ai_assistant");
        return mealPlanService.savePlan(accountId, saveReq);
    }

    private Map<String, Object> executeAddToMealPlan(UUID accountId, Map<String, Object> payload) {
        String recipeIdStr = payload.get("recipeId") != null ? payload.get("recipeId").toString().trim() : "";
        String dishName = payload.get("dishName") != null ? payload.get("dishName").toString().trim() : "";
        int dayOrder = payload.get("dayOrder") instanceof Number n ? Math.max(0, Math.min(6, n.intValue())) : 0;
        String mealType = payload.get("mealType") != null ? payload.get("mealType").toString().trim() : "toi";
        int servings = payload.get("servings") instanceof Number n ? Math.max(1, Math.min(12, n.intValue())) : 2;

        CongThuc recipe = null;
        if (!recipeIdStr.isEmpty()) {
            try {
                recipe = recipeRepo.findById(UUID.fromString(recipeIdStr)).orElse(null);
            } catch (IllegalArgumentException ignored) { }
        }
        if (recipe == null && dishName.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu thông tin món ăn để thêm vào thực đơn.");
        }

        String finalDish = recipe != null ? recipe.getName() : dishName;
        Map<String, Object> activeRes = mealPlanService.getActivePlan(accountId);
        if (Boolean.TRUE.equals(activeRes.get("hasPlan")) && activeRes.get("plan") instanceof Map<?, ?> planMap) {
            @SuppressWarnings("unchecked")
            List<Map<String, Object>> slots = new ArrayList<>((List<Map<String, Object>>) planMap.get("slots"));
            Optional<Map<String, Object>> matchingSlot = slots.stream()
                    .filter(s -> Objects.equals(dayOrder, ((Number) s.get("dayOrder")).intValue())
                            && mealType.equalsIgnoreCase(String.valueOf(s.get("mealType"))))
                    .findFirst();
            UUID planId = UUID.fromString(planMap.get("id").toString());
            if (matchingSlot.isPresent() && recipe != null) {
                UUID slotId = UUID.fromString(matchingSlot.get().get("id").toString());
                return mealPlanService.updateSlot(accountId, planId, slotId, Map.of(
                        "recipeId", recipe.getId().toString(),
                        "servings", servings
                ));
            }
            // Hoặc cập nhật danh sách slots mới trong plan
            Map<String, Object> slotPayload = new LinkedHashMap<>();
            slotPayload.put("dayOrder", dayOrder);
            slotPayload.put("mealType", mealType);
            slotPayload.put("dishName", finalDish);
            slotPayload.put("servings", servings);
            if (recipe != null) {
                slotPayload.put("recipeId", recipe.getId().toString());
                slotPayload.put("imageUrl", recipe.getImageUrl());
                slotPayload.put("minutes", recipe.getMinutes());
                slotPayload.put("cost", recipe.getCost());
            }
            slots.add(slotPayload);
            Map<String, Object> saveMap = new LinkedHashMap<>();
            planMap.forEach((k, v) -> saveMap.put(k.toString(), v));
            saveMap.put("slots", slots);
            saveMap.remove("idempotencyKey");
            return mealPlanService.savePlan(accountId, saveMap);
        } else {
            Map<String, Object> slot = new LinkedHashMap<>();
            slot.put("dayOrder", dayOrder);
            slot.put("mealType", mealType);
            slot.put("dishName", finalDish);
            slot.put("servings", servings);
            if (recipe != null) {
                slot.put("recipeId", recipe.getId().toString());
                slot.put("imageUrl", recipe.getImageUrl());
                slot.put("minutes", recipe.getMinutes());
                slot.put("cost", recipe.getCost());
            }
            return mealPlanService.savePlan(accountId, Map.of(
                    "title", "Thực đơn có món " + finalDish,
                    "scope", "day",
                    "daysCount", 1,
                    "members", servings,
                    "source", "ai_assistant",
                    "slots", List.of(slot)
            ));
        }
    }

    private Map<String, Object> executeAddShoppingItems(UUID accountId, Map<String, Object> payload) {
        Object rawItems = payload.get("items");
        if (!(rawItems instanceof List<?> list) || list.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Danh sách nguyên liệu cần mua đang trống.");
        }
        boolean deductFridge = payload.get("deductFridge") == null || Boolean.TRUE.equals(payload.get("deductFridge"));
        boolean replace = Boolean.TRUE.equals(payload.get("replaceSameSource"));
        List<ShoppingController.SmartIngredientInput> inputs = new ArrayList<>();
        for (Object o : list) {
            if (!(o instanceof Map<?, ?> row)) continue;
            if (Boolean.FALSE.equals(row.get("selected"))) continue;
            String name = row.get("name") != null ? row.get("name").toString().trim() : "";
            if (name.isEmpty()) continue;
            double amt = row.get("amount") instanceof Number n && n.doubleValue() > 0 ? n.doubleValue() : 1.0;
            String unit = row.get("unit") != null && !row.get("unit").toString().isBlank()
                    ? row.get("unit").toString().trim() : "phần";
            int price = row.get("price") instanceof Number n ? Math.max(0, n.intValue()) : 0;
            String note = row.get("sourceNote") != null ? row.get("sourceNote").toString().trim() : "Trợ lý SmartCook AI";
            inputs.add(new ShoppingController.SmartIngredientInput(name, amt, unit, price, note));
        }
        if (inputs.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Không có món hợp lệ để thêm vào danh sách đi chợ.");
        }
        return shoppingController.applySmartSync(accountId, inputs, "ai_assistant", replace, deductFridge);
    }

    private Map<String, Object> executeSaveNutritionLog(UUID accountId, UUID actionId, Map<String, Object> payload) {
        LocalDate mealDate = LocalDate.now();
        if (payload.get("mealDate") != null) {
            try {
                mealDate = LocalDate.parse(payload.get("mealDate").toString().trim());
            } catch (Exception ignored) { }
        }
        String mealType = FoodDiaryService.normalizeMealType(
                payload.get("mealType") != null ? payload.get("mealType").toString() : "trua");
        String note = payload.get("note") != null ? payload.get("note").toString().trim() : null;
        String imageUrl = payload.get("imageUrl") != null ? payload.get("imageUrl").toString().trim() : null;

        Object rawItems = payload.get("items");
        List<FoodDiaryEntryDto> savedEntries = new ArrayList<>();
        if (rawItems instanceof List<?> list && !list.isEmpty()) {
            int idx = 0;
            for (Object o : list) {
                if (!(o instanceof Map<?, ?> row)) continue;
                String dishName = row.get("dishName") != null ? row.get("dishName").toString().trim() : "";
                if (dishName.isEmpty()) continue;

                double mult = row.get("servingMultiplier") instanceof Number n && n.doubleValue() > 0
                        ? Math.min(20.0, n.doubleValue()) : 1.0;
                Double weightG = row.get("weightGrams") instanceof Number n && n.doubleValue() > 0
                        ? n.doubleValue() : null;

                // Backend tính lại macro: ưu tiên USDA DB hoặc chuẩn hóa theo khẩu phần, KHÔNG để số âm / phi thực tế
                double cal = numBound(row.get("calories"), 0, 5000);
                double pro = numBound(row.get("protein"), 0, 500);
                double carb = numBound(row.get("carb"), 0, 800);
                double fat = numBound(row.get("fat"), 0, 500);
                double fib = numBound(row.get("fiber"), 0, 200);
                double sug = numBound(row.get("sugar"), 0, 500);
                double na = numBound(row.get("sodiumMg"), 0, 20000);

                // Nếu user chỉnh hệ số khẩu phần ở UI preview, tỷ lệ lại dựa trên baseCalories nếu có
                if (row.get("baseCalories") instanceof Number baseCalN && baseCalN.doubleValue() > 0) {
                    cal = NutritionWorkflowDtos.round1(baseCalN.doubleValue() * mult);
                    pro = NutritionWorkflowDtos.round1(numBound(row.get("baseProtein"), 0, 500) * mult);
                    carb = NutritionWorkflowDtos.round1(numBound(row.get("baseCarb"), 0, 800) * mult);
                    fat = NutritionWorkflowDtos.round1(numBound(row.get("baseFat"), 0, 500) * mult);
                    fib = NutritionWorkflowDtos.round1(numBound(row.get("baseFiber"), 0, 200) * mult);
                    sug = NutritionWorkflowDtos.round1(numBound(row.get("baseSugar"), 0, 500) * mult);
                    na = NutritionWorkflowDtos.round1(numBound(row.get("baseSodiumMg"), 0, 20000) * mult);
                }

                IngredientNutritionBreakdown detail = new IngredientNutritionBreakdown(
                        dishName, mult, "phần", weightG != null ? weightG : 150.0,
                        true, true, null, dishName, "Món ăn", "chin", "Đã chế biến",
                        Boolean.TRUE.equals(row.get("estimated")) ? "AI ước tính tham khảo" : "USDA FoodData Central",
                        MacroValues.ZERO,
                        new MacroValues(cal, pro, carb, fat, fib, sug, na),
                        ""
                );

                FoodDiaryService.DiarySaveOutcome outcome = foodDiaryService.addEntry(
                        accountId,
                        new CreateDiaryEntryRequest(
                                mealDate,
                                mealType,
                                dishName,
                                "ai_assistant",
                                null,
                                "ai-action-" + actionId + "-" + idx,
                                imageUrl,
                                mult,
                                weightG,
                                new MacroValues(cal, pro, carb, fat, fib, sug, na),
                                note,
                                List.of(detail)
                        )
                );
                savedEntries.add(outcome.entry());
                idx++;
            }
        }
        if (savedEntries.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Không có món ăn hợp lệ để ghi vào nhật ký dinh dưỡng.");
        }
        if (payload.get("scanHistoryId") != null) {
            try {
                UUID scanId = UUID.fromString(payload.get("scanHistoryId").toString().trim());
                scanHistoryRepo.findById(scanId).filter(s -> s.getAccountId().equals(accountId)).ifPresent(s -> {
                    s.setConfirmed(true);
                    scanHistoryRepo.save(s);
                });
            } catch (Exception ignored) { }
        }
        Map<String, Object> daily = foodDiaryService.getDailyDiary(accountId, mealDate);
        return Map.of(
                "savedCount", savedEntries.size(),
                "entries", savedEntries,
                "dailySummary", daily,
                "message", "Đã lưu " + savedEntries.size() + " món vào Nhật ký dinh dưỡng (" + FoodDiaryService.mealLabel(mealType) + ")."
        );
    }

    private Map<String, Object> executeSaveBmiProfile(UUID accountId, Map<String, Object> payload) {
        double heightCm = numBound(payload.get("heightCm"), 30, 260);
        double weightKg = numBound(payload.get("weightKg"), 2, 400);
        if (heightCm < 30 || weightKg < 2) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Chiều cao hoặc cân nặng không hợp lệ.");
        }
        HoSoSucKhoe existing = healthProfileRepo.findById(accountId).orElse(null);
        int age = payload.get("age") instanceof Number n ? n.intValue()
                : (existing != null ? existing.getAge() : 25);
        String gender = payload.get("gender") != null ? payload.get("gender").toString()
                : (existing != null ? existing.getGender() : "khac");
        String activity = payload.get("activityLevel") != null ? payload.get("activityLevel").toString()
                : (existing != null ? existing.getActivityLevel() : "van_dong_nhe");
        Object rawGoal = payload.get("weightGoal") != null ? payload.get("weightGoal") : payload.get("goalType");
        String goal = rawGoal != null
                ? rawGoal.toString().trim()
                : (existing != null ? existing.getWeightGoal() : "duy_tri");
        if ("giu_dang".equals(goal)) goal = "duy_tri";
        if ("giam_mo".equals(goal)) goal = "giam_can";
        Double targetWeight = payload.get("targetWeightKg") instanceof Number n
                ? Double.valueOf(n.doubleValue())
                : (existing != null && existing.getTargetWeightKg() != null
                        ? Double.valueOf(existing.getTargetWeightKg().doubleValue())
                        : null);
        boolean pregnantOrMed = payload.get("pregnantOrMedicalCondition") != null
                ? Boolean.TRUE.equals(payload.get("pregnantOrMedicalCondition"))
                : (existing != null && existing.isPregnantOrMedicalCondition());

        List<String> diets = existing != null && !existing.getDietModes().isBlank()
                ? Arrays.asList(existing.getDietModes().split(",")) : List.of("can_bang");
        List<String> allergies = existing != null && !existing.getAllergies().isBlank()
                ? Arrays.asList(existing.getAllergies().split(",")) : List.of();
        List<String> dislikes = existing != null && !existing.getDislikes().isBlank()
                ? Arrays.asList(existing.getDislikes().split(",")) : List.of();

        var overview = healthProfileService.saveHealthProfile(
                accountId,
                new HealthProfileRequest(
                        age, gender, heightCm, weightKg, activity, goal,
                        targetWeight, diets, allergies, dislikes, pregnantOrMed,
                        payload.get("note") != null ? payload.get("note").toString() : "Cập nhật từ SmartCook AI"
                )
        );
        return Map.of(
                "overview", overview,
                "message", "Đã lưu chỉ số BMI (" + (overview.bmi() != null ? overview.bmi().bmi() : "") + ") vào Hồ sơ sức khỏe."
        );
    }

    private Map<String, Object> executeCreateCommunityPost(UUID accountId, Map<String, Object> payload) {
        String title = payload.get("title") != null ? payload.get("title").toString().trim() : "";
        String content = payload.get("content") != null ? payload.get("content").toString().trim() : "";
        String dishName = payload.get("dishName") != null ? payload.get("dishName").toString().trim() : "";
        String hashtags = payload.get("hashtags") != null ? payload.get("hashtags").toString().trim() : "";
        String fullContent = hashtags.isEmpty() ? content : (content + "\n\n" + hashtags).trim();
        if (content.length() < 5) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nội dung bài viết cần ít nhất 5 ký tự.");
        }
        if (PromptSanitizer.containsInappropriateCommunityContent(title + " " + fullContent)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nội dung chứa từ khóa vi phạm tiêu chuẩn cộng đồng SmartCook.");
        }
        TaiKhoan author = accountRepo.findById(accountId)
                .filter(TaiKhoan::isActive)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Tài khoản không hợp lệ."));

        BaiVietCongDong post = new BaiVietCongDong();
        post.setAuthor(author);
        post.setTitle(clip(title.isEmpty() ? ("Chia sẻ món " + dishName) : title, 250));
        post.setContent(clip(fullContent, 3000));
        post.setDishName(dishName.isEmpty() ? null : clip(dishName, 200));
        post.setImageUrl(payload.get("imageUrl") != null ? clip(payload.get("imageUrl").toString().trim(), 500) : null);
        String privacy = "private".equalsIgnoreCase(String.valueOf(payload.get("privacy"))) ? "private" : "public";
        post.setPrivacy(privacy);
        String postType = String.valueOf(payload.getOrDefault("postType", "recipe"));
        if (!Set.of("post", "recipe", "menu", "question", "video").contains(postType)) postType = "post";
        post.setPostType(postType);
        post = postRepo.save(post);

        return Map.of(
                "postId", post.getId().toString(),
                "title", post.getTitle(),
                "privacy", post.getPrivacy(),
                "message", "Đã đăng bài chia sẻ \"" + post.getTitle() + "\" lên Cộng đồng SmartCook!"
        );
    }

    private Map<String, Object> executeSaveCookingTip(UUID accountId, Map<String, Object> payload) {
        String dishName = payload.get("dishName") != null ? payload.get("dishName").toString().trim() : "Mẹo nấu ăn";
        String tip = payload.get("tip") != null ? payload.get("tip").toString().trim() : "";
        if (tip.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nội dung mẹo nấu ăn không được để trống.");
        }
        UUID id = UUID.randomUUID();
        jdbc.update(
                "INSERT INTO nhat_ky_bep (id, tai_khoan_id, ten_mon, ghi_chu, ngay_nau) VALUES (?, ?, ?, ?, ?)",
                id.toString(), accountId.toString(), clip(dishName, 200), clip(tip, 1000), Date.valueOf(LocalDate.now())
        );
        return Map.of(
                "diaryId", id.toString(),
                "dishName", dishName,
                "message", "Đã lưu mẹo nấu ăn \"" + dishName + "\" vào Nhật ký bếp cá nhân."
        );
    }

    private HanhDongAiChoXacNhan findOwned(UUID accountId, UUID actionId) {
        return actionRepo.findByIdAndAccountId(actionId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bản xem trước hành động."));
    }

    private boolean checkExpiration(HanhDongAiChoXacNhan action) {
        if (HanhDongAiChoXacNhan.STATUS_PENDING.equals(action.getStatus())
                && action.getExpiresAt() != null
                && LocalDateTime.now().isAfter(action.getExpiresAt())) {
            action.setStatus(HanhDongAiChoXacNhan.STATUS_EXPIRED);
            actionRepo.save(action);
            return true;
        }
        return false;
    }

    public Map<String, Object> toDto(HanhDongAiChoXacNhan a) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", a.getId().toString());
        m.put("actionType", a.getActionType());
        m.put("title", a.getTitle());
        m.put("summary", a.getSummary());
        m.put("status", a.getStatus());
        m.put("payload", parseJsonMap(a.getPayloadJson()));
        if (a.getResultJson() != null) m.put("result", parseJsonMap(a.getResultJson()));
        if (a.getErrorMessage() != null) m.put("errorMessage", a.getErrorMessage());
        m.put("createdAt", a.getCreatedAt() != null ? a.getCreatedAt().toString() : null);
        m.put("expiresAt", a.getExpiresAt() != null ? a.getExpiresAt().toString() : null);
        m.put("processedAt", a.getProcessedAt() != null ? a.getProcessedAt().toString() : null);
        return m;
    }

    private Map<String, Object> parseJsonMap(String json) {
        if (json == null || json.isBlank()) return new LinkedHashMap<>();
        try {
            return objectMapper.readValue(json, new TypeReference<>() { });
        } catch (Exception e) {
            return new LinkedHashMap<>();
        }
    }

    private static double numBound(Object raw, double min, double max) {
        if (!(raw instanceof Number n)) return 0.0;
        double v = n.doubleValue();
        if (!Double.isFinite(v)) return 0.0;
        return Math.max(min, Math.min(max, v));
    }

    private static String clip(String s, int max) {
        if (s == null) return "";
        return s.length() > max ? s.substring(0, max) : s;
    }
}
