package vn.smartcook.common;

import java.time.LocalDate;
import java.util.*;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import vn.smartcook.nutrition.NutritionFoodService;
import vn.smartcook.nutrition.NutritionWorkflowDtos.IngredientLookupInput;
import vn.smartcook.nutrition.NutritionWorkflowDtos.IngredientNutritionBreakdown;

@RestController
@RequestMapping("/api/ai")
public class AiController {
    private static final Logger log = LoggerFactory.getLogger(AiController.class);
    private static final long MAX_IMAGE_BYTES = 15L * 1024L * 1024L;

    private final AiProperties properties;
    private final GeminiVisionService geminiVisionService;
    private final NutritionFoodService nutritionFoodService;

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

    public record ChatRequest(String message, Map<String, Object> context) {
        public ChatRequest(String message) {
            this(message, null);
        }
    }

    @PostMapping("/ingredients/recognize")
    public ResponseEntity<Map<String, Object>> recognizeIngredients(
            @RequestParam(value = "image", required = false) MultipartFile image) {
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
            for (var item : outcome.items()) {
                suggestedItems.add(makeItem(
                        item.name(),
                        item.quantity(),
                        item.unit(),
                        item.category(),
                        LocalDate.now().plusDays(item.shelfLifeDays())
                ));
            }

            String message = suggestedItems.isEmpty()
                    ? "AI không thấy nguyên liệu thực phẩm nào rõ ràng trong ảnh. Hãy thử chụp gần và đủ sáng hơn."
                    : "AI đã nhận diện " + suggestedItems.size()
                            + " nguyên liệu/gia vị và tra cứu dinh dưỡng chuẩn trên 100g. Hãy nhập khối lượng thực tế và xác nhận trước khi lưu vào tủ lạnh.";

            Map<String, Object> response = new LinkedHashMap<>();
            response.put("status", "SUCCESS");
            response.put("provider", "Google Gemini (" + outcome.modelUsed() + ")");
            response.put("detectedCount", suggestedItems.size());
            response.put("suggestedItems", suggestedItems);
            response.put("weightNotice",
                    "AI chỉ nhận diện nguyên liệu từ ảnh, không thể đo chính xác khối lượng thực tế. Vui lòng nhập gram thực tế để tính đúng calo.");
            response.put("message", message);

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

    @PostMapping("/chat")
    public ResponseEntity<Map<String, Object>> chat(@RequestBody(required = false) ChatRequest body) {
        String message = (body != null && body.message() != null) ? body.message() : "";
        Map<String, Object> context = body != null ? body.context() : null;

        Optional<String> liveReply = geminiVisionService.chat(message, context);
        String answer;
        List<String> suggestedFollowUps = new ArrayList<>();

        if (liveReply.isPresent()) {
            answer = liveReply.get();
            suggestedFollowUps.addAll(List.of("Hôm nay nên nấu món gì?", "Cứu món mặn/nhạt/cháy", "Món theo ngân sách"));
        } else {
            AiChatContext.Reply fallback = AiChatContext.fallbackReply(message, context);
            answer = fallback.answer();
            suggestedFollowUps.addAll(fallback.suggestions());
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("reply", answer);
        res.put("suggestions", suggestedFollowUps);
        res.put("timestamp", new Date().toString());

        return ResponseEntity.ok(res);
    }

    private Map<String, Object> makeItem(String name, double quantity, String unit, String category, LocalDate expiry) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("name", name);
        m.put("quantity", quantity);
        m.put("unit", unit);
        m.put("category", category);
        m.put("expiryDate", expiry.toString());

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
