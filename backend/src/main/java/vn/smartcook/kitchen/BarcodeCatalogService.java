package vn.smartcook.kitchen;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.common.AiProperties;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.common.MediaUrlNormalizer;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.recipe.RecipeImageService;

/**
 * Tra cứu thực phẩm đóng gói theo mã vạch (EAN-13/EAN-8/UPC-A) theo pipeline 4 tầng:
 * 1) Tìm tức thì trong bảng danh_muc_ma_vach_thuc_pham (0 token AI).
 * 2) Nếu chưa có, tra OpenFoodFacts / OpenProductsFacts / UPCitemdb.
 * 3) Nếu vẫn chưa có (phổ biến với hàng nội địa VN 893...), tra Google Web Search (Serper) + Gemini chuẩn hóa & lưu DB.
 * 4) Tự động tìm, kiểm lọc & cache ảnh sản phẩm đóng gói chính xác từ web/SIÊU THỊ về ổ đĩa nội bộ.
 * Đồng thời hỗ trợ đọc mã vạch hoặc quét mặt trước bao bì / tem cân bằng Gemini Vision (Cách 3).
 */
@Service
public class BarcodeCatalogService {
    private static final Logger log = LoggerFactory.getLogger(BarcodeCatalogService.class);
    private static final Pattern QUANTITY_PATTERN = Pattern.compile(
            "(\\d+(?:[.,]\\d+)?)\\s*(kg|g|gr|gram|l|lit|lít|ml)\\b",
            Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE
    );
    private static final Set<String> ALLOWED_CATEGORIES = Set.of(
            "Thực phẩm", "Sữa & Đồ uống", "Thịt & Hải sản", "Rau củ", "Gia vị"
    );
    private static final HttpClient SHARED_HTTP_CLIENT = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(4))
            .followRedirects(HttpClient.Redirect.NORMAL)
            .build();

    @FunctionalInterface
    public interface OpenFoodFactsTransport {
        Optional<String> fetchProductJson(String barcode);
    }

    @FunctionalInterface
    public interface UpcLookupTransport {
        Optional<String> fetchSecondaryProductJson(String barcode);
    }

    private final ThucPhamMaVachRepository repo;
    private final ObjectMapper objectMapper;
    private final GeminiVisionService geminiVisionService;
    private final AiProperties aiProperties;
    private final OpenFoodFactsTransport transport;
    private final UpcLookupTransport upcTransport;
    private RecipeImageService recipeImageService;

    @Autowired(required = false)
    public void setRecipeImageService(RecipeImageService recipeImageService) {
        this.recipeImageService = recipeImageService;
    }

    @Autowired
    public BarcodeCatalogService(
            ThucPhamMaVachRepository repo,
            ObjectMapper objectMapper,
            @Autowired(required = false) GeminiVisionService geminiVisionService,
            @Autowired(required = false) AiProperties aiProperties
    ) {
        this(repo, objectMapper, geminiVisionService, aiProperties, defaultTransport(), defaultUpcTransport());
    }

    public BarcodeCatalogService(
            ThucPhamMaVachRepository repo,
            ObjectMapper objectMapper,
            GeminiVisionService geminiVisionService,
            AiProperties aiProperties,
            OpenFoodFactsTransport transport
    ) {
        this(repo, objectMapper, geminiVisionService, aiProperties, transport, code -> Optional.empty());
    }

    public BarcodeCatalogService(
            ThucPhamMaVachRepository repo,
            ObjectMapper objectMapper,
            GeminiVisionService geminiVisionService,
            AiProperties aiProperties,
            OpenFoodFactsTransport transport,
            UpcLookupTransport upcTransport
    ) {
        this.repo = repo;
        this.objectMapper = objectMapper;
        this.geminiVisionService = geminiVisionService;
        this.aiProperties = aiProperties;
        this.transport = transport != null ? transport : defaultTransport();
        this.upcTransport = upcTransport != null ? upcTransport : (code -> Optional.empty());
    }

    private static OpenFoodFactsTransport defaultTransport() {
        return barcode -> {
            try {
                String url = "https://world.openfoodfacts.org/api/v2/product/" + barcode
                        + ".json?fields=product_name,product_name_vi,brands,quantity,categories_tags,nutriments,image_front_url,image_url,image_front_small_url,selected_images";
                HttpRequest req = HttpRequest.newBuilder()
                        .uri(URI.create(url))
                        .timeout(Duration.ofSeconds(4))
                        .header("User-Agent", "SmartCook/1.0 (KitchenApp)")
                        .header("Accept", "application/json")
                        .GET()
                        .build();
                HttpResponse<String> resp = SHARED_HTTP_CLIENT.send(
                        req, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
                if (resp.statusCode() >= 200 && resp.statusCode() < 300 && resp.body() != null) {
                    return Optional.of(resp.body());
                }
            } catch (Exception e) {
                log.debug("OpenFoodFacts lookup skipped for {}: {}", barcode, e.getMessage());
            }
            return Optional.empty();
        };
    }

    private static UpcLookupTransport defaultUpcTransport() {
        return barcode -> {
            try {
                String opfUrl = "https://world.openproductsfacts.org/api/v2/product/" + barcode
                        + ".json?fields=product_name,product_name_vi,brands,quantity,categories_tags,nutriments,image_front_url,image_url,image_front_small_url,selected_images";
                HttpRequest opfReq = HttpRequest.newBuilder()
                        .uri(URI.create(opfUrl))
                        .timeout(Duration.ofSeconds(3))
                        .header("User-Agent", "SmartCook/1.0 (KitchenApp)")
                        .header("Accept", "application/json")
                        .GET()
                        .build();
                HttpResponse<String> opfResp = SHARED_HTTP_CLIENT.send(
                        opfReq, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
                if (opfResp.statusCode() >= 200 && opfResp.statusCode() < 300
                        && opfResp.body() != null && opfResp.body().contains("\"status\":1")) {
                    return Optional.of(opfResp.body());
                }
            } catch (Exception e) {
                log.debug("OpenProductsFacts lookup skipped for {}: {}", barcode, e.getMessage());
            }

            try {
                String upcUrl = "https://api.upcitemdb.com/prod/trial/lookup?upc=" + barcode;
                HttpRequest upcReq = HttpRequest.newBuilder()
                        .uri(URI.create(upcUrl))
                        .timeout(Duration.ofSeconds(3))
                        .header("User-Agent", "SmartCook/1.0 (KitchenApp)")
                        .header("Accept", "application/json")
                        .GET()
                        .build();
                HttpResponse<String> upcResp = SHARED_HTTP_CLIENT.send(
                        upcReq, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
                if (upcResp.statusCode() >= 200 && upcResp.statusCode() < 300 && upcResp.body() != null
                        && !upcResp.body().contains("\"total\":0") && !upcResp.body().contains("\"total\": 0")) {
                    return Optional.of(upcResp.body());
                }
            } catch (Exception e) {
                log.debug("UPCitemdb lookup skipped for {}: {}", barcode, e.getMessage());
            }
            return Optional.empty();
        };
    }

    public static String normalizeDigits(String raw) {
        if (raw == null) return "";
        return raw.replaceAll("[^0-9]", "");
    }

    public static boolean isInStoreWeightBarcode(String digits) {
        return digits != null && digits.length() == 13 && digits.charAt(0) == '2';
    }

    public static boolean isValidGs1Checksum(String digits) {
        if (digits == null || (digits.length() != 8 && digits.length() != 12 && digits.length() != 13 && digits.length() != 14)) {
            return false;
        }
        int sum = 0;
        int len = digits.length();
        for (int i = 0; i < len - 1; i++) {
            int d = digits.charAt(len - 2 - i) - '0';
            sum += (i % 2 == 0) ? d * 3 : d;
        }
        int check = (10 - (sum % 10)) % 10;
        return check == (digits.charAt(len - 1) - '0');
    }

    public Map<String, Object> lookupByCode(String rawCode) {
        String code = normalizeDigits(rawCode);
        if (code.length() < 6 || code.length() > 18) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã vạch hợp lệ phải gồm 6–18 chữ số.");
        }
        boolean checksumValid = isValidGs1Checksum(code);

        // Tầng 1: Danh mục SmartCook cục bộ (DB + cache ảnh)
        Optional<ThucPhamMaVach> localOpt = repo.findById(code);
        if (localOpt.isPresent()) {
            ThucPhamMaVach local = localOpt.get();
            enrichAndCacheProductImage(local, true);
            return foundResponse(local, true, checksumValid, "Đã tìm thấy sản phẩm trong danh mục SmartCook.");
        }

        // Mã tem cân nội bộ siêu thị (GS1 prefix 20-29) không có trên kho công khai -> hướng dẫn chụp nhãn bao bì ngay
        if (isInStoreWeightBarcode(code)) {
            Map<String, Object> storeRes = new LinkedHashMap<>();
            storeRes.put("found", false);
            storeRes.put("barcode", code);
            storeRes.put("checksumValid", checksumValid);
            storeRes.put("inStoreWeightBarcode", true);
            storeRes.put("message", "Mã " + code
                    + " là tem cân nội bộ siêu thị (đầu số 20–29). Hãy bấm 'Chụp mặt trước bao bì' để AI đọc tên, khối lượng & lưu ảnh ngay!");
            return storeRes;
        }

        // Tầng 2a: OpenFoodFacts API
        Optional<String> offJson = transport.fetchProductJson(code);
        if (offJson.isPresent()) {
            Optional<ThucPhamMaVach> parsed = parseOpenFoodFactsProduct(code, offJson.get());
            if (parsed.isPresent()) {
                ThucPhamMaVach entity = parsed.get();
                enrichAndCacheProductImage(entity, false);
                ThucPhamMaVach saved = repo.save(entity);
                return foundResponse(saved, false, checksumValid, "Đã tra cứu sản phẩm từ OpenFoodFacts & lưu cache.");
            }
        }

        // Tầng 2b: OpenProductsFacts / UPCitemdb
        Optional<String> secondaryJson = upcTransport.fetchSecondaryProductJson(code);
        if (secondaryJson.isPresent()) {
            Optional<ThucPhamMaVach> parsed = parseSecondaryProduct(code, secondaryJson.get());
            if (parsed.isPresent()) {
                ThucPhamMaVach entity = parsed.get();
                enrichAndCacheProductImage(entity, false);
                ThucPhamMaVach saved = repo.save(entity);
                return foundResponse(saved, false, checksumValid, "Đã tra cứu sản phẩm từ cơ sở dữ liệu UPC & lưu cache.");
            }
        }

        // Tầng 3 & 4: Google Web Search (Serper) + Gemini AI chuẩn hóa & cache ảnh sản phẩm đóng gói
        Optional<ThucPhamMaVach> webResolved = lookupViaWebSearchAndAi(code);
        if (webResolved.isPresent()) {
            ThucPhamMaVach entity = webResolved.get();
            enrichAndCacheProductImage(entity, false);
            ThucPhamMaVach saved = repo.save(entity);
            return foundResponse(saved, false, checksumValid, "Đã nhận diện sản phẩm từ dữ liệu web & lưu vào SmartCook!");
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("found", false);
        res.put("barcode", code);
        res.put("checksumValid", checksumValid);
        if (recipeImageService != null) {
            recipeImageService.resolveOrFetchBarcodeProductPhoto(code, "", "", null)
                    .ifPresent(url -> res.put("previewImageUrl", url));
        }
        res.put("message", "Chưa tìm thấy mã " + code
                + " trên kho dữ liệu. Bạn có thể chụp mặt trước bao bì để AI tự điền tên & ảnh, hoặc nhập nhanh 1 lần.");
        return res;
    }

    private void enrichAndCacheProductImage(ThucPhamMaVach entity, boolean persistIfUpdated) {
        if (recipeImageService == null || entity == null) return;
        String current = entity.getImageUrl();
        boolean brokenLocalFridge = current != null
                && current.startsWith("/api/fridge/images/")
                && !recipeImageService.isLocalUploadAccessible(current);
        boolean needsCache = current == null
                || current.isBlank()
                || current.startsWith("http://")
                || current.startsWith("https://")
                || brokenLocalFridge;
        if (!needsCache) return;
        Optional<String> resolved = recipeImageService.resolveOrFetchBarcodeProductPhoto(
                entity.getBarcode(),
                entity.getProductName(),
                entity.getBrand(),
                brokenLocalFridge ? null : current
        );
        if (resolved.isPresent() && !resolved.get().equals(current)) {
            entity.setImageUrl(resolved.get());
            entity.setUpdatedAt(LocalDateTime.now());
            if (persistIfUpdated) {
                repo.save(entity);
            }
        }
    }

    private Optional<ThucPhamMaVach> lookupViaWebSearchAndAi(String code) {
        if (recipeImageService == null
                || !recipeImageService.isSerperConfigured()
                || geminiVisionService == null
                || aiProperties == null
                || !aiProperties.isReady()) {
            return Optional.empty();
        }
        List<RecipeImageService.WebSearchHit> hits = recipeImageService.searchWebForBarcode(code);
        if (hits == null || hits.isEmpty()) {
            return Optional.empty();
        }

        StringBuilder context = new StringBuilder();
        int limit = Math.min(6, hits.size());
        for (int i = 0; i < limit; i++) {
            RecipeImageService.WebSearchHit h = hits.get(i);
            context.append(i + 1)
                    .append(". Tiêu đề: ").append(clipSafe(h.title(), 140))
                    .append("\n   URL: ").append(clipSafe(h.link(), 160))
                    .append("\n   Mô tả: ").append(clipSafe(h.snippet(), 260))
                    .append("\n");
        }

        Map<String, Object> schema = buildWebExtractionSchema();
        String prompt = """
                Bạn là hệ thống chuẩn hóa dữ liệu sản phẩm siêu thị Việt Nam cho ứng dụng SmartCook.
                Hãy phân tích kết quả tìm kiếm Google bên dưới cho mã vạch "%s":

                %s

                NGUYÊN TẮC NGHIÊM NGẶT:
                1. Chỉ đặt identified=true khi các kết quả tìm kiếm nêu RÕ tên sản phẩm thực tế tương ứng mã vạch "%s". Nếu kết quả chỉ là trang tra mã số chung chung hoặc không rõ tên sản phẩm, BẮT BUỘC đặt identified=false và productName="".
                2. `productName`: tên tiếng Việt rõ ràng đầy đủ (tên + hương vị/loại + khối lượng/dung tích nếu biết, VD: "Mì Hảo Hảo Tôm Chua Cay 75g", "Sữa tươi Vinamilk ít đường 1L").
                3. `category`: CHỈ chọn đúng 1 trong 5 giá trị: "Thực phẩm", "Sữa & Đồ uống", "Thịt & Hải sản", "Rau củ", "Gia vị".
                4. `unit`: đơn vị đóng gói tự nhiên ("hộp", "chai", "gói", "lon", "lốc", "túi", "hũ").
                5. `weightGrams`: quy đổi khối lượng/dung tích tịnh ra gam/ml (VD: 1L -> 1000, 330ml -> 330). Nếu không rõ ghi 0.
                6. `shelfLifeDays`: số ngày bảo quản hợp lý (1..730).
                7. `caloriesPer100g`, `proteinPer100g`, `carbPer100g`, `fatPer100g`: lấy từ snippet nếu có, hoặc ước lượng dinh dưỡng hợp lý cho đúng loại thực phẩm đó (kcal/100g). Ghi 0 nếu là gia vị không calo/nước suối/không phù hợp.
                8. `matchedSource`: tên website/nguồn ngắn gọn (VD: "WinMart", "Bách Hóa Xanh", "iCheck", "OpenFoodFacts").
                """.formatted(code, context, code);

        Optional<JsonNode> opt = geminiVisionService.generateStructuredJson(prompt, schema, 1200);
        if (opt.isEmpty()) {
            return Optional.empty();
        }
        JsonNode root = opt.get();
        if (!root.path("identified").asBoolean(false)) {
            return Optional.empty();
        }
        String productName = root.path("productName").asText("").trim();
        if (isGenericProductPlaceholder(productName, code)) {
            return Optional.empty();
        }

        String brand = root.path("brand").asText("").trim();
        String category = normalizeCategory(root.path("category").asText(""), productName);
        String unit = normalizeUnit(root.path("unit").asText(""), category);
        double grams = root.path("weightGrams").isNumber() ? root.path("weightGrams").asDouble() : 0;
        BigDecimal weightBd = (Double.isFinite(grams) && grams > 0 && grams <= 50_000)
                ? BigDecimal.valueOf(grams).setScale(2, RoundingMode.HALF_UP)
                : extractWeightGrams(productName);
        int shelfDays = root.path("shelfLifeDays").isInt()
                ? Math.max(1, Math.min(730, root.path("shelfLifeDays").asInt()))
                : inferShelfLifeDays(category);
        String matchedSource = root.path("matchedSource").asText("").trim();

        ThucPhamMaVach entity = new ThucPhamMaVach();
        entity.setBarcode(code);
        entity.setProductName(clip(productName, 180));
        if (!brand.isEmpty() && !brand.equalsIgnoreCase("unknown")) {
            entity.setBrand(clip(brand, 120));
        }
        entity.setCategory(category);
        entity.setUnit(unit);
        entity.setDefaultQuantity(BigDecimal.ONE);
        entity.setWeightGrams(weightBd);
        entity.setShelfLifeDays(shelfDays);
        entity.setCaloriesPer100g(boundedMetric(root.path("caloriesPer100g"), 950));
        entity.setProteinPer100g(boundedMetric(root.path("proteinPer100g"), 100));
        entity.setCarbPer100g(boundedMetric(root.path("carbPer100g"), 100));
        entity.setFatPer100g(boundedMetric(root.path("fatPer100g"), 100));
        String sourceLabel = matchedSource.isEmpty()
                ? "Google + SmartCook AI"
                : "Google (" + matchedSource + ") + AI";
        entity.setDataSource(clip(sourceLabel, 80));
        entity.setUpdatedAt(LocalDateTime.now());
        log.info("Resolved barcode {} via Web Search + Gemini -> '{}' ({})", code, entity.getProductName(), entity.getBrand());
        return Optional.of(entity);
    }

    private static Map<String, Object> buildWebExtractionSchema() {
        Map<String, Object> props = new LinkedHashMap<>();
        props.put("identified", Map.of("type", "boolean"));
        props.put("productName", Map.of("type", "string"));
        props.put("brand", Map.of("type", "string"));
        props.put("category", Map.of("type", "string"));
        props.put("unit", Map.of("type", "string"));
        props.put("weightGrams", Map.of("type", "number"));
        props.put("shelfLifeDays", Map.of("type", "integer"));
        props.put("caloriesPer100g", Map.of("type", "number"));
        props.put("proteinPer100g", Map.of("type", "number"));
        props.put("carbPer100g", Map.of("type", "number"));
        props.put("fatPer100g", Map.of("type", "number"));
        props.put("matchedSource", Map.of("type", "string"));
        return Map.of(
                "type", "object",
                "properties", props,
                "required", List.of("identified", "productName")
        );
    }

    public Map<String, Object> scanFromImage(byte[] imageBytes, String mimeType) {
        return scanFromImage(imageBytes, mimeType, null);
    }

    public Map<String, Object> scanFromImage(byte[] imageBytes, String mimeType, String hintBarcode) {
        if (imageBytes == null || imageBytes.length == 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu dữ liệu hình ảnh mã vạch.");
        }
        if (geminiVisionService == null || aiProperties == null || !aiProperties.isReady()) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Quét ảnh mã vạch tự động cần AI_ENABLED=true & AI_API_KEY, hoặc bạn hãy nhập dãy số mã vạch bên dưới."
            );
        }

        String normalizedHint = normalizeDigits(hintBarcode);
        Map<String, Object> props = new LinkedHashMap<>();
        props.put("barcode", Map.of("type", "string"));
        props.put("productName", Map.of("type", "string"));
        props.put("brand", Map.of("type", "string"));
        props.put("weightGrams", Map.of("type", "number"));
        props.put("unit", Map.of("type", "string"));
        props.put("category", Map.of("type", "string"));
        props.put("shelfLifeDays", Map.of("type", "integer"));
        props.put("caloriesPer100g", Map.of("type", "number"));
        props.put("proteinPer100g", Map.of("type", "number"));
        props.put("carbPer100g", Map.of("type", "number"));
        props.put("fatPer100g", Map.of("type", "number"));
        Map<String, Object> schema = Map.of(
                "type", "object",
                "properties", props,
                "required", List.of("barcode", "productName")
        );
        String hintSection = !normalizedHint.isEmpty()
                ? "\nGợi ý: người dùng đã quét mã vạch \"" + normalizedHint + "\" và đang chụp mặt trước bao bì / tem cân sản phẩm để bạn đọc thông tin."
                : "";
        String prompt = """
                Hãy đọc thông tin trên ảnh bao bì, tem nhãn hoặc tem cân siêu thị thực phẩm:%s
                - `barcode`: dãy số EAN-13/EAN-8/UPC bên dưới vạch đen nếu nhìn rõ trong ảnh (nếu ảnh chỉ chụp mặt trước bao bì/không thấy mã vạch rõ hãy để "").
                - `productName`: tên sản phẩm bằng tiếng Việt đầy đủ & chính xác (gồm loại/hương vị/dung tích hoặc trọng lượng in trên bao bì).
                - `brand`: thương hiệu/nhà sản xuất (nếu thấy).
                - `weightGrams`: khối lượng/dung tích tịnh quy đổi ra gam (VD: 180ml -> 180, 1L -> 1000, 0.45kg -> 450). Nếu không rõ ghi 0.
                - `unit`: đơn vị (hộp/chai/gói/lon/lốc/túi/hũ/kg).
                - `category`: CHỈ chọn đúng 1 trong: "Thực phẩm", "Sữa & Đồ uống", "Thịt & Hải sản", "Rau củ", "Gia vị".
                - `shelfLifeDays`: số ngày bảo quản hợp lý (1..730).
                - `caloriesPer100g`, `proteinPer100g`, `carbPer100g`, `fatPer100g`: đọc bảng Nutrition Facts trên nhãn nếu có, hoặc ước lượng dinh dưỡng chuẩn cho 100g/100ml sản phẩm này.
                Chỉ trả về JSON đúng schema.
                """.formatted(hintSection);

        Optional<JsonNode> opt = geminiVisionService.generateStructuredVisionJson(prompt, imageBytes, mimeType, schema, 1024);
        if (opt.isEmpty()) {
            return Map.of(
                    "found", false,
                    "barcode", normalizedHint,
                    "message", "Chưa đọc được rõ thông tin trên ảnh. Hãy chụp gần hơn phần tên bao bì / dãy số mã vạch hoặc nhập tay."
            );
        }

        JsonNode root = opt.get();
        String detectedCode = normalizeDigits(root.path("barcode").asText(""));
        String productName = root.path("productName").asText("").trim();
        String brand = root.path("brand").asText("").trim();
        double grams = root.path("weightGrams").isNumber() ? Math.max(0, root.path("weightGrams").asDouble()) : 0;
        String category = normalizeCategory(root.path("category").asText(""), productName);
        String unit = normalizeUnit(root.path("unit").asText(""), category);
        int shelfDays = root.path("shelfLifeDays").isInt() ? Math.max(1, Math.min(730, root.path("shelfLifeDays").asInt())) : inferShelfLifeDays(category);
        BigDecimal kcal = boundedMetric(root.path("caloriesPer100g"), 950);
        BigDecimal protein = boundedMetric(root.path("proteinPer100g"), 100);
        BigDecimal carb = boundedMetric(root.path("carbPer100g"), 100);
        BigDecimal fat = boundedMetric(root.path("fatPer100g"), 100);

        // Nếu AI đọc được mã vạch mới khác hint -> ưu tiên tra đầy đủ 4 tầng ngay
        if (detectedCode.length() >= 6 && detectedCode.length() <= 18 && !detectedCode.equals(normalizedHint)) {
            Map<String, Object> looked = lookupByCode(detectedCode);
            if (Boolean.TRUE.equals(looked.get("found"))) {
                looked.put("detectedByVision", true);
                return looked;
            }
            attachVisionSuggestion(
                    looked, detectedCode, productName, brand, category, unit, grams, shelfDays, kcal, protein, carb, fat);
            if (!productName.isEmpty()) {
                looked.put("message", "Đã đọc được mã " + detectedCode + " (" + productName + "). Kiểm tra & bấm Lưu để SmartCook ghi nhớ!");
            }
            return looked;
        }

        String effectiveCode = !detectedCode.isEmpty() ? detectedCode : normalizedHint;
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("found", false);
        out.put("barcode", effectiveCode);
        if (!effectiveCode.isEmpty()) {
            out.put("checksumValid", isValidGs1Checksum(effectiveCode));
        }
        if (!isGenericProductPlaceholder(productName, effectiveCode)) {
            attachVisionSuggestion(
                    out, effectiveCode, productName, brand, category, unit, grams, shelfDays, kcal, protein, carb, fat);
            out.put("message", !effectiveCode.isEmpty()
                    ? "AI đã đọc bao bì \"" + productName + "\" cho mã " + effectiveCode + ". Kiểm tra & bấm Lưu để dùng cả ảnh vừa chụp!"
                    : "AI nhận diện sản phẩm \"" + productName + "\". Bạn có thể lưu trực tiếp hoặc nhập số mã vạch.");
        } else {
            out.put("message", "Chưa phát hiện rõ tên hoặc mã vạch trong ảnh. Hãy đưa sản phẩm vào chính giữa khung hình.");
        }
        return out;
    }

    private void attachVisionSuggestion(
            Map<String, Object> container,
            String code,
            String productName,
            String brand,
            String category,
            String unit,
            double grams,
            int shelfDays,
            BigDecimal kcal,
            BigDecimal protein,
            BigDecimal carb,
            BigDecimal fat
    ) {
        if (isGenericProductPlaceholder(productName, code)) return;
        Map<String, Object> suggestion = new LinkedHashMap<>();
        suggestion.put("barcode", code);
        suggestion.put("productName", productName);
        suggestion.put("name", productName);
        suggestion.put("brand", brand);
        suggestion.put("category", category);
        suggestion.put("unit", unit);
        suggestion.put("defaultQuantity", 1);
        if (grams > 0 && grams <= 50_000) suggestion.put("weightGrams", grams);
        suggestion.put("shelfLifeDays", shelfDays);
        if (kcal != null) suggestion.put("caloriesPer100g", kcal.doubleValue());
        if (protein != null) suggestion.put("proteinPer100g", protein.doubleValue());
        if (carb != null) suggestion.put("carbPer100g", carb.doubleValue());
        if (fat != null) suggestion.put("fatPer100g", fat.doubleValue());
        if (recipeImageService != null && !code.isEmpty()) {
            recipeImageService.resolveOrFetchBarcodeProductPhoto(code, productName, brand, null)
                    .ifPresent(url -> {
                        suggestion.put("imageUrl", url);
                        container.put("previewImageUrl", url);
                    });
        }
        container.put("visionSuggestion", suggestion);
    }

    @Transactional
    public Map<String, Object> saveCustomProduct(UUID accountId, Map<String, Object> body) {
        if (body == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu thông tin sản phẩm mã vạch.");
        }
        String code = normalizeDigits(body.get("barcode") != null ? body.get("barcode").toString() : "");
        if (code.length() < 6 || code.length() > 18) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã vạch phải gồm 6–18 chữ số.");
        }
        String rawName = body.get("productName") != null
                ? body.get("productName").toString().trim()
                : (body.get("name") != null ? body.get("name").toString().trim() : "");
        String name = rawName;
        if (name.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập tên sản phẩm.");
        }

        ThucPhamMaVach entity = repo.findById(code).orElseGet(ThucPhamMaVach::new);
        entity.setBarcode(code);
        entity.setProductName(clip(name, 180));
        entity.setBrand(clipNullable(body.get("brand"), 120));
        String cat = body.get("category") != null && !body.get("category").toString().isBlank()
                ? body.get("category").toString().trim()
                : FridgeController.inferCategory(name);
        entity.setCategory(clip(cat, 60));
        String unit = body.get("unit") != null && !body.get("unit").toString().isBlank()
                ? body.get("unit").toString().trim()
                : "hộp";
        entity.setUnit(clip(unit, 40));
        entity.setDefaultQuantity(bdOrDefault(body.get("defaultQuantity"), BigDecimal.ONE));
        entity.setWeightGrams(bdNullable(body.get("weightGrams")));
        int shelfDays = body.get("shelfLifeDays") instanceof Number n
                ? Math.max(1, Math.min(730, n.intValue())) : 30;
        entity.setShelfLifeDays(shelfDays);
        entity.setCaloriesPer100g(bdNullable(body.get("caloriesPer100g")));
        entity.setProteinPer100g(bdNullable(body.get("proteinPer100g")));
        entity.setCarbPer100g(bdNullable(body.get("carbPer100g")));
        entity.setFatPer100g(bdNullable(body.get("fatPer100g")));
        entity.setFiberPer100g(bdNullable(body.get("fiberPer100g")));
        entity.setSugarPer100g(bdNullable(body.get("sugarPer100g")));
        entity.setSodiumMgPer100g(bdNullable(body.get("sodiumMgPer100g")));
        String rawImg = clipNullable(body.get("imageUrl"), 500);
        entity.setImageUrl(MediaUrlNormalizer.toPortablePath(rawImg));
        enrichAndCacheProductImage(entity, false);
        entity.setDataSource("SmartCook Cộng đồng");
        entity.setCreatedBy(accountId);
        entity.setUpdatedAt(LocalDateTime.now());

        ThucPhamMaVach saved = repo.save(entity);
        return foundResponse(saved, false, isValidGs1Checksum(code), "Đã lưu sản phẩm mã vạch " + code + " vào hệ thống.");
    }

    private Optional<ThucPhamMaVach> parseOpenFoodFactsProduct(String barcode, String json) {
        try {
            JsonNode root = objectMapper.readTree(json);
            return parseOpenFactsRoot(barcode, root, "OpenFoodFacts");
        } catch (Exception e) {
            log.debug("Failed parsing OpenFoodFacts response for {}: {}", barcode, e.getMessage());
            return Optional.empty();
        }
    }

    private Optional<ThucPhamMaVach> parseSecondaryProduct(String barcode, String json) {
        try {
            JsonNode root = objectMapper.readTree(json);
            if (root.has("status") && root.path("status").asInt(0) == 1 && root.path("product").isObject()) {
                return parseOpenFactsRoot(barcode, root, "OpenProductsFacts");
            }
            if ("OK".equalsIgnoreCase(root.path("code").asText(""))
                    && root.path("items").isArray() && !root.path("items").isEmpty()) {
                return parseUpcItemDbItem(barcode, root.path("items").get(0));
            }
        } catch (Exception e) {
            log.debug("Failed parsing secondary barcode response for {}: {}", barcode, e.getMessage());
        }
        return Optional.empty();
    }

    private Optional<ThucPhamMaVach> parseUpcItemDbItem(String barcode, JsonNode item) {
        String title = item.path("title").asText("").trim();
        if (isGenericProductPlaceholder(title, barcode)) {
            return Optional.empty();
        }
        String brand = item.path("brand").asText("").trim();
        String size = item.path("size").asText("").trim();
        String weight = item.path("weight").asText("").trim();
        String rawCat = item.path("category").asText("").trim();

        ThucPhamMaVach entity = new ThucPhamMaVach();
        entity.setBarcode(barcode);
        entity.setProductName(clip(title, 180));
        if (!brand.isEmpty()) entity.setBrand(clip(brand, 120));
        entity.setCategory(normalizeCategory("", title + " " + rawCat));
        entity.setUnit(inferPackageUnit(size + " " + title, entity.getCategory()));
        entity.setDefaultQuantity(BigDecimal.ONE);
        BigDecimal grams = extractWeightGrams(size + " " + weight + " " + title);
        entity.setWeightGrams(grams);
        entity.setShelfLifeDays(inferShelfLifeDays(entity.getCategory()));
        if (item.path("images").isArray() && !item.path("images").isEmpty()) {
            String firstImg = item.path("images").get(0).asText("").trim();
            if (firstImg.startsWith("http://") || firstImg.startsWith("https://")) {
                entity.setImageUrl(clip(firstImg, 500));
            }
        }
        entity.setDataSource("UPCitemdb");
        entity.setUpdatedAt(LocalDateTime.now());
        return Optional.of(entity);
    }

    private Optional<ThucPhamMaVach> parseOpenFactsRoot(String barcode, JsonNode root, String sourceName) {
        try {
            if (root.path("status").asInt(0) != 1) return Optional.empty();
            JsonNode p = root.path("product");
            String name = p.path("product_name_vi").asText("").trim();
            if (name.isEmpty()) name = p.path("product_name").asText("").trim();
            if (name.isEmpty()) return Optional.empty();

            String brand = p.path("brands").asText("").trim();
            String qtyStr = p.path("quantity").asText("").trim();

            ThucPhamMaVach entity = new ThucPhamMaVach();
            entity.setBarcode(barcode);
            entity.setProductName(clip(name, 180));
            if (!brand.isEmpty()) entity.setBrand(clip(brand, 120));
            entity.setCategory(FridgeController.inferCategory(name + " " + p.path("categories_tags").toString()));
            entity.setUnit(inferPackageUnit(qtyStr, entity.getCategory()));
            entity.setDefaultQuantity(BigDecimal.ONE);
            entity.setWeightGrams(extractWeightGrams(qtyStr));
            entity.setShelfLifeDays(inferShelfLifeDays(entity.getCategory()));

            JsonNode nutr = p.path("nutriments");
            entity.setCaloriesPer100g(extractKcalPer100g(nutr));
            entity.setProteinPer100g(jsonBd(nutr.path("proteins_100g")));
            entity.setCarbPer100g(jsonBd(nutr.path("carbohydrates_100g")));
            entity.setFatPer100g(jsonBd(nutr.path("fat_100g")));
            BigDecimal fiber = jsonBd(nutr.path("fiber_100g"));
            entity.setFiberPer100g(fiber);
            entity.setSugarPer100g(jsonBd(nutr.path("sugars_100g")));
            JsonNode sodiumNode = nutr.path("sodium_100g");
            if (sodiumNode != null && sodiumNode.isNumber()) {
                double mg = sodiumNode.asDouble() * 1000.0;
                if (Double.isFinite(mg) && mg >= 0 && mg <= 100_000) {
                    entity.setSodiumMgPer100g(BigDecimal.valueOf(mg).setScale(2, RoundingMode.HALF_UP));
                }
            }
            String img = firstNonEmpty(
                    p.path("image_front_url").asText(""),
                    p.path("image_url").asText(""),
                    p.path("image_front_small_url").asText(""),
                    p.path("selected_images").path("front").path("display").path("vi").asText(""),
                    p.path("selected_images").path("front").path("display").path("en").asText(""),
                    p.path("selected_images").path("front").path("display").path("fr").asText("")
            );
            if (!img.isEmpty()) entity.setImageUrl(clip(img, 500));
            entity.setDataSource(clip(sourceName, 80));
            entity.setUpdatedAt(LocalDateTime.now());
            return Optional.of(entity);
        } catch (Exception e) {
            log.debug("Failed parsing OpenFacts response for {}: {}", barcode, e.getMessage());
            return Optional.empty();
        }
    }

    private static boolean isGenericProductPlaceholder(String name, String barcode) {
        if (name == null) return true;
        String clean = name.trim();
        if (clean.length() < 3) return true;
        if (barcode != null && !barcode.isEmpty() && clean.replaceAll("\\s+", "").equals(barcode)) {
            return true;
        }
        String lower = clean.toLowerCase(Locale.ROOT);
        return lower.equals("unknown")
                || lower.equals("n/a")
                || lower.equals("none")
                || lower.equals("product")
                || lower.equals("barcode")
                || lower.equals("sản phẩm")
                || lower.equals("không rõ")
                || lower.equals("chưa rõ")
                || lower.equals("chưa xác định");
    }

    private static String normalizeCategory(String rawCategory, String productName) {
        if (rawCategory != null) {
            String trimmed = rawCategory.trim();
            for (String allowed : ALLOWED_CATEGORIES) {
                if (allowed.equalsIgnoreCase(trimmed)) {
                    return allowed;
                }
            }
        }
        return FridgeController.inferCategory(productName + " " + (rawCategory == null ? "" : rawCategory));
    }

    private static String normalizeUnit(String rawUnit, String category) {
        if (rawUnit != null && !rawUnit.isBlank()) {
            String t = rawUnit.trim();
            if (t.length() <= 24) {
                return clip(t, 40);
            }
        }
        return category != null && category.contains("Gia vị") ? "chai" : "hộp";
    }

    private static BigDecimal boundedMetric(JsonNode node, double maxVal) {
        if (node == null || !node.isNumber()) return null;
        double d = node.asDouble();
        if (!Double.isFinite(d) || d <= 0 || d > maxVal) return null;
        return BigDecimal.valueOf(d).setScale(2, RoundingMode.HALF_UP);
    }

    private static String clipSafe(String s, int max) {
        if (s == null) return "";
        String t = s.replaceAll("\\s+", " ").trim();
        return t.length() > max ? t.substring(0, max) : t;
    }

    private static String firstNonEmpty(String... values) {
        if (values == null) return "";
        for (String v : values) {
            if (v != null && !v.trim().isEmpty()) {
                return v.trim();
            }
        }
        return "";
    }

    private Map<String, Object> foundResponse(ThucPhamMaVach e, boolean cached, boolean checksumValid, String message) {
        String portableImg = MediaUrlNormalizer.toPortablePath(e.getImageUrl());
        Map<String, Object> item = new LinkedHashMap<>();
        item.put("barcode", e.getBarcode());
        item.put("productName", e.getProductName());
        item.put("name", e.getProductName());
        item.put("brand", e.getBrand() != null ? e.getBrand() : "");
        item.put("category", e.getCategory());
        item.put("unit", e.getUnit());
        item.put("defaultQuantity", e.getDefaultQuantity() != null ? e.getDefaultQuantity().doubleValue() : 1.0);
        item.put("weightGrams", e.getWeightGrams() != null ? e.getWeightGrams().doubleValue() : null);
        item.put("shelfLifeDays", e.getShelfLifeDays());
        item.put("caloriesPer100g", bdToDouble(e.getCaloriesPer100g()));
        item.put("proteinPer100g", bdToDouble(e.getProteinPer100g()));
        item.put("carbPer100g", bdToDouble(e.getCarbPer100g()));
        item.put("fatPer100g", bdToDouble(e.getFatPer100g()));
        item.put("fiberPer100g", bdToDouble(e.getFiberPer100g()));
        item.put("sugarPer100g", bdToDouble(e.getSugarPer100g()));
        item.put("sodiumMgPer100g", bdToDouble(e.getSodiumMgPer100g()));
        item.put("dataSource", e.getDataSource());
        item.put("source", e.getDataSource());
        item.put("imageUrl", portableImg);

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("found", true);
        res.put("barcode", e.getBarcode());
        res.put("checksumValid", checksumValid);
        res.put("cached", cached);
        res.put("product", item);
        res.put("message", message);
        return res;
    }

    private static BigDecimal extractWeightGrams(String qty) {
        if (qty == null || qty.isBlank()) return null;
        Matcher m = QUANTITY_PATTERN.matcher(qty);
        if (!m.find()) return null;
        try {
            double val = Double.parseDouble(m.group(1).replace(',', '.'));
            String unit = m.group(2).toLowerCase(Locale.ROOT);
            if ("kg".equals(unit) || "l".equals(unit) || "lit".equals(unit) || "lít".equals(unit)) {
                val *= 1000.0;
            }
            if (!Double.isFinite(val) || val <= 0 || val > 50_000) return null;
            return BigDecimal.valueOf(val).setScale(2, RoundingMode.HALF_UP);
        } catch (NumberFormatException ignored) {
            return null;
        }
    }

    private static String inferPackageUnit(String qty, String category) {
        String lower = qty == null ? "" : qty.toLowerCase(Locale.ROOT);
        if (lower.contains("ml") || lower.contains("lít") || lower.contains("lit") || lower.endsWith("l")) {
            return category.contains("Gia vị") ? "chai" : "hộp";
        }
        return category.contains("Gia vị") ? "gói" : "hộp";
    }

    private static int inferShelfLifeDays(String category) {
        if (category == null) return 30;
        if (category.contains("Gia vị")) return 180;
        if (category.contains("Sữa")) return 14;
        if (category.contains("Rau")) return 5;
        if (category.contains("Thịt")) return 14;
        return 60;
    }

    private static BigDecimal extractKcalPer100g(JsonNode nutr) {
        BigDecimal direct = jsonBd(nutr.path("energy-kcal_100g"));
        if (direct != null) return direct;
        BigDecimal alt = jsonBd(nutr.path("energy-kcal_value"));
        if (alt != null) return alt;
        JsonNode kj = nutr.path("energy_100g");
        if (kj != null && kj.isNumber() && kj.asDouble() > 0) {
            double kcal = kj.asDouble() / 4.184;
            if (Double.isFinite(kcal) && kcal >= 0 && kcal <= 10_000) {
                return BigDecimal.valueOf(kcal).setScale(2, RoundingMode.HALF_UP);
            }
        }
        return null;
    }

    private static BigDecimal jsonBd(JsonNode node) {
        if (node == null || !node.isNumber()) return null;
        double d = node.asDouble();
        if (!Double.isFinite(d) || d < 0 || d > 100_000) return null;
        return BigDecimal.valueOf(d).setScale(2, RoundingMode.HALF_UP);
    }

    private static BigDecimal bdNullable(Object raw) {
        if (raw instanceof Number n) {
            double d = n.doubleValue();
            if (Double.isFinite(d) && d >= 0 && d <= 100_000) {
                return BigDecimal.valueOf(d).setScale(2, RoundingMode.HALF_UP);
            }
        }
        return null;
    }

    private static BigDecimal bdOrDefault(Object raw, BigDecimal def) {
        BigDecimal v = bdNullable(raw);
        return (v != null && v.compareTo(BigDecimal.ZERO) > 0) ? v : def;
    }

    private static Double bdToDouble(BigDecimal bd) {
        return bd != null ? bd.doubleValue() : null;
    }

    private static String clip(String s, int max) {
        return s.length() > max ? s.substring(0, max) : s;
    }

    private static String clipNullable(Object raw, int max) {
        if (raw == null) return null;
        String t = raw.toString().trim();
        if (t.isEmpty()) return null;
        return t.length() > max ? t.substring(0, max) : t;
    }
}
