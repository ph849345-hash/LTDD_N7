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
import vn.smartcook.fridge.FridgeController;

/**
 * Tra cứu thực phẩm đóng gói theo mã vạch (EAN-13/EAN-8/UPC-A):
 * 1) Tìm tức thì trong bảng danh_muc_ma_vach_thuc_pham (0 token AI).
 * 2) Nếu chưa có, gọi OpenFoodFacts v2 public API và lưu cache về DB.
 * 3) Hỗ trợ đọc mã vạch trực tiếp từ ảnh nhãn/bao bì bằng Gemini Vision khi người dùng chụp ảnh.
 */
@Service
public class BarcodeCatalogService {
    private static final Logger log = LoggerFactory.getLogger(BarcodeCatalogService.class);
    private static final Pattern QUANTITY_PATTERN = Pattern.compile(
            "(\\d+(?:[.,]\\d+)?)\\s*(kg|g|gr|gram|l|lit|lít|ml)\\b",
            Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE
    );
    private static final HttpClient SHARED_HTTP_CLIENT = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(4))
            .followRedirects(HttpClient.Redirect.NORMAL)
            .build();

    @FunctionalInterface
    public interface OpenFoodFactsTransport {
        Optional<String> fetchProductJson(String barcode);
    }

    private final ThucPhamMaVachRepository repo;
    private final ObjectMapper objectMapper;
    private final GeminiVisionService geminiVisionService;
    private final AiProperties aiProperties;
    private final OpenFoodFactsTransport transport;

    @Autowired
    public BarcodeCatalogService(
            ThucPhamMaVachRepository repo,
            ObjectMapper objectMapper,
            @Autowired(required = false) GeminiVisionService geminiVisionService,
            @Autowired(required = false) AiProperties aiProperties
    ) {
        this(repo, objectMapper, geminiVisionService, aiProperties, defaultTransport());
    }

    public BarcodeCatalogService(
            ThucPhamMaVachRepository repo,
            ObjectMapper objectMapper,
            GeminiVisionService geminiVisionService,
            AiProperties aiProperties,
            OpenFoodFactsTransport transport
    ) {
        this.repo = repo;
        this.objectMapper = objectMapper;
        this.geminiVisionService = geminiVisionService;
        this.aiProperties = aiProperties;
        this.transport = transport != null ? transport : defaultTransport();
    }

    private static OpenFoodFactsTransport defaultTransport() {
        return barcode -> {
            try {
                String url = "https://world.openfoodfacts.org/api/v2/product/" + barcode
                        + ".json?fields=product_name,product_name_vi,brands,quantity,categories_tags,nutriments,image_front_small_url";
                HttpRequest req = HttpRequest.newBuilder()
                        .uri(URI.create(url))
                        .timeout(Duration.ofSeconds(5))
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

    public static String normalizeDigits(String raw) {
        if (raw == null) return "";
        return raw.replaceAll("[^0-9]", "");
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

        Optional<ThucPhamMaVach> localOpt = repo.findById(code);
        if (localOpt.isPresent()) {
            return foundResponse(localOpt.get(), true, checksumValid, "Đã tìm thấy sản phẩm trong danh mục SmartCook.");
        }

        Optional<String> offJson = transport.fetchProductJson(code);
        if (offJson.isPresent()) {
            Optional<ThucPhamMaVach> parsed = parseOpenFoodFactsProduct(code, offJson.get());
            if (parsed.isPresent()) {
                ThucPhamMaVach saved = repo.save(parsed.get());
                return foundResponse(saved, false, checksumValid, "Đã tra cứu sản phẩm từ OpenFoodFacts & lưu cache.");
            }
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("found", false);
        res.put("barcode", code);
        res.put("checksumValid", checksumValid);
        res.put("message", "Chưa có dữ liệu cho mã vạch " + code + ". Bạn có thể nhập nhanh thông tin 1 lần để SmartCook ghi nhớ.");
        return res;
    }

    public Map<String, Object> scanFromImage(byte[] imageBytes, String mimeType) {
        if (imageBytes == null || imageBytes.length == 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu dữ liệu hình ảnh mã vạch.");
        }
        if (geminiVisionService == null || aiProperties == null || !aiProperties.isReady()) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Quét ảnh mã vạch tự động cần AI_ENABLED=true & AI_API_KEY, hoặc bạn hãy nhập dãy số mã vạch bên dưới."
            );
        }

        Map<String, Object> schema = Map.of(
                "type", "object",
                "properties", Map.of(
                        "barcode", Map.of("type", "string"),
                        "productName", Map.of("type", "string"),
                        "brand", Map.of("type", "string"),
                        "weightGrams", Map.of("type", "number"),
                        "unit", Map.of("type", "string"),
                        "category", Map.of("type", "string"),
                        "shelfLifeDays", Map.of("type", "integer")
                ),
                "required", List.of("barcode", "productName")
        );
        String prompt = """
                Hãy đọc mã vạch (dãy số EAN-13/EAN-8/UPC bên dưới vạch đen) và thông tin trên bao bì thực phẩm trong ảnh.
                - Trả về `barcode` chỉ gồm các chữ số nếu nhìn thấy (nếu không thấy mã vạch rõ hãy để "").
                - Trả về `productName` bằng tiếng Việt rõ ràng, `brand`, `weightGrams` (khối lượng tịnh quy đổi ra gam nếu đọc được), `unit` (hộp/chai/gói/lốc/túi), `category`, `shelfLifeDays` (số ngày bảo quản hợp lý).
                Chỉ trả về JSON đúng schema.
                """;

        Optional<JsonNode> opt = geminiVisionService.generateStructuredVisionJson(prompt, imageBytes, mimeType, schema, 768);
        if (opt.isEmpty()) {
            return Map.of(
                    "found", false,
                    "barcode", "",
                    "message", "Chưa đọc được rõ mã vạch trên ảnh. Hãy chụp gần hơn phần dãy số mã vạch hoặc nhập tay."
            );
        }

        JsonNode root = opt.get();
        String detectedCode = normalizeDigits(root.path("barcode").asText(""));
        String productName = root.path("productName").asText("").trim();
        String brand = root.path("brand").asText("").trim();
        double grams = root.path("weightGrams").isNumber() ? Math.max(0, root.path("weightGrams").asDouble()) : 0;
        String unit = root.path("unit").asText("hộp").trim();
        String category = root.path("category").asText("").trim();
        int shelfDays = root.path("shelfLifeDays").isInt() ? Math.max(1, Math.min(365, root.path("shelfLifeDays").asInt())) : 30;

        if (detectedCode.length() >= 6 && detectedCode.length() <= 18) {
            Map<String, Object> looked = lookupByCode(detectedCode);
            if (Boolean.TRUE.equals(looked.get("found"))) {
                looked.put("detectedByVision", true);
                return looked;
            }
            if (!productName.isEmpty()) {
                Map<String, Object> suggestion = new LinkedHashMap<>();
                suggestion.put("barcode", detectedCode);
                suggestion.put("productName", productName);
                suggestion.put("brand", brand);
                suggestion.put("category", category.isEmpty() ? FridgeController.inferCategory(productName) : category);
                suggestion.put("unit", unit.isEmpty() ? "hộp" : unit);
                suggestion.put("defaultQuantity", 1);
                if (grams > 0) suggestion.put("weightGrams", grams);
                suggestion.put("shelfLifeDays", shelfDays);
                looked.put("visionSuggestion", suggestion);
                looked.put("message", "Đã đọc được mã " + detectedCode + " (" + productName + "). Kiểm tra & bấm Lưu để SmartCook ghi nhớ!");
            }
            return looked;
        }

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("found", false);
        out.put("barcode", "");
        if (!productName.isEmpty()) {
            out.put("visionSuggestion", Map.of(
                    "barcode", "",
                    "productName", productName,
                    "brand", brand,
                    "category", category.isEmpty() ? FridgeController.inferCategory(productName) : category,
                    "unit", unit.isEmpty() ? "hộp" : unit,
                    "defaultQuantity", 1,
                    "weightGrams", grams,
                    "shelfLifeDays", shelfDays
            ));
            out.put("message", "AI nhận diện sản phẩm \"" + productName + "\" nhưng chưa thấy rõ dãy số mã vạch. Bạn có thể lưu trực tiếp hoặc nhập số mã vạch.");
        } else {
            out.put("message", "Chưa phát hiện mã vạch trong ảnh. Hãy đưa phần vạch đen & số vào chính giữa khung hình.");
        }
        return out;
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
        String name = body.get("productName") != null ? body.get("productName").toString().trim() : "";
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
        entity.setImageUrl(clipNullable(body.get("imageUrl"), 500));
        entity.setDataSource("SmartCook Cộng đồng");
        entity.setCreatedBy(accountId);
        entity.setUpdatedAt(LocalDateTime.now());

        ThucPhamMaVach saved = repo.save(entity);
        return foundResponse(saved, false, isValidGs1Checksum(code), "Đã lưu sản phẩm mã vạch " + code + " vào hệ thống.");
    }

    private Optional<ThucPhamMaVach> parseOpenFoodFactsProduct(String barcode, String json) {
        try {
            JsonNode root = objectMapper.readTree(json);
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
            entity.setCaloriesPer100g(jsonBd(nutr.path("energy-kcal_100g")));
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
            String img = p.path("image_front_small_url").asText("").trim();
            if (!img.isEmpty()) entity.setImageUrl(clip(img, 500));
            entity.setDataSource("OpenFoodFacts");
            entity.setUpdatedAt(LocalDateTime.now());
            return Optional.of(entity);
        } catch (Exception e) {
            log.debug("Failed parsing OpenFoodFacts response for {}: {}", barcode, e.getMessage());
            return Optional.empty();
        }
    }

    private Map<String, Object> foundResponse(ThucPhamMaVach e, boolean cached, boolean checksumValid, String message) {
        Map<String, Object> item = new LinkedHashMap<>();
        item.put("barcode", e.getBarcode());
        item.put("productName", e.getProductName());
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
        item.put("imageUrl", e.getImageUrl());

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
