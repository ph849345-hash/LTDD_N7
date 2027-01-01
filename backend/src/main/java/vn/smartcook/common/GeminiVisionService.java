package vn.smartcook.common;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.geom.AffineTransform;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.text.Normalizer;
import java.time.Duration;
import java.util.*;
import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.stream.ImageOutputStream;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

@Service
public class GeminiVisionService {
    private static final Logger log = LoggerFactory.getLogger(GeminiVisionService.class);
    private static final int OPTIMIZE_THRESHOLD_BYTES = 1_400_000;
    private static final int MAX_IMAGE_DIMENSION = 1920;
    private static final float JPEG_QUALITY = 0.90f;

    public record RecognizedIngredient(
            String name,
            double quantity,
            String unit,
            String category,
            int shelfLifeDays,
            String freshnessStatus,
            String freshnessNote
    ) {
        public RecognizedIngredient(
                String name,
                double quantity,
                String unit,
                String category,
                int shelfLifeDays
        ) {
            this(
                    name,
                    quantity,
                    unit,
                    category,
                    shelfLifeDays,
                    shelfLifeDays <= 0 ? "hong" : (shelfLifeDays <= 2 ? "sap_hong" : "tuoi"),
                    ""
            );
        }
    }

    public record RecognizedReceiptItem(
            String name,
            double quantity,
            String unit,
            int priceVnd,
            String category,
            int shelfLifeDays
    ) { }

    public record ReceiptScanOutcome(
            String modelUsed,
            String storeName,
            String purchaseDate,
            int totalAmountVnd,
            List<RecognizedReceiptItem> items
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
            String unit,
            String role
    ) {
        public GeneratedRecipeIngredient(String name, double amount, String unit) {
            this(name, amount, unit, "");
        }
    }

    public record GeneratedRecipeStep(
            String action,
            String instruction,
            List<String> ingredientsUsed,
            int minutes,
            String doneCue
    ) { }

    public record GeneratedNutritionEstimate(
            int calories,
            double protein,
            double carbs,
            double fat,
            boolean isEstimate,
            String note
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
            List<String> steps,
            List<String> tools,
            List<GeneratedRecipeStep> detailedSteps,
            List<String> tips,
            String safetyNotes,
            GeneratedNutritionEstimate nutritionEstimate,
            String regionVariantsNote
    ) {
        public GeneratedRecipe(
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
        ) {
            this(name, category, prepMinutes, cookMinutes, difficulty, cost, servings,
                    description, imageSearchQuery, ingredients, steps,
                    List.of(), List.of(), List.of(), "", null, "");
        }
    }

    public record AiRecipeGenerationResult(
            boolean success,
            String errorCode,
            String errorMessage,
            String modelUsed,
            List<GeneratedRecipe> recipes
    ) { }

    @FunctionalInterface
    public interface Transport {
        HttpResult postJson(String url, Map<String, String> headers, String jsonBody)
                throws IOException, InterruptedException;
    }

    public record HttpResult(int statusCode, String body) { }

    public record ChatOutcome(String reply, String richReply, String modelUsed) {
        public ChatOutcome(String reply, String modelUsed) {
            this(reply, reply, modelUsed);
        }
    }

    private static final String INTERACTIONS_API_REVISION = "2026-05-20";
    private static final List<String> FALLBACK_MODELS = List.of(
            "gemini-3.5-flash-lite",
            "gemini-3.1-flash-lite",
            "gemini-3.6-flash",
            "gemini-3.8-flash"
    );
    private static final List<String> VISION_FALLBACK_MODELS = List.of(
            "gemini-3-flash-preview",
            "gemini-3.5-flash",
            "gemini-3.5-flash-lite",
            "gemini-3.1-flash-lite",
            "gemini-3.6-flash",
            "gemini-3.8-flash"
    );

    private static final String INGREDIENT_RECOGNITION_PROMPT = """
            Bạn là hệ thống thị giác máy tính chuyên phân tích ảnh tủ lạnh, rổ rau củ, đĩa trái cây và thực phẩm gia đình Việt Nam cho ứng dụng SmartCook với độ chính xác tối đa.
            Hãy quét kỹ LẦN LƯỢT từng vùng trong khung hình: KỆ TRÊN -> KỆ GIỮA -> KỆ DƯỚI -> NGĂN RAU CỦ/TRÁI CÂY -> KHAY TRỨNG & CÁNH CỬA TỦ -> TÚI/HỘP TRONG SUỐT -> BÀN/RỔ ĐỰNG ĐỒ (nếu chụp ngoài tủ) để KHÔNG BỎ SÓT bất kỳ thực phẩm nào nhìn thấy được.

            PHẠM VI NHẬN DIỆN ĐẦY ĐỦ:
            1. Rau lá & rau thơm Việt Nam: Rau muống, Cải thìa, Cải ngọt, Cải ngồng, Cải bẹ xanh, Cần ô (tần ô), Mồng tơi, Rau ngót, Rau đay, Rau dền, Xà lách, Bắp cải, Bông cải xanh, Bông cải trắng, Giá đỗ, Hành lá, Hẹ, Ngò rí, Ngò gai, Tía tô, Kinh giới, Lá lốt, Húng quế, Thì là, Rau răm.
            2. Củ quả & nấm: Cà chua, Cà chua bi, Dưa leo, Cà rốt, Khoai tây, Khoai lang, Củ cải trắng, Củ đậu (củ sắn), Bí đỏ, Bí xanh, Bầu, Mướp, Mướp đắng (khổ qua), Su su, Đậu bắp, Đậu que, Đậu đũa, Cà tím, Ớt chuông, Ớt hiểm, Hành tây, Hành tím, Tỏi, Gừng tươi, Sả, Nghệ tươi, Nấm kim châm, Nấm đùi gà, Nấm rơm, Nấm hương tươi, Bắp ngọt.
            3. Hoa quả & Trái cây nhiệt đới + nhập khẩu (phân biệt cực kỳ cẩn thận hình dáng, gai/râu, cuống và màu vỏ/ruột):
               - Trái cây phổ biến: Chuối, Táo (táo đỏ/táo xanh), Lê, Cam (cam sành/cam vàng), Quýt (nhỏ vỏ mỏng cam rực), Bưởi (trái lớn vỏ xanh/vàng hoặc múi bưởi tách sẵn), Chanh tươi (xanh/vàng nhỏ), Tắc/Quất (rất nhỏ 2-3cm), Dâu tây, Nho (nho xanh/đỏ/đen), Kiwi (vỏ nâu lông mịn hoặc ruột xanh/vàng nhiều hạt đen nhỏ), Đào, Lựu (vỏ đỏ hồng hoặc hạt lựu đỏ).
               - Trái cây nhiệt đới VN: Sầu riêng (vỏ gai to nhọn hoặc múi vàng kem béo), Mít (múi vàng óng hoặc miếng mít bổ vỏ gai nhỏ li ti), Chôm chôm (tròn đỏ cam có râu dài đặc trưng), Vải thiều (vỏ gai sần hồng đỏ thành chùm), Nhãn (chùm quả tròn nhỏ vỏ nâu vàng nhạt trơn), Măng cụt (vỏ tím sẫm cứng có tai xanh ở cuống - KHÔNG nhầm với đồ hỏng!), Vú sữa (tròn tím hồng/xanh nhạt bóng), Mãng cầu / Na (vỏ có mắt xanh trắng), Bơ trái (bơ sáp/bơ 034 vỏ xanh sần/tím, ruột vàng xanh, ghi rõ tên "Bơ trái" để KHÔNG nhầm bơ lạt), Xoài (xoài chín vàng/xoài xanh thuôn dẹt), Đu đủ (dài màu cam/xanh, ruột cam đỏ nhiều hạt đen nếu đã bổ), Thanh long (vỏ hồng có tai xanh, ruột trắng hoặc đỏ hạt đen nhỏ), Ổi, Dưa hấu (vỏ xanh sọc hoặc miếng ruột đỏ hạt đen), Dưa lưới (vỏ lưới nổi vân vàng kem, ruột cam/xanh), Hồng xiêm (Sapoche), Hồng giòn, Chanh dây (vỏ tím/vàng nhăn nhẹ, ruột vàng nhiều hạt), Dừa tươi.
            4. Thịt, cá, trứng & đồ chế biến sẵn: Thịt heo, Thịt bò, Ức gà, Đùi gà, Thịt vịt, Cá hồi, Cá lóc, Cá thu, Cá nục, Tôm tươi, Mực, Nghêu, Trứng gà, Trứng vịt, Trứng cút, Đậu hũ trắng, Đậu hũ non, Giò lụa, Chả cá, Xúc xích, Lạp xưởng.
            5. Sữa, đồ uống & gia vị chai/lọ (ĐỌC KỸ CHỮ TRÊN NHÃN VN/EN): Sữa tươi, Sữa chua, Sữa đặc, Sữa đậu nành, Phô mai, Bơ lạt (khối/vỉ đóng gói ghi "Butter"/"Bơ"), Nước cốt dừa, Nước mắm, Nước tương, Dầu hào, Tương ớt, Tương cà, Sốt Mayonnaise, Giấm ăn, Sa tế, Mật ong.
            6. Thức ăn thừa / món đã nấu chín đựng trong tô, bát, đĩa, hộp thủy tinh/nhựa hoặc nồi: Cơm nguội, Thịt kho còn dư, Cá kho/chiên còn dư, Canh còn dư, Rau xào còn dư, hoặc "Thức ăn thừa".

            QUY TẮC CHỐNG NHẦM LẪN & CHẤM ĐỘ TƯƠI:
            1. CHỈ liệt kê món THẬT SỰ nhìn thấy rõ trong ảnh (tự đánh giá `confidence` từ 0.0 đến 1.0; món nghi ngờ không rõ < 0.50 thì bỏ qua). Nếu cùng 1 món và cùng trạng thái tươi nằm ở nhiều chỗ trong ngăn, hãy gộp hoặc cộng đúng số lượng.
            2. PHÂN BIỆT RÕ CÁC MÓN DỄ NHẦM: Bưởi vs Cam vs Quýt vs Chanh vs Tắc; Chôm chôm vs Vải vs Nhãn; Măng cụt (tím sẫm tự nhiên) vs Cà tím; Xoài vs Đu đủ; Mít vs Sầu riêng; "Bơ trái" vs "Bơ lạt"; Cần ô/tần ô vs Rau muống vs Cải thìa; Hành lá vs Hẹ vs Sả.
            3. Đánh giá chính xác `freshnessStatus`:
               - "tuoi": màu sắc tươi sáng tự nhiên (lưu ý vỏ tím sẫm của măng cụt/nho đen/cà tím hay gai vàng nâu của sầu riêng/chôm chôm là màu tự nhiên bình thường!), bề mặt không nhớt/mốc/thối nhũn -> shelfLifeDays thực tế (2..30 ngày).
               - "sap_hong": ĐỒ CÒN ĂN ĐƯỢC NHƯNG SẮP HỎNG — lá rau hơi rũ/héo hoặc ngả vàng nhẹ ở mép; chuối/xoài/bơ/cà chua chín rục, vỏ nhăn hoặc có vài đốm nâu thâm nhỏ; hộp sữa/thức ăn thừa đã mở/đã nấu -> đặt `freshnessStatus: "sap_hong"`, `shelfLifeDays: 1`, `freshnessNote` nêu rõ dấu hiệu nhìn thấy.
               - "hong": ĐỒ ĐÃ HỎNG KHÔNG NÊN ĂN — mốc trắng/xanh/đen rõ rệt, thối nhũn chảy nước, thâm đen nặng gần như toàn bộ, thịt cá xỉn xám nhớt rõ rệt -> đặt `freshnessStatus: "hong"`, `shelfLifeDays: 0`, `freshnessNote` cảnh báo rõ lý do.
            4. Tên tiếng Việt ngắn gọn, tự nhiên, chuẩn xác (nếu nhận ra loại trái cây cụ thể ghi gọn như "Chôm chôm", "Măng cụt", "Thanh long", "Bơ trái", "Cà chua bi"...). Đơn vị chuẩn: rau lá `"bó"`, củ `"củ"`, trái/quả/trứng `"quả"` hoặc `"trái"`, chai/hộp/lọ/gói `"chai"`, `"hộp"`, `"hũ"`, `"gói"`, thịt cá `"g"` hoặc `"miếng"`, đồ chín `"tô"`, `"đĩa"`, `"hộp"`, `"phần"`.
            5. `category` đúng 1 trong: "Rau củ", "Trái cây", "Thức ăn thừa", "Thực phẩm", "Thịt & Hải sản", "Sữa & Đồ uống", "Gia vị", "Khác".
            Chỉ trả về JSON hợp lệ theo đúng schema.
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

    private static final HttpClient SHARED_HTTP_CLIENT = HttpClient.newBuilder()
            .version(HttpClient.Version.HTTP_2)
            .connectTimeout(Duration.ofSeconds(8))
            .build();

    private static Transport defaultHttpTransport() {
        return (url, headers, jsonBody) -> {
            HttpRequest.Builder req = HttpRequest.newBuilder()
                    .uri(URI.create(url))
                    .timeout(Duration.ofSeconds(35))
                    .POST(HttpRequest.BodyPublishers.ofString(jsonBody, StandardCharsets.UTF_8));
            headers.forEach(req::header);
            HttpResponse<String> resp = SHARED_HTTP_CLIENT.send(
                    req.build(),
                    HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            return new HttpResult(resp.statusCode(), resp.body() != null ? resp.body() : "");
        };
    }

    public record RecognitionOutcome(String modelUsed, List<RecognizedIngredient> items) { }

    public List<RecognizedIngredient> recognizeIngredients(byte[] imageBytes, String mimeType) {
        return recognizeIngredientsWithModel(imageBytes, mimeType).items();
    }

    private record PreparedImage(byte[] bytes, String mimeType) { }

    @FunctionalInterface
    private interface VisionParser<T> {
        T parse(String modelUsed, String modelText) throws IOException;
    }

    public RecognitionOutcome recognizeIngredientsWithModel(byte[] imageBytes, String mimeType) {
        return executeVisionSchemaPrompt(
                imageBytes,
                mimeType,
                INGREDIENT_RECOGNITION_PROMPT,
                ingredientResponseSchema(),
                (model, text) -> {
                    List<RecognizedIngredient> items = parseIngredientsJson(text);
                    log.info("Gemini Vision model={} succeeded with {} items", model, items.size());
                    return new RecognitionOutcome(model, items);
                }
        );
    }

    public ReceiptScanOutcome scanReceiptWithModel(byte[] imageBytes, String mimeType) {
        return executeVisionSchemaPrompt(
                imageBytes,
                mimeType,
                RECEIPT_OCR_PROMPT,
                receiptResponseSchema(),
                (model, text) -> {
                    ReceiptScanOutcome parsed = parseReceiptJson(model, text);
                    log.info("Gemini Receipt OCR model={} succeeded with {} items", model, parsed.items().size());
                    return parsed;
                }
        );
    }

    private <T> T executeVisionSchemaPrompt(
            byte[] imageBytes,
            String mimeType,
            String prompt,
            Map<String, Object> schema,
            VisionParser<T> parser
    ) {
        PreparedImage prepared = prepareImageForVision(imageBytes, mimeType);
        String base64 = Base64.getEncoder().encodeToString(prepared.bytes());
        List<String> candidates = visionCandidateModels();
        IllegalStateException lastRetryableError = null;
        long deadlineNanos = System.nanoTime() + Duration.ofSeconds(65).toNanos();

        for (int i = 0; i < candidates.size(); i++) {
            String model = candidates.get(i);
            if (i > 0 && System.nanoTime() >= deadlineNanos) {
                log.warn("Gemini Vision skipped remaining fallback models starting at {} (65s deadline reached)", model);
                break;
            }
            String endpoint = resolveEndpointForModel(model);
            try {
                Map<String, Object> requestBody = isGenerateContentEndpoint(endpoint)
                        ? buildGenerateContentVisionPayload(prepared.mimeType(), base64, prompt, schema)
                        : buildInteractionsVisionPayload(model, prepared.mimeType(), base64, prompt, schema);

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
                    if (!isGenerateContentEndpoint(endpoint) && isDefaultGoogleInteractionsUrl(endpoint)) {
                        Optional<T> gcRecovery = tryGenerateContentSchemaFallback(
                                model, prepared, prompt, schema, 4096, parser);
                        if (gcRecovery.isPresent()) return gcRecovery.get();
                    }
                    throw err;
                }

                String modelText = extractModelText(result.body());
                return parser.parse(model, modelText);
            } catch (IllegalStateException e) {
                if (e.getMessage() != null && e.getMessage().contains("không trả về nội dung văn bản hợp lệ")) {
                    log.warn("Gemini Vision model={} returned empty/non-text output, trying fallback...", model);
                    if (!isGenerateContentEndpoint(endpoint) && isDefaultGoogleInteractionsUrl(endpoint)) {
                        try {
                            Optional<T> gcRecovery = tryGenerateContentSchemaFallback(
                                    model, prepared, prompt, schema, 4096, parser);
                            if (gcRecovery.isPresent()) return gcRecovery.get();
                        } catch (Exception ignored) { }
                    }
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

    private <T> Optional<T> tryGenerateContentSchemaFallback(
            String model,
            PreparedImage prepared,
            String prompt,
            Map<String, Object> schema,
            int maxTokens,
            VisionParser<T> parser
    ) {
        try {
            String gcUrl = "https://generativelanguage.googleapis.com/v1beta/models/" + model + ":generateContent";
            String b64 = Base64.getEncoder().encodeToString(prepared.bytes());
            Map<String, Object> reqBody = buildGenerateContentVisionPayload(prepared.mimeType(), b64, prompt, schema, maxTokens);
            Map<String, String> headers = new LinkedHashMap<>();
            headers.put("Content-Type", "application/json; charset=UTF-8");
            headers.put("x-goog-api-key", properties.getApiKey().trim());
            HttpResult res = transport.postJson(gcUrl, headers, objectMapper.writeValueAsString(reqBody));
            if (res.statusCode() < 400) {
                String txt = extractModelText(res.body());
                return Optional.of(parser.parse(model, txt));
            }
        } catch (Exception ignored) { }
        return Optional.empty();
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
     * Chat có ngữ cảnh (tủ lạnh, ngân sách, thành viên, dị ứng...) và lịch sử hội thoại gần đây.
     */
    public Optional<String> chat(String userMessage, Map<String, Object> context) {
        return chatDetailed(userMessage, context, List.of()).map(ChatOutcome::reply);
    }

    public Optional<ChatOutcome> chatDetailed(
            String userMessage,
            Map<String, Object> context,
            List<Map<String, String>> history
    ) {
        return chatWithImageDetailed(userMessage, null, null, context, history);
    }

    /**
     * Chat có hỗ trợ đính kèm ảnh từ người dùng (hoặc chỉ văn bản nếu imageBytes == null).
     */
    public Optional<ChatOutcome> chatWithImageDetailed(
            String userMessage,
            byte[] imageBytes,
            String mimeType,
            Map<String, Object> context,
            List<Map<String, String>> history
    ) {
        boolean hasImage = imageBytes != null && imageBytes.length > 0;
        if (!properties.isReady() || (!hasImage && (userMessage == null || userMessage.isBlank()))) {
            return Optional.empty();
        }
        String safeUserMessage = (userMessage == null || userMessage.isBlank())
                ? "Hãy phân tích bức ảnh món ăn hoặc nguyên liệu này và tư vấn cách chế biến/dinh dưỡng phù hợp."
                : userMessage.trim();
        boolean cookingIntent = hasImage || AiChatContext.isCookingOrFoodIntent(safeUserMessage, history);
        boolean emotionalMessage = !hasImage && AiChatContext.isEmotionalOrSupportMessage(safeUserMessage);
        String historyBlock = formatHistoryBlock(history);
        String prompt;
        if (cookingIntent) {
            String ctxBlock = AiChatContext.toPromptBlock(context);
            if (ctxBlock.isEmpty()) {
                ctxBlock = "\n\nLưu ý: Người dùng chưa cung cấp danh sách tủ lạnh cụ thể; KHÔNG giả vờ như biết họ đang có nguyên liệu gì trong tủ lạnh.";
            }
            String imageGuide = hasImage
                    ? "\n- Người dùng vừa gửi kèm 1 hình ảnh thực tế: hãy quan sát cực kỳ kỹ ảnh theo từng chi tiết để nhận diện CHÍNH XÁC tên món ăn, từng loại hoa quả/trái cây (phân biệt rõ các loại gần giống như bưởi/cam/quýt/chanh/tắc, chôm chôm/vải/nhãn, măng cụt/cà tím, xoài/đu đủ, bơ trái/bơ lạt) hoặc nguyên liệu xuất hiện trong ảnh, kèm độ chín/độ tươi và ước lượng khẩu phần/dinh dưỡng hợp lý. Trả lời tự nhiên bằng tiếng Việt, KHÔNG suy đoán thành phần ẩn trong nhân/sốt nếu không nhìn thấy."
                    : "";
            prompt = """
                    Bạn là Đầu bếp & Trợ lý SmartCook thân thiện, trình bày sinh động như ChatGPT/Gemini.
                    Người dùng đang hỏi về món ăn, nấu nướng hoặc dinh dưỡng: hãy trả lời ấm áp, dễ hiểu, đầy đủ để làm theo được ngay (khoảng 120–320 từ tùy câu hỏi).

                    Quy tắc trình bày bắt buộc:
                    - Chèn biểu tượng emoji tự nhiên, vừa phải theo ngữ cảnh ở đầu tiêu đề hoặc ý chính (ví dụ: 🍲, 🍳, ⏱️, 🧄, 🥗, 💡, 🔥) để câu trả lời sinh động và dễ đọc lướt.
                    - Tô đậm các thông tin quan trọng bằng cặp **...** (ví dụ: **tên món ăn**, **thời gian nấu**, **định lượng chính**, **mẹo quan trọng**, **cảnh báo dị ứng**).
                    - KHÔNG dùng ký tự #, ###, ---, __ hay ```. Dùng tiêu đề mục kết thúc bằng dấu hai chấm (:), liệt kê bằng "• " hoặc đánh số "1.", "2.", cách đoạn thoáng.
                    - Khi gợi ý công thức: nêu rõ Tên món, Thời gian nấu, Định lượng nguyên liệu theo đơn vị bếp Việt tự nhiên (nửa muỗng canh, 1 muỗng cà phê, 2 lát gừng, 3 quả trứng...) và các bước làm rõ ràng + 1 mẹo nhỏ giúp món ngon hơn.
                    - Chỉ nhắc tới ngân sách, tủ lạnh trống hay sở thích khi thật sự tự nhiên và cần thiết; không nhắc máy móc.
                    - Tuyệt đối không đề xuất nguyên liệu gây dị ứng; chỉ dựa vào ngữ cảnh thực tế; nếu ước lượng chi phí thì ghi rõ "ước lượng khoảng...".
                    """ + imageGuide + ctxBlock + historyBlock + "\n\nTin nhắn hiện tại của người dùng:\n" + safeUserMessage;
        } else {
            String toneGuide = emotionalMessage
                    ? "Người dùng đang chia sẻ cảm xúc (buồn, mệt, stress, chán...): hãy đóng vai một người bạn AI thấu cảm, ấm áp, tinh tế như ChatGPT/Gemini. Dùng emoji dịu dàng hợp tâm trạng (như 💛, 🌿, ☕, 🤗 - vừa phải 2–4 icon cả bài) và tô đậm 1–2 câu động viên/ý quan trọng bằng **...** để người đọc thấy được vỗ về. Lắng nghe, công nhận cảm xúc, gợi ý nhẹ cách thư giãn hoặc hỏi thăm xem họ có muốn kể thêm chuyện gì không. TUYỆT ĐỐI KHÔNG tự ý gợi ý món nấu, KHÔNG đưa công thức, KHÔNG nhắc tới tủ lạnh, ngân sách tuần hay nguyên liệu kiêng kỵ khi người dùng chưa hỏi đến đồ ăn."
                    : "Người dùng đang trò chuyện tự nhiên hoặc hỏi đáp chung (chưa hỏi nấu ăn): hãy trả lời thân thiện, thông minh, sinh động như ChatGPT/Gemini. Dùng emoji hợp chủ đề (ví dụ 📍, 🌆, ☕, 🚶, ✨, 📖 - 1 icon ở mỗi ý chính) và tô đậm các từ khóa, địa điểm, lựa chọn hoặc lời khuyên quan trọng bằng **...** để dễ đọc lướt. KHÔNG gượng ép kéo về nấu ăn, tủ lạnh hay ngân sách tuần nếu người dùng không nhắc tới.";
            prompt = """
                    Bạn là Trợ lý AI thông minh và đồng cảm của ứng dụng SmartCook.
                    """ + toneGuide + """

                    Quy tắc trình bày bắt buộc:
                    - Cho phép dùng **cụm từ quan trọng** để in đậm nhấn mạnh; KHÔNG dùng #, ###, ---, __ hay ```; dùng "• " nếu liệt kê ý.
                    - Viết câu văn mượt mà, tự nhiên, chia đoạn thoáng dễ đọc bằng tiếng Việt.
                    - Tham chiếu tự nhiên lịch sử hội thoại nếu là câu hỏi tiếp nối.
                    """ + historyBlock + "\n\nTin nhắn hiện tại của người dùng:\n" + safeUserMessage;
        }
        return executeChatPrompt(prompt, hasImage ? imageBytes : null, mimeType);
    }

    private Optional<ChatOutcome> executeChatPrompt(String prompt, byte[] imageBytes, String mimeType) {
        PreparedImage prepared = (imageBytes != null && imageBytes.length > 0)
                ? prepareImageForVision(imageBytes, mimeType)
                : null;
        String base64 = prepared != null ? Base64.getEncoder().encodeToString(prepared.bytes()) : null;

        boolean hasImage = prepared != null;
        List<String> candidates = hasImage ? visionCandidateModels() : candidateModels();
        long deadlineNanos = System.nanoTime() + Duration.ofSeconds(hasImage ? 60 : 50).toNanos();
        for (int i = 0; i < candidates.size(); i++) {
            String model = candidates.get(i);
            if (i > 0 && System.nanoTime() >= deadlineNanos) {
                log.warn("Gemini Chat skipped remaining fallback models starting at {} (deadline reached)", model);
                break;
            }
            String endpoint = resolveEndpointForModel(model);
            try {
                Map<String, Object> body;
                if (isGenerateContentEndpoint(endpoint)) {
                    List<Map<String, Object>> parts = new ArrayList<>();
                    parts.add(Map.of("text", prompt));
                    if (base64 != null && prepared != null) {
                        parts.add(Map.of("inline_data", Map.of("mime_type", prepared.mimeType(), "data", base64)));
                    }
                    body = Map.of(
                            "contents", List.of(Map.of("parts", parts)),
                            "generationConfig", Map.of("max_output_tokens", 2048)
                    );
                } else if (base64 != null && prepared != null) {
                    List<Map<String, Object>> inputParts = List.of(
                            Map.of("type", "text", "text", prompt),
                            Map.of("type", "image", "data", base64, "mime_type", prepared.mimeType())
                    );
                    body = new LinkedHashMap<>();
                    body.put("model", model);
                    body.put("input", inputParts);
                    body.put("generation_config", Map.of(
                            "thinking_level", resolveVisionThinkingLevel(model),
                            "max_output_tokens", 2400
                    ));
                } else {
                    body = Map.of(
                            "model", model,
                            "input", prompt,
                            "generation_config", Map.of("thinking_level", "low", "max_output_tokens", 1800)
                    );
                }
                Map<String, String> headers = new LinkedHashMap<>();
                headers.put("Content-Type", "application/json; charset=UTF-8");
                headers.put("x-goog-api-key", properties.getApiKey().trim());
                if (!isGenerateContentEndpoint(endpoint)) {
                    headers.put("Api-Revision", INTERACTIONS_API_REVISION);
                }
                String payloadJson = objectMapper.writeValueAsString(body);
                HttpResult result = postWithSingleIoRetry(model, endpoint, headers, payloadJson, i == 0);
                if (result.statusCode() >= 400) {
                    String errMsg = extractErrorMessage(result.statusCode(), result.body());
                    log.warn("Gemini Chat model={} returned HTTP {}: {}", model, result.statusCode(), errMsg);
                    if (isFallbackEligibleStatus(result.statusCode())) {
                        continue;
                    }
                    return Optional.empty();
                }
                String rawModelText = extractModelText(result.body());
                String reply = cleanAiChatText(rawModelText);
                String richReply = formatRichAiChatText(rawModelText);
                if (!reply.isEmpty()) {
                    log.info("Gemini Chat model={} succeeded ({} chars)", model, reply.length());
                    return Optional.of(new ChatOutcome(reply, richReply, model));
                }
                log.warn("Gemini Chat model={} returned empty text, trying fallback...", model);
            } catch (Exception e) {
                log.warn("Gemini Chat model={} failed ({}): {}", model, e.getClass().getSimpleName(), e.getMessage());
                if (i == candidates.size() - 1) {
                    return Optional.empty();
                }
            }
        }
        return Optional.empty();
    }

    private static String formatHistoryBlock(List<Map<String, String>> history) {
        if (history == null || history.isEmpty()) return "";
        int start = Math.max(0, history.size() - 6);
        StringBuilder sb = new StringBuilder("\n\nLịch sử hội thoại gần nhất (để hiểu ngữ cảnh câu hỏi tiếp theo):");
        boolean hasEntries = false;
        for (int i = start; i < history.size(); i++) {
            Map<String, String> turn = history.get(i);
            if (turn == null) continue;
            String role = "user".equalsIgnoreCase(turn.get("role")) ? "Người dùng" : "Trợ lý SmartCook";
            String text = turn.get("text");
            if (text == null || text.isBlank()) continue;
            String clipped = text.trim();
            if (clipped.length() > 360) {
                clipped = clipped.substring(0, 360) + "...";
            }
            sb.append("\n- ").append(role).append(": ").append(clipped);
            hasEntries = true;
        }
        return hasEntries ? sb.toString() : "";
    }

    /** Làm sạch toàn bộ ký tự Markdown thô cho bản text thuần (`reply`). */
    public static String cleanAiChatText(String raw) {
        if (raw == null) return "";
        String cleaned = raw.replace("\r\n", "\n");
        cleaned = cleaned.replaceAll("(?m)^#{1,6}\\s*", "");
        cleaned = cleaned.replaceAll("(?m)^\\s*(?:-|•|\\*(?!\\*))\\s+", "• ");
        cleaned = cleaned.replace("**", "").replace("__", "").replace("```", "").replace("`", "");
        cleaned = cleaned.replaceAll("\\*([^*\\n]{1,160})\\*", "$1");
        cleaned = cleaned.replace("*", "");
        cleaned = cleaned.replaceAll("\n{3,}", "\n\n").trim();
        return cleaned;
    }

    /**
     * Giữ lại các cặp `**cụm từ nhấn mạnh**` khớp đôi hợp lệ để Frontend render chữ đậm + icon,
     * đồng thời dọn sạch mọi thẻ Markdown thừa (`###`, ```` ``` ````, `*` lẻ).
     */
    public static String formatRichAiChatText(String raw) {
        if (raw == null) return "";
        String normalized = raw.replace("\r\n", "\n");
        normalized = normalized.replaceAll("(?m)^#{1,6}\\s*", "");
        normalized = normalized.replaceAll("(?m)^\\s*(?:-|•|\\*(?!\\*))\\s+", "• ");
        normalized = normalized.replace("__", "").replace("```", "").replace("`", "");

        java.util.regex.Pattern boldPattern = java.util.regex.Pattern.compile("\\*\\*([^*\\n]{1,160}?)\\*\\*");
        java.util.regex.Matcher matcher = boldPattern.matcher(normalized);
        StringBuilder out = new StringBuilder();
        int cursor = 0;
        while (matcher.find()) {
            out.append(stripSingleAsterisks(normalized.substring(cursor, matcher.start())));
            String inner = matcher.group(1).trim();
            if (!inner.isEmpty()) {
                out.append("**").append(inner).append("**");
            }
            cursor = matcher.end();
        }
        out.append(stripSingleAsterisks(normalized.substring(cursor)));
        return out.toString().replaceAll("\n{3,}", "\n\n").trim();
    }

    private static String stripSingleAsterisks(String segment) {
        if (segment == null || segment.isEmpty()) return "";
        return segment.replace("**", "").replaceAll("\\*([^*\\n]{1,160})\\*", "$1").replace("*", "");
    }

    public List<LeftoverDishIdea> suggestLeftoverDishes(
            List<String> availableIngredients,
            List<String> expiringIngredients
    ) {
        return suggestLeftoverDishes(availableIngredients, expiringIngredients, List.of(), List.of());
    }

    public List<LeftoverDishIdea> suggestLeftoverDishes(
            List<String> availableIngredients,
            List<String> expiringIngredients,
            List<String> excludedIngredients,
            List<String> targetAudiences
    ) {
        if (!properties.isReady() || availableIngredients == null || availableIngredients.isEmpty()) {
            return List.of();
        }
        String expiringText = (expiringIngredients == null || expiringIngredients.isEmpty())
                ? "Không có nguyên liệu quá gấp."
                : String.join(", ", expiringIngredients);
        String excludeText = (excludedIngredients == null || excludedIngredients.isEmpty())
                ? ""
                : "\nQUAN TRỌNG - TUYỆT ĐỐI KHÔNG dùng nguyên liệu dị ứng/kiêng: " + String.join(", ", excludedIngredients) + ".";
        String audienceText = (targetAudiences == null || targetAudiences.isEmpty())
                ? ""
                : "\nĐối tượng ăn cùng gia đình: " + String.join(", ", targetAudiences)
                        + " (ưu tiên nấu chín kỹ, ít cay gắt, an toàn).";
        String prompt = """
                Bạn là đầu bếp thông minh của SmartCook chuyên tận dụng thực phẩm còn dư trong tủ lạnh để chống lãng phí.
                Nguyên liệu hiện có trong tủ lạnh: %s
                Nguyên liệu sắp hết hạn cần ưu tiên dùng ngay: %s%s%s

                Hãy gợi ý 3 món ăn thực tế, dễ nấu tại nhà của Việt Nam tận dụng tối đa các nguyên liệu và thức ăn thừa trên (đặc biệt ưu tiên thức ăn thừa đã nấu chín và nguyên liệu sắp hết hạn, ví dụ biến tấu cơm nguội, thịt kho dư, rau củ còn thừa thành món mới ngon miệng).
                Chỉ trả về JSON hợp lệ theo schema { "dishes": [ { "name", "reason", "usedIngredients", "minutes", "quickSteps" } ] }.
                """.formatted(String.join(", ", availableIngredients), expiringText, excludeText, audienceText);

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
        return generateRecipesWithStatus(query, category, difficulty, ingredient, existingNames, List.of(), List.of()).recipes();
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
        return generateRecipesWithStatus(query, category, difficulty, ingredient, existingNames, excludedIngredients, targetAudiences).recipes();
    }

    /**
     * Tạo tối đa 2-3 công thức có kiểm soát chất lượng, thời hạn tối đa 22s, rõ ràng mã lỗi nếu AI không sẵn sàng.
     */
    public AiRecipeGenerationResult generateRecipesWithStatus(
            String query,
            String category,
            String difficulty,
            String ingredient,
            List<String> existingNames,
            List<String> excludedIngredients,
            List<String> targetAudiences
    ) {
        if (query == null || query.isBlank()) {
            return new AiRecipeGenerationResult(false, "INVALID_INPUT", "Vui lòng nhập tên món ăn cần tìm.", "", List.of());
        }
        if (!properties.isReady()) {
            return new AiRecipeGenerationResult(
                    false,
                    "API_KEY_MISSING",
                    "Chưa cấu hình AI API Key tại Backend Spring Boot nên chưa thể tạo bản nháp bằng AI.",
                    "",
                    List.of()
            );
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
                Bạn là đầu bếp Việt Nam am hiểu ẩm thực vùng miền, chuẩn định lượng và quy trình nấu thực tế cho ứng dụng SmartCook.
                Người dùng đang tìm món: "%s".
                %s %s %s %s %s %s

                NGUYÊN TẮC BẮT BUỘC (VI PHẠM SẼ BỊ LOẠI BỎ):
                1. Xác định ĐÚNG món ăn "%s". TUYỆT ĐỐI KHÔNG nhầm sang món khác có tên gần giống (ví dụ: không biến Bánh tai yến thành Bánh bò/Bánh tiêu; không biến Cá kho thành Cá chiên).
                2. Nếu tên món là món truyền thống cụ thể (ví dụ "Bánh tai yến", "Bánh khọt"), hãy đề xuất 1-2 biến thể chuẩn xác của chính món đó (ví dụ bản truyền thống & bản hương vị biến tấu như lá dứa/khoai lang) và ghi rõ đặc điểm nhận diện vùng miền trong regionVariantsNote.
                3. ĐỐI CHIẾU NGUYÊN LIỆU <-> CÁC BƯỚC CHẶT CHẼ:
                   - Mọi nguyên liệu dùng trong bước nấu (kể cả nước ấm pha bột, dầu ăn dùng để chiên/xào, nước cốt dừa, nước mắm, đường, muối...) PHẢI có tên và định lượng > 0 trong `ingredients`.
                   - Không liệt kê nguyên liệu nào trong `ingredients` mà không được nhắc tới ở `detailedSteps` (trừ mục ghi role="trang trí" hoặc "ăn kèm").
                   - Dùng đơn vị đo phổ thông tiếng Việt (g, kg, ml, lít, muỗng canh, muỗng cà phê, quả, củ, lát, tép, nhánh...), tránh số lẻ kỳ quặc kiểu 0.4 nhánh hay 0.7 muỗng.
                4. Các bước chế biến (`detailedSteps`) phải rõ: action (tên bước), instruction (cách làm cụ thể + định lượng dùng), ingredientsUsed (tên các nguyên liệu dùng ở bước này), minutes (>0), doneCue (dấu hiệu nhận biết hoàn thành). Tuyệt đối không viết bước chung chung như "nấu cho chín".
                5. Ghi rõ `tools` (dụng cụ), `tips` (mẹo tránh hỏng), `safetyNotes` (lưu ý an toàn thực phẩm/dị ứng), `nutritionEstimate` (ước lượng tham khảo calo, protein, carbs, fat cho 1 khẩu phần).

                Trả về ĐÚNG JSON theo schema yêu cầu, không thêm văn bản ngoài JSON.
                """.formatted(query.trim(), catHint, diffHint, ingHint, avoidHint, allergyHint, audienceHint, query.trim());

        Map<String, Object> schema = buildAiRecipeArraySchema();
        List<String> candidates = candidateModels();
        int maxModels = Math.min(2, candidates.size());
        long deadlineMs = System.currentTimeMillis() + 22_000L;

        String lastErrorCode = "MODEL_UNAVAILABLE";
        String lastErrorMsg = "Trợ lý AI hiện quá tải, vui lòng thử lại sau ít giây.";
        String usedModel = "";

        for (int idx = 0; idx < maxModels; idx++) {
            if (System.currentTimeMillis() > deadlineMs) {
                return new AiRecipeGenerationResult(false, "TIMEOUT",
                        "Hệ thống AI mất quá nhiều thời gian phản hồi. Vui lòng thử lại.", usedModel, List.of());
            }
            String model = candidates.get(idx);
            usedModel = model;
            String currentPrompt = prompt;

            for (int attempt = 0; attempt < 2; attempt++) {
                if (System.currentTimeMillis() > deadlineMs) {
                    return new AiRecipeGenerationResult(false, "TIMEOUT",
                            "Quá thời gian xử lý AI. Bạn có thể bấm Thử lại ngay.", model, List.of());
                }
                String endpoint = resolveEndpointForModel(model);
                try {
                    Map<String, Object> body = buildAiRecipeRequestBody(endpoint, model, currentPrompt, schema);
                    Map<String, String> headers = new LinkedHashMap<>();
                    headers.put("Content-Type", "application/json; charset=UTF-8");
                    headers.put("x-goog-api-key", properties.getApiKey().trim());
                    if (!isGenerateContentEndpoint(endpoint)) {
                        headers.put("Api-Revision", INTERACTIONS_API_REVISION);
                    }

                    HttpResult result = transport.postJson(endpoint, headers, objectMapper.writeValueAsString(body));
                    int sc = result.statusCode();
                    if (sc == 401 || sc == 403) {
                        return new AiRecipeGenerationResult(false, "API_KEY_INVALID",
                                "AI API Key không hợp lệ hoặc không có quyền truy cập mô hình.", model, List.of());
                    }
                    if (sc == 429) {
                        lastErrorCode = "QUOTA_EXCEEDED";
                        lastErrorMsg = "API Key AI đã đạt giới hạn lượt gọi (Quota 429). Vui lòng thử lại sau ít phút.";
                        break;
                    }
                    if (sc == 503 && attempt == 0) {
                        log.warn("Gemini ai-search model={} returned 503, retrying once...", model);
                        Thread.sleep(650);
                        continue;
                    }
                    if (sc >= 400) {
                        lastErrorCode = "MODEL_UNAVAILABLE";
                        lastErrorMsg = "Máy chủ AI trả lỗi HTTP " + sc + ".";
                        log.warn("Gemini ai-search model={} returned HTTP {}", model, sc);
                        break;
                    }

                    String raw = stripMarkdownCodeFence(extractModelText(result.body()));
                    List<GeneratedRecipe> parsed = parseGeneratedRecipesJson(raw, query);
                    if (parsed.isEmpty()) {
                        lastErrorCode = "INSUFFICIENT_RELIABLE_INFO";
                        lastErrorMsg = "AI chưa tìm được công thức đủ tin cậy cho \"" + query.trim() + "\".";
                        if (attempt == 0) {
                            currentPrompt = prompt + "\nLưu ý: Lần trước phản hồi thiếu dữ liệu món. Chỉ trả về công thức hợp lệ hoặc danh sách rỗng nếu không chắc chắn.";
                            continue;
                        }
                        break;
                    }

                    // Kiểm tra chất lượng độc lập từng công thức trước khi chấp nhận
                    List<GeneratedRecipe> validated = new ArrayList<>();
                    List<String> validationRejects = new ArrayList<>();
                    for (GeneratedRecipe gr : parsed) {
                        var vr = vn.smartcook.recipe.AiRecipeValidator.validate(gr, query, ingredient, excludedIngredients);
                        if (vr.valid()) {
                            validated.add(gr);
                        } else {
                            validationRejects.add(gr.name() + ": " + vr.summaryText());
                        }
                    }

                    if (!validated.isEmpty()) {
                        log.info("Gemini ai-search model={} generated {} validated recipes for '{}'", model, validated.size(), query);
                        return new AiRecipeGenerationResult(true, "NONE", "", model, validated);
                    }

                    lastErrorCode = "VALIDATION_FAILED";
                    lastErrorMsg = "Bản nháp AI chưa đạt kiểm tra định lượng/bước làm: " + String.join(" | ", validationRejects);
                    if (attempt == 0) {
                        currentPrompt = prompt + "\nLỖI CẦN SỬA NGAY Ở LẦN TẠO TRƯỚC: " + String.join("; ", validationRejects)
                                + ". Hãy bổ sung đầy đủ mọi nguyên liệu được dùng trong các bước (như dầu ăn, nước ấm, đường, muối) và đảm bảo mọi nguyên liệu đều xuất hiện trong các bước.";
                        continue;
                    }
                    break;
                } catch (com.fasterxml.jackson.core.JsonProcessingException je) {
                    lastErrorCode = "INVALID_JSON";
                    lastErrorMsg = "Phản hồi AI không đúng định dạng JSON chuẩn.";
                    log.warn("Gemini ai-search model={} invalid JSON: {}", model, je.getMessage());
                    if (attempt == 0) {
                        currentPrompt = prompt + "\nCHÚ Ý: Chỉ xuất duy nhất 1 object JSON hợp lệ theo schema {\"recipes\": [...]}, không markdown, không chú thích.";
                        continue;
                    }
                    break;
                } catch (java.net.http.HttpTimeoutException | java.net.SocketTimeoutException te) {
                    lastErrorCode = "TIMEOUT";
                    lastErrorMsg = "Kết nối tới AI bị hết thời gian chờ (Timeout). Vui lòng thử lại.";
                    log.warn("Gemini ai-search model={} timeout: {}", model, te.getMessage());
                    break;
                } catch (java.io.IOException ioe) {
                    lastErrorCode = "NETWORK_ERROR";
                    lastErrorMsg = "Không thể kết nối mạng tới dịch vụ AI.";
                    log.warn("Gemini ai-search model={} network error: {}", model, ioe.getMessage());
                    break;
                } catch (Exception e) {
                    lastErrorCode = "MODEL_UNAVAILABLE";
                    lastErrorMsg = "Lỗi xử lý dữ liệu công thức AI: " + e.getMessage();
                    log.warn("Gemini ai-search model={} failed: {}", model, e.getMessage());
                    break;
                }
            }
        }
        return new AiRecipeGenerationResult(false, lastErrorCode, lastErrorMsg, usedModel, List.of());
    }

    /**
     * Yêu cầu AI điều chỉnh bản nháp công thức hiện tại theo phản hồi người dùng (bớt ngọt, đổi nguyên liệu, tăng khẩu phần...).
     */
    public AiRecipeGenerationResult adjustAiRecipeDraft(
            Map<String, Object> currentDraft,
            String instruction,
            List<String> excludedIngredients
    ) {
        if (!properties.isReady()) {
            return new AiRecipeGenerationResult(false, "API_KEY_MISSING",
                    "Chưa cấu hình AI API Key tại Backend Spring Boot.", "", List.of());
        }
        String dishName = currentDraft != null && currentDraft.get("name") != null
                ? currentDraft.get("name").toString().trim()
                : "";
        if (dishName.isEmpty() || instruction == null || instruction.isBlank()) {
            return new AiRecipeGenerationResult(false, "INVALID_INPUT",
                    "Thiếu thông tin bản nháp hoặc yêu cầu điều chỉnh.", "", List.of());
        }
        String draftJson;
        try {
            draftJson = objectMapper.writeValueAsString(currentDraft);
        } catch (Exception e) {
            return new AiRecipeGenerationResult(false, "INVALID_INPUT", "Không đọc được bản nháp.", "", List.of());
        }
        String allergyHint = (excludedIngredients != null && !excludedIngredients.isEmpty())
                ? "Tuyệt đối tránh các thành phần dị ứng/kiêng sau: " + String.join(", ", excludedIngredients) + "."
                : "";
        String prompt = """
                Bạn đang hỗ trợ người dùng điều chỉnh một bản nháp công thức nấu ăn trong ứng dụng SmartCook.
                Bản nháp hiện tại (JSON): %s
                Yêu cầu điều chỉnh từ người dùng: "%s".
                %s

                Hãy giữ nguyên bản chất món "%s" nhưng điều chỉnh lại định lượng nguyên liệu, dụng cụ, các bước nấu, mẹo và dinh dưỡng ước lượng cho khớp chính xác với yêu cầu trên.
                Mọi nguyên liệu trong `ingredients` phải có mặt trong `detailedSteps` và ngược lại (không bỏ sót nước ấm/dầu ăn/gia vị).
                Trả về đúng 1 công thức hoàn chỉnh trong mảng JSON `recipes` (1 phần tử) theo schema.
                """.formatted(draftJson, instruction.trim(), allergyHint, dishName);

        Map<String, Object> schema = buildAiRecipeArraySchema();
        List<String> candidates = candidateModels();
        for (int idx = 0; idx < Math.min(2, candidates.size()); idx++) {
            String model = candidates.get(idx);
            String endpoint = resolveEndpointForModel(model);
            try {
                Map<String, Object> body = buildAiRecipeRequestBody(endpoint, model, prompt, schema);
                Map<String, String> headers = new LinkedHashMap<>();
                headers.put("Content-Type", "application/json; charset=UTF-8");
                headers.put("x-goog-api-key", properties.getApiKey().trim());
                if (!isGenerateContentEndpoint(endpoint)) {
                    headers.put("Api-Revision", INTERACTIONS_API_REVISION);
                }
                HttpResult result = transport.postJson(endpoint, headers, objectMapper.writeValueAsString(body));
                if (result.statusCode() == 401 || result.statusCode() == 403) {
                    return new AiRecipeGenerationResult(false, "API_KEY_INVALID", "AI API Key không hợp lệ.", model, List.of());
                }
                if (result.statusCode() == 429) {
                    return new AiRecipeGenerationResult(false, "QUOTA_EXCEEDED", "AI tạm đạt giới hạn lượt gọi (429).", model, List.of());
                }
                if (result.statusCode() >= 400) continue;
                String raw = stripMarkdownCodeFence(extractModelText(result.body()));
                List<GeneratedRecipe> parsed = parseGeneratedRecipesJson(raw, dishName);
                List<GeneratedRecipe> validList = new ArrayList<>();
                for (GeneratedRecipe g : parsed) {
                    if (vn.smartcook.recipe.AiRecipeValidator.validate(g, dishName, null, excludedIngredients).valid()) {
                        validList.add(g);
                    }
                }
                if (!validList.isEmpty()) {
                    return new AiRecipeGenerationResult(true, "NONE", "", model, validList);
                }
            } catch (Exception e) {
                log.warn("Gemini adjustAiRecipeDraft model={} failed: {}", model, e.getMessage());
            }
        }
        return new AiRecipeGenerationResult(false, "VALIDATION_FAILED",
                "Không thể điều chỉnh bản nháp theo yêu cầu mà vẫn đảm bảo định lượng hợp lệ.", "", List.of());
    }

    private Map<String, Object> buildAiRecipeRequestBody(
            String endpoint,
            String model,
            String prompt,
            Map<String, Object> schema
    ) {
        if (isGenerateContentEndpoint(endpoint)) {
            return Map.of(
                    "contents", List.of(Map.of("parts", List.of(Map.of("text", prompt)))),
                    "generationConfig", Map.of(
                            "response_mime_type", "application/json",
                            "response_schema", schema
                    )
            );
        }
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", model);
        body.put("input", List.of(Map.of("type", "text", "text", prompt)));
        String thinkingLevel = (model.contains("flash-lite") || model.startsWith("gemini-3.6-flash"))
                ? "minimal"
                : "low";
        body.put("generation_config", Map.of("thinking_level", thinkingLevel, "max_output_tokens", 4096));
        body.put("response_format", Map.of(
                "type", "text",
                "mime_type", "application/json",
                "schema", schema
        ));
        return body;
    }

    private Map<String, Object> buildAiRecipeArraySchema() {
        Map<String, Object> ingSchema = Map.of(
                "type", "object",
                "properties", Map.of(
                        "name", Map.of("type", "string"),
                        "amount", Map.of("type", "number"),
                        "unit", Map.of("type", "string"),
                        "role", Map.of("type", "string", "description", "Vai trò: nguyên liệu chính, chất tạo lỏng, gia vị, dầu chiên hoặc ăn kèm")
                ),
                "required", List.of("name", "amount", "unit")
        );
        Map<String, Object> stepSchema = Map.of(
                "type", "object",
                "properties", Map.of(
                        "action", Map.of("type", "string"),
                        "instruction", Map.of("type", "string"),
                        "ingredientsUsed", Map.of("type", "array", "items", Map.of("type", "string")),
                        "minutes", Map.of("type", "integer"),
                        "doneCue", Map.of("type", "string")
                ),
                "required", List.of("action", "instruction", "doneCue")
        );
        Map<String, Object> nutriSchema = Map.of(
                "type", "object",
                "properties", Map.of(
                        "calories", Map.of("type", "integer"),
                        "protein", Map.of("type", "number"),
                        "carbs", Map.of("type", "number"),
                        "fat", Map.of("type", "number")
                ),
                "required", List.of("calories", "protein", "carbs", "fat")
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
        recipeProps.put("regionVariantsNote", Map.of("type", "string"));
        recipeProps.put("imageSearchQuery", Map.of("type", "string"));
        recipeProps.put("ingredients", Map.of("type", "array", "items", ingSchema));
        recipeProps.put("tools", Map.of("type", "array", "items", Map.of("type", "string")));
        recipeProps.put("detailedSteps", Map.of("type", "array", "items", stepSchema));
        recipeProps.put("tips", Map.of("type", "array", "items", Map.of("type", "string")));
        recipeProps.put("safetyNotes", Map.of("type", "string"));
        recipeProps.put("nutritionEstimate", nutriSchema);

        return Map.of(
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
                                                "imageSearchQuery", "ingredients", "detailedSteps"
                                        )
                                )
                        )
                ),
                "required", List.of("recipes")
        );
    }

    private List<GeneratedRecipe> parseGeneratedRecipesJson(String raw, String query)
            throws com.fasterxml.jackson.core.JsonProcessingException {
        JsonNode root = objectMapper.readTree(raw);
        JsonNode arr = root.path("recipes");
        if (!arr.isArray()) return List.of();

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
            String desc = node.path("description").asText("Bản nháp công thức cho món " + query + ".").trim();
            String regionNote = node.path("regionVariantsNote").asText("").trim();
            String imgQuery = node.path("imageSearchQuery").asText("").trim();

            List<GeneratedRecipeIngredient> ings = new ArrayList<>();
            JsonNode ingsNode = node.path("ingredients");
            if (ingsNode.isArray()) {
                for (JsonNode iNode : ingsNode) {
                    String iName = iNode.path("name").asText("").trim();
                    if (iName.isEmpty()) continue;
                    double amt = iNode.path("amount").asDouble(0.0);
                    String unit = iNode.path("unit").asText("").trim();
                    String role = iNode.path("role").asText("").trim();
                    ings.add(new GeneratedRecipeIngredient(iName, amt, unit, role));
                }
            }
            if (ings.isEmpty()) continue;

            List<String> tools = new ArrayList<>();
            if (node.path("tools").isArray()) {
                for (JsonNode tNode : node.path("tools")) {
                    String tool = tNode.asText("").trim();
                    if (!tool.isEmpty()) tools.add(tool);
                }
            }

            List<GeneratedRecipeStep> detailedSteps = new ArrayList<>();
            List<String> steps = new ArrayList<>();
            if (node.path("detailedSteps").isArray() && !node.path("detailedSteps").isEmpty()) {
                for (JsonNode sNode : node.path("detailedSteps")) {
                    String action = sNode.path("action").asText("").trim();
                    String instruction = sNode.path("instruction").asText("").trim();
                    String doneCue = sNode.path("doneCue").asText("").trim();
                    int mins = Math.max(1, Math.min(180, sNode.path("minutes").asInt(5)));
                    List<String> used = new ArrayList<>();
                    if (sNode.path("ingredientsUsed").isArray()) {
                        for (JsonNode uNode : sNode.path("ingredientsUsed")) {
                            String u = uNode.asText("").trim();
                            if (!u.isEmpty()) used.add(u);
                        }
                    }
                    if (instruction.isEmpty()) continue;
                    detailedSteps.add(new GeneratedRecipeStep(action, instruction, used, mins, doneCue));
                    StringBuilder line = new StringBuilder();
                    if (!action.isEmpty()) line.append(action).append(": ");
                    line.append(instruction);
                    if (!doneCue.isEmpty()) line.append(" (Dấu hiệu đạt: ").append(doneCue).append(")");
                    steps.add(line.toString());
                }
            } else if (node.path("steps").isArray()) {
                for (JsonNode sNode : node.path("steps")) {
                    String st = sNode.asText("").trim();
                    if (!st.isEmpty()) steps.add(st);
                }
            }
            if (steps.isEmpty()) continue;

            List<String> tips = new ArrayList<>();
            if (node.path("tips").isArray()) {
                for (JsonNode tipNode : node.path("tips")) {
                    String tip = tipNode.asText("").trim();
                    if (!tip.isEmpty()) tips.add(tip);
                }
            }
            String safetyNotes = node.path("safetyNotes").asText("").trim();

            GeneratedNutritionEstimate nutritionEstimate = null;
            JsonNode nNode = node.path("nutritionEstimate");
            if (nNode.isObject() && nNode.path("calories").asInt(0) > 0) {
                nutritionEstimate = new GeneratedNutritionEstimate(
                        Math.max(0, nNode.path("calories").asInt(0)),
                        Math.max(0.0, nNode.path("protein").asDouble(0.0)),
                        Math.max(0.0, nNode.path("carbs").asDouble(0.0)),
                        Math.max(0.0, nNode.path("fat").asDouble(0.0)),
                        true,
                        "Ước lượng tham khảo từ AI — sẽ được đối chiếu với bảng dinh dưỡng SmartCook."
                );
            }

            out.add(new GeneratedRecipe(
                    name, cat, prep, cook, diff, cost, serv, desc, imgQuery,
                    ings, steps, tools, detailedSteps, tips, safetyNotes, nutritionEstimate, regionNote
            ));
        }
        return out;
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

    private static final String RECEIPT_OCR_PROMPT = """
            Bạn là hệ thống OCR hóa đơn đi chợ / siêu thị Việt Nam cho ứng dụng SmartCook.
            Hãy đọc ảnh hóa đơn mua hàng và trích xuất:
            - storeName: tên siêu thị/cửa hàng (VD: Co.opmart, WinMart, Bách Hóa Xanh, Go!, Chợ truyền thống...).
            - purchaseDate: ngày mua định dạng YYYY-MM-DD nếu đọc được, hoặc chuỗi rỗng.
            - totalAmountVnd: tổng tiền thanh toán VND (số nguyên, VD: 285000).
            - items: danh sách các mặt hàng THỰC PHẨM & GIA VỊ trên hóa đơn (bỏ qua túi nilon, phí ship, đồ gia dụng không ăn được).
              Mỗi dòng gồm:
              - name: tên thực phẩm tiếng Việt rõ ràng gọn đẹp (chuẩn hóa bỏ mã SKU nội bộ siêu thị).
              - quantity: số lượng hoặc khối lượng thực (VD 0.5 nếu 500g->500 + unit="g", hoặc 2 + unit="hộp").
              - unit: đơn vị phổ biến tiếng Việt (g, kg, ml, l, hộp, chai, bó, vỉ, gói, quả, trái, củ, phần).
              - priceVnd: thành tiền của mặt hàng đó (VND, số nguyên >= 0).
              - category: đúng 1 trong ["Rau củ", "Trái cây", "Thịt & Hải sản", "Sữa & Đồ uống", "Gia vị", "Thực phẩm", "Khác"].
              - shelfLifeDays: ước lượng số ngày bảo quản hợp lý (rau lá 3-4 ngày, thịt cá 2-3 ngày, đồ khô/gia vị 30-180 ngày).
            Chỉ trả về JSON hợp lệ đúng schema.
            """;

    private Map<String, Object> buildInteractionsVisionPayload(
            String model, String mimeType, String base64, String prompt, Map<String, Object> schema) {
        Map<String, Object> textPart = Map.of(
                "type", "text",
                "text", prompt
        );
        Map<String, Object> imagePart = Map.of(
                "type", "image",
                "data", base64,
                "mime_type", mimeType
        );
        Map<String, Object> responseFormat = Map.of(
                "type", "text",
                "mime_type", "application/json",
                "schema", schema
        );
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", model);
        body.put("input", List.of(textPart, imagePart));
        body.put("generation_config", Map.of(
                "thinking_level", resolveVisionThinkingLevel(model),
                "max_output_tokens", 4096
        ));
        body.put("response_format", responseFormat);
        return body;
    }

    private Map<String, Object> buildGenerateContentVisionPayload(
            String mimeType, String base64, String prompt, Map<String, Object> schema) {
        return buildGenerateContentVisionPayload(mimeType, base64, prompt, schema, 4096);
    }

    private Map<String, Object> buildGenerateContentVisionPayload(
            String mimeType, String base64, String prompt, Map<String, Object> schema, int maxTokens) {
        Map<String, Object> textPart = Map.of("text", prompt);
        Map<String, Object> inlineData = Map.of(
                "inline_data", Map.of(
                        "mime_type", mimeType,
                        "data", base64
                )
        );
        Map<String, Object> generationConfig = Map.of(
                "response_mime_type", "application/json",
                "response_schema", schema,
                "max_output_tokens", maxTokens
        );
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("contents", List.of(Map.of("parts", List.of(textPart, inlineData))));
        body.put("generationConfig", generationConfig);
        return body;
    }

    private Map<String, Object> receiptResponseSchema() {
        Map<String, Object> itemProps = new LinkedHashMap<>();
        itemProps.put("name", Map.of("type", "string"));
        itemProps.put("quantity", Map.of("type", "number"));
        itemProps.put("unit", Map.of("type", "string"));
        itemProps.put("priceVnd", Map.of("type", "integer"));
        itemProps.put("category", Map.of("type", "string"));
        itemProps.put("shelfLifeDays", Map.of("type", "integer"));

        Map<String, Object> itemSchema = Map.of(
                "type", "object",
                "properties", itemProps,
                "required", List.of("name", "quantity", "unit", "priceVnd", "category", "shelfLifeDays")
        );

        Map<String, Object> rootProps = new LinkedHashMap<>();
        rootProps.put("storeName", Map.of("type", "string"));
        rootProps.put("purchaseDate", Map.of("type", "string"));
        rootProps.put("totalAmountVnd", Map.of("type", "integer"));
        rootProps.put("items", Map.of("type", "array", "items", itemSchema));

        return Map.of(
                "type", "object",
                "properties", rootProps,
                "required", List.of("storeName", "totalAmountVnd", "items")
        );
    }

    private ReceiptScanOutcome parseReceiptJson(String modelUsed, String rawText) throws IOException {
        String cleaned = stripMarkdownCodeFence(rawText);
        if (cleaned.isEmpty()) {
            return new ReceiptScanOutcome(modelUsed, "Siêu thị", "", 0, List.of());
        }
        JsonNode root = objectMapper.readTree(cleaned);
        String store = root.path("storeName").asText("Siêu thị / Chợ").trim();
        if (store.isEmpty()) store = "Siêu thị / Chợ";
        String purchaseDate = root.path("purchaseDate").asText("").trim();
        int totalAmount = Math.max(0, root.path("totalAmountVnd").asInt(0));

        List<RecognizedReceiptItem> items = new ArrayList<>();
        JsonNode arr = root.path("items");
        if (arr.isArray()) {
            for (JsonNode n : arr) {
                String name = n.path("name").asText("").trim();
                if (name.isEmpty()) continue;
                double qty = n.path("quantity").asDouble(1.0);
                if (!Double.isFinite(qty) || qty <= 0) qty = 1.0;
                String unit = n.path("unit").asText("phần").trim();
                if (unit.isEmpty()) unit = "phần";
                int price = Math.max(0, n.path("priceVnd").asInt(0));
                String category = n.path("category").asText("Thực phẩm").trim();
                if (category.isEmpty()) category = "Thực phẩm";
                int shelfDays = Math.max(1, Math.min(365, n.path("shelfLifeDays").asInt(5)));
                items.add(new RecognizedReceiptItem(name, qty, unit, price, category, shelfDays));
            }
        }
        if (totalAmount == 0 && !items.isEmpty()) {
            totalAmount = items.stream().mapToInt(RecognizedReceiptItem::priceVnd).sum();
        }
        return new ReceiptScanOutcome(modelUsed, store, purchaseDate, totalAmount, items);
    }

    private Map<String, Object> ingredientResponseSchema() {
        Map<String, Object> itemProperties = new LinkedHashMap<>();
        itemProperties.put("name", Map.of("type", "string", "description", "Tên thực phẩm/trái cây tiếng Việt chuẩn xác."));
        itemProperties.put("quantity", Map.of("type", "number", "description", "Số lượng nhận diện được."));
        itemProperties.put("unit", Map.of("type", "string", "description", "Đơn vị đếm tiếng Việt tự nhiên."));
        itemProperties.put("category", Map.of("type", "string", "description", "Nhóm thực phẩm tiếng Việt."));
        itemProperties.put("shelfLifeDays", Map.of("type", "integer", "description", "Số ngày bảo quản còn lại (0 nếu đã hỏng, 1 nếu sắp hỏng)."));
        itemProperties.put("freshnessStatus", Map.of("type", "string", "description", "Độ tươi: tuoi, sap_hong, hoặc hong."));
        itemProperties.put("freshnessNote", Map.of("type", "string", "description", "Nhận xét ngắn về độ tươi/dấu hiệu sắp hỏng hoặc hỏng nếu có."));
        itemProperties.put("confidence", Map.of("type", "number", "description", "Mức độ chắc chắn nhận diện từ 0.0 đến 1.0."));

        Map<String, Object> itemSchema = Map.of(
                "type", "object",
                "properties", itemProperties,
                "required", List.of("name", "quantity", "unit", "category", "shelfLifeDays", "freshnessStatus")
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
            if (item.has("confidence")) {
                double conf = item.path("confidence").asDouble(1.0);
                if (conf > 1.0 && conf <= 100.0) conf /= 100.0;
                if (Double.isFinite(conf) && conf < 0.45) {
                    continue;
                }
            }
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
            String rawFresh = item.path("freshnessStatus").asText("").trim().toLowerCase(Locale.ROOT);
            int shelfDays = item.path("shelfLifeDays").asInt(5);
            String freshnessStatus = normalizeFreshnessStatus(rawFresh, shelfDays);
            if ("hong".equals(freshnessStatus)) {
                shelfDays = 0;
            } else if ("sap_hong".equals(freshnessStatus)) {
                shelfDays = Math.max(1, Math.min(2, shelfDays));
            } else {
                shelfDays = Math.max(1, Math.min(365, shelfDays));
            }
            String freshnessNote = item.path("freshnessNote").asText("").trim();
            if (freshnessNote.length() > 240) {
                freshnessNote = freshnessNote.substring(0, 240);
            }
            parsed.add(new RecognizedIngredient(name, qty, unit, category, shelfDays, freshnessStatus, freshnessNote));
        }
        return mergeDuplicateIngredients(parsed);
    }

    private static List<RecognizedIngredient> mergeDuplicateIngredients(List<RecognizedIngredient> items) {
        if (items.size() <= 1) return items;
        Map<String, RecognizedIngredient> merged = new LinkedHashMap<>();
        for (RecognizedIngredient item : items) {
            String normName = normalizeIngredientKey(item.name());
            String normUnit = normalizeIngredientKey(item.unit());
            String key = normName + "|" + normUnit + "|" + item.freshnessStatus();
            RecognizedIngredient existing = merged.get(key);
            if (existing == null) {
                merged.put(key, item);
            } else {
                double sumQty = Math.round((existing.quantity() + item.quantity()) * 100.0) / 100.0;
                int minDays = Math.min(existing.shelfLifeDays(), item.shelfLifeDays());
                String mergedNote = !existing.freshnessNote().isBlank() ? existing.freshnessNote() : item.freshnessNote();
                merged.put(key, new RecognizedIngredient(
                        existing.name(), sumQty, existing.unit(), existing.category(),
                        minDays, existing.freshnessStatus(), mergedNote));
            }
        }
        return new ArrayList<>(merged.values());
    }

    private static String normalizeIngredientKey(String raw) {
        if (raw == null) return "";
        String lower = raw.toLowerCase(Locale.ROOT).replace('đ', 'd');
        return Normalizer.normalize(lower, Normalizer.Form.NFD)
                .replaceAll("\\p{InCombiningDiacriticalMarks}+", "")
                .replaceAll("[^a-z0-9]+", " ")
                .trim();
    }

    private static String normalizeFreshnessStatus(String raw, int shelfDays) {
        if (raw.contains("hong") && (raw.contains("sap") || raw.contains("can_dung") || raw.contains("near"))) {
            return "sap_hong";
        }
        if (raw.equals("hong") || raw.equals("spoiled") || raw.equals("rotten") || raw.contains("thoi") || shelfDays <= 0) {
            return "hong";
        }
        if (raw.contains("sap") || raw.contains("heo") || raw.contains("chin_ruc") || shelfDays <= 2) {
            return "sap_hong";
        }
        return "tuoi";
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

    /**
     * Thứ tự model ưu tiên độ chính xác thị giác cao (gemini-3-flash-preview trước),
     * chỉ đặt model cấu hình lên đầu khi người dùng chỉ định rõ model không phải lite.
     */
    List<String> visionCandidateModels() {
        String configured = resolveModel();
        LinkedHashSet<String> ordered = new LinkedHashSet<>();
        if (!configured.contains("flash-lite")) {
            ordered.add(configured);
        }
        ordered.addAll(VISION_FALLBACK_MODELS);
        ordered.add(configured);
        return new ArrayList<>(ordered);
    }

    static String resolveVisionThinkingLevel(String model) {
        if (model == null) return "low";
        String m = model.toLowerCase(Locale.ROOT);
        // Với các bản flash-lite, bật thinking_level "medium" giúp phân tích tủ lạnh & trái cây chuẩn hơn rõ rệt
        if (m.contains("flash-lite")) {
            return "medium";
        }
        return "low";
    }

    private boolean isFallbackEligibleStatus(int statusCode) {
        return statusCode == 404 || statusCode == 429 || statusCode == 500 || statusCode == 503;
    }

    private boolean isDefaultGoogleInteractionsUrl(String endpoint) {
        return endpoint != null && endpoint.contains("generativelanguage.googleapis.com") && endpoint.contains("interactions");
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
        return encodeUprightScaledJpeg(rawBytes, declaredMimeType, MAX_IMAGE_DIMENSION, OPTIMIZE_THRESHOLD_BYTES, JPEG_QUALITY);
    }

    static int readJpegExifOrientation(byte[] bytes) {
        if (bytes == null || bytes.length < 12) return 1;
        if ((bytes[0] & 0xFF) != 0xFF || (bytes[1] & 0xFF) != 0xD8) return 1;
        int pos = 2;
        while (pos + 4 <= bytes.length) {
            int markerByte = bytes[pos] & 0xFF;
            if (markerByte != 0xFF) break;
            while (pos < bytes.length && (bytes[pos] & 0xFF) == 0xFF) pos++;
            if (pos >= bytes.length) break;
            int marker = bytes[pos] & 0xFF;
            pos++;
            if (marker == 0xD9 || marker == 0xDA) break;
            if (pos + 2 > bytes.length) break;
            int segLen = ((bytes[pos] & 0xFF) << 8) | (bytes[pos + 1] & 0xFF);
            if (segLen < 2 || pos + segLen > bytes.length) break;
            if (marker == 0xE1 && segLen >= 14
                    && bytes[pos + 2] == 'E' && bytes[pos + 3] == 'x'
                    && bytes[pos + 4] == 'i' && bytes[pos + 5] == 'f'
                    && bytes[pos + 6] == 0 && bytes[pos + 7] == 0) {
                int tiffStart = pos + 8;
                int tiffEnd = pos + segLen;
                if (tiffStart + 8 > tiffEnd) return 1;
                boolean littleEndian = bytes[tiffStart] == 'I' && bytes[tiffStart + 1] == 'I';
                boolean bigEndian = bytes[tiffStart] == 'M' && bytes[tiffStart + 1] == 'M';
                if (!littleEndian && !bigEndian) return 1;
                int ifdOffset = readInt32(bytes, tiffStart + 4, littleEndian);
                int ifdPos = tiffStart + ifdOffset;
                if (ifdPos < tiffStart || ifdPos + 2 > tiffEnd) return 1;
                int entryCount = readUint16(bytes, ifdPos, littleEndian);
                for (int e = 0; e < entryCount; e++) {
                    int entryPos = ifdPos + 2 + e * 12;
                    if (entryPos + 12 > tiffEnd) break;
                    int tag = readUint16(bytes, entryPos, littleEndian);
                    if (tag == 0x0112) {
                        int orientation = readUint16(bytes, entryPos + 8, littleEndian);
                        return (orientation >= 1 && orientation <= 8) ? orientation : 1;
                    }
                }
                return 1;
            }
            pos += segLen;
        }
        return 1;
    }

    private static int readUint16(byte[] b, int off, boolean littleEndian) {
        return littleEndian
                ? ((b[off] & 0xFF) | ((b[off + 1] & 0xFF) << 8))
                : (((b[off] & 0xFF) << 8) | (b[off + 1] & 0xFF));
    }

    private static int readInt32(byte[] b, int off, boolean littleEndian) {
        if (littleEndian) {
            return (b[off] & 0xFF) | ((b[off + 1] & 0xFF) << 8)
                    | ((b[off + 2] & 0xFF) << 16) | ((b[off + 3] & 0xFF) << 24);
        }
        return ((b[off] & 0xFF) << 24) | ((b[off + 1] & 0xFF) << 16)
                | ((b[off + 2] & 0xFF) << 8) | (b[off + 3] & 0xFF);
    }

    private static BufferedImage orientAndScaleImage(BufferedImage src, int orientation, int maxDim) {
        int w = src.getWidth();
        int h = src.getHeight();
        boolean swapDims = (orientation >= 5 && orientation <= 8);
        int orientedW = swapDims ? h : w;
        int orientedH = swapDims ? w : h;
        double scale = Math.min(1.0, (double) maxDim / Math.max(orientedW, orientedH));
        int dstW = Math.max(1, (int) Math.round(orientedW * scale));
        int dstH = Math.max(1, (int) Math.round(orientedH * scale));

        AffineTransform tx = new AffineTransform();
        switch (orientation) {
            case 2 -> { tx.scale(-1, 1); tx.translate(-w, 0); }
            case 3 -> { tx.translate(w, h); tx.rotate(Math.PI); }
            case 4 -> { tx.scale(1, -1); tx.translate(0, -h); }
            case 5 -> { tx.rotate(Math.PI / 2); tx.scale(1, -1); }
            case 6 -> { tx.translate(h, 0); tx.rotate(Math.PI / 2); }
            case 7 -> { tx.scale(-1, 1); tx.translate(-h, 0); tx.translate(0, w); tx.rotate(3 * Math.PI / 2); }
            case 8 -> { tx.translate(0, w); tx.rotate(3 * Math.PI / 2); }
            default -> { }
        }
        AffineTransform scaledTx = AffineTransform.getScaleInstance(scale, scale);
        scaledTx.concatenate(tx);

        BufferedImage rgb = new BufferedImage(dstW, dstH, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = rgb.createGraphics();
        try {
            g.setColor(Color.WHITE);
            g.fillRect(0, 0, dstW, dstH);
            g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BICUBIC);
            g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
            g.drawImage(src, scaledTx, null);
        } finally {
            g.dispose();
        }
        return rgb;
    }

    private PreparedImage encodeUprightScaledJpeg(
            byte[] rawBytes,
            String declaredMimeType,
            int maxDim,
            int targetThresholdBytes,
            float jpegQuality
    ) {
        String detectedMime = detectMimeType(rawBytes, declaredMimeType);
        if (rawBytes == null || rawBytes.length == 0) {
            return new PreparedImage(new byte[0], detectedMime);
        }
        int orientation = "image/jpeg".equals(detectedMime) ? readJpegExifOrientation(rawBytes) : 1;
        if (orientation == 1 && rawBytes.length <= targetThresholdBytes) {
            return new PreparedImage(rawBytes, detectedMime);
        }
        try {
            BufferedImage src = ImageIO.read(new ByteArrayInputStream(rawBytes));
            if (src == null) {
                return new PreparedImage(rawBytes, detectedMime);
            }
            boolean needsResize = Math.max(src.getWidth(), src.getHeight()) > maxDim;
            if (orientation == 1 && !needsResize && rawBytes.length <= targetThresholdBytes) {
                return new PreparedImage(rawBytes, detectedMime);
            }
            BufferedImage rgb = orientAndScaleImage(src, orientation, maxDim);

            ByteArrayOutputStream baos = new ByteArrayOutputStream();
            Iterator<ImageWriter> writers = ImageIO.getImageWritersByFormatName("jpg");
            if (writers.hasNext()) {
                ImageWriter writer = writers.next();
                try (ImageOutputStream ios = ImageIO.createImageOutputStream(baos)) {
                    writer.setOutput(ios);
                    ImageWriteParam param = writer.getDefaultWriteParam();
                    if (param.canWriteCompressed()) {
                        param.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
                        param.setCompressionQuality(jpegQuality);
                    }
                    writer.write(null, new IIOImage(rgb, null, null), param);
                } finally {
                    writer.dispose();
                }
            } else {
                ImageIO.write(rgb, "jpg", baos);
            }
            if (baos.size() > 0 && (orientation > 1 || baos.size() < rawBytes.length)) {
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

    /**
     * Kết quả kiểm duyệt ảnh món ăn bằng AI Vision (chỉ mang tính hỗ trợ xác minh).
     */
    public record VisionImageAuditResult(
            boolean available,
            boolean isRelevant,
            double confidence,
            String detectedDish,
            List<String> detectedIngredients,
            List<String> mismatchReasons
    ) {
        public static VisionImageAuditResult unavailable(String reason) {
            return new VisionImageAuditResult(false, false, 0.0, "", List.of(), List.of(reason));
        }
    }

    /**
     * Kết quả sinh ảnh minh họa món ăn bằng Gemini/Imagen API.
     */
    public record GeneratedDishImage(
            byte[] bytes,
            String mimeType,
            String modelUsed,
            String promptUsed
    ) { }

    /**
     * Gọi Gemini API với Structured Output JSON schema (text-only), dùng chung cho SmartCook AI Hub.
     */
    public Optional<JsonNode> generateStructuredJson(
            String prompt,
            Map<String, Object> schema,
            int maxOutputTokens
    ) {
        return generateStructuredVisionJson(prompt, null, null, schema, maxOutputTokens);
    }

    /**
     * Gọi Gemini API với Structured Output JSON schema (hỗ trợ đính kèm ảnh nếu có).
     */
    public Optional<JsonNode> generateStructuredVisionJson(
            String prompt,
            byte[] imageBytes,
            String mimeType,
            Map<String, Object> schema,
            int maxOutputTokens
    ) {
        if (!properties.isReady() || prompt == null || prompt.isBlank() || schema == null) {
            return Optional.empty();
        }
        PreparedImage prepared = (imageBytes != null && imageBytes.length > 0)
                ? prepareImageForVision(imageBytes, mimeType)
                : null;
        String base64 = prepared != null ? Base64.getEncoder().encodeToString(prepared.bytes()) : null;
        int safeTokens = Math.max(512, Math.min(4096, maxOutputTokens));

        boolean hasImage = prepared != null;
        List<String> candidates = hasImage ? visionCandidateModels() : candidateModels();
        long deadlineNanos = System.nanoTime() + Duration.ofSeconds(hasImage ? 65 : 50).toNanos();
        for (int i = 0; i < candidates.size(); i++) {
            String model = candidates.get(i);
            if (i > 0 && System.nanoTime() >= deadlineNanos) {
                log.warn("Gemini structured JSON skipped remaining fallback models starting at {} (deadline reached)", model);
                break;
            }
            String endpoint = resolveEndpointForModel(model);
            try {
                Map<String, Object> body;
                if (isGenerateContentEndpoint(endpoint)) {
                    List<Map<String, Object>> parts = new ArrayList<>();
                    parts.add(Map.of("text", prompt));
                    if (base64 != null && prepared != null) {
                        parts.add(Map.of("inline_data", Map.of("mime_type", prepared.mimeType(), "data", base64)));
                    }
                    body = Map.of(
                            "contents", List.of(Map.of("parts", parts)),
                            "generationConfig", Map.of(
                                    "response_mime_type", "application/json",
                                    "response_schema", schema,
                                    "max_output_tokens", safeTokens
                            )
                    );
                } else {
                    List<Map<String, Object>> inputParts = new ArrayList<>();
                    inputParts.add(Map.of("type", "text", "text", prompt));
                    if (base64 != null && prepared != null) {
                        inputParts.add(Map.of("type", "image", "data", base64, "mime_type", prepared.mimeType()));
                    }
                    String thinkingLevel = hasImage
                            ? resolveVisionThinkingLevel(model)
                            : ((model.contains("flash-lite") || model.startsWith("gemini-3.6-flash") || model.startsWith("gemini-3-flash"))
                                    ? "minimal" : "low");
                    body = new LinkedHashMap<>();
                    body.put("model", model);
                    body.put("input", inputParts);
                    body.put("generation_config", Map.of("thinking_level", thinkingLevel, "max_output_tokens", safeTokens));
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
                HttpResult result = postWithSingleIoRetry(model, endpoint, headers, objectMapper.writeValueAsString(body), i == 0);
                if (result.statusCode() >= 400) {
                    log.warn("Gemini structured JSON model={} returned HTTP {}", model, result.statusCode());
                    if (isFallbackEligibleStatus(result.statusCode())) continue;
                    return Optional.empty();
                }
                String raw = stripMarkdownCodeFence(extractModelText(result.body()));
                if (!raw.isEmpty()) {
                    return Optional.of(objectMapper.readTree(raw));
                }
            } catch (Exception e) {
                log.warn("Gemini structured JSON model={} failed: {}", model, e.getMessage());
            }
        }
        return Optional.empty();
    }

    /**
     * Kiểm tra bằng AI Vision xem một ảnh ứng viên có khớp chính xác với món ăn và cách chế biến hay không.
     * Tự động nén ảnh xuống ngưỡng nhẹ để tiết kiệm băng thông & token Vision.
     */
    public VisionImageAuditResult verifyDishImage(
            String dishName,
            String description,
            List<String> mainIngredients,
            String cookingMethod,
            byte[] imageBytes,
            String mimeType
    ) {
        if (!properties.isReady() || imageBytes == null || imageBytes.length < 256 || dishName == null || dishName.isBlank()) {
            return VisionImageAuditResult.unavailable("AI Vision chưa sẵn sàng hoặc ảnh không hợp lệ.");
        }
        PreparedImage visionReady = compressImageForSize(imageBytes, mimeType, 800, 320_000, 0.82f);
        String ingText = (mainIngredients == null || mainIngredients.isEmpty())
                ? "theo công thức truyền thống"
                : String.join(", ", mainIngredients);
        String methodHint = (cookingMethod == null || cookingMethod.isBlank())
                ? "chế biến hoàn chỉnh thành món ăn"
                : cookingMethod.trim();
        String descHint = (description == null || description.isBlank()) ? "" : ("\nMô tả món ăn: " + description.trim());

        String prompt = """
                Bạn là chuyên gia thẩm định hình ảnh ẩm thực Việt Nam và quốc tế cho ứng dụng SmartCook.
                Hãy quan sát thật kỹ bức ảnh đính kèm và đối chiếu với món ăn mục tiêu dưới đây:
                - Tên món mục tiêu: %s%s
                - Nguyên liệu đặc trưng: %s
                - Phương pháp chế biến: %s

                TIÊU CHÍ CHẤM NGHIÊM NGẶT (chỉ isRelevant=true khi thực sự khớp món):
                1. Ảnh PHẢI là món ăn đã chế biến hoàn chỉnh (trừ khi món là salad/gỏi tươi), KHÔNG phải ảnh nguyên liệu sống rời rạc.
                2. Phương pháp chế biến phải đúng: ví dụ "cá kho tộ" khác "cá chiên"; "trứng sốt cà chua" khác "trứng chiên" hay "mì quảng"; "phở bò" khác "bún bò" hay "bánh mì kẹp"; "gà chiên nước mắm" phải thấy gà chiên áo sốt nâu bóng chứ không phải thịt luộc/nướng khác loại.
                3. Phải thấy được các nguyên liệu đặc trưng cốt lõi của món ăn.
                4. Từ chối ảnh ghép nhiều món khác nhau, ảnh có chữ quảng cáo/logo/watermark lớn, ảnh menu bảng giá, hoặc ảnh quá mờ/không phải đồ ăn.
                Trả về JSON theo đúng schema: confidence (0.0 đến 1.0), isRelevant, detectedDish, detectedIngredients, mismatchReasons.
                """.formatted(dishName.trim(), descHint, ingText, methodHint);

        Map<String, Object> schema = Map.of(
                "type", "object",
                "properties", Map.of(
                        "isRelevant", Map.of("type", "boolean"),
                        "confidence", Map.of("type", "number"),
                        "detectedDish", Map.of("type", "string"),
                        "detectedIngredients", Map.of("type", "array", "items", Map.of("type", "string")),
                        "mismatchReasons", Map.of("type", "array", "items", Map.of("type", "string"))
                ),
                "required", List.of("isRelevant", "confidence", "detectedDish", "detectedIngredients", "mismatchReasons")
        );

        Optional<JsonNode> nodeOpt = generateStructuredVisionJson(
                prompt, visionReady.bytes(), visionReady.mimeType(), schema, 1024
        );
        if (nodeOpt.isEmpty()) {
            return VisionImageAuditResult.unavailable("Không nhận được phản hồi từ AI Vision.");
        }
        JsonNode root = nodeOpt.get();
        boolean relevant = root.path("isRelevant").asBoolean(false);
        double rawConf = root.path("confidence").asDouble(0.0);
        if (rawConf > 1.0 && rawConf <= 100.0) {
            rawConf = rawConf / 100.0;
        }
        double confidence = Math.max(0.0, Math.min(1.0, rawConf));
        String detectedDish = root.path("detectedDish").asText("").trim();
        List<String> detectedIngs = new ArrayList<>();
        if (root.path("detectedIngredients").isArray()) {
            for (JsonNode n : root.path("detectedIngredients")) {
                String t = n.asText("").trim();
                if (!t.isEmpty()) detectedIngs.add(t);
            }
        }
        List<String> mismatches = new ArrayList<>();
        if (root.path("mismatchReasons").isArray()) {
            for (JsonNode n : root.path("mismatchReasons")) {
                String t = n.asText("").trim();
                if (!t.isEmpty()) mismatches.add(t);
            }
        }
        return new VisionImageAuditResult(true, relevant, confidence, detectedDish, detectedIngs, mismatches);
    }

    /**
     * Sinh ảnh minh họa món ăn chuẩn food photography từ dữ liệu công thức thực tế (chỉ khi tìm kiếm không đạt).
     * Dùng Gemini generateContent (responseModalities: ["TEXT", "IMAGE"]) với AI_API_KEY hiện tại.
     */
    public Optional<GeneratedDishImage> generateDishIllustration(
            String dishName,
            String description,
            List<String> mainIngredients,
            String cookingMethod,
            String platingHint
    ) {
        if (!properties.isReady() || !properties.isImageGenerationEnabled() || dishName == null || dishName.isBlank()) {
            return Optional.empty();
        }
        String ingList = (mainIngredients == null || mainIngredients.isEmpty())
                ? "authentic traditional ingredients"
                : String.join(", ", mainIngredients);
        String method = (cookingMethod == null || cookingMethod.isBlank())
                ? "carefully cooked ready-to-serve dish"
                : cookingMethod.trim();
        String extraDesc = (description == null || description.isBlank()) ? "" : " Dish character: " + description.trim() + ".";
        String plating = (platingHint == null || platingHint.isBlank())
                ? "served on warm handmade ceramic tableware on a clean wooden kitchen table"
                : platingHint.trim();

        String prompt = ("Realistic natural-light editorial food photography of a single finished dish: \"%s\".%s "
                + "Visible key ingredients: %s. Cooking style and texture: %s. Presentation: %s. "
                + "Authentic Vietnamese home-style or restaurant plating, appetizing natural colors and sauce sheen, shallow depth of field, "
                + "4:3 landscape composition. Strictly NO text, NO labels, NO watermarks, NO logos, NO split-screen or collage of multiple dishes.")
                .formatted(dishName.trim(), extraDesc, ingList, method, plating);

        List<String> imgModels = new ArrayList<>();
        if (properties.getImageModel() != null && !properties.getImageModel().isBlank()) {
            imgModels.add(properties.getImageModel().trim());
        }
        if (!imgModels.contains("gemini-2.5-flash-image")) {
            imgModels.add("gemini-2.5-flash-image");
        }

        Map<String, Object> body = Map.of(
                "contents", List.of(Map.of("parts", List.of(Map.of("text", prompt)))),
                "generationConfig", Map.of("responseModalities", List.of("TEXT", "IMAGE"))
        );

        String payloadJson;
        try {
            payloadJson = objectMapper.writeValueAsString(body);
        } catch (Exception e) {
            return Optional.empty();
        }

        Map<String, String> headers = new LinkedHashMap<>();
        headers.put("Content-Type", "application/json; charset=UTF-8");
        headers.put("x-goog-api-key", properties.getApiKey().trim());

        for (String model : imgModels) {
            if (model.startsWith("imagen-")) {
                Optional<GeneratedDishImage> imagenOpt = tryImagenPredict(model, prompt, headers);
                if (imagenOpt.isPresent()) return imagenOpt;
                continue;
            }
            String endpoint = "https://generativelanguage.googleapis.com/v1beta/models/" + model + ":generateContent";
            try {
                HttpResult result = postWithSingleIoRetry(model, endpoint, headers, payloadJson, false);
                if (result.statusCode() >= 400 || result.body() == null || result.body().isBlank()) {
                    log.info("Gemini image gen model={} returned HTTP {}", model, result.statusCode());
                    if (result.statusCode() == 429) {
                        return Optional.empty();
                    }
                    continue;
                }
                JsonNode root = objectMapper.readTree(result.body());
                JsonNode parts = root.path("candidates").path(0).path("content").path("parts");
                if (!parts.isArray()) continue;
                for (JsonNode part : parts) {
                    JsonNode inline = part.has("inlineData") ? part.path("inlineData") : part.path("inline_data");
                    String base64 = inline.path("data").asText("");
                    String mime = inline.path("mimeType").asText(inline.path("mime_type").asText("image/png"));
                    if (!base64.isBlank()) {
                        byte[] bytes = Base64.getDecoder().decode(base64);
                        if (bytes.length >= 2048) {
                            String verifiedMime = detectMimeType(bytes, mime);
                            return Optional.of(new GeneratedDishImage(bytes, verifiedMime, model, prompt));
                        }
                    }
                }
            } catch (Exception e) {
                log.warn("Gemini image gen model={} failed: {}", model, e.getMessage());
            }
        }
        return Optional.empty();
    }

    private Optional<GeneratedDishImage> tryImagenPredict(String model, String prompt, Map<String, String> headers) {
        String endpoint = "https://generativelanguage.googleapis.com/v1beta/models/" + model + ":predict";
        try {
            Map<String, Object> body = Map.of(
                    "instances", List.of(Map.of("prompt", prompt)),
                    "parameters", Map.of("sampleCount", 1, "aspectRatio", "4:3")
            );
            HttpResult result = postWithSingleIoRetry(model, endpoint, headers, objectMapper.writeValueAsString(body), false);
            if (result.statusCode() >= 400 || result.body() == null) return Optional.empty();
            JsonNode preds = objectMapper.readTree(result.body()).path("predictions");
            if (preds.isArray() && !preds.isEmpty()) {
                String b64 = preds.get(0).path("bytesBase64Encoded").asText("");
                String mime = preds.get(0).path("mimeType").asText("image/png");
                if (!b64.isBlank()) {
                    byte[] bytes = Base64.getDecoder().decode(b64);
                    if (bytes.length >= 2048) {
                        return Optional.of(new GeneratedDishImage(bytes, detectMimeType(bytes, mime), model, prompt));
                    }
                }
            }
        } catch (Exception e) {
            log.warn("Imagen predict model={} failed: {}", model, e.getMessage());
        }
        return Optional.empty();
    }

    private PreparedImage compressImageForSize(
            byte[] rawBytes,
            String declaredMimeType,
            int maxDim,
            int targetThresholdBytes,
            float jpegQuality
    ) {
        return encodeUprightScaledJpeg(rawBytes, declaredMimeType, maxDim, targetThresholdBytes, jpegQuality);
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
