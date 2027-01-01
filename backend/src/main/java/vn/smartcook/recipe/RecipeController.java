package vn.smartcook.recipe;

import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.HttpServletRequest;
import java.math.BigDecimal;
import java.nio.file.Path;
import java.text.Normalizer;
import java.util.*;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.nutrition.HoSoSucKhoe;
import vn.smartcook.nutrition.HoSoSucKhoeRepository;
import vn.smartcook.personalization.DietaryTagClassifier;
import vn.smartcook.personalization.SoThichAnUong;
import vn.smartcook.personalization.SoThichAnUongRepository;
import vn.smartcook.personalization.ThanhVienGiaDinh;
import vn.smartcook.personalization.ThanhVienGiaDinhRepository;

@RestController
@RequestMapping("/api/recipes")
public class RecipeController {
    private final CongThucRepository recipeRepo;
    private final YeuThichRepository favoriteRepo;
    private final TaiKhoanRepository accountRepo;
    private final DanhGiaCongThucRepository reviewRepo;
    private final BoSuuTapCongThucRepository collectionRepo;
    private final BoSuuTapMonAnRepository collectionItemRepo;
    private final GeminiVisionService geminiVisionService;
    private final RecipeImageService recipeImageService;
    private final SoThichAnUongRepository prefRepo;
    private final ThanhVienGiaDinhRepository memberRepo;
    private HoSoSucKhoeRepository healthProfileRepo;
    private BaoCaoCongThucRepository reportRepo;
    private ObjectMapper objectMapper = new ObjectMapper();

    @Autowired(required = false)
    public void setHealthProfileRepo(HoSoSucKhoeRepository healthProfileRepo) {
        this.healthProfileRepo = healthProfileRepo;
    }

    @Autowired(required = false)
    public void setReportRepo(BaoCaoCongThucRepository reportRepo) {
        this.reportRepo = reportRepo;
    }

    @Autowired(required = false)
    public void setObjectMapper(ObjectMapper objectMapper) {
        if (objectMapper != null) this.objectMapper = objectMapper;
    }

    public RecipeController(
            CongThucRepository recipeRepo,
            YeuThichRepository favoriteRepo,
            TaiKhoanRepository accountRepo,
            DanhGiaCongThucRepository reviewRepo,
            BoSuuTapCongThucRepository collectionRepo,
            BoSuuTapMonAnRepository collectionItemRepo,
            GeminiVisionService geminiVisionService,
            RecipeImageService recipeImageService,
            SoThichAnUongRepository prefRepo,
            ThanhVienGiaDinhRepository memberRepo
    ) {
        this.recipeRepo = recipeRepo;
        this.favoriteRepo = favoriteRepo;
        this.accountRepo = accountRepo;
        this.reviewRepo = reviewRepo;
        this.collectionRepo = collectionRepo;
        this.collectionItemRepo = collectionItemRepo;
        this.geminiVisionService = geminiVisionService;
        this.recipeImageService = recipeImageService;
        this.prefRepo = prefRepo;
        this.memberRepo = memberRepo;
    }

    /**
     * Chức năng Module 2 & Module 3: Xem danh sách, tìm theo tên, lọc theo loại món, nguyên liệu,
     * độ khó, yêu thích, nhóm đối tượng (trẻ em / người lớn tuổi / phụ nữ mang thai),
     * chế độ ăn (chay / ít dầu / ít đường / giàu đạm), loại trừ dị ứng và lọc theo hồ sơ gia đình.
     */
    @GetMapping
    public Map<String, Object> listRecipes(
            @RequestParam(required = false) String search,
            @RequestParam(required = false) String category,
            @RequestParam(required = false) String ingredient,
            @RequestParam(required = false) String difficulty,
            @RequestParam(required = false) String audience,
            @RequestParam(required = false) String diet,
            @RequestParam(required = false) String exclude,
            @RequestParam(required = false, defaultValue = "false") boolean familyFit,
            @RequestParam(required = false, defaultValue = "false") boolean favoritesOnly,
            HttpServletRequest request
    ) {
        UUID accountId = getAccountId(request);
        List<CongThuc> list = recipeRepo.findAll();

        Set<UUID> favorites = (accountId != null)
                ? favoriteRepo.findByAccountId(accountId).stream()
                        .map(YeuThichCongThuc::getRecipeId)
                        .collect(Collectors.toSet())
                : Collections.emptySet();

        String normSearch = normalize(search);
        String normCat = normalize(category);
        String normIng = normalize(ingredient);
        String normDiff = normalize(difficulty);

        Set<String> requiredAudiences = new LinkedHashSet<>();
        for (String a : DietaryTagClassifier.splitCsv(audience)) {
            String na = DietaryTagClassifier.normalizeAudience(a);
            if (!na.isEmpty() && !DietaryTagClassifier.AUDIENCE_ADULT.equals(na)) {
                requiredAudiences.add(na);
            }
        }
        Set<String> requiredDiets = new LinkedHashSet<>();
        for (String d : DietaryTagClassifier.splitCsv(diet)) {
            String nd = DietaryTagClassifier.normalizeDiet(d);
            if (!nd.isEmpty()) requiredDiets.add(nd);
        }
        Set<String> excludedTerms = new LinkedHashSet<>(DietaryTagClassifier.splitCsv(exclude));

        if (familyFit && accountId != null) {
            Optional<SoThichAnUong> prefOpt = prefRepo.findById(accountId);
            if (prefOpt.isPresent()) {
                SoThichAnUong pref = prefOpt.get();
                excludedTerms.addAll(DietaryTagClassifier.splitCsv(pref.getAllergies()));
                excludedTerms.addAll(DietaryTagClassifier.splitCsv(pref.getDislikes()));
                for (String d : DietaryTagClassifier.splitCsv(pref.getDiets())) {
                    String nd = DietaryTagClassifier.normalizeDiet(d);
                    if (!nd.isEmpty()) requiredDiets.add(nd);
                }
            }
            for (ThanhVienGiaDinh tv : memberRepo.findByAccountIdOrderByCreatedAtAsc(accountId)) {
                String gt = DietaryTagClassifier.normalizeAudience(tv.getGroupType());
                if (!gt.isEmpty() && !DietaryTagClassifier.AUDIENCE_ADULT.equals(gt)) {
                    requiredAudiences.add(gt);
                }
                excludedTerms.addAll(DietaryTagClassifier.splitCsv(tv.getAllergies()));
                excludedTerms.addAll(DietaryTagClassifier.splitCsv(tv.getDislikes()));
                for (String d : DietaryTagClassifier.splitCsv(tv.getDiets())) {
                    String nd = DietaryTagClassifier.normalizeDiet(d);
                    if (!nd.isEmpty()) requiredDiets.add(nd);
                }
            }
            if (healthProfileRepo != null) {
                Optional<HoSoSucKhoe> hOpt = healthProfileRepo.findById(accountId);
                if (hOpt.isPresent()) {
                    HoSoSucKhoe h = hOpt.get();
                    excludedTerms.addAll(DietaryTagClassifier.splitCsv(h.getAllergies()));
                    excludedTerms.addAll(DietaryTagClassifier.splitCsv(h.getDislikes()));
                    for (String d : DietaryTagClassifier.splitCsv(h.getDietModes())) {
                        String nd = DietaryTagClassifier.normalizeDiet(d);
                        if (!nd.isEmpty()) requiredDiets.add(nd);
                    }
                    if (h.isPregnantOrMedicalCondition()) {
                        requiredAudiences.add(DietaryTagClassifier.AUDIENCE_PREGNANT);
                    }
                }
            }
        }

        List<CongThuc> filtered = list.stream()
                .filter(r -> isVisibleToViewer(r, accountId))
                .filter(r -> !favoritesOnly || favorites.contains(r.getId()))
                .filter(r -> normCat.isEmpty() || "tat ca".equals(normCat)
                        || normalize(r.getCategory()).equals(normCat))
                .filter(r -> normDiff.isEmpty() || "tat ca".equals(normDiff)
                        || matchesDifficulty(r.getDifficulty(), normDiff))
                .filter(r -> {
                    if (normSearch.isEmpty()) return true;
                    if (normalize(r.getName()).contains(normSearch)) return true;
                    if (normalize(r.getDescription()).contains(normSearch)) return true;
                    return r.getIngredients().stream()
                            .anyMatch(i -> normalize(i.getName()).contains(normSearch));
                })
                .filter(r -> normIng.isEmpty()
                        || DietaryTagClassifier.matchesIngredientQuery(r, normIng))
                .filter(r -> {
                    if (requiredAudiences.isEmpty()) return true;
                    List<String> suitable = DietaryTagClassifier.computeSuitableAudiences(r);
                    return suitable.containsAll(requiredAudiences);
                })
                .filter(r -> {
                    if (requiredDiets.isEmpty()) return true;
                    List<String> tags = DietaryTagClassifier.computeDietaryTags(r);
                    return tags.containsAll(requiredDiets);
                })
                .filter(r -> excludedTerms.isEmpty()
                        || DietaryTagClassifier.findConflictingTerms(r, excludedTerms).isEmpty())
                .toList();

        Map<UUID, ReviewSummary> reviewStats = loadReviewSummaries(filtered);

        List<Map<String, Object>> result = filtered.stream()
                .map(r -> toDto(r, favorites.contains(r.getId()), accountId, reviewStats.get(r.getId())))
                .toList();
        return Map.of("recipes", result, "total", result.size());
    }

    /**
     * Bước 1 - Search-First: Tra cứu chính xác / biến thể / món tương tự trong thư viện SmartCook
     * trước khi quyết định có cho phép người dùng nhấn nút tạo bản nháp bằng AI hay không.
     */
    @GetMapping("/discover")
    public Map<String, Object> discoverRecipes(
            @RequestParam String query,
            @RequestParam(required = false) String category,
            @RequestParam(required = false) String difficulty,
            @RequestParam(required = false) String ingredient,
            HttpServletRequest request
    ) {
        UUID viewerId = getAccountId(request);
        String normQ = normalize(query);
        if (normQ.length() < 2) {
            return Map.of(
                    "query", str(query),
                    "matchType", "NONE",
                    "exactMatches", List.of(),
                    "similarMatches", List.of(),
                    "canGenerateWithAi", false,
                    "message", "Vui lòng nhập ít nhất 2 ký tự để tìm công thức."
            );
        }

        List<CongThuc> visible = recipeRepo.findAll().stream()
                .filter(r -> isVisibleToViewer(r, viewerId))
                .filter(r -> isEmptyOrAll(category) || normalize(r.getCategory()).equals(normalize(category)))
                .filter(r -> isEmptyOrAll(difficulty) || matchesDifficulty(r.getDifficulty(), normalize(difficulty)))
                .filter(r -> ingredient == null || ingredient.isBlank()
                        || DietaryTagClassifier.matchesIngredientQuery(r, normalize(ingredient)))
                .toList();

        Set<UUID> favorites = viewerId != null
                ? favoriteRepo.findByAccountId(viewerId).stream().map(YeuThichCongThuc::getRecipeId).collect(Collectors.toSet())
                : Collections.emptySet();
        Map<UUID, ReviewSummary> stats = loadReviewSummaries(visible);

        List<CongThuc> exactEntities = new ArrayList<>();
        List<CongThuc> similarEntities = new ArrayList<>();
        List<String> queryTokens = Arrays.stream(normQ.split("\\s+"))
                .filter(t -> t.length() >= 2 && !Set.of("mon", "cach", "lam", "nau").contains(t))
                .toList();

        for (CongThuc r : visible) {
            String normName = normalize(r.getName());
            String normDesc = normalize(r.getDescription());
            if (normName.contains(normQ) || normQ.equals(normName)) {
                exactEntities.add(r);
                continue;
            }
            // Không tự coi món tương tự (ví dụ Bánh -> Bánh mì / Bánh bò) là chính xác món cần tìm
            long hitCount = queryTokens.stream().filter(t -> normName.contains(t) || normDesc.contains(t)).count();
            boolean anyIngMatch = r.getIngredients().stream().anyMatch(i -> normalize(i.getName()).contains(normQ));
            if (hitCount > 0 || anyIngMatch) {
                similarEntities.add(r);
            }
        }

        List<Map<String, Object>> exactDtos = exactEntities.stream()
                .map(r -> toDto(r, favorites.contains(r.getId()), viewerId, stats.get(r.getId())))
                .toList();
        List<Map<String, Object>> similarDtos = similarEntities.stream()
                .limit(6)
                .map(r -> toDto(r, favorites.contains(r.getId()), viewerId, stats.get(r.getId())))
                .toList();

        String matchType = !exactDtos.isEmpty() ? "EXACT" : (!similarDtos.isEmpty() ? "SIMILAR" : "NONE");
        String message = switch (matchType) {
            case "EXACT" -> "Tìm thấy " + exactDtos.size() + " công thức khớp với \"" + query.trim() + "\" trong thư viện SmartCook.";
            case "SIMILAR" -> "Món \"" + query.trim() + "\" hiện chưa có công thức xác thực trong thư viện SmartCook. Dưới đây là "
                    + similarDtos.size() + " món tương tự để tham khảo, hoặc bạn có thể yêu cầu AI tạo bản nháp.";
            default -> "Món \"" + query.trim() + "\" hiện chưa có công thức xác thực trong thư viện SmartCook. Bạn có thể yêu cầu AI tạo bản nháp công thức để tham khảo.";
        };

        return Map.of(
                "query", query.trim(),
                "matchType", matchType,
                "exactMatches", exactDtos,
                "similarMatches", similarDtos,
                "canGenerateWithAi", true,
                "message", message
        );
    }

    /**
     * Tạo bản nháp công thức bằng Gemini AI (CHỈ trả về bản nháp đã kiểm duyệt chất lượng,
     * KHÔNG tự động lưu vào thư viện công khai chung).
     */
    @PostMapping("/ai-search")
    public ResponseEntity<Map<String, Object>> aiSearchRecipes(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID viewerId = requireAccountId(request, "Vui lòng đăng nhập để sử dụng AI tạo công thức.");
        String query = str(body.get("query"));
        if (query.length() < 2) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập từ khóa món ăn (ít nhất 2 ký tự).");
        }
        String category = str(body.get("category"));
        String difficulty = str(body.get("difficulty"));
        String ingredient = str(body.get("ingredient"));
        String requestedAudience = str(body.get("audience"));

        Set<String> excludedForAi = new LinkedHashSet<>();
        Set<String> targetAudiencesForAi = new LinkedHashSet<>();
        if (!requestedAudience.isEmpty()) {
            targetAudiencesForAi.add(requestedAudience);
        }
        collectFamilyDietaryConstraints(viewerId, excludedForAi, targetAudiencesForAi);

        List<CongThuc> existing = recipeRepo.findAll().stream()
                .filter(r -> isVisibleToViewer(r, viewerId))
                .toList();
        List<String> existingNames = existing.stream().map(CongThuc::getName).toList();

        GeminiVisionService.AiRecipeGenerationResult genResult =
                geminiVisionService.generateRecipesWithStatus(
                        query,
                        category,
                        difficulty,
                        ingredient,
                        existingNames,
                        new ArrayList<>(excludedForAi),
                        new ArrayList<>(targetAudiencesForAi)
                );

        if (!genResult.success()) {
            String errCode = genResult.errorCode() != null ? genResult.errorCode() : "MODEL_UNAVAILABLE";
            if ("INSUFFICIENT_RELIABLE_INFO".equals(errCode)) {
                Map<String, Object> emptyResp = new LinkedHashMap<>();
                emptyResp.put("status", "INSUFFICIENT_RELIABLE_INFO");
                emptyResp.put("errorCode", errCode);
                emptyResp.put("retryable", true);
                emptyResp.put("recipes", List.of());
                emptyResp.put("drafts", List.of());
                emptyResp.put("addedCount", 0);
                emptyResp.put("generatedCount", 0);
                emptyResp.put("savedToPublic", false);
                emptyResp.put("message", genResult.errorMessage());
                return ResponseEntity.ok(emptyResp);
            }

            HttpStatus httpStatus = switch (errCode) {
                case "API_KEY_MISSING", "API_KEY_INVALID" -> HttpStatus.SERVICE_UNAVAILABLE;
                case "QUOTA_EXCEEDED" -> HttpStatus.TOO_MANY_REQUESTS;
                case "TIMEOUT" -> HttpStatus.GATEWAY_TIMEOUT;
                case "VALIDATION_FAILED", "INVALID_JSON" -> HttpStatus.UNPROCESSABLE_ENTITY;
                default -> HttpStatus.BAD_GATEWAY;
            };
            Map<String, Object> errResp = new LinkedHashMap<>();
            errResp.put("status", "ERROR");
            errResp.put("errorCode", errCode);
            errResp.put("retryable", !"API_KEY_MISSING".equals(errCode) && !"API_KEY_INVALID".equals(errCode));
            errResp.put("recipes", List.of());
            errResp.put("drafts", List.of());
            errResp.put("addedCount", 0);
            errResp.put("generatedCount", 0);
            errResp.put("savedToPublic", false);
            errResp.put("message", genResult.errorMessage());
            return ResponseEntity.status(httpStatus).body(errResp);
        }

        List<Map<String, Object>> draftDtos = new ArrayList<>();
        Set<String> seenDraftNames = new LinkedHashSet<>();
        for (GeminiVisionService.GeneratedRecipe gr : genResult.recipes()) {
            String normName = normalize(gr.name());
            if (normName.isEmpty() || !seenDraftNames.add(normName)) continue;
            var valResult = AiRecipeValidator.validate(gr, query, ingredient, new ArrayList<>(excludedForAi));
            if (!valResult.valid()) continue;
            draftDtos.add(toAiDraftDto(gr, valResult));
        }

        if (draftDtos.isEmpty()) {
            Map<String, Object> emptyResp = new LinkedHashMap<>();
            emptyResp.put("status", "INSUFFICIENT_RELIABLE_INFO");
            emptyResp.put("errorCode", "VALIDATION_FAILED");
            emptyResp.put("retryable", true);
            emptyResp.put("recipes", List.of());
            emptyResp.put("drafts", List.of());
            emptyResp.put("addedCount", 0);
            emptyResp.put("generatedCount", 0);
            emptyResp.put("savedToPublic", false);
            emptyResp.put("message", "Không tìm thấy bản nháp AI nào đạt chuẩn đối chiếu nguyên liệu và bước nấu cho \"" + query + "\".");
            return ResponseEntity.ok(emptyResp);
        }

        String sourceLabel = genResult.modelUsed() != null && !genResult.modelUsed().isBlank()
                ? "Gemini AI (" + genResult.modelUsed() + ")"
                : "Gemini AI";
        Map<String, Object> okResp = new LinkedHashMap<>();
        okResp.put("status", "SUCCESS");
        okResp.put("errorCode", "NONE");
        okResp.put("retryable", false);
        okResp.put("recipes", draftDtos);
        okResp.put("drafts", draftDtos);
        okResp.put("addedCount", 0);
        okResp.put("generatedCount", draftDtos.size());
        okResp.put("savedToPublic", false);
        okResp.put("source", sourceLabel);
        okResp.put("message", "Đã tạo " + draftDtos.size() + " bản nháp công thức cho \"" + query + "\" (AI đề xuất – Cần kiểm tra).");
        return ResponseEntity.ok(okResp);
    }

    /**
     * Người dùng yêu cầu AI điều chỉnh bản nháp (bớt ngọt, thay nguyên liệu, đổi khẩu phần...) trước khi lưu.
     */
    @PostMapping("/ai-adjust")
    public ResponseEntity<Map<String, Object>> adjustAiDraft(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID viewerId = requireAccountId(request, "Vui lòng đăng nhập để điều chỉnh công thức AI.");
        @SuppressWarnings("unchecked")
        Map<String, Object> currentDraft = body.get("draft") instanceof Map<?, ?> m
                ? (Map<String, Object>) m
                : null;
        String instruction = str(body.get("instruction"));
        if (currentDraft == null || instruction.length() < 2) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng cung cấp bản nháp và yêu cầu điều chỉnh cụ thể.");
        }

        Set<String> excludedForAi = new LinkedHashSet<>();
        collectFamilyDietaryConstraints(viewerId, excludedForAi, new LinkedHashSet<>());

        GeminiVisionService.AiRecipeGenerationResult res = geminiVisionService.adjustAiRecipeDraft(
                currentDraft, instruction, new ArrayList<>(excludedForAi));
        if (!res.success() || res.recipes().isEmpty()) {
            return ResponseEntity.status(HttpStatus.UNPROCESSABLE_ENTITY).body(Map.of(
                    "status", "ERROR",
                    "errorCode", res.errorCode(),
                    "message", res.errorMessage()
            ));
        }
        GeminiVisionService.GeneratedRecipe updated = res.recipes().get(0);
        String dishName = str(currentDraft.get("name"));
        var valResult = AiRecipeValidator.validate(updated, dishName.isEmpty() ? updated.name() : dishName, null, new ArrayList<>(excludedForAi));
        if (!valResult.valid()) {
            return ResponseEntity.status(HttpStatus.UNPROCESSABLE_ENTITY).body(Map.of(
                    "status", "ERROR",
                    "errorCode", "VALIDATION_FAILED",
                    "message", "Bản điều chỉnh chưa đạt chuẩn: " + valResult.summaryText()
            ));
        }
        Map<String, Object> updatedDto = toAiDraftDto(updated, valResult);
        return ResponseEntity.ok(Map.of(
                "status", "SUCCESS",
                "draft", updatedDto,
                "message", "Đã điều chỉnh bản nháp \"" + updated.name() + "\" theo yêu cầu của bạn."
        ));
    }

    /**
     * Lưu bản nháp AI (hoặc bản nháp đã chỉnh sửa) vào kho cá nhân của người dùng (privacy = private),
     * KHÔNG tự động công khai vào thư viện chung.
     */
    @PostMapping("/ai-save")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> saveAiDraftToPersonalLibrary(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập để lưu công thức vào kho cá nhân.");
        TaiKhoan owner = accountRepo.findById(accountId)
                .filter(TaiKhoan::isActive)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tài khoản."));

        String name = str(body.get("name"));
        if (name.length() < 2 || name.length() > 200) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên món ăn phải từ 2 đến 200 ký tự.");
        }
        String category = str(body.get("category"));
        if (category.isEmpty()) category = "Bữa tối";
        String difficulty = str(body.get("difficulty"));
        if (difficulty.isEmpty()) difficulty = "Dễ";
        int prepMinutes = clampInt(body.get("prepMinutes"), 10, 0, 300);
        int cookMinutes = clampInt(body.get("cookMinutes"), 15, 1, 480);
        int minutes = Math.max(1, prepMinutes + cookMinutes);
        int cost = clampInt(body.get("cost"), 0, 0, 50_000_000);
        int servings = clampInt(body.get("servings"), 2, 1, 20);
        String description = str(body.get("description"));
        if (description.isEmpty()) description = "Công thức AI lưu trong bộ sưu tập cá nhân.";
        if (description.length() > 1000) description = description.substring(0, 1000);

        List<GeminiVisionService.GeneratedRecipeIngredient> valIngs = new ArrayList<>();
        CongThuc recipe = new CongThuc();
        recipe.setAuthor(owner);
        recipe.setName(name);
        recipe.setCategory(category);
        recipe.setPrepMinutes(prepMinutes);
        recipe.setMinutes(minutes);
        recipe.setDifficulty(difficulty);
        recipe.setCost(cost);
        recipe.setServings(servings);
        recipe.setDescription(description);
        // Không gắn ảnh chưa xác minh; giữ chế độ cá nhân PRIVATE
        recipe.setImageUrl(null);
        recipe.setThumbnailUrl(null);
        recipe.setVerificationStatus("PENDING");
        recipe.setPrivacy("private");
        recipe.setRecipeSource("AI_PERSONAL");
        recipe.setContentVerificationStatus("AI_UNVERIFIED");

        List<NguyenLieuCongThuc> ingEntities = new ArrayList<>();
        if (body.get("ingredients") instanceof List<?> rawIngs) {
            for (Object item : rawIngs) {
                if (item instanceof Map<?, ?> m) {
                    String ingName = str(m.get("name"));
                    if (ingName.isEmpty()) continue;
                    double amt = m.get("amount") instanceof Number num ? num.doubleValue() : 0.0;
                    if (amt <= 0) {
                        throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                                "Định lượng của \"" + ingName + "\" phải lớn hơn 0.");
                    }
                    String unit = str(m.get("unit"));
                    if (unit.isEmpty()) unit = "phần";
                    String role = str(m.get("role"));

                    valIngs.add(new GeminiVisionService.GeneratedRecipeIngredient(ingName, amt, unit, role));
                    NguyenLieuCongThuc nl = new NguyenLieuCongThuc();
                    nl.setRecipe(recipe);
                    nl.setName(ingName.length() > 150 ? ingName.substring(0, 150) : ingName);
                    nl.setAmount(BigDecimal.valueOf(amt));
                    nl.setUnit(unit.length() > 30 ? unit.substring(0, 30) : unit);
                    ingEntities.add(nl);
                }
            }
        }

        List<BuocNau> stepEntities = new ArrayList<>();
        List<String> valSteps = new ArrayList<>();
        if (body.get("steps") instanceof List<?> rawSteps) {
            int idx = 1;
            int stepCount = Math.max(1, rawSteps.size());
            for (Object s : rawSteps) {
                String content = str(s);
                if (content.isEmpty()) continue;
                valSteps.add(content);
                BuocNau step = new BuocNau();
                step.setRecipe(recipe);
                step.setStepNumber(idx);
                step.setTitle("Bước " + idx);
                step.setContent(content.length() > 2000 ? content.substring(0, 2000) : content);
                step.setMinutes(Math.max(1, cookMinutes / stepCount));
                stepEntities.add(step);
                idx++;
            }
        }

        var check = AiRecipeValidator.validate(
                new GeminiVisionService.GeneratedRecipe(
                        name, category, prepMinutes, cookMinutes, difficulty, cost, servings,
                        description, "", valIngs, valSteps),
                name,
                null,
                List.of()
        );
        if (!check.valid()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Công thức chưa đạt chuẩn để lưu: " + check.summaryText());
        }

        recipe.setIngredients(ingEntities);
        recipe.setSteps(stepEntities);
        applyOptionalMetadataToEntity(recipe, body);

        CongThuc saved = recipeRepo.save(recipe);

        String colIdStr = str(body.get("collectionId"));
        if (!colIdStr.isEmpty()) {
            try {
                UUID colId = UUID.fromString(colIdStr);
                collectionRepo.findByIdAndAccountId(colId, accountId).ifPresent(col -> {
                    if (!collectionItemRepo.existsByCollectionIdAndRecipeId(col.getId(), saved.getId())) {
                        collectionItemRepo.save(new BoSuuTapMonAn(col.getId(), saved.getId()));
                    }
                });
            } catch (IllegalArgumentException ignored) { }
        }

        return Map.of(
                "status", "CREATED",
                "recipe", toDto(saved, false, accountId, ReviewSummary.EMPTY),
                "message", "Đã lưu công thức AI vào kho cá nhân của bạn."
        );
    }

    /**
     * Người dùng báo cáo công thức hoặc bản nháp AI chưa chính xác.
     */
    @PostMapping("/report")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> reportInaccurateRecipe(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID viewerId = getAccountId(request);
        String dishName = str(body.get("dishName"));
        if (dishName.isEmpty()) dishName = str(body.get("name"));
        String reason = str(body.get("reason"));
        if (dishName.isEmpty() || reason.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng chọn lý do báo cáo và tên món.");
        }
        String details = str(body.get("details"));
        String source = str(body.get("recipeSource"));
        if (source.isEmpty()) source = "AI_GENERATED";

        UUID recipeUuid = null;
        String rawId = str(body.get("recipeId"));
        if (!rawId.isEmpty() && !rawId.startsWith("ai-draft-")) {
            try {
                recipeUuid = UUID.fromString(rawId);
            } catch (IllegalArgumentException ignored) { }
        }

        String reportId = UUID.randomUUID().toString();
        if (reportRepo != null) {
            BaoCaoCongThuc report = new BaoCaoCongThuc();
            report.setRecipeId(recipeUuid);
            report.setAccountId(viewerId);
            report.setDishName(dishName.length() > 200 ? dishName.substring(0, 200) : dishName);
            report.setRecipeSource(source.length() > 30 ? source.substring(0, 30) : source);
            report.setReason(reason.length() > 120 ? reason.substring(0, 120) : reason);
            report.setDetails(details.length() > 1500 ? details.substring(0, 1500) : details);
            if (body.get("snapshot") != null) {
                try {
                    report.setSnapshotJson(objectMapper.writeValueAsString(body.get("snapshot")));
                } catch (Exception ignored) { }
            }
            report = reportRepo.save(report);
            reportId = report.getId().toString();
        }
        return Map.of(
                "reported", true,
                "reportId", reportId,
                "message", "SmartCook đã ghi nhận báo cáo để rà soát và cải thiện độ chính xác công thức."
        );
    }

    private void collectFamilyDietaryConstraints(
            UUID viewerId,
            Set<String> excludedForAi,
            Set<String> targetAudiencesForAi
    ) {
        if (viewerId == null) return;
        prefRepo.findById(viewerId).ifPresent(pref -> {
            excludedForAi.addAll(DietaryTagClassifier.splitCsv(pref.getAllergies()));
            excludedForAi.addAll(DietaryTagClassifier.splitCsv(pref.getDislikes()));
        });
        for (ThanhVienGiaDinh tv : memberRepo.findByAccountIdOrderByCreatedAtAsc(viewerId)) {
            String gt = DietaryTagClassifier.normalizeAudience(tv.getGroupType());
            if (!gt.isEmpty() && !DietaryTagClassifier.AUDIENCE_ADULT.equals(gt)) {
                targetAudiencesForAi.add(switch (gt) {
                    case DietaryTagClassifier.AUDIENCE_CHILDREN -> "Trẻ em";
                    case DietaryTagClassifier.AUDIENCE_ELDERLY -> "Người lớn tuổi";
                    case DietaryTagClassifier.AUDIENCE_PREGNANT -> "Phụ nữ mang thai";
                    default -> gt;
                });
            }
            excludedForAi.addAll(DietaryTagClassifier.splitCsv(tv.getAllergies()));
            excludedForAi.addAll(DietaryTagClassifier.splitCsv(tv.getDislikes()));
        }
        if (healthProfileRepo != null) {
            healthProfileRepo.findById(viewerId).ifPresent(h -> {
                excludedForAi.addAll(DietaryTagClassifier.splitCsv(h.getAllergies()));
                excludedForAi.addAll(DietaryTagClassifier.splitCsv(h.getDislikes()));
                if (h.isPregnantOrMedicalCondition()) {
                    targetAudiencesForAi.add("Phụ nữ mang thai");
                }
            });
        }
    }

    private Map<String, Object> toAiDraftDto(
            GeminiVisionService.GeneratedRecipe gr,
            AiRecipeValidator.ValidationResult validation
    ) {
        CongThuc temp = new CongThuc();
        temp.setId(UUID.randomUUID());
        temp.setName(gr.name());
        temp.setCategory(gr.category());
        temp.setPrepMinutes(gr.prepMinutes());
        temp.setMinutes(Math.max(1, gr.prepMinutes() + gr.cookMinutes()));
        temp.setDifficulty(gr.difficulty());
        temp.setCost(gr.cost());
        temp.setServings(gr.servings());
        temp.setDescription(gr.description());
        temp.setPrivacy("private");
        temp.setRecipeSource("AI_GENERATED");
        temp.setContentVerificationStatus("AI_UNVERIFIED");
        temp.setVerificationStatus("PENDING");

        List<NguyenLieuCongThuc> ings = new ArrayList<>();
        List<Map<String, Object>> ingDtos = new ArrayList<>();
        for (GeminiVisionService.GeneratedRecipeIngredient ing : gr.ingredients()) {
            NguyenLieuCongThuc nl = new NguyenLieuCongThuc();
            nl.setRecipe(temp);
            nl.setName(ing.name());
            nl.setAmount(BigDecimal.valueOf(ing.amount()));
            nl.setUnit(ing.unit());
            ings.add(nl);

            Map<String, Object> im = new LinkedHashMap<>();
            im.put("name", ing.name());
            im.put("amount", ing.amount());
            im.put("unit", ing.unit());
            im.put("role", ing.role() != null ? ing.role() : "");
            ingDtos.add(im);
        }
        temp.setIngredients(ings);

        List<BuocNau> stepEntities = new ArrayList<>();
        int idx = 1;
        int stepCount = Math.max(1, gr.steps().size());
        for (String s : gr.steps()) {
            BuocNau b = new BuocNau();
            b.setRecipe(temp);
            b.setStepNumber(idx);
            b.setTitle("Bước " + idx);
            b.setContent(s);
            b.setMinutes(Math.max(1, gr.cookMinutes() / stepCount));
            stepEntities.add(b);
            idx++;
        }
        temp.setSteps(stepEntities);

        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", "ai-draft-" + temp.getId());
        dto.put("name", gr.name());
        dto.put("category", gr.category());
        dto.put("minutes", temp.getMinutes());
        dto.put("prepMinutes", gr.prepMinutes());
        dto.put("cookMinutes", gr.cookMinutes());
        dto.put("difficulty", gr.difficulty());
        dto.put("cost", gr.cost());
        dto.put("servings", gr.servings());
        dto.put("description", gr.description());
        dto.put("saved", false);
        dto.put("rating", 0.0);
        dto.put("reviewCount", 0);
        dto.put("dietaryTags", DietaryTagClassifier.computeDietaryTags(temp));
        dto.put("suitableFor", DietaryTagClassifier.computeSuitableAudiences(temp));
        dto.put("imageUrl", null);
        dto.put("thumbnailUrl", null);
        dto.put("imageType", null);
        dto.put("verificationStatus", "PENDING");
        dto.put("imageSource", null);
        dto.put("licenseInformation", null);
        dto.put("isAiGeneratedImage", false);
        dto.put("recipeSource", "AI_GENERATED");
        dto.put("contentVerificationStatus", "AI_UNVERIFIED");
        dto.put("isAiDraft", true);
        dto.put("authorId", null);
        dto.put("authorName", "SmartCook AI (Bản nháp)");
        dto.put("authorAvatarUrl", null);
        dto.put("isOwner", true);
        dto.put("privacyKey", "private");
        dto.put("privacy", "Bản nháp AI (Chưa lưu)");
        dto.put("createdAt", null);
        dto.put("ingredients", ingDtos);
        dto.put("steps", gr.steps());

        List<Integer> stepDurations = new ArrayList<>();
        List<Map<String, Object>> detailedSteps = new ArrayList<>();
        if (gr.detailedSteps() != null && !gr.detailedSteps().isEmpty()) {
            for (var ds : gr.detailedSteps()) {
                stepDurations.add(Math.max(1, ds.minutes()));
                Map<String, Object> sm = new LinkedHashMap<>();
                sm.put("action", ds.action());
                sm.put("instruction", ds.instruction());
                sm.put("ingredientsUsed", ds.ingredientsUsed() != null ? ds.ingredientsUsed() : List.of());
                sm.put("minutes", ds.minutes());
                sm.put("doneCue", ds.doneCue());
                detailedSteps.add(sm);
            }
        } else {
            for (int i = 0; i < gr.steps().size(); i++) {
                stepDurations.add(Math.max(1, gr.cookMinutes() / stepCount));
            }
        }
        dto.put("stepDurations", stepDurations);
        dto.put("detailedSteps", detailedSteps);
        dto.put("tools", gr.tools() != null ? gr.tools() : List.of());
        dto.put("tips", gr.tips() != null ? gr.tips() : List.of());
        dto.put("safetyNotes", gr.safetyNotes() != null ? gr.safetyNotes() : "");
        dto.put("regionVariantsNote", gr.regionVariantsNote() != null ? gr.regionVariantsNote() : "");
        if (gr.nutritionEstimate() != null) {
            dto.put("nutritionEstimate", Map.of(
                    "calories", gr.nutritionEstimate().calories(),
                    "protein", gr.nutritionEstimate().protein(),
                    "carbs", gr.nutritionEstimate().carbs(),
                    "fat", gr.nutritionEstimate().fat(),
                    "isEstimate", true,
                    "note", gr.nutritionEstimate().note()
            ));
        } else {
            dto.put("nutritionEstimate", null);
        }
        dto.put("validationSummary", validation.summaryText());
        dto.put("validationWarnings", validation.warnings());
        return dto;
    }

    private void applyOptionalMetadataToEntity(CongThuc recipe, Map<String, Object> body) {
        try {
            if (body.get("tools") instanceof List<?> toolsList && !toolsList.isEmpty()) {
                recipe.setToolsJson(objectMapper.writeValueAsString(toolsList));
            }
            if (body.get("tips") instanceof List<?> tipsList && !tipsList.isEmpty()) {
                List<String> lines = tipsList.stream().map(RecipeController::str).filter(s -> !s.isEmpty()).toList();
                String joined = String.join("\n", lines);
                recipe.setTips(joined.length() > 2000 ? joined.substring(0, 2000) : joined);
            } else if (body.get("tips") instanceof String s && !s.isBlank()) {
                recipe.setTips(s.trim().length() > 2000 ? s.trim().substring(0, 2000) : s.trim());
            }
            String safety = str(body.get("safetyNotes"));
            if (!safety.isEmpty()) {
                recipe.setSafetyNotes(safety.length() > 1000 ? safety.substring(0, 1000) : safety);
            }
            String variants = str(body.get("regionVariantsNote"));
            if (!variants.isEmpty()) {
                recipe.setRegionVariantsNote(variants.length() > 1000 ? variants.substring(0, 1000) : variants);
            }
            if (body.get("nutritionEstimate") instanceof Map<?, ?> nMap) {
                recipe.setNutritionEstimateJson(objectMapper.writeValueAsString(nMap));
            }
        } catch (Exception ignored) { }
    }

    private static boolean isEmptyOrAll(String val) {
        String n = normalize(val);
        return n.isEmpty() || "tat ca".equals(n);
    }

    @GetMapping("/images/{filename:.+}")
    public ResponseEntity<Resource> serveRecipeImage(@PathVariable String filename) {
        Path file = recipeImageService.resolveStoredImage(filename)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy ảnh món ăn."));
        String contentType = RecipeImageService.resolveImageContentType(file, filename);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(contentType))
                .cacheControl(CacheControl.maxAge(java.time.Duration.ofDays(1)).cachePublic())
                .body(new FileSystemResource(file));
    }

    /**
     * Chức năng 10: Danh sách món ăn yêu thích của người dùng hiện tại.
     */
    @GetMapping("/favorites")
    public Map<String, Object> listFavorites(HttpServletRequest request) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập để xem món yêu thích.");
        Set<UUID> favIds = favoriteRepo.findByAccountId(accountId).stream()
                .map(YeuThichCongThuc::getRecipeId)
                .collect(Collectors.toSet());
        if (favIds.isEmpty()) {
            return Map.of("recipes", List.of(), "total", 0);
        }
        List<CongThuc> favRecipes = recipeRepo.findAllById(favIds).stream()
                .filter(r -> isVisibleToViewer(r, accountId))
                .toList();
        Map<UUID, ReviewSummary> stats = loadReviewSummaries(favRecipes);
        List<Map<String, Object>> dtos = favRecipes.stream()
                .map(r -> toDto(r, true, accountId, stats.get(r.getId())))
                .toList();
        return Map.of("recipes", dtos, "total", dtos.size());
    }

    /**
     * Chức năng 12: Xem danh sách bộ sưu tập cá nhân của người dùng.
     */
    @GetMapping("/collections")
    @Transactional
    public Map<String, Object> listCollections(HttpServletRequest request) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập để xem bộ sưu tập cá nhân.");
        List<BoSuuTapCongThuc> collections = collectionRepo.findByAccountIdOrderByCreatedAtAsc(accountId);
        if (collections.isEmpty()) {
            BoSuuTapCongThuc def = new BoSuuTapCongThuc();
            def.setAccountId(accountId);
            def.setName("Món ngon của tôi");
            def.setDescription("Bộ sưu tập công thức nấu ăn yêu thích của bạn.");
            collections = List.of(collectionRepo.save(def));
        }

        Map<UUID, List<String>> itemsByCol = loadCollectionItemsMap(collections);

        List<Map<String, Object>> dtos = collections.stream()
                .map(col -> toCollectionDto(col, itemsByCol.getOrDefault(col.getId(), List.of())))
                .toList();
        return Map.of("collections", dtos, "total", dtos.size());
    }

    /**
     * Xem các bộ sưu tập công thức công khai từ cộng đồng (Chức năng 9.36).
     */
    @GetMapping("/collections/public")
    public Map<String, Object> listPublicCollections() {
        List<BoSuuTapCongThuc> cols = collectionRepo.findByIsPublicTrueOrderByCreatedAtDesc();
        if (cols.isEmpty()) return Map.of("collections", List.of(), "total", 0);
        Map<UUID, List<String>> itemsByCol = loadCollectionItemsMap(cols);
        Map<UUID, String> authorNames = new HashMap<>();
        Set<UUID> ownerIds = cols.stream().map(BoSuuTapCongThuc::getAccountId).collect(Collectors.toSet());
        for (TaiKhoan tk : accountRepo.findAllById(ownerIds)) {
            authorNames.put(tk.getId(), tk.getFullName());
        }
        List<Map<String, Object>> dtos = cols.stream().map(col -> {
            Map<String, Object> m = new LinkedHashMap<>(toCollectionDto(col, itemsByCol.getOrDefault(col.getId(), List.of())));
            m.put("authorName", authorNames.getOrDefault(col.getAccountId(), "Đầu bếp SmartCook"));
            return m;
        }).toList();
        return Map.of("collections", dtos, "total", dtos.size());
    }

    private Map<UUID, List<String>> loadCollectionItemsMap(List<BoSuuTapCongThuc> collections) {
        List<UUID> colIds = collections.stream().map(BoSuuTapCongThuc::getId).toList();
        Map<UUID, List<String>> itemsByCol = new HashMap<>();
        if (colIds.isEmpty()) return itemsByCol;
        for (BoSuuTapMonAn link : collectionItemRepo.findByCollectionIdIn(colIds)) {
            itemsByCol.computeIfAbsent(link.getCollectionId(), k -> new ArrayList<>())
                    .add(link.getRecipeId().toString());
        }
        return itemsByCol;
    }

    /**
     * Chức năng 12 & 9.36: Tạo bộ sưu tập công thức (cá nhân hoặc công khai).
     */
    @PostMapping("/collections")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> createCollection(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập để tạo bộ sưu tập.");
        String name = str(body.get("name"));
        if (name.length() < 2 || name.length() > 120) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên bộ sưu tập phải dài từ 2 đến 120 ký tự.");
        }
        String description = str(body.get("description"));
        if (description.length() > 400) description = description.substring(0, 400);
        boolean makePublic = Boolean.TRUE.equals(body.get("isPublic"));

        BoSuuTapCongThuc col = new BoSuuTapCongThuc();
        col.setAccountId(accountId);
        col.setName(name);
        col.setDescription(description.isEmpty() ? null : description);
        col.setPublic(makePublic);
        col = collectionRepo.save(col);

        return Map.of(
                "collection", toCollectionDto(col, List.of()),
                "message", "Đã tạo bộ sưu tập \"" + col.getName() + "\"."
        );
    }

    @PatchMapping("/collections/{collectionId}/visibility")
    @Transactional
    public Map<String, Object> toggleCollectionVisibility(
            @PathVariable UUID collectionId,
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập.");
        BoSuuTapCongThuc col = collectionRepo.findByIdAndAccountId(collectionId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bộ sưu tập."));
        boolean next = (body != null && body.get("isPublic") instanceof Boolean b) ? b : !col.isPublic();
        col.setPublic(next);
        col = collectionRepo.save(col);
        List<String> recipeIds = collectionItemRepo.findByCollectionIdOrderByCreatedAtDesc(collectionId).stream()
                .map(link -> link.getRecipeId().toString()).toList();
        return Map.of(
                "collection", toCollectionDto(col, recipeIds),
                "message", next ? "Đã chuyển bộ sưu tập sang Công khai." : "Đã chuyển bộ sưu tập sang Riêng tư."
        );
    }

    /**
     * Chức năng 12: Xóa bộ sưu tập cá nhân.
     */
    @DeleteMapping("/collections/{collectionId}")
    @Transactional
    public Map<String, Object> deleteCollection(@PathVariable UUID collectionId, HttpServletRequest request) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập.");
        BoSuuTapCongThuc col = collectionRepo.findByIdAndAccountId(collectionId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bộ sưu tập."));
        collectionItemRepo.deleteByCollectionId(col.getId());
        collectionRepo.delete(col);
        return Map.of("deleted", true, "message", "Đã xóa bộ sưu tập.");
    }

    /**
     * Chức năng 12: Thêm hoặc gỡ công thức khỏi một bộ sưu tập cá nhân.
     */
    @PostMapping("/collections/{collectionId}/recipes/{recipeId}")
    @Transactional
    public Map<String, Object> toggleRecipeInCollection(
            @PathVariable UUID collectionId,
            @PathVariable UUID recipeId,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập để lưu vào bộ sưu tập.");
        BoSuuTapCongThuc col = collectionRepo.findByIdAndAccountId(collectionId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bộ sưu tập."));
        CongThuc recipe = recipeRepo.findById(recipeId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        if (!isVisibleToViewer(recipe, accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Không thể lưu công thức riêng tư của người khác.");
        }

        boolean exists = collectionItemRepo.existsByCollectionIdAndRecipeId(collectionId, recipeId);
        boolean inCollection;
        String msg;
        if (exists) {
            collectionItemRepo.deleteByCollectionIdAndRecipeId(collectionId, recipeId);
            inCollection = false;
            msg = "Đã gỡ \"" + recipe.getName() + "\" khỏi bộ sưu tập \"" + col.getName() + "\".";
        } else {
            collectionItemRepo.save(new BoSuuTapMonAn(collectionId, recipeId));
            inCollection = true;
            msg = "Đã lưu \"" + recipe.getName() + "\" vào bộ sưu tập \"" + col.getName() + "\".";
        }

        List<String> recipeIds = collectionItemRepo.findByCollectionIdOrderByCreatedAtDesc(collectionId).stream()
                .map(link -> link.getRecipeId().toString())
                .toList();

        return Map.of(
                "inCollection", inCollection,
                "collectionId", collectionId.toString(),
                "recipeId", recipeId.toString(),
                "recipeIds", recipeIds,
                "message", msg
        );
    }

    @GetMapping("/user/{userId}")
    public Map<String, Object> listUserRecipes(
            @PathVariable UUID userId,
            @RequestParam(defaultValue = "all") String privacy,
            HttpServletRequest request
    ) {
        UUID viewerId = getAccountId(request);
        boolean isOwner = viewerId != null && viewerId.equals(userId);
        String normPrivacy = privacy == null ? "all" : privacy.trim().toLowerCase(Locale.ROOT);

        if ("private".equals(normPrivacy) && !isOwner) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền xem công thức riêng tư của người khác.");
        }

        List<CongThuc> list;
        if (!isOwner || "public".equals(normPrivacy)) {
            list = recipeRepo.findByAuthorIdAndPrivacyOrderByCreatedAtDesc(userId, "public");
        } else if ("private".equals(normPrivacy)) {
            list = recipeRepo.findByAuthorIdAndPrivacyOrderByCreatedAtDesc(userId, "private");
        } else {
            list = recipeRepo.findByAuthorIdOrderByCreatedAtDesc(userId);
        }

        Set<UUID> favorites = (viewerId != null)
                ? favoriteRepo.findByAccountId(viewerId).stream().map(YeuThichCongThuc::getRecipeId).collect(Collectors.toSet())
                : Collections.emptySet();
        Map<UUID, ReviewSummary> stats = loadReviewSummaries(list);

        List<Map<String, Object>> dtos = list.stream()
                .map(r -> toDto(r, favorites.contains(r.getId()), viewerId, stats.get(r.getId())))
                .toList();
        return Map.of("recipes", dtos, "total", dtos.size());
    }

    @GetMapping("/{id}")
    public Map<String, Object> getRecipe(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        CongThuc recipe = recipeRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        if (!isVisibleToViewer(recipe, accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Công thức này đang ở chế độ riêng tư.");
        }
        boolean isFav = accountId != null && favoriteRepo.existsByAccountIdAndRecipeId(accountId, id);
        List<DanhGiaCongThuc> reviews = reviewRepo.findByRecipeIdOrderByUpdatedAtDesc(id);
        ReviewSummary summary = summarizeReviews(reviews);

        Map<String, Object> dto = toDto(recipe, isFav, accountId, summary);
        List<Map<String, Object>> reviewDtos = reviews.stream()
                .map(rv -> toReviewDto(rv, accountId))
                .toList();
        return Map.of("recipe", dto, "reviews", reviewDtos);
    }

    /**
     * Chức năng 11: Xem danh sách đánh giá & nhận xét của một công thức.
     */
    @GetMapping("/{id}/reviews")
    public Map<String, Object> listReviews(@PathVariable UUID id, HttpServletRequest request) {
        UUID viewerId = getAccountId(request);
        CongThuc recipe = recipeRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        if (!isVisibleToViewer(recipe, viewerId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Công thức này đang ở chế độ riêng tư.");
        }
        List<DanhGiaCongThuc> reviews = reviewRepo.findByRecipeIdOrderByUpdatedAtDesc(id);
        ReviewSummary summary = summarizeReviews(reviews);
        List<Map<String, Object>> dtos = reviews.stream()
                .map(rv -> toReviewDto(rv, viewerId))
                .toList();
        return Map.of(
                "reviews", dtos,
                "rating", summary.averageRating(),
                "reviewCount", summary.count()
        );
    }

    /**
     * Chức năng 11: Gửi hoặc cập nhật đánh giá (1-5 sao) và nhận xét cho món ăn.
     */
    @PostMapping("/{id}/reviews")
    @Transactional
    public Map<String, Object> upsertReview(
            @PathVariable UUID id,
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập để đánh giá món ăn.");
        CongThuc recipe = recipeRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        if (!isVisibleToViewer(recipe, accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Không thể đánh giá công thức riêng tư.");
        }
        TaiKhoan user = accountRepo.findById(accountId)
                .filter(TaiKhoan::isActive)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tài khoản."));

        int stars = clampInt(body.get("rating"), -1, 1, 5);
        if (body.get("rating") == null || stars < 1 || stars > 5) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng chọn số sao từ 1 đến 5.");
        }
        String comment = str(body.get("comment"));
        if (comment.length() > 1500) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nhận xét tối đa 1500 ký tự.");
        }

        DanhGiaCongThuc review = reviewRepo.findByRecipeIdAndAccount_Id(id, accountId)
                .orElseGet(() -> {
                    DanhGiaCongThuc fresh = new DanhGiaCongThuc();
                    fresh.setRecipeId(id);
                    fresh.setAccount(user);
                    return fresh;
                });
        boolean isUpdate = review.getId() != null;
        review.setRating(stars);
        review.setComment(comment);
        if (body.get("cookedTested") instanceof Boolean b) {
            review.setCookedTested(b);
        }
        if (body.get("accuracyRating") instanceof Number n) {
            review.setAccuracyRating(Math.max(1, Math.min(5, n.intValue())));
        }
        String feasibility = str(body.get("feasibilityNote"));
        if (!feasibility.isEmpty()) {
            review.setFeasibilityNote(feasibility.length() > 60 ? feasibility.substring(0, 60) : feasibility);
        }
        review = reviewRepo.save(review);

        List<DanhGiaCongThuc> all = reviewRepo.findByRecipeIdOrderByUpdatedAtDesc(id);
        ReviewSummary summary = summarizeReviews(all);

        Map<String, Object> resp = new LinkedHashMap<>();
        resp.put("review", toReviewDto(review, accountId));
        resp.put("rating", summary.averageRating());
        resp.put("reviewCount", summary.count());
        resp.put("cookedTestedCount", summary.cookedTestedCount());
        resp.put("accuracyRating", summary.accuracyAverage());
        resp.put("message", isUpdate ? "Đã cập nhật đánh giá của bạn!" : "Cảm ơn bạn đã đánh giá món ăn!");
        return resp;
    }

    /**
     * Chức năng 11: Xóa đánh giá của chính mình.
     */
    @DeleteMapping("/{id}/reviews/{reviewId}")
    @Transactional
    public Map<String, Object> deleteReview(
            @PathVariable UUID id,
            @PathVariable UUID reviewId,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập.");
        DanhGiaCongThuc review = reviewRepo.findById(reviewId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy đánh giá."));
        if (!review.getRecipeId().equals(id)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Đánh giá không thuộc công thức này.");
        }
        if (review.getAccount() == null || !review.getAccount().getId().equals(accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn chỉ có thể xóa đánh giá của chính mình.");
        }
        reviewRepo.delete(review);
        List<DanhGiaCongThuc> remaining = reviewRepo.findByRecipeIdOrderByUpdatedAtDesc(id);
        ReviewSummary summary = summarizeReviews(remaining);
        return Map.of(
                "deleted", true,
                "rating", summary.averageRating(),
                "reviewCount", summary.count(),
                "message", "Đã xóa đánh giá."
        );
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> createRecipe(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập để đăng công thức.");
        TaiKhoan author = accountRepo.findById(accountId)
                .filter(TaiKhoan::isActive)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tài khoản."));

        String name = str(body.get("name"));
        if (name.length() < 2 || name.length() > 200) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên món ăn phải dài từ 2 đến 200 ký tự.");
        }
        String category = str(body.get("category"));
        if (category.isEmpty()) category = "Bữa tối";
        String difficulty = str(body.get("difficulty"));
        if (difficulty.isEmpty()) difficulty = "Dễ";

        Integer prepInput = body.get("prepMinutes") != null ? clampInt(body.get("prepMinutes"), 10, 0, 300) : null;
        Integer cookInput = body.get("cookMinutes") != null ? clampInt(body.get("cookMinutes"), 15, 1, 600) : null;
        int minutes;
        Integer prepMinutes;
        if (prepInput != null && cookInput != null) {
            prepMinutes = prepInput;
            minutes = Math.max(1, Math.min(600, prepInput + cookInput));
        } else {
            minutes = clampInt(body.get("minutes"), 20, 1, 600);
            prepMinutes = prepInput != null ? Math.min(prepInput, Math.max(0, minutes - 1)) : null;
        }

        int cost = clampInt(body.get("cost"), 50000, 0, 50_000_000);
        int servings = clampInt(body.get("servings"), 2, 1, 50);
        String description = str(body.get("description"));
        if (description.isEmpty()) description = "Công thức chia sẻ bởi " + author.getFullName();
        if (description.length() > 1000) description = description.substring(0, 1000);
        String rawImageUrl = str(body.get("imageUrl"));
        String imageUrl = rawImageUrl.isEmpty()
                ? null
                : vn.smartcook.common.MediaUrlNormalizer.toPortablePath(rawImageUrl);
        if (imageUrl != null && imageUrl.isBlank()) imageUrl = null;
        if (imageUrl != null && imageUrl.length() > 500) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Đường dẫn ảnh công thức quá dài.");
        }
        String privacy = normalizePrivacy(str(body.get("privacy")));

        CongThuc recipe = new CongThuc();
        recipe.setAuthor(author);
        recipe.setName(name);
        recipe.setCategory(category);
        recipe.setMinutes(minutes);
        recipe.setPrepMinutes(prepMinutes);
        recipe.setDifficulty(difficulty);
        recipe.setCost(cost);
        recipe.setServings(servings);
        recipe.setDescription(description);
        recipe.setImageUrl(imageUrl);
        recipe.setPrivacy(privacy);
        recipe.setRecipeSource("USER_SHARED");
        recipe.setContentVerificationStatus("private".equals(privacy) ? "VERIFIED" : "PENDING_MODERATION");

        List<NguyenLieuCongThuc> ingEntities = new ArrayList<>();
        if (body.get("ingredients") instanceof List<?> rawIngs) {
            for (Object item : rawIngs) {
                if (item instanceof Map<?, ?> m) {
                    String ingName = str(m.get("name"));
                    if (ingName.isEmpty()) continue;
                    BigDecimal amt = BigDecimal.ONE;
                    if (m.get("amount") instanceof Number num && num.doubleValue() > 0) {
                        amt = BigDecimal.valueOf(num.doubleValue());
                    }
                    String unit = str(m.get("unit"));
                    if (unit.isEmpty()) unit = "phần";

                    NguyenLieuCongThuc nl = new NguyenLieuCongThuc();
                    nl.setRecipe(recipe);
                    nl.setName(ingName.length() > 150 ? ingName.substring(0, 150) : ingName);
                    nl.setAmount(amt);
                    nl.setUnit(unit.length() > 30 ? unit.substring(0, 30) : unit);
                    ingEntities.add(nl);
                }
            }
        }
        if (ingEntities.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng thêm ít nhất 1 nguyên liệu cho công thức.");
        }
        recipe.setIngredients(ingEntities);

        List<BuocNau> stepEntities = new ArrayList<>();
        if (body.get("steps") instanceof List<?> rawSteps) {
            int idx = 1;
            for (Object s : rawSteps) {
                String content = str(s);
                if (content.isEmpty()) continue;
                BuocNau step = new BuocNau();
                step.setRecipe(recipe);
                step.setStepNumber(idx);
                step.setTitle("Bước " + idx);
                step.setContent(content.length() > 2000 ? content.substring(0, 2000) : content);
                step.setMinutes(Math.max(1, recipe.effectiveCookMinutes() / Math.max(1, rawSteps.size())));
                stepEntities.add(step);
                idx++;
            }
        }
        if (stepEntities.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng thêm ít nhất 1 bước thực hiện.");
        }
        recipe.setSteps(stepEntities);

        recipe = recipeRepo.save(recipe);
        return Map.of(
                "recipe", toDto(recipe, false, accountId, ReviewSummary.EMPTY),
                "message", "Đã đăng công thức thành công!"
        );
    }

    @DeleteMapping("/{id}")
    @Transactional
    public Map<String, Object> deleteRecipe(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập.");
        CongThuc recipe = recipeRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        if (recipe.getAuthor() == null || !recipe.getAuthor().getId().equals(accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền xóa công thức này.");
        }
        favoriteRepo.deleteByRecipeId(id);
        reviewRepo.deleteByRecipeId(id);
        collectionItemRepo.deleteByRecipeId(id);
        recipeRepo.delete(recipe);
        return Map.of("deleted", true, "message", "Đã xóa công thức.");
    }

    @PostMapping("/{id}/favorite")
    @Transactional
    public Map<String, Object> toggleFavorite(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập để lưu món yêu thích.");
        if (!recipeRepo.existsById(id)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức.");
        }

        boolean exists = favoriteRepo.existsByAccountIdAndRecipeId(accountId, id);
        if (exists) {
            favoriteRepo.deleteByAccountIdAndRecipeId(accountId, id);
            return Map.of("saved", false, "message", "Đã xóa khỏi món yêu thích.");
        }
        favoriteRepo.save(new YeuThichCongThuc(accountId, id));
        return Map.of("saved", true, "message", "Đã thêm vào món yêu thích.");
    }

    private record ReviewSummary(double averageRating, int count, int cookedTestedCount, Double accuracyAverage) {
        static final ReviewSummary EMPTY = new ReviewSummary(4.8, 0, 0, null);
    }

    private Map<UUID, ReviewSummary> loadReviewSummaries(List<CongThuc> recipes) {
        if (recipes.isEmpty()) return Map.of();
        Set<UUID> targetIds = recipes.stream()
                .map(CongThuc::getId)
                .filter(Objects::nonNull)
                .collect(Collectors.toSet());
        if (targetIds.isEmpty()) return Map.of();

        List<Object[]> agg = reviewRepo.summarizeByRecipeIds(targetIds);
        if (agg != null && !agg.isEmpty()) {
            Map<UUID, ReviewSummary> out = new HashMap<>(agg.size() * 2);
            for (Object[] row : agg) {
                if (row == null || row.length < 5 || !(row[0] instanceof UUID rid)) continue;
                int count = row[1] instanceof Number n ? n.intValue() : 0;
                double rawAvg = row[2] instanceof Number n ? n.doubleValue() : 4.8;
                int cookedCount = row[3] instanceof Number n ? n.intValue() : 0;
                Double accAvg = row[4] instanceof Number n
                        ? Math.round(n.doubleValue() * 10.0) / 10.0
                        : null;
                double avg = count > 0 ? Math.round(rawAvg * 10.0) / 10.0 : 4.8;
                out.put(rid, new ReviewSummary(avg, count, cookedCount, accAvg));
            }
            return out;
        }
        return Map.of();
    }

    private static ReviewSummary summarizeReviews(List<DanhGiaCongThuc> reviews) {
        if (reviews == null || reviews.isEmpty()) return ReviewSummary.EMPTY;
        double sum = 0;
        int cookedCount = 0;
        double accSum = 0;
        int accCount = 0;
        for (DanhGiaCongThuc rv : reviews) {
            sum += rv.getRating();
            if (rv.isCookedTested()) cookedCount++;
            if (rv.getAccuracyRating() != null) {
                accSum += rv.getAccuracyRating();
                accCount++;
            }
        }
        double avg = Math.round((sum / reviews.size()) * 10.0) / 10.0;
        Double accAvg = accCount > 0 ? Math.round((accSum / accCount) * 10.0) / 10.0 : null;
        return new ReviewSummary(avg, reviews.size(), cookedCount, accAvg);
    }

    private static Map<String, Object> toReviewDto(DanhGiaCongThuc rv, UUID viewerId) {
        TaiKhoan acc = rv.getAccount();
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", rv.getId() != null ? rv.getId().toString() : "");
        m.put("recipeId", rv.getRecipeId() != null ? rv.getRecipeId().toString() : "");
        m.put("authorId", acc != null && acc.getId() != null ? acc.getId().toString() : null);
        m.put("authorName", acc != null ? acc.getFullName() : "Người dùng SmartCook");
        m.put("authorAvatarUrl", acc != null ? acc.getAvatarUrl() : null);
        m.put("rating", rv.getRating());
        m.put("comment", rv.getComment() != null ? rv.getComment() : "");
        m.put("cookedTested", rv.isCookedTested());
        m.put("accuracyRating", rv.getAccuracyRating());
        m.put("feasibilityNote", rv.getFeasibilityNote());
        m.put("isOwner", acc != null && viewerId != null && viewerId.equals(acc.getId()));
        m.put("createdAt", rv.getCreatedAt() != null ? rv.getCreatedAt().toString() : null);
        m.put("updatedAt", rv.getUpdatedAt() != null ? rv.getUpdatedAt().toString() : null);
        return m;
    }

    private static Map<String, Object> toCollectionDto(BoSuuTapCongThuc col, List<String> recipeIds) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", col.getId() != null ? col.getId().toString() : "");
        m.put("name", col.getName());
        m.put("description", col.getDescription() != null ? col.getDescription() : "");
        m.put("recipeIds", recipeIds);
        m.put("recipeCount", recipeIds.size());
        m.put("isPublic", col.isPublic());
        m.put("createdAt", col.getCreatedAt() != null ? col.getCreatedAt().toString() : null);
        return m;
    }

    private static boolean isVisibleToViewer(CongThuc r, UUID viewerId) {
        if (r.getAuthor() == null) {
            return !"AI_UNVERIFIED".equalsIgnoreCase(r.getContentVerificationStatus());
        }
        if (!"private".equalsIgnoreCase(r.getPrivacy())) return true;
        return viewerId != null && viewerId.equals(r.getAuthor().getId());
    }

    private static String normalizePrivacy(String raw) {
        String s = raw == null ? "" : raw.trim().toLowerCase(Locale.ROOT);
        if ("private".equals(s) || "chỉ mình tôi".equals(s) || "chi minh toi".equals(s)) {
            return "private";
        }
        return "public";
    }

    private static String normalize(String raw) {
        if (raw == null || raw.isBlank()) return "";
        String decomposed = Normalizer.normalize(raw.toLowerCase(Locale.ROOT).trim(), Normalizer.Form.NFD);
        return decomposed.replaceAll("\\p{M}", "").replace('đ', 'd').replaceAll("\\s+", " ");
    }

    private static boolean matchesDifficulty(String recipeDiff, String normFilterDiff) {
        String normRecipe = normalize(recipeDiff);
        if (normRecipe.equals(normFilterDiff)) return true;
        return "de".equals(normFilterDiff) && "rat de".equals(normRecipe);
    }

    private static String str(Object o) {
        return o == null ? "" : o.toString().trim();
    }

    private static int clampInt(Object raw, int fallback, int min, int max) {
        if (raw instanceof Number n) {
            int val = n.intValue();
            return Math.max(min, Math.min(val, max));
        }
        if (raw != null) {
            try {
                int val = Integer.parseInt(raw.toString().trim());
                return Math.max(min, Math.min(val, max));
            } catch (NumberFormatException ignored) {}
        }
        return fallback;
    }

    private Map<String, Object> toDto(CongThuc r, boolean saved, UUID viewerId, ReviewSummary reviewSummary) {
        TaiKhoan author = r.getAuthor();
        String privacyKey = "private".equalsIgnoreCase(r.getPrivacy()) ? "private" : "public";
        boolean isOwner = author != null && viewerId != null && viewerId.equals(author.getId());
        ReviewSummary rs = reviewSummary != null ? reviewSummary : ReviewSummary.EMPTY;

        Map<String, Object> map = new LinkedHashMap<>();
        map.put("id", r.getId().toString());
        map.put("name", r.getName());
        map.put("category", r.getCategory());
        map.put("minutes", r.getMinutes());
        map.put("prepMinutes", r.effectivePrepMinutes());
        map.put("cookMinutes", r.effectiveCookMinutes());
        map.put("difficulty", r.getDifficulty());
        map.put("cost", r.getCost());
        map.put("servings", r.getServings());
        map.put("description", r.getDescription());
        map.put("saved", saved);
        map.put("rating", rs.averageRating());
        map.put("reviewCount", rs.count());
        map.put("cookedTestedCount", rs.cookedTestedCount());
        map.put("accuracyRating", rs.accuracyAverage());
        map.put("dietaryTags", DietaryTagClassifier.computeDietaryTags(r));
        map.put("suitableFor", DietaryTagClassifier.computeSuitableAudiences(r));
        map.put("recipeSource", r.getRecipeSource() != null ? r.getRecipeSource() : "VERIFIED_LIBRARY");
        map.put("contentVerificationStatus", r.getContentVerificationStatus() != null ? r.getContentVerificationStatus() : "VERIFIED");
        map.put("isAiDraft", false);
        map.put("tips", r.getTips() != null && !r.getTips().isBlank()
                ? Arrays.stream(r.getTips().split("\\r?\\n")).map(String::trim).filter(s -> !s.isEmpty()).toList()
                : List.of());
        map.put("safetyNotes", r.getSafetyNotes() != null ? r.getSafetyNotes() : "");
        map.put("regionVariantsNote", r.getRegionVariantsNote() != null ? r.getRegionVariantsNote() : "");
        List<String> toolsList = List.of();
        if (r.getToolsJson() != null && !r.getToolsJson().isBlank()) {
            try {
                toolsList = objectMapper.readValue(r.getToolsJson(), new com.fasterxml.jackson.core.type.TypeReference<List<String>>() {});
            } catch (Exception ignored) { }
        }
        map.put("tools", toolsList);
        Map<String, Object> nutriMap = null;
        if (r.getNutritionEstimateJson() != null && !r.getNutritionEstimateJson().isBlank()) {
            try {
                nutriMap = objectMapper.readValue(r.getNutritionEstimateJson(), new com.fasterxml.jackson.core.type.TypeReference<Map<String, Object>>() {});
            } catch (Exception ignored) { }
        }
        map.put("nutritionEstimate", nutriMap);
        String rawImg = r.getImageUrl();
        boolean isLegacyHero = rawImg != null
                && (rawImg.endsWith("food_hero.png") || rawImg.endsWith("home_hero.png"));
        boolean isBrokenOrRejected = "BROKEN".equalsIgnoreCase(r.getVerificationStatus())
                || "REJECTED".equalsIgnoreCase(r.getVerificationStatus())
                || "EXPIRED".equalsIgnoreCase(r.getVerificationStatus());
        String effectiveImageUrl = (rawImg != null && !rawImg.isBlank() && !isLegacyHero && !isBrokenOrRejected)
                ? rawImg
                : null;
        String effectiveStatus = r.getVerificationStatus() != null && !r.getVerificationStatus().isBlank()
                ? r.getVerificationStatus()
                : (effectiveImageUrl != null ? "PENDING" : "PENDING");
        String effectiveType = r.getImageType();

        map.put("imageUrl", effectiveImageUrl);
        map.put("thumbnailUrl", effectiveImageUrl != null
                ? (r.getThumbnailUrl() != null ? r.getThumbnailUrl() : effectiveImageUrl)
                : null);
        map.put("imageType", effectiveType);
        map.put("verificationStatus", effectiveStatus);
        map.put("imageSource", r.getImageSource());
        map.put("licenseInformation", r.getLicenseInformation());
        map.put("isAiGeneratedImage", "AI_GENERATED".equalsIgnoreCase(effectiveType));
        map.put("authorId", author != null ? author.getId().toString() : null);
        map.put("authorName", author != null ? author.getFullName() : "SmartCook");
        map.put("authorAvatarUrl", author != null ? author.getAvatarUrl() : null);
        map.put("isOwner", isOwner);
        map.put("privacyKey", privacyKey);
        map.put("privacy", "private".equals(privacyKey) ? "Chỉ mình tôi" : "Công khai");
        map.put("createdAt", r.getCreatedAt() != null ? r.getCreatedAt().toString() : null);

        List<Map<String, Object>> ingList = r.getIngredients().stream().map(i -> {
            Map<String, Object> m = new HashMap<>();
            m.put("name", i.getName());
            m.put("amount", i.getAmount().doubleValue());
            m.put("unit", i.getUnit());
            return m;
        }).toList();
        map.put("ingredients", ingList);

        List<String> stepList = r.getSteps().stream().map(BuocNau::getContent).toList();
        map.put("steps", stepList);
        List<Integer> stepDurations = r.getSteps().stream().map(BuocNau::getMinutes).toList();
        map.put("stepDurations", stepDurations);
        return map;
    }

    private UUID getAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }

    private UUID requireAccountId(HttpServletRequest request, String message) {
        UUID id = getAccountId(request);
        if (id == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, message);
        }
        return id;
    }
}
