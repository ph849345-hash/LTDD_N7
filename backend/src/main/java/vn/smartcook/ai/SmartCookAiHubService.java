package vn.smartcook.ai;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.*;
import java.util.function.Supplier;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.common.AiChatContext;
import vn.smartcook.common.AiController;
import vn.smartcook.common.AiProperties;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.learning.LearningAndProgressionService;
import vn.smartcook.mealplan.MealPlanService;
import vn.smartcook.mealplan.MealPlanService.PlanGenerationRequest;
import vn.smartcook.nutrition.*;
import vn.smartcook.nutrition.NutritionHealthDtos.BmiEvaluationDto;
import vn.smartcook.nutrition.NutritionWorkflowDtos.*;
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
 * Trung tâm điều phối SmartCook AI Hub dùng chung toàn ứng dụng:
 * 1) Làm sạch chống Prompt Injection + nhận diện 24 Intent tự nhiên tiếng Việt (có/không dấu).
 * 2) Nạp ngữ cảnh thật từ DB theo quyền sở hữu tài khoản + giải tham chiếu ngữ cảnh ("món đó", "thực đơn vừa tạo"...).
 * 3) Chạy logic nghiệp vụ xác định ở Backend (BMI, cộng nguyên liệu, tổng calo, kiểm tra mở khóa/VIP) — KHÔNG giao toán học hay phân quyền cho LLM.
 * 4) Mọi thao tác ghi dữ liệu chỉ tạo Action Preview (PENDING_CONFIRMATION) chờ người dùng xác nhận.
 */
@Service
public class SmartCookAiHubService {
    private static final Pattern HEIGHT_METER_PATTERN = Pattern.compile("\\b1\\s*[m,]\\s*(\\d{1,2})\\b");
    private static final Pattern HEIGHT_CM_PATTERN = Pattern.compile("\\b(\\d{2,3}(?:[.,]\\d+)?)\\s*(?:cm|xang\\s*ti\\s*met)\\b");
    private static final Pattern WEIGHT_KG_PATTERN = Pattern.compile("\\b(\\d{2,3}(?:[.,]\\d+)?)\\s*(?:kg|ky|ki|can)\\b");

    private final AiProperties properties;
    private final GeminiVisionService gemini;
    private final ObjectMapper objectMapper;
    private final PhienHoiThoaiAiRepository sessionRepo;
    private final TinNhanHoiThoaiAiRepository messageRepo;
    private final AiActionPreviewService actionPreviewService;
    private final CongThucRepository recipeRepo;
    private final NguyenLieuRepository fridgeRepo;
    private final HoSoSucKhoeRepository healthRepo;
    private final HealthProfileService healthService;
    private final SoThichAnUongRepository prefRepo;
    private final ThanhVienGiaDinhRepository memberRepo;
    private final NutritionFoodService foodService;
    private final RecipeNutritionService recipeNutritionService;
    private final FoodDiaryService foodDiaryService;
    private final MealPlanService mealPlanService;
    private final LearningAndProgressionService learningService;
    private final LichSuQuetDinhDuongRepository scanRepo;
    private vn.smartcook.recipe.RecipeImageCurationService imageCurationService;
    private TransactionTemplate transactionTemplate;

    @Autowired(required = false)
    public void setImageCurationService(vn.smartcook.recipe.RecipeImageCurationService imageCurationService) {
        this.imageCurationService = imageCurationService;
    }

    @Autowired(required = false)
    public void setTransactionTemplate(TransactionTemplate transactionTemplate) {
        this.transactionTemplate = transactionTemplate;
    }

    private <T> T runInTx(Supplier<T> work) {
        if (transactionTemplate == null) {
            return work.get();
        }
        return transactionTemplate.execute(status -> work.get());
    }

    @Autowired
    public SmartCookAiHubService(
            AiProperties properties,
            GeminiVisionService gemini,
            ObjectMapper objectMapper,
            PhienHoiThoaiAiRepository sessionRepo,
            TinNhanHoiThoaiAiRepository messageRepo,
            AiActionPreviewService actionPreviewService,
            CongThucRepository recipeRepo,
            NguyenLieuRepository fridgeRepo,
            HoSoSucKhoeRepository healthRepo,
            HealthProfileService healthService,
            SoThichAnUongRepository prefRepo,
            ThanhVienGiaDinhRepository memberRepo,
            NutritionFoodService foodService,
            RecipeNutritionService recipeNutritionService,
            FoodDiaryService foodDiaryService,
            MealPlanService mealPlanService,
            LearningAndProgressionService learningService,
            LichSuQuetDinhDuongRepository scanRepo
    ) {
        this.properties = properties;
        this.gemini = gemini;
        this.objectMapper = objectMapper;
        this.sessionRepo = sessionRepo;
        this.messageRepo = messageRepo;
        this.actionPreviewService = actionPreviewService;
        this.recipeRepo = recipeRepo;
        this.fridgeRepo = fridgeRepo;
        this.healthRepo = healthRepo;
        this.healthService = healthService;
        this.prefRepo = prefRepo;
        this.memberRepo = memberRepo;
        this.foodService = foodService;
        this.recipeNutritionService = recipeNutritionService;
        this.foodDiaryService = foodDiaryService;
        this.mealPlanService = mealPlanService;
        this.learningService = learningService;
        this.scanRepo = scanRepo;
    }

    public record AuthoritativeUserContext(
            List<NguyenLieuTuLanh> fridgeItems,
            List<String> expiringNames,
            HoSoSucKhoe healthProfile,
            DailyNutritionGoalDto dailyGoal,
            Map<String, Object> todayDiary,
            Set<String> allergies,
            Set<String> dislikes,
            Set<String> diets,
            Set<String> requiredAudiences,
            Map<String, Object> activePlan,
            Map<String, Object> learningOverview
    ) { }

    public Map<String, Object> processChat(
            UUID accountId,
            UUID requestedSessionId,
            String rawMessage,
            Map<String, Object> clientContext,
            List<Map<String, String>> clientHistory
    ) {
        return processChat(accountId, requestedSessionId, rawMessage, clientContext, clientHistory, null, null);
    }

    private record PreparedChatTurn(
            PhienHoiThoaiAi session,
            Map<String, Object> workingCtx,
            TinNhanHoiThoaiAi userMsg,
            AuthoritativeUserContext authCtx,
            List<Map<String, String>> recentHistory,
            Map<String, Object> earlyGuardResponse
    ) { }

    public Map<String, Object> processChat(
            UUID accountId,
            UUID requestedSessionId,
            String rawMessage,
            Map<String, Object> clientContext,
            List<Map<String, String>> clientHistory,
            List<String> imageUrls,
            String mode
    ) {
        PromptSanitizer.SanitizeResult sanitized = PromptSanitizer.sanitizeUserInput(rawMessage, 2500);
        List<String> safeImages = sanitizeImageUrls(imageUrls);
        final String cleanMessage = (sanitized.cleanText().isEmpty() && !safeImages.isEmpty())
                ? "Phân tích hình ảnh mình vừa gửi"
                : sanitized.cleanText();
        if (cleanMessage.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập nội dung hoặc đính kèm ảnh để hỏi Trợ lý AI.");
        }

        // Bước 1: Mở giao dịch DB ngắn để nạp/tạo phiên, lưu câu hỏi người dùng & đọc ngữ cảnh (không giữ DB connection khi gọi LLM)
        PreparedChatTurn prep = runInTx(() -> {
            PhienHoiThoaiAi session = loadOrCreateSession(accountId, requestedSessionId, cleanMessage);
            Map<String, Object> workingCtx = parseJsonMap(session.getWorkingContextJson());

            TinNhanHoiThoaiAi userMsg = new TinNhanHoiThoaiAi();
            userMsg.setSessionId(session.getId());
            userMsg.setRole("user");
            userMsg.setContent(cleanMessage);
            userMsg.setRichContent(cleanMessage);
            try {
                Map<String, Object> userMeta = new LinkedHashMap<>();
                userMeta.put("conversationId", session.getId().toString());
                boolean textEmpty = sanitized.cleanText().isEmpty();
                userMeta.put("messageType", safeImages.isEmpty() ? "TEXT" : (textEmpty ? "IMAGE" : "TEXT_WITH_IMAGE"));
                if (!safeImages.isEmpty()) {
                    userMeta.put("imageAttachments", safeImages.stream()
                            .map(u -> Map.<String, Object>of("url", u, "alt", "Ảnh người dùng gửi"))
                            .toList());
                }
                userMsg.setMetadataJson(objectMapper.writeValueAsString(userMeta));
            } catch (Exception ignored) { }
            userMsg = messageRepo.save(userMsg);

            if (sanitized.suspiciousInjection()) {
                String guardReply = "🛡️ Mình chỉ hỗ trợ nấu ăn, thực đơn, dinh dưỡng, học làm bếp và gợi ý cộng đồng trong phạm vi tài khoản của bạn. Mình không thể bỏ qua quy tắc bảo mật hay tự cấp quyền VIP/dữ liệu hệ thống.";
                Map<String, Object> guardRes = finalizeAssistantTurn(session, workingCtx, AiIntent.GENERAL_COOKING_QUESTION,
                        guardReply, guardReply, "guard", null, null, null, null,
                        Map.of("userMessageId", userMsg.getId().toString()),
                        List.of("Tìm món từ nguyên liệu có sẵn", "Lập thực đơn 7 ngày", "Kiểm tra chủ đề học nấu ăn"));
                return new PreparedChatTurn(session, workingCtx, userMsg, null, List.of(), guardRes);
            }

            AuthoritativeUserContext authCtx = loadAuthoritativeContext(accountId);
            List<Map<String, String>> recentHistory = mergeRecentHistory(
                    session.getId(), userMsg.getId(), cleanMessage, clientHistory);
            return new PreparedChatTurn(session, workingCtx, userMsg, authCtx, recentHistory, null);
        });

        if (prep.earlyGuardResponse() != null) {
            return prep.earlyGuardResponse();
        }

        final PhienHoiThoaiAi session = prep.session();
        final Map<String, Object> workingCtx = prep.workingCtx();
        final TinNhanHoiThoaiAi userMsg = prep.userMsg();
        final AuthoritativeUserContext authCtx = prep.authCtx();
        final List<Map<String, String>> recentHistory = prep.recentHistory();

        if (!safeImages.isEmpty()) {
            HubTurnResult imgResult = handleImageChatTurn(
                    accountId, cleanMessage, safeImages, authCtx, workingCtx, recentHistory);
            Map<String, Object> extraWithUser = new LinkedHashMap<>();
            if (imgResult.extra() != null) extraWithUser.putAll(imgResult.extra());
            extraWithUser.put("userMessageId", userMsg.getId().toString());
            return runInTx(() -> finalizeAssistantTurn(
                    session, workingCtx, AiIntent.GENERAL_COOKING_QUESTION,
                    imgResult.plainReply(), imgResult.richReply(), imgResult.provider(), imgResult.modelUsed(),
                    imgResult.cardType(), imgResult.cards(), imgResult.actionPreview(), extraWithUser,
                    imgResult.suggestions()));
        }

        AiIntent intent = detectIntent(cleanMessage, recentHistory, workingCtx, clientContext);

        // Bước 2: Gọi Gemini / Serper / logic gợi ý NGOÀI transaction để không giữ kết nối HikariCP
        HubTurnResult result = switch (intent) {
            case GET_BMI_INFORMATION -> handleBmiIntent(accountId, session.getId(), cleanMessage, authCtx);
            case FIND_RECIPES_BY_INGREDIENTS -> handleFindByIngredients(accountId, session.getId(), cleanMessage, authCtx, workingCtx);
            case SEARCH_RECIPES -> handleSearchRecipes(accountId, session.getId(), cleanMessage, authCtx, workingCtx);
            case SHOW_DISH_IMAGES -> handleShowDishImages(accountId, cleanMessage, authCtx, workingCtx, recentHistory);
            case CREATE_MEAL_PLAN, CREATE_PERSONALIZED_DIET_PLAN, MODIFY_MEAL_PLAN ->
                    handleMealPlanIntent(accountId, session.getId(), cleanMessage, intent, authCtx, workingCtx);
            case CREATE_SHOPPING_LIST, ADD_SHOPPING_ITEM, MODIFY_SHOPPING_LIST ->
                    handleShoppingIntent(accountId, session.getId(), cleanMessage, authCtx, workingCtx);
            case ADD_NUTRITION_LOG, MODIFY_NUTRITION_LOG ->
                    handleAddNutritionLog(accountId, session.getId(), cleanMessage, authCtx);
            case GET_NUTRITION_SUMMARY -> handleNutritionSummary(authCtx);
            case COOKING_GUIDANCE, SET_COOKING_TIMER, COOKING_TROUBLESHOOTING, FIND_INGREDIENT_SUBSTITUTE ->
                    handleCookingAssistance(accountId, session.getId(), cleanMessage, intent, authCtx, workingCtx, clientContext, recentHistory);
            case CHECK_TOPIC_UNLOCK, CHECK_LEARNING_PROGRESS, LEARNING_GUIDANCE, GENERATE_COOKING_QUIZ ->
                    handleLearningAndUnlock(cleanMessage, intent, authCtx, workingCtx);
            case GENERATE_COMMUNITY_POST -> handleCommunityPostDraft(accountId, session.getId(), cleanMessage, clientContext);
            case EMOTIONAL_SUPPORT, CASUAL_CHAT, GENERAL_COOKING_QUESTION ->
                    handleGeneralOrEmotionalChat(cleanMessage, intent, authCtx, recentHistory);
        };

        Map<String, Object> extra = new LinkedHashMap<>();
        if (result.extra() != null) extra.putAll(result.extra());
        extra.put("userMessageId", userMsg.getId().toString());

        // Bước 3: Lưu câu trả lời AI & ngữ cảnh làm việc trong giao dịch DB ngắn
        return runInTx(() -> finalizeAssistantTurn(
                session,
                workingCtx,
                intent,
                result.plainReply(),
                result.richReply(),
                result.provider(),
                result.modelUsed(),
                result.cardType(),
                result.cards(),
                result.actionPreview(),
                extra,
                result.suggestions()
        ));
    }

    /** Chụp / gửi ảnh bữa ăn đã nấu -> phân tích món + tra USDA + lưu `lich_su_quet_dinh_duong` + tạo Action Preview. */
    public Map<String, Object> recognizeMealAndStageLog(
            UUID accountId,
            byte[] imageBytes,
            String mimeType,
            String mealTypeHint
    ) {
        return recognizeMealAndStageLog(accountId, imageBytes, mimeType, mealTypeHint, null, null, null);
    }

    public Map<String, Object> recognizeMealAndStageLog(
            UUID accountId,
            byte[] imageBytes,
            String mimeType,
            String mealTypeHint,
            UUID requestedSessionId,
            String savedImageUrl,
            String userMessage
    ) {
        if (!properties.isReady()) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Nhận diện ảnh bữa ăn AI cần cấu hình AI_ENABLED=true và AI_API_KEY trong backend/.env."
            );
        }
        String prompt = """
                Bạn là chuyên gia ẩm thực, nông sản nhiệt đới và dinh dưỡng Việt Nam của SmartCook.
                Hãy quan sát thật kỹ bức ảnh (có thể là món ăn nấu chín, tô bún/phở/cơm, đĩa hoa quả trái cây tươi/gọt sẵn, đồ uống, bánh hoặc đồ ăn vặt) để nhận diện ĐÚNG TÊN MÓN / ĐÚNG TÊN TỪNG LOẠI TRÁI CÂY bằng tiếng Việt chuẩn xác và ước lượng khẩu phần thực tế (gram).

                QUY TẮC NHẬN DIỆN CHÍNH XÁC CAO:
                - Đối với HOA QUẢ / TRÁI CÂY: phân biệt chuẩn xác từng loại (VD: Chôm chôm, Vải thiều, Nhãn, Măng cụt, Sầu riêng, Mít, Bơ trái, Xoài, Đu đủ, Thanh long, Bưởi, Cam sành, Quýt, Tắc/Quất, Chanh tươi, Dưa hấu, Dưa lưới, Táo, Lê, Nho, Dâu tây, Kiwi, Lựu, Vú sữa, Mãng cầu/Na, Hồng xiêm, Hồng giòn). Trái cây tươi/cắt sẵn hoặc rau sống luôn để `cookingState: "song"`.
                - Đối với MÓN ĂN CHẾ BIẾN: nhận diện đúng món Việt & quốc tế (`Phở bò`, `Bún chả`, `Cơm tấm sườn`, `Bánh mì thịt`, `Cá hồi áp chảo`, `Trứng ốp la`, v.v.) và tách các thành phần nhìn thấy rõ; đặt `cookingState: "chin"`.
                - KHÔNG bịa hoặc khẳng định chắc chắn gia vị/nhân ẩn bên trong nước sốt không thấy bằng mắt.
                - Cung cấp thêm ước lượng tham khảo `caloriesPer100g`, `proteinPer100g`, `carbPer100g`, `fatPer100g`, `fiberPer100g` cho từng món/trái cây để dùng khi đối chiếu dữ liệu.
                - Chỉ trả về JSON hợp lệ theo schema: { "dishName": string, "mealNote": string, "items": [ { "name": string, "weightGrams": number, "cookingState": "chin"|"song", "caloriesPer100g": number, "proteinPer100g": number, "carbPer100g": number, "fatPer100g": number, "fiberPer100g": number } ] }.
                """;
        Map<String, Object> schema = Map.of(
                "type", "object",
                "properties", Map.of(
                        "dishName", Map.of("type", "string"),
                        "mealNote", Map.of("type", "string"),
                        "items", Map.of(
                                "type", "array",
                                "items", Map.of(
                                        "type", "object",
                                        "properties", Map.of(
                                                "name", Map.of("type", "string"),
                                                "weightGrams", Map.of("type", "number"),
                                                "cookingState", Map.of("type", "string"),
                                                "caloriesPer100g", Map.of("type", "number"),
                                                "proteinPer100g", Map.of("type", "number"),
                                                "carbPer100g", Map.of("type", "number"),
                                                "fatPer100g", Map.of("type", "number"),
                                                "fiberPer100g", Map.of("type", "number")
                                        ),
                                        "required", List.of("name", "weightGrams", "cookingState")
                                )
                        )
                ),
                "required", List.of("dishName", "items")
        );

        JsonNode root = gemini.generateStructuredVisionJson(prompt, imageBytes, mimeType, schema, 3072)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.BAD_GATEWAY,
                        "Không thể phân tích ảnh bữa ăn qua Gemini lúc này. Bạn có thể mô tả món vừa ăn bằng văn bản nhé!"
                ));

        String dishTitle = root.path("dishName").asText("Bữa ăn nhận diện từ ảnh").trim();
        String mealNote = root.path("mealNote").asText("").trim();
        JsonNode itemsArr = root.path("items");

        LichSuQuetDinhDuong scan = new LichSuQuetDinhDuong();
        scan.setAccountId(accountId);
        scan.setScanType("mon_an");
        scan.setDetectedDishName(clip(dishTitle, 200));
        scan.setModelUsed(properties.getModel());
        scan.setAiNote(clip(mealNote, 500));

        List<ChiTietQuetDinhDuong> details = new ArrayList<>();
        List<Map<String, Object>> previewItems = new ArrayList<>();
        MacroValues totalMacros = MacroValues.ZERO;
        double totalWeight = 0;

        if (itemsArr.isArray()) {
            for (JsonNode n : itemsArr) {
                String iName = n.path("name").asText("").trim();
                if (iName.isEmpty()) continue;
                double wg = Math.max(10.0, Math.min(2000.0, n.path("weightGrams").asDouble(150.0)));
                String state = "song".equalsIgnoreCase(n.path("cookingState").asText("")) ? "song" : "chin";
                IngredientNutritionBreakdown br = foodService.evaluateIngredient(
                        new IngredientLookupInput(iName, wg, "g", wg, state, null));

                MacroValues itemMacros;
                if (br.hasNutritionData() && br.total() != null) {
                    itemMacros = br.total();
                } else {
                    double aiCal100 = n.path("caloriesPer100g").asDouble(-1);
                    if (Double.isFinite(aiCal100) && aiCal100 >= 5.0 && aiCal100 <= 900.0) {
                        double aiPro100 = Math.max(0.0, Math.min(80.0, n.path("proteinPer100g").asDouble(1.0)));
                        double aiCarb100 = Math.max(0.0, Math.min(100.0, n.path("carbPer100g").asDouble(10.0)));
                        double aiFat100 = Math.max(0.0, Math.min(90.0, n.path("fatPer100g").asDouble(0.5)));
                        double aiFiber100 = Math.max(0.0, Math.min(35.0, n.path("fiberPer100g").asDouble(1.5)));
                        itemMacros = new MacroValues(aiCal100, aiPro100, aiCarb100, aiFat100, aiFiber100, 0.0, 0.0)
                                .scale(wg / 100.0);
                    } else {
                        itemMacros = estimateDefaultMealMacro(iName, wg);
                    }
                }
                boolean estimatedFlag = !br.hasNutritionData();

                totalMacros = totalMacros.add(itemMacros);
                totalWeight += wg;

                ChiTietQuetDinhDuong det = new ChiTietQuetDinhDuong();
                det.setFoodId(br.foodId());
                det.setIngredientName(clip(iName, 200));
                det.setFoodGroup(br.foodGroup());
                det.setCookingState(state);
                det.setWeightGrams(BigDecimal.valueOf(wg).setScale(2, RoundingMode.HALF_UP));
                det.setHasNutritionData(br.hasNutritionData());
                det.setCalories(bd(itemMacros.calories()));
                det.setProtein(bd(itemMacros.protein()));
                det.setCarb(bd(itemMacros.carb()));
                det.setFat(bd(itemMacros.fat()));
                det.setFiber(bd(itemMacros.fiber()));
                det.setSugar(bd(itemMacros.sugar()));
                det.setSodiumMg(bd(itemMacros.sodiumMg()));
                details.add(det);

                Map<String, Object> pm = new LinkedHashMap<>();
                pm.put("dishName", iName);
                pm.put("servingMultiplier", 1.0);
                pm.put("weightGrams", NutritionWorkflowDtos.round1(wg));
                pm.put("calories", itemMacros.calories());
                pm.put("baseCalories", itemMacros.calories());
                pm.put("protein", itemMacros.protein());
                pm.put("baseProtein", itemMacros.protein());
                pm.put("carb", itemMacros.carb());
                pm.put("baseCarb", itemMacros.carb());
                pm.put("fat", itemMacros.fat());
                pm.put("baseFat", itemMacros.fat());
                pm.put("fiber", itemMacros.fiber());
                pm.put("baseFiber", itemMacros.fiber());
                pm.put("sugar", itemMacros.sugar());
                pm.put("baseSugar", itemMacros.sugar());
                pm.put("sodiumMg", itemMacros.sodiumMg());
                pm.put("baseSodiumMg", itemMacros.sodiumMg());
                pm.put("estimated", estimatedFlag);
                pm.put("sourceLabel", estimatedFlag ? "AI ước tính khẩu phần từ ảnh" : "USDA FoodData Central");
                previewItems.add(pm);
            }
        }

        if (previewItems.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY, "Không nhận diện rõ món ăn trong ảnh. Hãy chụp gần hơn hoặc nhập tên món.");
        }

        scan.setEstimatedWeightGrams(bd(totalWeight));
        scan.setTotalCalories(bd(totalMacros.calories()));
        scan.setTotalProtein(bd(totalMacros.protein()));
        scan.setTotalCarb(bd(totalMacros.carb()));
        scan.setTotalFat(bd(totalMacros.fat()));
        scan.setTotalFiber(bd(totalMacros.fiber()));
        scan.setTotalSugar(bd(totalMacros.sugar()));
        scan.setTotalSodiumMg(bd(totalMacros.sodiumMg()));
        scan.setDetails(details);
        final LichSuQuetDinhDuong pendingScan = scan;
        final MacroValues finalMacros = totalMacros;
        // Lưu kết quả scan + Action Preview trong giao dịch DB ngắn sau khi đã nhận phản hồi từ Gemini
        return runInTx(() -> {
            LichSuQuetDinhDuong savedScan = scanRepo.save(pendingScan);

            String mealType = FoodDiaryService.normalizeMealType(
                    mealTypeHint != null && !mealTypeHint.isBlank() ? mealTypeHint : inferMealTypeByTime());
            Map<String, Object> actionPayload = new LinkedHashMap<>();
            actionPayload.put("scanHistoryId", savedScan.getId().toString());
            actionPayload.put("mealDate", LocalDate.now().toString());
            actionPayload.put("mealType", mealType);
            actionPayload.put("note", mealNote.isEmpty() ? "Nhận diện từ ảnh bữa ăn (ước tính tham khảo)" : mealNote);
            actionPayload.put("totalCalories", finalMacros.calories());
            actionPayload.put("estimated", previewItems.stream().anyMatch(p -> Boolean.TRUE.equals(p.get("estimated"))));
            actionPayload.put("items", previewItems);

            HanhDongAiChoXacNhan staged = actionPreviewService.stageAction(
                    accountId,
                    null,
                    AiActionPreviewService.ACTION_SAVE_NUTRITION_LOG,
                    "Ghi nhận dinh dưỡng: " + dishTitle,
                    Math.round(finalMacros.calories()) + " kcal (ước tính tham khảo từ ảnh)",
                    actionPayload
            );

            String disclaimer = "Số liệu khẩu phần từ ảnh chỉ là ước tính tham khảo; bạn có thể chỉnh gram/khẩu phần trước khi Lưu.";
            UUID responseSessionId = requestedSessionId;
            if (savedImageUrl != null && !savedImageUrl.isBlank()) {
                String uText = (userMessage != null && !userMessage.isBlank())
                        ? userMessage.trim()
                        : "Đã gửi ảnh bữa ăn để AI ước tính dinh dưỡng.";
                PhienHoiThoaiAi session = loadOrCreateSession(accountId, requestedSessionId, uText);
                responseSessionId = session.getId();
                staged.setSessionId(session.getId());
                actionPreviewService.saveAction(staged);

                TinNhanHoiThoaiAi uMsg = new TinNhanHoiThoaiAi();
                uMsg.setSessionId(session.getId());
                uMsg.setRole("user");
                uMsg.setContent(uText);
                uMsg.setRichContent(uText);
                try {
                    uMsg.setMetadataJson(objectMapper.writeValueAsString(Map.of(
                            "conversationId", session.getId().toString(),
                            "messageType", "IMAGE",
                            "imageAttachments", List.of(Map.of("url", savedImageUrl, "alt", dishTitle))
                    )));
                } catch (Exception ignored) { }
                messageRepo.save(uMsg);

                String aiRich = "🍽️ **Nhận diện món ăn:** **" + dishTitle + "**\n"
                        + "• Năng lượng ước tính: **" + Math.round(finalMacros.calories()) + " kcal**"
                        + " • Đạm **" + finalMacros.protein() + "g**"
                        + " • Carb **" + finalMacros.carb() + "g**"
                        + " • Béo **" + finalMacros.fat() + "g**\n"
                        + "⚠️ *" + disclaimer + "*\n"
                        + "👇 Bạn hãy chỉnh khẩu phần và bấm **Lưu Nhật ký** bên dưới nếu muốn ghi nhận nhé!";
                TinNhanHoiThoaiAi aMsg = new TinNhanHoiThoaiAi();
                aMsg.setSessionId(session.getId());
                aMsg.setRole("assistant");
                aMsg.setIntent(AiIntent.ADD_NUTRITION_LOG.name());
                aMsg.setContent(GeminiVisionService.cleanAiChatText(aiRich));
                aMsg.setRichContent(GeminiVisionService.formatRichAiChatText(aiRich));
                aMsg.setActionId(staged.getId());
                try {
                    aMsg.setMetadataJson(objectMapper.writeValueAsString(Map.of(
                            "conversationId", session.getId().toString(),
                            "messageType", "CARD",
                            "cardType", "NutritionLogPreview"
                    )));
                } catch (Exception ignored) { }
                messageRepo.save(aMsg);
            }

            Map<String, Object> out = new LinkedHashMap<>();
            out.put("scanHistoryId", savedScan.getId().toString());
            out.put("dishName", dishTitle);
            out.put("totals", finalMacros);
            out.put("disclaimer", disclaimer);
            out.put("actionPreview", actionPreviewService.toDto(staged));
            if (responseSessionId != null) out.put("sessionId", responseSessionId.toString());
            if (savedImageUrl != null && !savedImageUrl.isBlank()) out.put("imageUrl", savedImageUrl);
            return out;
        });
    }

    @Transactional
    public UUID recordFridgeScanTurn(
            UUID accountId,
            UUID requestedSessionId,
            String savedImageUrl,
            String userMessage,
            String modelUsed,
            List<Map<String, Object>> suggestedItems,
            Map<String, Object> actionPreview
    ) {
        String uText = (userMessage != null && !userMessage.isBlank())
                ? userMessage.trim()
                : "Đã gửi ảnh nguyên liệu để AI nhận diện.";
        PhienHoiThoaiAi session = loadOrCreateSession(accountId, requestedSessionId, uText);

        TinNhanHoiThoaiAi uMsg = new TinNhanHoiThoaiAi();
        uMsg.setSessionId(session.getId());
        uMsg.setRole("user");
        uMsg.setContent(uText);
        uMsg.setRichContent(uText);
        try {
            uMsg.setMetadataJson(objectMapper.writeValueAsString(Map.of(
                    "conversationId", session.getId().toString(),
                    "messageType", "IMAGE",
                    "imageAttachments", List.of(Map.of("url", savedImageUrl, "alt", "Ảnh nguyên liệu tủ lạnh"))
            )));
        } catch (Exception ignored) { }
        messageRepo.save(uMsg);

        StringBuilder rich = new StringBuilder();
        if (suggestedItems == null || suggestedItems.isEmpty()) {
            rich.append("📷 Chưa nhận diện được nguyên liệu rõ ràng từ ảnh. Bạn hãy bật thêm đèn và chụp gần hơn từng ngăn nhé!");
        } else {
            rich.append("🥬 Mình nhận thấy trong ảnh có **").append(suggestedItems.size()).append(" thực phẩm**:\n\n");
            for (Map<String, Object> item : suggestedItems) {
                String fs = String.valueOf(item.getOrDefault("freshnessStatus", "tuoi"));
                String tag = "hong".equals(fs)
                        ? " *[Có dấu hiệu hỏng - không nên dùng]*"
                        : ("sap_hong".equals(fs) ? " *[Sắp hỏng - nên dùng ngay]*" : "");
                rich.append("• **").append(item.get("name")).append("** (")
                        .append(trimQty(item.get("quantity"))).append(" ").append(item.get("unit")).append(")")
                        .append(tag).append("\n");
            }
            rich.append("\n💡 Bạn có thể hỏi mình cách nấu ngay với những nguyên liệu còn tươi ngon trên!");
        }

        UUID actionId = null;
        if (actionPreview != null && actionPreview.get("id") != null) {
            try { actionId = UUID.fromString(actionPreview.get("id").toString()); } catch (Exception ignored) { }
        }
        TinNhanHoiThoaiAi aMsg = new TinNhanHoiThoaiAi();
        aMsg.setSessionId(session.getId());
        aMsg.setRole("assistant");
        aMsg.setIntent(AiIntent.FIND_RECIPES_BY_INGREDIENTS.name());
        aMsg.setContent(GeminiVisionService.cleanAiChatText(rich.toString()));
        aMsg.setRichContent(GeminiVisionService.formatRichAiChatText(rich.toString()));
        aMsg.setActionId(actionId);
        try {
            Map<String, Object> meta = new LinkedHashMap<>();
            meta.put("conversationId", session.getId().toString());
            meta.put("messageType", "TEXT");
            if (modelUsed != null) meta.put("model", modelUsed);
            aMsg.setMetadataJson(objectMapper.writeValueAsString(meta));
        } catch (Exception ignored) { }
        messageRepo.save(aMsg);

        List<String> edibleNames = suggestedItems == null ? List.of() : suggestedItems.stream()
                .filter(i -> Boolean.TRUE.equals(i.get("edible")))
                .map(i -> String.valueOf(i.get("name")))
                .toList();
        if (!edibleNames.isEmpty()) {
            Map<String, Object> workingCtx = parseJsonMap(session.getWorkingContextJson());
            workingCtx.put("lastScannedIngredients", edibleNames);
            try {
                session.setWorkingContextJson(objectMapper.writeValueAsString(workingCtx));
                sessionRepo.save(session);
            } catch (Exception ignored) { }
        }
        return session.getId();
    }

    /** Tạo bản nháp bài đăng cộng đồng kèm ảnh (không tự đăng khi chưa xác nhận). */
    @Transactional
    public Map<String, Object> draftCommunityPost(
            UUID accountId,
            String description,
            String dishName,
            String imageUrl,
            String privacy
    ) {
        Map<String, Object> clientCtx = new LinkedHashMap<>();
        if (dishName != null) clientCtx.put("dishName", dishName);
        if (imageUrl != null) clientCtx.put("imageUrl", imageUrl);
        if (privacy != null) clientCtx.put("privacy", privacy);
        HubTurnResult res = handleCommunityPostDraft(accountId, null,
                (description == null || description.isBlank() ? ("Chia sẻ món " + (dishName != null ? dishName : "ngon hôm nay")) : description),
                clientCtx);
        return Map.of(
                "reply", res.plainReply(),
                "richReply", res.richReply(),
                "actionPreview", res.actionPreview()
        );
    }

    public List<Map<String, Object>> listConversations(UUID accountId) {
        return sessionRepo.findByAccountIdOrderByUpdatedAtDesc(accountId).stream()
                .map(s -> {
                    List<TinNhanHoiThoaiAi> sessionMsgs = messageRepo.findBySessionIdOrderByCreatedAtAsc(s.getId());
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", s.getId().toString());
                    m.put("conversationId", s.getId().toString());
                    m.put("title", s.getTitle());
                    m.put("messageCount", sessionMsgs.size());
                    m.put("updatedAt", s.getUpdatedAt() != null ? s.getUpdatedAt().toString() : null);
                    return m;
                }).toList();
    }

    public List<Map<String, Object>> getConversationMessages(UUID accountId, UUID sessionId) {
        PhienHoiThoaiAi s = sessionRepo.findByIdAndAccountId(sessionId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy phiên trò chuyện."));
        return messageRepo.findBySessionIdOrderByCreatedAtAsc(s.getId()).stream()
                .map(m -> {
                    Map<String, Object> meta = parseJsonMap(m.getMetadataJson());
                    Map<String, Object> dto = new LinkedHashMap<>();
                    dto.put("id", m.getId().toString());
                    dto.put("messageId", m.getId().toString());
                    dto.put("conversationId", s.getId().toString());
                    dto.put("role", m.getRole());
                    dto.put("intent", m.getIntent());
                    dto.put("messageType", meta.getOrDefault("messageType", "TEXT"));
                    dto.put("content", m.getContent());
                    dto.put("richContent", m.getRichContent() != null ? m.getRichContent() : m.getContent());
                    dto.put("actionId", m.getActionId() != null ? m.getActionId().toString() : null);
                    if (m.getActionId() != null) {
                        Map<String, Object> actionDto = actionPreviewService.findOptionalActionDto(accountId, m.getActionId());
                        if (actionDto != null) dto.put("actionPreview", actionDto);
                    }
                    if (meta.get("imageAttachments") instanceof List<?> imgs) {
                        dto.put("imageAttachments", imgs);
                    }
                    if (!meta.isEmpty()) dto.put("metadata", meta);
                    dto.put("createdAt", m.getCreatedAt() != null ? m.getCreatedAt().toString() : null);
                    return dto;
                }).toList();
    }

    @Transactional
    public void deleteConversation(UUID accountId, UUID sessionId) {
        PhienHoiThoaiAi s = sessionRepo.findByIdAndAccountId(sessionId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy phiên trò chuyện."));
        sessionRepo.delete(s);
    }

    // ------------------------------------------------------------------ Intent Handlers

    private HubTurnResult handleBmiIntent(
            UUID accountId,
            UUID sessionId,
            String message,
            AuthoritativeUserContext ctx
    ) {
        Double weightKg = extractWeightKg(message);
        Double heightCm = extractHeightCm(message);

        if (weightKg == null && heightCm == null) {
            if (ctx.healthProfile() == null) {
                String text = "📏 Để mình tính chỉ số **BMI** chuẩn xác cho bạn, hãy nhắn giúp mình **chiều cao và cân nặng** nhé (ví dụ: *\"Mình cao 1m70, nặng 75kg\"*)!";
                return simpleRichResult(text, "backend_logic",
                        List.of("Mình cao 1m70, nặng 65kg", "Cập nhật hồ sơ sức khỏe"));
            }
            HoSoSucKhoe h = ctx.healthProfile();
            BmiEvaluationDto eval = healthService.evaluateBmi(h.getWeightKg().doubleValue(), h.getHeightCm().doubleValue(), h.getAge());
            String rich = "📊 **Chỉ số BMI hiện tại của bạn:** **" + eval.bmi() + "** (" + eval.categoryLabel() + ")\n"
                    + "• Chiều cao: **" + h.getHeightCm() + " cm** • Cân nặng: **" + h.getWeightKg() + " kg**\n"
                    + "• Mức calo mục tiêu tham khảo: **" + ctx.dailyGoal().dailyCalories() + " kcal/ngày**\n\n"
                    + "💡 **Gợi ý:** " + eval.guidance() + "\n"
                    + "⚠️ " + eval.medicalDisclaimer();
            Map<String, Object> bmiCard = buildBmiCard(eval, h.getHeightCm().doubleValue(), h.getWeightKg().doubleValue(), ctx.dailyGoal());
            return new HubTurnResult(
                    GeminiVisionService.cleanAiChatText(rich),
                    GeminiVisionService.formatRichAiChatText(rich),
                    "backend_logic", null, "BMIResultCard", List.of(bmiCard), null, null,
                    List.of("Lập thực đơn phù hợp BMI của mình", "Hôm nay mình đã nạp bao nhiêu calo?", "Gợi ý món ăn lành mạnh"));
        }

        if (weightKg == null || heightCm == null) {
            String missing = weightKg == null ? "cân nặng (kg)" : "chiều cao (cm hoặc 1mXX)";
            String text = "📏 Mình cần thêm thông tin **" + missing + "** để tính BMI chính xác (BMI = Cân nặng / Chiều cao²). Bạn bổ sung giúp mình nhé!";
            return simpleRichResult(text, "backend_logic",
                    List.of("Mình cao 1m70, nặng 65kg", "Mình cao 1m60, nặng 52kg"));
        }

        if (heightCm < 50 || heightCm > 250 || weightKg < 10 || weightKg > 350) {
            String text = "⚠️ Giá trị **chiều cao (" + heightCm + " cm)** hoặc **cân nặng (" + weightKg + " kg)** chưa nằm trong ngưỡng hợp lệ. Bạn kiểm tra và nhập lại giúp mình nhé!";
            return simpleRichResult(text, "backend_logic", List.of("Mình cao 1m70, nặng 70kg"));
        }

        int age = ctx.healthProfile() != null ? ctx.healthProfile().getAge() : 25;
        BmiEvaluationDto eval = healthService.evaluateBmi(weightKg, heightCm, age);

        Map<String, Object> actionPayload = new LinkedHashMap<>();
        actionPayload.put("heightCm", heightCm);
        actionPayload.put("weightKg", weightKg);
        actionPayload.put("age", age);
        actionPayload.put("bmi", eval.bmi());
        actionPayload.put("categoryLabel", eval.categoryLabel());
        actionPayload.put("adultClassificationApplicable", eval.adultClassificationApplicable());
        actionPayload.put("minHealthyWeightKg", eval.minHealthyWeightKg());
        actionPayload.put("maxHealthyWeightKg", eval.maxHealthyWeightKg());
        actionPayload.put("note", "Cập nhật qua SmartCook AI");

        HanhDongAiChoXacNhan staged = actionPreviewService.stageAction(
                accountId, sessionId, AiActionPreviewService.ACTION_SAVE_BMI_PROFILE,
                "Lưu chỉ số BMI " + eval.bmi() + " (" + eval.categoryLabel() + ")",
                "Chiều cao " + Math.round(heightCm) + " cm • Cân nặng " + weightKg + " kg • Bấm Lưu để cập nhật Hồ sơ sức khỏe.",
                actionPayload
        );

        StringBuilder rich = new StringBuilder();
        rich.append("⚖️ **Kết quả tính BMI:** **").append(eval.bmi()).append("** — **").append(eval.categoryLabel()).append("**\n");
        rich.append("• Công thức chuẩn: ").append(weightKg).append(" kg / (")
                .append(String.format(Locale.US, "%.2f", heightCm / 100.0)).append(" m)²\n");
        if (eval.minHealthyWeightKg() != null && eval.maxHealthyWeightKg() != null) {
            rich.append("• Khoảng cân nặng tham khảo khỏe mạnh: **")
                    .append(eval.minHealthyWeightKg()).append(" – ").append(eval.maxHealthyWeightKg()).append(" kg**\n");
        }
        rich.append("\n💡 **Nhận định:** ").append(eval.guidance()).append("\n");
        rich.append("⚠️ *Lưu ý:* ").append(eval.medicalDisclaimer()).append("\n");
        rich.append("👇 Bạn có muốn lưu số đo này vào **Hồ sơ sức khỏe** không? (Chỉ lưu khi bạn xác nhận!)");

        Map<String, Object> bmiCard = buildBmiCard(eval, heightCm, weightKg, ctx.dailyGoal());
        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich.toString()),
                GeminiVisionService.formatRichAiChatText(rich.toString()),
                "backend_logic", null, "BMIResultCard", List.of(bmiCard), actionPreviewService.toDto(staged), null,
                List.of("Lập thực đơn lành mạnh phù hợp BMI này", "Mục tiêu dinh dưỡng hôm nay của mình?"));
    }

    private HubTurnResult handleFindByIngredients(
            UUID accountId,
            UUID sessionId,
            String message,
            AuthoritativeUserContext ctx,
            Map<String, Object> workingCtx
    ) {
        List<String> mentionedIngredients = extractIngredientNamesFromText(message);
        boolean askFridge = PromptSanitizer.normalizeAscii(message).contains("tu lanh");
        Set<String> availablePool = new LinkedHashSet<>(mentionedIngredients);
        if (askFridge || availablePool.isEmpty()) {
            for (NguyenLieuTuLanh f : ctx.fridgeItems()) {
                availablePool.add(f.getName());
            }
        }

        List<CongThuc> visibleRecipes = filterSafeRecipes(recipeRepo.findAll(), accountId, ctx);
        List<Map<String, Object>> scoredCards = new ArrayList<>();
        CongThuc topRecipe = null;

        for (CongThuc r : visibleRecipes) {
            List<String> matched = new ArrayList<>();
            List<String> missing = new ArrayList<>();
            for (NguyenLieuCongThuc ing : r.getIngredients()) {
                boolean hasIt = availablePool.stream()
                        .anyMatch(av -> FridgeController.matchesIngredientName(av, ing.getName()));
                if (hasIt) {
                    matched.add(ing.getName());
                } else if (!isBasicPantrySeasoning(ing.getName())) {
                    missing.add(ing.getName() + " (" + trimQty(ing.getAmount()) + " " + ing.getUnit() + ")");
                }
            }
            if (matched.isEmpty()) continue;

            int totalIng = Math.max(1, r.getIngredients().size());
            double ratio = (double) matched.size() / totalIng;
            double score = matched.size() * 25.0 + ratio * 100.0 + (r.getMinutes() <= 20 ? 18.0 : 0.0) - missing.size() * 8.0;
            if (!ctx.dislikes().isEmpty() && !DietaryTagClassifier.findConflictingTerms(r, ctx.dislikes()).isEmpty()) {
                score -= 25.0;
            }

            RecipeNutritionSummary nut = recipeNutritionService.calculateForRecipe(r, r.getServings());
            Map<String, Object> card = new LinkedHashMap<>();
            card.put("recipeId", r.getId().toString());
            card.put("name", r.getName());
            card.put("dishName", r.getName());
            card.put("description", r.getDescription());
            card.put("category", r.getCategory());
            card.put("minutes", r.getMinutes());
            card.put("difficulty", r.getDifficulty());
            card.put("servings", r.getServings());
            card.put("cost", r.getCost());
            putSafeRecipeImageFields(card, r);
            card.put("matchedIngredients", matched);
            card.put("missingIngredients", missing);
            card.put("matchPercent", Math.min(100, (int) Math.round(ratio * 100.0)));
            card.put("isAiGenerated", false);
            card.put("aiGenerated", false);
            card.put("caloriesPerServing", nut.matchedIngredientCount() > 0 ? nut.perServing().calories() : null);
            card.put("score", score);
            scoredCards.add(card);
        }

        scoredCards.sort((a, b) -> Double.compare(((Number) b.get("score")).doubleValue(), ((Number) a.get("score")).doubleValue()));
        if (scoredCards.size() > 4) scoredCards = new ArrayList<>(scoredCards.subList(0, 4));

        if (!scoredCards.isEmpty()) {
            topRecipe = recipeRepo.findById(UUID.fromString(scoredCards.get(0).get("recipeId").toString())).orElse(null);
            if (topRecipe != null) {
                workingCtx.put("lastRecipeId", topRecipe.getId().toString());
                workingCtx.put("lastRecipeName", topRecipe.getName());
            }
            recordSuggestedDishes(workingCtx, scoredCards, "Món gợi ý");
        }

        Map<String, Object> actionDto = null;
        if (topRecipe != null) {
            HanhDongAiChoXacNhan staged = actionPreviewService.stageAction(
                    accountId, sessionId, AiActionPreviewService.ACTION_ADD_TO_MEAL_PLAN,
                    "Thêm \"" + topRecipe.getName() + "\" vào Thực đơn hôm nay",
                    "Khẩu phần: " + topRecipe.getServings() + " người • " + topRecipe.getMinutes() + " phút",
                    Map.of(
                            "recipeId", topRecipe.getId().toString(),
                            "dishName", topRecipe.getName(),
                            "dayOrder", Math.max(0, LocalDate.now().getDayOfWeek().getValue() - 1),
                            "mealType", inferDinnerOrMealFromText(message),
                            "servings", topRecipe.getServings()
                    )
            );
            actionDto = actionPreviewService.toDto(staged);
            workingCtx.put("lastActionId", staged.getId().toString());
        }

        if (scoredCards.isEmpty()) {
            // Fallback hỏi Gemini tạo bản nháp gợi ý công thức mới + kiểm tra độc lập bằng AiRecipeValidator
            String ingredientsLabel = availablePool.isEmpty() ? message : String.join(", ", availablePool);
            var aiResult = gemini.generateRecipesWithStatus(
                    ingredientsLabel, null, null, null, List.of(),
                    new ArrayList<>(ctx.allergies()), List.of());
            for (var gr : aiResult.recipes()) {
                var val = vn.smartcook.recipe.AiRecipeValidator.validate(
                        gr, ingredientsLabel, null, new ArrayList<>(ctx.allergies()));
                if (!val.valid()) continue;
                Map<String, Object> card = new LinkedHashMap<>();
                card.put("name", gr.name());
                card.put("dishName", gr.name());
                card.put("description", gr.description());
                card.put("category", gr.category());
                card.put("minutes", gr.prepMinutes() + gr.cookMinutes());
                card.put("difficulty", gr.difficulty());
                card.put("servings", gr.servings());
                card.put("cost", gr.cost());
                card.put("imageUrl", null);
                card.put("thumbnailUrl", null);
                card.put("imageType", null);
                card.put("verificationStatus", "PENDING");
                card.put("recipeSource", "AI_GENERATED");
                card.put("contentVerificationStatus", "AI_UNVERIFIED");
                card.put("isAiDraft", true);
                card.put("isAiGeneratedImage", false);
                card.put("isAiGenerated", true);
                card.put("aiGenerated", true);
                card.put("missingIngredients", List.of());
                scoredCards.add(card);
            }
        }

        StringBuilder rich = new StringBuilder();
        if (scoredCards.isEmpty()) {
            rich.append("🍳 Hiện chưa tìm thấy công thức khớp hoàn toàn trong thư viện từ nguyên liệu bạn nêu. Bạn có thể gõ tên 1–2 nguyên liệu chính (ví dụ: **trứng, cà chua, thịt băm**) để mình gợi ý sát hơn nhé!");
        } else {
            rich.append("🍳 Dựa trên nguyên liệu ").append(availablePool.isEmpty() ? "bạn có" : "**" + String.join(", ", availablePool) + "**")
                    .append(", mình tìm được **").append(scoredCards.size()).append(" món phù hợp** trong thư viện SmartCook:\n\n");
            for (int i = 0; i < scoredCards.size(); i++) {
                Map<String, Object> c = scoredCards.get(i);
                @SuppressWarnings("unchecked")
                List<String> miss = (List<String>) c.get("missingIngredients");
                rich.append(i + 1).append(". **").append(c.get("name")).append("** (⏱️ **")
                        .append(c.get("minutes")).append(" phút** • Khớp **").append(c.get("matchPercent") != null ? c.get("matchPercent") : 85).append("%**)");
                if (Boolean.TRUE.equals(c.get("isAiGenerated"))) {
                    rich.append(" *[Công thức do AI đề xuất]*");
                }
                if (miss != null && !miss.isEmpty()) {
                    rich.append("\n   • Cần mua thêm: ").append(String.join(", ", miss));
                } else {
                    rich.append("\n   • ✅ Đủ nguyên liệu chính để nấu ngay");
                }
                rich.append("\n");
            }
            if (actionDto != null && topRecipe != null) {
                rich.append("\n👇 Bạn có thể bấm xem chi tiết từng món hoặc xác nhận thêm **").append(topRecipe.getName()).append("** vào Thực đơn bên dưới!");
            }
        }

        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich.toString()),
                GeminiVisionService.formatRichAiChatText(rich.toString()),
                "smartcook_db", null, "RecipeCard", scoredCards, actionDto, null,
                List.of("Thêm nguyên liệu còn thiếu vào đi chợ", "Hướng dẫn nấu món đầu tiên", "Gợi ý món khác nhanh hơn"));
    }

    private HubTurnResult handleSearchRecipes(
            UUID accountId,
            UUID sessionId,
            String message,
            AuthoritativeUserContext ctx,
            Map<String, Object> workingCtx
    ) {
        String normMsg = PromptSanitizer.normalizeAscii(message);
        List<CongThuc> visible = filterSafeRecipes(recipeRepo.findAll(), accountId, ctx);
        List<CongThuc> matches = visible.stream()
                .filter(r -> {
                    String rn = PromptSanitizer.normalizeAscii(r.getName());
                    if (normMsg.contains(rn)) return true;
                    for (String tok : normMsg.split("\\s+")) {
                        if (tok.length() >= 3 && !Set.of("tim", "mon", "cong", "thuc", "cho", "minh", "nay", "cach", "nau").contains(tok)
                                && rn.contains(tok)) {
                            return true;
                        }
                    }
                    return false;
                })
                .limit(4)
                .toList();

        if (matches.isEmpty()) {
            return handleFindByIngredients(accountId, sessionId, message, ctx, workingCtx);
        }

        List<Map<String, Object>> cards = new ArrayList<>();
        for (CongThuc r : matches) {
            RecipeNutritionSummary nut = recipeNutritionService.calculateForRecipe(r, r.getServings());
            List<String> missing = new ArrayList<>();
            for (NguyenLieuCongThuc ing : r.getIngredients()) {
                boolean has = ctx.fridgeItems().stream()
                        .anyMatch(f -> FridgeController.matchesIngredientName(f.getName(), ing.getName()));
                if (!has && !isBasicPantrySeasoning(ing.getName())) {
                    missing.add(ing.getName() + " (" + trimQty(ing.getAmount()) + " " + ing.getUnit() + ")");
                }
            }
            Map<String, Object> card = new LinkedHashMap<>();
            card.put("recipeId", r.getId().toString());
            card.put("name", r.getName());
            card.put("dishName", r.getName());
            card.put("description", r.getDescription());
            card.put("category", r.getCategory());
            card.put("minutes", r.getMinutes());
            card.put("difficulty", r.getDifficulty());
            card.put("servings", r.getServings());
            card.put("cost", r.getCost());
            putSafeRecipeImageFields(card, r);
            card.put("matchedIngredients", List.of());
            card.put("missingIngredients", missing);
            card.put("caloriesPerServing", nut.matchedIngredientCount() > 0 ? nut.perServing().calories() : null);
            card.put("isAiGenerated", false);
            card.put("aiGenerated", false);
            cards.add(card);
        }

        CongThuc top = matches.get(0);
        workingCtx.put("lastRecipeId", top.getId().toString());
        workingCtx.put("lastRecipeName", top.getName());
        recordSuggestedDishes(workingCtx, cards, "Món gợi ý");

        HanhDongAiChoXacNhan staged = actionPreviewService.stageAction(
                accountId, sessionId, AiActionPreviewService.ACTION_ADD_TO_MEAL_PLAN,
                "Thêm \"" + top.getName() + "\" vào Thực đơn",
                top.getMinutes() + " phút • " + top.getServings() + " khẩu phần",
                Map.of(
                        "recipeId", top.getId().toString(),
                        "dishName", top.getName(),
                        "dayOrder", Math.max(0, LocalDate.now().getDayOfWeek().getValue() - 1),
                        "mealType", inferDinnerOrMealFromText(message),
                        "servings", top.getServings()
                )
        );
        String rich = "📖 Mình tìm thấy **" + matches.size() + " công thức** phù hợp trong thư viện SmartCook:\n\n"
                + "• Nổi bật nhất: **" + top.getName() + "** (⏱️ **" + top.getMinutes() + " phút** • Độ khó: **" + top.getDifficulty() + "**)\n"
                + "👇 Bạn có thể bấm mở công thức hoặc xác nhận thêm vào Thực đơn nhé!";
        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich),
                GeminiVisionService.formatRichAiChatText(rich),
                "smartcook_db", null, "RecipeCard", cards, actionPreviewService.toDto(staged), null,
                List.of("Hướng dẫn nấu món " + top.getName(), "Thêm nguyên liệu thiếu vào đi chợ", "Tìm món tương tự"));
    }

    private HubTurnResult handleMealPlanIntent(
            UUID accountId,
            UUID sessionId,
            String message,
            AiIntent intent,
            AuthoritativeUserContext ctx,
            Map<String, Object> workingCtx
    ) {
        String norm = PromptSanitizer.normalizeAscii(message);
        // Nếu người dùng nói "thêm món đó vào lịch/thực đơn"
        if (intent == AiIntent.MODIFY_MEAL_PLAN && (norm.contains("them mon") || norm.contains("mon nay") || norm.contains("mon do"))
                && workingCtx.get("lastRecipeId") != null) {
            UUID rid = UUID.fromString(workingCtx.get("lastRecipeId").toString());
            String rName = String.valueOf(workingCtx.getOrDefault("lastRecipeName", "Món ăn"));
            HanhDongAiChoXacNhan staged = actionPreviewService.stageAction(
                    accountId, sessionId, AiActionPreviewService.ACTION_ADD_TO_MEAL_PLAN,
                    "Thêm \"" + rName + "\" vào Thực đơn",
                    "Bấm Xác nhận để cập nhật lịch ăn uống cá nhân của bạn.",
                    Map.of(
                            "recipeId", rid.toString(),
                            "dishName", rName,
                            "dayOrder", extractDayOrder(norm),
                            "mealType", inferDinnerOrMealFromText(message),
                            "servings", 2
                    )
            );
            String rich = "📅 Mình đã chuẩn bị thao tác thêm món **" + rName + "** vào **Thực đơn** cho bạn.\n👇 Kiểm tra ngày/bữa và bấm **Xác nhận** bên dưới nhé!";
            return new HubTurnResult(
                    GeminiVisionService.cleanAiChatText(rich),
                    GeminiVisionService.formatRichAiChatText(rich),
                    "backend_logic", null, "MealPlanSlotPreview", List.of(), actionPreviewService.toDto(staged), null,
                    List.of("Tạo danh sách đi chợ từ thực đơn", "Đổi sang bữa tối"));
        }

        boolean explicitMultiDay = norm.contains("tuan") || Pattern.compile("\\b[2-7]\\s*ngay\\b").matcher(norm).find();
        boolean activeOrBalanceFocus = norm.contains("van dong")
                || norm.contains("tap luyen")
                || norm.contains("the thao")
                || norm.contains("can bang dinh duong")
                || intent == AiIntent.CREATE_PERSONALIZED_DIET_PLAN;
        int defaultDays = (explicitMultiDay || norm.contains("lap thuc don")) ? 7 : (activeOrBalanceFocus ? 1 : 7);
        int days = extractDaysCount(norm, norm.contains("hom nay") || norm.contains("1 ngay") ? 1 : defaultDays);
        int defaultMeals = (days == 1 && activeOrBalanceFocus) ? 4 : 3;
        int members = extractMembersCount(norm, ctx.healthProfile() != null ? 1 : 2);
        int meals = extractMealsPerDay(norm, defaultMeals);
        boolean healthy = norm.contains("lanh manh") || norm.contains("healthy") || norm.contains("giam can")
                || activeOrBalanceFocus || intent == AiIntent.CREATE_PERSONALIZED_DIET_PLAN;

        PlanGenerationRequest genReq = new PlanGenerationRequest(
                days == 1 && activeOrBalanceFocus
                        ? "Thực đơn cân bằng dinh dưỡng cho người năng động"
                        : ("Thực đơn " + days + " ngày (" + members + " người)"),
                days == 1 ? "day" : "week",
                days, meals, members, null, null,
                true, norm.contains("tiet kiem"), true,
                healthy ? "it_dau" : null, "Việt Nam", healthy, null
        );
        Map<String, Object> draftPlan = mealPlanService.generateDraftPlan(accountId, genReq);
        enrichDraftPlanSlots(draftPlan);

        @SuppressWarnings("unchecked")
        List<Map<String, Object>> allSlots = (List<Map<String, Object>>) draftPlan.getOrDefault("slots", List.of());
        List<Map<String, Object>> dayZeroSlots = allSlots.stream()
                .filter(s -> ((s.get("dayOrder") instanceof Number n) ? n.intValue() : 0) == 0)
                .toList();
        if (!dayZeroSlots.isEmpty()) {
            recordSuggestedDishes(workingCtx, dayZeroSlots, null);
        }

        HanhDongAiChoXacNhan staged = actionPreviewService.stageAction(
                accountId, sessionId, AiActionPreviewService.ACTION_SAVE_MEAL_PLAN,
                "Lưu " + draftPlan.get("title"),
                days + " ngày × " + meals + " bữa • Dự tính " + formatMoney(draftPlan.get("totalCost")),
                draftPlan
        );
        workingCtx.put("lastActionId", staged.getId().toString());
        workingCtx.put("lastDraftPlan", draftPlan);

        StringBuilder rich = new StringBuilder();
        rich.append("🗓️ Mình đã thiết kế sẵn **").append(draftPlan.get("title")).append("** gồm **")
                .append(meals).append(" bữa").append(days > 1 ? ("/ngày trong " + days + " ngày") : " cân đối trong ngày").append("**")
                .append(healthy ? ", ưu tiên **đạm nạc, tinh bột chậm và rau xanh ít dầu mỡ**" : "");
        if (!ctx.allergies().isEmpty()) {
            rich.append(", loại trừ hoàn toàn nguyên liệu dị ứng (**").append(String.join(", ", ctx.allergies())).append("**)");
        }
        rich.append(".\n\n");

        if (ctx.healthProfile() != null) {
            HoSoSucKhoe h = ctx.healthProfile();
            BmiEvaluationDto eval = healthService.evaluateBmi(
                    h.getWeightKg().doubleValue(), h.getHeightCm().doubleValue(), h.getAge());
            rich.append("📊 **Căn cứ hồ sơ sức khỏe của bạn:** BMI **").append(eval.bmi()).append("** (")
                    .append(eval.categoryLabel()).append(") • Mức tham khảo **")
                    .append(ctx.dailyGoal().dailyCalories()).append(" kcal/ngày**.\n\n");
        } else {
            rich.append("ℹ️ **Lưu ý cá nhân hóa:** Bạn chưa cập nhật chiều cao, cân nặng (BMI) trong Hồ sơ sức khỏe nên mình chưa ước đoán số kg hay mức calo riêng — thực đơn dưới đây cân đối theo chuẩn **năng lượng & phục hồi cơ cho người hay vận động**. Bạn có thể cập nhật BMI để tối ưu sát hơn nhé!\n\n");
        }

        List<Map<String, Object>> summarySlots = dayZeroSlots.isEmpty() ? allSlots : dayZeroSlots;
        for (Map<String, Object> s : summarySlots.stream().limit(6).toList()) {
            String ml = String.valueOf(s.getOrDefault("mealLabel", "Bữa ăn"));
            String dn = String.valueOf(s.getOrDefault("dishName", "Món ăn"));
            Object mins = s.getOrDefault("minutes", 20);
            Object kcal = s.getOrDefault("estimatedCalories", 400);
            boolean verified = "VERIFIED".equalsIgnoreCase(String.valueOf(s.get("verificationStatus")))
                    && isSafeDisplayImageUrl(s.get("imageUrl"));
            rich.append("• **").append(ml).append(":** **").append(dn).append("** (⏱️ ")
                    .append(mins).append(" phút • ~").append(kcal).append(" kcal")
                    .append(verified ? "" : " • *Chưa có ảnh xác thực*").append(")\n");
        }

        rich.append("\n💡 **Lưu ý cân bằng dinh dưỡng:** Đủ 3 nhóm chất (**Tinh bột – Đạm – Chất béo tốt**), bổ sung chất xơ từ rau củ và uống đủ nước trong ngày.\n");
        rich.append("📸 Bạn có thể hỏi *\"Có hình mấy món đó không?\"*, *\"Hướng dẫn món thứ hai\"*, hoặc bấm **Lưu Thực Đơn** bên dưới!");

        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich.toString()),
                GeminiVisionService.formatRichAiChatText(rich.toString()),
                "smartcook_planner", null, "MealPlanPreview", List.of(draftPlan), actionPreviewService.toDto(staged), null,
                List.of("Có hình mấy món đó không?", "Hướng dẫn nấu món thứ hai", "Tạo danh sách đi chợ"));
    }

    private HubTurnResult handleShoppingIntent(
            UUID accountId,
            UUID sessionId,
            String message,
            AuthoritativeUserContext ctx,
            Map<String, Object> workingCtx
    ) {
        String norm = PromptSanitizer.normalizeAscii(message);
        List<ShoppingController.SmartIngredientInput> collected = new ArrayList<>();

        // 1. Lấy từ thực đơn vừa tạo / đang dùng nếu người dùng yêu cầu tổng hợp từ thực đơn
        if (norm.contains("thuc don") || norm.contains("ke hoach") || norm.contains("menu")) {
            @SuppressWarnings("unchecked")
            Map<String, Object> planSource = workingCtx.get("lastDraftPlan") instanceof Map<?, ?> m
                    ? (Map<String, Object>) m
                    : (ctx.activePlan() != null && Boolean.TRUE.equals(ctx.activePlan().get("hasPlan"))
                            ? (Map<String, Object>) ctx.activePlan().get("plan") : null);
            if (planSource != null && planSource.get("slots") instanceof List<?> slots) {
                for (Object so : slots) {
                    if (!(so instanceof Map<?, ?> sm)) continue;
                    if (sm.get("ingredients") instanceof List<?> ings) {
                        for (Object io : ings) {
                            if (!(io instanceof Map<?, ?> im)) continue;
                            String iName = String.valueOf(im.get("name"));
                            double amt = im.get("amount") instanceof Number n ? n.doubleValue() : 1.0;
                            String unit = im.get("unit") != null ? im.get("unit").toString() : "phần";
                            collected.add(new ShoppingController.SmartIngredientInput(
                                    iName, amt, unit, 0, String.valueOf(planSource.getOrDefault("title", "Thực đơn"))));
                        }
                    }
                }
            }
        }

        // 2. Hoặc parse các món người dùng gõ trực tiếp ("mua 200g thịt bò và 300g thịt bò, có sẵn 100g")
        if (collected.isEmpty()) {
            collected.addAll(parseShoppingInputsFromMessage(message));
        }

        if (collected.isEmpty()) {
            String rich = "🛒 Bạn hãy cho mình biết **món/nguyên liệu muốn mua** (ví dụ: *\"Mua 500g thịt bò, 5 quả trứng\"*) hoặc bảo **\"Tạo danh sách mua sắm từ thực đơn\"**, mình sẽ tự **gộp trùng, quy đổi đơn vị và trừ đồ có sẵn** trong tủ lạnh cho bạn!";
            return simpleRichResult(rich, "backend_logic",
                    List.of("Tạo danh sách mua sắm từ thực đơn hiện tại", "Mua thêm 500g thịt heo, 1 bó rau muống"));
        }

        // Gộp đơn vị xác định bằng Java (tuyệt đối không cộng nhầm g với ml)
        List<Map<String, Object>> mergedPreview = mergeAndSubtractStockDeterministic(collected, ctx.fridgeItems(), message);
        HanhDongAiChoXacNhan staged = actionPreviewService.stageAction(
                accountId, sessionId, AiActionPreviewService.ACTION_ADD_SHOPPING_ITEMS,
                "Thêm " + mergedPreview.size() + " nguyên liệu vào Danh sách đi chợ",
                "Đã gộp nguyên liệu trùng, chuẩn hóa đơn vị & phân loại thực phẩm.",
                Map.of(
                        "deductFridge", true,
                        "replaceSameSource", false,
                        "items", mergedPreview
                )
        );
        workingCtx.put("lastActionId", staged.getId().toString());

        StringBuilder rich = new StringBuilder();
        rich.append("🛒 Mình đã **gộp nguyên liệu & chuẩn hóa đơn vị** cho danh sách đi chợ của bạn:\n\n");
        for (Map<String, Object> item : mergedPreview) {
            rich.append("• **").append(item.get("name")).append("**: **")
                    .append(trimQty(item.get("amount"))).append(" ").append(item.get("unit"))
                    .append("** *(").append(item.get("category")).append(")*\n");
        }
        rich.append("\n👇 Kiểm tra danh sách và bấm **Xác nhận lưu vào Đi chợ** nhé (các món nhập tay cũ của bạn vẫn được giữ nguyên!).");

        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich.toString()),
                GeminiVisionService.formatRichAiChatText(rich.toString()),
                "backend_logic", null, "ShoppingListPreview", mergedPreview, actionPreviewService.toDto(staged), null,
                List.of("Xem tủ lạnh hiện có gì", "Gợi ý thực đơn tuần"));
    }

    private HubTurnResult handleAddNutritionLog(
            UUID accountId,
            UUID sessionId,
            String message,
            AuthoritativeUserContext ctx
    ) {
        String mealType = inferMealTypeFromMessage(message);
        List<Map<String, Object>> extracted = extractEatenFoodsStructured(message);
        if (extracted.isEmpty()) {
            String rich = "🍽️ Để mình ước tính dinh dưỡng và tạo thẻ **Nhật ký ăn uống**, bạn hãy nhắn rõ món đã ăn nhé (ví dụ: *\"Sáng nay mình ăn 1 ổ bánh mì thịt và 1 ly cà phê sữa\"*)!";
            return simpleRichResult(rich, "backend_logic",
                    List.of("Sáng nay ăn 1 ổ bánh mì thịt và 1 ly cà phê sữa", "Trưa nay ăn 1 tô phở bò"));
        }

        List<Map<String, Object>> previewItems = new ArrayList<>();
        MacroValues totalMacros = MacroValues.ZERO;
        for (Map<String, Object> rawFood : extracted) {
            String name = String.valueOf(rawFood.get("dishName")).trim();
            double mult = rawFood.get("servingMultiplier") instanceof Number n && n.doubleValue() > 0 ? n.doubleValue() : 1.0;
            double grams = rawFood.get("weightGrams") instanceof Number n && n.doubleValue() > 0 ? n.doubleValue() : 150.0;

            IngredientNutritionBreakdown br = foodService.evaluateIngredient(
                    new IngredientLookupInput(name, mult, String.valueOf(rawFood.getOrDefault("unit", "phần")), grams, "chin", null));

            boolean isEstimated = true;
            MacroValues macro;
            if (br.hasNutritionData() && br.total() != null && br.matchedFoodName() != null
                    && !name.toLowerCase(Locale.ROOT).contains("bánh mì thịt")
                    && !name.toLowerCase(Locale.ROOT).contains("cà phê")) {
                macro = br.total();
                isEstimated = false;
                grams = br.weightGrams();
            } else {
                macro = estimateCommonVietnameseMeal(name, mult, grams);
                isEstimated = true;
            }
            totalMacros = totalMacros.add(macro);

            Map<String, Object> pm = new LinkedHashMap<>();
            pm.put("dishName", name);
            pm.put("servingMultiplier", mult);
            pm.put("weightGrams", NutritionWorkflowDtos.round1(grams));
            pm.put("calories", macro.calories());
            pm.put("baseCalories", NutritionWorkflowDtos.round1(macro.calories() / mult));
            pm.put("protein", macro.protein());
            pm.put("baseProtein", NutritionWorkflowDtos.round1(macro.protein() / mult));
            pm.put("carb", macro.carb());
            pm.put("baseCarb", NutritionWorkflowDtos.round1(macro.carb() / mult));
            pm.put("fat", macro.fat());
            pm.put("baseFat", NutritionWorkflowDtos.round1(macro.fat() / mult));
            pm.put("fiber", macro.fiber());
            pm.put("baseFiber", NutritionWorkflowDtos.round1(macro.fiber() / mult));
            pm.put("sugar", macro.sugar());
            pm.put("baseSugar", NutritionWorkflowDtos.round1(macro.sugar() / mult));
            pm.put("sodiumMg", macro.sodiumMg());
            pm.put("baseSodiumMg", NutritionWorkflowDtos.round1(macro.sodiumMg() / mult));
            pm.put("estimated", isEstimated);
            pm.put("sourceLabel", isEstimated ? "Ước tính tham khảo theo khẩu phần phổ biến" : "USDA FoodData Central");
            previewItems.add(pm);
        }

        HanhDongAiChoXacNhan staged = actionPreviewService.stageAction(
                accountId, sessionId, AiActionPreviewService.ACTION_SAVE_NUTRITION_LOG,
                "Ghi nhận " + FoodDiaryService.mealLabel(mealType) + " (~" + Math.round(totalMacros.calories()) + " kcal)",
                previewItems.size() + " món ăn • Số liệu ước tính tham khảo, chỉnh sửa & xác nhận để lưu vào Nhật ký.",
                Map.of(
                        "mealDate", LocalDate.now().toString(),
                        "mealType", mealType,
                        "totalCalories", totalMacros.calories(),
                        "estimated", true,
                        "items", previewItems,
                        "note", "Ghi nhận nhanh qua SmartCook AI"
                )
        );

        StringBuilder rich = new StringBuilder();
        rich.append("🥗 Mình đã phân tích **").append(FoodDiaryService.mealLabel(mealType)).append("** của bạn (số liệu *ước tính tham khảo* tính bằng hệ thống SmartCook):\n\n");
        for (Map<String, Object> pm : previewItems) {
            rich.append("• **").append(pm.get("dishName")).append("** (")
                    .append(trimQty(pm.get("servingMultiplier"))).append(" phần): **")
                    .append(Math.round(((Number) pm.get("calories")).doubleValue())).append(" kcal** • Đạm **")
                    .append(pm.get("protein")).append("g** • Carb **")
                    .append(pm.get("carb")).append("g** • Béo **")
                    .append(pm.get("fat")).append("g**\n");
        }
        rich.append("\n🔥 **Tổng bữa ăn (ước tính):** **").append(Math.round(totalMacros.calories())).append(" kcal** (Mục tiêu ngày: ")
                .append(ctx.dailyGoal().dailyCalories()).append(" kcal).\n");
        rich.append("⚠️ *Lưu ý:* Chỉ số dinh dưỡng là ước tính theo khẩu phần tiêu chuẩn nếu chưa cân gram chính xác.\n");
        rich.append("👇 Bạn có thể chỉnh khẩu phần/bữa ăn ngay trên thẻ bên dưới trước khi bấm **Lưu Nhật Ký**!");

        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich.toString()),
                GeminiVisionService.formatRichAiChatText(rich.toString()),
                "backend_logic", null, "NutritionLogPreview", previewItems, actionPreviewService.toDto(staged), null,
                List.of("Thống kê dinh dưỡng hôm nay", "Gợi ý bữa tiếp theo cân bằng calo"));
    }

    private HubTurnResult handleNutritionSummary(AuthoritativeUserContext ctx) {
        MacroValues totals = ctx.todayDiary().get("totals") instanceof MacroValues mv ? mv : MacroValues.ZERO;
        DailyNutritionGoalDto goal = ctx.dailyGoal();
        double rem = Math.max(0.0, goal.dailyCalories() - totals.calories());

        Map<String, Object> summaryCard = new LinkedHashMap<>();
        summaryCard.put("date", LocalDate.now().toString());
        summaryCard.put("consumedCalories", totals.calories());
        summaryCard.put("goalCalories", goal.dailyCalories());
        summaryCard.put("remainingCalories", NutritionWorkflowDtos.round1(rem));
        summaryCard.put("protein", totals.protein());
        summaryCard.put("goalProtein", goal.proteinG());
        summaryCard.put("carb", totals.carb());
        summaryCard.put("goalCarb", goal.carbG());
        summaryCard.put("fat", totals.fat());
        summaryCard.put("goalFat", goal.fatG());
        summaryCard.put("guidanceNote", goal.guidanceNote());

        String rich = "📊 **Tổng hợp dinh dưỡng hôm nay (" + LocalDate.now() + "):**\n\n"
                + "• Năng lượng đã nạp: **" + Math.round(totals.calories()) + " / " + goal.dailyCalories() + " kcal** (Còn lại **" + Math.round(rem) + " kcal**)\n"
                + "• Đạm (Protein): **" + totals.protein() + "g** / " + goal.proteinG() + "g\n"
                + "• Tinh bột (Carb): **" + totals.carb() + "g** / " + goal.carbG() + "g\n"
                + "• Chất béo (Fat): **" + totals.fat() + "g** / " + goal.fatG() + "g\n\n"
                + "💡 " + goal.guidanceNote();

        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich),
                GeminiVisionService.formatRichAiChatText(rich),
                "backend_logic", null, "NutritionSummary", List.of(summaryCard), null, null,
                List.of("Ghi nhận thêm bữa ăn", "Lập thực đơn hôm nay vừa đủ calo"));
    }

    private HubTurnResult handleCookingAssistance(
            UUID accountId,
            UUID sessionId,
            String message,
            AiIntent intent,
            AuthoritativeUserContext ctx,
            Map<String, Object> workingCtx,
            Map<String, Object> clientContext,
            List<Map<String, String>> history
    ) {
        String normMsg = PromptSanitizer.normalizeAscii(message);
        List<Map<String, Object>> suggestedList = getSuggestedDishes(workingCtx);

        // Nếu người dùng hỏi so sánh "món nào dễ nấu hơn?" trong các món vừa đề xuất
        if ((normMsg.contains("mon nao de") || normMsg.contains("de nau hon") || normMsg.contains("mon nao nhanh"))
                && !suggestedList.isEmpty()) {
            return buildCompareSuggestedDishesResult(suggestedList);
        }

        // Giải tham chiếu ngữ cảnh: "món thứ hai", "món cuối", "món đó", hoặc tên món vừa gợi ý
        CongThuc activeRecipe = resolveContextualRecipe(message, clientContext, workingCtx, accountId, ctx);
        String recipeName = activeRecipe != null
                ? activeRecipe.getName()
                : (clientContext != null && clientContext.get("cookingRecipeName") != null
                        ? clientContext.get("cookingRecipeName").toString()
                        : String.valueOf(workingCtx.getOrDefault("lastCookingRecipeName",
                                workingCtx.getOrDefault("lastRecipeName", ""))));
        int currentStep = clientContext != null && clientContext.get("currentStep") instanceof Number n
                ? n.intValue() : 0;
        String stepText = clientContext != null && clientContext.get("currentStepText") != null
                ? clientContext.get("currentStepText").toString() : "";

        if (activeRecipe != null) {
            recipeName = activeRecipe.getName();
            workingCtx.put("lastCookingRecipeId", activeRecipe.getId().toString());
            workingCtx.put("lastCookingRecipeName", recipeName);
            workingCtx.put("lastRecipeId", activeRecipe.getId().toString());
            workingCtx.put("lastRecipeName", recipeName);
        }

        // Đặt hẹn giờ nấu trực tiếp nếu phát hiện yêu cầu hẹn giờ (ví dụ: "hẹn giờ 10 phút")
        Integer requestedTimerSeconds = intent == AiIntent.SET_COOKING_TIMER ? extractTimerSeconds(message) : null;
        Map<String, Object> extra = new LinkedHashMap<>();
        if (requestedTimerSeconds != null && requestedTimerSeconds > 0) {
            extra.put("timerSuggestion", Map.of(
                    "seconds", requestedTimerSeconds,
                    "label", "Hẹn giờ nấu " + (recipeName.isEmpty() ? "bếp" : recipeName)
            ));
        }

        Map<String, Object> enrichedCtx = clientContext != null ? new LinkedHashMap<>(clientContext) : new LinkedHashMap<>();
        if (!recipeName.isEmpty()) enrichedCtx.put("cookingRecipeName", recipeName);
        if (currentStep > 0) enrichedCtx.put("currentStep", currentStep);
        if (!stepText.isEmpty()) enrichedCtx.put("currentStepText", stepText);

        String cookingPrompt = message;
        if (activeRecipe != null) {
            StringBuilder groundedSpec = new StringBuilder();
            groundedSpec.append("[Ngữ cảnh món ăn xác thực trong thư viện SmartCook: \"")
                    .append(activeRecipe.getName()).append("\" | Thời gian: ")
                    .append(activeRecipe.getMinutes()).append(" phút | Độ khó: ")
                    .append(activeRecipe.getDifficulty()).append(" | Khẩu phần: ")
                    .append(activeRecipe.getServings()).append(" người");
            if (!activeRecipe.getIngredients().isEmpty()) {
                groundedSpec.append("\nNguyên liệu gốc: ");
                for (int i = 0; i < Math.min(12, activeRecipe.getIngredients().size()); i++) {
                    NguyenLieuCongThuc ing = activeRecipe.getIngredients().get(i);
                    if (i > 0) groundedSpec.append(", ");
                    groundedSpec.append(ing.getName()).append(" (").append(trimQty(ing.getAmount())).append(" ").append(ing.getUnit()).append(")");
                }
            }
            if (!activeRecipe.getSteps().isEmpty()) {
                groundedSpec.append("\nCác bước chế biến gốc: ");
                for (int i = 0; i < activeRecipe.getSteps().size(); i++) {
                    groundedSpec.append("\nBước ").append(i + 1).append(": ").append(activeRecipe.getSteps().get(i).getContent());
                }
            }
            if (currentStep > 0) {
                groundedSpec.append("\nĐang ở Bước ").append(currentStep)
                        .append(!stepText.isEmpty() ? (" (" + stepText + ")") : "");
            }
            groundedSpec.append("\nQUY TẮC AN TOÀN THỰC PHẨM: Nhắc kiểm tra độ chín kỹ với thịt/cá; tránh tuyệt đối nguyên liệu dị ứng của người dùng; nếu hỏi nguyên liệu hay cách làm thì dựa chính xác vào danh sách trên.]\n");
            cookingPrompt = groundedSpec + message;
        } else if (!recipeName.isEmpty()) {
            cookingPrompt = "[Ngữ cảnh Cooking Mode: Đang nấu \"" + recipeName + "\""
                    + (currentStep > 0 ? ", Bước " + currentStep : "")
                    + (!stepText.isEmpty() ? " (" + stepText + ")" : "")
                    + ". QUY TẮC AN TOÀN THỰC PHẨM: Không bao giờ khẳng định thịt/cá đã chín an toàn chỉ nhờ ảnh hay vẻ bề ngoài; với thịt gia cầm/thịt xay nhắc kiểm tra nhiệt độ tâm an toàn >=74°C hoặc hết phần hồng/chín kỹ; nếu món hỏng/ôi thiu có nguy cơ ngộ độc thì cảnh báo bỏ không ăn.]\n"
                    + message;
        } else if (intent == AiIntent.COOKING_TROUBLESHOOTING) {
            cookingPrompt = "[Trợ giúp sự cố bếp: 1. Nhận diện vấn đề, 2. Giải thích nguyên nhân khả dĩ, 3. Đưa giải pháp theo thứ tự ưu tiên, 4. Hỏi thêm nếu thiếu thông tin về lượng nước/món cụ thể, 5. Cảnh báo rõ nếu món cháy khét nặng/hỏng không thể cứu an toàn.]\n"
                    + message;
        }

        Optional<GeminiVisionService.ChatOutcome> live = gemini.chatDetailed(cookingPrompt, enrichedCtx, history);
        String plain;
        String rich;
        String provider;
        String modelUsed = null;
        if (live.isPresent()) {
            plain = live.get().reply();
            rich = live.get().richReply();
            provider = "gemini";
            modelUsed = live.get().modelUsed();
        } else if (activeRecipe != null) {
            rich = buildDbGroundedCookingReply(activeRecipe, normMsg);
            plain = GeminiVisionService.cleanAiChatText(rich);
            rich = GeminiVisionService.formatRichAiChatText(rich);
            provider = "smartcook_db";
        } else {
            AiChatContext.Reply fb = AiChatContext.fallbackReply(message, enrichedCtx);
            plain = fb.answer();
            rich = fb.richAnswer();
            provider = "fallback";
        }

        // Cho phép lưu mẹo nấu ăn hữu ích vào Nhật ký bếp qua Action Preview
        HanhDongAiChoXacNhan tipAction = actionPreviewService.stageAction(
                accountId, sessionId, AiActionPreviewService.ACTION_SAVE_COOKING_TIP,
                "Lưu mẹo bếp" + (recipeName.isEmpty() ? "" : ": " + recipeName),
                "Lưu hướng dẫn xử lý này vào Nhật ký bếp để xem lại sau.",
                Map.of(
                        "dishName", recipeName.isEmpty() ? "Mẹo nấu ăn SmartCook" : recipeName,
                        "tip", plain.length() > 400 ? plain.substring(0, 400) + "..." : plain
                )
        );

        Map<String, Object> stepCard = new LinkedHashMap<>();
        if (activeRecipe != null) {
            stepCard.put("recipeId", activeRecipe.getId().toString());
            stepCard.put("minutes", activeRecipe.getMinutes());
            stepCard.put("difficulty", activeRecipe.getDifficulty());
            stepCard.put("servings", activeRecipe.getServings());
            putSafeRecipeImageFields(stepCard, activeRecipe);
            stepCard.put("steps", activeRecipe.getSteps().stream().map(BuocNau::getContent).toList());
        }
        stepCard.put("recipeName", recipeName.isEmpty() ? "Hướng dẫn nấu ăn & Mẹo bếp" : recipeName);
        stepCard.put("currentStep", currentStep);
        stepCard.put("stepText", stepText);
        if (requestedTimerSeconds != null) stepCard.put("timerSeconds", requestedTimerSeconds);

        return new HubTurnResult(
                plain, rich, provider, modelUsed,
                "CookingStepCard", List.of(stepCard), actionPreviewService.toDto(tipAction), extra,
                activeRecipe != null
                        ? List.of("Xem hình món " + activeRecipe.getName(), "Đặt hẹn giờ 10 phút", "Thay thế nguyên liệu nếu thiếu")
                        : List.of("Đặt hẹn giờ 10 phút", "Thay thế nguyên liệu nếu thiếu", "Lưu mẹo này"));
    }

    private HubTurnResult handleShowDishImages(
            UUID accountId,
            String message,
            AuthoritativeUserContext ctx,
            Map<String, Object> workingCtx,
            List<Map<String, String>> history
    ) {
        String normMsg = PromptSanitizer.normalizeAscii(message);
        List<CongThuc> visible = filterSafeRecipes(recipeRepo.findAll(), accountId, ctx);
        List<Map<String, Object>> targets = new ArrayList<>();

        // 1. Nếu chỉ định rõ thứ tự ("món thứ hai", "món đầu", "món cuối") trong danh sách vừa đề xuất
        Map<String, Object> ordinalPick = resolveOrdinalEntry(normMsg, getSuggestedDishes(workingCtx));
        if (ordinalPick != null) {
            targets.add(ordinalPick);
        }

        // 2. Nếu không chỉ định 1 món lẻ, kiểm tra xem câu hỏi có nhắc "mấy món đó", "các món", "từng món", hoặc toàn bộ thực đơn vừa gợi ý
        if (targets.isEmpty() && !getSuggestedDishes(workingCtx).isEmpty()) {
            boolean askingPreviousList = normMsg.contains("may mon")
                    || normMsg.contains("cac mon")
                    || normMsg.contains("tung mon")
                    || normMsg.contains("mon do")
                    || normMsg.contains("mon nay")
                    || normMsg.contains("vua de xuat")
                    || normMsg.contains("vua goi y")
                    || normMsg.contains("thanh pham")
                    || normMsg.contains("thuc don");
            if (askingPreviousList) {
                targets.addAll(getSuggestedDishes(workingCtx));
            }
        }

        // 3. Nếu người dùng nêu tên món cụ thể ("hình món phở bò", "ảnh trứng chiên") -> tìm đúng trong ngữ cảnh hoặc DB
        if (targets.isEmpty()) {
            for (Map<String, Object> entry : getSuggestedDishes(workingCtx)) {
                String dn = PromptSanitizer.normalizeAscii(String.valueOf(entry.getOrDefault("dishName", "")));
                if (!dn.isEmpty() && (normMsg.contains(dn) || tokenOverlapCount(normMsg, dn) >= 2)) {
                    targets.add(entry);
                }
            }
        }
        if (targets.isEmpty()) {
            for (CongThuc r : visible) {
                String rn = PromptSanitizer.normalizeAscii(r.getName());
                if (normMsg.contains(rn) || tokenOverlapCount(normMsg, rn) >= 2) {
                    targets.add(toSuggestedEntry(targets.size() + 1, r, null, r.getCategory(), null, null));
                    if (targets.size() >= 6) break;
                }
            }
        }

        // 4. Fallback: quét 2 tin nhắn AI gần nhất nếu workingCtx chưa kịp lưu danh sách món
        if (targets.isEmpty() && history != null) {
            List<String> aiTexts = history.stream()
                    .filter(h -> !"user".equalsIgnoreCase(h.get("role")))
                    .map(h -> PromptSanitizer.normalizeAscii(h.get("text")))
                    .toList();
            for (int idx = aiTexts.size() - 1; idx >= 0 && targets.isEmpty(); idx--) {
                String aiT = aiTexts.get(idx);
                for (CongThuc r : visible) {
                    String rn = PromptSanitizer.normalizeAscii(r.getName());
                    if (!rn.isEmpty() && aiT.contains(rn)) {
                        targets.add(toSuggestedEntry(targets.size() + 1, r, null, r.getCategory(), null, null));
                        if (targets.size() >= 6) break;
                    }
                }
            }
        }

        if (targets.isEmpty()) {
            String askReply = "📸 Mình chưa thấy danh sách món ăn cụ thể nào ở lượt vừa rồi. Bạn muốn xem hình ảnh món nào (ví dụ: *\"Cho xem hình Phở bò\"* hoặc bảo mình *\"Đề xuất thực đơn cân bằng dinh dưỡng\"* trước nhé)?";
            return simpleRichResult(askReply, "smartcook_images",
                    List.of("Đề xuất thực đơn cân bằng dinh dưỡng", "Tìm món từ nguyên liệu trong tủ lạnh"));
        }

        List<Map<String, Object>> imageCards = new ArrayList<>();
        int verifiedCount = 0;
        int curationAttempts = 0;
        for (Map<String, Object> entry : targets.stream().limit(8).toList()) {
            CongThuc recipe = null;
            if (entry.get("recipeId") != null) {
                try {
                    recipe = recipeRepo.findById(UUID.fromString(entry.get("recipeId").toString())).orElse(null);
                } catch (Exception ignored) { }
            }
            if (recipe == null && entry.get("dishName") != null) {
                String wantedName = PromptSanitizer.normalizeAscii(entry.get("dishName").toString());
                recipe = visible.stream()
                        .filter(r -> PromptSanitizer.normalizeAscii(r.getName()).equals(wantedName))
                        .findFirst().orElse(null);
            }

            if (recipe != null
                    && !"VERIFIED".equalsIgnoreCase(recipe.getVerificationStatus())
                    && imageCurationService != null
                    && curationAttempts < 3) {
                curationAttempts++;
                try {
                    imageCurationService.curateRecipeImage(recipe, false, false);
                    recipe = recipeRepo.findById(recipe.getId()).orElse(recipe);
                } catch (Exception ignored) { }
            }

            Map<String, Object> card = buildVerifiedDishImageCard(entry, recipe);
            if ("VERIFIED".equalsIgnoreCase(String.valueOf(card.get("verificationStatus")))
                    && isSafeDisplayImageUrl(card.get("imageUrl"))) {
                verifiedCount++;
            }
            imageCards.add(card);
        }

        recordSuggestedDishes(workingCtx, imageCards, null);

        // Tạo phản hồi rõ ràng theo từng bữa/nhóm món (trung thực nếu có món chưa có ảnh xác thực)
        Map<String, List<Map<String, Object>>> grouped = new LinkedHashMap<>();
        for (Map<String, Object> card : imageCards) {
            String mealLabel = String.valueOf(card.getOrDefault("mealLabel", "Món ăn đề xuất"));
            grouped.computeIfAbsent(mealLabel, k -> new ArrayList<>()).add(card);
        }

        StringBuilder rich = new StringBuilder();
        rich.append("🖼️ Dưới đây là **hình ảnh thực tế của ").append(imageCards.size()).append(" món ăn** vừa đề xuất");
        if (verifiedCount < imageCards.size()) {
            rich.append(" (có **").append(verifiedCount).append("/").append(imageCards.size())
                    .append("** món đã có ảnh xác thực từ thư viện SmartCook; các món còn lại được giữ trạng thái *Chưa có hình ảnh xác thực* để tránh hiển thị sai món)");
        }
        rich.append(":\n\n");

        grouped.forEach((mealLabel, list) -> {
            rich.append("🍽️ **").append(mealLabel).append(":**\n");
            for (Map<String, Object> c : list) {
                boolean ok = "VERIFIED".equalsIgnoreCase(String.valueOf(c.get("verificationStatus")))
                        && isSafeDisplayImageUrl(c.get("imageUrl"));
                rich.append("• **").append(c.get("dishName")).append("**")
                        .append(ok ? " ✅ *(Đã xác thực)*" : " ⚠️ *Chưa có hình ảnh xác thực cho món ăn này*")
                        .append("\n");
            }
        });
        rich.append("\n👇 Bạn có thể chạm vào ảnh món để xem công thức hoặc hỏi *\"Hướng dẫn mình làm món thứ hai\"* nhé!");

        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich.toString()),
                GeminiVisionService.formatRichAiChatText(rich.toString()),
                "smartcook_images", null, "DishImagesCard", imageCards, null, null,
                List.of("Hướng dẫn làm món thứ hai", "Món nào dễ nấu hơn?", "Lưu thực đơn này"));
    }

    private HubTurnResult handleImageChatTurn(
            UUID accountId,
            String cleanMessage,
            List<String> safeImages,
            AuthoritativeUserContext ctx,
            Map<String, Object> workingCtx,
            List<Map<String, String>> recentHistory
    ) {
        String primaryUrl = safeImages.get(0);
        byte[] imageBytes = resolveLocalAiChatImageBytes(primaryUrl);
        if (imageBytes == null || imageBytes.length == 0) {
            String missingReply = "⚠️ Không đọc được dữ liệu hình ảnh vừa tải lên máy chủ. Bạn vui lòng chọn hoặc chụp lại ảnh rồi gửi thử nhé!";
            return simpleRichResult(missingReply, "backend_logic",
                    List.of("Thử gửi lại ảnh món ăn", "Hôm nay nấu gì?"));
        }
        if (!properties.isReady()) {
            String offlineReply = "📸 Mình đã lưu hình ảnh bạn gửi trong lịch sử hội thoại, nhưng hệ thống AI Vision trên Backend chưa được cấu hình (`AI_API_KEY`). Hãy bật AI Key để mình nhận diện và tư vấn trực tiếp từ ảnh của bạn nhé!";
            return simpleRichResult(offlineReply, "fallback",
                    List.of("Gợi ý món từ nguyên liệu", "Hôm nay nấu gì?"));
        }

        Map<String, Object> compactCtx = buildCompactContextForGemini(ctx);
        String mime = guessMimeFromUrl(primaryUrl);
        Optional<GeminiVisionService.ChatOutcome> outcomeOpt =
                gemini.chatWithImageDetailed(cleanMessage, imageBytes, mime, compactCtx, recentHistory);

        if (outcomeOpt.isPresent()) {
            var outcome = outcomeOpt.get();
            List<Map<String, Object>> matchedCards = new ArrayList<>();
            List<CongThuc> visible = filterSafeRecipes(recipeRepo.findAll(), accountId, ctx);
            String normReply = PromptSanitizer.normalizeAscii(outcome.reply() + " " + cleanMessage);
            for (CongThuc r : visible) {
                String rn = PromptSanitizer.normalizeAscii(r.getName());
                if (!rn.isEmpty() && normReply.contains(rn)) {
                    Map<String, Object> card = buildVerifiedDishImageCard(
                            toSuggestedEntry(matchedCards.size() + 1, r, null, r.getCategory(), null, null), r);
                    card.put("recipeId", r.getId().toString());
                    card.put("name", r.getName());
                    matchedCards.add(card);
                    if (matchedCards.size() >= 3) break;
                }
            }
            if (!matchedCards.isEmpty()) {
                recordSuggestedDishes(workingCtx, matchedCards, "Món liên quan");
            }
            return new HubTurnResult(
                    outcome.reply(),
                    outcome.richReply(),
                    "gemini",
                    outcome.modelUsed(),
                    matchedCards.isEmpty() ? null : "RecipeCard",
                    matchedCards.isEmpty() ? null : matchedCards,
                    null,
                    Map.of("analyzedImageUrl", primaryUrl),
                    List.of("Ước tính calo món trong ảnh", "Hướng dẫn nấu món tương tự", "Thay thế nguyên liệu"));
        }

        String failReply = "📷 Mình đã lưu bức ảnh của bạn vào cuộc trò chuyện, nhưng AI Vision tạm bận chưa phân tích chi tiết được lúc này. Bạn có thể mô tả ngắn tên món hoặc thử lại sau vài giây nhé!";
        return simpleRichResult(failReply, "fallback",
                List.of("Thử phân tích lại", "Tìm món theo nguyên liệu"));
    }

    private HubTurnResult handleLearningAndUnlock(
            String message,
            AiIntent intent,
            AuthoritativeUserContext ctx,
            Map<String, Object> workingCtx
    ) {
        Map<String, Object> overview = ctx.learningOverview();
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> topics = (List<Map<String, Object>>) overview.getOrDefault("topics", List.of());
        LearningAndProgressionService.ProgressionSnapshotDto prog =
                (LearningAndProgressionService.ProgressionSnapshotDto) overview.get("progression");

        if (intent == AiIntent.GENERATE_COOKING_QUIZ) {
            List<Map<String, Object>> qs = learningService.getQuizQuestions(null);
            List<Map<String, Object>> picked = qs.size() > 3 ? qs.subList(0, 3) : qs;
            String rich = "🎓 Mình đã chuẩn bị **Bài kiểm tra kiến thức bếp SmartCook** từ kho bài học thực tế! Hãy trả lời và nộp bài ngay trên thẻ bên dưới — hệ thống sẽ chấm điểm và cập nhật tiến trình mở khóa chủ đề cho bạn.";
            return new HubTurnResult(
                    GeminiVisionService.cleanAiChatText(rich),
                    GeminiVisionService.formatRichAiChatText(rich),
                    "backend_logic", null, "LearningQuizCard", picked, null,
                    Map.of("deepLink", "/learning"),
                    List.of("Xem tiến trình học tập", "Kiểm tra điều kiện mở khóa"));
        }

        String norm = PromptSanitizer.normalizeAscii(message);
        Map<String, Object> targetTopic = null;
        for (Map<String, Object> t : topics) {
            String tNorm = PromptSanitizer.normalizeAscii(String.valueOf(t.get("title")));
            if (norm.contains("banh") && tNorm.contains("banh")) { targetTopic = t; break; }
            if (norm.contains("chay") && tNorm.contains("chay")) { targetTopic = t; break; }
            if (norm.contains("dinh duong") && tNorm.contains("dinh duong")) { targetTopic = t; break; }
            if ((norm.contains("au") || norm.contains("vip") || norm.contains("nang cao")) && tNorm.contains("vip")) {
                targetTopic = t; break;
            }
            if (norm.contains("gia dinh") && tNorm.contains("gia dinh")) { targetTopic = t; break; }
            if ((norm.contains("so che") || norm.contains("dao")) && tNorm.contains("so che")) {
                targetTopic = t; break;
            }
        }

        StringBuilder rich = new StringBuilder();
        List<Map<String, Object>> cards = new ArrayList<>();

        if (targetTopic != null) {
            workingCtx.put("lastTopicCode", targetTopic.get("code"));
            boolean unlocked = Boolean.TRUE.equals(targetTopic.get("unlocked"));
            String accessType = String.valueOf(targetTopic.get("accessType"));
            String unlockReason = String.valueOf(targetTopic.get("unlockReason"));

            rich.append(unlocked ? "✅ " : "🔒 ")
                    .append("**Chủ đề: ").append(targetTopic.get("title")).append("** (*")
                    .append("VIP".equals(accessType) ? "Gói VIP" : ("FREE".equals(accessType) ? "Miễn phí" : "Mở khóa điều kiện"))
                    .append("*)\n\n");
            rich.append("• **Trạng thái hiện tại:** ").append(unlocked ? "**Đã mở khóa — Bạn có thể học ngay!**" : "**Chưa mở khóa**").append("\n");
            rich.append("• **Chi tiết điều kiện:** ").append(unlockReason).append("\n");
            if (!unlocked && "VIP".equals(accessType)) {
                rich.append("• **Lưu ý:** Quyền VIP được quản lý và xác thực ở Backend; trợ lý AI không tự cấp VIP giúp bạn.\n");
            } else if (!unlocked && "QUIZ_SCORE".equals(String.valueOf(targetTopic.get("conditionType")))) {
                rich.append("\n💡 **Gợi ý:** Bấm làm ngay **Bài kiểm tra kiến thức** (cần ≥ ")
                        .append(targetTopic.get("conditionValue")).append("/100đ) để mở khóa chủ đề này nhé!");
            }
            cards.add(targetTopic);
            return new HubTurnResult(
                    GeminiVisionService.cleanAiChatText(rich.toString()),
                    GeminiVisionService.formatRichAiChatText(rich.toString()),
                    "backend_logic", null, "TopicUnlockCard", cards, null,
                    Map.of("deepLink", "/learning"),
                    List.of("Làm bài kiểm tra kiến thức", "Xem lộ trình học của mình"));
        }

        String recTopic = (String) overview.get("recommendedTopic");
        String recLesson = (String) overview.get("recommendedLesson");
        rich.append("🎓 **Tiến trình học nấu ăn của bạn:** Cấp **").append(prog != null ? prog.level() : 1)
                .append("** • **").append(prog != null ? prog.exp() : 0).append(" EXP** • Chuỗi **")
                .append(prog != null ? prog.streakDays() : 0).append(" ngày**\n");
        rich.append("• Đã hoàn thành: **").append(prog != null ? prog.completedLessonsCount() : 0)
                .append(" bài học** • **").append(prog != null ? prog.completedRecipesCount() : 0)
                .append(" công thức** • Điểm Quiz cao nhất: **").append(prog != null ? prog.quizBestScore() : 0).append("/100**\n\n");
        if (recLesson != null) {
            rich.append("👉 **Đề xuất bài học tiếp theo:** **").append(recLesson).append("** (thuộc *").append(recTopic).append("*).\n");
        }
        cards.addAll(topics);

        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich.toString()),
                GeminiVisionService.formatRichAiChatText(rich.toString()),
                "backend_logic", null, "LearningSuggestionCard", cards, null,
                Map.of("deepLink", "/learning"),
                List.of("Làm bài kiểm tra nấu ăn", "Tại sao mình chưa mở được chủ đề làm bánh?"));
    }

    private HubTurnResult handleCommunityPostDraft(
            UUID accountId,
            UUID sessionId,
            String message,
            Map<String, Object> clientContext
    ) {
        String dishName = clientContext != null && clientContext.get("dishName") != null
                ? clientContext.get("dishName").toString().trim()
                : "";
        String imageUrl = clientContext != null && clientContext.get("imageUrl") != null
                ? clientContext.get("imageUrl").toString().trim()
                : "";
        String privacy = clientContext != null && "private".equalsIgnoreCase(String.valueOf(clientContext.get("privacy")))
                ? "private" : "public";

        String title = dishName.isEmpty() ? "Chia sẻ món ngon từ gian bếp SmartCook" : ("Thành phẩm hôm nay: " + dishName);
        String bodyText = "Hôm nay mình vào bếp thử làm món " + (dishName.isEmpty() ? "ăn gia đình ấm cúng" : dishName)
                + ". Hương vị hài hòa, cách làm gọn nhẹ dễ áp dụng cho bữa cơm hằng ngày!\n\nMọi người cùng vào bếp thử và chia sẻ bí quyết thêm nhé 🍳✨";
        String hashtags = "#SmartCook #ComNhaViet #ChiaSeMonNgon";
        String postType = "recipe";

        if (properties.isReady()) {
            Map<String, Object> schema = Map.of(
                    "type", "object",
                    "properties", Map.of(
                            "title", Map.of("type", "string"),
                            "dishName", Map.of("type", "string"),
                            "content", Map.of("type", "string"),
                            "hashtags", Map.of("type", "string"),
                            "postType", Map.of("type", "string")
                    ),
                    "required", List.of("title", "dishName", "content", "hashtags")
            );
            String prompt = """
                    Hãy viết một bản nháp bài đăng cộng đồng nấu ăn SmartCook tự nhiên, thân thiện bằng tiếng Việt.
                    Yêu cầu người dùng: %s
                    Tên món (nếu có): %s
                    Quy tắc: Chỉ nói về những gì người dùng mô tả; không bịa chi tiết nguyên liệu không được cung cấp. Trả về JSON {title, dishName, content, hashtags, postType}.
                    """.formatted(message, dishName);
            Optional<JsonNode> opt = gemini.generateStructuredJson(prompt, schema, 900);
            if (opt.isPresent()) {
                JsonNode root = opt.get();
                if (!root.path("title").asText("").isBlank()) title = root.path("title").asText("").trim();
                if (!root.path("dishName").asText("").isBlank()) dishName = root.path("dishName").asText("").trim();
                if (!root.path("content").asText("").isBlank()) bodyText = root.path("content").asText("").trim();
                if (!root.path("hashtags").asText("").isBlank()) hashtags = root.path("hashtags").asText("").trim();
                String pt = root.path("postType").asText("recipe").trim();
                if (Set.of("post", "recipe", "menu", "question").contains(pt)) postType = pt;
            }
        }

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("title", title);
        payload.put("dishName", dishName);
        payload.put("content", bodyText);
        payload.put("hashtags", hashtags);
        payload.put("postType", postType);
        payload.put("privacy", privacy);
        if (!imageUrl.isEmpty()) payload.put("imageUrl", imageUrl);

        HanhDongAiChoXacNhan staged = actionPreviewService.stageAction(
                accountId, sessionId, AiActionPreviewService.ACTION_CREATE_COMMUNITY_POST,
                "Xem trước bài đăng cộng đồng: " + title,
                "Chỉnh sửa nội dung & bấm Đăng bài khi bạn ưng ý (không tự đăng trước khi xác nhận).",
                payload
        );

        String rich = "📸 Mình đã soạn sẵn **bản nháp bài đăng cộng đồng** cho bạn!\n\n"
                + "• **Tiêu đề:** **" + title + "**\n"
                + "• **Hashtag:** " + hashtags + "\n\n"
                + "👇 Bạn hãy xem lại, chỉnh sửa trực tiếp trên thẻ xem trước rồi nhấn **Xác nhận đăng bài** nhé!";

        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich),
                GeminiVisionService.formatRichAiChatText(rich),
                properties.isReady() ? "gemini" : "fallback", null,
                "CommunityPostPreview", List.of(payload), actionPreviewService.toDto(staged), null,
                List.of("Chỉnh bài viết ngắn gọn hơn", "Gợi ý cách trình bày đẹp"));
    }

    private HubTurnResult handleGeneralOrEmotionalChat(
            String message,
            AiIntent intent,
            AuthoritativeUserContext ctx,
            List<Map<String, String>> history
    ) {
        Map<String, Object> geminiCtx = buildCompactContextForGemini(ctx);
        Optional<GeminiVisionService.ChatOutcome> live = gemini.chatDetailed(message, geminiCtx, history);
        if (live.isPresent()) {
            List<String> followUps = intent == AiIntent.EMOTIONAL_SUPPORT
                    ? List.of("Mình muốn kể thêm một chút", "Gợi ý cách thư giãn cho đỡ mệt", "Lát nữa gợi ý món nhẹ cho mình nhé")
                    : List.of("Tìm món từ tủ lạnh", "Lập thực đơn cá nhân", "Học kỹ năng nấu ăn");
            return new HubTurnResult(live.get().reply(), live.get().richReply(), "gemini", live.get().modelUsed(),
                    null, null, null, null, followUps);
        }
        AiChatContext.Reply fb = AiChatContext.fallbackReply(message, geminiCtx);
        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(fb.answer()),
                GeminiVisionService.formatRichAiChatText(fb.richAnswer()),
                "fallback", null, null, null, null, null, fb.suggestions());
    }

    // ------------------------------------------------------------------ Context & Intent Helpers

    private AuthoritativeUserContext loadAuthoritativeContext(UUID accountId) {
        LocalDate today = LocalDate.now();
        List<NguyenLieuTuLanh> fridge = fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId).stream()
                .filter(f -> f.getExpiryDate() == null || !f.getExpiryDate().isBefore(today))
                .toList();
        List<String> expiring = fridge.stream()
                .filter(f -> f.getExpiryDate() != null && ChronoUnit.DAYS.between(today, f.getExpiryDate()) <= 2)
                .map(NguyenLieuTuLanh::getName)
                .toList();

        HoSoSucKhoe health = healthRepo.findById(accountId).orElse(null);
        DailyNutritionGoalDto goal = foodDiaryService.resolveDailyGoal(accountId);
        Map<String, Object> todayDiary = foodDiaryService.getDailyDiary(accountId, today);

        Set<String> allergies = new LinkedHashSet<>();
        Set<String> dislikes = new LinkedHashSet<>();
        Set<String> diets = new LinkedHashSet<>();
        Set<String> requiredAudiences = new LinkedHashSet<>();
        if (health != null) {
            allergies.addAll(DietaryTagClassifier.splitCsv(health.getAllergies()));
            dislikes.addAll(DietaryTagClassifier.splitCsv(health.getDislikes()));
            for (String d : DietaryTagClassifier.splitCsv(health.getDietModes())) {
                String nd = DietaryTagClassifier.normalizeDiet(d);
                if (!nd.isEmpty()) diets.add(nd);
            }
            if (health.isPregnantOrMedicalCondition()) {
                requiredAudiences.add(DietaryTagClassifier.AUDIENCE_PREGNANT);
            }
        }
        prefRepo.findById(accountId).ifPresent(p -> {
            allergies.addAll(DietaryTagClassifier.splitCsv(p.getAllergies()));
            dislikes.addAll(DietaryTagClassifier.splitCsv(p.getDislikes()));
            for (String d : DietaryTagClassifier.splitCsv(p.getDiets())) {
                String nd = DietaryTagClassifier.normalizeDiet(d);
                if (!nd.isEmpty()) diets.add(nd);
            }
        });
        for (ThanhVienGiaDinh tv : memberRepo.findByAccountIdOrderByCreatedAtAsc(accountId)) {
            allergies.addAll(DietaryTagClassifier.splitCsv(tv.getAllergies()));
            dislikes.addAll(DietaryTagClassifier.splitCsv(tv.getDislikes()));
            String gt = DietaryTagClassifier.normalizeAudience(tv.getGroupType());
            if (!gt.isEmpty() && !DietaryTagClassifier.AUDIENCE_ADULT.equals(gt)) {
                requiredAudiences.add(gt);
            }
        }

        Map<String, Object> activePlan = mealPlanService.getActivePlan(accountId);
        Map<String, Object> learningOverview = learningService.getLearningOverview(accountId);

        return new AuthoritativeUserContext(
                fridge, expiring, health, goal, todayDiary,
                allergies, dislikes, diets, requiredAudiences, activePlan, learningOverview
        );
    }

    public AiIntent detectIntent(
            String message,
            List<Map<String, String>> history,
            Map<String, Object> workingCtx,
            Map<String, Object> clientContext
    ) {
        String n = PromptSanitizer.normalizeAscii(message);

        if (clientContext != null && Boolean.TRUE.equals(clientContext.get("inCookingMode"))) {
            if (n.contains("hen gio") || n.contains("dem nguoc") || n.contains("timer")) return AiIntent.SET_COOKING_TIMER;
            if (n.contains("thay the") || n.contains("khong co")) return AiIntent.FIND_INGREDIENT_SUBSTITUTE;
            if (n.contains("man") || n.contains("nhat") || n.contains("chay") || n.contains("khet")
                    || n.contains("kho") || n.contains("loang") || n.contains("khong no") || n.contains("cuu")) {
                return AiIntent.COOKING_TROUBLESHOOTING;
            }
            return AiIntent.COOKING_GUIDANCE;
        }

        if (n.contains("bmi") || (extractHeightCm(message) != null && extractWeightKg(message) != null)) {
            return AiIntent.GET_BMI_INFORMATION;
        }
        if ((n.contains("bai dang") || n.contains("chia se mon") || n.contains("dang bai") || n.contains("viet bai"))) {
            return AiIntent.GENERATE_COMMUNITY_POST;
        }
        if (n.contains("quiz") || n.contains("trac nghiem") || n.contains("bai kiem tra") || n.contains("kiem tra kien thuc")) {
            return AiIntent.GENERATE_COOKING_QUIZ;
        }
        if (n.contains("mo khoa") || n.contains("chua hoc duoc") || n.contains("dieu kien hoc") || n.contains("vip")) {
            return AiIntent.CHECK_TOPIC_UNLOCK;
        }
        if (n.contains("tien trinh hoc") || n.contains("hoc lam banh") || n.contains("bat dau hoc") || n.contains("chu de hoc") || n.contains("chua biet nau an")) {
            return n.contains("tien trinh") ? AiIntent.CHECK_LEARNING_PROGRESS : AiIntent.LEARNING_GUIDANCE;
        }
        if (n.contains("di cho") || n.contains("mua sam") || n.contains("can mua") || (n.contains("mua ") && !n.contains("mua thu"))) {
            return AiIntent.CREATE_SHOPPING_LIST;
        }
        if ((n.contains("lap") || n.contains("tao") || n.contains("len") || n.contains("de xuat")
                || n.contains("goi y") || n.contains("tu van") || n.contains("xay dung") || n.contains("cho minh"))
                && n.contains("thuc don") && !n.contains("mua") && !n.contains("di cho")) {
            if (n.contains("can bang") || n.contains("dinh duong") || n.contains("van dong")
                    || n.contains("tap luyen") || n.contains("the thao") || n.contains("lanh manh")
                    || n.contains("healthy") || n.contains("giam can") || n.contains("tang co")) {
                return AiIntent.CREATE_PERSONALIZED_DIET_PLAN;
            }
            return AiIntent.CREATE_MEAL_PLAN;
        }
        if (n.contains("thuc don") && (n.contains("ngay") || n.contains("tuan") || n.contains("dinh duong")
                || n.contains("can bang") || n.contains("van dong") || n.contains("tap luyen"))
                && !n.contains("mua") && !n.contains("di cho")) {
            return (n.contains("can bang") || n.contains("van dong") || n.contains("tap luyen"))
                    ? AiIntent.CREATE_PERSONALIZED_DIET_PLAN
                    : AiIntent.CREATE_MEAL_PLAN;
        }
        if (n.contains("them mon") && (n.contains("thuc don") || n.contains("lich"))) {
            return AiIntent.MODIFY_MEAL_PLAN;
        }
        if ((n.contains("co hinh") || n.contains("xem hinh") || n.contains("gui hinh") || n.contains("hien hinh")
                || n.contains("hinh anh") || n.contains("co anh") || n.contains("xem anh") || n.contains("anh mon")
                || n.contains("hinh mon") || n.contains("hinh may mon") || n.contains("hinh cac mon")
                || n.contains("hinh thanh pham") || n.contains("hinh tung mon") || n.contains("hinh thuc te")
                || (n.contains("hinh") && (n.contains("mon do") || n.contains("mon nay") || n.contains("vua de xuat") || n.contains("vua goi y"))))
                && !n.contains("dang bai") && !n.contains("tai anh") && !n.contains("chup anh")
                && !n.contains("quet anh") && !n.contains("nhan dien anh")) {
            return AiIntent.SHOW_DISH_IMAGES;
        }
        if ((n.contains("an uong lanh manh") || n.contains("kiem soat calo") || n.contains("cai thien che do an")
                || n.contains("can bang dinh duong") || n.contains("thuong xuyen van dong")
                || n.contains("che do an cho nguoi tap")) && !n.contains("bao nhieu calo")) {
            return AiIntent.CREATE_PERSONALIZED_DIET_PLAN;
        }
        if (n.contains("hom nay") && (n.contains("minh an") || n.contains("toi an") || n.contains("vua an") || n.contains("an sang") || n.contains("an trua") || n.contains("an toi") || n.contains("uong"))) {
            return AiIntent.ADD_NUTRITION_LOG;
        }
        if (n.contains("bao nhieu calo") || n.contains("thong ke dinh duong") || n.contains("nhat ky dinh duong") || n.contains("tong calo")) {
            return AiIntent.GET_NUTRITION_SUMMARY;
        }
        List<String> mentionedIngs = extractIngredientNamesFromText(message);
        if (n.contains("tu lanh")
                || (n.contains("con ") && (n.contains("nau") || n.contains("lam gi") || n.contains("mon gi")))
                || (!mentionedIngs.isEmpty() && (mentionedIngs.size() >= 2 || n.contains("nau") || n.contains("mon gi") || n.contains("toi co") || n.contains("minh co")))) {
            return AiIntent.FIND_RECIPES_BY_INGREDIENTS;
        }
        if (n.contains("tim mon") || n.contains("tim cong thuc") || n.contains("cong thuc mon")) {
            return AiIntent.SEARCH_RECIPES;
        }
        if (n.contains("hen gio") || n.contains("timer")) {
            return AiIntent.SET_COOKING_TIMER;
        }
        if (n.contains("thay the") || n.contains("thay bang gi") || n.contains("thay bang nguyen lieu")
                || (n.contains("thay ") && n.contains("nguyen lieu"))) {
            return AiIntent.FIND_INGREDIENT_SUBSTITUTE;
        }
        if (n.contains("bi man") || n.contains("bi kho") || n.contains("bi chay") || n.contains("khong no")
                || n.contains("qua loang") || n.contains("cuu mon")) {
            return AiIntent.COOKING_TROUBLESHOOTING;
        }
        if (n.contains("khi nao") || n.contains("cho nuoc mam") || n.contains("buoc tiep") || n.contains("so che")
                || n.contains("huong dan") || n.contains("cach lam") || n.contains("cach nau")
                || n.contains("de nau hon") || (n.contains("mon ") && (n.contains("thu ") || n.contains("cuoi") || n.contains("dau tien") || n.contains("nguyen lieu") || n.contains("nau sao")))) {
            return AiIntent.COOKING_GUIDANCE;
        }
        if (AiChatContext.isEmotionalOrSupportMessage(message)) {
            return AiIntent.EMOTIONAL_SUPPORT;
        }
        if (AiChatContext.isCookingOrFoodIntent(message, history)) {
            return AiIntent.GENERAL_COOKING_QUESTION;
        }
        return AiIntent.CASUAL_CHAT;
    }

    // ------------------------------------------------------------------ Parsing & Conversion Helpers

    private List<CongThuc> filterSafeRecipes(List<CongThuc> all, UUID accountId, AuthoritativeUserContext ctx) {
        return all.stream()
                .filter(r -> !"private".equalsIgnoreCase(r.getPrivacy())
                        || (r.getAuthor() != null && r.getAuthor().getId().equals(accountId)))
                .filter(r -> ctx.allergies().isEmpty()
                        || DietaryTagClassifier.findConflictingTerms(r, ctx.allergies()).isEmpty())
                .filter(r -> ctx.requiredAudiences().isEmpty()
                        || DietaryTagClassifier.computeSuitableAudiences(r).containsAll(ctx.requiredAudiences()))
                .toList();
    }

    private List<String> extractIngredientNamesFromText(String message) {
        List<String> known = List.of(
                "trứng", "cà chua", "thịt băm", "thịt heo", "thịt bò", "thịt gà", "ức gà",
                "cá hồi", "cá lóc", "tôm", "đậu hũ", "cà rốt", "khoai tây", "hành lá",
                "rau muống", "cải thìa", "nấm", "cơm nguội", "bún", "phở", "bánh mì"
        );
        String n = PromptSanitizer.normalizeAscii(message);
        List<String> found = new ArrayList<>();
        for (String item : known) {
            if (n.contains(PromptSanitizer.normalizeAscii(item))) {
                found.add(item);
            }
        }
        return found;
    }

    private List<ShoppingController.SmartIngredientInput> parseShoppingInputsFromMessage(String message) {
        List<ShoppingController.SmartIngredientInput> out = new ArrayList<>();
        String trimmed = message.replaceAll("(?i)(đang có sẵn|có sẵn|nhưng có sẵn)[^,.\\n]*", "");
        Matcher m = Pattern.compile("(\\d+(?:[.,]\\d+)?)\\s*(kg|g|gr|gram|ml|l|lít|quả|trái|củ|bó|hộp|gói|chai)\\s+([^,;\\n]+)", Pattern.CASE_INSENSITIVE)
                .matcher(trimmed);
        while (m.find()) {
            double amt = parseDoubleSafe(m.group(1), 1.0);
            String unit = m.group(2).trim();
            String name = m.group(3).trim().replaceAll("\\s+(và|va|với|voi)$", "");
            if (!name.isEmpty()) {
                out.add(new ShoppingController.SmartIngredientInput(name, amt, unit, 0, "Trợ lý SmartCook AI"));
            }
        }
        return out;
    }

    private List<Map<String, Object>> mergeAndSubtractStockDeterministic(
            List<ShoppingController.SmartIngredientInput> rawInputs,
            List<NguyenLieuTuLanh> fridge,
            String message
    ) {
        // Bắt thêm số lượng người dùng khai báo "có sẵn 100g thịt bò" ngay trong tin nhắn
        Map<String, Double> extraStockGrams = new HashMap<>();
        Matcher haveMatch = Pattern.compile("(?:có sẵn|co san|đang có|dang co)\\s+(\\d+(?:[.,]\\d+)?)\\s*(kg|g|gr|gram|ml|l|quả|trái)\\s+([^,;\\n]+)", Pattern.CASE_INSENSITIVE)
                .matcher(message);
        while (haveMatch.find()) {
            double val = parseDoubleSafe(haveMatch.group(1), 0);
            String u = haveMatch.group(2).trim();
            String nm = haveMatch.group(3).trim();
            Optional<BigDecimal> inG = FridgeController.tryConvertToTargetUnit(BigDecimal.valueOf(val), u, "g");
            if (inG.isPresent()) {
                extraStockGrams.merge(PromptSanitizer.normalizeAscii(nm), inG.get().doubleValue(), Double::sum);
            }
        }

        List<ShoppingController.SmartIngredientInput> merged = new ArrayList<>();
        for (var in : rawInputs) {
            int matchIdx = -1;
            double sumAmt = in.amount();
            String targetUnit = in.unit();
            for (int i = 0; i < merged.size(); i++) {
                var cur = merged.get(i);
                if (!FridgeController.matchesIngredientName(cur.name(), in.name())) continue;
                Optional<BigDecimal> conv = FridgeController.tryConvertToTargetUnit(
                        BigDecimal.valueOf(in.amount()), in.unit(), cur.unit());
                if (conv.isPresent()) {
                    matchIdx = i;
                    sumAmt = cur.amount() + conv.get().doubleValue();
                    targetUnit = cur.unit();
                    break;
                }
            }
            if (matchIdx >= 0) {
                var cur = merged.get(matchIdx);
                merged.set(matchIdx, new ShoppingController.SmartIngredientInput(cur.name(), sumAmt, targetUnit, cur.price() + in.price(), cur.sourceNote()));
            } else {
                merged.add(in);
            }
        }

        List<Map<String, Object>> result = new ArrayList<>();
        for (var item : merged) {
            double needed = item.amount();
            for (var entry : extraStockGrams.entrySet()) {
                if (FridgeController.matchesIngredientName(entry.getKey(), item.name()) && entry.getValue() > 0) {
                    Optional<BigDecimal> stockInItemUnit = FridgeController.tryConvertToTargetUnit(
                            BigDecimal.valueOf(entry.getValue()), "g", item.unit());
                    if (stockInItemUnit.isPresent()) {
                        needed = Math.max(0.0, needed - stockInItemUnit.get().doubleValue());
                    }
                }
            }
            for (NguyenLieuTuLanh f : fridge) {
                if (needed <= 0.01) break;
                if (!FridgeController.matchesIngredientName(f.getName(), item.name())) continue;
                Optional<BigDecimal> availInUnit = FridgeController.tryConvertToTargetUnit(
                        f.getQuantity() != null ? f.getQuantity() : BigDecimal.ZERO, f.getUnit(), item.unit());
                if (availInUnit.isPresent() && availInUnit.get().doubleValue() > 0) {
                    needed = Math.max(0.0, needed - availInUnit.get().doubleValue());
                }
            }
            if (needed <= 0.01) continue;
            String unit = item.unit();
            if ("g".equalsIgnoreCase(unit) && needed >= 1000) {
                needed = Math.round((needed / 1000.0) * 10.0) / 10.0;
                unit = "kg";
            } else if ("ml".equalsIgnoreCase(unit) && needed >= 1000) {
                needed = Math.round((needed / 1000.0) * 10.0) / 10.0;
                unit = "l";
            } else {
                needed = Math.round(needed * 10.0) / 10.0;
            }
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("name", item.name());
            m.put("amount", needed);
            m.put("unit", unit);
            m.put("category", ShoppingController.classifyCategory(item.name()));
            m.put("price", item.price());
            m.put("sourceNote", item.sourceNote());
            m.put("selected", true);
            result.add(m);
        }
        return result;
    }

    private List<Map<String, Object>> extractEatenFoodsStructured(String message) {
        if (properties.isReady()) {
            Map<String, Object> schema = Map.of(
                    "type", "object",
                    "properties", Map.of(
                            "items", Map.of(
                                    "type", "array",
                                    "items", Map.of(
                                            "type", "object",
                                            "properties", Map.of(
                                                    "dishName", Map.of("type", "string"),
                                                    "servingMultiplier", Map.of("type", "number"),
                                                    "unit", Map.of("type", "string"),
                                                    "weightGrams", Map.of("type", "number")
                                            ),
                                            "required", List.of("dishName", "servingMultiplier", "weightGrams")
                                    )
                            )
                    ),
                    "required", List.of("items")
            );
            String prompt = """
                    Phân tích câu ghi nhận bữa ăn sau thành danh sách món ăn / đồ uống (tiếng Việt).
                    Câu nói: "%s"
                    Yêu cầu: Trả về JSON { "items": [ { "dishName": string, "servingMultiplier": number, "unit": string, "weightGrams": number } ] }.
                    """.formatted(message);
            Optional<JsonNode> nodeOpt = gemini.generateStructuredJson(prompt, schema, 900);
            if (nodeOpt.isPresent() && nodeOpt.get().path("items").isArray()) {
                List<Map<String, Object>> parsed = new ArrayList<>();
                for (JsonNode n : nodeOpt.get().path("items")) {
                    String dn = n.path("dishName").asText("").trim();
                    if (dn.isEmpty()) continue;
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("dishName", dn);
                    m.put("servingMultiplier", Math.max(0.25, n.path("servingMultiplier").asDouble(1.0)));
                    m.put("unit", n.path("unit").asText("phần"));
                    m.put("weightGrams", Math.max(20.0, n.path("weightGrams").asDouble(150.0)));
                    parsed.add(m);
                }
                if (!parsed.isEmpty()) return parsed;
            }
        }

        // Deterministic rule-based parser khi offline/fallback
        String n = PromptSanitizer.normalizeAscii(message);
        List<Map<String, Object>> out = new ArrayList<>();
        if (n.contains("banh mi")) {
            out.add(Map.of("dishName", n.contains("thit") ? "Bánh mì thịt" : "Bánh mì", "servingMultiplier", 1.0, "unit", "ổ", "weightGrams", 180.0));
        }
        if (n.contains("ca phe sua")) {
            out.add(Map.of("dishName", "Cà phê sữa", "servingMultiplier", 1.0, "unit", "ly", "weightGrams", 220.0));
        } else if (n.contains("ca phe")) {
            out.add(Map.of("dishName", "Cà phê đen", "servingMultiplier", 1.0, "unit", "ly", "weightGrams", 180.0));
        }
        if (n.contains("pho bo")) {
            out.add(Map.of("dishName", "Phở bò", "servingMultiplier", 1.0, "unit", "tô", "weightGrams", 450.0));
        }
        if (n.contains("com tam")) {
            out.add(Map.of("dishName", "Cơm tấm sườn", "servingMultiplier", 1.0, "unit", "đĩa", "weightGrams", 420.0));
        }
        if (out.isEmpty()) {
            String cleaned = message.replaceAll("(?i)(hôm nay|sáng nay|trưa nay|tối nay|mình ăn|tôi ăn|vừa ăn)", "").trim();
            if (!cleaned.isEmpty()) {
                out.add(Map.of("dishName", cleaned, "servingMultiplier", 1.0, "unit", "phần", "weightGrams", 220.0));
            }
        }
        return out;
    }

    private MacroValues estimateCommonVietnameseMeal(String name, double mult, double weightGrams) {
        String n = PromptSanitizer.normalizeAscii(name);
        MacroValues base;
        if (n.contains("banh mi thit") || n.contains("banh my thit")) {
            base = new MacroValues(420, 18.0, 50.0, 16.0, 3.0, 5.0, 720);
        } else if (n.contains("banh mi") || n.contains("banh my")) {
            base = new MacroValues(250, 8.5, 48.0, 2.5, 2.2, 4.0, 540);
        } else if (n.contains("ca phe sua")) {
            base = new MacroValues(160, 3.0, 24.0, 5.5, 0.0, 22.0, 55);
        } else if (n.contains("pho bo")) {
            base = new MacroValues(430, 26.0, 56.0, 11.0, 2.0, 3.5, 1150);
        } else if (n.contains("com tam")) {
            base = new MacroValues(620, 28.0, 76.0, 22.0, 3.0, 6.0, 890);
        } else {
            double kcal = Math.round(weightGrams * 1.45);
            base = new MacroValues(kcal, NutritionWorkflowDtos.round1(kcal * 0.16 / 4.0),
                    NutritionWorkflowDtos.round1(kcal * 0.54 / 4.0), NutritionWorkflowDtos.round1(kcal * 0.30 / 9.0),
                    2.5, 4.0, 420);
        }
        return base.scale(mult);
    }

    private MacroValues estimateDefaultMealMacro(String name, double wg) {
        return estimateCommonVietnameseMeal(name, 1.0, wg);
    }

    private Map<String, Object> buildBmiCard(
            BmiEvaluationDto eval, double heightCm, double weightKg, DailyNutritionGoalDto goal) {
        Map<String, Object> card = new LinkedHashMap<>();
        card.put("bmi", eval.bmi());
        card.put("heightCm", heightCm);
        card.put("weightKg", weightKg);
        card.put("categoryCode", eval.categoryCode());
        card.put("categoryLabel", eval.categoryLabel());
        card.put("standardName", eval.standardName());
        card.put("minHealthyWeightKg", eval.minHealthyWeightKg());
        card.put("maxHealthyWeightKg", eval.maxHealthyWeightKg());
        card.put("dailyCaloriesGoal", goal.dailyCalories());
        card.put("guidance", eval.guidance());
        card.put("medicalDisclaimer", eval.medicalDisclaimer());
        return card;
    }

    private Map<String, Object> buildCompactContextForGemini(AuthoritativeUserContext ctx) {
        Map<String, Object> m = new LinkedHashMap<>();
        List<Map<String, Object>> fList = new ArrayList<>();
        LocalDate today = LocalDate.now();
        for (NguyenLieuTuLanh f : ctx.fridgeItems()) {
            long daysLeft = f.getExpiryDate() != null ? ChronoUnit.DAYS.between(today, f.getExpiryDate()) : 99;
            fList.add(Map.of(
                    "name", f.getName(),
                    "quantity", f.getQuantity() != null ? f.getQuantity().doubleValue() : 1.0,
                    "unit", f.getUnit() != null ? f.getUnit() : "phần",
                    "daysLeft", daysLeft
            ));
        }
        m.put("fridge", fList);
        m.put("expiring", ctx.expiringNames());
        m.put("allergies", new ArrayList<>(ctx.allergies()));
        m.put("dislikes", new ArrayList<>(ctx.dislikes()));
        m.put("diets", new ArrayList<>(ctx.diets()));
        m.put("audiences", new ArrayList<>(ctx.requiredAudiences()));
        if (ctx.healthProfile() != null) {
            m.put("bmi", ctx.healthProfile().getBmi());
            m.put("dailyCaloriesGoal", ctx.dailyGoal().dailyCalories());
        }
        return m;
    }

    private PhienHoiThoaiAi loadOrCreateSession(UUID accountId, UUID requestedId, String firstMessage) {
        if (requestedId != null) {
            Optional<PhienHoiThoaiAi> found = sessionRepo.findByIdAndAccountId(requestedId, accountId);
            if (found.isPresent()) return found.get();
        }
        List<PhienHoiThoaiAi> existing = sessionRepo.findByAccountIdOrderByUpdatedAtDesc(accountId);
        if (!existing.isEmpty() && requestedId == null) {
            return existing.get(0);
        }
        PhienHoiThoaiAi created = new PhienHoiThoaiAi();
        created.setAccountId(accountId);
        created.setTitle(clip(firstMessage.trim(), 120));
        return sessionRepo.save(created);
    }

    private List<Map<String, String>> mergeRecentHistory(
            UUID sessionId,
            UUID currentUserMsgId,
            String cleanCurrentMessage,
            List<Map<String, String>> clientHistory
    ) {
        List<TinNhanHoiThoaiAi> recentDesc = messageRepo.findTop9BySessionIdOrderByCreatedAtDesc(sessionId);
        if (recentDesc != null && !recentDesc.isEmpty()) {
            List<Map<String, String>> chronological = new ArrayList<>(8);
            for (int i = recentDesc.size() - 1; i >= 0; i--) {
                TinNhanHoiThoaiAi msg = recentDesc.get(i);
                if (msg == null) continue;
                if (currentUserMsgId != null && currentUserMsgId.equals(msg.getId())) continue;
                if (chronological.size() >= 8) {
                    chronological.remove(0);
                }
                chronological.add(Map.of(
                        "role", msg.getRole() != null ? msg.getRole() : "user",
                        "text", msg.getContent() != null ? msg.getContent() : ""));
            }
            return chronological;
        }
        List<TinNhanHoiThoaiAi> stored = messageRepo.findBySessionIdOrderByCreatedAtAsc(sessionId);
        if (stored != null && !stored.isEmpty()) {
            List<Map<String, String>> list = new ArrayList<>();
            int start = Math.max(0, stored.size() - 9);
            for (int i = start; i < stored.size(); i++) {
                TinNhanHoiThoaiAi msg = stored.get(i);
                if (msg == null) continue;
                if (currentUserMsgId != null && currentUserMsgId.equals(msg.getId())) continue;
                if (list.size() >= 8) list.remove(0);
                list.add(Map.of(
                        "role", msg.getRole() != null ? msg.getRole() : "user",
                        "text", msg.getContent() != null ? msg.getContent() : ""));
            }
            return list;
        }
        if (clientHistory == null || clientHistory.isEmpty()) return List.of();
        List<Map<String, String>> out = new ArrayList<>(clientHistory);
        if (!out.isEmpty() && cleanCurrentMessage != null) {
            Map<String, String> last = out.get(out.size() - 1);
            if (last != null
                    && "user".equalsIgnoreCase(last.get("role"))
                    && cleanCurrentMessage.trim().equals(String.valueOf(last.get("text")).trim())) {
                out.remove(out.size() - 1);
            }
        }
        return out;
    }

    private Map<String, Object> finalizeAssistantTurn(
            PhienHoiThoaiAi session,
            Map<String, Object> workingCtx,
            AiIntent intent,
            String plainReply,
            String richReply,
            String provider,
            String modelUsed,
            String cardType,
            List<Map<String, Object>> cards,
            Map<String, Object> actionPreview,
            Map<String, Object> extra,
            List<String> suggestions
    ) {
        try {
            session.setWorkingContextJson(objectMapper.writeValueAsString(workingCtx));
            sessionRepo.save(session);
        } catch (Exception ignored) { }

        UUID actionId = null;
        if (actionPreview != null && actionPreview.get("id") != null) {
            try { actionId = UUID.fromString(actionPreview.get("id").toString()); } catch (Exception ignored) { }
        }

        TinNhanHoiThoaiAi aiMsg = new TinNhanHoiThoaiAi();
        aiMsg.setSessionId(session.getId());
        aiMsg.setRole("assistant");
        aiMsg.setIntent(intent.name());
        aiMsg.setContent(plainReply);
        aiMsg.setRichContent(richReply);
        aiMsg.setActionId(actionId);
        String msgType = cards != null && !cards.isEmpty() ? "CARD" : "TEXT";
        try {
            Map<String, Object> meta = new LinkedHashMap<>();
            meta.put("conversationId", session.getId().toString());
            meta.put("messageType", msgType);
            if (cardType != null) meta.put("cardType", cardType);
            if (cards != null) meta.put("cards", cards);
            if (extra != null) meta.putAll(extra);
            aiMsg.setMetadataJson(objectMapper.writeValueAsString(meta));
        } catch (Exception ignored) { }
        aiMsg = messageRepo.save(aiMsg);

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("messageId", aiMsg.getId().toString());
        res.put("conversationId", session.getId().toString());
        res.put("sessionId", session.getId().toString());
        res.put("messageType", msgType);
        res.put("intent", intent.name());
        res.put("reply", plainReply);
        res.put("richReply", richReply);
        res.put("provider", provider);
        if (modelUsed != null) res.put("model", modelUsed);
        res.put("aiConfigured", properties.isReady());
        if (cardType != null) res.put("cardType", cardType);
        if (cards != null) res.put("cards", cards);
        if (actionPreview != null) res.put("actionPreview", actionPreview);
        if (extra != null) res.putAll(extra);
        res.put("suggestions", suggestions != null ? suggestions : List.of());
        res.put("timestamp", new Date().toString());
        return res;
    }

    private record HubTurnResult(
            String plainReply,
            String richReply,
            String provider,
            String modelUsed,
            String cardType,
            List<Map<String, Object>> cards,
            Map<String, Object> actionPreview,
            Map<String, Object> extra,
            List<String> suggestions
    ) { }

    private HubTurnResult simpleRichResult(String rich, String provider, List<String> suggestions) {
        return new HubTurnResult(
                GeminiVisionService.cleanAiChatText(rich),
                GeminiVisionService.formatRichAiChatText(rich),
                provider, null, null, null, null, null, suggestions);
    }

    private Double extractHeightCm(String text) {
        if (text == null) return null;
        String lower = PromptSanitizer.normalizeAscii(text);
        Matcher m1 = HEIGHT_METER_PATTERN.matcher(lower);
        if (m1.find()) {
            String frac = m1.group(1);
            int val = Integer.parseInt(frac.length() == 1 ? frac + "0" : frac);
            return 100.0 + val;
        }
        Matcher m2 = HEIGHT_CM_PATTERN.matcher(lower);
        if (m2.find()) {
            return parseDoubleSafe(m2.group(1), 0);
        }
        return null;
    }

    private Double extractWeightKg(String text) {
        if (text == null) return null;
        Matcher m = WEIGHT_KG_PATTERN.matcher(PromptSanitizer.normalizeAscii(text));
        if (m.find()) {
            return parseDoubleSafe(m.group(1), 0);
        }
        return null;
    }

    private Integer extractTimerSeconds(String text) {
        String n = PromptSanitizer.normalizeAscii(text);
        Matcher m = Pattern.compile("(\\d+)\\s*(giay|s|phut|p|gio|tieng)").matcher(n);
        if (m.find()) {
            int num = Integer.parseInt(m.group(1));
            String unit = m.group(2);
            if (unit.startsWith("gi") || unit.equals("tieng")) return Math.min(7200, num * 3600);
            if (unit.startsWith("ph") || unit.equals("p")) return Math.min(7200, num * 60);
            return Math.max(5, Math.min(7200, num));
        }
        return 300;
    }

    private int extractDaysCount(String n, int def) {
        Matcher m = Pattern.compile("(\\d+)\\s*ngay").matcher(n);
        if (m.find()) return Math.max(1, Math.min(7, Integer.parseInt(m.group(1))));
        return n.contains("tuan") ? 7 : def;
    }

    private int extractMembersCount(String n, int def) {
        if (n.contains("mot nguoi") || n.contains("1 nguoi")) return 1;
        Matcher m = Pattern.compile("(\\d+)\\s*nguoi").matcher(n);
        if (m.find()) return Math.max(1, Math.min(12, Integer.parseInt(m.group(1))));
        return def;
    }

    private int extractMealsPerDay(String n, int def) {
        Matcher m = Pattern.compile("(\\d+)\\s*bua").matcher(n);
        if (m.find()) return Math.max(1, Math.min(4, Integer.parseInt(m.group(1))));
        return def;
    }

    private int extractDayOrder(String n) {
        if (n.contains("thu 2")) return 0;
        if (n.contains("thu 3")) return 1;
        if (n.contains("thu 4")) return 2;
        if (n.contains("thu 5")) return 3;
        if (n.contains("thu 6")) return 4;
        if (n.contains("thu 7")) return 5;
        if (n.contains("chu nhat")) return 6;
        return Math.max(0, LocalDate.now().getDayOfWeek().getValue() - 1);
    }

    private String inferDinnerOrMealFromText(String message) {
        String n = PromptSanitizer.normalizeAscii(message);
        if (n.contains("sang")) return "sang";
        if (n.contains("trua")) return "trua";
        if (n.contains("phu")) return "phu";
        return "toi";
    }

    private String inferMealTypeFromMessage(String message) {
        String n = PromptSanitizer.normalizeAscii(message);
        if (n.contains("sang")) return "sang";
        if (n.contains("trua")) return "trua";
        if (n.contains("toi")) return "toi";
        if (n.contains("phu") || n.contains("xe") || n.contains("vat")) return "phu";
        return inferMealTypeByTime();
    }

    private String inferMealTypeByTime() {
        int h = java.time.LocalTime.now().getHour();
        if (h < 10) return "sang";
        if (h < 14) return "trua";
        if (h < 17) return "phu";
        return "toi";
    }

    private static boolean isBasicPantrySeasoning(String name) {
        String n = PromptSanitizer.normalizeAscii(name);
        return n.equals("muoi") || n.equals("duong") || n.equals("tieu") || n.equals("nuoc loc") || n.equals("dau an");
    }

    private static String trimQty(Object raw) {
        if (!(raw instanceof Number n)) return "1";
        double d = n.doubleValue();
        if (Math.abs(d - Math.round(d)) < 0.05) return String.valueOf(Math.round(d));
        return String.format(Locale.US, "%.1f", d);
    }

    private static double parseDoubleSafe(String s, double def) {
        try {
            return Double.parseDouble(s.replace(",", ".").trim());
        } catch (Exception e) {
            return def;
        }
    }

    private static String formatMoney(Object raw) {
        if (!(raw instanceof Number n)) return "chưa rõ";
        return String.format(Locale.US, "%,d đ", n.longValue()).replace(',', '.');
    }

    private Map<String, Object> parseJsonMap(String json) {
        if (json == null || json.isBlank()) return new LinkedHashMap<>();
        try {
            return objectMapper.readValue(json, new TypeReference<>() { });
        } catch (Exception e) {
            return new LinkedHashMap<>();
        }
    }

    private static BigDecimal bd(double v) {
        return BigDecimal.valueOf(Math.max(0.0, v)).setScale(2, RoundingMode.HALF_UP);
    }

    private static String clip(String s, int max) {
        if (s == null) return "";
        return s.length() > max ? s.substring(0, max) : s;
    }

    private void putSafeRecipeImageFields(Map<String, Object> card, CongThuc r) {
        String rawImg = r.getImageUrl();
        boolean legacyHero = rawImg != null
                && (rawImg.endsWith("food_hero.png") || rawImg.endsWith("home_hero.png"));
        boolean invalidStatus = "BROKEN".equalsIgnoreCase(r.getVerificationStatus())
                || "REJECTED".equalsIgnoreCase(r.getVerificationStatus())
                || "EXPIRED".equalsIgnoreCase(r.getVerificationStatus());
        String effectiveUrl = (rawImg != null && !rawImg.isBlank() && !legacyHero && !invalidStatus)
                ? rawImg
                : null;
        String status = r.getVerificationStatus() != null && !r.getVerificationStatus().isBlank()
                ? r.getVerificationStatus()
                : (effectiveUrl != null ? "PENDING" : "PENDING");

        card.put("imageUrl", effectiveUrl);
        card.put("thumbnailUrl", effectiveUrl != null
                ? (r.getThumbnailUrl() != null ? r.getThumbnailUrl() : effectiveUrl)
                : null);
        card.put("imageType", r.getImageType());
        card.put("verificationStatus", status);
        card.put("imageSource", r.getImageSource());
        card.put("licenseInformation", r.getLicenseInformation());
        card.put("isAiGeneratedImage", "AI_GENERATED".equalsIgnoreCase(r.getImageType()));

        // Nếu món ăn chưa có ảnh xác minh, kích hoạt tìm & kiểm tra Vision bất đồng bộ ở nền (không làm chậm chat)
        if (imageCurationService != null
                && !"VERIFIED".equalsIgnoreCase(status)
                && r.getId() != null) {
            final UUID targetId = r.getId();
            java.util.concurrent.CompletableFuture.runAsync(() -> {
                try {
                    recipeRepo.findById(targetId).ifPresent(fresh -> {
                        if (!"VERIFIED".equalsIgnoreCase(fresh.getVerificationStatus())) {
                            imageCurationService.curateRecipeImage(fresh, false, true);
                        }
                    });
                } catch (Exception ignored) { }
            });
        }
    }

    // ------------------------------------------------------------------ Context, Image & Dish Resolution Helpers

    private List<String> sanitizeImageUrls(List<String> raw) {
        if (raw == null || raw.isEmpty()) return List.of();
        List<String> out = new ArrayList<>();
        for (String item : raw) {
            if (item == null) continue;
            String trimmed = item.trim();
            if (trimmed.isEmpty() || trimmed.length() > 500) continue;
            if (trimmed.startsWith("/api/ai/media/")
                    || trimmed.startsWith("/api/community/media/")
                    || trimmed.startsWith("/api/recipes/images/")
                    || trimmed.startsWith("https://")
                    || trimmed.startsWith("http://")) {
                out.add(trimmed);
            }
        }
        return out;
    }

    private byte[] resolveLocalAiChatImageBytes(String imageUrl) {
        if (imageUrl == null) return null;
        String prefix = "/api/ai/media/";
        if (!imageUrl.startsWith(prefix)) return null;
        String filename = imageUrl.substring(prefix.length()).trim();
        if (filename.isEmpty() || filename.contains("/") || filename.contains("\\") || filename.contains("..")) {
            return null;
        }
        try {
            Path file = AiController.AI_CHAT_UPLOAD_DIR.resolve(filename).normalize();
            if (file.startsWith(AiController.AI_CHAT_UPLOAD_DIR) && Files.exists(file) && Files.isRegularFile(file)) {
                return Files.readAllBytes(file);
            }
        } catch (Exception ignored) { }
        return null;
    }

    private static String guessMimeFromUrl(String url) {
        String lower = url == null ? "" : url.toLowerCase(Locale.ROOT);
        if (lower.endsWith(".png")) return "image/png";
        if (lower.endsWith(".webp")) return "image/webp";
        if (lower.endsWith(".gif")) return "image/gif";
        return "image/jpeg";
    }

    private static boolean isSafeDisplayImageUrl(Object raw) {
        if (raw == null) return false;
        String u = raw.toString().trim();
        if (u.isEmpty()) return false;
        if (u.endsWith("food_hero.png") || u.endsWith("home_hero.png")) return false;
        return u.startsWith("/api/") || u.startsWith("https://") || u.startsWith("http://") || u.startsWith("assets/");
    }

    private List<Map<String, Object>> getSuggestedDishes(Map<String, Object> workingCtx) {
        if (workingCtx == null) return List.of();
        Object raw = workingCtx.get("lastSuggestedDishes");
        if (!(raw instanceof List<?> list)) return List.of();
        List<Map<String, Object>> out = new ArrayList<>();
        for (Object item : list) {
            if (item instanceof Map<?, ?> map) {
                Map<String, Object> copy = new LinkedHashMap<>();
                map.forEach((k, v) -> { if (k != null) copy.put(k.toString(), v); });
                out.add(copy);
            }
        }
        return out;
    }

    private void recordSuggestedDishes(
            Map<String, Object> workingCtx,
            List<Map<String, Object>> entries,
            String defaultMealLabel
    ) {
        if (workingCtx == null || entries == null || entries.isEmpty()) return;
        List<Map<String, Object>> clean = new ArrayList<>();
        int idx = 1;
        for (Map<String, Object> e : entries) {
            String rid = e.get("recipeId") != null ? e.get("recipeId").toString() : null;
            String dishName = e.get("dishName") != null
                    ? e.get("dishName").toString()
                    : (e.get("name") != null ? e.get("name").toString() : null);
            if (dishName == null || dishName.isBlank()) continue;
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("index", idx++);
            if (rid != null && !rid.isBlank()) m.put("recipeId", rid);
            m.put("dishName", dishName);
            m.put("mealType", e.getOrDefault("mealType", "toi"));
            String ml = e.get("mealLabel") != null ? e.get("mealLabel").toString()
                    : (defaultMealLabel != null ? defaultMealLabel : mealLabelForType(String.valueOf(m.get("mealType"))));
            m.put("mealLabel", ml);
            if (e.get("minutes") != null) m.put("minutes", e.get("minutes"));
            if (e.get("difficulty") != null) m.put("difficulty", e.get("difficulty"));
            if (e.get("estimatedCalories") != null) m.put("estimatedCalories", e.get("estimatedCalories"));
            else if (e.get("caloriesPerServing") != null) m.put("estimatedCalories", e.get("caloriesPerServing"));
            if (e.get("imageUrl") != null) m.put("imageUrl", e.get("imageUrl"));
            if (e.get("thumbnailUrl") != null) m.put("thumbnailUrl", e.get("thumbnailUrl"));
            if (e.get("verificationStatus") != null) m.put("verificationStatus", e.get("verificationStatus"));
            if (e.get("imageType") != null) m.put("imageType", e.get("imageType"));
            clean.add(m);
            if (clean.size() >= 10) break;
        }
        if (!clean.isEmpty()) {
            workingCtx.put("lastSuggestedDishes", clean);
            Object firstRid = clean.get(0).get("recipeId");
            if (firstRid != null) workingCtx.put("lastRecipeId", firstRid.toString());
            workingCtx.put("lastRecipeName", clean.get(0).get("dishName").toString());
        }
    }

    private Map<String, Object> toSuggestedEntry(
            int index,
            CongThuc r,
            String mealType,
            String mealLabel,
            Double calories,
            List<Map<String, Object>> ingredients
    ) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("index", index);
        m.put("recipeId", r.getId().toString());
        m.put("dishName", r.getName());
        m.put("altText", r.getName());
        m.put("mealType", mealType != null ? mealType : "toi");
        m.put("mealLabel", mealLabel != null && !mealLabel.isBlank() ? mealLabel : r.getCategory());
        m.put("minutes", r.getMinutes());
        m.put("difficulty", r.getDifficulty());
        m.put("servings", r.getServings());
        if (calories != null) m.put("estimatedCalories", Math.round(calories));
        if (ingredients != null) m.put("ingredients", ingredients);
        putSafeRecipeImageFields(m, r);
        return m;
    }

    @SuppressWarnings("unchecked")
    private void enrichDraftPlanSlots(Map<String, Object> draftPlan) {
        if (draftPlan == null) return;
        Object rawSlots = draftPlan.get("slots");
        if (!(rawSlots instanceof List<?> list)) return;

        for (Object obj : list) {
            if (!(obj instanceof Map<?, ?> rawSlot)) continue;
            Map<String, Object> slot = (Map<String, Object>) rawSlot;
            CongThuc recipe = null;
            if (slot.get("recipeId") != null) {
                try {
                    recipe = recipeRepo.findById(UUID.fromString(slot.get("recipeId").toString())).orElse(null);
                } catch (Exception ignored) { }
            }
            if (recipe != null) {
                slot.putIfAbsent("difficulty", recipe.getDifficulty());
                RecipeNutritionSummary nut = recipeNutritionService.calculateForRecipe(recipe, recipe.getServings());
                if (nut.matchedIngredientCount() > 0 && nut.perServing() != null) {
                    slot.put("estimatedCalories", Math.round(nut.perServing().calories()));
                    slot.put("proteinG", nut.perServing().protein());
                    slot.put("carbG", nut.perServing().carb());
                    slot.put("fatG", nut.perServing().fat());
                }
                Map<String, Object> verifiedFields = buildVerifiedDishImageCard(slot, recipe);
                slot.put("imageUrl", verifiedFields.get("imageUrl"));
                slot.put("thumbnailUrl", verifiedFields.get("thumbnailUrl"));
                slot.put("verificationStatus", verifiedFields.get("verificationStatus"));
                slot.put("imageType", verifiedFields.get("imageType"));
                slot.put("isAiGeneratedImage", verifiedFields.get("isAiGeneratedImage"));
                slot.put("imageMessage", verifiedFields.get("imageMessage"));
                slot.put("altText", recipe.getName());
            } else {
                slot.put("imageUrl", null);
                slot.put("thumbnailUrl", null);
                slot.put("verificationStatus", "UNVERIFIED");
                slot.put("imageMessage", "Chưa có hình ảnh xác thực cho món ăn này");
                slot.put("altText", String.valueOf(slot.getOrDefault("dishName", "Món ăn SmartCook")));
            }
        }
    }

    private Map<String, Object> buildVerifiedDishImageCard(Map<String, Object> entry, CongThuc recipe) {
        Map<String, Object> card = new LinkedHashMap<>();
        String dishName = recipe != null ? recipe.getName()
                : String.valueOf(entry.getOrDefault("dishName", entry.getOrDefault("name", "Món ăn")));
        if (recipe != null) card.put("recipeId", recipe.getId().toString());
        else if (entry.get("recipeId") != null) card.put("recipeId", entry.get("recipeId").toString());

        card.put("dishName", dishName);
        card.put("name", dishName);
        card.put("altText", dishName);
        card.put("mealType", entry.getOrDefault("mealType", "toi"));
        card.put("mealLabel", entry.getOrDefault("mealLabel",
                recipe != null ? recipe.getCategory() : "Món ăn đề xuất"));
        card.put("minutes", recipe != null ? recipe.getMinutes() : entry.getOrDefault("minutes", 20));
        card.put("difficulty", recipe != null ? recipe.getDifficulty() : entry.getOrDefault("difficulty", "Dễ"));
        card.put("servings", recipe != null ? recipe.getServings() : entry.getOrDefault("servings", 2));
        if (entry.get("estimatedCalories") != null) {
            card.put("estimatedCalories", entry.get("estimatedCalories"));
        } else if (recipe != null) {
            RecipeNutritionSummary nut = recipeNutritionService.calculateForRecipe(recipe, recipe.getServings());
            if (nut.matchedIngredientCount() > 0 && nut.perServing() != null) {
                card.put("estimatedCalories", Math.round(nut.perServing().calories()));
            }
        }

        if (recipe != null && !recipe.getIngredients().isEmpty()) {
            card.put("ingredientsPreview", recipe.getIngredients().stream()
                    .limit(4)
                    .map(NguyenLieuCongThuc::getName)
                    .toList());
        }

        // Nguyên tắc bắt buộc: CHỈ trả imageUrl khi được VERIFIED trong SmartCook
        boolean verified = false;
        String finalUrl = null;
        String finalThumb = null;
        String imgType = null;
        String imgSource = null;
        if (recipe != null) {
            String rawStatus = recipe.getVerificationStatus();
            String rawUrl = recipe.getImageUrl();
            if ("VERIFIED".equalsIgnoreCase(rawStatus) && isSafeDisplayImageUrl(rawUrl)) {
                verified = true;
                finalUrl = rawUrl;
                finalThumb = isSafeDisplayImageUrl(recipe.getThumbnailUrl()) ? recipe.getThumbnailUrl() : rawUrl;
                imgType = recipe.getImageType();
                imgSource = recipe.getImageSource();
            }
        }

        card.put("imageUrl", finalUrl);
        card.put("thumbnailUrl", finalThumb);
        card.put("imageType", imgType);
        card.put("imageSource", imgSource);
        card.put("isAiGeneratedImage", "AI_GENERATED".equalsIgnoreCase(imgType));
        card.put("verificationStatus", verified ? "VERIFIED" : "UNVERIFIED");
        card.put("imageMessage", verified ? null : "Chưa có hình ảnh xác thực cho món ăn này");
        return card;
    }

    private Map<String, Object> resolveOrdinalEntry(String normMsg, List<Map<String, Object>> list) {
        if (list == null || list.isEmpty()) return null;
        Integer targetIndex = null;
        if (normMsg.contains("thu nhat") || normMsg.contains("thu 1") || normMsg.contains("mon 1")
                || normMsg.contains("dau tien")) {
            targetIndex = 0;
        } else if (normMsg.contains("thu hai") || normMsg.contains("thu 2") || normMsg.contains("mon 2")) {
            targetIndex = 1;
        } else if (normMsg.contains("thu ba") || normMsg.contains("thu 3") || normMsg.contains("mon 3")) {
            targetIndex = 2;
        } else if (normMsg.contains("thu tu") || normMsg.contains("thu bon") || normMsg.contains("thu 4") || normMsg.contains("mon 4")) {
            targetIndex = 3;
        } else if (normMsg.contains("thu nam") || normMsg.contains("thu 5") || normMsg.contains("mon 5")) {
            targetIndex = 4;
        } else if (normMsg.contains("mon cuoi") || normMsg.contains("cuoi cung")) {
            targetIndex = list.size() - 1;
        }
        if (targetIndex != null && targetIndex >= 0 && targetIndex < list.size()) {
            return list.get(targetIndex);
        }
        return null;
    }

    private CongThuc resolveContextualRecipe(
            String message,
            Map<String, Object> clientContext,
            Map<String, Object> workingCtx,
            UUID accountId,
            AuthoritativeUserContext ctx
    ) {
        String normMsg = PromptSanitizer.normalizeAscii(message);
        List<Map<String, Object>> suggested = getSuggestedDishes(workingCtx);

        // 1. Ưu tiên Cooking Mode nếu client truyền sẵn cookingRecipeId
        if (clientContext != null && clientContext.get("cookingRecipeId") != null) {
            try {
                CongThuc c = recipeRepo.findById(UUID.fromString(clientContext.get("cookingRecipeId").toString())).orElse(null);
                if (c != null) return c;
            } catch (Exception ignored) { }
        }

        // 2. Giải tham chiếu theo số thứ tự ("món thứ hai", "món đầu", "món cuối")
        Map<String, Object> ord = resolveOrdinalEntry(normMsg, suggested);
        if (ord != null && ord.get("recipeId") != null) {
            try {
                CongThuc c = recipeRepo.findById(UUID.fromString(ord.get("recipeId").toString())).orElse(null);
                if (c != null) return c;
            } catch (Exception ignored) { }
        }

        // 3. Giải theo tên món có trong câu hỏi từ danh sách vừa gợi ý hoặc thư viện DB
        for (Map<String, Object> s : suggested) {
            String dn = PromptSanitizer.normalizeAscii(String.valueOf(s.getOrDefault("dishName", "")));
            if (!dn.isEmpty() && (normMsg.contains(dn) || tokenOverlapCount(normMsg, dn) >= 2)) {
                if (s.get("recipeId") != null) {
                    try {
                        CongThuc c = recipeRepo.findById(UUID.fromString(s.get("recipeId").toString())).orElse(null);
                        if (c != null) return c;
                    } catch (Exception ignored) { }
                }
            }
        }
        for (CongThuc r : filterSafeRecipes(recipeRepo.findAll(), accountId, ctx)) {
            String rn = PromptSanitizer.normalizeAscii(r.getName());
            if (!rn.isEmpty() && (normMsg.contains(rn) || tokenOverlapCount(normMsg, rn) >= 2)) {
                return r;
            }
        }

        // 4. Ngữ cảnh gần nhất ("món này", "món đó")
        Object rawRid = workingCtx.getOrDefault("lastCookingRecipeId", workingCtx.get("lastRecipeId"));
        if (rawRid != null) {
            try {
                return recipeRepo.findById(UUID.fromString(rawRid.toString())).orElse(null);
            } catch (Exception ignored) { }
        }
        return null;
    }

    private HubTurnResult buildCompareSuggestedDishesResult(List<Map<String, Object>> suggestedList) {
        List<Map<String, Object>> sorted = new ArrayList<>(suggestedList);
        sorted.sort((a, b) -> {
            int da = difficultyRank(String.valueOf(a.getOrDefault("difficulty", "Trung bình")));
            int db = difficultyRank(String.valueOf(b.getOrDefault("difficulty", "Trung bình")));
            if (da != db) return Integer.compare(da, db);
            int ma = (a.get("minutes") instanceof Number n) ? n.intValue() : 25;
            int mb = (b.get("minutes") instanceof Number n) ? n.intValue() : 25;
            return Integer.compare(ma, mb);
        });
        Map<String, Object> easiest = sorted.get(0);
        StringBuilder rich = new StringBuilder();
        rich.append("⚖️ Trong các món vừa đề xuất, món dễ và nhanh nhất là **")
                .append(easiest.get("dishName")).append("** (Độ khó: **")
                .append(easiest.getOrDefault("difficulty", "Dễ")).append("** • ⏱️ **")
                .append(easiest.getOrDefault("minutes", 15)).append(" phút**).\n\n");
        for (int i = 0; i < sorted.size(); i++) {
            Map<String, Object> s = sorted.get(i);
            rich.append(i + 1).append(". **").append(s.get("dishName")).append("** — ")
                    .append(s.getOrDefault("difficulty", "Dễ")).append(" • ")
                    .append(s.getOrDefault("minutes", 20)).append(" phút\n");
        }
        rich.append("\n💡 Bạn muốn mình hướng dẫn từng bước cho món nào?");
        return simpleRichResult(rich.toString(), "smartcook_db",
                List.of("Hướng dẫn làm món " + easiest.get("dishName"), "Có hình mấy món đó không?"));
    }

    private String buildDbGroundedCookingReply(CongThuc r, String normMsg) {
        StringBuilder sb = new StringBuilder();
        sb.append("👨‍🍳 **Hướng dẫn nấu món ").append(r.getName()).append("** (⏱️ **")
                .append(r.getMinutes()).append(" phút** • Độ khó: **").append(r.getDifficulty())
                .append("** • ").append(r.getServings()).append(" khẩu phần):\n\n");
        if (!r.getIngredients().isEmpty()) {
            sb.append("🧺 **Nguyên liệu chuẩn bị:**\n");
            for (NguyenLieuCongThuc ing : r.getIngredients()) {
                sb.append("• **").append(ing.getName()).append("**: ")
                        .append(trimQty(ing.getAmount())).append(" ").append(ing.getUnit()).append("\n");
            }
            sb.append("\n");
        }
        if (!normMsg.contains("nguyen lieu") || normMsg.contains("huong dan") || normMsg.contains("cach")) {
            if (!r.getSteps().isEmpty()) {
                sb.append("🔥 **Các bước thực hiện:**\n");
                for (int i = 0; i < r.getSteps().size(); i++) {
                    sb.append(i + 1).append(". ").append(r.getSteps().get(i).getContent()).append("\n");
                }
            }
        }
        sb.append("\n💡 *An toàn thực phẩm:* Nếu món có thịt gia cầm/thịt xay/cá, luôn nấu chín kỹ hoàn toàn (tâm đạt từ 74°C trở lên) trước khi dùng.");
        return sb.toString();
    }

    private static int difficultyRank(String d) {
        String n = PromptSanitizer.normalizeAscii(d);
        if (n.contains("de")) return 0;
        if (n.contains("trung")) return 1;
        return 2;
    }

    private static int tokenOverlapCount(String a, String b) {
        Set<String> stop = Set.of("mon", "cach", "nau", "lam", "hinh", "anh", "xem", "cho", "minh", "co", "khong", "voi", "cua", "nay", "do");
        Set<String> ta = new HashSet<>();
        for (String t : a.split("\\s+")) {
            if (t.length() >= 2 && !stop.contains(t)) ta.add(t);
        }
        int hits = 0;
        for (String t : b.split("\\s+")) {
            if (t.length() >= 2 && !stop.contains(t) && ta.contains(t)) hits++;
        }
        return hits;
    }

    private static String mealLabelForType(String type) {
        return switch (type == null ? "" : type.toLowerCase(Locale.ROOT)) {
            case "sang" -> "Bữa sáng";
            case "trua" -> "Bữa trưa";
            case "phu" -> "Bữa phụ";
            default -> "Bữa tối";
        };
    }
}
