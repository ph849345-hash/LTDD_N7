package vn.smartcook.common;

import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.LocalDate;
import java.util.*;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.Resource;
import org.springframework.core.io.UrlResource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.ai.AiActionPreviewService;
import vn.smartcook.ai.AiRateLimiter;
import vn.smartcook.ai.SmartCookAiHubService;
import vn.smartcook.nutrition.NutritionFoodService;
import vn.smartcook.nutrition.NutritionWorkflowDtos.IngredientLookupInput;
import vn.smartcook.nutrition.NutritionWorkflowDtos.IngredientNutritionBreakdown;
import vn.smartcook.recipe.RecipeImageService;

@RestController
@RequestMapping("/api/ai")
public class AiController {
    private static final Logger log = LoggerFactory.getLogger(AiController.class);
    private static final long MAX_IMAGE_BYTES = 15L * 1024L * 1024L;
    private static final Set<String> ALLOWED_CHAT_IMAGE_EXT = Set.of("jpg", "jpeg", "png", "webp", "gif", "heic", "heif");
    public static final Path AI_CHAT_UPLOAD_DIR = Paths.get("uploads", "ai-chat").toAbsolutePath().normalize();

    private final AiProperties properties;
    private final GeminiVisionService geminiVisionService;
    private final NutritionFoodService nutritionFoodService;
    private SmartCookAiHubService aiHubService;
    private AiActionPreviewService actionPreviewService;
    private AiRateLimiter rateLimiter;
    private RecipeImageService recipeImageService;

    public AiController(AiProperties properties, GeminiVisionService geminiVisionService) {
        this(properties, geminiVisionService, null);
    }

    @Autowired
    public AiController(
            AiProperties properties,
            GeminiVisionService geminiVisionService,
            NutritionFoodService nutritionFoodService
    ) {
        this.properties = properties;
        this.geminiVisionService = geminiVisionService;
        this.nutritionFoodService = nutritionFoodService;
    }

    @Autowired(required = false)
    public void setAiHubComponents(
            SmartCookAiHubService aiHubService,
            AiActionPreviewService actionPreviewService,
            AiRateLimiter rateLimiter
    ) {
        this.aiHubService = aiHubService;
        this.actionPreviewService = actionPreviewService;
        this.rateLimiter = rateLimiter;
    }

    @Autowired(required = false)
    public void setRecipeImageService(RecipeImageService recipeImageService) {
        this.recipeImageService = recipeImageService;
    }

    public record ChatRequest(
            String message,
            Map<String, Object> context,
            List<Map<String, String>> history,
            UUID sessionId,
            List<String> imageUrls,
            String mode
    ) {
        public ChatRequest(String message) {
            this(message, null, null, null, null, null);
        }

        public ChatRequest(String message, Map<String, Object> context) {
            this(message, context, null, null, null, null);
        }

        public ChatRequest(String message, Map<String, Object> context, List<Map<String, String>> history) {
            this(message, context, history, null, null, null);
        }

        public ChatRequest(String message, Map<String, Object> context, List<Map<String, String>> history, UUID sessionId) {
            this(message, context, history, sessionId, null, null);
        }
    }

    @PostMapping(value = "/chat/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public Map<String, Object> uploadChatImage(
            @RequestParam(value = "image", required = false) MultipartFile image,
            @RequestParam(value = "file", required = false) MultipartFile file,
            HttpServletRequest request
    ) throws IOException {
        UUID accountId = requireAccountId(request);
        if (rateLimiter != null) rateLimiter.checkAllowed("vision", accountId.toString(), 20);
        MultipartFile targetFile = (image != null && !image.isEmpty()) ? image : file;
        if (targetFile == null || targetFile.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng chọn ảnh để đính kèm.");
        }
        if (targetFile.getSize() > MAX_IMAGE_BYTES) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ảnh quá lớn (tối đa 15MB).");
        }
        byte[] bytes = targetFile.getBytes();
        String savedUrl = storeChatImageBytes(bytes, targetFile.getOriginalFilename(), targetFile.getContentType());
        return Map.of(
                "imageUrl", savedUrl,
                "alt", "Ảnh người dùng gửi",
                "mimeType", targetFile.getContentType() != null ? targetFile.getContentType() : "image/jpeg"
        );
    }

    @GetMapping("/media/{filename:.+}")
    public ResponseEntity<Resource> serveChatMedia(@PathVariable String filename) throws IOException {
        Path file = AI_CHAT_UPLOAD_DIR.resolve(filename).normalize();
        if (!file.startsWith(AI_CHAT_UPLOAD_DIR) || !Files.exists(file) || !Files.isRegularFile(file)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy ảnh hội thoại.");
        }
        Resource resource = new UrlResource(file.toUri());
        String contentType = Files.probeContentType(file);
        if (contentType == null || contentType.isBlank()) {
            contentType = fallbackImageMime(filename);
        }
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(contentType))
                .header(HttpHeaders.CACHE_CONTROL, "public, max-age=86400")
                .body(resource);
    }

    public static String storeChatImageBytes(byte[] bytes, String originalFilename, String contentType) throws IOException {
        String ext = resolveChatImageExt(originalFilename, contentType);
        Files.createDirectories(AI_CHAT_UPLOAD_DIR);
        String storedName = UUID.randomUUID() + "." + ext;
        Path target = AI_CHAT_UPLOAD_DIR.resolve(storedName).normalize();
        if (!target.startsWith(AI_CHAT_UPLOAD_DIR)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Đường dẫn ảnh không hợp lệ.");
        }
        Files.write(target, bytes);
        return "/api/ai/media/" + storedName;
    }

    private static String resolveChatImageExt(String originalFilename, String contentType) {
        String ext = null;
        if (originalFilename != null && originalFilename.contains(".")) {
            ext = originalFilename.substring(originalFilename.lastIndexOf('.') + 1).trim().toLowerCase(Locale.ROOT);
        }
        if (ext == null || !ALLOWED_CHAT_IMAGE_EXT.contains(ext)) {
            String ct = contentType == null ? "" : contentType.toLowerCase(Locale.ROOT);
            if (ct.contains("png")) ext = "png";
            else if (ct.contains("webp")) ext = "webp";
            else if (ct.contains("gif")) ext = "gif";
            else if (ct.contains("heic")) ext = "heic";
            else if (ct.contains("heif")) ext = "heif";
            else ext = "jpg";
        }
        return ext;
    }

    private static String fallbackImageMime(String filename) {
        String lower = filename.toLowerCase(Locale.ROOT);
        if (lower.endsWith(".png")) return "image/png";
        if (lower.endsWith(".webp")) return "image/webp";
        if (lower.endsWith(".gif")) return "image/gif";
        if (lower.endsWith(".heic")) return "image/heic";
        if (lower.endsWith(".heif")) return "image/heif";
        return "image/jpeg";
    }

    public ResponseEntity<Map<String, Object>> recognizeIngredients(MultipartFile image) {
        return recognizeIngredients(image, false, null);
    }

    public ResponseEntity<Map<String, Object>> recognizeIngredients(
            MultipartFile image,
            boolean stagePreview,
            HttpServletRequest request) {
        return recognizeIngredients(image, stagePreview, false, null, null, request);
    }

    @PostMapping("/ingredients/recognize")
    public ResponseEntity<Map<String, Object>> recognizeIngredients(
            @RequestParam(value = "image", required = false) MultipartFile image,
            @RequestParam(value = "stagePreview", defaultValue = "false") boolean stagePreview,
            @RequestParam(value = "persistToChat", defaultValue = "false") boolean persistToChat,
            @RequestParam(value = "sessionId", required = false) UUID sessionId,
            @RequestParam(value = "userMessage", required = false) String userMessage,
            HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (rateLimiter != null && accountId != null) {
            rateLimiter.checkAllowed("vision", accountId.toString(), 12);
        }
        if (image == null || image.isEmpty()) {
            return ResponseEntity.badRequest().body(Map.of(
                    "message", "Vui lòng chọn hoặc chụp một bức ảnh nguyên liệu để AI nhận diện."
            ));
        }
        if (image.getSize() > MAX_IMAGE_BYTES) {
            return ResponseEntity.badRequest().body(Map.of(
                    "message", "Ảnh quá lớn (tối đa 15MB). Vui lòng chọn ảnh nhẹ hơn."
            ));
        }
        if (!properties.isReady()) {
            return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(Map.of(
                    "message",
                    "Nhận diện AI thật chưa được kích hoạt. Vui lòng thêm AI_ENABLED=true và AI_API_KEY (Gemini API Key) vào backend/.env rồi khởi động lại Backend."
            ));
        }

        try {
            byte[] bytes = image.getBytes();
            GeminiVisionService.RecognitionOutcome outcome =
                    geminiVisionService.recognizeIngredientsWithModel(bytes, image.getContentType());

            List<Map<String, Object>> suggestedItems = new ArrayList<>();
            int freshCount = 0;
            int expiringCount = 0;
            int spoiledCount = 0;
            int remotePhotoBudget = 4;
            for (var item : outcome.items()) {
                String status = item.freshnessStatus() != null ? item.freshnessStatus() : "tuoi";
                LocalDate expiryDate = "hong".equals(status)
                        ? LocalDate.now().minusDays(1)
                        : LocalDate.now().plusDays(Math.max(1, item.shelfLifeDays()));
                if ("hong".equals(status)) {
                    spoiledCount++;
                } else if ("sap_hong".equals(status) || item.shelfLifeDays() <= 2) {
                    expiringCount++;
                } else {
                    freshCount++;
                }
                Map<String, Object> mapped = makeItem(
                        item.name(),
                        item.quantity(),
                        item.unit(),
                        item.category(),
                        expiryDate,
                        status,
                        item.freshnessNote(),
                        remotePhotoBudget > 0
                );
                if (Boolean.TRUE.equals(mapped.remove("_usedRemotePhoto"))) {
                    remotePhotoBudget--;
                }
                suggestedItems.add(mapped);
            }

            String message;
            if (suggestedItems.isEmpty()) {
                message = "AI không thấy nguyên liệu thực phẩm nào rõ ràng trong ảnh. Hãy thử mở sáng đèn và chụp gần hơn từng ngăn.";
            } else {
                message = "AI nhận diện " + suggestedItems.size()
                        + " thực phẩm (" + freshCount + " tươi, " + expiringCount + " sắp hỏng cần dùng sớm"
                        + (spoiledCount > 0 ? ", " + spoiledCount + " có dấu hiệu hỏng không nên ăn" : "")
                        + "). Hãy kiểm tra khối lượng thực tế trước khi lưu!";
            }

            Map<String, Object> response = new LinkedHashMap<>();
            response.put("status", "SUCCESS");
            response.put("provider", "Google Gemini (" + outcome.modelUsed() + ")");
            response.put("detectedCount", suggestedItems.size());
            response.put("freshCount", freshCount);
            response.put("expiringCount", expiringCount);
            response.put("spoiledCount", spoiledCount);
            response.put("suggestedItems", suggestedItems);
            response.put("weightNotice",
                    "AI nhận diện tên, tình trạng tươi/sắp hỏng và ước lượng khẩu phần; hãy chỉnh lại gram thực tế để tính đúng calo.");
            response.put("message", message);

            Map<String, Object> actionPreviewDto = null;
            if (stagePreview && accountId != null && actionPreviewService != null && !suggestedItems.isEmpty()) {
                List<Map<String, Object>> edibleItems = suggestedItems.stream()
                        .filter(i -> Boolean.TRUE.equals(i.get("edible")))
                        .peek(i -> i.put("selected", true))
                        .toList();
                if (!edibleItems.isEmpty()) {
                    var staged = actionPreviewService.stageAction(
                            accountId, sessionId, AiActionPreviewService.ACTION_ADD_FRIDGE_ITEMS,
                            "Lưu " + edibleItems.size() + " nguyên liệu từ ảnh vào Tủ lạnh",
                            "Kiểm tra tên, số lượng, hạn dùng rồi bấm Lưu vào Tủ lạnh.",
                            Map.of("items", edibleItems));
                    actionPreviewDto = actionPreviewService.toDto(staged);
                    response.put("actionPreview", actionPreviewDto);
                }
            }
            if (persistToChat && accountId != null && aiHubService != null) {
                String savedImageUrl = storeChatImageBytes(bytes, image.getOriginalFilename(), image.getContentType());
                UUID savedSessionId = aiHubService.recordFridgeScanTurn(
                        accountId,
                        sessionId,
                        savedImageUrl,
                        userMessage,
                        outcome.modelUsed(),
                        suggestedItems,
                        actionPreviewDto
                );
                response.put("sessionId", savedSessionId.toString());
                response.put("imageUrl", savedImageUrl);
            }

            return ResponseEntity.ok(response);
        } catch (IllegalStateException e) {
            log.warn("POST /api/ai/ingredients/recognize failed (502): {}", e.getMessage());
            return ResponseEntity.status(HttpStatus.BAD_GATEWAY).body(Map.of(
                    "message", e.getMessage()
            ));
        } catch (Exception e) {
            log.error("POST /api/ai/ingredients/recognize failed (500): {}", e.getMessage(), e);
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body(Map.of(
                    "message", "Không thể đọc dữ liệu ảnh tải lên: " + e.getMessage()
            ));
        }
    }

    @PostMapping("/meals/recognize")
    public ResponseEntity<Map<String, Object>> recognizeMealNutrition(
            @RequestParam(value = "image", required = false) MultipartFile image,
            @RequestParam(value = "mealType", required = false) String mealType,
            @RequestParam(value = "sessionId", required = false) UUID sessionId,
            @RequestParam(value = "userMessage", required = false) String userMessage,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        if (rateLimiter != null) rateLimiter.checkAllowed("vision", accountId.toString(), 12);
        if (image == null || image.isEmpty()) {
            return ResponseEntity.badRequest().body(Map.of("message", "Vui lòng chọn ảnh bữa ăn để phân tích dinh dưỡng."));
        }
        if (image.getSize() > MAX_IMAGE_BYTES) {
            return ResponseEntity.badRequest().body(Map.of("message", "Ảnh quá lớn (tối đa 15MB)."));
        }
        if (aiHubService == null) {
            return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(Map.of("message", "Dịch vụ phân tích bữa ăn chưa sẵn sàng."));
        }
        try {
            byte[] bytes = image.getBytes();
            String savedUrl = storeChatImageBytes(bytes, image.getOriginalFilename(), image.getContentType());
            return ResponseEntity.ok(aiHubService.recognizeMealAndStageLog(
                    accountId, bytes, image.getContentType(), mealType, sessionId, savedUrl, userMessage));
        } catch (ResponseStatusException ex) {
            throw ex;
        } catch (Exception e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Không thể đọc dữ liệu ảnh tải lên.");
        }
    }

    public ResponseEntity<Map<String, Object>> chat(ChatRequest body) {
        return chat(body, null);
    }

    @PostMapping("/chat")
    public ResponseEntity<Map<String, Object>> chat(
            @RequestBody(required = false) ChatRequest body,
            HttpServletRequest request
    ) {
        String message = (body != null && body.message() != null) ? body.message() : "";
        Map<String, Object> context = body != null ? body.context() : null;
        List<Map<String, String>> history = body != null ? body.history() : null;
        UUID sessionId = body != null ? body.sessionId() : null;
        List<String> imageUrls = body != null ? body.imageUrls() : null;
        String mode = body != null ? body.mode() : null;

        UUID accountId = getAccountId(request);
        if (rateLimiter != null && accountId != null) {
            rateLimiter.checkAllowed("chat", accountId.toString(), 35);
        }
        if (accountId != null && aiHubService != null) {
            return ResponseEntity.ok(aiHubService.processChat(
                    accountId, sessionId, message, context, history, imageUrls, mode));
        }

        Optional<GeminiVisionService.ChatOutcome> liveOutcome =
                geminiVisionService.chatDetailed(message, context, history);
        String answer;
        String richAnswer;
        String provider;
        String modelUsed = null;
        List<String> suggestedFollowUps = new ArrayList<>();

        if (liveOutcome.isPresent()) {
            answer = liveOutcome.get().reply();
            richAnswer = liveOutcome.get().richReply();
            provider = "gemini";
            modelUsed = liveOutcome.get().modelUsed();
            suggestedFollowUps.addAll(buildDynamicSuggestions(message, history));
        } else {
            AiChatContext.Reply fallback = AiChatContext.fallbackReply(message, context);
            answer = GeminiVisionService.cleanAiChatText(fallback.answer());
            richAnswer = GeminiVisionService.formatRichAiChatText(
                    fallback.richAnswer() != null ? fallback.richAnswer() : fallback.answer());
            provider = "fallback";
            suggestedFollowUps.addAll(fallback.suggestions());
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("reply", answer);
        res.put("richReply", richAnswer);
        res.put("provider", provider);
        if (modelUsed != null) {
            res.put("model", modelUsed);
        }
        res.put("aiConfigured", properties.isReady());
        res.put("suggestions", suggestedFollowUps);
        res.put("timestamp", new Date().toString());

        return ResponseEntity.ok(res);
    }

    @PostMapping("/community/draft")
    public Map<String, Object> draftCommunityPost(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        if (rateLimiter != null) rateLimiter.checkAllowed("chat", accountId.toString(), 25);
        if (aiHubService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "SmartCook AI Hub chưa sẵn sàng.");
        }
        String description = body != null && body.get("description") != null ? body.get("description").toString() : "";
        String dishName = body != null && body.get("dishName") != null ? body.get("dishName").toString() : "";
        String imageUrl = body != null && body.get("imageUrl") != null ? body.get("imageUrl").toString() : "";
        String privacy = body != null && body.get("privacy") != null ? body.get("privacy").toString() : "public";
        return aiHubService.draftCommunityPost(accountId, description, dishName, imageUrl, privacy);
    }

    @GetMapping("/conversations")
    public Map<String, Object> listConversations(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        return Map.of("conversations", aiHubService != null ? aiHubService.listConversations(accountId) : List.of());
    }

    @GetMapping("/conversations/{sessionId}/messages")
    public Map<String, Object> getConversationMessages(
            @PathVariable UUID sessionId,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        if (aiHubService == null) return Map.of("messages", List.of());
        return Map.of("messages", aiHubService.getConversationMessages(accountId, sessionId));
    }

    @DeleteMapping("/conversations/{sessionId}")
    public Map<String, Object> deleteConversation(@PathVariable UUID sessionId, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        if (aiHubService != null) aiHubService.deleteConversation(accountId, sessionId);
        return Map.of("deleted", true, "message", "Đã xóa lịch sử trò chuyện.");
    }

    @GetMapping("/actions")
    public Map<String, Object> listActions(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        return Map.of("actions", actionPreviewService != null ? actionPreviewService.listRecentActions(accountId) : List.of());
    }

    @GetMapping("/actions/{actionId}")
    public Map<String, Object> getAction(@PathVariable UUID actionId, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        if (actionPreviewService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Hệ thống xem trước hành động chưa sẵn sàng.");
        }
        return actionPreviewService.getAction(accountId, actionId);
    }

    @PostMapping("/actions/{actionId}/confirm")
    public Map<String, Object> confirmAction(
            @PathVariable UUID actionId,
            @RequestBody(required = false) Map<String, Object> overrides,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        if (rateLimiter != null) rateLimiter.checkAllowed("action", accountId.toString(), 30);
        if (actionPreviewService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Hệ thống xem trước hành động chưa sẵn sàng.");
        }
        return actionPreviewService.confirmAction(accountId, actionId, overrides);
    }

    @PostMapping("/actions/{actionId}/cancel")
    public Map<String, Object> cancelAction(@PathVariable UUID actionId, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        if (actionPreviewService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Hệ thống xem trước hành động chưa sẵn sàng.");
        }
        return actionPreviewService.cancelAction(accountId, actionId);
    }

    private UUID getAccountId(HttpServletRequest request) {
        if (request == null) return null;
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }

    private UUID requireAccountId(HttpServletRequest request) {
        UUID id = getAccountId(request);
        if (id == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Bạn cần đăng nhập để sử dụng SmartCook AI.");
        }
        return id;
    }

    private static List<String> buildDynamicSuggestions(String message, List<Map<String, String>> history) {
        if (!AiChatContext.isCookingOrFoodIntent(message, history)) {
            if (AiChatContext.isEmotionalOrSupportMessage(message)) {
                return List.of(
                        "Mình muốn kể thêm một chút",
                        "Gợi ý cách thư giãn cho đỡ mệt",
                        "Lát nữa gợi ý món nhẹ cho mình nhé");
            }
            return List.of(
                    "Trò chuyện tiếp nhé",
                    "Hôm nay nên nấu món gì?",
                    "Món nhanh gọn dưới 15 phút");
        }
        String q = message == null ? "" : message.toLowerCase(Locale.ROOT);
        if (q.contains("sơ chế") || q.contains("bảo quản")) {
            return List.of("Cách nêm gia vị chuẩn hơn?", "Gợi ý món ít dầu mỡ", "Thay thế nguyên liệu khác");
        }
        if (q.contains("mặn") || q.contains("nhạt") || q.contains("cháy") || q.contains("cứu")) {
            return List.of("Mẹo chữa món quá cay/chua", "Món ăn kèm dễ làm", "Cách giữ món nóng lâu");
        }
        if (q.contains("ngân sách") || q.contains("tiết kiệm")) {
            return List.of("Lên thực đơn 3 ngày tiết kiệm", "Thay nguyên liệu đắt tiền", "Món giàu đạm giá rẻ");
        }
        return List.of("Hướng dẫn chi tiết hơn món 1", "Có thể thay nguyên liệu nào?", "Món khác nhanh gọn hơn");
    }

    private Map<String, Object> makeItem(
            String name,
            double quantity,
            String unit,
            String category,
            LocalDate expiry,
            String freshnessStatus,
            String freshnessNote,
            boolean allowRemotePhoto
    ) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("name", name);
        m.put("quantity", quantity);
        m.put("unit", unit);
        m.put("category", category);
        m.put("expiryDate", expiry.toString());
        m.put("freshnessStatus", freshnessStatus);
        m.put("freshnessNote", freshnessNote != null ? freshnessNote : "");
        m.put("edible", !"hong".equals(freshnessStatus));

        if (recipeImageService != null) {
            String cachedPhoto = recipeImageService.resolveOrFetchIngredientPhoto(name, category, false);
            if (cachedPhoto != null && !cachedPhoto.isBlank()) {
                m.put("imageUrl", cachedPhoto);
            } else if (allowRemotePhoto) {
                String fetchedPhoto = recipeImageService.resolveOrFetchIngredientPhoto(name, category, true);
                if (fetchedPhoto != null && !fetchedPhoto.isBlank()) {
                    m.put("imageUrl", fetchedPhoto);
                }
                m.put("_usedRemotePhoto", true);
            }
        }

        if (nutritionFoodService != null) {
            String preferredState = "Thức ăn thừa".equalsIgnoreCase(category) ? "chin" : null;
            IngredientNutritionBreakdown breakdown = nutritionFoodService.evaluateIngredient(
                    new IngredientLookupInput(name, quantity, unit, null, preferredState, null));
            m.put("foodId", breakdown.foodId() != null ? breakdown.foodId().toString() : null);
            m.put("matchedFoodName", breakdown.matchedFoodName());
            m.put("cookingState", breakdown.cookingState());
            m.put("cookingStateLabel", breakdown.cookingStateLabel());
            m.put("hasNutritionData", breakdown.hasNutritionData());
            m.put("weightGrams", breakdown.weightGrams());
            m.put("weightEstimated", true);
            m.put("dataSource", breakdown.dataSource());
            m.put("nutritionNotice", breakdown.notice());
            if (breakdown.hasNutritionData() && breakdown.per100g() != null) {
                m.put("caloriesPer100g", breakdown.per100g().calories());
                m.put("proteinPer100g", breakdown.per100g().protein());
                m.put("carbPer100g", breakdown.per100g().carb());
                m.put("fatPer100g", breakdown.per100g().fat());
                m.put("fiberPer100g", breakdown.per100g().fiber());
                m.put("sugarPer100g", breakdown.per100g().sugar());
                m.put("sodiumMgPer100g", breakdown.per100g().sodiumMg());
            }
            if (breakdown.hasNutritionData() && breakdown.total() != null) {
                m.put("totalCalories", breakdown.total().calories());
            }
        }
        return m;
    }
}
