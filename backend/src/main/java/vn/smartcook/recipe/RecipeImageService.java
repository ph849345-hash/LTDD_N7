package vn.smartcook.recipe;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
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
import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.stream.ImageOutputStream;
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
    private static final List<String> BLOCKED_WATERMARK_SOCIAL_DOMAINS = List.of(
            "shutterstock.com", "gettyimages.com", "alamy.com", "istockphoto.com",
            "dreamstime.com", "123rf.com", "depositphotos.com", "vecteezy.com",
            "freepik.com", "pngtree.com", "pinterest.com", "pinimg.com", "pikbest.com",
            "cleanpng.com", "tiktok.com", "facebook.com", "instagram.com",
            "fbcdn.net", "fbsbx.com", "youtube.com", "youtu.be",
            "plus.unsplash.com", "rawpixel.com", "stock.adobe.com",
            "abposters.com", "europosters.ie", "allposters.com"
    );
    private static final List<String> BLOCKED_ECOMMERCE_DISH_DOMAINS = List.of(
            "shopee.vn", "susercontent.com", "lazada.vn", "tiki.vn", "sendo.vn"
    );
    private static final List<String> TRUSTED_PACKAGED_PRODUCT_DOMAINS = List.of(
            "bachhoaxanh.com", "winmart.vn", "cooponline.vn", "concung.com",
            "nhathuoclongchau.com", "hasaki.vn", "mega.mmvietnam.com",
            "vinamilk.com", "thtruemilk.vn", "masanconsumer.com", "acecookvietnam.vn",
            "tikicdn.com", "tiki.vn", "susercontent.com", "shopee.vn",
            "slatic.net", "lazada.vn", "openfoodfacts.org"
    );
    private static final List<String> SERPER_BAD_TITLE_TERMS = List.of(
            "logo", "banner", "menu", "vector", "icon", "clipart", "cartoon",
            "drawing", "sticker", "infographic", "bang gia", "tuyen dung",
            "khai truong", "dia chi", "ban do", "voucher", "giam gia",
            "freeship", "meme", "avatar", "hinh nen", "transparent", "checkerboard"
    );
    private static final List<String> PACKAGED_BAD_TITLE_TERMS = List.of(
            "vector", "clipart", "cartoon", "drawing", "meme", "hinh nen",
            "barcode generator", "check digit", "ean-13 diagram", "ma vach gia"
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

    private static final HttpClient SHARED_HTTP_CLIENT = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(4))
            .followRedirects(HttpClient.Redirect.NEVER)
            .build();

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
                SHARED_HTTP_CLIENT,
                serperApiKey,
                serperUrl,
                Duration.ofSeconds(Math.max(2, Math.min(15, serperTimeoutSeconds))),
                DEFAULT_WIKI_VI_BASE,
                RecipeImageService::isSafePublicHttpUri
        );
    }

    public RecipeImageService(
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

    public record ImageCandidate(
            byte[] bytes,
            String mimeType,
            String imageSource,
            String sourceUrl,
            String attribution,
            String licenseInformation
    ) { }

    public record WebSearchHit(
            String title,
            String link,
            String snippet
    ) { }

    public record StoredImageFiles(
            String imageUrl,
            String thumbnailUrl,
            String storageKey
    ) { }

    public boolean isSerperConfigured() {
        return !serperApiKey.isEmpty();
    }

    public Path getUploadDir() {
        return uploadDir;
    }

    /**
     * Thu thập nhiều ứng viên ảnh thực tế kèm thông tin nguồn & giấy phép để đưa qua AI Vision xác minh.
     * Thứ tự ưu tiên: Wikimedia Commons (giấy phép mở) -> Wikipedia VI -> Serper (lọc rác/watermark) -> TheMealDB.
     */
    public List<ImageCandidate> collectExternalCandidates(
            String dishName,
            String englishQuery,
            List<String> mainIngredients,
            int maxCandidates
    ) {
        String primaryName = (dishName != null && !dishName.isBlank()) ? dishName.trim() : "";
        String engName = (englishQuery != null && !englishQuery.isBlank()) ? englishQuery.trim() : "";
        if (primaryName.isEmpty() && engName.isEmpty()) {
            return List.of();
        }
        int cap = Math.max(1, Math.min(8, maxCandidates));
        List<ImageCandidate> out = new ArrayList<>();
        Set<String> seenUrls = new HashSet<>();

        // 1. Wikimedia Commons (ưu tiên nguồn ảnh có thông tin giấy phép rõ ràng)
        List<String> wikiQueries = new ArrayList<>();
        if (!primaryName.isEmpty()) wikiQueries.add(primaryName);
        if (!engName.isEmpty()) wikiQueries.add(engName);
        for (String wq : wikiQueries) {
            if (out.size() >= cap) break;
            try {
                for (ExternalImageRef ref : searchWikimediaCandidatesRich(wq)) {
                    if (out.size() >= cap) break;
                    if (!seenUrls.add(ref.downloadUrl())) continue;
                    Optional<byte[]> bytesOpt = downloadImageBytes(ref.downloadUrl(), MIN_FULL_IMAGE_BYTES, BOT_USER_AGENT);
                    if (bytesOpt.isPresent()) {
                        String ext = detectImageExtension(bytesOpt.get());
                        if (ext != null) {
                            out.add(new ImageCandidate(
                                    bytesOpt.get(),
                                    extToMime(ext),
                                    "WIKIMEDIA_COMMONS",
                                    ref.pageUrl(),
                                    ref.attribution(),
                                    ref.license()
                            ));
                        }
                    }
                }
            } catch (Exception e) {
                log.debug("Wikimedia rich search skipped for '{}': {}", wq, e.getMessage());
            }
        }

        // 2. Wikipedia Tiếng Việt
        if (out.size() < cap && !primaryName.isEmpty()) {
            try {
                Optional<ExternalImageRef> wikiVi = searchWikipediaViRich(primaryName);
                if (wikiVi.isPresent() && seenUrls.add(wikiVi.get().downloadUrl())) {
                    Optional<byte[]> bytesOpt = downloadImageBytes(wikiVi.get().downloadUrl(), MIN_FULL_IMAGE_BYTES, BOT_USER_AGENT);
                    if (bytesOpt.isPresent()) {
                        String ext = detectImageExtension(bytesOpt.get());
                        if (ext != null) {
                            out.add(new ImageCandidate(
                                    bytesOpt.get(),
                                    extToMime(ext),
                                    "WIKIPEDIA_VI",
                                    wikiVi.get().pageUrl(),
                                    wikiVi.get().attribution(),
                                    wikiVi.get().license()
                            ));
                        }
                    }
                }
            } catch (Exception e) {
                log.debug("Wiki VI rich search skipped for '{}': {}", primaryName, e.getMessage());
            }
        }

        // 3. Serper.dev (kết hợp tên món + nguyên liệu chính để tránh ảnh chung chung sai món)
        if (out.size() < cap && !serperApiKey.isEmpty()) {
            try {
                String extraIng = (mainIngredients != null && !mainIngredients.isEmpty())
                        ? " " + mainIngredients.get(0)
                        : "";
                String base = !primaryName.isEmpty() ? primaryName : engName;
                String norm = stripAccents(base).toLowerCase(Locale.ROOT);
                String smartQuery = (!primaryName.isEmpty() && !norm.contains("mon an"))
                        ? primaryName + " món ăn" + (norm.contains("chua") || norm.contains("sot") ? "" : extraIng)
                        : base;
                for (ExternalImageRef ref : searchSerperCandidatesRich(smartQuery)) {
                    if (out.size() >= cap) break;
                    if (!seenUrls.add(ref.downloadUrl())) continue;
                    Optional<byte[]> bytesOpt = downloadImageBytes(ref.downloadUrl(), MIN_FULL_IMAGE_BYTES, BROWSER_USER_AGENT);
                    if (bytesOpt.isPresent()) {
                        String ext = detectImageExtension(bytesOpt.get());
                        if (ext != null) {
                            out.add(new ImageCandidate(
                                    bytesOpt.get(),
                                    extToMime(ext),
                                    "SERPER",
                                    ref.pageUrl(),
                                    ref.attribution(),
                                    ref.license()
                            ));
                        }
                    }
                }
            } catch (Exception e) {
                log.debug("Serper rich search skipped for '{}': {}", primaryName, e.getMessage());
            }
        }

        // 4. TheMealDB (cho các món quốc tế / có tên tiếng Anh)
        if (out.size() < cap && !engName.isEmpty()) {
            try {
                Optional<String> thumb = searchTheMealDbThumbnail(engName);
                if (thumb.isPresent() && seenUrls.add(thumb.get())) {
                    Optional<byte[]> bytesOpt = downloadImageBytes(thumb.get(), MIN_FULL_IMAGE_BYTES, BOT_USER_AGENT);
                    if (bytesOpt.isPresent()) {
                        String ext = detectImageExtension(bytesOpt.get());
                        if (ext != null) {
                            out.add(new ImageCandidate(
                                    bytesOpt.get(),
                                    extToMime(ext),
                                    "THE_MEAL_DB",
                                    thumb.get(),
                                    "TheMealDB Public Food API",
                                    "TheMealDB Open Food Database"
                            ));
                        }
                    }
                }
            } catch (Exception e) {
                log.debug("TheMealDB rich search skipped for '{}': {}", engName, e.getMessage());
            }
        }

        return out;
    }

    /**
     * Nén ảnh chuẩn (<=1200px) và tạo đồng thời ảnh thumbnail (<=480px) vào thư mục uploads/recipes.
     */
    public StoredImageFiles saveOptimizedImagePair(String baseFilePrefix, byte[] rawBytes, boolean replaceExisting)
            throws Exception {
        return saveOptimizedImagePairToDir(uploadDir, "/api/recipes/images/", baseFilePrefix, rawBytes, replaceExisting);
    }

    /**
     * Thư mục lưu trữ ảnh bài học nấu ăn đặt cạnh thư mục ảnh công thức (uploads/lessons).
     */
    public Path resolveLessonUploadDir() {
        Path normalized = uploadDir.toAbsolutePath().normalize();
        String folderName = normalized.getFileName() != null ? normalized.getFileName().toString() : "";
        Path base = ("recipes".equalsIgnoreCase(folderName) && normalized.getParent() != null)
                ? normalized.getParent().resolve("lessons")
                : normalized.resolve("lessons");
        return base.toAbsolutePath().normalize();
    }

    /**
     * Lưu cặp ảnh chính & thumbnail tối ưu cho bài học nấu ăn (/api/learning/images/...).
     */
    public Path resolveIngredientUploadDir() {
        Path normalized = uploadDir.toAbsolutePath().normalize();
        String folderName = normalized.getFileName() != null ? normalized.getFileName().toString() : "";
        Path base = ("recipes".equalsIgnoreCase(folderName) && normalized.getParent() != null)
                ? normalized.getParent().resolve("ingredients")
                : normalized.resolve("ingredients");
        return base.toAbsolutePath().normalize();
    }

    public Optional<Path> resolveIngredientImage(String filename) {
        return resolveStoredImageInDir(resolveIngredientUploadDir(), filename);
    }

    public StoredImageFiles saveIngredientImagePair(String baseFilePrefix, byte[] rawBytes, boolean replaceExisting)
            throws Exception {
        return saveOptimizedImagePairToDir(
                resolveIngredientUploadDir(),
                "/api/fridge/images/",
                baseFilePrefix,
                rawBytes,
                replaceExisting
        );
    }

    public StoredImageFiles saveLessonImagePair(String baseFilePrefix, byte[] rawBytes, boolean replaceExisting)
            throws Exception {
        return saveOptimizedImagePairToDir(
                resolveLessonUploadDir(),
                "/api/learning/images/",
                baseFilePrefix,
                rawBytes,
                replaceExisting
        );
    }

    public StoredImageFiles saveOptimizedImagePairToDir(
            Path targetDir,
            String urlPrefix,
            String baseFilePrefix,
            byte[] rawBytes,
            boolean replaceExisting
    ) throws Exception {
        String detectedExt = detectImageExtension(rawBytes);
        if (detectedExt == null) {
            throw new IllegalArgumentException("Định dạng ảnh không hợp lệ (chỉ hỗ trợ JPG/PNG/WEBP).");
        }
        Path normalizedDir = targetDir.toAbsolutePath().normalize();
        Files.createDirectories(normalizedDir);

        byte[] fullBytes = compressJpegIfBeneficial(rawBytes, 1200, 0.86f);
        String fullExt = detectImageExtension(fullBytes);
        if (fullExt == null) {
            fullBytes = rawBytes;
            fullExt = detectedExt;
        }

        String safePrefix = baseFilePrefix.replaceAll("[^a-zA-Z0-9_-]", "-");
        if (safePrefix.length() > 75) safePrefix = safePrefix.substring(0, 75);
        String stamp = replaceExisting ? ("-" + System.currentTimeMillis()) : "";
        String fullFilename = safePrefix + stamp + fullExt;
        Path fullTarget = normalizedDir.resolve(fullFilename).normalize();
        if (!fullTarget.startsWith(normalizedDir)) {
            throw new SecurityException("Invalid upload target");
        }
        Files.write(fullTarget, fullBytes);

        byte[] thumbBytes = compressJpegIfBeneficial(fullBytes, 480, 0.80f);
        String thumbExt = detectImageExtension(thumbBytes);
        if (thumbExt == null) {
            thumbBytes = fullBytes;
            thumbExt = fullExt;
        }
        String thumbFilename = "thumb-" + safePrefix + stamp + thumbExt;
        Path thumbTarget = normalizedDir.resolve(thumbFilename).normalize();
        if (!thumbTarget.startsWith(normalizedDir)) {
            throw new SecurityException("Invalid thumbnail target");
        }
        Files.write(thumbTarget, thumbBytes);

        if (replaceExisting) {
            cleanupOldPrefixedFiles(normalizedDir, safePrefix, fullFilename, thumbFilename);
        }

        String cleanUrlPrefix = urlPrefix.endsWith("/") ? urlPrefix : (urlPrefix + "/");
        return new StoredImageFiles(
                cleanUrlPrefix + fullFilename,
                cleanUrlPrefix + thumbFilename,
                fullFilename
        );
    }

    /**
     * Liệt kê toàn bộ tên tệp hợp lệ (>= MIN_THUMB_IMAGE_BYTES) trong một thư mục lưu trữ để audit O(1) thay vì N syscalls.
     */
    public Set<String> listAccessibleFilesForPrefix(String urlPrefix) {
        Path targetDir = switch (urlPrefix) {
            case "/api/recipes/images/" -> uploadDir;
            case "/api/learning/images/" -> uploadDir.getParent() != null
                    ? uploadDir.getParent().resolve("lessons").toAbsolutePath().normalize()
                    : Paths.get("uploads", "lessons").toAbsolutePath().normalize();
            case "/api/fridge/images/" -> uploadDir.getParent() != null
                    ? uploadDir.getParent().resolve("ingredients").toAbsolutePath().normalize()
                    : Paths.get("uploads", "ingredients").toAbsolutePath().normalize();
            default -> null;
        };
        if (targetDir == null || !Files.isDirectory(targetDir)) return Collections.emptySet();
        Set<String> files = new HashSet<>();
        try (var stream = Files.list(targetDir)) {
            stream.filter(Files::isRegularFile).forEach(p -> {
                try {
                    if (Files.size(p) >= MIN_THUMB_IMAGE_BYTES && p.getFileName() != null) {
                        files.add(p.getFileName().toString());
                    }
                } catch (Exception ignored) { }
            });
        } catch (Exception ignored) { }
        return files;
    }

    public boolean isLocalUploadAccessibleFast(
            String imageUrl,
            Set<String> recipeFiles,
            Set<String> lessonFiles,
            Set<String> fridgeFiles
    ) {
        if (imageUrl == null || imageUrl.isBlank()) return false;
        String trimmed = imageUrl.trim();
        if (trimmed.startsWith("/api/recipes/images/")) {
            String name = trimmed.substring("/api/recipes/images/".length());
            return recipeFiles.contains(name);
        }
        if (trimmed.startsWith("/api/learning/images/")) {
            String name = trimmed.substring("/api/learning/images/".length());
            return lessonFiles.contains(name);
        }
        if (trimmed.startsWith("/api/fridge/images/")) {
            String name = trimmed.substring("/api/fridge/images/".length());
            return fridgeFiles.contains(name);
        }
        return !trimmed.startsWith("svg-dish:")
                && !trimmed.endsWith("food_hero.png")
                && !trimmed.endsWith("home_hero.png");
    }

    /**
     * Kiểm tra một đường dẫn ảnh lưu cục bộ (dưới /api/recipes/images/ hoặc /api/learning/images/) có tồn tại & đọc được không.
     */
    public boolean isLocalUploadAccessible(String imageUrl) {
        if (imageUrl == null || imageUrl.isBlank()) return false;
        String trimmed = imageUrl.trim();
        if (trimmed.startsWith("/api/recipes/images/")) {
            return isFileReadable(resolveStoredImage(trimmed.substring("/api/recipes/images/".length())));
        }
        if (trimmed.startsWith("/api/learning/images/")) {
            return isFileReadable(resolveLessonImage(trimmed.substring("/api/learning/images/".length())));
        }
        if (trimmed.startsWith("/api/fridge/images/")) {
            return isFileReadable(resolveIngredientImage(trimmed.substring("/api/fridge/images/".length())));
        }
        return !trimmed.startsWith("svg-dish:")
                && !trimmed.endsWith("food_hero.png")
                && !trimmed.endsWith("home_hero.png");
    }

    private boolean isFileReadable(Optional<Path> p) {
        if (p.isEmpty()) return false;
        try {
            return Files.size(p.get()) >= MIN_THUMB_IMAGE_BYTES;
        } catch (Exception e) {
            return false;
        }
    }

    /**
     * Hỗ trợ đọc byte từ URL tải về an toàn (chặn SSRF/IP nội bộ).
     */
    public Optional<byte[]> downloadImageBytes(String imageUrl, int minBytes, String userAgent) throws Exception {
        URI current = parseUri(imageUrl);
        if (current == null || !uriValidator.test(current)) {
            return Optional.empty();
        }

        for (int hop = 0; hop <= MAX_REDIRECTS; hop++) {
            HttpRequest.Builder rb = HttpRequest.newBuilder()
                    .uri(current)
                    .timeout(Duration.ofSeconds(5))
                    .header("User-Agent", userAgent)
                    .header("Accept", "image/jpeg,image/png,image/webp,image/*;q=0.8")
                    .GET();
            if (current.getScheme() != null && current.getHost() != null) {
                rb.header("Referer", current.getScheme() + "://" + current.getHost() + "/");
            }
            HttpResponse<InputStream> imgResp = httpClient.send(rb.build(), HttpResponse.BodyHandlers.ofInputStream());
            int status = imgResp.statusCode();
            try (InputStream bodyStream = imgResp.body()) {
                if (status >= 300 && status < 400) {
                    Optional<String> location = imgResp.headers().firstValue("Location");
                    if (location.isEmpty() || hop == MAX_REDIRECTS) return Optional.empty();
                    URI next = current.resolve(location.get().trim());
                    if (!uriValidator.test(next)) return Optional.empty();
                    current = next;
                    continue;
                }
                if (status < 200 || status >= 300 || bodyStream == null) {
                    return Optional.empty();
                }
                String contentType = imgResp.headers().firstValue("Content-Type").orElse("").toLowerCase(Locale.ROOT);
                if (!contentType.isEmpty()
                        && (contentType.contains("text/html") || contentType.contains("svg") || contentType.contains("gif"))) {
                    return Optional.empty();
                }
                byte[] bytes = readBoundedBytes(bodyStream, MAX_IMAGE_BYTES);
                if (bytes == null || bytes.length < minBytes) return Optional.empty();
                if (detectImageExtension(bytes) == null) return Optional.empty();
                return Optional.of(bytes);
            }
        }
        return Optional.empty();
    }

    private byte[] compressJpegIfBeneficial(byte[] rawBytes, int maxDim, float quality) {
        try {
            BufferedImage src = ImageIO.read(new ByteArrayInputStream(rawBytes));
            if (src == null) return rawBytes;
            int w = src.getWidth();
            int h = src.getHeight();
            double scale = Math.min(1.0, (double) maxDim / Math.max(w, h));
            if (scale >= 0.99 && rawBytes.length <= 280_000) {
                return rawBytes;
            }
            int dstW = Math.max(1, (int) Math.round(w * scale));
            int dstH = Math.max(1, (int) Math.round(h * scale));
            BufferedImage rgb = new BufferedImage(dstW, dstH, BufferedImage.TYPE_INT_RGB);
            Graphics2D g = rgb.createGraphics();
            try {
                g.setColor(Color.WHITE);
                g.fillRect(0, 0, dstW, dstH);
                g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BICUBIC);
                g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
                g.drawImage(src, 0, 0, dstW, dstH, null);
            } finally {
                g.dispose();
            }
            ByteArrayOutputStream baos = new ByteArrayOutputStream();
            Iterator<ImageWriter> writers = ImageIO.getImageWritersByFormatName("jpg");
            if (writers.hasNext()) {
                ImageWriter writer = writers.next();
                try (ImageOutputStream ios = ImageIO.createImageOutputStream(baos)) {
                    writer.setOutput(ios);
                    ImageWriteParam param = writer.getDefaultWriteParam();
                    if (param.canWriteCompressed()) {
                        param.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
                        param.setCompressionQuality(quality);
                    }
                    writer.write(null, new IIOImage(rgb, null, null), param);
                } finally {
                    writer.dispose();
                }
            } else {
                ImageIO.write(rgb, "jpg", baos);
            }
            byte[] out = baos.toByteArray();
            return (out.length >= MIN_THUMB_IMAGE_BYTES && (dstW < w || out.length < rawBytes.length))
                    ? out
                    : rawBytes;
        } catch (Exception e) {
            return rawBytes;
        }
    }

    private void cleanupOldPrefixedFiles(Path targetDir, String safePrefix, String keepFull, String keepThumb) {
        if (!Files.isDirectory(targetDir)) return;
        try (var stream = Files.list(targetDir)) {
            stream.filter(Files::isRegularFile).forEach(p -> {
                String name = p.getFileName().toString();
                if (!name.equals(keepFull) && !name.equals(keepThumb)
                        && (name.startsWith(safePrefix + "-") || name.startsWith(safePrefix + ".")
                        || name.startsWith("thumb-" + safePrefix + "-") || name.startsWith("thumb-" + safePrefix + "."))) {
                    try {
                        Files.deleteIfExists(p);
                    } catch (Exception ignored) {}
                }
            });
        } catch (Exception ignored) {}
    }

    private static String extToMime(String ext) {
        return switch (ext) {
            case ".png" -> "image/png";
            case ".webp" -> "image/webp";
            default -> "image/jpeg";
        };
    }

    private record ExternalImageRef(String downloadUrl, String pageUrl, String attribution, String license) { }

    private Optional<ExternalImageRef> searchWikipediaViRich(String dishName) throws Exception {
        String normalizedTitle = dishName.trim().replaceAll("\\s+", " ").replace(' ', '_');
        String encoded = URLEncoder.encode(normalizedTitle, StandardCharsets.UTF_8).replace("+", "%20");
        URI uri = URI.create(wikiViBaseUrl + encoded);
        if (!uriValidator.test(uri)) return Optional.empty();
        String body = sendGetJsonWithRedirects(uri, Duration.ofSeconds(4));
        if (body == null || body.isBlank()) return Optional.empty();
        JsonNode root = objectMapper.readTree(body);
        if (!"standard".equalsIgnoreCase(root.path("type").asText(""))) return Optional.empty();
        String summaryText = stripAccents(root.path("description").asText("") + " " + root.path("extract").asText("")).toLowerCase(Locale.ROOT);
        boolean looksLikeFood = false;
        for (String term : WIKI_VI_FOOD_TERMS) {
            if (summaryText.contains(term)) {
                looksLikeFood = true;
                break;
            }
        }
        if (!looksLikeFood) return Optional.empty();
        String orig = root.path("originalimage").path("source").asText("").trim();
        String thumb = root.path("thumbnail").path("source").asText("").trim();
        String chosen = !thumb.isEmpty() ? thumb : orig;
        if (chosen.isEmpty()) return Optional.empty();
        String pageUrl = root.path("content_urls").path("desktop").path("page").asText(uri.toString());
        return Optional.of(new ExternalImageRef(chosen, pageUrl, "Wikipedia Tiếng Việt", "CC BY-SA / Wikimedia"));
    }

    private List<ExternalImageRef> searchSerperCandidatesRich(String query) throws Exception {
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
        if (resp.statusCode() != 200 || resp.body() == null || resp.body().isBlank()) return List.of();
        JsonNode images = objectMapper.readTree(resp.body()).path("images");
        if (!images.isArray() || images.isEmpty()) return List.of();

        List<ExternalImageRef> list = new ArrayList<>();
        for (JsonNode item : images) {
            if (!isAcceptableSerperCandidate(item)) continue;
            String imageUrl = item.path("imageUrl").asText("").trim();
            String thumbUrl = item.path("thumbnailUrl").asText("").trim();
            String link = item.path("link").asText(imageUrl).trim();
            String domain = item.path("domain").asText("web").trim();
            String dl = !imageUrl.isEmpty() ? imageUrl : thumbUrl;
            if (!dl.isEmpty()) {
                list.add(new ExternalImageRef(
                        dl,
                        link,
                        "Nguồn ảnh web (" + domain + ")",
                        "Kiểm duyệt AI Vision • Nguồn gốc: " + domain
                ));
            }
            if (list.size() >= 4) break;
        }
        return list;
    }

    private List<ExternalImageRef> searchWikimediaCandidatesRich(String query) throws Exception {
        List<String> coreTokens = extractCoreTokens(query);
        if (coreTokens.isEmpty()) return List.of();
        String cleanSearch = String.join(" ", coreTokens);
        String encoded = URLEncoder.encode(cleanSearch + " filetype:bitmap", StandardCharsets.UTF_8);
        String url = "https://commons.wikimedia.org/w/api.php?action=query&generator=search&gsrsearch="
                + encoded
                + "&gsrnamespace=6&gsrlimit=6&prop=imageinfo&iiprop=url%7Cmime%7Cextmetadata&iiurlwidth=800&format=json";

        URI wikiUri = URI.create(url);
        if (!uriValidator.test(wikiUri)) return List.of();

        HttpRequest req = HttpRequest.newBuilder()
                .uri(wikiUri)
                .timeout(Duration.ofSeconds(4))
                .header("User-Agent", BOT_USER_AGENT)
                .GET()
                .build();
        HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
        if (resp.statusCode() != 200 || resp.body() == null || resp.body().isBlank()) return List.of();

        JsonNode pages = objectMapper.readTree(resp.body()).path("query").path("pages");
        if (!pages.isObject()) return List.of();

        int requiredHits = coreTokens.size() >= 2 ? 2 : 1;
        List<Map.Entry<Integer, ExternalImageRef>> ranked = new ArrayList<>();
        Iterator<JsonNode> it = pages.elements();
        while (it.hasNext()) {
            JsonNode page = it.next();
            String title = stripAccents(page.path("title").asText("")).toLowerCase(Locale.ROOT);
            JsonNode infoArr = page.path("imageinfo");
            if (!infoArr.isArray() || infoArr.isEmpty()) continue;
            JsonNode info = infoArr.get(0);
            String mime = info.path("mime").asText("").toLowerCase(Locale.ROOT);
            String thumb = info.path("thumburl").asText("");
            String orig = info.path("url").asText("");
            String dl = !thumb.isEmpty() ? thumb : orig;
            if (dl.isEmpty() || !(mime.equals("image/jpeg") || mime.equals("image/png") || mime.equals("image/webp"))) {
                continue;
            }
            boolean nonFood = false;
            for (String bad : NON_FOOD_WORDS) {
                if (title.contains(bad)) {
                    nonFood = true;
                    break;
                }
            }
            if (nonFood) continue;
            int hits = 0;
            for (String tok : coreTokens) {
                if (title.contains(tok)) hits++;
            }
            if (hits >= requiredHits) {
                String descUrl = info.path("descriptionurl").asText(dl);
                JsonNode meta = info.path("extmetadata");
                String license = meta.path("LicenseShortName").path("value").asText("Wikimedia Commons CC/PD")
                        .replaceAll("<[^>]+>", "").trim();
                String artist = meta.path("Artist").path("value").asText("Wikimedia Commons contributor")
                        .replaceAll("<[^>]+>", "").trim();
                if (artist.length() > 80) artist = artist.substring(0, 80);
                ranked.add(Map.entry(hits, new ExternalImageRef(dl, descUrl, artist, license)));
            }
        }
        ranked.sort((a, b) -> Integer.compare(b.getKey(), a.getKey()));
        return ranked.stream().limit(3).map(Map.Entry::getValue).toList();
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

    public String resolveOrFetchIngredientPhoto(String ingredientName, String category, boolean allowRemoteFetch) {
        String cleanName = ingredientName != null ? ingredientName.trim() : "";
        if (cleanName.isEmpty()) return null;

        Path dir = resolveIngredientUploadDir();
        String slug = dishSlug(cleanName);

        Optional<String> cachedExact = findCachedIngredientUrl(dir, "ing-" + slug);
        if (cachedExact.isPresent()) {
            return cachedExact.get();
        }

        String catLower = category != null ? category.toLowerCase(Locale.ROOT) : "";
        boolean isLeftover = catLower.contains("thức ăn thừa") || catLower.contains("đồ ăn thừa");

        String canonicalKey = isLeftover ? null : canonicalIngredientSeedKey(cleanName);
        if (canonicalKey != null) {
            Optional<String> seededCanonical = findCachedIngredientUrl(dir, "ing-" + canonicalKey);
            if (seededCanonical.isPresent()) {
                return seededCanonical.get();
            }
        }

        if (!allowRemoteFetch || serperApiKey.isEmpty()) {
            return null;
        }
        try {
            String query = isLeftover
                    ? cleanName + " món ăn"
                    : cleanName + (category != null && !category.isBlank() ? " tươi nguyên liệu" : " nguyên liệu nấu ăn");
            Optional<byte[]> bytesOpt = fetchSerperImageBytes(query, null);
            if (bytesOpt.isPresent()) {
                StoredImageFiles stored = saveIngredientImagePair("ing-" + slug, bytesOpt.get(), false);
                log.info("Saved real ingredient photo for '{}' -> {}", cleanName, stored.thumbnailUrl());
                return stored.thumbnailUrl();
            }
        } catch (Exception e) {
            log.debug("Ingredient photo fetch skipped for '{}': {}", cleanName, e.getMessage());
        }
        return null;
    }

    /**
     * Tìm hoặc cache nội bộ ảnh sản phẩm đóng gói chính xác theo mã vạch (từ cache đĩa, URL OpenFoodFacts,
     * hoặc Serper Google Images theo đúng mã vạch + thương hiệu + tên sản phẩm).
     */
    public Optional<String> resolveOrFetchBarcodeProductPhoto(
            String barcode,
            String productName,
            String brand,
            String existingImageUrl
    ) {
        String digits = barcode != null ? barcode.replaceAll("[^0-9]", "").trim() : "";
        if (digits.isEmpty()) return Optional.empty();

        Path dir = resolveIngredientUploadDir();
        String filePrefix = "barcode-" + digits;
        Optional<String> cached = findCachedIngredientUrl(dir, filePrefix);
        if (cached.isPresent()) {
            return cached;
        }

        if (existingImageUrl != null && !existingImageUrl.isBlank()) {
            String trimmedUrl = existingImageUrl.trim();
            if (trimmedUrl.startsWith("/api/fridge/images/")) {
                String fname = trimmedUrl.substring("/api/fridge/images/".length());
                if (resolveIngredientImage(fname).isPresent()) {
                    return Optional.of(trimmedUrl);
                }
            } else if (trimmedUrl.startsWith("http://") || trimmedUrl.startsWith("https://")) {
                try {
                    Optional<byte[]> bytesOpt = downloadImageBytes(trimmedUrl, MIN_THUMB_IMAGE_BYTES, BROWSER_USER_AGENT);
                    if (bytesOpt.isPresent() && detectImageExtension(bytesOpt.get()) != null) {
                        StoredImageFiles stored = saveIngredientImagePair(filePrefix, bytesOpt.get(), false);
                        log.info("Cached verified product photo for barcode {} -> {}", digits, stored.thumbnailUrl());
                        return Optional.of(stored.thumbnailUrl());
                    }
                } catch (Exception e) {
                    log.debug("Caching existing barcode photo skipped for {}: {}", digits, e.getMessage());
                }
            }
        }

        if (serperApiKey.isEmpty()) {
            return Optional.empty();
        }
        String cleanName = productName != null ? productName.trim() : "";
        String cleanBrand = brand != null ? brand.trim() : "";
        List<String> queries = new ArrayList<>();
        if (!cleanName.isEmpty()) {
            String joined = (!cleanBrand.isEmpty() && !cleanName.toLowerCase(Locale.ROOT).contains(cleanBrand.toLowerCase(Locale.ROOT)))
                    ? (cleanBrand + " " + cleanName)
                    : cleanName;
            queries.add("\"" + digits + "\" " + joined);
            queries.add(joined);
        } else {
            queries.add("\"" + digits + "\" sản phẩm");
            queries.add(digits);
        }

        for (String q : queries) {
            try {
                Optional<byte[]> bytesOpt = fetchSerperPackagedProductImageBytes(q, digits, cleanName, cleanBrand);
                if (bytesOpt.isPresent()) {
                    StoredImageFiles stored = saveIngredientImagePair(filePrefix, bytesOpt.get(), false);
                    log.info("Resolved accurate Serper product photo for barcode {} ('{}') -> {}",
                            digits, q, stored.thumbnailUrl());
                    return Optional.of(stored.thumbnailUrl());
                }
            } catch (Exception e) {
                log.debug("Serper barcode photo search skipped for '{}' ({}): {}", digits, q, e.getMessage());
            }
        }
        return Optional.empty();
    }

    /**
     * Tra cứu Google Web Search (Serper /search) theo mã vạch EAN/UPC để nhận diện tên sản phẩm & thương hiệu VN.
     */
    public List<WebSearchHit> searchWebForBarcode(String barcode) {
        String digits = barcode != null ? barcode.replaceAll("[^0-9]", "").trim() : "";
        if (digits.length() < 6 || serperApiKey.isEmpty()) {
            return List.of();
        }
        List<WebSearchHit> hits = new ArrayList<>();
        Set<String> seenLinks = new HashSet<>();
        for (String query : List.of("\"" + digits + "\"", digits + " sản phẩm")) {
            try {
                executeSerperWebQuery(query, hits, seenLinks);
            } catch (Exception e) {
                log.debug("Serper web search skipped for barcode {} ('{}'): {}", digits, query, e.getMessage());
            }
            if (hits.size() >= 2) {
                break;
            }
        }
        return hits;
    }

    private void executeSerperWebQuery(
            String query,
            List<WebSearchHit> out,
            Set<String> seenLinks
    ) throws Exception {
        String searchEndpoint = resolveSerperSearchUrl();
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("q", query);
        payload.put("gl", "vn");
        payload.put("hl", "vi");
        payload.put("num", 8);

        HttpRequest req = HttpRequest.newBuilder()
                .uri(URI.create(searchEndpoint))
                .timeout(serperTimeout)
                .header("X-API-KEY", serperApiKey)
                .header("Content-Type", "application/json")
                .header("Accept", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(objectMapper.writeValueAsString(payload), StandardCharsets.UTF_8))
                .build();

        HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        if (resp.statusCode() != 200 || resp.body() == null || resp.body().isBlank()) {
            return;
        }
        JsonNode root = objectMapper.readTree(resp.body());
        JsonNode kg = root.path("knowledgeGraph");
        if (kg.isObject()) {
            String kgTitle = kg.path("title").asText("").trim();
            String kgDesc = kg.path("description").asText("").trim();
            String kgLink = kg.path("website").asText("google-knowledge-graph").trim();
            if (!kgTitle.isEmpty() && seenLinks.add(kgLink)) {
                out.add(new WebSearchHit(kgTitle, kgLink, kgDesc));
            }
        }
        JsonNode organic = root.path("organic");
        if (!organic.isArray()) return;
        for (JsonNode node : organic) {
            String title = node.path("title").asText("").trim();
            String link = node.path("link").asText("").trim();
            String snippet = node.path("snippet").asText("").trim();
            if (title.isEmpty() && snippet.isEmpty()) continue;
            String key = link.isEmpty() ? title : link;
            if (!seenLinks.add(key)) continue;
            out.add(new WebSearchHit(title, link, snippet));
            if (out.size() >= 8) break;
        }
    }

    String resolveSerperSearchUrl() {
        if (serperUrl.endsWith("/images")) {
            return serperUrl.substring(0, serperUrl.length() - "/images".length()) + "/search";
        }
        return "https://google.serper.dev/search";
    }

    private Optional<byte[]> fetchSerperPackagedProductImageBytes(
            String query,
            String digits,
            String productName,
            String brand
    ) throws Exception {
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("q", query);
        payload.put("gl", "vn");
        payload.put("hl", "vi");
        payload.put("num", 10);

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
            return Optional.empty();
        }
        JsonNode images = objectMapper.readTree(resp.body()).path("images");
        if (!images.isArray() || images.isEmpty()) return Optional.empty();

        boolean unknownName = productName == null || productName.isBlank();
        String normName = stripAccents(productName == null ? "" : productName).toLowerCase(Locale.ROOT);
        String normBrand = stripAccents(brand == null ? "" : brand).toLowerCase(Locale.ROOT);
        List<String> nameTokens = extractProductMatchTokens(normName);
        boolean wantsMultiPack = normName.contains("thung") || normName.contains("loc") || normName.contains("combo");

        List<Map.Entry<Integer, JsonNode>> ranked = new ArrayList<>();
        for (JsonNode item : images) {
            if (!isAcceptableSerperCandidate(item, true)) continue;
            String title = item.path("title").asText("");
            String link = item.path("link").asText("");
            String img = item.path("imageUrl").asText("");
            String domain = item.path("domain").asText("").toLowerCase(Locale.ROOT);
            boolean hasDigits = !digits.isEmpty()
                    && (title.contains(digits) || link.contains(digits) || img.contains(digits));
            if (unknownName && !hasDigits) {
                continue;
            }

            int score = 0;
            if (hasDigits) score += 15;
            String normHaystack = stripAccents(title + " " + link).toLowerCase(Locale.ROOT);
            if (!normBrand.isEmpty() && normHaystack.contains(normBrand)) {
                score += 6;
            }
            for (String tok : nameTokens) {
                if (normHaystack.contains(tok)) score += 4;
            }
            String hostCheck = domain + " " + img.toLowerCase(Locale.ROOT);
            for (String trusted : TRUSTED_PACKAGED_PRODUCT_DOMAINS) {
                if (hostCheck.contains(trusted)) {
                    score += 5;
                    break;
                }
            }
            if (!wantsMultiPack && (normHaystack.contains("thung ") || normHaystack.contains("combo ")
                    || normHaystack.contains("gia si"))) {
                score -= 6;
            }
            if ((normHaystack.contains("ma vach") || normHaystack.contains("barcode")
                    || normHaystack.contains("check digit")) && !hasDigits) {
                score -= 10;
            }
            ranked.add(Map.entry(score, item));
        }

        ranked.sort((a, b) -> Integer.compare(b.getKey(), a.getKey()));
        int attempts = 0;
        for (Map.Entry<Integer, JsonNode> entry : ranked) {
            if (attempts >= 4) break;
            JsonNode item = entry.getValue();
            String imageUrl = item.path("imageUrl").asText("").trim();
            String thumbUrl = item.path("thumbnailUrl").asText("").trim();
            String target = !imageUrl.isEmpty() ? imageUrl : thumbUrl;
            if (target.isEmpty()) continue;
            attempts++;
            try {
                Optional<byte[]> bytes = downloadImageBytes(target, MIN_THUMB_IMAGE_BYTES, BROWSER_USER_AGENT);
                if (bytes.isPresent() && detectImageExtension(bytes.get()) != null) {
                    return bytes;
                }
            } catch (Exception ignored) { }
        }
        return Optional.empty();
    }

    private static List<String> extractProductMatchTokens(String normName) {
        if (normName == null || normName.isBlank()) return List.of();
        String[] parts = normName.split("[^a-z0-9]+");
        List<String> out = new ArrayList<>();
        for (String p : parts) {
            if (p.length() >= 2 || (!p.isEmpty() && Character.isDigit(p.charAt(0)))) {
                out.add(p);
            }
        }
        return out;
    }

    private Optional<String> findCachedIngredientUrl(Path dir, String prefix) {
        if (!Files.isDirectory(dir)) return Optional.empty();
        for (String candidatePrefix : List.of("thumb-" + prefix, prefix)) {
            for (String ext : CACHE_EXTENSIONS) {
                String filename = candidatePrefix + ext;
                Path file = dir.resolve(filename).normalize();
                try {
                    if (file.startsWith(dir)
                            && Files.isRegularFile(file)
                            && Files.size(file) >= MIN_THUMB_IMAGE_BYTES) {
                        return Optional.of("/api/fridge/images/" + filename);
                    }
                } catch (Exception ignored) { }
            }
        }
        return Optional.empty();
    }

    private Optional<byte[]> fetchSerperImageBytes(String query, String requiredBarcodeDigits) throws Exception {
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("q", query);
        payload.put("gl", "vn");
        payload.put("hl", "vi");
        payload.put("num", requiredBarcodeDigits != null ? 8 : 6);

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
            return Optional.empty();
        }
        JsonNode images = objectMapper.readTree(resp.body()).path("images");
        if (!images.isArray() || images.isEmpty()) return Optional.empty();

        int attempts = 0;
        for (JsonNode item : images) {
            if (attempts >= 3) break;
            if (!isAcceptableSerperCandidate(item)) continue;
            if (requiredBarcodeDigits != null && !requiredBarcodeDigits.isEmpty()) {
                String title = item.path("title").asText("");
                String link = item.path("link").asText("");
                String img = item.path("imageUrl").asText("");
                if (!title.contains(requiredBarcodeDigits)
                        && !link.contains(requiredBarcodeDigits)
                        && !img.contains(requiredBarcodeDigits)) {
                    continue;
                }
            }
            String imageUrl = item.path("imageUrl").asText("").trim();
            if (imageUrl.isEmpty()) continue;
            attempts++;
            try {
                Optional<byte[]> bytes = downloadImageBytes(imageUrl, MIN_FULL_IMAGE_BYTES, BROWSER_USER_AGENT);
                if (bytes.isPresent() && detectImageExtension(bytes.get()) != null) {
                    return bytes;
                }
            } catch (Exception ignored) { }
        }
        return Optional.empty();
    }

    static String canonicalIngredientSeedKey(String rawName) {
        if (rawName == null || rawName.isBlank()) return null;
        String rawLower = rawName.toLowerCase(Locale.ROOT).trim();
        String n = stripAccents(rawLower);
        if (n.contains("ca chua bi")) return "ca-chua-bi";
        if (rawLower.contains("cà chua") || n.contains("ca chua")) return "ca-chua";
        if (n.contains("bong cai") || n.contains("sup lo")) return "bong-cai-xanh";
        if (n.contains("xa lach") || n.contains("rau diep")) return "xa-lach";
        if (n.contains("cu cai do") || n.contains("radish")) return "cu-cai-do";
        if (n.contains("ca rot")) return "ca-rot";
        if (n.contains("dua leo") || n.contains("dua chuot")) return "dua-leo";
        if (n.contains("ot chuong")) return "ot-chuong";
        if (rawLower.contains("ớt ") || rawLower.equals("ớt")) return "ot-do";
        if (n.contains("nuoc ep cam") || n.contains("nuoc cam")) return "nuoc-cam";
        if (rawLower.equals("cam") || rawLower.contains("quả cam") || rawLower.contains("cam ")) return "cam";
        if (rawLower.contains("táo") || rawLower.equals("táo")) return "tao";
        if (n.contains("viet quat")) return "viet-quat";
        if (rawLower.equals("nho") || rawLower.contains("nho ")) return "nho-xanh";
        if (rawLower.contains("dâu")) return "dau-tay";
        if (n.contains("hat kho") || n.contains("hanh nhan") || n.contains("hat dieu") || n.contains("oc cho")) return "hat-kho";
        if (rawLower.contains("mứt") || rawLower.contains("sốt đỏ") || n.contains("sot do")) return "mut-sot-do";
        if (rawLower.contains("xốt") || rawLower.contains("gia vị") || n.contains("xot hoac gia vi")) return "xot-gia-vi";
        if (n.contains("sua tuoi") || rawLower.contains("sữa")) return "sua-tuoi";
        if (rawLower.contains("trứng") || n.contains("trung ga")) return "trung-ga";
        if (n.contains("ca hoi") || rawLower.startsWith("cá ")) return "ca-tuoi";
        if (n.contains("thit heo") || n.contains("thit lon")) return "thit-heo";
        if (n.contains("thit bo")) return "thit-bo";
        if (n.contains("thit ga") || n.contains("uc ga")) return "thit-ga";
        if (n.contains("rau thom") || n.contains("rau mui") || rawLower.contains("ngò")) return "rau-thom";
        if (n.contains("rau muong")) return "rau-muong";
        if (n.contains("rau cai") || n.contains("cai thia") || n.contains("cai ngot")) return "rau-cai";
        if ((rawLower.contains("nấm") || n.startsWith("nam ")) && !n.contains("nuoc mam")) return "nam";
        if (n.contains("chuoi")) return "chuoi";
        if (rawLower.contains("tôm")) return "tom-tuoi";
        if (rawLower.contains("hành") && !n.contains("chanh")) return "hanh";
        if (rawLower.contains("tỏi")) return "toi";
        if (rawLower.contains("gừng")) return "gung";
        if (n.contains("khoai")) return "khoai-tay";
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
        return isAcceptableSerperCandidate(item, false);
    }

    public static boolean isAcceptableSerperCandidate(JsonNode item, boolean packagedProductMode) {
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
        for (String blocked : BLOCKED_WATERMARK_SOCIAL_DOMAINS) {
            if (hostCheck.contains(blocked)) return false;
        }
        if (!packagedProductMode) {
            for (String blocked : BLOCKED_ECOMMERCE_DISH_DOMAINS) {
                if (hostCheck.contains(blocked)) return false;
            }
        }
        String title = stripAccents(item.path("title").asText("")).toLowerCase(Locale.ROOT);
        List<String> badTerms = packagedProductMode ? PACKAGED_BAD_TITLE_TERMS : SERPER_BAD_TITLE_TERMS;
        for (String bad : badTerms) {
            if (title.contains(bad)) return false;
        }
        int w = item.path("imageWidth").asInt(0);
        int h = item.path("imageHeight").asInt(0);
        if (w > 0 && h > 0) {
            int minW = packagedProductMode ? 220 : 260;
            if (w < minW || h < 180) return false;
            double ratio = (double) w / (double) h;
            if (ratio > 2.8 || ratio < 0.42) return false;
        }
        return true;
    }

    private Optional<String> searchWikipediaViThumbnail(String dishName) throws Exception {
        String normalizedTitle = dishName.trim().replaceAll("\\s+", " ").replace(' ', '_');
        String encoded = URLEncoder.encode(normalizedTitle, StandardCharsets.UTF_8).replace("+", "%20");
        URI uri = URI.create(wikiViBaseUrl + encoded);
        if (!uriValidator.test(uri)) return Optional.empty();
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
            byte[] bytes;
            try (InputStream bodyStream = imgResp.body()) {
                if (status >= 300 && status < 400) {
                    Optional<String> location = imgResp.headers().firstValue("Location");
                    if (location.isEmpty() || hop == MAX_REDIRECTS) return null;
                    URI next = current.resolve(location.get().trim());
                    if (!uriValidator.test(next)) return null;
                    current = next;
                    continue;
                }

                if (status < 200 || status >= 300 || bodyStream == null) {
                    return null;
                }

                String contentType = imgResp.headers().firstValue("Content-Type").orElse("").toLowerCase(Locale.ROOT);
                if (!contentType.isEmpty()
                        && (contentType.contains("text/html") || contentType.contains("svg") || contentType.contains("gif"))) {
                    return null;
                }

                bytes = readBoundedBytes(bodyStream, MAX_IMAGE_BYTES);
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
        return resolveStoredImageInDir(uploadDir, filename);
    }

    public Optional<Path> resolveLessonImage(String filename) {
        return resolveStoredImageInDir(resolveLessonUploadDir(), filename);
    }

    public Optional<Path> resolveStoredImageInDir(Path targetDir, String filename) {
        if (filename == null || filename.isBlank() || filename.contains("..") || filename.contains("/") || filename.contains("\\")) {
            return Optional.empty();
        }
        Path normalizedDir = targetDir.toAbsolutePath().normalize();
        Path file = normalizedDir.resolve(filename).normalize();
        if (!file.startsWith(normalizedDir) || !Files.exists(file) || !Files.isRegularFile(file)) {
            return Optional.empty();
        }
        return Optional.of(file);
    }

    public static String resolveImageContentType(Path file, String filename) {
        String lower = filename != null ? filename.toLowerCase(Locale.ROOT) : "";
        if (lower.endsWith(".webp")) return "image/webp";
        if (lower.endsWith(".png")) return "image/png";
        if (lower.endsWith(".jpg") || lower.endsWith(".jpeg")) return "image/jpeg";
        try {
            String probed = Files.probeContentType(file);
            if (probed != null && !probed.isBlank()) return probed;
        } catch (Exception ignored) { }
        return "image/jpeg";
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

        URI wikiUri = URI.create(url);
        if (!uriValidator.test(wikiUri)) return Optional.empty();

        HttpRequest req = HttpRequest.newBuilder()
                .uri(wikiUri)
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

    public static String stripAccents(String raw) {
        if (raw == null || raw.isEmpty()) return "";
        String decomposed = Normalizer.normalize(raw, Normalizer.Form.NFD);
        return DIACRITICS.matcher(decomposed).replaceAll("")
                .replace('đ', 'd')
                .replace('Đ', 'D');
    }

    public static String dishSlug(String raw) {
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
