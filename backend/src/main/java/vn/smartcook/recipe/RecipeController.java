package vn.smartcook.recipe;

import jakarta.servlet.http.HttpServletRequest;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.text.Normalizer;
import java.util.*;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import java.util.stream.Collectors;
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
     * Tìm & tạo thêm công thức phổ biến theo từ khóa bất kỳ bằng Gemini AI, lưu vào DB để dùng ngay.
     */
    @PostMapping("/ai-search")
    @Transactional
    public Map<String, Object> aiSearchRecipes(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID viewerId = getAccountId(request);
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
        if (viewerId != null) {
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
        }

        List<CongThuc> existing = recipeRepo.findAll();
        Set<String> existingNormNames = existing.stream()
                .map(r -> normalize(r.getName()))
                .collect(Collectors.toSet());
        List<String> existingNames = existing.stream().map(CongThuc::getName).toList();

        List<GeminiVisionService.GeneratedRecipe> generated =
                geminiVisionService.generateRecipesByQuery(
                        query,
                        category,
                        difficulty,
                        ingredient,
                        existingNames,
                        new ArrayList<>(excludedForAi),
                        new ArrayList<>(targetAudiencesForAi)
                );
        String sourceLabel = "Gemini AI";
        if (generated.isEmpty()) {
            // Fallback an toàn khi Gemini Free Tier bị quá tải 503 tạm thời
            sourceLabel = "SmartCook AI Fallback";
            String cat = (category != null && !category.isBlank() && !"Tất cả".equalsIgnoreCase(category))
                    ? category : "Bữa tối";
            String diff = (difficulty != null && !difficulty.isBlank() && !"Tất cả".equalsIgnoreCase(difficulty))
                    ? difficulty : "Dễ";
            String capQuery = Character.toUpperCase(query.charAt(0)) + query.substring(1);
            generated = List.of(
                    new GeminiVisionService.GeneratedRecipe(
                            capQuery + " truyền thống",
                            cat, 10, 20, diff, 55000, 2,
                            "Công thức " + query + " hương vị truyền thống Việt Nam, dễ nấu tại nhà.",
                            "Vietnamese " + query + " dish",
                            List.of(
                                    new GeminiVisionService.GeneratedRecipeIngredient(capQuery, 300, "g"),
                                    new GeminiVisionService.GeneratedRecipeIngredient("Gừng tươi", 1, "nhánh"),
                                    new GeminiVisionService.GeneratedRecipeIngredient("Rau ăn kèm", 50, "g"),
                                    new GeminiVisionService.GeneratedRecipeIngredient("Gia vị thanh đạm", 2, "muỗng")
                            ),
                            List.of(
                                    "Sơ chế sạch nguyên liệu chính và cắt miếng vừa ăn.",
                                    "Chế biến nguyên liệu trên lửa vừa với gừng tươi và nêm gia vị vừa miệng.",
                                    "Hoàn thành món ăn, bày ra đĩa/tô và thưởng thức nóng."
                            )
                    ),
                    new GeminiVisionService.GeneratedRecipe(
                            capQuery + " kiểu nhà làm nhanh gọn",
                            cat, 8, 15, "Dễ", 45000, 2,
                            "Phiên bản " + query + " tiết kiệm thời gian nhưng vẫn đậm đà, phù hợp bữa ăn hằng ngày.",
                            query + " food bowl",
                            List.of(
                                    new GeminiVisionService.GeneratedRecipeIngredient(capQuery, 250, "g"),
                                    new GeminiVisionService.GeneratedRecipeIngredient("Rau ăn kèm", 100, "g"),
                                    new GeminiVisionService.GeneratedRecipeIngredient("Gia vị cơ bản", 1, "phần")
                            ),
                            List.of(
                                    "Rửa sạch và sơ chế nhanh các nguyên liệu.",
                                    "Nấu chín trên lửa vừa khoảng 15 phút, điều chỉnh độ mặn ngọt theo khẩu vị gia đình.",
                                    "Bày ra đĩa/tô và dùng nóng cùng cơm hoặc bún."
                            )
                    )
            );
        }

        List<GeminiVisionService.GeneratedRecipe> toSave = new ArrayList<>();
        for (GeminiVisionService.GeneratedRecipe gr : generated) {
            String normName = normalize(gr.name());
            if (normName.isEmpty() || existingNormNames.contains(normName)) continue;
            existingNormNames.add(normName);
            toSave.add(gr);
        }

        // Tải ảnh thực tế song song cho tất cả món AI vừa tạo (tổng ngân sách chờ tối đa 12 giây)
        List<CompletableFuture<String>> photoFutures = toSave.stream()
                .map(gr -> CompletableFuture.supplyAsync(() ->
                        recipeImageService.fetchAndSaveDishImage(gr.name(), gr.imageSearchQuery())))
                .toList();

        long deadlineNanos = System.nanoTime() + TimeUnit.SECONDS.toNanos(12);
        List<Map<String, Object>> savedDtos = new ArrayList<>();
        for (int i = 0; i < toSave.size(); i++) {
            GeminiVisionService.GeneratedRecipe gr = toSave.get(i);
            String realPhotoUrl = null;
            try {
                long remainingMs = Math.max(100L, TimeUnit.NANOSECONDS.toMillis(deadlineNanos - System.nanoTime()));
                realPhotoUrl = photoFutures.get(i).get(remainingMs, TimeUnit.MILLISECONDS);
            } catch (Exception ignored) {
                photoFutures.get(i).cancel(true);
            }

            CongThuc entity = new CongThuc();
            entity.setName(gr.name().length() > 200 ? gr.name().substring(0, 200) : gr.name());
            entity.setCategory(gr.category());
            entity.setPrepMinutes(gr.prepMinutes());
            entity.setMinutes(Math.max(1, gr.prepMinutes() + gr.cookMinutes()));
            entity.setDifficulty(gr.difficulty());
            entity.setCost(gr.cost());
            entity.setServings(gr.servings());
            entity.setDescription(gr.description().length() > 1000 ? gr.description().substring(0, 1000) : gr.description());
            entity.setImageUrl(realPhotoUrl);
            entity.setPrivacy("public");

            List<NguyenLieuCongThuc> ings = new ArrayList<>();
            for (GeminiVisionService.GeneratedRecipeIngredient ing : gr.ingredients()) {
                NguyenLieuCongThuc nl = new NguyenLieuCongThuc();
                nl.setRecipe(entity);
                nl.setName(ing.name().length() > 150 ? ing.name().substring(0, 150) : ing.name());
                nl.setAmount(BigDecimal.valueOf(ing.amount()));
                nl.setUnit(ing.unit().length() > 30 ? ing.unit().substring(0, 30) : ing.unit());
                ings.add(nl);
            }
            entity.setIngredients(ings);

            List<BuocNau> steps = new ArrayList<>();
            int idx = 1;
            int stepCount = Math.max(1, gr.steps().size());
            for (String s : gr.steps()) {
                BuocNau b = new BuocNau();
                b.setRecipe(entity);
                b.setStepNumber(idx);
                b.setTitle("Bước " + idx);
                b.setContent(s.length() > 2000 ? s.substring(0, 2000) : s);
                b.setMinutes(Math.max(1, gr.cookMinutes() / stepCount));
                steps.add(b);
                idx++;
            }
            entity.setSteps(steps);

            CongThuc saved = recipeRepo.save(entity);
            savedDtos.add(toDto(saved, false, viewerId, ReviewSummary.EMPTY));
        }

        return Map.of(
                "recipes", savedDtos,
                "addedCount", savedDtos.size(),
                "source", sourceLabel,
                "message", savedDtos.isEmpty()
                        ? "Các công thức gợi ý đã có sẵn trong danh sách của bạn."
                        : "Đã thêm " + savedDtos.size() + " công thức mới cho \"" + query + "\" (" + sourceLabel + ")!"
        );
    }

    @GetMapping("/images/{filename:.+}")
    public ResponseEntity<Resource> serveRecipeImage(@PathVariable String filename) {
        Path file = recipeImageService.resolveStoredImage(filename)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy ảnh món ăn."));
        String lower = filename.toLowerCase(Locale.ROOT);
        String contentType;
        if (lower.endsWith(".webp")) {
            contentType = "image/webp";
        } else if (lower.endsWith(".png")) {
            contentType = "image/png";
        } else if (lower.endsWith(".jpg") || lower.endsWith(".jpeg")) {
            contentType = "image/jpeg";
        } else {
            contentType = "image/jpeg";
            try {
                String probed = Files.probeContentType(file);
                if (probed != null && !probed.isBlank()) contentType = probed;
            } catch (Exception ignored) {}
        }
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

        List<UUID> colIds = collections.stream().map(BoSuuTapCongThuc::getId).toList();
        Map<UUID, List<String>> itemsByCol = new HashMap<>();
        for (BoSuuTapMonAn link : collectionItemRepo.findByCollectionIdIn(colIds)) {
            itemsByCol.computeIfAbsent(link.getCollectionId(), k -> new ArrayList<>())
                    .add(link.getRecipeId().toString());
        }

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
        List<UUID> colIds = cols.stream().map(BoSuuTapCongThuc::getId).toList();
        Map<UUID, List<String>> itemsByCol = new HashMap<>();
        for (BoSuuTapMonAn link : collectionItemRepo.findByCollectionIdIn(colIds)) {
            itemsByCol.computeIfAbsent(link.getCollectionId(), k -> new ArrayList<>())
                    .add(link.getRecipeId().toString());
        }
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
        review = reviewRepo.save(review);

        List<DanhGiaCongThuc> all = reviewRepo.findByRecipeIdOrderByUpdatedAtDesc(id);
        ReviewSummary summary = summarizeReviews(all);

        return Map.of(
                "review", toReviewDto(review, accountId),
                "rating", summary.averageRating(),
                "reviewCount", summary.count(),
                "message", isUpdate ? "Đã cập nhật đánh giá của bạn!" : "Cảm ơn bạn đã đánh giá món ăn!"
        );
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
        String imageUrl = str(body.get("imageUrl"));
        if (imageUrl.isEmpty()) imageUrl = null;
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
        } else {
            favoriteRepo.save(new YeuThichCongThuc(accountId, id));
            return Map.of("saved", true, "message", "Đã thêm vào món yêu thích.");
        }
    }

    private record ReviewSummary(double averageRating, int count) {
        static final ReviewSummary EMPTY = new ReviewSummary(4.8, 0);
    }

    private Map<UUID, ReviewSummary> loadReviewSummaries(List<CongThuc> recipes) {
        if (recipes.isEmpty()) return Map.of();
        Map<UUID, List<DanhGiaCongThuc>> grouped = new HashMap<>();
        List<DanhGiaCongThuc> all = reviewRepo.findAll();
        Set<UUID> targetIds = recipes.stream().map(CongThuc::getId).collect(Collectors.toSet());
        for (DanhGiaCongThuc rv : all) {
            if (targetIds.contains(rv.getRecipeId())) {
                grouped.computeIfAbsent(rv.getRecipeId(), k -> new ArrayList<>()).add(rv);
            }
        }
        Map<UUID, ReviewSummary> out = new HashMap<>();
        for (Map.Entry<UUID, List<DanhGiaCongThuc>> entry : grouped.entrySet()) {
            out.put(entry.getKey(), summarizeReviews(entry.getValue()));
        }
        return out;
    }

    private static ReviewSummary summarizeReviews(List<DanhGiaCongThuc> reviews) {
        if (reviews == null || reviews.isEmpty()) return ReviewSummary.EMPTY;
        double sum = 0;
        for (DanhGiaCongThuc rv : reviews) {
            sum += rv.getRating();
        }
        double avg = Math.round((sum / reviews.size()) * 10.0) / 10.0;
        return new ReviewSummary(avg, reviews.size());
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
        if (r.getAuthor() == null) return true;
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
        map.put("dietaryTags", DietaryTagClassifier.computeDietaryTags(r));
        map.put("suitableFor", DietaryTagClassifier.computeSuitableAudiences(r));
        map.put("imageUrl", r.getImageUrl() != null ? r.getImageUrl() : "assets/images/food_hero.png");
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
