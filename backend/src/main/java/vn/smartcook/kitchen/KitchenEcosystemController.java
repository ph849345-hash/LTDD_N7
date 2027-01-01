package vn.smartcook.kitchen;

import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.HttpServletRequest;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.ai.AiRateLimiter;
import vn.smartcook.common.AiProperties;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.learning.LearningAndProgressionService;
import vn.smartcook.nutrition.*;
import vn.smartcook.recipe.RecipeImageService;
import vn.smartcook.shopping.DanhSachDiCho;
import vn.smartcook.shopping.DiChoRepository;
import vn.smartcook.shopping.ShoppingController;

/**
 * Controller hợp nhất cho các tính năng Bếp thông minh nâng cao:
 * 1. Quét hóa đơn siêu thị (Receipt OCR -> Tủ lạnh & Đi chợ)
 * 2. Thống kê Chống lãng phí thực phẩm (Zero-Waste & Tiết kiệm)
 * 3. Timeline Nấu cả mâm cơm nhiều món song song
 * 4. Báo cáo tổng hợp Tháng (Sức khỏe + Macro + Chi tiêu đi chợ + Tiết kiệm Zero-Waste)
 */
@RestController
@RequestMapping("/api/kitchen")
public class KitchenEcosystemController {
    private static final long MAX_IMAGE_BYTES = 15L * 1024L * 1024L;

    private final AiProperties aiProperties;
    private final GeminiVisionService geminiVisionService;
    private final HoaDonQuetRepository receiptRepo;
    private final NguyenLieuRepository fridgeRepo;
    private final DiChoRepository shoppingRepo;
    private final ZeroWasteService zeroWasteService;
    private final MealPrepTimelineService timelineService;
    private final FamilyGroupService familyGroupService;
    private final NutritionFoodService nutritionFoodService;
    private final RecipeImageService recipeImageService;
    private final LearningAndProgressionService learningService;
    private final HoSoSucKhoeRepository healthProfileRepo;
    private final LichSuCanNangRepository weightHistoryRepo;
    private final NhatKyAnUongRepository diaryRepo;
    private final ObjectMapper objectMapper;
    private final AiRateLimiter rateLimiter;
    private BarcodeCatalogService barcodeCatalogService;
    private FamilySyncEventService syncEventService;
    private PantryStaplesService pantryStaplesService;
    private LearnedPriceService learnedPriceService;

    @Autowired(required = false)
    public void setPantryStaplesService(PantryStaplesService pantryStaplesService) {
        this.pantryStaplesService = pantryStaplesService;
    }

    @Autowired(required = false)
    public void setLearnedPriceService(LearnedPriceService learnedPriceService) {
        this.learnedPriceService = learnedPriceService;
    }

    @Autowired(required = false)
    public void setBarcodeCatalogService(BarcodeCatalogService barcodeCatalogService) {
        this.barcodeCatalogService = barcodeCatalogService;
    }

    @Autowired(required = false)
    public void setSyncEventService(FamilySyncEventService syncEventService) {
        this.syncEventService = syncEventService;
    }

    @Autowired
    public KitchenEcosystemController(
            AiProperties aiProperties,
            GeminiVisionService geminiVisionService,
            HoaDonQuetRepository receiptRepo,
            NguyenLieuRepository fridgeRepo,
            DiChoRepository shoppingRepo,
            ZeroWasteService zeroWasteService,
            MealPrepTimelineService timelineService,
            ObjectMapper objectMapper,
            @Autowired(required = false) FamilyGroupService familyGroupService,
            @Autowired(required = false) NutritionFoodService nutritionFoodService,
            @Autowired(required = false) RecipeImageService recipeImageService,
            @Autowired(required = false) LearningAndProgressionService learningService,
            @Autowired(required = false) HoSoSucKhoeRepository healthProfileRepo,
            @Autowired(required = false) LichSuCanNangRepository weightHistoryRepo,
            @Autowired(required = false) NhatKyAnUongRepository diaryRepo,
            @Autowired(required = false) AiRateLimiter rateLimiter
    ) {
        this.aiProperties = aiProperties;
        this.geminiVisionService = geminiVisionService;
        this.receiptRepo = receiptRepo;
        this.fridgeRepo = fridgeRepo;
        this.shoppingRepo = shoppingRepo;
        this.zeroWasteService = zeroWasteService;
        this.timelineService = timelineService;
        this.objectMapper = objectMapper;
        this.familyGroupService = familyGroupService;
        this.nutritionFoodService = nutritionFoodService;
        this.recipeImageService = recipeImageService;
        this.learningService = learningService;
        this.healthProfileRepo = healthProfileRepo;
        this.weightHistoryRepo = weightHistoryRepo;
        this.diaryRepo = diaryRepo;
        this.rateLimiter = rateLimiter;
    }

    @PostMapping(value = "/receipts/scan", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<Map<String, Object>> scanReceipt(
            @RequestParam(value = "image", required = false) MultipartFile image,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        if (rateLimiter != null) rateLimiter.checkAllowed("vision", accountId.toString(), 12);
        if (image == null || image.isEmpty()) {
            return ResponseEntity.badRequest().body(Map.of("message", "Vui lòng chụp hoặc chọn ảnh hóa đơn đi chợ."));
        }
        if (image.getSize() > MAX_IMAGE_BYTES) {
            return ResponseEntity.badRequest().body(Map.of("message", "Ảnh hóa đơn quá lớn (tối đa 15MB)."));
        }
        if (!aiProperties.isReady()) {
            return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(Map.of(
                    "message", "Quét hóa đơn AI cần AI_ENABLED=true và AI_API_KEY trong backend/.env. Bạn vẫn có thể thêm món thủ công ngay bên dưới."
            ));
        }

        try {
            byte[] bytes = image.getBytes();
            GeminiVisionService.ReceiptScanOutcome outcome =
                    geminiVisionService.scanReceiptWithModel(bytes, image.getContentType());

            List<Map<String, Object>> itemDtos = new ArrayList<>();
            LocalDate today = LocalDate.now();
            int remoteBudget = 4;
            for (var item : outcome.items()) {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("name", item.name());
                m.put("quantity", item.quantity());
                m.put("unit", item.unit());
                m.put("priceVnd", item.priceVnd());
                m.put("category", item.category());
                m.put("shelfLifeDays", item.shelfLifeDays());
                m.put("expiryDate", today.plusDays(Math.max(1, item.shelfLifeDays())).toString());
                m.put("selected", true);
                if (recipeImageService != null) {
                    String img = recipeImageService.resolveOrFetchIngredientPhoto(
                            item.name(), item.category(), remoteBudget > 0);
                    if (img != null && !img.isBlank()) {
                        m.put("imageUrl", img);
                        if (remoteBudget > 0) remoteBudget--;
                    }
                }
                itemDtos.add(m);
            }

            Map<String, Object> res = new LinkedHashMap<>();
            res.put("status", "SUCCESS");
            res.put("provider", "Google Gemini (" + outcome.modelUsed() + ")");
            res.put("storeName", outcome.storeName());
            res.put("purchaseDate", outcome.purchaseDate().isEmpty() ? today.toString() : outcome.purchaseDate());
            res.put("totalAmountVnd", outcome.totalAmountVnd());
            res.put("items", itemDtos);
            res.put("message", itemDtos.isEmpty()
                    ? "Chưa đọc được mặt hàng thực phẩm trên hóa đơn. Hãy chụp thẳng, đủ sáng hoặc thêm tay."
                    : "Đã đọc " + itemDtos.size() + " thực phẩm từ hóa đơn \"" + outcome.storeName() + "\".");
            return ResponseEntity.ok(res);
        } catch (IllegalStateException e) {
            return ResponseEntity.status(HttpStatus.BAD_GATEWAY).body(Map.of(
                    "message", e.getMessage() != null ? e.getMessage() : "Không đọc được hóa đơn lúc này."
            ));
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body(Map.of(
                    "message", "Lỗi đọc hóa đơn: " + e.getMessage()
            ));
        }
    }

    @PostMapping("/receipts/confirm")
    @Transactional
    public Map<String, Object> confirmReceipt(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        if (body == null || !(body.get("items") instanceof List<?> rawItems) || rawItems.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Hóa đơn chưa có mặt hàng nào để lưu.");
        }

        UUID groupId = familyGroupService != null
                ? familyGroupService.resolveActiveGroupId(accountId).orElse(null)
                : null;
        String storeName = body.get("storeName") != null && !body.get("storeName").toString().isBlank()
                ? body.get("storeName").toString().trim()
                : "Siêu thị / Chợ";
        if (storeName.length() > 150) storeName = storeName.substring(0, 150);

        LocalDate purchaseDate = LocalDate.now();
        if (body.get("purchaseDate") instanceof String ps && !ps.isBlank()) {
            try { purchaseDate = LocalDate.parse(ps.trim()); } catch (Exception ignored) { }
        }
        boolean importToFridge = body.get("importToFridge") == null || Boolean.TRUE.equals(body.get("importToFridge"));
        boolean syncToShoppingExpense = body.get("syncToShoppingExpense") == null
                || Boolean.TRUE.equals(body.get("syncToShoppingExpense"));

        List<NguyenLieuTuLanh> existingFridge = importToFridge
                ? (groupId != null
                        ? new ArrayList<>(fridgeRepo.findByFamilyGroupIdOrderByExpiryDateAsc(groupId))
                        : new ArrayList<>(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId)))
                : List.of();
        List<DanhSachDiCho> existingShopping = syncToShoppingExpense
                ? (groupId != null
                        ? new ArrayList<>(shoppingRepo.findByFamilyGroupIdOrderByCreatedAtDesc(groupId))
                        : new ArrayList<>(shoppingRepo.findByAccountIdOrderByCreatedAtDesc(accountId)))
                : List.of();

        int addedToFridge = 0;
        int matchedShoppingUpdated = 0;
        int createdExpenseEntries = 0;
        int computedTotalVnd = 0;
        List<Map<String, Object>> normalizedForArchive = new ArrayList<>();

        for (Object obj : rawItems) {
            if (!(obj instanceof Map<?, ?> row)) continue;
            if (Boolean.FALSE.equals(row.get("selected"))) continue;
            String name = row.get("name") != null ? row.get("name").toString().trim() : "";
            if (name.isEmpty()) continue;

            double qty = row.get("quantity") instanceof Number n && Double.isFinite(n.doubleValue()) && n.doubleValue() > 0
                    ? n.doubleValue() : 1.0;
            String unit = row.get("unit") != null && !row.get("unit").toString().isBlank()
                    ? row.get("unit").toString().trim() : "phần";
            if (unit.length() > 30) unit = unit.substring(0, 30);
            int priceVnd = row.get("priceVnd") instanceof Number n ? Math.max(0, n.intValue()) : 0;
            computedTotalVnd += priceVnd;
            String category = row.get("category") != null && !row.get("category").toString().isBlank()
                    ? row.get("category").toString().trim()
                    : FridgeController.inferCategory(name);
            int shelfDays = row.get("shelfLifeDays") instanceof Number n
                    ? Math.max(1, Math.min(365, n.intValue())) : 5;
            LocalDate expiryDate = purchaseDate.plusDays(shelfDays);
            if (row.get("expiryDate") instanceof String es && !es.isBlank()) {
                try {
                    LocalDate parsedExp = LocalDate.parse(es.trim());
                    if (!parsedExp.isBefore(LocalDate.now())) expiryDate = parsedExp;
                } catch (Exception ignored) { }
            }

            if (importToFridge) {
                NguyenLieuTuLanh mergeTarget = null;
                BigDecimal addQty = BigDecimal.valueOf(qty);
                for (NguyenLieuTuLanh cur : existingFridge) {
                    if (cur.getExpiryDate() != null && cur.getExpiryDate().isBefore(LocalDate.now())) continue;
                    if (!FridgeController.matchesIngredientName(cur.getName(), name)) continue;
                    Optional<BigDecimal> converted = FridgeController.tryConvertToTargetUnit(addQty, unit, cur.getUnit());
                    if (converted.isPresent()) {
                        mergeTarget = cur;
                        addQty = converted.get();
                        break;
                    }
                }
                if (mergeTarget != null) {
                    mergeTarget.setQuantity(mergeTarget.getQuantity().add(addQty));
                    if (mergeTarget.getExpiryDate() == null || mergeTarget.getExpiryDate().isBefore(expiryDate)) {
                        mergeTarget.setExpiryDate(expiryDate);
                    }
                    mergeTarget.setPurchasedDate(purchaseDate);
                    FridgeController.enrichItemNutrition(mergeTarget, nutritionFoodService);
                    fridgeRepo.save(mergeTarget);
                } else {
                    NguyenLieuTuLanh created = new NguyenLieuTuLanh();
                    created.setAccountId(accountId);
                    created.setFamilyGroupId(groupId);
                    created.setName(name.length() > 150 ? name.substring(0, 150) : name);
                    created.setQuantity(BigDecimal.valueOf(qty));
                    created.setUnit(unit);
                    created.setCategory(category.length() > 60 ? category.substring(0, 60) : category);
                    created.setPurchasedDate(purchaseDate);
                    created.setExpiryDate(expiryDate);
                    if (row.get("imageUrl") instanceof String img && !img.isBlank()) {
                        created.setImageUrl(img.trim());
                    } else if (recipeImageService != null) {
                        String resolved = recipeImageService.resolveOrFetchIngredientPhoto(name, category, false);
                        if (resolved != null && !resolved.isBlank()) created.setImageUrl(resolved);
                    }
                    FridgeController.enrichItemNutrition(created, nutritionFoodService);
                    created = fridgeRepo.save(created);
                    existingFridge.add(created);
                }
                addedToFridge++;
            }

            if (syncToShoppingExpense && priceVnd > 0) {
                DanhSachDiCho matchShop = null;
                for (DanhSachDiCho s : existingShopping) {
                    if (FridgeController.matchesIngredientName(s.getName(), name)) {
                        matchShop = s;
                        break;
                    }
                }
                if (matchShop != null) {
                    matchShop.setActualPrice(priceVnd);
                    matchShop.setBought(true);
                    if (matchShop.getSourceNote() == null || matchShop.getSourceNote().isBlank()) {
                        matchShop.setSourceNote("Hóa đơn: " + storeName);
                    }
                    shoppingRepo.save(matchShop);
                    matchedShoppingUpdated++;
                } else {
                    DanhSachDiCho expense = new DanhSachDiCho();
                    expense.setAccountId(accountId);
                    expense.setFamilyGroupId(groupId);
                    expense.setName(name.length() > 150 ? name.substring(0, 150) : name);
                    expense.setAmount(BigDecimal.valueOf(qty));
                    expense.setUnit(unit);
                    expense.setPrice(priceVnd);
                    expense.setActualPrice(priceVnd);
                    expense.setBought(true);
                    expense.setSourceType("receipt");
                    expense.setSourceNote("Hóa đơn: " + storeName);
                    expense.setCategory(ShoppingController.classifyCategory(name));
                    shoppingRepo.save(expense);
                    createdExpenseEntries++;
                }
            }

            if (learnedPriceService != null && priceVnd > 0) {
                learnedPriceService.recordPurchasePrice(
                        accountId,
                        name,
                        qty,
                        unit,
                        priceVnd,
                        storeName,
                        "receipt",
                        purchaseDate
                );
            }

            Map<String, Object> arc = new LinkedHashMap<>();
            arc.put("name", name);
            arc.put("quantity", qty);
            arc.put("unit", unit);
            arc.put("priceVnd", priceVnd);
            arc.put("category", category);
            normalizedForArchive.add(arc);
        }

        int finalTotal = body.get("totalAmountVnd") instanceof Number tn && tn.intValue() > 0
                ? tn.intValue() : computedTotalVnd;

        HoaDonQuet receipt = new HoaDonQuet();
        receipt.setAccountId(accountId);
        receipt.setFamilyGroupId(groupId);
        receipt.setStoreName(storeName);
        receipt.setPurchaseDate(purchaseDate);
        receipt.setTotalAmount(finalTotal);
        receipt.setItemCount(normalizedForArchive.size());
        receipt.setSyncedToFridge(importToFridge);
        receipt.setSyncedToShopping(syncToShoppingExpense);
        try {
            receipt.setItemsJson(objectMapper.writeValueAsString(normalizedForArchive));
        } catch (Exception ignored) {
            receipt.setItemsJson("[]");
        }
        receipt = receiptRepo.save(receipt);

        if (learningService != null && addedToFridge > 0) {
            learningService.recordIngredientCollected(accountId);
        }
        if (syncEventService != null && groupId != null) {
            syncEventService.publishGroupEvent(
                    groupId,
                    accountId,
                    "receipt",
                    "confirm",
                    "Đã nhập hóa đơn \"" + storeName + "\" (" + addedToFridge + " món)"
            );
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("receiptId", receipt.getId().toString());
        res.put("storeName", storeName);
        res.put("totalAmountVnd", finalTotal);
        res.put("addedToFridge", addedToFridge);
        res.put("matchedShoppingUpdated", matchedShoppingUpdated);
        res.put("createdExpenseEntries", createdExpenseEntries);
        res.put("message", "Đã lưu hóa đơn \"" + storeName + "\" (" + normalizedForArchive.size()
                + " món, " + finalTotal + " đ) vào Tủ lạnh & Chi tiêu đi chợ.");
        return res;
    }

    @GetMapping("/receipts")
    public Map<String, Object> listReceipts(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        Optional<UUID> groupOpt = familyGroupService != null
                ? familyGroupService.resolveActiveGroupId(accountId)
                : Optional.empty();
        List<HoaDonQuet> list = groupOpt.isPresent()
                ? receiptRepo.findTop20ByFamilyGroupIdOrderByScannedAtDesc(groupOpt.get())
                : receiptRepo.findTop20ByAccountIdOrderByScannedAtDesc(accountId);
        List<Map<String, Object>> dtos = list.stream().map(r -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", r.getId().toString());
            m.put("storeName", r.getStoreName());
            m.put("purchaseDate", r.getPurchaseDate() != null ? r.getPurchaseDate().toString() : "");
            m.put("totalAmountVnd", r.getTotalAmount());
            m.put("itemCount", r.getItemCount());
            m.put("syncedToFridge", r.isSyncedToFridge());
            m.put("syncedToShopping", r.isSyncedToShopping());
            m.put("scannedAt", r.getScannedAt() != null ? r.getScannedAt().toString() : "");
            return m;
        }).toList();
        return Map.of("receipts", dtos);
    }

    @GetMapping("/zero-waste/summary")
    public Map<String, Object> getZeroWasteSummary(
            @RequestParam(defaultValue = "30") int days,
            HttpServletRequest request
    ) {
        return zeroWasteService.getSummary(requireAccountId(request), days);
    }

    @PostMapping("/meal-prep-timeline")
    public Map<String, Object> generateMealPrepTimeline(
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request
    ) {
        requireAccountId(request);
        List<UUID> recipeIds = new ArrayList<>();
        if (body != null && body.get("recipeIds") instanceof List<?> raw) {
            for (Object idObj : raw) {
                if (idObj == null) continue;
                try {
                    recipeIds.add(UUID.fromString(idObj.toString().trim()));
                } catch (IllegalArgumentException ignored) { }
            }
        }
        int servings = body != null && body.get("servings") instanceof Number n ? n.intValue() : 2;
        String targetServeTime = body != null && body.get("targetServeTime") != null
                ? body.get("targetServeTime").toString().trim()
                : null;
        return timelineService.buildTimeline(recipeIds, servings, targetServeTime);
    }

    @GetMapping("/pantry-staples")
    public Map<String, Object> getPantryStaples(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        if (pantryStaplesService == null) {
            return Map.of("staples", List.of());
        }
        return Map.of("staples", pantryStaplesService.listStaples(accountId));
    }

    @PutMapping("/pantry-staples/toggle")
    public Map<String, Object> togglePantryStaple(
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        if (pantryStaplesService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Dịch vụ tủ gia vị nền chưa sẵn sàng.");
        }
        return pantryStaplesService.toggleOrAddStaple(accountId, body);
    }

    @PostMapping("/pantry-staples/{id}/mark-out")
    public Map<String, Object> markPantryStapleOut(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        if (pantryStaplesService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Dịch vụ tủ gia vị nền chưa sẵn sàng.");
        }
        return pantryStaplesService.markOutAndAddToShopping(accountId, id);
    }

    @GetMapping("/learned-prices")
    public Map<String, Object> getLearnedPrices(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        if (learnedPriceService == null) {
            return Map.of("prices", List.of());
        }
        return Map.of("prices", learnedPriceService.getLearnedPricesSummary(accountId));
    }

    @GetMapping("/monthly-report")
    public Map<String, Object> getMonthlyReport(
            @RequestParam(defaultValue = "30") int days,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        int safeDays = Math.max(7, Math.min(days, 365));
        LocalDate end = LocalDate.now();
        LocalDate start = end.minusDays(safeDays - 1L);

        Map<String, Object> healthSection = new LinkedHashMap<>();
        if (healthProfileRepo != null) {
            healthProfileRepo.findById(accountId).ifPresent(hp -> {
                healthSection.put("bmi", hp.getBmi());
                healthSection.put("bmiCategory", hp.getBmiCategory());
                healthSection.put("weightKg", hp.getWeightKg());
                healthSection.put("heightCm", hp.getHeightCm());
                healthSection.put("targetWeightKg", hp.getTargetWeightKg());
                healthSection.put("weightGoal", hp.getWeightGoal());
            });
        }
        if (weightHistoryRepo != null) {
            List<LichSuCanNang> weights = weightHistoryRepo.findByAccountIdOrderByRecordedDateAscCreatedAtAsc(accountId);
            if (!weights.isEmpty()) {
                double firstW = weights.get(0).getWeightKg().doubleValue();
                double latestW = weights.get(weights.size() - 1).getWeightKg().doubleValue();
                healthSection.put("weightDeltaKg", Math.round((latestW - firstW) * 10.0) / 10.0);
                healthSection.put("weightEntriesCount", weights.size());
            }
        }

        double totalCalories = 0;
        double totalProtein = 0;
        double totalCarbs = 0;
        double totalFat = 0;
        int mealEntries = 0;
        Set<LocalDate> activeDays = new HashSet<>();
        if (diaryRepo != null) {
            for (NhatKyAnUong e : diaryRepo.findByAccountIdAndMealDateBetweenOrderByMealDateAscCreatedAtAsc(accountId, start, end)) {
                mealEntries++;
                activeDays.add(e.getMealDate());
                totalCalories += e.getCalories() != null ? e.getCalories().doubleValue() : 0;
                totalProtein += e.getProtein() != null ? e.getProtein().doubleValue() : 0;
                totalCarbs += e.getCarb() != null ? e.getCarb().doubleValue() : 0;
                totalFat += e.getFat() != null ? e.getFat().doubleValue() : 0;
            }
        }
        int divisor = Math.max(1, activeDays.size());
        Map<String, Object> nutritionSection = new LinkedHashMap<>();
        nutritionSection.put("loggedMealsCount", mealEntries);
        nutritionSection.put("activeDaysCount", activeDays.size());
        nutritionSection.put("avgDailyCalories", Math.round(totalCalories / divisor));
        nutritionSection.put("avgDailyProteinG", Math.round((totalProtein / divisor) * 10.0) / 10.0);
        nutritionSection.put("avgDailyCarbG", Math.round((totalCarbs / divisor) * 10.0) / 10.0);
        nutritionSection.put("avgDailyFatG", Math.round((totalFat / divisor) * 10.0) / 10.0);

        Optional<UUID> groupOpt = familyGroupService != null
                ? familyGroupService.resolveActiveGroupId(accountId)
                : Optional.empty();
        List<DanhSachDiCho> shopping = groupOpt.isPresent()
                ? shoppingRepo.findByFamilyGroupIdOrderByCreatedAtDesc(groupOpt.get())
                : shoppingRepo.findByAccountIdOrderByCreatedAtDesc(accountId);
        List<HoaDonQuet> receipts = groupOpt.isPresent()
                ? receiptRepo.findTop20ByFamilyGroupIdOrderByScannedAtDesc(groupOpt.get())
                : receiptRepo.findTop20ByAccountIdOrderByScannedAtDesc(accountId);

        long plannedSpend = 0;
        long actualSpend = 0;
        int boughtCount = 0;
        for (DanhSachDiCho item : shopping) {
            plannedSpend += Math.max(0, item.getPrice());
            if (item.getActualPrice() != null) {
                actualSpend += Math.max(0, item.getActualPrice());
            } else if (item.isBought()) {
                actualSpend += Math.max(0, item.getPrice());
            }
            if (item.isBought()) boughtCount++;
        }
        long receiptsSpend = 0;
        for (HoaDonQuet r : receipts) {
            if (r.getPurchaseDate() != null && !r.getPurchaseDate().isBefore(start)) {
                receiptsSpend += Math.max(0, r.getTotalAmount());
            }
        }

        Map<String, Object> spendingSection = new LinkedHashMap<>();
        spendingSection.put("plannedVnd", plannedSpend);
        spendingSection.put("actualVnd", Math.max(actualSpend, receiptsSpend));
        spendingSection.put("receiptsCount", receipts.size());
        spendingSection.put("boughtItemsCount", boughtCount);
        spendingSection.put("pendingItemsCount", Math.max(0, shopping.size() - boughtCount));

        Map<String, Object> zeroWasteSection = zeroWasteService.getSummary(accountId, safeDays);

        Map<String, Object> report = new LinkedHashMap<>();
        report.put("days", safeDays);
        report.put("periodStart", start.toString());
        report.put("periodEnd", end.toString());
        report.put("health", healthSection);
        report.put("nutrition", nutritionSection);
        report.put("spending", spendingSection);
        report.put("zeroWaste", zeroWasteSection);
        report.put("sharedHousehold", groupOpt.isPresent());
        return report;
    }

    @GetMapping("/barcode/{code}")
    public Map<String, Object> lookupBarcode(@PathVariable String code, HttpServletRequest request) {
        requireAccountId(request);
        if (barcodeCatalogService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Dịch vụ tra cứu mã vạch chưa sẵn sàng.");
        }
        return barcodeCatalogService.lookupByCode(code);
    }

    @PostMapping(value = "/barcode/scan-image", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public Map<String, Object> scanBarcodeImage(
            @RequestParam(value = "image", required = false) MultipartFile image,
            @RequestParam(value = "barcode", required = false) String barcode,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        if (rateLimiter != null) rateLimiter.checkAllowed("vision", accountId.toString(), 15);
        if (barcodeCatalogService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Dịch vụ tra cứu mã vạch chưa sẵn sàng.");
        }
        if (image == null || image.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng chụp hoặc chọn ảnh mã vạch.");
        }
        if (image.getSize() > MAX_IMAGE_BYTES) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ảnh mã vạch quá lớn (tối đa 15MB).");
        }
        try {
            return barcodeCatalogService.scanFromImage(image.getBytes(), image.getContentType(), barcode);
        } catch (ResponseStatusException ex) {
            throw ex;
        } catch (Exception e) {
            throw new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "Không đọc được ảnh mã vạch: " + e.getMessage());
        }
    }

    @PostMapping("/barcode/custom")
    public Map<String, Object> saveCustomBarcode(
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        if (barcodeCatalogService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Dịch vụ tra cứu mã vạch chưa sẵn sàng.");
        }
        return barcodeCatalogService.saveCustomProduct(accountId, body);
    }

    private UUID requireAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
    }
}
