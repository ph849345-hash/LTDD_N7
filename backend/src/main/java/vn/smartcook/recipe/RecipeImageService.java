package vn.smartcook.recipe;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.InetAddress;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.security.MessageDigest;
import java.text.Normalizer;
import java.time.Duration;
import java.util.*;
import java.util.function.Predicate;
import java.util.regex.Pattern;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/**
 * Tìm và tải ảnh món ăn thực tế theo cơ chế cache 1 lần — dùng mãi (lưu tại uploads/recipes, 0 token Gemini):
 * 0) Cache ổ cứng theo tên món chuẩn hóa (dish-&lt;slug&gt;.{jpg,png,webp}) — nếu đã có thì dùng lại, không gọi API.
 * 1) Serper.dev Google Images API (khi cấu hình SERPER_API_KEY) — chuẩn xác nhất cho món Việt tên dài.
 * 2) Wikipedia tiếng Việt Page Summary API (miễn phí, không cần key) — lấy ảnh đại diện bài viết chính chủ.
 * 3) TheMealDB Public Food API (miễn phí, không cần key) — chỉ nhận khi khớp từ khóa cốt lõi tiếng Anh.
 * 4) Wikimedia Commons (miễn phí, không cần key) — đã sửa chuẩn hóa bỏ dấu tiếng Việt (NFD + đ→d).
 *
 * Khi cả 4 tầng không trả về ảnh hợp lệ, trả về null để giao diện hiển thị thẻ SVG theo nhóm món (không gắn ảnh sai).
 */
@Service
public class RecipeImageService {
    private static final Logger log = LoggerFactory.getLogger(RecipeImageService.class);
    private static final String BOT_USER_AGENT = "SmartCookRecipeBot/1.0 (educational-mobile-project)";
    private static final String BROWSER_USER_AGENT =
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36";
    private static final String DEFAULT_WIKI_VI_BASE = "https://vi.wikipedia.org/api/rest_v1/page/summary/";
    private static final int MAX_IMAGE_BYTES = 6 * 1024 * 1024;
    private static final int MIN_FULL_IMAGE_BYTES = 4096;
    private static final int MIN_THUMB_IMAGE_BYTES = 2048;
    private static final int MAX_REDIRECTS = 2;
    private static final List<String> CACHE_EXTENSIONS = List.of(".jpg", ".webp", ".png");
    private static final Pattern DIACRITICS = Pattern.compile("\\p{M}+");

    private static final Set<String> NON_FOOD_WORDS = Set.of(
            "map", "logo", "flag", "painting", "portrait", "building", "church",
            "family", "street", "sign", "diagram", "chart", "book", "stamp", "statue",
            "river", "mountain", "museum", "poster", "icon", "cartoon", "drawing",
            "restaurant", "menu", "shop", "market", "people", "person", "chef"
    );
    private static final Set<String> GENERIC_STOP_WORDS = Set.of(
            "vietnamese", "vietnam", "asian", "style", "traditional", "homemade",
            "food", "dish", "meal", "plate", "bowl", "recipe", "delicious", "fresh",
            "with", "and", "the", "hot", "warm", "sweet", "sour", "spicy", "mon", "an"
    );
    private static final List<String> BLOCKED_IMAGE_DOMAINS = List.of(
            "shutterstock.com", "gettyimages.com", "alamy.com", "istockphoto.com",
            "dreamstime.com", "123rf.com", "depositphotos.com", "vecteezy.com",
            "tiktok.com", "facebook.com", "instagram.com", "fbcdn.net", "fbsbx.com",
            "youtube.com", "youtu.be", "shopee.vn", "susercontent.com", "lazada.vn",
            "tiki.vn", "sendo.vn"
    );
    private static final List<String> SERPER_BAD_TITLE_TERMS = List.of(
            "logo", "banner", "menu", "vector", "icon", "clipart", "cartoon",
            "drawing", "sticker", "infographic", "bang gia", "tuyen dung",
            "khai truong", "dia chi", "ban do", "voucher", "giam gia",
            "freeship", "meme", "avatar", "hinh nen"
    );
    private static final List<String> WIKI_VI_FOOD_TERMS = List.of(
            "mon an", "am thuc", "mon ", "canh", "banh", "bun", "pho", "chao",
            "com ", "che ", "thit", "ca ", "rau", "nuoc cham", "nuoc dung",
            "xao", "kho ", "nuong", "luoc", "chien", "hap ", "salad", "goi",
            "sup", "lau", "hu tieu", "mi ", "trang mieng", "do uong", "sinh to",
            "nguyen lieu", "thuc pham", "dac san", "gia vi"
    );

    private final Path uploadDir;
    private final ObjectMapper objectMapper;
    private final HttpClient httpClient;
    private final String serperApiKey;
    private final String serperUrl;
    private final Duration serperTimeout;
    private final String wikiViBaseUrl;
    private final Predicate<URI> uriValidator;

    @Autowired
    public RecipeImageService(
            ObjectMapper objectMapper,
            @Value("${smartcook.images.upload-dir:uploads/recipes}") String uploadDir,
            @Value("${smartcook.images.serper-api-key:}") String serperApiKey,
            @Value("${smartcook.images.serper-url:https://google.serper.dev/images}") String serperUrl,
            @Value("${smartcook.images.serper-timeout-seconds:5}") int serperTimeoutSeconds) {
        this(
                Paths.get(uploadDir == null || uploadDir.isBlank() ? "uploads/recipes" : uploadDir)
                        .toAbsolutePath()
                        .normalize(),
                objectMapper,
                HttpClient.newBuilder()
                        .connectTimeout(Duration.ofSeconds(4))
                        .followRedirects(HttpClient.Redirect.NEVER)
                        .build(),
                serperApiKey,
                serperUrl,
                Duration.ofSeconds(Math.max(2, Math.min(15, serperTimeoutSeconds))),
                DEFAULT_WIKI_VI_BASE,
                RecipeImageService::isSafePublicHttpUri
        );
    }

    RecipeImageService(
            Path uploadDir,
            ObjectMapper objectMapper,
            HttpClient httpClient,
            String serperApiKey,
            String serperUrl,
            Duration serperTimeout,
            String wikiViBaseUrl,
            Predicate<URI> uriValidator) {
        this.uploadDir = uploadDir.toAbsolutePath().normalize();
        this.objectMapper = objectMapper;
        this.httpClient = httpClient;
        this.serperApiKey = serperApiKey == null ? "" : serperApiKey.trim();
        this.serperUrl = (serperUrl == null || serperUrl.isBlank())
                ? "https://google.serper.dev/images"
                : serperUrl.trim();
        this.serperTimeout = serperTimeout == null ? Duration.ofSeconds(5) : serperTimeout;
        this.wikiViBaseUrl = (wikiViBaseUrl == null || wikiViBaseUrl.isBlank())
                ? DEFAULT_WIKI_VI_BASE
                : (wikiViBaseUrl.endsWith("/") ? wikiViBaseUrl : wikiViBaseUrl + "/");
        this.uriValidator = uriValidator == null ? RecipeImageService::isSafePublicHttpUri : uriValidator;
    }

    public boolean isSerperConfigured() {
        return !serperApiKey.isEmpty();
    }

    public String fetchAndSaveDishImage(String dishName, String englishQuery) {
        return fetchAndSaveDishImage(dishName, englishQuery, false);
    }

    public String fetchAndSaveDishImage(String dishName, String englishQuery, boolean forceRefresh) {
        String primaryName = (dishName != null && !dishName.isBlank()) ? dishName.trim() : "";
        String engName = (englishQuery != null && !englishQuery.isBlank()) ? englishQuery.trim() : "";
        String cacheKey = !primaryName.isEmpty() ? primaryName : engName;
        if (cacheKey.isEmpty()) return null;

        String slug = dishSlug(cacheKey);

        // Tầng 0: Dùng lại file đã cache theo tên món (0 lượt API)
        if (!forceRefresh) {
            Optional<String> cached = findCachedSlugUrl(slug);
            if (cached.isPresent()) {
                log.debug("Reusing cached dish image for '{}' -> {}", cacheKey, cached.get());
                return cached.get();
            }
        }

        // Tầng 1: Serper.dev Google Images API (khi đã cấu hình SERPER_API_KEY)
        if (!serperApiKey.isEmpty()) {
            try {
                String saved = fetchFromSerper(primaryName, engName, slug, forceRefresh);
                if (saved != null) return saved;
            } catch (Exception e) {
                log.warn("Serper lookup failed for '{}': {}", cacheKey, e.getMessage());
            }
        }

        // Tầng 2: Wikipedia tiếng Việt (ảnh đại diện bài viết chính chủ, 0đ)
        if (!primaryName.isEmpty()) {
            try {
                Optional<String> wikiUrl = searchWikipediaViThumbnail(primaryName);
                if (wikiUrl.isPresent()) {
                    String saved = downloadAndSave(cacheKey, slug, wikiUrl.get(), MIN_FULL_IMAGE_BYTES, forceRefresh, BOT_USER_AGENT);
                    if (saved != null) return saved;
                }
            } catch (Exception e) {
                log.warn("Wikipedia VI lookup failed for '{}': {}", primaryName, e.getMessage());
            }
        }

        // Tầng 3: TheMealDB (ảnh món ăn thật, xác thực khớp từ khóa cốt lõi)
        if (!engName.isEmpty()) {
            try {
                Optional<String> mealDbThumb = searchTheMealDbThumbnail(engName);
                if (mealDbThumb.isPresent()) {
                    String saved = downloadAndSave(cacheKey, slug, mealDbThumb.get(), MIN_FULL_IMAGE_BYTES, forceRefresh, BOT_USER_AGENT);
                    if (saved != null) return saved;
                }
            } catch (Exception e) {
                log.warn("TheMealDB lookup failed for '{}': {}", engName, e.getMessage());
            }
        }

        // Tầng 4: Wikimedia Commons (đã chuẩn hóa bỏ dấu tiếng Việt, khớp chặt từ khóa)
        List<String> queries = new ArrayList<>();
        if (!engName.isEmpty()) queries.add(engName);
        if (!primaryName.isEmpty()) queries.add(primaryName);
        for (String q : queries) {
            try {
                Optional<String> thumbUrl = searchWikimediaStrictThumbnail(q);
                if (thumbUrl.isEmpty()) continue;
                String saved = downloadAndSave(cacheKey, slug, thumbUrl.get(), MIN_FULL_IMAGE_BYTES, forceRefresh, BOT_USER_AGENT);
                if (saved != null) return saved;
            } catch (Exception e) {
                log.warn("Could not fetch Wikimedia image for '{}': {}", q, e.getMessage());
            }
        }
        return null;
    }

    private Optional<String> findCachedSlugUrl(String slug) {
        for (String ext : CACHE_EXTENSIONS) {
            String filename = "dish-" + slug + ext;
            Path file = uploadDir.resolve(filename).normalize();
            try {
                if (file.startsWith(uploadDir)
                        && Files.isRegularFile(file)
                        && Files.size(file) >= MIN_THUMB_IMAGE_BYTES) {
                    return Optional.of("/api/recipes/images/" + filename);
                }
            } catch (Exception ignored) {}
        }
        String prefix = "dish-" + slug + "-";
        if (!Files.isDirectory(uploadDir)) return Optional.empty();
        try (var stream = Files.list(uploadDir)) {
            return stream
                    .filter(Files::isRegularFile)
                    .filter(p -> {
                        String name = p.getFileName().toString().toLowerCase(Locale.ROOT);
                        if (!name.startsWith(prefix)) return false;
                        for (String ext : CACHE_EXTENSIONS) {
                            if (name.endsWith(ext)) return true;
                        }
                        return false;
                    })
                    .filter(p -> {
                        try {
                            return Files.size(p) >= MIN_THUMB_IMAGE_BYTES;
                        } catch (Exception e) {
                            return false;
                        }
                    })
                    .max(Comparator.comparing(p -> p.getFileName().toString()))
                    .map(p -> "/api/recipes/images/" + p.getFileName().toString());
        } catch (Exception ignored) {
            return Optional.empty();
        }
    }

    private String fetchFromSerper(String primaryName, String engName, String slug, boolean forceRefresh) throws Exception {
        String baseQuery = !primaryName.isEmpty() ? primaryName : engName;
        String normQuery = stripAccents(baseQuery).toLowerCase(Locale.ROOT);
        String query = (!primaryName.isEmpty() && !normQuery.contains("mon an"))
                ? baseQuery + " món ăn"
                : baseQuery;

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("q", query);
        payload.put("gl", "vn");
        payload.put("hl", "vi");
        payload.put("num", 8);

        HttpRequest req = HttpRequest.newBuilder()
                .uri(URI.create(serperUrl))
                .timeout(serperTimeout)
                .header("X-API-KEY", serperApiKey)
                .header("Content-Type", "application/json")
                .header("Accept", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(objectMapper.writeValueAsString(payload), StandardCharsets.UTF_8))
                .build();

        HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        if (resp.statusCode() != 200 || resp.body() == null || resp.body().isBlank()) {
            log.warn("Serper returned HTTP {} for '{}'", resp.statusCode(), baseQuery);
            return null;
        }

        JsonNode images = objectMapper.readTree(resp.body()).path("images");
        if (!images.isArray() || images.isEmpty()) return null;

        List<String> fullUrls = new ArrayList<>();
        List<String> thumbUrls = new ArrayList<>();
        for (JsonNode item : images) {
            if (!isAcceptableSerperCandidate(item)) continue;
            String imageUrl = item.path("imageUrl").asText("").trim();
            String thumbUrl = item.path("thumbnailUrl").asText("").trim();
            if (!imageUrl.isEmpty() && fullUrls.size() < 5) {
                fullUrls.add(imageUrl);
            }
            if (!thumbUrl.isEmpty() && thumbUrls.size() < 2) {
                thumbUrls.add(thumbUrl);
            }
        }

        for (String url : fullUrls) {
            try {
                String saved = downloadAndSave(baseQuery, slug, url, MIN_FULL_IMAGE_BYTES, forceRefresh, BROWSER_USER_AGENT);
                if (saved != null) return saved;
            } catch (Exception e) {
                log.debug("Serper full image download skipped for '{}': {}", baseQuery, e.getMessage());
            }
        }
        for (String url : thumbUrls) {
            try {
                String saved = downloadAndSave(baseQuery, slug, url, MIN_THUMB_IMAGE_BYTES, forceRefresh, BROWSER_USER_AGENT);
                if (saved != null) return saved;
            } catch (Exception e) {
                log.debug("Serper thumb download skipped for '{}': {}", baseQuery, e.getMessage());
            }
        }
        return null;
    }

    static boolean isAcceptableSerperCandidate(JsonNode item) {
        if (item == null || !item.isObject()) return false;
        String imageUrl = item.path("imageUrl").asText("").trim().toLowerCase(Locale.ROOT);
        String domain = item.path("domain").asText("").trim().toLowerCase(Locale.ROOT);
        if (imageUrl.isEmpty() && item.path("thumbnailUrl").asText("").trim().isEmpty()) {
            return false;
        }
        if (imageUrl.endsWith(".svg") || imageUrl.contains(".svg?") || imageUrl.endsWith(".gif") || imageUrl.contains(".gif?")) {
            return false;
        }
        String hostCheck = domain + " " + imageUrl;
        for (String blocked : BLOCKED_IMAGE_DOMAINS) {
            if (hostCheck.contains(blocked)) return false;
        }
        String title = stripAccents(item.path("title").asText("")).toLowerCase(Locale.ROOT);
        for (String bad : SERPER_BAD_TITLE_TERMS) {
            if (title.contains(bad)) return false;
        }
        int w = item.path("imageWidth").asInt(0);
        int h = item.path("imageHeight").asInt(0);
        if (w > 0 && h > 0) {
            if (w < 260 || h < 180) return false;
            double ratio = (double) w / (double) h;
            if (ratio > 2.8 || ratio < 0.42) return false;
        }
        return true;
    }

    private Optional<String> searchWikipediaViThumbnail(String dishName) throws Exception {
        String normalizedTitle = dishName.trim().replaceAll("\\s+", " ").replace(' ', '_');
        String encoded = URLEncoder.encode(normalizedTitle, StandardCharsets.UTF_8).replace("+", "%20");
        URI uri = URI.create(wikiViBaseUrl + encoded);
        String body = sendGetJsonWithRedirects(uri, Duration.ofSeconds(4));
        if (body == null || body.isBlank()) {
            return Optional.empty();
        }
        JsonNode root = objectMapper.readTree(body);
        if (!"standard".equalsIgnoreCase(root.path("type").asText(""))) {
            return Optional.empty();
        }
        String summaryText = stripAccents(
                root.path("description").asText("") + " " + root.path("extract").asText("")
        ).toLowerCase(Locale.ROOT);
        boolean looksLikeFood = false;
        for (String term : WIKI_VI_FOOD_TERMS) {
            if (summaryText.contains(term)) {
                looksLikeFood = true;
                break;
            }
        }
        if (!looksLikeFood) return Optional.empty();

        String thumb = root.path("thumbnail").path("source").asText("").trim();
        if (!thumb.isEmpty()) return Optional.of(thumb);
        String orig = root.path("originalimage").path("source").asText("").trim();
        return orig.isEmpty() ? Optional.empty() : Optional.of(orig);
    }

    private String sendGetJsonWithRedirects(URI startUri, Duration timeout) throws Exception {
        URI current = startUri;
        for (int hop = 0; hop <= MAX_REDIRECTS; hop++) {
            HttpRequest req = HttpRequest.newBuilder()
                    .uri(current)
                    .timeout(timeout)
                    .header("User-Agent", BOT_USER_AGENT)
                    .header("Accept", "application/json")
                    .GET()
                    .build();
            HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            int status = resp.statusCode();
            if (status >= 300 && status < 400) {
                Optional<String> loc = resp.headers().firstValue("Location");
                if (loc.isEmpty() || hop == MAX_REDIRECTS) return null;
                URI next = current.resolve(loc.get().trim());
                if (!uriValidator.test(next)) return null;
                current = next;
                continue;
            }
            return status == 200 ? resp.body() : null;
        }
        return null;
    }

    private String downloadAndSave(
            String dishName,
            String slug,
            String imageUrl,
            int minBytes,
            boolean forceRefresh,
            String userAgent) throws Exception {
        URI current = parseUri(imageUrl);
        if (current == null || !uriValidator.test(current)) {
            return null;
        }

        for (int hop = 0; hop <= MAX_REDIRECTS; hop++) {
            HttpRequest.Builder rb = HttpRequest.newBuilder()
                    .uri(current)
                    .timeout(Duration.ofSeconds(4))
                    .header("User-Agent", userAgent)
                    .header("Accept", "image/jpeg,image/png,image/webp,image/*;q=0.8")
                    .GET();
            if (current.getScheme() != null && current.getHost() != null) {
                rb.header("Referer", current.getScheme() + "://" + current.getHost() + "/");
            }
            HttpResponse<InputStream> imgResp = httpClient.send(rb.build(), HttpResponse.BodyHandlers.ofInputStream());
            int status = imgResp.statusCode();
            if (status >= 300 && status < 400) {
                try (InputStream ignored = imgResp.body()) {
                    // close stream before redirecting
                }
                Optional<String> location = imgResp.headers().firstValue("Location");
                if (location.isEmpty() || hop == MAX_REDIRECTS) return null;
                URI next = current.resolve(location.get().trim());
                if (!uriValidator.test(next)) return null;
                current = next;
                continue;
            }

            if (status < 200 || status >= 300 || imgResp.body() == null) {
                if (imgResp.body() != null) {
                    try (InputStream ignored = imgResp.body()) {}
                }
                return null;
            }

            String contentType = imgResp.headers().firstValue("Content-Type").orElse("").toLowerCase(Locale.ROOT);
            if (!contentType.isEmpty()
                    && (contentType.contains("text/html") || contentType.contains("svg") || contentType.contains("gif"))) {
                try (InputStream ignored = imgResp.body()) {}
                return null;
            }

            byte[] bytes;
            try (InputStream in = imgResp.body()) {
                bytes = readBoundedBytes(in, MAX_IMAGE_BYTES);
            }
            if (bytes == null || bytes.length < minBytes) return null;

            String ext = detectImageExtension(bytes);
            if (ext == null) return null;

            Files.createDirectories(uploadDir);
            String filename = forceRefresh
                    ? "dish-" + slug + "-" + System.currentTimeMillis() + ext
                    : "dish-" + slug + ext;
            Path target = uploadDir.resolve(filename).normalize();
            if (!target.startsWith(uploadDir)) return null;
            Files.write(target, bytes);
            if (forceRefresh) {
                cleanupOldSlugFiles(slug, filename);
            }
            log.info("Saved verified dish image for '{}' -> /api/recipes/images/{}", dishName, filename);
            return "/api/recipes/images/" + filename;
        }
        return null;
    }

    private void cleanupOldSlugFiles(String slug, String keepFilename) {
        String prefix = "dish-" + slug;
        try (var stream = Files.list(uploadDir)) {
            stream.filter(Files::isRegularFile).forEach(p -> {
                String name = p.getFileName().toString();
                if (!name.equals(keepFilename)
                        && (name.startsWith(prefix + ".") || name.startsWith(prefix + "-"))) {
                    try {
                        Files.deleteIfExists(p);
                    } catch (Exception ignored) {}
                }
            });
        } catch (Exception ignored) {}
    }

    private static byte[] readBoundedBytes(InputStream in, int maxBytes) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream(Math.min(32768, maxBytes));
        byte[] buf = new byte[8192];
        int total = 0;
        int n;
        while ((n = in.read(buf)) != -1) {
            total += n;
            if (total > maxBytes) return null;
            out.write(buf, 0, n);
        }
        return out.toByteArray();
    }

    static String detectImageExtension(byte[] bytes) {
        if (bytes == null || bytes.length < 12) return null;
        if ((bytes[0] & 0xFF) == 0xFF && (bytes[1] & 0xFF) == 0xD8 && (bytes[2] & 0xFF) == 0xFF) {
            return ".jpg";
        }
        if ((bytes[0] & 0xFF) == 0x89 && bytes[1] == 'P' && bytes[2] == 'N' && bytes[3] == 'G'
                && bytes[4] == 0x0D && bytes[5] == 0x0A && bytes[6] == 0x1A && bytes[7] == 0x0A) {
            return ".png";
        }
        if (bytes[0] == 'R' && bytes[1] == 'I' && bytes[2] == 'F' && bytes[3] == 'F'
                && bytes[8] == 'W' && bytes[9] == 'E' && bytes[10] == 'B' && bytes[11] == 'P') {
            return ".webp";
        }
        return null;
    }

    private static URI parseUri(String raw) {
        if (raw == null || raw.isBlank()) return null;
        try {
            return URI.create(raw.trim());
        } catch (Exception e) {
            return null;
        }
    }

    static boolean isSafePublicHttpUri(URI uri) {
        if (uri == null) return false;
        String scheme = uri.getScheme();
        String host = uri.getHost();
        if (scheme == null || host == null || host.isBlank()) return false;
        if (!"http".equalsIgnoreCase(scheme) && !"https".equalsIgnoreCase(scheme)) return false;
        String lowerHost = host.toLowerCase(Locale.ROOT);
        if ("localhost".equals(lowerHost) || lowerHost.endsWith(".local")) return false;
        try {
            InetAddress[] addrs = InetAddress.getAllByName(host);
            if (addrs.length == 0) return false;
            for (InetAddress addr : addrs) {
                if (addr.isAnyLocalAddress()
                        || addr.isLoopbackAddress()
                        || addr.isLinkLocalAddress()
                        || addr.isSiteLocalAddress()
                        || addr.isMulticastAddress()) {
                    return false;
                }
            }
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    public Optional<Path> resolveStoredImage(String filename) {
        if (filename == null || filename.isBlank() || filename.contains("..") || filename.contains("/") || filename.contains("\\")) {
            return Optional.empty();
        }
        Path file = uploadDir.resolve(filename).normalize();
        if (!file.startsWith(uploadDir) || !Files.exists(file) || !Files.isRegularFile(file)) {
            return Optional.empty();
        }
        return Optional.of(file);
    }

    private Optional<String> searchTheMealDbThumbnail(String englishQuery) throws Exception {
        List<String> coreTokens = extractCoreTokens(englishQuery);
        if (coreTokens.isEmpty()) return Optional.empty();

        List<String> attempts = new ArrayList<>();
        if (coreTokens.size() >= 2) {
            attempts.add(coreTokens.get(0) + " " + coreTokens.get(1));
        }
        attempts.add(coreTokens.get(0));

        for (String term : attempts) {
            String encoded = URLEncoder.encode(term, StandardCharsets.UTF_8);
            String url = "https://www.themealdb.com/api/json/v1/1/search.php?s=" + encoded;
            HttpRequest req = HttpRequest.newBuilder()
                    .uri(URI.create(url))
                    .timeout(Duration.ofSeconds(4))
                    .header("User-Agent", BOT_USER_AGENT)
                    .GET()
                    .build();
            HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
            if (resp.statusCode() != 200 || resp.body() == null || resp.body().isBlank()) continue;

            JsonNode meals = objectMapper.readTree(resp.body()).path("meals");
            if (!meals.isArray() || meals.isEmpty()) continue;

            String bestThumb = null;
            int bestScore = 0;
            for (JsonNode meal : meals) {
                String mealName = meal.path("strMeal").asText("").toLowerCase(Locale.ROOT);
                String thumb = meal.path("strMealThumb").asText("").trim();
                if (thumb.isEmpty()) continue;
                int hits = 0;
                for (String tok : coreTokens) {
                    if (mealName.contains(tok)) hits++;
                }
                int requiredHits = coreTokens.size() >= 2 ? 2 : 1;
                if (hits >= requiredHits && hits > bestScore) {
                    bestScore = hits;
                    bestThumb = thumb;
                }
            }
            if (bestThumb != null) {
                return Optional.of(bestThumb);
            }
        }
        return Optional.empty();
    }

    private Optional<String> searchWikimediaStrictThumbnail(String query) throws Exception {
        List<String> coreTokens = extractCoreTokens(query);
        if (coreTokens.isEmpty()) return Optional.empty();

        String cleanSearch = String.join(" ", coreTokens);
        String encoded = URLEncoder.encode(cleanSearch + " filetype:bitmap", StandardCharsets.UTF_8);
        String url = "https://commons.wikimedia.org/w/api.php?action=query&generator=search&gsrsearch="
                + encoded
                + "&gsrnamespace=6&gsrlimit=6&prop=imageinfo&iiprop=url%7Cmime&iiurlwidth=640&format=json";

        HttpRequest req = HttpRequest.newBuilder()
                .uri(URI.create(url))
                .timeout(Duration.ofSeconds(4))
                .header("User-Agent", BOT_USER_AGENT)
                .GET()
                .build();
        HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
        if (resp.statusCode() != 200 || resp.body() == null || resp.body().isBlank()) {
            return Optional.empty();
        }

        JsonNode pages = objectMapper.readTree(resp.body()).path("query").path("pages");
        if (!pages.isObject()) return Optional.empty();

        int requiredHits = coreTokens.size() >= 2 ? 2 : 1;
        String bestUrl = null;
        int bestHits = 0;

        Iterator<JsonNode> it = pages.elements();
        while (it.hasNext()) {
            JsonNode page = it.next();
            String title = stripAccents(page.path("title").asText("")).toLowerCase(Locale.ROOT);
            JsonNode infoArr = page.path("imageinfo");
            if (!infoArr.isArray() || infoArr.isEmpty()) continue;
            JsonNode info = infoArr.get(0);
            String mime = info.path("mime").asText("").toLowerCase(Locale.ROOT);
            String thumb = info.path("thumburl").asText("");
            if (thumb.isEmpty() || !(mime.equals("image/jpeg") || mime.equals("image/png") || mime.equals("image/webp"))) {
                continue;
            }
            boolean looksNonFood = false;
            for (String bad : NON_FOOD_WORDS) {
                if (title.contains(bad)) {
                    looksNonFood = true;
                    break;
                }
            }
            if (looksNonFood) continue;

            int hits = 0;
            for (String tok : coreTokens) {
                if (title.contains(tok)) hits++;
            }
            if (hits >= requiredHits && hits > bestHits) {
                bestHits = hits;
                bestUrl = thumb;
            }
        }
        return Optional.ofNullable(bestUrl);
    }

    static String stripAccents(String raw) {
        if (raw == null || raw.isEmpty()) return "";
        String decomposed = Normalizer.normalize(raw, Normalizer.Form.NFD);
        return DIACRITICS.matcher(decomposed).replaceAll("")
                .replace('đ', 'd')
                .replace('Đ', 'D');
    }

    static String dishSlug(String raw) {
        String ascii = stripAccents(raw == null ? "" : raw.trim()).toLowerCase(Locale.ROOT);
        String base = ascii.replaceAll("[^a-z0-9]+", "-").replaceAll("^-+|-+$", "");
        if (base.isEmpty()) base = "mon";
        if (base.length() > 60) {
            base = base.substring(0, 60).replaceAll("-+$", "");
        }
        String hash = shortHash(ascii);
        return base + "-" + hash;
    }

    private static String shortHash(String input) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] digest = md.digest(input.getBytes(StandardCharsets.UTF_8));
            StringBuilder sb = new StringBuilder(8);
            for (int i = 0; i < 4; i++) {
                sb.append(String.format("%02x", digest[i] & 0xFF));
            }
            return sb.toString();
        } catch (Exception e) {
            return Integer.toHexString(input.hashCode());
        }
    }

    static List<String> extractCoreTokens(String raw) {
        if (raw == null || raw.isBlank()) return List.of();
        String cleaned = stripAccents(raw).toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9\\s]", " ").trim();
        if (cleaned.isEmpty()) return List.of();
        List<String> out = new ArrayList<>();
        for (String tok : cleaned.split("\\s+")) {
            if (tok.length() >= 3 && !GENERIC_STOP_WORDS.contains(tok) && !out.contains(tok)) {
                out.add(tok);
            }
        }
        return out;
    }
}
