package vn.smartcook.common;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.*;
import javax.imageio.ImageIO;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

@Service
public class GeminiVisionService {
    private static final Logger log = LoggerFactory.getLogger(GeminiVisionService.class);
    private static final int OPTIMIZE_THRESHOLD_BYTES = 350_000;
    private static final int MAX_IMAGE_DIMENSION = 1024;

    public record RecognizedIngredient(
            String name,
            double quantity,
            String unit,
            String category,
            int shelfLifeDays
    ) { }

    public record LeftoverDishIdea(
            String name,
            String reason,
            List<String> usedIngredients,
            int minutes,
            String quickSteps
    ) { }

    public record GeneratedRecipeIngredient(
            String name,
            double amount,
            String unit
    ) { }

    public record GeneratedRecipe(
            String name,
            String category,
            int prepMinutes,
            int cookMinutes,
            String difficulty,
            int cost,
            int servings,
            String description,
            String imageSearchQuery,
            List<GeneratedRecipeIngredient> ingredients,
            List<String> steps
    ) { }

    @FunctionalInterface
    public interface Transport {
        HttpResult postJson(String url, Map<String, String> headers, String jsonBody)
                throws IOException, InterruptedException;
    }

    public record HttpResult(int statusCode, String body) { }

    private static final String INTERACTIONS_API_REVISION = "2026-05-20";
    private static final List<String> FALLBACK_MODELS = List.of(
            "gemini-3.5-flash-lite",
            "gemini-3.1-flash-lite",
            "gemini-3.6-flash",
            "gemini-3.8-flash"
    );

    private static final String INGREDIENT_RECOGNITION_PROMPT = """
            Bạn là chuyên gia nhận diện thực phẩm, nguyên liệu nấu ăn và thức ăn thừa trong tủ lạnh cho ứng dụng SmartCook.
            Hãy quan sát kỹ hình ảnh được gửi kèm và liệt kê CHÍNH XÁC từng nguyên liệu thực phẩm HOẶC món ăn thừa/món đã nấu chín thật sự nhìn thấy trong ảnh.
            Quy tắc bắt buộc:
            1. KHÔNG bịa thêm thực phẩm không có trong ảnh. Nếu không thấy thực phẩm nào, trả về mảng items rỗng [].
            2. Đếm chính xác số lượng nhìn thấy (ví dụ: 1 trái cà chua -> quantity: 1, 3 quả trứng gà -> quantity: 3, 1 bó rau -> quantity: 1, 1 đĩa thịt kho -> quantity: 1).
            3. Tên viết bằng tiếng Việt tự nhiên, ngắn gọn:
               - Nguyên liệu tươi: "Cà chua", "Chuối", "Trứng gà", "Cần ô", "Cà rốt", "Thịt heo".
               - Nếu thấy THỨC ĂN THỪA / MÓN ĐÃ NẤU CHÍN đựng trong đĩa, tô, bát, hộp nhựa/thủy tinh hoặc nồi (ví dụ cơm nguội, thịt kho, cá chiên, canh, rau xào...), hãy nhận diện cụ thể tên món (ví dụ: "Cơm nguội", "Thịt kho còn dư", "Cá chiên còn dư", "Rau xào còn dư", hoặc "Thức ăn thừa" nếu khó xác định tên món).
            4. Đơn vị dùng tiếng Việt phổ thông phù hợp loại thực phẩm:
               - Rau lá: "bó"; củ: "củ"; trái cây/cà chua/trứng: "quả" hoặc "trái";
               - Đồ đóng gói/lỏng: "hộp", "chai", "lon", "hũ", "gói", "túi", "vỉ", "ml", "lít";
               - Thịt/cá/khối lượng: "g", "kg", "miếng", "con";
               - Thức ăn thừa / món đã nấu chín: "đĩa", "tô", "chén", "hộp", "phần", "nồi".
            5. Phân loại category thuộc đúng một trong các giá trị sau: "Rau củ", "Trái cây", "Thức ăn thừa", "Thực phẩm", "Thịt & Hải sản", "Sữa & Đồ uống", "Gia vị", "Khác".
            6. Ước lượng shelfLifeDays là số ngày bảo quản hợp lý trong tủ lạnh (từ 1 đến 30). Với "Thức ăn thừa" / món đã nấu chín, thường đặt 1 hoặc 2 ngày.
            Chỉ trả về JSON hợp lệ theo đúng schema đã định nghĩa.
            """;

    private final AiProperties properties;
    private final ObjectMapper objectMapper;
    private final Transport transport;

    @Autowired
    public GeminiVisionService(AiProperties properties, ObjectMapper objectMapper) {
        this(properties, objectMapper, defaultHttpTransport());
    }

    public GeminiVisionService(AiProperties properties, ObjectMapper objectMapper, Transport transport) {
        this.properties = properties;
        this.objectMapper = objectMapper;
        this.transport = transport;
    }

    private static Transport defaultHttpTransport() {
        HttpClient client = HttpClient.newBuilder()
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(8))
                .build();
        return (url, headers, jsonBody) -> {
            HttpRequest.Builder req = HttpRequest.newBuilder()
                    .uri(URI.create(url))
                    .timeout(Duration.ofSeconds(22))
                    .POST(HttpRequest.BodyPublishers.ofString(jsonBody));
            headers.forEach(req::header);
            HttpResponse<String> resp = client.send(req.build(), HttpResponse.BodyHandlers.ofString());
            return new HttpResult(resp.statusCode(), resp.body() != null ? resp.body() : "");
        };
    }

    public record RecognitionOutcome(String modelUsed, List<RecognizedIngredient> items) { }

    public List<RecognizedIngredient> recognizeIngredients(byte[] imageBytes, String mimeType) {
        return recognizeIngredientsWithModel(imageBytes, mimeType).items();
    }

    private record PreparedImage(byte[] bytes, String mimeType) { }

    public RecognitionOutcome recognizeIngredientsWithModel(byte[] imageBytes, String mimeType) {
        PreparedImage prepared = prepareImageForVision(imageBytes, mimeType);
        String base64 = Base64.getEncoder().encodeToString(prepared.bytes());
        List<String> candidates = candidateModels();
        IllegalStateException lastRetryableError = null;
        long deadlineNanos = System.nanoTime() + Duration.ofSeconds(50).toNanos();

        for (int i = 0; i < candidates.size(); i++) {
            String model = candidates.get(i);
            if (i > 0 && System.nanoTime() >= deadlineNanos) {
                log.warn("Gemini Vision skipped remaining fallback models starting at {} (50s deadline reached)", model);
                break;
            }
            String endpoint = resolveEndpointForModel(model);
            try {
                Map<String, Object> requestBody = isGenerateContentEndpoint(endpoint)
                        ? buildGenerateContentVisionPayload(prepared.mimeType(), base64)
                        : buildInteractionsVisionPayload(model, prepared.mimeType(), base64);

                Map<String, String> headers = new LinkedHashMap<>();
                headers.put("Content-Type", "application/json; charset=UTF-8");
                headers.put("x-goog-api-key", properties.getApiKey().trim());
                if (!isGenerateContentEndpoint(endpoint)) {
                    headers.put("Api-Revision", INTERACTIONS_API_REVISION);
                }

                String payloadJson = objectMapper.writeValueAsString(requestBody);
                log.info("Calling Gemini Vision model={} mime={} bytes={}",
                        model, prepared.mimeType(), prepared.bytes().length);
                HttpResult result = postWithSingleIoRetry(model, endpoint, headers, payloadJson, i == 0);
                if (result.statusCode() >= 400) {
                    String errMsg = extractErrorMessage(result.statusCode(), result.body());
                    log.warn("Gemini Vision model={} returned HTTP {}: {}", model, result.statusCode(), errMsg);
                    IllegalStateException err = new IllegalStateException(errMsg);
                    if (isFallbackEligibleStatus(result.statusCode())) {
                        lastRetryableError = err;
                        continue;
                    }
                    throw err;
                }

                String modelText = extractModelText(result.body());
                List<RecognizedIngredient> items = parseIngredientsJson(modelText);
                log.info("Gemini Vision model={} succeeded with {} items", model, items.size());
                return new RecognitionOutcome(model, items);
            } catch (IllegalStateException e) {
                // Giữ nguyên lỗi cấu hình/key (400/401/403); còn lỗi rỗng văn bản từ model thì thử fallback model kế tiếp
                if (e.getMessage() != null && e.getMessage().contains("không trả về nội dung văn bản hợp lệ")) {
                    log.warn("Gemini Vision model={} returned empty/non-text output, trying fallback...", model);
                    lastRetryableError = e;
                    continue;
                }
                log.warn("Gemini Vision model={} fatal error: {}", model, e.getMessage());
                throw e;
            } catch (java.net.http.HttpTimeoutException e) {
                log.warn("Gemini Vision model={} timed out", model);
                lastRetryableError = new IllegalStateException("Gemini AI phản hồi quá thời gian chờ.", e);
            } catch (IOException e) {
                log.warn("Gemini Vision model={} I/O or JSON parse error ({}): {}",
                        model, e.getClass().getSimpleName(), e.getMessage());
                lastRetryableError = new IllegalStateException(
                        "Không thể kết nối hoặc đọc kết quả từ Gemini AI (" + e.getClass().getSimpleName() + ").", e);
            } catch (Exception e) {
                log.warn("Gemini Vision model={} unexpected error ({}): {}",
                        model, e.getClass().getSimpleName(), e.getMessage());
                throw new IllegalStateException("Không thể phân tích ảnh qua Gemini AI: " + e.getMessage(), e);
            }
        }

        if (lastRetryableError != null) {
            throw lastRetryableError;
        }
        throw new IllegalStateException("Không thể phân tích ảnh qua Gemini AI lúc này.");
    }

    private HttpResult postWithSingleIoRetry(
            String model,
            String endpoint,
            Map<String, String> headers,
            String payloadJson,
            boolean allowRetry) throws IOException, InterruptedException {
        try {
            return transport.postJson(endpoint, headers, payloadJson);
        } catch (java.net.http.HttpTimeoutException e) {
            throw e;
        } catch (IOException e) {
            if (!allowRetry) throw e;
            log.warn("Gemini Vision primary model={} hit transient {} ({}), retrying once...",
                    model, e.getClass().getSimpleName(), e.getMessage());
            return transport.postJson(endpoint, headers, payloadJson);
        }
    }

    public Optional<String> chat(String userMessage) {
        return chat(userMessage, (Map<String, Object>) null);
    }

    public Optional<String> chat(String userMessage, String contextSummary) {
        if (contextSummary == null || contextSummary.isBlank()) {
            return chat(userMessage, (Map<String, Object>) null);
        }
        return chat(userMessage + "\n\nNgữ cảnh bổ sung:\n" + contextSummary.trim(), (Map<String, Object>) null);
    }

    /**
     * Chat có ngữ cảnh (tủ lạnh, ngân sách, thành viên, dị ứng...). Ngữ cảnh được đưa vào prompt
     * để AI tránh nguyên liệu dị ứng, ưu tiên đồ sắp hết hạn và bám ngân sách.
     */
    public Optional<String> chat(String userMessage, Map<String, Object> context) {
        if (!properties.isReady() || userMessage == null || userMessage.isBlank()) {
            return Optional.empty();
        }
        String prompt = """
                Bạn là Trợ lý bếp thông minh SmartCook. Hãy trả lời ngắn gọn, thực tế, dễ áp dụng bằng tiếng Việt (tối đa 180 từ) cho câu hỏi sau của người dùng:
                """ + userMessage.trim() + AiChatContext.toPromptBlock(context);
        List<String> candidates = candidateModels();
        for (String model : candidates) {
            String endpoint = resolveEndpointForModel(model);
            try {
                Map<String, Object> body;
                if (isGenerateContentEndpoint(endpoint)) {
                    body = Map.of(
                            "contents", List.of(Map.of(
                                    "parts", List.of(Map.of("text", prompt))
                            ))
                    );
                } else {
                    body = Map.of(
                            "model", model,
                            "input", prompt,
                            "generation_config", Map.of("thinking_level", "low", "max_output_tokens", 512)
                    );
                }
                Map<String, String> headers = new LinkedHashMap<>();
                headers.put("Content-Type", "application/json; charset=UTF-8");
                headers.put("x-goog-api-key", properties.getApiKey().trim());
                if (!isGenerateContentEndpoint(endpoint)) {
                    headers.put("Api-Revision", INTERACTIONS_API_REVISION);
                }
                HttpResult result = transport.postJson(endpoint, headers, objectMapper.writeValueAsString(body));
                if (result.statusCode() >= 400) {
                    if (isFallbackEligibleStatus(result.statusCode())) {
                        continue;
                    }
                    return Optional.empty();
                }
                String reply = extractModelText(result.body()).trim();
                if (!reply.isEmpty()) {
                    return Optional.of(reply);
                }
            } catch (Exception ignored) {
                return Optional.empty();
            }
        }
        return Optional.empty();
    }

    public List<LeftoverDishIdea> suggestLeftoverDishes(
            List<String> availableIngredients,
            List<String> expiringIngredients
    ) {
        if (!properties.isReady() || availableIngredients == null || availableIngredients.isEmpty()) {
            return List.of();
        }
        String expiringText = (expiringIngredients == null || expiringIngredients.isEmpty())
                ? "Không có nguyên liệu quá gấp."
                : String.join(", ", expiringIngredients);
        String prompt = """
                Bạn là đầu bếp thông minh của SmartCook chuyên tận dụng thực phẩm còn dư trong tủ lạnh để chống lãng phí.
                Nguyên liệu hiện có trong tủ lạnh: %s
                Nguyên liệu sắp hết hạn cần ưu tiên dùng ngay: %s

                Hãy gợi ý 3 món ăn thực tế, dễ nấu tại nhà của Việt Nam tận dụng tối đa các nguyên liệu và thức ăn thừa trên (đặc biệt ưu tiên thức ăn thừa đã nấu chín và nguyên liệu sắp hết hạn, ví dụ biến tấu cơm nguội, thịt kho dư, rau củ còn thừa thành món mới ngon miệng).
                Chỉ trả về JSON hợp lệ theo schema { "dishes": [ { "name", "reason", "usedIngredients", "minutes", "quickSteps" } ] }.
                """.formatted(String.join(", ", availableIngredients), expiringText);

        Map<String, Object> dishProps = new LinkedHashMap<>();
        dishProps.put("name", Map.of("type", "string"));
        dishProps.put("reason", Map.of("type", "string"));
        dishProps.put("usedIngredients", Map.of("type", "array", "items", Map.of("type", "string")));
        dishProps.put("minutes", Map.of("type", "integer"));
        dishProps.put("quickSteps", Map.of("type", "string"));

        Map<String, Object> schema = Map.of(
                "type", "object",
                "properties", Map.of(
                        "dishes", Map.of(
                                "type", "array",
                                "items", Map.of(
                                        "type", "object",
                                        "properties", dishProps,
                                        "required", List.of("name", "reason", "usedIngredients", "minutes", "quickSteps")
                                )
                        )
                ),
                "required", List.of("dishes")
        );

        List<String> candidates = candidateModels();
        for (String model : candidates) {
            String endpoint = resolveEndpointForModel(model);
            try {
                Map<String, Object> body;
                if (isGenerateContentEndpoint(endpoint)) {
                    body = Map.of(
                            "contents", List.of(Map.of("parts", List.of(Map.of("text", prompt)))),
                            "generationConfig", Map.of(
                                    "response_mime_type", "application/json",
                                    "response_schema", schema
                            )
                    );
                } else {
                    body = new LinkedHashMap<>();
                    body.put("model", model);
                    body.put("input", List.of(Map.of("type", "text", "text", prompt)));
                    body.put("generation_config", Map.of("thinking_level", "low", "max_output_tokens", 2048));
                    body.put("response_format", Map.of(
                            "type", "text",
                            "mime_type", "application/json",
                            "schema", schema
                    ));
                }

                Map<String, String> headers = new LinkedHashMap<>();
                headers.put("Content-Type", "application/json; charset=UTF-8");
                headers.put("x-goog-api-key", properties.getApiKey().trim());
                if (!isGenerateContentEndpoint(endpoint)) {
                    headers.put("Api-Revision", INTERACTIONS_API_REVISION);
                }

                HttpResult result = transport.postJson(endpoint, headers, objectMapper.writeValueAsString(body));
                if (result.statusCode() >= 400) {
                    if (isFallbackEligibleStatus(result.statusCode())) {
                        continue;
                    }
                    return List.of();
                }

                String raw = stripMarkdownCodeFence(extractModelText(result.body()));
                JsonNode root = objectMapper.readTree(raw);
                JsonNode dishesNode = root.path("dishes");
                if (!dishesNode.isArray()) {
                    return List.of();
                }
                List<LeftoverDishIdea> ideas = new ArrayList<>();
                for (JsonNode d : dishesNode) {
                    String name = d.path("name").asText("").trim();
                    if (name.isEmpty()) continue;
                    String reason = d.path("reason").asText("Tận dụng nguyên liệu sẵn có trong tủ lạnh.").trim();
                    int mins = Math.max(5, Math.min(180, d.path("minutes").asInt(15)));
                    String quickSteps = d.path("quickSteps").asText("").trim();
                    List<String> used = new ArrayList<>();
                    JsonNode usedNode = d.path("usedIngredients");
                    if (usedNode.isArray()) {
                        for (JsonNode u : usedNode) {
                            String val = u.asText("").trim();
                            if (!val.isEmpty()) used.add(val);
                        }
                    }
                    ideas.add(new LeftoverDishIdea(name, reason, used, mins, quickSteps));
                }
                return ideas;
            } catch (Exception ignored) {
                continue;
            }
        }
        return List.of();
    }

    /**
     * Tạo 3 công thức món ăn phổ biến tại Việt Nam theo từ khóa người dùng tìm kiếm bằng Gemini AI,
     * đồng thời tuân thủ danh sách dị ứng/không thích và nhóm đối tượng của gia đình.
     */
    public List<GeneratedRecipe> generateRecipesByQuery(
            String query,
            String category,
            String difficulty,
            String ingredient,
            List<String> existingNames
    ) {
        return generateRecipesByQuery(query, category, difficulty, ingredient, existingNames, List.of(), List.of());
    }

    public List<GeneratedRecipe> generateRecipesByQuery(
            String query,
            String category,
            String difficulty,
            String ingredient,
            List<String> existingNames,
            List<String> excludedIngredients,
            List<String> targetAudiences
    ) {
        if (!properties.isReady() || query == null || query.isBlank()) {
            return List.of();
        }
        String catHint = (category != null && !category.isBlank() && !"Tất cả".equalsIgnoreCase(category))
                ? "Ưu tiên danh mục: " + category.trim() + "."
                : "Phân loại danh mục hợp lý thuộc một trong: Bữa sáng, Bữa trưa, Bữa tối, Món chay.";
        String diffHint = (difficulty != null && !difficulty.isBlank() && !"Tất cả".equalsIgnoreCase(difficulty))
                ? "Độ khó mong muốn: " + difficulty.trim() + "."
                : "Độ khó thuộc một trong: Dễ, Trung bình, Khó.";
        String ingHint = (ingredient != null && !ingredient.isBlank())
                ? "Bắt buộc có nguyên liệu: " + ingredient.trim() + "."
                : "";
        String avoidHint = (existingNames != null && !existingNames.isEmpty())
                ? "KHÔNG trùng tên với các món đã có: " + String.join(", ", existingNames.stream().limit(25).toList()) + "."
                : "";
        String allergyHint = (excludedIngredients != null && !excludedIngredients.isEmpty())
                ? "QUAN TRỌNG - TUYỆT ĐỐI KHÔNG dùng các nguyên liệu gia đình dị ứng/không thích sau (cả trong nguyên liệu lẫn các bước nấu): "
                        + String.join(", ", excludedIngredients) + "."
                : "";
        String audienceHint = (targetAudiences != null && !targetAudiences.isEmpty())
                ? "Phải phù hợp và an toàn cho đối tượng: " + String.join(", ", targetAudiences)
                        + " (nấu chín kỹ, không cay gắt, không đồ sống/tái/lòng đào)."
                : "";

        String prompt = """
                Bạn là đầu bếp Việt Nam am hiểu các món ăn phổ biến, thịnh hành hiện nay.
                Người dùng đang tìm kiếm công thức với từ khóa: "%s".
                %s %s %s %s %s %s

                Hãy tạo ĐÚNG 3 công thức món ăn phổ biến, thực tế, hấp dẫn liên quan trực tiếp đến từ khóa trên (ví dụ nếu tìm "Bánh mì" thì gợi ý các biến tấu quen thuộc như Bánh mì ốp la, Bánh mì phá lấu, Bánh mì bì, Bánh mì thịt nguội, Bánh mì muối ớt...).
                Yêu cầu cho từng công thức:
                - name: tên món tiếng Việt ngắn gọn, rõ ràng.
                - category: một trong "Bữa sáng", "Bữa trưa", "Bữa tối", "Món chay".
                - prepMinutes: số phút chuẩn bị (3..60).
                - cookMinutes: số phút nấu (5..120).
                - difficulty: một trong "Dễ", "Trung bình", "Khó".
                - cost: chi phí dự kiến bằng VNĐ (ví dụ 35000, 65000).
                - servings: số khẩu phần mặc định (1..6).
                - description: mô tả ngắn 1-2 câu hấp dẫn.
                - imageSearchQuery: 2-4 từ khóa tiếng Anh ngắn gọn mô tả món ăn để tìm ảnh chụp thực tế (ví dụ: "tomato tofu soup", "tomato soup", "braised pork belly", "pumpkin soup").
                - ingredients: 4-7 nguyên liệu cụ thể gồm name, amount (số dương), unit (đơn vị tiếng Việt).
                - steps: 3-5 bước hướng dẫn nấu cụ thể, dễ làm theo.
                Chỉ trả về JSON hợp lệ theo đúng schema.
                """.formatted(query.trim(), catHint, diffHint, ingHint, avoidHint, allergyHint, audienceHint);

        Map<String, Object> ingSchema = Map.of(
                "type", "object",
                "properties", Map.of(
                        "name", Map.of("type", "string"),
                        "amount", Map.of("type", "number"),
                        "unit", Map.of("type", "string")
                ),
                "required", List.of("name", "amount", "unit")
        );

        Map<String, Object> recipeProps = new LinkedHashMap<>();
        recipeProps.put("name", Map.of("type", "string"));
        recipeProps.put("category", Map.of("type", "string"));
        recipeProps.put("prepMinutes", Map.of("type", "integer"));
        recipeProps.put("cookMinutes", Map.of("type", "integer"));
        recipeProps.put("difficulty", Map.of("type", "string"));
        recipeProps.put("cost", Map.of("type", "integer"));
        recipeProps.put("servings", Map.of("type", "integer"));
        recipeProps.put("description", Map.of("type", "string"));
        recipeProps.put("imageSearchQuery", Map.of("type", "string"));
        recipeProps.put("ingredients", Map.of("type", "array", "items", ingSchema));
        recipeProps.put("steps", Map.of("type", "array", "items", Map.of("type", "string")));

        Map<String, Object> schema = Map.of(
                "type", "object",
                "properties", Map.of(
                        "recipes", Map.of(
                                "type", "array",
                                "items", Map.of(
                                        "type", "object",
                                        "properties", recipeProps,
                                        "required", List.of(
                                                "name", "category", "prepMinutes", "cookMinutes",
                                                "difficulty", "cost", "servings", "description",
                                                "imageSearchQuery", "ingredients", "steps"
                                        )
                                )
                        )
                ),
                "required", List.of("recipes")
        );

        List<String> candidates = candidateModels();
        for (String model : candidates) {
            String endpoint = resolveEndpointForModel(model);
            try {
                Map<String, Object> body;
                if (isGenerateContentEndpoint(endpoint)) {
                    body = Map.of(
                            "contents", List.of(Map.of("parts", List.of(Map.of("text", prompt)))),
                            "generationConfig", Map.of(
                                    "response_mime_type", "application/json",
                                    "response_schema", schema
                            )
                    );
                } else {
                    body = new LinkedHashMap<>();
                    body.put("model", model);
                    body.put("input", List.of(Map.of("type", "text", "text", prompt)));
                    body.put("generation_config", Map.of("thinking_level", "low", "max_output_tokens", 4096));
                    body.put("response_format", Map.of(
                            "type", "text",
                            "mime_type", "application/json",
                            "schema", schema
                    ));
                }

                Map<String, String> headers = new LinkedHashMap<>();
                headers.put("Content-Type", "application/json; charset=UTF-8");
                headers.put("x-goog-api-key", properties.getApiKey().trim());
                if (!isGenerateContentEndpoint(endpoint)) {
                    headers.put("Api-Revision", INTERACTIONS_API_REVISION);
                }

                HttpResult result = transport.postJson(endpoint, headers, objectMapper.writeValueAsString(body));
                if (result.statusCode() == 503 && model.equals(candidates.get(0))) {
                    log.warn("Gemini ai-search primary model={} returned 503, retrying once...", model);
                    Thread.sleep(1200);
                    result = transport.postJson(endpoint, headers, objectMapper.writeValueAsString(body));
                }
                if (result.statusCode() >= 400) {
                    log.warn("Gemini ai-search model={} returned HTTP {}", model, result.statusCode());
                    if (isFallbackEligibleStatus(result.statusCode())) continue;
                    return List.of();
                }

                String raw = stripMarkdownCodeFence(extractModelText(result.body()));
                JsonNode root = objectMapper.readTree(raw);
                JsonNode arr = root.path("recipes");
                if (!arr.isArray()) {
                    log.warn("Gemini ai-search model={} returned non-array recipes", model);
                    continue;
                }

                List<GeneratedRecipe> out = new ArrayList<>();
                for (JsonNode node : arr) {
                    String name = node.path("name").asText("").trim();
                    if (name.length() < 2) continue;
                    String cat = normalizeRecipeCategory(node.path("category").asText("Bữa tối"));
                    int prep = Math.max(2, Math.min(90, node.path("prepMinutes").asInt(10)));
                    int cook = Math.max(3, Math.min(180, node.path("cookMinutes").asInt(15)));
                    String diff = normalizeRecipeDifficulty(node.path("difficulty").asText("Dễ"));
                    int cost = Math.max(10000, Math.min(2_000_000, node.path("cost").asInt(45000)));
                    int serv = Math.max(1, Math.min(10, node.path("servings").asInt(2)));
                    String desc = node.path("description").asText("Món ăn phổ biến được AI gợi ý theo từ khóa " + query + ".").trim();
                    String imgQuery = node.path("imageSearchQuery").asText("").trim();

                    List<GeneratedRecipeIngredient> ings = new ArrayList<>();
                    JsonNode ingsNode = node.path("ingredients");
                    if (ingsNode.isArray()) {
                        for (JsonNode iNode : ingsNode) {
                            String iName = iNode.path("name").asText("").trim();
                            if (iName.isEmpty()) continue;
                            double amt = iNode.path("amount").asDouble(1.0);
                            if (amt <= 0) amt = 1.0;
                            String unit = iNode.path("unit").asText("phần").trim();
                            if (unit.isEmpty()) unit = "phần";
                            ings.add(new GeneratedRecipeIngredient(iName, amt, unit));
                        }
                    }
                    if (ings.isEmpty()) continue;

                    List<String> steps = new ArrayList<>();
                    JsonNode stepsNode = node.path("steps");
                    if (stepsNode.isArray()) {
                        for (JsonNode sNode : stepsNode) {
                            String st = sNode.asText("").trim();
                            if (!st.isEmpty()) steps.add(st);
                        }
                    }
                    if (steps.isEmpty()) continue;

                    out.add(new GeneratedRecipe(name, cat, prep, cook, diff, cost, serv, desc, imgQuery, ings, steps));
                }
                if (!out.isEmpty()) {
                    log.info("Gemini ai-search model={} generated {} recipes for '{}'", model, out.size(), query);
                    return out;
                }
            } catch (Exception e) {
                log.warn("Gemini ai-search model={} failed: {}", model, e.getMessage());
                continue;
            }
        }
        return List.of();
    }

    private static String normalizeRecipeCategory(String raw) {
        String s = raw == null ? "" : raw.trim().toLowerCase(Locale.ROOT);
        if (s.contains("sáng") || s.contains("sang")) return "Bữa sáng";
        if (s.contains("trưa") || s.contains("trua")) return "Bữa trưa";
        if (s.contains("chay")) return "Món chay";
        return "Bữa tối";
    }

    private static String normalizeRecipeDifficulty(String raw) {
        String s = raw == null ? "" : raw.trim().toLowerCase(Locale.ROOT);
        if (s.contains("khó") || s.contains("kho")) return "Khó";
        if (s.contains("trung")) return "Trung bình";
        return "Dễ";
    }

    private Map<String, Object> buildInteractionsVisionPayload(String model, String mimeType, String base64) {
        Map<String, Object> textPart = Map.of(
                "type", "text",
                "text", INGREDIENT_RECOGNITION_PROMPT
        );
        Map<String, Object> imagePart = Map.of(
                "type", "image",
                "data", base64,
                "mime_type", mimeType
        );
        Map<String, Object> responseFormat = Map.of(
                "type", "text",
                "mime_type", "application/json",
                "schema", ingredientResponseSchema()
        );
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", model);
        body.put("input", List.of(textPart, imagePart));
        String thinkingLevel = (model.contains("flash-lite")
                || model.startsWith("gemini-3.6-flash")
                || model.startsWith("gemini-3-flash"))
                ? "minimal"
                : "low";
        body.put("generation_config", Map.of("thinking_level", thinkingLevel, "max_output_tokens", 2048));
        body.put("response_format", responseFormat);
        return body;
    }

    private Map<String, Object> buildGenerateContentVisionPayload(String mimeType, String base64) {
        Map<String, Object> textPart = Map.of("text", INGREDIENT_RECOGNITION_PROMPT);
        Map<String, Object> inlineData = Map.of(
                "inline_data", Map.of(
                        "mime_type", mimeType,
                        "data", base64
                )
        );
        Map<String, Object> generationConfig = Map.of(
                "response_mime_type", "application/json",
                "response_schema", ingredientResponseSchema()
        );
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("contents", List.of(Map.of("parts", List.of(textPart, inlineData))));
        body.put("generationConfig", generationConfig);
        return body;
    }

    private Map<String, Object> ingredientResponseSchema() {
        Map<String, Object> itemProperties = new LinkedHashMap<>();
        itemProperties.put("name", Map.of("type", "string", "description", "Tên nguyên liệu tiếng Việt."));
        itemProperties.put("quantity", Map.of("type", "number", "description", "Số lượng nhận diện được."));
        itemProperties.put("unit", Map.of("type", "string", "description", "Đơn vị đếm tiếng Việt."));
        itemProperties.put("category", Map.of("type", "string", "description", "Nhóm thực phẩm tiếng Việt."));
        itemProperties.put("shelfLifeDays", Map.of("type", "integer", "description", "Số ngày bảo quản dự kiến."));

        Map<String, Object> itemSchema = Map.of(
                "type", "object",
                "properties", itemProperties,
                "required", List.of("name", "quantity", "unit", "category", "shelfLifeDays")
        );

        return Map.of(
                "type", "object",
                "properties", Map.of(
                        "items", Map.of(
                                "type", "array",
                                "items", itemSchema
                        )
                ),
                "required", List.of("items")
        );
    }

    private String extractModelText(String responseBody) throws IOException {
        JsonNode root = objectMapper.readTree(responseBody);

        // Interactions API: steps[type="model_output"].content[type="text"].text
        JsonNode steps = root.path("steps");
        if (steps.isArray()) {
            for (int i = steps.size() - 1; i >= 0; i--) {
                JsonNode step = steps.get(i);
                JsonNode content = step.path("content");
                if (content.isArray()) {
                    for (JsonNode part : content) {
                        if ("text".equals(part.path("type").asText()) && part.hasNonNull("text")) {
                            return part.get("text").asText();
                        }
                    }
                }
            }
        }

        // Interactions API alternative: outputs[].text
        JsonNode outputs = root.path("outputs");
        if (outputs.isArray()) {
            for (int i = outputs.size() - 1; i >= 0; i--) {
                JsonNode out = outputs.get(i);
                if (out.hasNonNull("text")) {
                    return out.get("text").asText();
                }
            }
        }

        // Classic generateContent API: candidates[0].content.parts[].text
        JsonNode candidates = root.path("candidates");
        if (candidates.isArray() && !candidates.isEmpty()) {
            JsonNode parts = candidates.get(0).path("content").path("parts");
            if (parts.isArray()) {
                for (JsonNode part : parts) {
                    if (part.hasNonNull("text")) {
                        return part.get("text").asText();
                    }
                }
            }
        }

        throw new IllegalStateException("Gemini AI không trả về nội dung văn bản hợp lệ.");
    }

    private List<RecognizedIngredient> parseIngredientsJson(String rawText) throws IOException {
        String cleaned = stripMarkdownCodeFence(rawText);
        if (cleaned.isEmpty()) {
            return List.of();
        }
        JsonNode node = objectMapper.readTree(cleaned);
        JsonNode itemsNode = node.isArray() ? node : node.path("items");
        if (!itemsNode.isArray()) {
            return List.of();
        }

        List<RecognizedIngredient> parsed = new ArrayList<>();
        for (JsonNode item : itemsNode) {
            String name = item.path("name").asText("").trim();
            if (name.isEmpty()) {
                continue;
            }
            double qty = item.path("quantity").asDouble(1.0);
            if (!Double.isFinite(qty) || qty <= 0) {
                qty = 1.0;
            }
            String unit = item.path("unit").asText("quả").trim();
            if (unit.isEmpty()) {
                unit = "phần";
            }
            String category = item.path("category").asText("Thực phẩm").trim();
            if (category.isEmpty()) {
                category = "Thực phẩm";
            }
            int shelfDays = item.path("shelfLifeDays").asInt(5);
            if (shelfDays < 1) {
                shelfDays = 1;
            } else if (shelfDays > 365) {
                shelfDays = 365;
            }
            parsed.add(new RecognizedIngredient(name, qty, unit, category, shelfDays));
        }
        return parsed;
    }

    private String stripMarkdownCodeFence(String raw) {
        if (raw == null) return "";
        String s = raw.trim();
        if (s.startsWith("```")) {
            int firstNewline = s.indexOf('\n');
            if (firstNewline != -1) {
                s = s.substring(firstNewline + 1);
            }
            int lastFence = s.lastIndexOf("```");
            if (lastFence != -1) {
                s = s.substring(0, lastFence);
            }
        }
        return s.trim();
    }

    private String extractErrorMessage(int statusCode, String body) {
        try {
            JsonNode root = objectMapper.readTree(body);
            JsonNode errMsg = root.path("error").path("message");
            if (!errMsg.isMissingNode() && !errMsg.asText("").isBlank()) {
                String msg = errMsg.asText().trim();
                if (statusCode == 400 || statusCode == 401 || statusCode == 403) {
                    return "Gemini API Key không hợp lệ hoặc chưa đủ quyền (" + msg + ").";
                }
                if (statusCode == 429) {
                    return "Gemini API đang chạm giới hạn lượt gọi miễn phí, vui lòng thử lại sau ít phút.";
                }
                return "Lỗi từ Gemini AI (" + statusCode + "): " + msg;
            }
        } catch (Exception ignored) {
        }
        return "Gemini AI trả về lỗi HTTP " + statusCode + ". Vui lòng kiểm tra AI_API_KEY và kết nối mạng.";
    }

    private static final String DEFAULT_INTERACTIONS_URL =
            "https://generativelanguage.googleapis.com/v1beta/interactions";

    private List<String> candidateModels() {
        LinkedHashSet<String> ordered = new LinkedHashSet<>();
        ordered.add(resolveModel());
        ordered.addAll(FALLBACK_MODELS);
        return new ArrayList<>(ordered);
    }

    private boolean isFallbackEligibleStatus(int statusCode) {
        return statusCode == 404 || statusCode == 429 || statusCode == 500 || statusCode == 503;
    }

    private String resolveEndpointForModel(String model) {
        String configured = properties.getProviderUrl();
        if (configured == null || configured.isBlank()) {
            return DEFAULT_INTERACTIONS_URL;
        }
        String trimmed = configured.trim();
        if (trimmed.contains("{model}")) {
            return trimmed.replace("{model}", model);
        }
        return trimmed;
    }

    private String resolveModel() {
        String m = properties.getModel();
        return (m == null || m.isBlank()) ? "gemini-3.5-flash-lite" : m.trim();
    }

    private boolean isGenerateContentEndpoint(String endpoint) {
        return endpoint.contains(":generateContent");
    }

    private PreparedImage prepareImageForVision(byte[] rawBytes, String declaredMimeType) {
        String detectedMime = detectMimeType(rawBytes, declaredMimeType);
        if (rawBytes == null || rawBytes.length <= OPTIMIZE_THRESHOLD_BYTES) {
            return new PreparedImage(rawBytes != null ? rawBytes : new byte[0], detectedMime);
        }
        try {
            BufferedImage src = ImageIO.read(new ByteArrayInputStream(rawBytes));
            if (src == null) {
                return new PreparedImage(rawBytes, detectedMime);
            }
            int w = src.getWidth();
            int h = src.getHeight();
            double scale = Math.min(1.0, (double) MAX_IMAGE_DIMENSION / Math.max(w, h));
            int dstW = Math.max(1, (int) Math.round(w * scale));
            int dstH = Math.max(1, (int) Math.round(h * scale));

            BufferedImage rgb = new BufferedImage(dstW, dstH, BufferedImage.TYPE_INT_RGB);
            Graphics2D g = rgb.createGraphics();
            try {
                g.setColor(Color.WHITE);
                g.fillRect(0, 0, dstW, dstH);
                g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
                g.drawImage(src, 0, 0, dstW, dstH, null);
            } finally {
                g.dispose();
            }

            ByteArrayOutputStream baos = new ByteArrayOutputStream();
            if (ImageIO.write(rgb, "jpg", baos) && baos.size() > 0 && baos.size() < rawBytes.length) {
                return new PreparedImage(baos.toByteArray(), "image/jpeg");
            }
        } catch (Exception ignored) {
        }
        return new PreparedImage(rawBytes, detectedMime);
    }

    private String detectMimeType(byte[] bytes, String declaredMimeType) {
        if (bytes != null && bytes.length >= 12) {
            // PNG: 89 50 4E 47 0D 0A 1A 0A
            if ((bytes[0] & 0xFF) == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) {
                return "image/png";
            }
            // JPEG: FF D8 FF
            if ((bytes[0] & 0xFF) == 0xFF && (bytes[1] & 0xFF) == 0xD8 && (bytes[2] & 0xFF) == 0xFF) {
                return "image/jpeg";
            }
            // WEBP: RIFF....WEBP
            if (bytes[0] == 'R' && bytes[1] == 'I' && bytes[2] == 'F' && bytes[3] == 'F'
                    && bytes[8] == 'W' && bytes[9] == 'E' && bytes[10] == 'B' && bytes[11] == 'P') {
                return "image/webp";
            }
            // GIF: GIF8
            if (bytes[0] == 'G' && bytes[1] == 'I' && bytes[2] == 'F' && bytes[3] == '8') {
                return "image/gif";
            }
        }
        return normalizeMimeType(declaredMimeType);
    }

    private String normalizeMimeType(String mimeType) {
        if (mimeType == null || mimeType.isBlank()) {
            return "image/jpeg";
        }
        String lower = mimeType.trim().toLowerCase(Locale.ROOT);
        if (lower.equals("image/jpg")) return "image/jpeg";
        if (lower.startsWith("image/")) return lower;
        return "image/jpeg";
    }
}
