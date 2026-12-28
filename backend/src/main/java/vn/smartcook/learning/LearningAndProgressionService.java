package vn.smartcook.learning;

import java.time.LocalDate;
import java.util.*;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.notification.ThongBao;
import vn.smartcook.notification.ThongBaoRepository;
import vn.smartcook.nutrition.HoSoSucKhoeRepository;
import vn.smartcook.recipe.YeuThichRepository;

/**
 * Trung tâm xác thực Tiến trình học nấu ăn, Điều kiện mở khóa Chủ đề/Theme,
 * Điểm danh chuỗi ngày, Bài kiểm tra kiến thức và Quyền VIP ở Backend.
 * Client & AI KHÔNG bao giờ tự cấp quyền VIP hay vượt kiểm tra của lớp này.
 */
@Service
public class LearningAndProgressionService {
    public static final Set<String> STANDARD_FREE_THEMES = Set.of(
            "classic", "sakura", "spring", "summer", "autumn", "winter"
    );

    public record QuizQuestion(
            String id,
            String topicCode,
            String question,
            List<String> options,
            int correctIndex,
            String explanation
    ) { }

    private static final List<QuizQuestion> QUIZ_BANK = List.of(
            new QuizQuestion(
                    "q1", "basic_prep",
                    "Thức ăn nấu chín còn dư (thịt kho, canh) nên bảo quản ngăn mát tối đa bao lâu để đảm bảo an toàn?",
                    List.of("7 ngày ngoài không đậy", "1 – 2 ngày trong hộp đậy kín", "10 ngày ở nhiệt độ phòng"),
                    1,
                    "Thực phẩm nấu chín nên làm nguội nhanh rồi cất hộp kín ngăn mát và dùng trong 1–2 ngày."
            ),
            new QuizQuestion(
                    "q2", "basic_prep",
                    "Để ước lượng nửa muỗng canh nước mắm bằng muỗng cà phê chuẩn, tương đương khoảng bao nhiêu?",
                    List.of("1.5 muỗng cà phê (~7.5 ml)", "5 muỗng cà phê (~25 ml)", "4 muỗng canh"),
                    0,
                    "1 muỗng canh chuẩn (~15ml) bằng 3 muỗng cà phê (~5ml), nên nửa muỗng canh bằng 1.5 muỗng cà phê."
            ),
            new QuizQuestion(
                    "q3", "basic_prep",
                    "Nguyên tắc FEFO trong quản lý tủ lạnh thông minh có nghĩa là gì?",
                    List.of("Mua đồ mới đặt che lên đồ cũ", "Ngâm mọi thực phẩm trong nước", "Ưu tiên dùng thực phẩm sắp hết hạn trước"),
                    2,
                    "FEFO (First Expired, First Out) giúp ưu tiên dùng nguyên liệu cận hạn trước để tránh lãng phí."
            ),
            new QuizQuestion(
                    "q4", "healthy_nutrition",
                    "Khi phát hiện bánh mì có đốm mốc trắng hoặc xanh trong tủ lạnh, bạn nên xử lý thế nào?",
                    List.of("Cắt bỏ đúng 1mm bề mặt rồi ăn", "Nướng lại ở nhiệt độ cao để ăn", "Loại bỏ toàn bộ phần bánh mốc, không nên ăn"),
                    2,
                    "Sợi nấm mốc lan sâu vào thực phẩm mềm dù không thấy bằng mắt thường; cần bỏ hoàn toàn để tránh ngộ độc."
            ),
            new QuizQuestion(
                    "q5", "family_meals",
                    "Nước mắm nên được cho vào canh ở thời điểm nào để giữ hương thơm tự nhiên?",
                    List.of("Khi vừa đun sôi nước lạnh ban đầu", "Ở công đoạn cuối sau khi nguyên liệu chín mềm", "Đun sôi liên tục 30 phút với lửa lớn"),
                    1,
                    "Nêm nước mắm ở cuối quá trình nấu giúp giữ trọn hương thơm đặc trưng và hạn chế vị gắt."
            ),
            new QuizQuestion(
                    "q6", "healthy_nutrition",
                    "Nhiệt độ tâm tối thiểu khuyến nghị để thịt gia cầm (gà, vịt) chín an toàn là khoảng bao nhiêu?",
                    List.of("45°C – 50°C", "60°C", "74°C trở lên"),
                    2,
                    "Thịt gia cầm cần đạt nhiệt độ tâm tối thiểu 74°C và không còn phần thịt/nước hồng."
            ),
            new QuizQuestion(
                    "q7", "plant_based",
                    "Bí quyết nào giúp xào nấm săn ngọt và không bị chảy nhiều nước trong chảo?",
                    List.of("Ngâm nấm 1 giờ trước khi xào", "Làm nóng chảo và đảo nhanh lửa vừa cao trước khi nêm muối", "Đậy vung thật kín ngay từ đầu"),
                    1,
                    "Nêm muối sớm làm nấm tiết nước theo áp suất thẩm thấu; đảo nóng nhanh trước giúp nấm săn và dậy vị umami."
            ),
            new QuizQuestion(
                    "q8", "bakery_craft",
                    "Khi đánh bông lòng trắng trứng làm bánh, lỗi nào dễ khiến lòng trắng không thể bông cứng?",
                    List.of("Tô đánh còn dính chút nước, dầu mỡ hoặc lòng đỏ", "Dùng tô inox khô sạch", "Đánh từ tốc độ thấp lên cao"),
                    0,
                    "Chất béo từ dầu mỡ hoặc lòng đỏ phá vỡ mạng bọt khí protein khiến lòng trắng không thể bông lên."
            )
    );

    private static final long TOPIC_CACHE_TTL_MS = 5 * 60 * 1000L;

    private record TopicCatalogCache(List<ChuDeHocNauAn> topics, long loadedAtMillis) { }

    private final TienTrinhNguoiDungRepository progressionRepo;
    private final MoKhoaChuDeGiaoDienRepository unlockedThemeRepo;
    private volatile TopicCatalogCache topicCatalogCache;

    private List<ChuDeHocNauAn> getTopicsCached() {
        long now = System.currentTimeMillis();
        TopicCatalogCache snap = topicCatalogCache;
        if (snap != null && (now - snap.loadedAtMillis()) < TOPIC_CACHE_TTL_MS) {
            return snap.topics();
        }
        List<ChuDeHocNauAn> fresh = topicRepo.findAllByOrderBySortOrderAsc();
        if (fresh != null && !fresh.isEmpty()) {
            topicCatalogCache = new TopicCatalogCache(List.copyOf(fresh), now);
            return fresh;
        }
        return fresh != null ? fresh : List.of();
    }
    private final ChuDeHocNauAnRepository topicRepo;
    private final BaiHocNauAnRepository lessonRepo;
    private final TienTrinhBaiHocRepository lessonProgressRepo;
    private final TaiKhoanRepository accountRepo;
    private final YeuThichRepository favoriteRepo;

    @Autowired(required = false)
    private vn.smartcook.recipe.RecipeImageService recipeImageService;
    private final NguyenLieuRepository fridgeRepo;
    private final HoSoSucKhoeRepository healthRepo;
    private final ThongBaoRepository notifRepo;
    private final JdbcTemplate jdbc;
    private vn.smartcook.recipe.CongThucRepository recipeRepo;

    @Autowired(required = false)
    public void setRecipeRepo(vn.smartcook.recipe.CongThucRepository recipeRepo) {
        this.recipeRepo = recipeRepo;
    }

    @Autowired
    public LearningAndProgressionService(
            TienTrinhNguoiDungRepository progressionRepo,
            MoKhoaChuDeGiaoDienRepository unlockedThemeRepo,
            ChuDeHocNauAnRepository topicRepo,
            BaiHocNauAnRepository lessonRepo,
            TienTrinhBaiHocRepository lessonProgressRepo,
            TaiKhoanRepository accountRepo,
            YeuThichRepository favoriteRepo,
            NguyenLieuRepository fridgeRepo,
            HoSoSucKhoeRepository healthRepo,
            ThongBaoRepository notifRepo,
            JdbcTemplate jdbc
    ) {
        this.progressionRepo = progressionRepo;
        this.unlockedThemeRepo = unlockedThemeRepo;
        this.topicRepo = topicRepo;
        this.lessonRepo = lessonRepo;
        this.lessonProgressRepo = lessonProgressRepo;
        this.accountRepo = accountRepo;
        this.favoriteRepo = favoriteRepo;
        this.fridgeRepo = fridgeRepo;
        this.healthRepo = healthRepo;
        this.notifRepo = notifRepo;
        this.jdbc = jdbc;
    }

    public record ProgressionSnapshotDto(
            int exp,
            int level,
            int streakDays,
            String lastCheckInDate,
            boolean checkedInToday,
            int quizBestScore,
            int completedRecipesCount,
            int completedLessonsCount,
            int collectedIngredientsCount,
            int savedRecipesCount,
            int reviewedRecipesCount,
            int completedChallengesCount,
            int badgesCount,
            boolean vip,
            String vipExpiresAt,
            List<String> unlockedThemeKeys
    ) { }

    @Transactional
    public TienTrinhNguoiDung getOrCreateProgression(UUID accountId) {
        return progressionRepo.findById(accountId).orElseGet(() -> {
            TienTrinhNguoiDung p = new TienTrinhNguoiDung();
            p.setAccountId(accountId);
            return progressionRepo.save(p);
        });
    }

    @Transactional
    public ProgressionSnapshotDto getProgressionSnapshot(UUID accountId) {
        TienTrinhNguoiDung p = getOrCreateProgression(accountId);
        TaiKhoan acc = accountRepo.findById(accountId).orElse(null);
        boolean isVip = acc != null && acc.isVipActive();
        String vipExp = (acc != null && acc.getVipExpiresAt() != null) ? acc.getVipExpiresAt().toString() : null;

        long favCountRaw = favoriteRepo.countByAccountId(accountId);
        int savedCount = favCountRaw > 0 ? (int) favCountRaw : favoriteRepo.findByAccountId(accountId).size();
        int reviewedCount = countReviewsByUser(accountId);
        int badgesCount = countBadges(accountId);
        int completedChallenges = countCompletedChallenges(accountId);
        int currentFridgeCount = (int) fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId).stream()
                .filter(f -> f.getExpiryDate() == null || !f.getExpiryDate().isBefore(LocalDate.now()))
                .count();
        int collectedCount = Math.max(p.getCollectedIngredientsTotal(), currentFridgeCount);

        List<String> unlockedThemes = unlockedThemeRepo.findByAccountId(accountId).stream()
                .map(MoKhoaChuDeGiaoDien::getThemeKey)
                .toList();

        LocalDate today = LocalDate.now();
        boolean checkedToday = today.equals(p.getLastCheckInDate());

        return new ProgressionSnapshotDto(
                p.getExp(),
                p.getLevel(),
                p.getStreakDays(),
                p.getLastCheckInDate() != null ? p.getLastCheckInDate().toString() : null,
                checkedToday,
                p.getQuizBestScore(),
                p.getCompletedRecipesCount(),
                p.getCompletedLessonsCount(),
                collectedCount,
                savedCount,
                reviewedCount,
                completedChallenges,
                badgesCount,
                isVip,
                vipExp,
                unlockedThemes
        );
    }

    @Transactional
    public Map<String, Object> getLearningOverview(UUID accountId) {
        ProgressionSnapshotDto snap = getProgressionSnapshot(accountId);
        List<ChuDeHocNauAn> topics = getTopicsCached();
        Set<UUID> completedLessonIds = lessonProgressRepo.findByAccountId(accountId).stream()
                .map(TienTrinhBaiHoc::getLessonId)
                .collect(Collectors.toSet());
        boolean hasHealthProfile = healthRepo.findById(accountId).isPresent();

        // Tính chủ đề đã hoàn tất toàn bộ bài học (cho điều kiện PREREQUISITE_TOPIC)
        Set<String> completedTopicCodes = new HashSet<>();
        for (ChuDeHocNauAn t : topics) {
            if (!t.getLessons().isEmpty()
                    && t.getLessons().stream().allMatch(l -> completedLessonIds.contains(l.getId()))) {
                completedTopicCodes.add(t.getCode());
            } else if (!t.getLessons().isEmpty()
                    && t.getLessons().stream().anyMatch(l -> completedLessonIds.contains(l.getId()))) {
                // Hoàn thành tối thiểu 1 bài nền tảng trong chủ đề cơ bản cũng được ghi nhận tiến độ
                completedTopicCodes.add(t.getCode() + ":started");
            }
        }

        Map<UUID, vn.smartcook.recipe.CongThuc> linkedRecipes = new HashMap<>();
        if (recipeRepo != null) {
            List<UUID> linkedIds = topics.stream()
                    .flatMap(tp -> tp.getLessons().stream())
                    .map(BaiHocNauAn::getLinkedRecipeId)
                    .filter(Objects::nonNull)
                    .distinct()
                    .toList();
            if (!linkedIds.isEmpty()) {
                for (vn.smartcook.recipe.CongThuc r : recipeRepo.findAllById(linkedIds)) {
                    linkedRecipes.put(r.getId(), r);
                }
            }
        }

        List<Map<String, Object>> topicDtos = new ArrayList<>();
        String recommendedLessonTitle = null;
        String recommendedTopicTitle = null;

        for (ChuDeHocNauAn t : topics) {
            int totalLessons = t.getLessons().size();
            int doneLessons = (int) t.getLessons().stream()
                    .filter(l -> completedLessonIds.contains(l.getId()))
                    .count();

            AccessEvaluation eval = evaluateTopicAccess(t, snap, completedTopicCodes, hasHealthProfile);

            List<Map<String, Object>> lessonDtos = new ArrayList<>();
            for (BaiHocNauAn l : t.getLessons()) {
                boolean done = completedLessonIds.contains(l.getId());
                if (eval.unlocked() && !done && recommendedLessonTitle == null) {
                    recommendedLessonTitle = l.getTitle();
                    recommendedTopicTitle = t.getTitle();
                }
                Map<String, Object> lm = new LinkedHashMap<>();
                lm.put("id", l.getId().toString());
                lm.put("sortOrder", l.getSortOrder());
                lm.put("title", l.getTitle());
                lm.put("summary", l.getSummary());
                lm.put("content", l.getContent());
                lm.put("skillTag", l.getSkillTag());
                lm.put("durationMinutes", l.getDurationMinutes());
                lm.put("rewardExp", l.getRewardExp());
                lm.put("completed", done);
                lm.put("linkedRecipeId", l.getLinkedRecipeId() != null ? l.getLinkedRecipeId().toString() : null);

                String resolvedImageUrl = null;
                String resolvedThumbUrl = null;
                String resolvedImageType = null;
                String resolvedStatus = "PENDING";
                String resolvedSource = null;
                String resolvedLicense = null;

                String ownUrl = l.getImageUrl();
                boolean ownVerified = ownUrl != null && !ownUrl.isBlank()
                        && "VERIFIED".equalsIgnoreCase(l.getVerificationStatus())
                        && !ownUrl.endsWith("food_hero.png")
                        && (recipeImageService == null
                                || (!ownUrl.startsWith("/api/") || recipeImageService.isLocalUploadAccessible(ownUrl)));

                if (ownVerified) {
                    resolvedImageUrl = ownUrl;
                    resolvedThumbUrl = (l.getThumbnailUrl() != null && !l.getThumbnailUrl().isBlank())
                            ? l.getThumbnailUrl()
                            : ownUrl;
                    resolvedImageType = l.getImageType() != null ? l.getImageType() : "REAL_PHOTO";
                    resolvedStatus = "VERIFIED";
                    resolvedSource = l.getImageSource();
                    resolvedLicense = l.getLicenseInformation();
                }

                vn.smartcook.recipe.CongThuc lr = l.getLinkedRecipeId() != null ? linkedRecipes.get(l.getLinkedRecipeId()) : null;
                if (lr != null) {
                    String img = lr.getImageUrl();
                    boolean safeImg = img != null && !img.isBlank()
                            && !img.endsWith("food_hero.png")
                            && !"BROKEN".equalsIgnoreCase(lr.getVerificationStatus())
                            && !"REJECTED".equalsIgnoreCase(lr.getVerificationStatus())
                            && (recipeImageService == null
                                    || (!img.startsWith("/api/") || recipeImageService.isLocalUploadAccessible(img)));
                    String lrThumb = (lr.getThumbnailUrl() != null && !lr.getThumbnailUrl().isBlank())
                            ? lr.getThumbnailUrl()
                            : img;
                    if (!ownVerified && safeImg) {
                        resolvedImageUrl = img;
                        resolvedThumbUrl = lrThumb;
                        resolvedImageType = lr.getImageType();
                        resolvedStatus = lr.getVerificationStatus() != null ? lr.getVerificationStatus() : "VERIFIED";
                        resolvedSource = lr.getImageSource();
                        resolvedLicense = lr.getLicenseInformation();
                    }
                    lm.put("linkedRecipeName", lr.getName());
                    lm.put("linkedRecipeImageUrl", safeImg ? img : null);
                    lm.put("linkedRecipeThumbnailUrl", safeImg ? lrThumb : null);
                    lm.put("linkedRecipeImageType", lr.getImageType());
                    lm.put("linkedRecipeVerificationStatus", lr.getVerificationStatus());
                    lm.put("linkedRecipeMinutes", lr.getMinutes());
                    lm.put("linkedRecipeDifficulty", lr.getDifficulty());
                }

                lm.put("imageUrl", resolvedImageUrl);
                lm.put("thumbnailUrl", resolvedThumbUrl);
                lm.put("imageType", resolvedImageType);
                lm.put("verificationStatus", resolvedStatus);
                lm.put("imageSource", resolvedSource);
                lm.put("licenseInformation", resolvedLicense);
                lessonDtos.add(lm);
            }

            Map<String, Object> tm = new LinkedHashMap<>();
            tm.put("id", t.getId().toString());
            tm.put("code", t.getCode());
            tm.put("title", t.getTitle());
            tm.put("description", t.getDescription());
            tm.put("difficultyLevel", t.getDifficultyLevel());
            tm.put("accessType", t.getAccessType());
            tm.put("conditionType", t.getConditionType());
            tm.put("conditionValue", t.getConditionValue());
            tm.put("prerequisiteTopicCode", t.getPrerequisiteTopicCode());
            tm.put("iconName", t.getIconName());
            tm.put("unlocked", eval.unlocked());
            tm.put("unlockReason", eval.reason());
            tm.put("currentProgress", eval.currentValue());
            tm.put("targetProgress", eval.targetValue());
            tm.put("completedLessons", doneLessons);
            tm.put("totalLessons", totalLessons);
            tm.put("lessons", lessonDtos);
            topicDtos.add(tm);
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("progression", snap);
        res.put("topics", topicDtos);
        res.put("hasHealthProfile", hasHealthProfile);
        res.put("recommendedLesson", recommendedLessonTitle);
        res.put("recommendedTopic", recommendedTopicTitle);
        return res;
    }

    public record AccessEvaluation(boolean unlocked, String reason, int currentValue, int targetValue) { }

    public AccessEvaluation evaluateTopicAccess(
            ChuDeHocNauAn t,
            ProgressionSnapshotDto snap,
            Set<String> completedTopicCodes,
            boolean hasHealthProfile
    ) {
        String access = t.getAccessType() != null ? t.getAccessType().toUpperCase(Locale.ROOT) : "FREE";
        if ("FREE".equals(access)) {
            return new AccessEvaluation(true, "Chủ đề miễn phí cho mọi thành viên.", 1, 1);
        }
        if ("VIP".equals(access)) {
            if (snap.vip()) {
                return new AccessEvaluation(true, "Đã mở khóa bằng quyền VIP.", 1, 1);
            }
            return new AccessEvaluation(false, "Chủ đề thuộc gói VIP (yêu cầu tài khoản VIP được kích hoạt từ hệ thống).", 0, 1);
        }

        String condType = t.getConditionType() != null ? t.getConditionType().toUpperCase(Locale.ROOT) : "";
        int target = Math.max(1, t.getConditionValue());
        int current = switch (condType) {
            case "COMPLETED_RECIPES" -> snap.completedRecipesCount();
            case "COMPLETED_LESSONS" -> snap.completedLessonsCount();
            case "QUIZ_SCORE" -> snap.quizBestScore();
            case "HEALTH_PROFILE" -> hasHealthProfile ? 1 : 0;
            case "USER_LEVEL" -> snap.level();
            case "PREREQUISITE_TOPIC" -> {
                String pre = t.getPrerequisiteTopicCode();
                yield (pre != null && (completedTopicCodes.contains(pre) || completedTopicCodes.contains(pre + ":started")))
                        ? 1 : 0;
            }
            default -> 0;
        };

        boolean ok = current >= target;
        String reason = switch (condType) {
            case "COMPLETED_RECIPES" -> ok
                    ? "Đã đủ " + target + " công thức hoàn thành."
                    : "Cần hoàn thành " + target + " công thức (hiện tại: " + current + "/" + target + ").";
            case "QUIZ_SCORE" -> ok
                    ? "Đã đạt điểm kiểm tra " + current + "/100."
                    : "Cần đạt từ " + target + "/100 điểm bài kiểm tra (cao nhất hiện tại: " + current + "/100).";
            case "HEALTH_PROFILE" -> ok
                    ? "Đã hoàn thành Hồ sơ sức khỏe & BMI."
                    : "Hãy cập nhật Hồ sơ sức khỏe & BMI (0/1) để mở khóa chủ đề Dinh dưỡng này.";
            case "PREREQUISITE_TOPIC" -> ok
                    ? "Đã học xong phần kiến thức tiên quyết."
                    : "Cần hoàn thành ít nhất 1 bài học ở chủ đề nền tảng (" + t.getPrerequisiteTopicCode() + ") trước.";
            case "USER_LEVEL" -> ok
                    ? "Đã đạt cấp độ " + target + "."
                    : "Cần đạt Cấp độ " + target + " (hiện tại: Cấp " + current + ").";
            default -> ok ? "Đã đạt điều kiện mở khóa." : "Chưa đủ điều kiện (" + current + "/" + target + ").";
        };
        return new AccessEvaluation(ok, reason, Math.min(current, target), target);
    }

    @Transactional
    public Map<String, Object> checkInDaily(UUID accountId) {
        TienTrinhNguoiDung p = getOrCreateProgression(accountId);
        LocalDate today = LocalDate.now();
        if (today.equals(p.getLastCheckInDate())) {
            return Map.of(
                    "alreadyCheckedIn", true,
                    "streakDays", p.getStreakDays(),
                    "exp", p.getExp(),
                    "level", p.getLevel(),
                    "progression", getProgressionSnapshot(accountId),
                    "message", "Hôm nay bạn đã điểm danh rồi (chuỗi " + p.getStreakDays() + " ngày)."
            );
        }

        // Chỉ nối chuỗi nếu hôm qua có điểm danh; bỏ lỡ ngày thì reset về 1
        if (today.minusDays(1).equals(p.getLastCheckInDate())) {
            p.setStreakDays(p.getStreakDays() + 1);
        } else {
            p.setStreakDays(1);
        }
        p.setLastCheckInDate(today);
        p.setExp(p.getExp() + 40);
        progressionRepo.save(p);

        return Map.of(
                "alreadyCheckedIn", false,
                "streakDays", p.getStreakDays(),
                "exp", p.getExp(),
                "level", p.getLevel(),
                "progression", getProgressionSnapshot(accountId),
                "message", "Điểm danh thành công! +40 EXP (chuỗi " + p.getStreakDays() + " ngày)."
        );
    }

    @Transactional
    public Map<String, Object> completeLesson(UUID accountId, UUID lessonId) {
        BaiHocNauAn lesson = lessonRepo.findById(lessonId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài học."));
        ChuDeHocNauAn topic = lesson.getTopic();

        // Kiểm tra quyền truy cập chủ đề ngay tại Backend — cấm bypass
        ProgressionSnapshotDto beforeSnap = getProgressionSnapshot(accountId);
        Set<String> completedTopics = computeStartedOrDoneTopics(accountId);
        boolean hasHealth = healthRepo.findById(accountId).isPresent();
        AccessEvaluation access = evaluateTopicAccess(topic, beforeSnap, completedTopics, hasHealth);
        if (!access.unlocked()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                    "Bạn chưa mở khóa chủ đề \"" + topic.getTitle() + "\": " + access.reason());
        }

        if (lessonProgressRepo.existsByAccountIdAndLessonId(accountId, lessonId)) {
            return Map.of(
                    "alreadyCompleted", true,
                    "expAwarded", 0,
                    "progression", getProgressionSnapshot(accountId),
                    "message", "Bài học \"" + lesson.getTitle() + "\" đã được hoàn thành trước đó."
            );
        }

        TienTrinhBaiHoc prog = new TienTrinhBaiHoc();
        prog.setAccountId(accountId);
        prog.setLessonId(lessonId);
        prog.setStatus("COMPLETED");
        lessonProgressRepo.save(prog);

        TienTrinhNguoiDung userProg = getOrCreateProgression(accountId);
        userProg.setCompletedLessonsCount(userProg.getCompletedLessonsCount() + 1);
        userProg.setExp(userProg.getExp() + lesson.getRewardExp());
        progressionRepo.save(userProg);

        List<String> newlyUnlockedTopics = detectNewlyUnlockedTopics(topic.getCode());
        for (String tTitle : newlyUnlockedTopics) {
            createUnlockNotification(accountId, "Mở khóa chủ đề học mới!",
                    "Chúc mừng! Bạn đã đủ điều kiện mở khóa chủ đề \"" + tTitle + "\".", topic.getId());
        }

        return Map.of(
                "alreadyCompleted", false,
                "expAwarded", lesson.getRewardExp(),
                "newlyUnlockedTopics", newlyUnlockedTopics,
                "progression", getProgressionSnapshot(accountId),
                "message", "Hoàn thành bài \"" + lesson.getTitle() + "\"! +" + lesson.getRewardExp() + " EXP."
        );
    }

    @Transactional
    public void recordRecipeCompleted(UUID accountId) {
        if (accountId == null) return;
        TienTrinhNguoiDung p = getOrCreateProgression(accountId);
        p.setCompletedRecipesCount(p.getCompletedRecipesCount() + 1);
        p.setExp(p.getExp() + 50);
        progressionRepo.save(p);
    }

    @Transactional
    public void recordIngredientCollected(UUID accountId) {
        if (accountId == null) return;
        TienTrinhNguoiDung p = getOrCreateProgression(accountId);
        p.setCollectedIngredientsTotal(p.getCollectedIngredientsTotal() + 1);
        p.setExp(p.getExp() + 15);
        progressionRepo.save(p);
    }

    @Transactional
    public void recordZeroWasteRescued(UUID accountId, int rescuedCount) {
        if (accountId == null || rescuedCount <= 0) return;
        TienTrinhNguoiDung p = getOrCreateProgression(accountId);
        p.setExp(p.getExp() + rescuedCount * 15);
        progressionRepo.save(p);
    }

    public List<Map<String, Object>> getQuizQuestions(String topicCode) {
        List<QuizQuestion> filtered = QUIZ_BANK.stream()
                .filter(q -> topicCode == null || topicCode.isBlank() || topicCode.equalsIgnoreCase(q.topicCode()))
                .toList();
        if (filtered.isEmpty()) filtered = QUIZ_BANK;
        return filtered.stream().map(q -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", q.id());
            m.put("topicCode", q.topicCode());
            m.put("question", q.question());
            m.put("options", q.options());
            return m;
        }).toList();
    }

    @Transactional
    public Map<String, Object> submitQuizAnswers(UUID accountId, Map<String, Integer> answers) {
        if (answers == null || answers.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng trả lời ít nhất 1 câu hỏi.");
        }
        int total = 0;
        int correct = 0;
        List<Map<String, Object>> corrections = new ArrayList<>();
        for (QuizQuestion q : QUIZ_BANK) {
            if (!answers.containsKey(q.id())) continue;
            total++;
            int picked = answers.get(q.id()) != null ? answers.get(q.id()) : -1;
            boolean ok = picked == q.correctIndex();
            if (ok) correct++;
            Map<String, Object> c = new LinkedHashMap<>();
            c.put("id", q.id());
            c.put("question", q.question());
            c.put("correct", ok);
            c.put("correctOption", q.options().get(q.correctIndex()));
            c.put("explanation", q.explanation());
            corrections.add(c);
        }
        if (total == 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Không tìm thấy mã câu hỏi hợp lệ.");
        }
        int score = (int) Math.round((correct * 100.0) / total);
        TienTrinhNguoiDung p = getOrCreateProgression(accountId);
        int oldBest = p.getQuizBestScore();
        if (score > oldBest) {
            p.setQuizBestScore(score);
        }
        // Chỉ thưởng EXP lớn lần đầu đạt >=60 hoặc khi phá kỷ lục, tránh cày vô hạn
        int awarded = (score >= 60 && oldBest < 60) ? 80 : (score > oldBest ? 25 : 0);
        if (awarded > 0) {
            p.setExp(p.getExp() + awarded);
        }
        progressionRepo.save(p);

        return Map.of(
                "score", score,
                "correctCount", correct,
                "totalAnswered", total,
                "bestScore", p.getQuizBestScore(),
                "expAwarded", awarded,
                "corrections", corrections,
                "progression", getProgressionSnapshot(accountId),
                "message", "Bạn đạt " + score + "/100 điểm" + (awarded > 0 ? " (+" + awarded + " EXP)!" : "!")
        );
    }

    /** Kiểm tra và mở khóa chủ đề giao diện (Theme) ở Backend theo đúng 12 điều kiện + quyền VIP. */
    @Transactional
    public Map<String, Object> unlockTheme(UUID accountId, String themeKey) {
        if (themeKey == null || themeKey.isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu mã chủ đề giao diện.");
        }
        String key = themeKey.trim();
        if (STANDARD_FREE_THEMES.contains(key)) {
            return Map.of("unlocked", true, "themeKey", key, "message", "Chủ đề miễn phí mặc định đã mở sẵn.");
        }
        if (unlockedThemeRepo.existsByAccountIdAndThemeKey(accountId, key)) {
            return Map.of("unlocked", true, "themeKey", key, "message", "Bạn đã mở khóa chủ đề này trước đó.");
        }

        ProgressionSnapshotDto snap = getProgressionSnapshot(accountId);
        if (snap.vip()) {
            MoKhoaChuDeGiaoDien rec = new MoKhoaChuDeGiaoDien();
            rec.setAccountId(accountId);
            rec.setThemeKey(key);
            rec.setSource("vip");
            unlockedThemeRepo.save(rec);
            createUnlockNotification(accountId, "Mở khóa giao diện VIP!",
                    "Chúc mừng! Bạn đã mở khóa chủ đề giao diện " + key + ".", null);
            return Map.of(
                    "unlocked", true,
                    "themeKey", key,
                    "progression", getProgressionSnapshot(accountId),
                    "message", "Đã mở khóa chủ đề VIP thành công!"
            );
        }

        ThemeRequirementEval eval = evaluateThemeConditions(key, snap);
        if (!eval.satisfied()) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "Chưa đủ điều kiện mở khóa chủ đề này: " + eval.missingSummary()
            );
        }

        MoKhoaChuDeGiaoDien rec = new MoKhoaChuDeGiaoDien();
        rec.setAccountId(accountId);
        rec.setThemeKey(key);
        rec.setSource("condition");
        unlockedThemeRepo.save(rec);

        TienTrinhNguoiDung p = getOrCreateProgression(accountId);
        p.setExp(p.getExp() + 30);
        progressionRepo.save(p);

        createUnlockNotification(accountId, "Chúc mừng mở khóa chủ đề!",
                "Bạn vừa mở khóa chủ đề \"" + key + "\" và nhận +30 EXP!", null);

        return Map.of(
                "unlocked", true,
                "themeKey", key,
                "progression", getProgressionSnapshot(accountId),
                "message", "Chúc mừng! Đã mở khóa chủ đề \"" + key + "\" (+30 EXP)."
        );
    }

    public boolean isThemeUnlockedForUser(UUID accountId, String themeKey) {
        if (themeKey == null || STANDARD_FREE_THEMES.contains(themeKey)) return true;
        if (accountRepo.findById(accountId).map(TaiKhoan::isVipActive).orElse(false)) return true;
        return unlockedThemeRepo.existsByAccountIdAndThemeKey(accountId, themeKey);
    }

    private record ThemeRequirementEval(boolean satisfied, String missingSummary) { }

    private ThemeRequirementEval evaluateThemeConditions(String key, ProgressionSnapshotDto s) {
        int unlockedSpecial = (int) s.unlockedThemeKeys().stream()
                .filter(k -> !STANDARD_FREE_THEMES.contains(k))
                .count();
        boolean scaledTier = unlockedSpecial >= 2;
        int extraStep = unlockedSpecial >= 3 ? 2 : (scaledTier ? 1 : 0);
        double expFactor = unlockedSpecial >= 3 ? 1.25 : (scaledTier ? 1.15 : 1.0);
        int exp120 = (int) Math.round((120 * expFactor) / 10.0) * 10;
        int exp180 = (int) Math.round((180 * expFactor) / 10.0) * 10;
        int exp260 = (int) Math.round((260 * expFactor) / 10.0) * 10;
        int exp320 = (int) Math.round((320 * expFactor) / 10.0) * 10;

        List<String> missing = new ArrayList<>();
        switch (key) {
            case "harvestSeason" -> {
                if (s.savedRecipesCount() < 1 + extraStep) missing.add("Lưu " + (1 + extraStep) + " công thức");
                if (s.collectedIngredientsCount() < 2 + extraStep) missing.add("Có " + (2 + extraStep) + " nguyên liệu tủ lạnh");
                if (s.streakDays() < 1) missing.add("Điểm danh 1 ngày");
            }
            case "countryItaly" -> {
                if (s.completedRecipesCount() < 1 + extraStep) missing.add("Hoàn thành " + (1 + extraStep) + " công thức");
                if (s.reviewedRecipesCount() < 1) missing.add("Đánh giá 1 món");
                if (s.exp() < 50) missing.add("Đạt 50 EXP");
            }
            case "festivalTet" -> {
                if (!s.unlockedThemeKeys().contains("harvestSeason")) missing.add("Mở khóa Mùa Gặt Vàng trước");
                if (s.streakDays() < 2) missing.add("Chuỗi điểm danh 2 ngày");
                if (s.quizBestScore() < 60) missing.add("Quiz >= 60đ");
                if (s.exp() < exp120) missing.add("Đạt " + exp120 + " EXP");
                if (s.level() < 2) missing.add("Cấp độ 2");
            }
            case "countryFrance" -> {
                if (s.badgesCount() < 1) missing.add("1 huy hiệu");
                if (s.completedChallengesCount() < 1) missing.add("1 thử thách hoàn thành");
                if (s.savedRecipesCount() < 3 + extraStep) missing.add("Lưu " + (3 + extraStep) + " công thức");
                if (s.exp() < exp180) missing.add("Đạt " + exp180 + " EXP");
            }
            case "vipSpringBlossom", "vipSummerParadise", "vipGoldenHarvest" -> {
                if (s.savedRecipesCount() < 1 + extraStep) missing.add("Lưu " + (1 + extraStep) + " công thức");
                if (s.streakDays() < 1) missing.add("Điểm danh 1 ngày");
                if (s.exp() < 60) missing.add("Đạt 60 EXP");
            }
            case "vipLunarNewYear", "vipJapanSakura", "vipItalyAmalfi" -> {
                if (s.completedRecipesCount() < 1 + extraStep) missing.add("Hoàn thành " + (1 + extraStep) + " công thức");
                if (s.collectedIngredientsCount() < 3 + extraStep) missing.add("Thu thập " + (3 + extraStep) + " nguyên liệu");
                if (s.exp() < 80) missing.add("Đạt 80 EXP");
            }
            case "bpPinkRoyale", "btsBorahaeDream" -> {
                if (s.quizBestScore() < 60) missing.add("Quiz >= 60đ");
                if (s.savedRecipesCount() < 2 + extraStep) missing.add("Lưu " + (2 + extraStep) + " công thức");
                if (s.exp() < 100) missing.add("Đạt 100 EXP");
            }
            case "bts" -> {
                if (unlockedSpecial < 2) missing.add("Mở trước 2 chủ đề đặc biệt");
                if (!s.unlockedThemeKeys().contains("festivalTet")) missing.add("Mở Lễ Hội Lồng Đèn trước");
                if (s.quizBestScore() < 80) missing.add("Quiz >= 80đ");
                if (s.streakDays() < 3) missing.add("Điểm danh 3 ngày");
                if (s.level() < 4) missing.add("Cấp độ 4");
            }
            case "blackpink" -> {
                if (!s.unlockedThemeKeys().contains("bts")) missing.add("Mở BTS Purple Galaxy trước");
                if (unlockedSpecial < 3) missing.add("Mở trước 3 chủ đề");
                if (s.completedRecipesCount() < 4 + extraStep) missing.add("Hoàn thành " + (4 + extraStep) + " món");
                if (s.badgesCount() < 2) missing.add("2 huy hiệu");
                if (s.exp() < exp320) missing.add("Đạt " + exp320 + " EXP");
            }
            case "btsRoyalStage", "btsEternalUniverse" -> {
                if (!s.unlockedThemeKeys().contains("btsBorahaeDream")) missing.add("Mở BTS Borahae Dream trước");
                if (unlockedSpecial < 2) missing.add("Mở trước 2 chủ đề");
                if (s.streakDays() < 3) missing.add("Điểm danh 3 ngày");
                if (s.exp() < exp260) missing.add("Đạt " + exp260 + " EXP");
            }
            case "bpDiamondStage" -> {
                if (!s.unlockedThemeKeys().contains("bpPinkRoyale")) missing.add("Mở BLACKPINK Pink Royale trước");
                if (s.badgesCount() < 2) missing.add("2 huy hiệu");
                if (s.quizBestScore() < 80) missing.add("Quiz >= 80đ");
                if (s.level() < 4) missing.add("Cấp độ 4");
            }
            default -> {
                // Nhóm lễ hội / mùa / quốc gia bậc trung & cao cấp
                if (s.streakDays() < 2) missing.add("Chuỗi 2 ngày");
                if (s.quizBestScore() < 60) missing.add("Quiz >= 60đ");
                if (s.exp() < 150) missing.add("Đạt 150 EXP");
            }
        }
        return new ThemeRequirementEval(missing.isEmpty(), String.join(", ", missing));
    }

    private Set<String> computeStartedOrDoneTopics(UUID accountId) {
        Set<UUID> doneIds = lessonProgressRepo.findByAccountId(accountId).stream()
                .map(TienTrinhBaiHoc::getLessonId).collect(Collectors.toSet());
        Set<String> res = new HashSet<>();
        for (ChuDeHocNauAn t : getTopicsCached()) {
            if (!t.getLessons().isEmpty() && t.getLessons().stream().anyMatch(l -> doneIds.contains(l.getId()))) {
                res.add(t.getCode());
                res.add(t.getCode() + ":started");
            }
        }
        return res;
    }

    private List<String> detectNewlyUnlockedTopics(String completedTopicCode) {
        List<String> unlocked = new ArrayList<>();
        for (ChuDeHocNauAn t : getTopicsCached()) {
            if ("CONDITION".equalsIgnoreCase(t.getAccessType())
                    && completedTopicCode.equalsIgnoreCase(t.getPrerequisiteTopicCode())) {
                unlocked.add(t.getTitle());
            }
        }
        return unlocked;
    }

    private void createUnlockNotification(UUID accountId, String title, String content, UUID refId) {
        try {
            ThongBao tb = new ThongBao();
            tb.setAccountId(accountId);
            tb.setTitle(title);
            tb.setContent(content);
            tb.setType("learning");
            tb.setRefId(refId);
            notifRepo.save(tb);
        } catch (Exception ignored) { }
    }

    private int countReviewsByUser(UUID accountId) {
        try {
            Integer c = jdbc.queryForObject(
                    "SELECT COUNT(*) FROM danh_gia_cong_thuc WHERE tai_khoan_id = ?",
                    Integer.class, accountId.toString());
            return c == null ? 0 : c;
        } catch (Exception e) {
            return 0;
        }
    }

    private int countBadges(UUID accountId) {
        try {
            Integer c = jdbc.queryForObject(
                    "SELECT COUNT(*) FROM huy_hieu_nguoi_dung WHERE tai_khoan_id = ?",
                    Integer.class, accountId.toString());
            return c == null ? 0 : c;
        } catch (Exception e) {
            return 0;
        }
    }

    private int countCompletedChallenges(UUID accountId) {
        try {
            Integer c = jdbc.queryForObject(
                    "SELECT COUNT(*) FROM tham_gia_thu_thach WHERE tai_khoan_id = ? AND hoan_thanh = 1",
                    Integer.class, accountId.toString());
            return c == null ? 0 : c;
        } catch (Exception e) {
            return 0;
        }
    }
}
