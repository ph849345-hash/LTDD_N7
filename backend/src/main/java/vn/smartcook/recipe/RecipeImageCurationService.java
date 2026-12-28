package vn.smartcook.recipe;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDateTime;
import java.util.*;
import java.util.concurrent.*;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.common.GeminiVisionService.GeneratedDishImage;
import vn.smartcook.common.GeminiVisionService.VisionImageAuditResult;

/**
 * Hệ thống kiểm duyệt, lưu trữ và tái sử dụng hình ảnh món ăn thông minh SmartCook:
 * 1) Ưu tiên ảnh VERIFIED có sẵn (có kiểm tra file thực tế & chống trùng lặp giữa các món).
 * 2) Tìm ảnh thực tế từ nguồn ngoài + kiểm tra bắt buộc bằng AI Vision.
 * 3) Dự phòng AI tạo ảnh minh họa (khi được cấu hình & tìm kiếm không đạt), luôn đánh dấu AI_GENERATED.
 * 4) Nếu vẫn không đạt chuẩn -> giữ trạng thái PENDING/null để UI hiện placeholder "Chưa có hình ảnh xác thực".
 */
@Service
public class RecipeImageCurationService {
    private static final Logger log = LoggerFactory.getLogger(RecipeImageCurationService.class);
    public static final String STATUS_PENDING = "PENDING";
    public static final String STATUS_VERIFIED = "VERIFIED";
    public static final String STATUS_REJECTED = "REJECTED";
    public static final String STATUS_EXPIRED = "EXPIRED";
    public static final String STATUS_BROKEN = "BROKEN";

    public static final String TYPE_VERIFIED_ASSET = "VERIFIED_ASSET";
    public static final String TYPE_REAL_PHOTO = "REAL_PHOTO";
    public static final String TYPE_USER_UPLOAD = "USER_UPLOAD";
    public static final String TYPE_AI_GENERATED = "AI_GENERATED";

    private static final double MIN_SEARCH_VISION_CONFIDENCE = 0.70;
    private static final double MIN_AI_GEN_VISION_CONFIDENCE = 0.65;
    private static final long NEGATIVE_CACHE_TTL_MS = 5 * 60 * 1000L;
    private static final List<String> ACTIVE_STATUSES = List.of(STATUS_VERIFIED, STATUS_PENDING);

    private final Map<UUID, CompletableFuture<CurationResult>> inFlightCurations = new ConcurrentHashMap<>();
    private final Map<UUID, Long> failedCooldownUntil = new ConcurrentHashMap<>();
    private final ExecutorService curationExecutor = Executors.newFixedThreadPool(3, r -> {
        Thread t = new Thread(r, "smartcook-img-curator");
        t.setDaemon(true);
        return t;
    });

    private static final Set<String> PANTRY_SEASONINGS = Set.of(
            "muối", "đường", "tiêu", "tiêu xay", "nước mắm", "dầu ăn",
            "hạt nêm", "bột ngọt", "nước lọc", "nước"
    );

    private final CongThucRepository recipeRepo;
    private final AnhCongThucRepository imageRepo;
    private final RecipeImageService imageService;
    private final GeminiVisionService visionService;

    public RecipeImageCurationService(
            CongThucRepository recipeRepo,
            AnhCongThucRepository imageRepo,
            RecipeImageService imageService,
            GeminiVisionService visionService
    ) {
        this.recipeRepo = recipeRepo;
        this.imageRepo = imageRepo;
        this.imageService = imageService;
        this.visionService = visionService;
    }

    public record CurationResult(
            UUID recipeId,
            String dishName,
            String verificationStatus,
            String imageType,
            String imageUrl,
            String thumbnailUrl,
            String imageSource,
            String licenseInformation,
            boolean newlyFetched,
            boolean aiGeneratedImage,
            int rejectedCandidates,
            String note
    ) { }

    /**
     * Đảm bảo ảnh đại diện của công thức được kiểm tra tồn tại & chống trùng lặp trước khi trả ra API.
     */
    @Transactional
    public int detectAndMarkBrokenImages() {
        int brokenCount = 0;
        List<AnhCongThuc> primaries = imageRepo.findByVerificationStatus(STATUS_VERIFIED);
        Set<String> recipeFiles = imageService.listAccessibleFilesForPrefix("/api/recipes/images/");
        Set<String> lessonFiles = imageService.listAccessibleFilesForPrefix("/api/learning/images/");
        Set<String> fridgeFiles = imageService.listAccessibleFilesForPrefix("/api/fridge/images/");
        boolean canUseFastSet = !recipeFiles.isEmpty() || !lessonFiles.isEmpty() || !fridgeFiles.isEmpty();

        for (AnhCongThuc img : primaries) {
            String url = img.getImageUrl();
            boolean isUpload = url != null && url.startsWith("/api/recipes/images/");
            boolean accessible = !isUpload || (canUseFastSet
                    ? imageService.isLocalUploadAccessibleFast(url, recipeFiles, lessonFiles, fridgeFiles)
                    : imageService.isLocalUploadAccessible(url));
            if (isUpload && !accessible && url != null) {
                img.setVerificationStatus(STATUS_BROKEN);
                img.setPrimary(false);
                img.setMismatchReasons("Tệp ảnh trên máy chủ đã bị xóa hoặc không truy cập được.");
                imageRepo.save(img);
                brokenCount++;

                recipeRepo.findById(img.getRecipeId()).ifPresent(recipe -> {
                    if (url.equals(recipe.getImageUrl())) {
                        recipe.setImageUrl(null);
                        recipe.setThumbnailUrl(null);
                        recipe.setImageType(null);
                        recipe.setVerificationStatus(STATUS_BROKEN);
                        recipe.setImageSource(null);
                        recipe.setLicenseInformation(null);
                        recipeRepo.save(recipe);
                    }
                });
            }
        }
        return brokenCount;
    }

    /**
     * Quy trình khép kín cho 1 công thức: Cache VERIFIED -> Search + Vision -> AI Gen + Vision -> Placeholder.
     * Không bọc @Transactional quanh các lời gọi HTTP ngoài để tránh giữ khóa DB lâu.
     * Chống gọi trùng cùng lúc (in-flight dedup) và tránh gọi lại liên tục khi vừa thất bại (negative cache 5 phút).
     */
    public CurationResult curateRecipeImage(CongThuc recipe, boolean forceRefresh, boolean allowAiGeneration) {
        if (recipe == null || recipe.getId() == null) {
            throw new IllegalArgumentException("Công thức không hợp lệ.");
        }
        UUID recipeId = recipe.getId();
        if (!forceRefresh) {
            Long cooldown = failedCooldownUntil.get(recipeId);
            if (cooldown != null && System.currentTimeMillis() < cooldown) {
                return new CurationResult(
                        recipeId, recipe.getName(), STATUS_PENDING, null, null, null, null, null,
                        false, false, 0,
                        "Tạm hoãn tìm ảnh lại trong vài phút để tránh quá tải — đang giữ placeholder an toàn."
                );
            }
        } else {
            failedCooldownUntil.remove(recipeId);
        }

        CompletableFuture<CurationResult> ownedFuture = new CompletableFuture<>();
        CompletableFuture<CurationResult> existingFlight = inFlightCurations.putIfAbsent(recipeId, ownedFuture);
        if (existingFlight != null) {
            try {
                return existingFlight.get(30, TimeUnit.SECONDS);
            } catch (Exception e) {
                return new CurationResult(
                        recipeId, recipe.getName(), STATUS_PENDING, null, null, null, null, null,
                        false, false, 0,
                        "Đang có tiến trình khác xử lý ảnh món này."
                );
            }
        }

        try {
            CurationResult res = executeCurateRecipeImage(recipe, forceRefresh, allowAiGeneration);
            if (STATUS_VERIFIED.equals(res.verificationStatus())) {
                failedCooldownUntil.remove(recipeId);
            } else if (!forceRefresh) {
                failedCooldownUntil.put(recipeId, System.currentTimeMillis() + NEGATIVE_CACHE_TTL_MS);
            }
            ownedFuture.complete(res);
            return res;
        } catch (Throwable t) {
            ownedFuture.completeExceptionally(t);
            if (t instanceof RuntimeException re) throw re;
            throw new RuntimeException(t);
        } finally {
            inFlightCurations.remove(recipeId, ownedFuture);
        }
    }

    private CurationResult executeCurateRecipeImage(CongThuc recipe, boolean forceRefresh, boolean allowAiGeneration) {
        List<String> mainIngredients = extractMainIngredients(recipe);
        String cookingMethod = inferCookingMethod(recipe);

        // 1. Kiểm tra ảnh VERIFIED hiện có trong SmartCook
        if (!forceRefresh) {
            Optional<AnhCongThuc> verifiedOpt = imageRepo
                    .findFirstByRecipeIdAndVerificationStatusAndIsPrimaryTrue(recipe.getId(), STATUS_VERIFIED);
            if (verifiedOpt.isPresent()) {
                AnhCongThuc existing = verifiedOpt.get();
                boolean uploadPath = existing.getImageUrl().startsWith("/api/recipes/images/");
                if (uploadPath && !imageService.isLocalUploadAccessible(existing.getImageUrl())) {
                    existing.setVerificationStatus(STATUS_BROKEN);
                    existing.setPrimary(false);
                    existing.setMismatchReasons("Ảnh cũ bị mất trên bộ nhớ lưu trữ.");
                    imageRepo.save(existing);
                } else if (!imageRepo.existsByImageUrlAndRecipeIdNotAndVerificationStatusIn(
                        existing.getImageUrl(), recipe.getId(), ACTIVE_STATUSES)) {
                    syncPrimaryToRecipe(recipe, existing);
                    return toResult(recipe, existing, false, 0, "Đang dùng ảnh đã xác minh trong SmartCook.");
                }
            }
        }

        // 2. Tìm kiếm ảnh bên ngoài + kiểm tra bằng AI Vision
        int rejectedCount = 0;
        String englishQuery = buildEnglishSearchHint(recipe.getName());
        List<RecipeImageService.ImageCandidate> candidates = imageService.collectExternalCandidates(
                recipe.getName(), englishQuery, mainIngredients, 5
        );

        for (RecipeImageService.ImageCandidate cand : candidates) {
            VisionImageAuditResult audit = visionService.verifyDishImage(
                    recipe.getName(),
                    recipe.getDescription(),
                    mainIngredients,
                    cookingMethod,
                    cand.bytes(),
                    cand.mimeType()
            );

            if (audit.available()) {
                if (!audit.isRelevant() || audit.confidence() < MIN_SEARCH_VISION_CONFIDENCE) {
                    rejectedCount++;
                    saveAuditHistoryRecord(
                            recipe.getId(),
                            clip(cand.sourceUrl() != null ? cand.sourceUrl() : "candidate-rejected", 500),
                            null,
                            null,
                            cand.imageSource(),
                            TYPE_REAL_PHOTO,
                            cand.sourceUrl(),
                            cand.attribution(),
                            cand.licenseInformation(),
                            STATUS_REJECTED,
                            audit,
                            false
                    );
                    continue;
                }

                // Đạt chuẩn AI Vision -> Lưu file nén + thumbnail + chống trùng URL
                try {
                    String prefix = "dish-" + RecipeImageService.dishSlug(recipe.getName()) + "-"
                            + recipe.getId().toString().substring(0, 6);
                    RecipeImageService.StoredImageFiles files = imageService.saveOptimizedImagePair(
                            prefix, cand.bytes(), true
                    );
                    if (imageRepo.existsByImageUrlAndRecipeIdNotAndVerificationStatusIn(
                            files.imageUrl(), recipe.getId(), ACTIVE_STATUSES)) {
                        continue;
                    }
                    clearPreviousPrimaryFlags(recipe.getId());
                    AnhCongThuc verified = saveAuditHistoryRecord(
                            recipe.getId(),
                            files.imageUrl(),
                            files.thumbnailUrl(),
                            files.storageKey(),
                            cand.imageSource(),
                            TYPE_REAL_PHOTO,
                            cand.sourceUrl(),
                            cand.attribution(),
                            cand.licenseInformation(),
                            STATUS_VERIFIED,
                            audit,
                            true
                    );
                    syncPrimaryToRecipe(recipe, verified);
                    return toResult(recipe, verified, true, rejectedCount,
                            "Đã tìm thấy ảnh thực tế và được AI Vision xác minh đúng món.");
                } catch (Exception e) {
                    log.warn("Failed saving verified external image for '{}': {}", recipe.getName(), e.getMessage());
                }
            } else {
                // Nếu AI Vision tạm thời không sẵn sàng, KHÔNG tự nâng ảnh web thành VERIFIED
                // (chỉ ghi nhận PENDING để tránh ảnh sai thành chính thức).
                rejectedCount++;
                saveAuditHistoryRecord(
                        recipe.getId(),
                        clip(cand.sourceUrl() != null ? cand.sourceUrl() : "candidate-pending", 500),
                        null,
                        null,
                        cand.imageSource(),
                        TYPE_REAL_PHOTO,
                        cand.sourceUrl(),
                        cand.attribution(),
                        cand.licenseInformation(),
                        STATUS_PENDING,
                        audit,
                        false
                );
                break;
            }
        }

        // 3. Dự phòng: Tái sử dụng ảnh AI đã từng tạo hợp lệ, hoặc gọi AI Image Gen mới nếu cho phép
        List<AnhCongThuc> existingHistory = imageRepo.findByRecipeIdOrderByIsPrimaryDescUpdatedAtDesc(recipe.getId());
        for (AnhCongThuc oldAi : existingHistory) {
            if (TYPE_AI_GENERATED.equals(oldAi.getImageType())
                    && STATUS_VERIFIED.equals(oldAi.getVerificationStatus())
                    && imageService.isLocalUploadAccessible(oldAi.getImageUrl())
                    && !forceRefresh) {
                clearPreviousPrimaryFlags(recipe.getId());
                oldAi.setPrimary(true);
                imageRepo.save(oldAi);
                syncPrimaryToRecipe(recipe, oldAi);
                return toResult(recipe, oldAi, false, rejectedCount, "Tái sử dụng ảnh minh họa AI đã lưu.");
            }
        }

        if (allowAiGeneration) {
            Optional<GeneratedDishImage> genOpt = visionService.generateDishIllustration(
                    recipe.getName(),
                    recipe.getDescription(),
                    mainIngredients,
                    cookingMethod,
                    inferPlatingHint(recipe)
            );
            if (genOpt.isPresent()) {
                GeneratedDishImage gen = genOpt.get();
                VisionImageAuditResult aiAudit = visionService.verifyDishImage(
                        recipe.getName(),
                        recipe.getDescription(),
                        mainIngredients,
                        cookingMethod,
                        gen.bytes(),
                        gen.mimeType()
                );
                try {
                    String prefix = "ai-" + RecipeImageService.dishSlug(recipe.getName()) + "-"
                            + recipe.getId().toString().substring(0, 6);
                    RecipeImageService.StoredImageFiles files = imageService.saveOptimizedImagePair(
                            prefix, gen.bytes(), true
                    );
                    boolean passedVision = aiAudit.available()
                            && aiAudit.isRelevant()
                            && aiAudit.confidence() >= MIN_AI_GEN_VISION_CONFIDENCE;

                    if (passedVision) {
                        clearPreviousPrimaryFlags(recipe.getId());
                        AnhCongThuc savedAi = saveAuditHistoryRecord(
                                recipe.getId(),
                                files.imageUrl(),
                                files.thumbnailUrl(),
                                files.storageKey(),
                                "GEMINI_IMAGE:" + gen.modelUsed(),
                                TYPE_AI_GENERATED,
                                null,
                                "Ảnh minh họa được tạo bằng AI SmartCook",
                                "AI Illustration (Không phải ảnh chụp thực tế)",
                                STATUS_VERIFIED,
                                aiAudit,
                                true
                        );
                        syncPrimaryToRecipe(recipe, savedAi);
                        return toResult(recipe, savedAi, true, rejectedCount,
                                "Đã tạo ảnh minh họa AI và qua bước kiểm tra AI Vision.");
                    }
                    saveAuditHistoryRecord(
                            recipe.getId(),
                            files.imageUrl(),
                            files.thumbnailUrl(),
                            files.storageKey(),
                            "GEMINI_IMAGE:" + gen.modelUsed(),
                            TYPE_AI_GENERATED,
                            null,
                            "Ảnh minh họa được tạo bằng AI SmartCook (chờ duyệt)",
                            "AI Illustration • Chưa đạt ngưỡng tự động duyệt",
                            aiAudit.available() ? STATUS_REJECTED : STATUS_PENDING,
                            aiAudit,
                            false
                    );
                } catch (Exception e) {
                    log.warn("Failed saving AI generated image for '{}': {}", recipe.getName(), e.getMessage());
                }
            }
        }

        // 4. Không có ảnh đáng tin cậy -> KHÔNG gắn ảnh sai, chuyển về placeholder
        recipe.setImageUrl(null);
        recipe.setThumbnailUrl(null);
        recipe.setImageType(null);
        recipe.setVerificationStatus(STATUS_PENDING);
        recipe.setImageSource(null);
        recipe.setLicenseInformation(null);
        recipeRepo.save(recipe);

        return new CurationResult(
                recipe.getId(), recipe.getName(), STATUS_PENDING, null, null, null, null, null,
                false, false, rejectedCount,
                "Chưa có hình ảnh đạt chuẩn xác minh — giữ trạng thái chờ (hiển thị placeholder an toàn)."
        );
    }

    /**
     * Tác giả công thức tải ảnh riêng lên -> nén + tạo thumbnail + kiểm tra bắt buộc bằng AI Vision.
     */
    @Transactional
    public CurationResult verifyAndSaveUploadedImage(
            CongThuc recipe,
            byte[] rawBytes,
            String declaredMimeType,
            String uploaderName
    ) throws Exception {
        if (rawBytes == null || rawBytes.length < 2048) {
            throw new IllegalArgumentException("Ảnh tải lên quá nhỏ hoặc rỗng.");
        }
        String ext = RecipeImageService.detectImageExtension(rawBytes);
        if (ext == null) {
            throw new IllegalArgumentException("Chỉ hỗ trợ ảnh định dạng JPG, PNG hoặc WEBP.");
        }

        List<String> mainIngs = extractMainIngredients(recipe);
        String method = inferCookingMethod(recipe);
        VisionImageAuditResult audit = visionService.verifyDishImage(
                recipe.getName(),
                recipe.getDescription(),
                mainIngs,
                method,
                rawBytes,
                declaredMimeType != null ? declaredMimeType : ("image/" + ext.substring(1))
        );

        String prefix = "user-" + RecipeImageService.dishSlug(recipe.getName()) + "-"
                + recipe.getId().toString().substring(0, 6);
        RecipeImageService.StoredImageFiles files = imageService.saveOptimizedImagePair(prefix, rawBytes, true);

        boolean approved = audit.available()
                && audit.isRelevant()
                && audit.confidence() >= MIN_SEARCH_VISION_CONFIDENCE;
        String finalStatus = approved
                ? STATUS_VERIFIED
                : (audit.available() ? STATUS_REJECTED : STATUS_PENDING);

        if (approved) {
            clearPreviousPrimaryFlags(recipe.getId());
        }
        AnhCongThuc saved = saveAuditHistoryRecord(
                recipe.getId(),
                files.imageUrl(),
                files.thumbnailUrl(),
                files.storageKey(),
                "USER_UPLOAD",
                TYPE_USER_UPLOAD,
                null,
                "Ảnh người dùng đăng: " + (uploaderName != null ? uploaderName : "Tác giả"),
                "User Uploaded Photo",
                finalStatus,
                audit,
                approved
        );
        if (approved) {
            syncPrimaryToRecipe(recipe, saved);
        }

        String note = approved
                ? "Ảnh tải lên khớp với món \"" + recipe.getName() + "\" và đã được xác minh."
                : (!audit.mismatchReasons().isEmpty()
                        ? "Ảnh chưa đạt kiểm duyệt Vision: " + String.join("; ", audit.mismatchReasons())
                        : "Ảnh đang chờ xác minh (chưa thể làm ảnh chính thức).");

        return toResult(recipe, saved, true, approved ? 0 : 1, note);
    }

    @Transactional
    public AnhCongThuc selectVerifiedImageAsPrimary(CongThuc recipe, UUID imageId) {
        AnhCongThuc target = imageRepo.findById(imageId)
                .filter(i -> i.getRecipeId().equals(recipe.getId()))
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy ảnh thuộc công thức này."));
        if (!STATUS_VERIFIED.equals(target.getVerificationStatus())) {
            throw new IllegalStateException("Chỉ ảnh đã được xác minh mới được đặt làm ảnh chính thức.");
        }
        if (target.getImageUrl().startsWith("/api/recipes/images/")
                && !imageService.isLocalUploadAccessible(target.getImageUrl())) {
            target.setVerificationStatus(STATUS_BROKEN);
            target.setPrimary(false);
            imageRepo.save(target);
            throw new IllegalStateException("Tệp ảnh này không còn tồn tại trên bộ nhớ.");
        }
        clearPreviousPrimaryFlags(recipe.getId());
        target.setPrimary(true);
        target = imageRepo.save(target);
        syncPrimaryToRecipe(recipe, target);
        return target;
    }

    @Transactional
    public void deleteSingleRecipeImage(CongThuc recipe, UUID imageId) {
        AnhCongThuc target = imageRepo.findById(imageId)
                .filter(i -> i.getRecipeId().equals(recipe.getId()))
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy ảnh cần xóa."));
        boolean wasPrimary = target.isPrimary();
        imageRepo.delete(target);

        if (wasPrimary) {
            List<AnhCongThuc> remaining = imageRepo.findByRecipeIdOrderByIsPrimaryDescUpdatedAtDesc(recipe.getId());
            Optional<AnhCongThuc> fallbackVerified = remaining.stream()
                    .filter(i -> STATUS_VERIFIED.equals(i.getVerificationStatus()))
                    .findFirst();
            if (fallbackVerified.isPresent()) {
                AnhCongThuc nextPrimary = fallbackVerified.get();
                nextPrimary.setPrimary(true);
                imageRepo.save(nextPrimary);
                syncPrimaryToRecipe(recipe, nextPrimary);
            } else {
                recipe.setImageUrl(null);
                recipe.setThumbnailUrl(null);
                recipe.setImageType(null);
                recipe.setVerificationStatus(STATUS_PENDING);
                recipe.setImageSource(null);
                recipe.setLicenseInformation(null);
                recipeRepo.save(recipe);
            }
        }
    }

    @Transactional
    public void deleteImagesForRecipe(UUID recipeId) {
        imageRepo.deleteByRecipeId(recipeId);
    }

    public List<CurationResult> curatePendingRecipes(int maxRecipes, boolean allowAiGeneration) {
        int cap = Math.max(1, Math.min(20, maxRecipes));
        detectAndMarkBrokenImages();
        List<CongThuc> pending = recipeRepo.findAll().stream()
                .filter(r -> !STATUS_VERIFIED.equalsIgnoreCase(r.getVerificationStatus())
                        || r.getImageUrl() == null
                        || r.getImageUrl().isBlank())
                .limit(cap)
                .toList();
        if (pending.isEmpty()) return List.of();
        if (pending.size() == 1) {
            return List.of(curateRecipeImage(pending.get(0), false, allowAiGeneration));
        }
        List<CompletableFuture<CurationResult>> futures = pending.stream()
                .map(r -> CompletableFuture.supplyAsync(
                        () -> curateRecipeImage(r, false, allowAiGeneration),
                        curationExecutor))
                .toList();
        List<CurationResult> results = new ArrayList<>(futures.size());
        for (CompletableFuture<CurationResult> f : futures) {
            try {
                results.add(f.get(45, TimeUnit.SECONDS));
            } catch (Exception ignored) { }
        }
        return results;
    }

    @Transactional(readOnly = true)
    public Map<String, Object> buildAuditReport() {
        List<CongThuc> recipes = recipeRepo.findAll();
        List<AnhCongThuc> allImages = imageRepo.findAll();
        Set<String> recipeFiles = imageService.listAccessibleFilesForPrefix("/api/recipes/images/");
        Set<String> lessonFiles = imageService.listAccessibleFilesForPrefix("/api/learning/images/");
        Set<String> fridgeFiles = imageService.listAccessibleFilesForPrefix("/api/fridge/images/");
        boolean canUseFastSet = !recipeFiles.isEmpty() || !lessonFiles.isEmpty() || !fridgeFiles.isEmpty();

        int verifiedRecipes = 0;
        int missingOrPendingRecipes = 0;
        int inaccessibleVerifiedFiles = 0;
        Map<String, List<String>> urlUsers = new LinkedHashMap<>();

        for (CongThuc r : recipes) {
            String url = r.getImageUrl();
            boolean isUpload = url != null && url.startsWith("/api/recipes/images/");
            boolean accessible = !isUpload || (canUseFastSet
                    ? imageService.isLocalUploadAccessibleFast(url, recipeFiles, lessonFiles, fridgeFiles)
                    : imageService.isLocalUploadAccessible(url));
            if (!accessible) {
                inaccessibleVerifiedFiles++;
            }
            if (STATUS_VERIFIED.equalsIgnoreCase(r.getVerificationStatus())
                    && url != null && !url.isBlank() && accessible) {
                verifiedRecipes++;
                urlUsers.computeIfAbsent(url, k -> new ArrayList<>()).add(r.getName());
            } else {
                missingOrPendingRecipes++;
            }
        }

        List<Map<String, Object>> duplicateUrls = urlUsers.entrySet().stream()
                .filter(e -> e.getValue().size() > 1)
                .map(e -> Map.<String, Object>of("imageUrl", e.getKey(), "dishes", e.getValue()))
                .toList();

        long realPhotos = allImages.stream().filter(i -> TYPE_REAL_PHOTO.equals(i.getImageType()) && STATUS_VERIFIED.equals(i.getVerificationStatus())).count();
        long verifiedAssets = allImages.stream().filter(i -> TYPE_VERIFIED_ASSET.equals(i.getImageType()) && STATUS_VERIFIED.equals(i.getVerificationStatus())).count();
        long aiGenerated = allImages.stream().filter(i -> TYPE_AI_GENERATED.equals(i.getImageType()) && STATUS_VERIFIED.equals(i.getVerificationStatus())).count();
        long userUploads = allImages.stream().filter(i -> TYPE_USER_UPLOAD.equals(i.getImageType()) && STATUS_VERIFIED.equals(i.getVerificationStatus())).count();
        long rejectedCount = allImages.stream().filter(i -> STATUS_REJECTED.equals(i.getVerificationStatus())).count();
        long brokenCount = allImages.stream().filter(i -> STATUS_BROKEN.equals(i.getVerificationStatus())).count() + inaccessibleVerifiedFiles;

        Map<String, Long> bySource = allImages.stream()
                .collect(Collectors.groupingBy(
                        i -> i.getImageSource() != null ? i.getImageSource() : "UNKNOWN",
                        Collectors.counting()
                ));

        Map<String, Object> report = new LinkedHashMap<>();
        report.put("totalRecipes", recipes.size());
        report.put("verifiedRecipes", verifiedRecipes);
        report.put("missingOrPendingRecipes", missingOrPendingRecipes);
        report.put("realPhotosVerified", realPhotos);
        report.put("verifiedAssets", verifiedAssets);
        report.put("aiGeneratedVerified", aiGenerated);
        report.put("userUploadsVerified", userUploads);
        report.put("rejectedCandidatesCount", rejectedCount);
        report.put("brokenImagesCount", brokenCount);
        report.put("duplicateVerifiedImageUrls", duplicateUrls);
        report.put("sourcesBreakdown", bySource);
        return report;
    }

    public List<Map<String, Object>> toImageDtoList(UUID recipeId) {
        return imageRepo.findByRecipeIdOrderByIsPrimaryDescUpdatedAtDesc(recipeId).stream()
                .map(this::toImageDto)
                .toList();
    }

    public Map<String, Object> toImageDto(AnhCongThuc img) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("imageId", img.getId().toString());
        m.put("recipeId", img.getRecipeId().toString());
        m.put("imageUrl", img.getImageUrl());
        m.put("thumbnailUrl", img.getThumbnailUrl());
        m.put("imageSource", img.getImageSource());
        m.put("imageType", img.getImageType());
        m.put("sourceUrl", img.getSourceUrl());
        m.put("attribution", img.getAttribution());
        m.put("licenseInformation", img.getLicenseInformation());
        m.put("verificationStatus", img.getVerificationStatus());
        m.put("visionConfidence", img.getVisionConfidence() != null ? img.getVisionConfidence().doubleValue() : null);
        m.put("detectedDish", img.getDetectedDish());
        m.put("detectedIngredients", img.getDetectedIngredients());
        m.put("mismatchReasons", img.getMismatchReasons());
        m.put("verifiedAt", img.getVerifiedAt() != null ? img.getVerifiedAt().toString() : null);
        m.put("isPrimary", img.isPrimary());
        m.put("isAiGeneratedImage", TYPE_AI_GENERATED.equals(img.getImageType()));
        return m;
    }

    private void clearPreviousPrimaryFlags(UUID recipeId) {
        List<AnhCongThuc> list = imageRepo.findByRecipeIdOrderByIsPrimaryDescUpdatedAtDesc(recipeId);
        for (AnhCongThuc item : list) {
            if (item.isPrimary()) {
                item.setPrimary(false);
                imageRepo.save(item);
            }
        }
    }

    private AnhCongThuc saveAuditHistoryRecord(
            UUID recipeId,
            String imageUrl,
            String thumbnailUrl,
            String storageKey,
            String imageSource,
            String imageType,
            String sourceUrl,
            String attribution,
            String licenseInfo,
            String status,
            VisionImageAuditResult audit,
            boolean isPrimary
    ) {
        AnhCongThuc rec = new AnhCongThuc();
        rec.setRecipeId(recipeId);
        rec.setImageUrl(clip(imageUrl, 500));
        rec.setThumbnailUrl(clip(thumbnailUrl, 500));
        rec.setStorageKey(clip(storageKey, 300));
        rec.setImageSource(clip(imageSource, 40));
        rec.setImageType(clip(imageType, 30));
        rec.setSourceUrl(clip(sourceUrl, 1000));
        rec.setAttribution(clip(attribution, 300));
        rec.setLicenseInformation(clip(licenseInfo, 300));
        rec.setVerificationStatus(status);
        rec.setPrimary(isPrimary);
        if (audit != null && audit.available()) {
            rec.setVisionConfidence(BigDecimal.valueOf(audit.confidence()).setScale(2, RoundingMode.HALF_UP));
            rec.setDetectedDish(clip(audit.detectedDish(), 255));
            rec.setDetectedIngredients(clip(String.join(", ", audit.detectedIngredients()), 1000));
            rec.setMismatchReasons(clip(String.join("; ", audit.mismatchReasons()), 1000));
        }
        if (STATUS_VERIFIED.equals(status)) {
            rec.setVerifiedAt(LocalDateTime.now());
        }
        return imageRepo.save(rec);
    }

    private void syncPrimaryToRecipe(CongThuc recipe, AnhCongThuc img) {
        recipe.setImageUrl(img.getImageUrl());
        recipe.setThumbnailUrl(img.getThumbnailUrl() != null ? img.getThumbnailUrl() : img.getImageUrl());
        recipe.setImageType(img.getImageType());
        recipe.setVerificationStatus(img.getVerificationStatus());
        recipe.setImageSource(img.getImageSource());
        recipe.setLicenseInformation(img.getLicenseInformation());
        recipeRepo.save(recipe);
    }

    private CurationResult toResult(
            CongThuc recipe,
            AnhCongThuc img,
            boolean newlyFetched,
            int rejectedCount,
            String note
    ) {
        return new CurationResult(
                recipe.getId(),
                recipe.getName(),
                img.getVerificationStatus(),
                img.getImageType(),
                img.getImageUrl(),
                img.getThumbnailUrl(),
                img.getImageSource(),
                img.getLicenseInformation(),
                newlyFetched,
                TYPE_AI_GENERATED.equals(img.getImageType()),
                rejectedCount,
                note
        );
    }

    private List<String> extractMainIngredients(CongThuc recipe) {
        if (recipe.getIngredients() == null) return List.of();
        return recipe.getIngredients().stream()
                .map(NguyenLieuCongThuc::getName)
                .filter(Objects::nonNull)
                .map(String::trim)
                .filter(n -> !n.isEmpty() && !PANTRY_SEASONINGS.contains(n.toLowerCase(Locale.ROOT)))
                .limit(5)
                .toList();
    }

    private String inferCookingMethod(CongThuc recipe) {
        String combined = RecipeImageService.stripAccents(
                (recipe.getName() + " " + recipe.getDescription()).toLowerCase(Locale.ROOT)
        );
        List<String> hints = new ArrayList<>();
        if (combined.contains("kho")) hints.add("kho đậm vị");
        if (combined.contains("chien") || combined.contains("ran")) hints.add("chiên vàng giòn");
        if (combined.contains("ap chao")) hints.add("áp chảo");
        if (combined.contains("sot ca chua")) hints.add("sốt cà chua");
        if (combined.contains("nuoc mam")) hints.add("áo sốt nước mắm");
        if (combined.contains("canh")) hints.add("nấu canh");
        if (combined.contains("pho") || combined.contains("bun")) hints.add("món nước/bún phở");
        if (combined.contains("salad") || combined.contains("goi") || combined.contains("tron")) hints.add("trộn salad/gỏi");
        if (combined.contains("nuong")) hints.add("nướng");
        if (combined.contains("hap")) hints.add("hấp");
        if (combined.contains("xao")) hints.add("xào");
        if (combined.contains("banh mi")) hints.add("bánh mì kẹp");
        return hints.isEmpty() ? "nấu chín hoàn chỉnh" : String.join(", ", hints);
    }

    private String inferPlatingHint(CongThuc recipe) {
        String n = RecipeImageService.stripAccents(recipe.getName().toLowerCase(Locale.ROOT));
        if (n.contains("canh") || n.contains("pho") || n.contains("bun") || n.contains("sup")) {
            return "served steaming hot in a rustic ceramic bowl with chopsticks and spoon";
        }
        if (n.contains("kho to")) {
            return "simmered in a traditional Vietnamese glazed clay pot with glossy caramel sauce";
        }
        if (n.contains("banh mi")) {
            return "crispy golden Vietnamese baguette sliced open showing rich filling on a wooden board";
        }
        if (n.contains("salad")) {
            return "fresh vibrant salad plated neatly in a shallow ceramic bowl";
        }
        return "plated cleanly on a warm ceramic plate";
    }

    private String buildEnglishSearchHint(String vietnameseName) {
        String n = RecipeImageService.stripAccents(vietnameseName).toLowerCase(Locale.ROOT);
        if (n.contains("pho bo")) return "Pho bo Vietnamese beef noodle soup";
        if (n.contains("bun bo hue")) return "Bun bo Hue Vietnamese spicy beef noodle soup";
        if (n.contains("ca kho to")) return "Ca kho to Vietnamese caramelized fish in clay pot";
        if (n.contains("canh chua ca")) return "Canh chua ca Vietnamese sweet and sour fish soup";
        if (n.contains("ga chien nuoc mam")) return "Vietnamese fish sauce fried chicken wings";
        if (n.contains("trung sot ca chua")) return "Eggs cooked in tomato sauce";
        if (n.contains("trung chien hanh la")) return "Vietnamese scallion omelette";
        if (n.contains("salad bo trung")) return "Avocado soft boiled egg salad";
        if (n.contains("com ga ap chao")) return "Pan seared chicken rice plate";
        if (n.contains("banh mi thit")) return "Vietnamese grilled pork banh mi sandwich";
        return vietnameseName;
    }

    private static String clip(String s, int maxLen) {
        if (s == null) return null;
        return s.length() <= maxLen ? s : s.substring(0, maxLen);
    }
}
