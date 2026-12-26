package vn.smartcook.learning;

import java.util.*;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.common.GeminiVisionService.VisionImageAuditResult;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.RecipeImageService;

/**
 * Hệ thống kiểm duyệt hình ảnh riêng cho từng bài học nấu ăn (bai_hoc_nau_an).
 * Quy tắc bắt buộc:
 * 1. Ảnh bài học phải khớp chính xác tên món, nguyên liệu và thao tác của bài học.
 * 2. Ảnh nguồn ngoài phải qua bước AI Vision xác minh (isRelevant && confidence >= 0.70).
 * 3. Không trùng URL ảnh giữa các bài học khác nhau; nếu chưa tìm được ảnh đạt chuẩn, giữ PENDING/null
 *    để giao diện hiển thị trạng thái "Chưa có hình ảnh xác thực" thay vì gán ảnh sai.
 */
@Service
public class LessonImageCurationService {
    private static final Logger log = LoggerFactory.getLogger(LessonImageCurationService.class);
    public static final String STATUS_VERIFIED = "VERIFIED";
    public static final String STATUS_PENDING = "PENDING";
    public static final String STATUS_BROKEN = "BROKEN";
    private static final double MIN_LESSON_VISION_CONFIDENCE = 0.70;

    private record LessonSearchProfile(
            String queryVi,
            String queryEn,
            List<String> keyElements,
            String methodHint
    ) { }

    private final BaiHocNauAnRepository lessonRepo;
    private final CongThucRepository recipeRepo;
    private final RecipeImageService imageService;
    private final GeminiVisionService visionService;

    public LessonImageCurationService(
            BaiHocNauAnRepository lessonRepo,
            CongThucRepository recipeRepo,
            RecipeImageService imageService,
            GeminiVisionService visionService
    ) {
        this.lessonRepo = lessonRepo;
        this.recipeRepo = recipeRepo;
        this.imageService = imageService;
        this.visionService = visionService;
    }

    public Map<String, Object> curateMissingLessonImages(boolean forceRefresh) {
        List<BaiHocNauAn> lessons = lessonRepo.findAll().stream()
                .sorted(Comparator.comparingInt(BaiHocNauAn::getSortOrder))
                .toList();

        Set<String> usedUrls = new HashSet<>();
        for (BaiHocNauAn l : lessons) {
            if (STATUS_VERIFIED.equalsIgnoreCase(l.getVerificationStatus())
                    && l.getImageUrl() != null && !l.getImageUrl().isBlank()
                    && imageService.isLocalUploadAccessible(l.getImageUrl())) {
                usedUrls.add(l.getImageUrl());
            }
        }

        int alreadyVerified = 0;
        int newlyVerified = 0;
        int linkedFromRecipe = 0;
        int pendingCount = 0;
        int consecutiveUnavailableLessons = 0;
        List<Map<String, Object>> details = new ArrayList<>();

        for (BaiHocNauAn lesson : lessons) {
            String currentUrl = lesson.getImageUrl();
            boolean hasVerifiedLocal = !forceRefresh
                    && STATUS_VERIFIED.equalsIgnoreCase(lesson.getVerificationStatus())
                    && currentUrl != null && !currentUrl.isBlank()
                    && imageService.isLocalUploadAccessible(currentUrl);

            if (hasVerifiedLocal) {
                alreadyVerified++;
                details.add(lessonResultRow(lesson, false, "Đang dùng ảnh đã xác minh"));
                continue;
            }

            if (currentUrl != null && currentUrl.startsWith("/api/learning/images/")
                    && !imageService.isLocalUploadAccessible(currentUrl)) {
                lesson.setVerificationStatus(STATUS_BROKEN);
                lesson.setImageUrl(null);
                lesson.setThumbnailUrl(null);
            }

            // 1. Thử đồng bộ từ công thức liên kết chuẩn xác (nếu có & đã VERIFIED)
            if (!forceRefresh && lesson.getLinkedRecipeId() != null) {
                Optional<CongThuc> linkedOpt = recipeRepo.findById(lesson.getLinkedRecipeId());
                if (linkedOpt.isPresent()) {
                    CongThuc r = linkedOpt.get();
                    if (STATUS_VERIFIED.equalsIgnoreCase(r.getVerificationStatus())
                            && r.getImageUrl() != null && !r.getImageUrl().isBlank()
                            && imageService.isLocalUploadAccessible(r.getImageUrl())) {
                        lesson.setImageUrl(r.getImageUrl());
                        lesson.setThumbnailUrl(
                                r.getThumbnailUrl() != null ? r.getThumbnailUrl() : r.getImageUrl()
                        );
                        lesson.setImageType(r.getImageType() != null ? r.getImageType() : "REAL_PHOTO");
                        lesson.setVerificationStatus(STATUS_VERIFIED);
                        lesson.setImageSource(
                                r.getImageSource() != null ? r.getImageSource() : "LINKED_RECIPE"
                        );
                        lesson.setLicenseInformation(r.getLicenseInformation());
                        lessonRepo.save(lesson);
                        usedUrls.add(r.getImageUrl());
                        linkedFromRecipe++;
                        details.add(lessonResultRow(lesson, true, "Đồng bộ từ công thức thực hành xác thực"));
                        continue;
                    }
                }
            }

            if (consecutiveUnavailableLessons >= 2) {
                pendingCount++;
                details.add(lessonResultRow(lesson, false, "AI Vision tạm bận — giữ trạng thái chờ xác minh"));
                continue;
            }

            // 2. Tìm ảnh thực tế theo đúng chủ đề bài học + xác minh bắt buộc qua AI Vision
            LessonSearchProfile profile = buildSearchProfile(lesson);
            List<RecipeImageService.ImageCandidate> candidates = imageService.collectExternalCandidates(
                    profile.queryVi(),
                    profile.queryEn(),
                    profile.keyElements(),
                    4
            );

            boolean curated = false;
            boolean sawVisionUnavailable = false;
            for (RecipeImageService.ImageCandidate cand : candidates) {
                VisionImageAuditResult audit = visionService.verifyDishImage(
                        profile.queryVi(),
                        lesson.getSummary(),
                        profile.keyElements(),
                        profile.methodHint(),
                        cand.bytes(),
                        cand.mimeType()
                );
                if (!audit.available()) {
                    sawVisionUnavailable = true;
                    break;
                }
                if (!audit.isRelevant() || audit.confidence() < MIN_LESSON_VISION_CONFIDENCE) {
                    continue;
                }
                try {
                    String prefix = "lesson-" + RecipeImageService.dishSlug(lesson.getTitle()) + "-"
                            + lesson.getId().toString().substring(0, 6);
                    RecipeImageService.StoredImageFiles files = imageService.saveLessonImagePair(
                            prefix, cand.bytes(), true
                    );
                    if (usedUrls.contains(files.imageUrl())) {
                        continue;
                    }
                    lesson.setImageUrl(files.imageUrl());
                    lesson.setThumbnailUrl(files.thumbnailUrl());
                    lesson.setImageType("REAL_PHOTO");
                    lesson.setVerificationStatus(STATUS_VERIFIED);
                    lesson.setImageSource(cand.imageSource());
                    lesson.setLicenseInformation(
                            "Kiểm duyệt AI Vision (" + String.format(Locale.US, "%.0f%%", audit.confidence() * 100)
                                    + ") • " + (cand.attribution() != null ? cand.attribution() : cand.imageSource())
                    );
                    lessonRepo.save(lesson);
                    usedUrls.add(files.imageUrl());
                    newlyVerified++;
                    curated = true;
                    consecutiveUnavailableLessons = 0;
                    details.add(lessonResultRow(lesson, true, "Tìm kiếm & xác minh AI Vision thành công"));
                    break;
                } catch (Exception e) {
                    log.warn("Failed saving curated lesson image for '{}': {}", lesson.getTitle(), e.getMessage());
                }
            }

            // 3. Dự phòng: Sinh ảnh minh họa ẩm thực bằng AI nếu tìm kiếm ngoài không có ảnh đạt chuẩn
            if (!curated && !sawVisionUnavailable) {
                Optional<GeminiVisionService.GeneratedDishImage> genOpt = visionService.generateDishIllustration(
                        profile.queryVi(),
                        lesson.getSummary(),
                        profile.keyElements(),
                        profile.methodHint(),
                        "clean culinary photo on matte ceramic kitchen table matching Vietnamese home cooking"
                );
                if (genOpt.isPresent()) {
                    GeminiVisionService.GeneratedDishImage gen = genOpt.get();
                    VisionImageAuditResult genAudit = visionService.verifyDishImage(
                            profile.queryVi(),
                            lesson.getSummary(),
                            profile.keyElements(),
                            profile.methodHint(),
                            gen.bytes(),
                            gen.mimeType()
                    );
                    if (genAudit.available() && genAudit.isRelevant() && genAudit.confidence() >= 0.65) {
                        try {
                            String prefix = "lesson-ai-" + RecipeImageService.dishSlug(lesson.getTitle()) + "-"
                                    + lesson.getId().toString().substring(0, 6);
                            RecipeImageService.StoredImageFiles files = imageService.saveLessonImagePair(
                                    prefix, gen.bytes(), false
                            );
                            if (!usedUrls.contains(files.imageUrl())) {
                                lesson.setImageUrl(files.imageUrl());
                                lesson.setThumbnailUrl(files.thumbnailUrl());
                                lesson.setImageType("AI_GENERATED");
                                lesson.setVerificationStatus(STATUS_VERIFIED);
                                lesson.setImageSource("AI_GENERATED:" + gen.modelUsed());
                                lesson.setLicenseInformation(
                                        "Ảnh minh họa tạo bởi AI (" + gen.modelUsed() + ") • Vision "
                                                + String.format(Locale.US, "%.0f%%", genAudit.confidence() * 100)
                                );
                                lessonRepo.save(lesson);
                                usedUrls.add(files.imageUrl());
                                newlyVerified++;
                                curated = true;
                                consecutiveUnavailableLessons = 0;
                                details.add(lessonResultRow(lesson, true, "Tạo ảnh minh họa AI & xác minh thành công"));
                            }
                        } catch (Exception e) {
                            log.warn("Failed saving AI-generated lesson image for '{}': {}", lesson.getTitle(), e.getMessage());
                        }
                    }
                }
            }

            if (!curated) {
                if (sawVisionUnavailable) {
                    consecutiveUnavailableLessons++;
                }
                if (!STATUS_BROKEN.equalsIgnoreCase(lesson.getVerificationStatus())) {
                    lesson.setVerificationStatus(STATUS_PENDING);
                }
                lesson.setImageUrl(null);
                lesson.setThumbnailUrl(null);
                lessonRepo.save(lesson);
                pendingCount++;
                details.add(lessonResultRow(lesson, false, "Chưa có hình ảnh đạt chuẩn xác thực AI Vision"));
            }
        }

        Map<String, Object> summary = new LinkedHashMap<>();
        summary.put("total", lessons.size());
        summary.put("alreadyVerified", alreadyVerified);
        summary.put("linkedFromRecipe", linkedFromRecipe);
        summary.put("newlyVerified", newlyVerified);
        summary.put("pending", pendingCount);
        summary.put("lessons", details);
        return summary;
    }

    private Map<String, Object> lessonResultRow(BaiHocNauAn lesson, boolean updated, String note) {
        Map<String, Object> row = new LinkedHashMap<>();
        row.put("id", lesson.getId().toString());
        row.put("title", lesson.getTitle());
        row.put("verificationStatus", lesson.getVerificationStatus());
        row.put("imageUrl", lesson.getImageUrl());
        row.put("thumbnailUrl", lesson.getThumbnailUrl());
        row.put("updated", updated);
        row.put("note", note);
        return row;
    }

    private LessonSearchProfile buildSearchProfile(BaiHocNauAn lesson) {
        String norm = RecipeImageService.stripAccents(lesson.getTitle()).toLowerCase(Locale.ROOT);
        if (norm.contains("dashi chay") || norm.contains("nuoc dung rau cu")) {
            return new LessonSearchProfile(
                    "nước dùng rau củ dashi chay",
                    "vegetable broth",
                    List.of("nước dùng trong", "củ cải trắng", "cà rốt", "nấm hương"),
                    "ninh nước dùng rau củ chay thanh ngọt"
            );
        }
        if (norm.contains("xao nam") || norm.contains("nam san")) {
            return new LessonSearchProfile(
                    "nấm xào săn vàng chảo nóng",
                    "sauteed mushrooms pan fried golden skillet",
                    List.of("nấm hương", "nấm đùi gà", "nấm xào", "chảo nóng"),
                    "xào nấm săn ngọt không ra nước"
            );
        }
        if (norm.contains("cam dao") || norm.contains("cat thai")) {
            return new LessonSearchProfile(
                    "kỹ thuật cầm dao thái rau củ trên thớt",
                    "chef knife slicing fresh vegetables wooden cutting board",
                    List.of("dao bếp", "thớt", "rau củ thái lát thái hạt lựu"),
                    "cắt thái nguyên liệu chuẩn kỹ thuật bếp"
            );
        }
        if (norm.contains("khu tanh") || norm.contains("so che rau cu")) {
            return new LessonSearchProfile(
                    "sơ chế cá thịt với gừng hành khử mùi tanh",
                    "fresh fish preparation ginger scallions herbs kitchen",
                    List.of("gừng", "hành lá", "sơ chế sạch"),
                    "sơ chế khử tanh bằng gừng hành tự nhiên"
            );
        }
        if (norm.contains("kiem soat nhiet") || norm.contains("nem nem")) {
            return new LessonSearchProfile(
                    "nấu ăn trên bếp lửa vừa và nêm gia vị",
                    "stir fry wok cooking flame kitchen skillet",
                    List.of("chảo lửa bếp", "muỗng nêm gia vị"),
                    "kiểm soát lửa và nêm nếm cân bằng"
            );
        }
        if (norm.contains("danh bong trung") || norm.contains("tron bot fold")) {
            return new LessonSearchProfile(
                    "đánh bông lòng trắng trứng bằng phới lồng trộn bột bánh",
                    "whisking meringue stiff peaks batter bowl baking",
                    List.of("trứng đánh bông", "phới lồng", "tô bột bánh"),
                    "đánh bông và trộn kỹ thuật fold mịn"
            );
        }
        if (norm.contains("banh khong no") || norm.contains("sut mat")) {
            return new LessonSearchProfile(
                    "bánh bông lan nướng nở vàng mềm xốp",
                    "fluffy golden sponge cake slice baked pastry",
                    List.of("bánh bông lan", "cốt bánh xốp nở đều"),
                    "nướng bánh chín đều xốp mịn"
            );
        }
        if (norm.contains("can dong chuan") || norm.contains("nhiet lo")) {
            return new LessonSearchProfile(
                    "bánh pancake vàng đều trên chảo cùng nguyên liệu cân đong",
                    "golden pancake skillet kitchen scale flour batter",
                    List.of("bánh pancake vàng", "cân bột baking"),
                    "kiểm soát nhiệt chảo/lò chuẩn"
            );
        }
        if (norm.contains("dia an can bang") || norm.contains("healthy plate")) {
            return new LessonSearchProfile(
                    "đĩa ăn cân bằng healthy plate ức gà rau xanh cơm gạo lứt",
                    "balanced healthy meal plate protein vegetables whole grains",
                    List.of("rau củ", "đạm sạch", "tinh bột chậm"),
                    "bày trí khẩu phần dinh dưỡng cân bằng"
            );
        }
        if (norm.contains("thay the gia vi") || norm.contains("giam dau")) {
            return new LessonSearchProfile(
                    "món hấp luộc ít dầu mỡ gia vị thảo mộc chanh tỏi",
                    "healthy steamed herbs lemon garlic low oil cooking",
                    List.of("thảo mộc tự nhiên", "chanh tỏi", "ít dầu mỡ"),
                    "chế biến thanh đạm giảm dầu muối"
            );
        }
        if (norm.contains("an toan thuc pham") || norm.contains("nhan dinh duong")) {
            return new LessonSearchProfile(
                    "đọc nhãn dinh dưỡng thực phẩm sạch",
                    "nutrition facts",
                    List.of("nhãn dinh dưỡng", "thực phẩm sạch an toàn"),
                    "kiểm tra nhãn dinh dưỡng và bảo quản an toàn"
            );
        }
        if (norm.contains("sot nhu tuong") || norm.contains("deglaze")) {
            return new LessonSearchProfile(
                    "sốt nhũ tương beurre blanc rưới chảo mịn bóng kiểu Pháp",
                    "pan deglaze butter emulsion sauce chef skillet gourmet",
                    List.of("nước sốt sánh bóng", "chảo deglaze"),
                    "kỹ thuật deglaze & nhũ tương sốt mịn"
            );
        }
        if (norm.contains("umami") || norm.contains("plating")) {
            return new LessonSearchProfile(
                    "trình bày món ăn nhà hàng fine dining plating tinh tế",
                    "fine dining gourmet restaurant dish plating presentation",
                    List.of("bày trí món ăn tinh tế", "đĩa gốm cao cấp"),
                    "trình bày món ăn chuẩn đầu bếp"
            );
        }
        return new LessonSearchProfile(
                lesson.getTitle(),
                lesson.getTitle(),
                List.of(lesson.getTitle()),
                "chế biến món ăn hoàn chỉnh đúng bài học"
        );
    }
}
