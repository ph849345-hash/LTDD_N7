package vn.smartcook.shopping;

import jakarta.servlet.http.HttpServletRequest;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.kitchen.FamilyGroupService;
import vn.smartcook.kitchen.FamilySyncEventService;
import vn.smartcook.kitchen.LearnedPriceService;
import vn.smartcook.kitchen.PantryStaplesService;
import vn.smartcook.nutrition.NutritionFoodService;

@RestController
@RequestMapping("/api/shopping")
public class ShoppingController {
    private final DiChoRepository shoppingRepo;
    private final NguyenLieuRepository fridgeRepo;
    private final NutritionFoodService nutritionFoodService;
    private FamilyGroupService familyGroupService;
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
    public void setSyncEventService(FamilySyncEventService syncEventService) {
        this.syncEventService = syncEventService;
    }

    private void publishShoppingSync(UUID actorId, UUID groupId, String action, String summary) {
        if (syncEventService == null) return;
        UUID channel = groupId != null ? groupId : actorId;
        syncEventService.publishToChannel(channel, actorId, "shopping", action, summary);
    }

    @Autowired(required = false)
    public void setFamilyGroupService(FamilyGroupService familyGroupService) {
        this.familyGroupService = familyGroupService;
    }

    public ShoppingController(DiChoRepository shoppingRepo, NguyenLieuRepository fridgeRepo) {
        this(shoppingRepo, fridgeRepo, null);
    }

    @Autowired
    public ShoppingController(
            DiChoRepository shoppingRepo,
            NguyenLieuRepository fridgeRepo,
            NutritionFoodService nutritionFoodService
    ) {
        this.shoppingRepo = shoppingRepo;
        this.fridgeRepo = fridgeRepo;
        this.nutritionFoodService = nutritionFoodService;
    }

    private UUID resolveGroupId(UUID accountId) {
        return familyGroupService != null
                ? familyGroupService.resolveActiveGroupId(accountId).orElse(null)
                : null;
    }

    private List<DanhSachDiCho> loadShoppingByScope(UUID accountId) {
        UUID groupId = resolveGroupId(accountId);
        return groupId != null
                ? shoppingRepo.findByFamilyGroupIdOrderByCreatedAtDesc(groupId)
                : shoppingRepo.findByAccountIdOrderByCreatedAtDesc(accountId);
    }

    @GetMapping("/items")
    public Map<String, Object> listItems(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        // Trả món mới thêm lên đầu để người dùng thấy ngay khi vừa thêm từ công thức
        List<DanhSachDiCho> items = loadShoppingByScope(accountId);
        List<Map<String, Object>> list = items.stream().map(this::toDto).toList();
        return Map.of("items", list);
    }

    @PostMapping("/items")
    public Map<String, Object> addItem(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        String name = body != null && body.get("name") != null ? body.get("name").toString() : null;
        double amtVal = (body != null && body.get("amount") instanceof Number n) ? n.doubleValue() : 1.0;
        String unit = (body != null && body.get("unit") != null) ? body.get("unit").toString() : "phần";
        int priceVal = (body != null && body.get("price") instanceof Number n) ? Math.max(0, n.intValue()) : 0;
        Object rawNote = body != null ? body.get("sourceNote") : null;
        String sourceNote = rawNote != null ? rawNote.toString().trim() : null;
        if (sourceNote != null && sourceNote.isEmpty()) sourceNote = null;
        if (sourceNote != null && sourceNote.length() > 200) sourceNote = sourceNote.substring(0, 200);
        String rawSourceType = body != null && body.get("sourceType") != null ? body.get("sourceType").toString().trim() : "manual";
        String sourceType = normalizeSourceType(rawSourceType);

        String cleanName = name != null ? name.trim() : "";
        if (cleanName.isEmpty()) cleanName = "Nguyên liệu";
        if (cleanName.length() > 150) cleanName = cleanName.substring(0, 150);

        double safeAmt = (Double.isFinite(amtVal) && amtVal > 0) ? amtVal : 1.0;

        String cleanUnit = unit.trim();
        if (cleanUnit.isEmpty()) cleanUnit = "phần";
        if (cleanUnit.length() > 30) cleanUnit = cleanUnit.substring(0, 30);

        String rawCategory = body != null && body.get("category") != null ? body.get("category").toString().trim() : "";
        String cleanCategory = !rawCategory.isEmpty() ? rawCategory : classifyCategory(cleanName);
        if (cleanCategory.length() > 60) cleanCategory = cleanCategory.substring(0, 60);

        DanhSachDiCho item = new DanhSachDiCho();
        item.setAccountId(accountId);
        item.setFamilyGroupId(resolveGroupId(accountId));
        item.setName(cleanName);
        item.setAmount(BigDecimal.valueOf(safeAmt));
        item.setUnit(cleanUnit);
        item.setPrice(priceVal);
        if (body != null && body.get("actualPrice") instanceof Number actualNum) {
            item.setActualPrice(Math.max(0, actualNum.intValue()));
        }
        item.setSourceNote(sourceNote);
        item.setSourceType(sourceType);
        item.setCategory(cleanCategory);
        item.setBought(false);

        item = shoppingRepo.save(item);
        publishShoppingSync(accountId, item.getFamilyGroupId(), "add", "Đã thêm " + item.getName() + " vào Đi chợ");
        return Map.of("item", toDto(item));
    }

    @PatchMapping("/items/{id}/toggle")
    @Transactional
    public Map<String, Object> toggleBought(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        DanhSachDiCho item = findOwnedItem(id, accountId);
        item.setBought(!item.isBought());
        shoppingRepo.save(item);
        publishShoppingSync(accountId, item.getFamilyGroupId(), "toggle", item.getName() + (item.isBought() ? " đã mua" : " bỏ mua"));
        return Map.of("item", toDto(item));
    }

    @PatchMapping("/items/{id}/price")
    @Transactional
    public Map<String, Object> updatePrice(
            @PathVariable UUID id,
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        DanhSachDiCho item = findOwnedItem(id, accountId);
        Object rawPrice = body != null ? body.get("actualPrice") : null;
        if (rawPrice == null) {
            item.setActualPrice(null);
        } else if (rawPrice instanceof Number num) {
            item.setActualPrice(Math.max(0, num.intValue()));
        } else {
            try {
                item.setActualPrice(Math.max(0, Integer.parseInt(rawPrice.toString().trim())));
            } catch (NumberFormatException e) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Giá thực tế không hợp lệ.");
            }
        }
        shoppingRepo.save(item);
        if (learnedPriceService != null && item.getActualPrice() != null && item.getActualPrice() > 0) {
            learnedPriceService.recordPurchasePrice(
                    accountId,
                    item.getName(),
                    item.getAmount() != null ? item.getAmount().doubleValue() : 1.0,
                    item.getUnit(),
                    item.getActualPrice(),
                    "Đi chợ SmartCook",
                    "shopping",
                    LocalDate.now()
            );
        }
        publishShoppingSync(accountId, item.getFamilyGroupId(), "price", "Đã cập nhật giá " + item.getName());
        return Map.of("item", toDto(item));
    }

    @PatchMapping("/items/{id}")
    @Transactional
    public Map<String, Object> updateItem(
            @PathVariable UUID id,
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        DanhSachDiCho item = findOwnedItem(id, accountId);
        if (body != null) {
            if (body.get("name") instanceof String s && !s.trim().isEmpty()) {
                String trimmed = s.trim();
                item.setName(trimmed.length() > 150 ? trimmed.substring(0, 150) : trimmed);
            }
            if (body.get("price") instanceof Number n) {
                item.setPrice(Math.max(0, n.intValue()));
            }
            if (body.containsKey("actualPrice")) {
                Object rawActual = body.get("actualPrice");
                item.setActualPrice(rawActual instanceof Number n ? Math.max(0, n.intValue()) : null);
            }
            if (body.get("unit") instanceof String u && !u.trim().isEmpty()) {
                String trimmedUnit = u.trim();
                item.setUnit(trimmedUnit.length() > 30 ? trimmedUnit.substring(0, 30) : trimmedUnit);
            }
            if (body.get("amount") instanceof Number a && Double.isFinite(a.doubleValue()) && a.doubleValue() > 0) {
                item.setAmount(BigDecimal.valueOf(a.doubleValue()));
            }
        }
        shoppingRepo.save(item);
        if (learnedPriceService != null && item.getActualPrice() != null && item.getActualPrice() > 0) {
            learnedPriceService.recordPurchasePrice(
                    accountId,
                    item.getName(),
                    item.getAmount() != null ? item.getAmount().doubleValue() : 1.0,
                    item.getUnit(),
                    item.getActualPrice(),
                    "Đi chợ SmartCook",
                    "shopping",
                    LocalDate.now()
            );
        }
        publishShoppingSync(accountId, item.getFamilyGroupId(), "update", "Đã sửa " + item.getName());
        return Map.of("item", toDto(item));
    }

    @DeleteMapping("/items/{id}")
    @Transactional
    public Map<String, String> deleteItem(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        DanhSachDiCho item = findOwnedItem(id, accountId);
        UUID grp = item.getFamilyGroupId();
        String itemName = item.getName();
        shoppingRepo.delete(item);
        publishShoppingSync(accountId, grp, "delete", "Đã xóa " + itemName);
        return Map.of("message", "Đã xóa khỏi danh sách đi chợ.");
    }

    @DeleteMapping("/items")
    @Transactional
    public Map<String, Object> clearItems(
            @RequestParam(required = false, defaultValue = "false") boolean boughtOnly,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        UUID groupId = resolveGroupId(accountId);
        if (boughtOnly) {
            if (groupId != null) shoppingRepo.deleteByFamilyGroupIdAndBoughtTrue(groupId);
            else shoppingRepo.deleteByAccountIdAndBoughtTrue(accountId);
            publishShoppingSync(accountId, groupId, "clear_bought", "Đã xóa các món đã mua");
            return Map.of("cleared", true, "message", "Đã xóa các món đã mua khỏi danh sách đi chợ.");
        }
        if (groupId != null) shoppingRepo.deleteByFamilyGroupId(groupId);
        else shoppingRepo.deleteByAccountId(accountId);
        publishShoppingSync(accountId, groupId, "clear_all", "Đã dọn sạch danh sách đi chợ");
        return Map.of("cleared", true, "message", "Đã dọn sạch toàn bộ danh sách đi chợ.");
    }

    @PostMapping("/add-to-fridge")
    @Transactional
    public Map<String, Object> addBoughtToFridge(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        UUID groupId = resolveGroupId(accountId);
        List<DanhSachDiCho> boughtItems = groupId != null
                ? shoppingRepo.findByFamilyGroupIdAndBoughtTrue(groupId)
                : shoppingRepo.findByAccountIdAndBoughtTrue(accountId);
        if (boughtItems.isEmpty()) {
            return Map.of("addedCount", 0, "message", "Chưa có nguyên liệu nào được đánh dấu đã mua.");
        }

        LocalDate today = LocalDate.now();
        List<NguyenLieuTuLanh> existingFridge = new ArrayList<>(
                groupId != null
                        ? fridgeRepo.findByFamilyGroupIdOrderByExpiryDateAsc(groupId)
                        : fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId)
        );
        int count = 0;
        for (DanhSachDiCho b : boughtItems) {
            NguyenLieuTuLanh mergeTarget = null;
            BigDecimal addQty = b.getAmount();
            for (NguyenLieuTuLanh existing : existingFridge) {
                boolean expired = existing.getExpiryDate() != null && existing.getExpiryDate().isBefore(today);
                if (expired) continue;
                if (!FridgeController.matchesIngredientName(existing.getName(), b.getName())) continue;
                Optional<BigDecimal> converted = FridgeController.tryConvertToTargetUnit(
                        b.getAmount(), b.getUnit(), existing.getUnit()
                );
                if (converted.isPresent()) {
                    mergeTarget = existing;
                    addQty = converted.get();
                    break;
                }
            }

            if (mergeTarget != null) {
                mergeTarget.setQuantity(mergeTarget.getQuantity().add(addQty));
                if (mergeTarget.getExpiryDate() == null || mergeTarget.getExpiryDate().isBefore(today.plusDays(4))) {
                    mergeTarget.setExpiryDate(today.plusDays(4));
                }
                if (nutritionFoodService != null) {
                    mergeTarget.setWeightGrams(null);
                    FridgeController.enrichItemNutrition(mergeTarget, nutritionFoodService);
                }
                fridgeRepo.save(mergeTarget);
            } else {
                NguyenLieuTuLanh fridgeItem = new NguyenLieuTuLanh();
                fridgeItem.setAccountId(accountId);
                fridgeItem.setFamilyGroupId(groupId);
                fridgeItem.setName(b.getName());
                fridgeItem.setQuantity(b.getAmount());
                fridgeItem.setUnit(b.getUnit());
                fridgeItem.setCategory(FridgeController.inferCategory(b.getName()));
                fridgeItem.setPurchasedDate(today);
                fridgeItem.setExpiryDate(today.plusDays(4));
                FridgeController.enrichItemNutrition(fridgeItem, nutritionFoodService);
                fridgeItem = fridgeRepo.save(fridgeItem);
                existingFridge.add(fridgeItem);
            }
            count++;
        }

        shoppingRepo.deleteAll(boughtItems);
        publishShoppingSync(accountId, groupId, "transfer", "Đã chuyển " + count + " món vào tủ lạnh");
        return Map.of("addedCount", count, "message", "Đã chuyển " + count + " nguyên liệu vào tủ lạnh thành công.");
    }

    private Map<String, Object> toDto(DanhSachDiCho item) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", item.getId().toString());
        m.put("name", item.getName());
        m.put("amount", item.getAmount().doubleValue());
        m.put("unit", item.getUnit());
        m.put("price", item.getPrice());
        m.put("actualPrice", item.getActualPrice());
        m.put("bought", item.isBought());
        m.put("sourceNote", item.getSourceNote() != null ? item.getSourceNote() : "");
        m.put("sourceType", item.getSourceType() != null ? item.getSourceType() : "manual");
        m.put("category", (item.getCategory() != null && !item.getCategory().isBlank())
                ? item.getCategory()
                : classifyCategory(item.getName()));
        return m;
    }

    /**
     * Đồng bộ danh sách mua sắm thông minh (dùng chung cho Meal Plan, Công thức & AI Hub):
     * - Gộp nguyên liệu trùng & đồng nghĩa; chỉ quy đổi khi đơn vị tương thích (không cộng nhầm g với ml).
     * - Trừ phần đã có thực tế trong tủ lạnh nếu đổi được đơn vị đáng tin cậy.
     * - Bảo toàn nguyên liệu nhập tay ("manual") khi đồng bộ lại từ thực đơn.
     */
    @PostMapping("/sync-smart")
    @Transactional
    public Map<String, Object> syncSmartShopping(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        if (body == null || !(body.get("items") instanceof List<?> list)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Danh sách nguyên liệu đồng bộ không hợp lệ.");
        }
        String sourceType = normalizeSourceType(body.get("sourceType") != null ? body.get("sourceType").toString() : "meal_plan");
        boolean replaceSameSource = Boolean.TRUE.equals(body.get("replaceSameSource"));
        boolean deductFridge = body.get("deductFridge") == null || Boolean.TRUE.equals(body.get("deductFridge"));

        List<SmartIngredientInput> parsed = new ArrayList<>();
        for (Object o : list) {
            if (!(o instanceof Map<?, ?> row)) continue;
            String name = row.get("name") != null ? row.get("name").toString().trim() : "";
            if (name.isEmpty()) continue;
            double amount = row.get("amount") instanceof Number n && Double.isFinite(n.doubleValue()) && n.doubleValue() > 0
                    ? n.doubleValue() : 1.0;
            String unit = row.get("unit") != null ? row.get("unit").toString().trim() : "phần";
            if (unit.isEmpty()) unit = "phần";
            int price = row.get("price") instanceof Number n ? Math.max(0, n.intValue()) : 0;
            String sourceNote = row.get("sourceNote") != null ? row.get("sourceNote").toString().trim() : "";
            parsed.add(new SmartIngredientInput(name, amount, unit, price, sourceNote));
        }

        return applySmartSync(accountId, parsed, sourceType, replaceSameSource, deductFridge);
    }

    public record SmartIngredientInput(String name, double amount, String unit, int price, String sourceNote) { }

    @Transactional
    public Map<String, Object> applySmartSync(
            UUID accountId,
            List<SmartIngredientInput> rawInputs,
            String sourceType,
            boolean replaceSameSource,
            boolean deductFridge
    ) {
        String safeSource = normalizeSourceType(sourceType);
        UUID groupId = resolveGroupId(accountId);
        List<DanhSachDiCho> existingAll = new ArrayList<>(loadShoppingByScope(accountId));
        if (replaceSameSource && !"manual".equals(safeSource)) {
            List<DanhSachDiCho> toRemove = existingAll.stream()
                    .filter(i -> !i.isBought() && safeSource.equalsIgnoreCase(i.getSourceType()))
                    .toList();
            if (!toRemove.isEmpty()) {
                shoppingRepo.deleteAll(toRemove);
                existingAll.removeAll(toRemove);
            }
        }

        Set<String> availableStaples = pantryStaplesService != null
                ? pantryStaplesService.getAvailableStapleNamesNormalized(accountId)
                : Set.of();
        int coveredByStaplesCount = 0;

        // 1. Gộp danh sách đầu vào theo tên chuẩn hóa / đồng nghĩa + đơn vị tương thích
        List<SmartIngredientInput> merged = new ArrayList<>();
        for (SmartIngredientInput in : rawInputs) {
            if (in.name() == null || in.name().isBlank()) continue;
            if (!"manual".equals(safeSource) && PantryStaplesService.matchesAvailableStaple(in.name(), availableStaples)) {
                coveredByStaplesCount++;
                continue;
            }
            int idx = -1;
            double addAmt = in.amount();
            String targetUnit = in.unit();
            for (int i = 0; i < merged.size(); i++) {
                SmartIngredientInput cur = merged.get(i);
                if (!FridgeController.matchesIngredientName(cur.name(), in.name())) continue;
                Optional<BigDecimal> converted = FridgeController.tryConvertToTargetUnit(
                        BigDecimal.valueOf(in.amount()), in.unit(), cur.unit());
                if (converted.isPresent()) {
                    idx = i;
                    addAmt = cur.amount() + converted.get().doubleValue();
                    targetUnit = cur.unit();
                    break;
                }
            }
            if (idx >= 0) {
                SmartIngredientInput cur = merged.get(idx);
                String note = combineNotes(cur.sourceNote(), in.sourceNote());
                merged.set(idx, new SmartIngredientInput(cur.name(), roundAmount(addAmt), targetUnit, cur.price() + in.price(), note));
            } else {
                merged.add(in);
            }
        }

        // 2. Trừ tồn kho tủ lạnh thực tế nếu bật và đơn vị quy đổi được đáng tin cậy
        LocalDate today = LocalDate.now();
        List<NguyenLieuTuLanh> fridgeItems = deductFridge
                ? (groupId != null
                        ? fridgeRepo.findByFamilyGroupIdOrderByExpiryDateAsc(groupId)
                        : fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId)).stream()
                        .filter(f -> f.getExpiryDate() == null || !f.getExpiryDate().isBefore(today))
                        .toList()
                : List.of();
        Map<UUID, BigDecimal> remainingFridgePool = new HashMap<>();
        for (NguyenLieuTuLanh f : fridgeItems) {
            remainingFridgePool.put(f.getId(), f.getQuantity() != null ? f.getQuantity() : BigDecimal.ZERO);
        }

        int addedCount = 0;
        int updatedCount = 0;
        int coveredByFridgeCount = 0;

        for (SmartIngredientInput item : merged) {
            double needed = item.amount();
            boolean hasUnconvertibleFridgeMatch = false;
            if (deductFridge) {
                for (NguyenLieuTuLanh f : fridgeItems) {
                    if (!FridgeController.matchesIngredientName(f.getName(), item.name())) continue;
                    BigDecimal avail = remainingFridgePool.getOrDefault(f.getId(), BigDecimal.ZERO);
                    if (avail.compareTo(BigDecimal.ZERO) <= 0) continue;
                    Optional<BigDecimal> availInNeedUnit = FridgeController.tryConvertToTargetUnit(avail, f.getUnit(), item.unit());
                    if (availInNeedUnit.isPresent()) {
                        double availVal = availInNeedUnit.get().doubleValue();
                        if (availVal >= needed) {
                            Optional<BigDecimal> consumeInFridgeUnit = FridgeController.tryConvertToTargetUnit(
                                    BigDecimal.valueOf(needed), item.unit(), f.getUnit());
                            consumeInFridgeUnit.ifPresent(c -> remainingFridgePool.put(f.getId(), avail.subtract(c).max(BigDecimal.ZERO)));
                            needed = 0;
                            break;
                        }
                        remainingFridgePool.put(f.getId(), BigDecimal.ZERO);
                        needed -= availVal;
                    } else {
                        hasUnconvertibleFridgeMatch = true;
                    }
                }
            }
            if (needed <= 0.01) {
                coveredByFridgeCount++;
                continue;
            }
            String enrichedNote = hasUnconvertibleFridgeMatch
                    ? combineNotes(item.sourceNote(), "Cần kiểm tra tủ lạnh")
                    : item.sourceNote();

            // Quy đổi đẹp sang kg / l nếu >= 1000g / 1000ml
            double finalAmt = needed;
            String finalUnit = item.unit();
            if ("g".equalsIgnoreCase(finalUnit) && finalAmt >= 1000.0) {
                finalAmt = roundAmount(finalAmt / 1000.0);
                finalUnit = "kg";
            } else if ("ml".equalsIgnoreCase(finalUnit) && finalAmt >= 1000.0) {
                finalAmt = roundAmount(finalAmt / 1000.0);
                finalUnit = "l";
            } else {
                finalAmt = roundAmount(finalAmt);
            }

            // Tìm item chưa mua cùng tên + đơn vị tương thích để cộng dồn thay vì bỏ qua hay trùng dòng
            DanhSachDiCho matchExisting = null;
            BigDecimal convertedAdd = BigDecimal.valueOf(finalAmt);
            for (DanhSachDiCho ex : existingAll) {
                if (ex.isBought()) continue;
                if (!FridgeController.matchesIngredientName(ex.getName(), item.name())) continue;
                Optional<BigDecimal> conv = FridgeController.tryConvertToTargetUnit(
                        BigDecimal.valueOf(finalAmt), finalUnit, ex.getUnit());
                if (conv.isPresent()) {
                    matchExisting = ex;
                    convertedAdd = conv.get();
                    break;
                }
            }

            if (matchExisting != null) {
                matchExisting.setAmount(matchExisting.getAmount().add(convertedAdd));
                if (item.price() > 0) {
                    matchExisting.setPrice(matchExisting.getPrice() + item.price());
                }
                matchExisting.setSourceNote(combineNotes(matchExisting.getSourceNote(), enrichedNote));
                shoppingRepo.save(matchExisting);
                updatedCount++;
            } else {
                DanhSachDiCho created = new DanhSachDiCho();
                created.setAccountId(accountId);
                created.setFamilyGroupId(groupId);
                created.setName(item.name().length() > 150 ? item.name().substring(0, 150) : item.name());
                created.setAmount(BigDecimal.valueOf(finalAmt));
                created.setUnit(finalUnit.length() > 30 ? finalUnit.substring(0, 30) : finalUnit);
                int resolvedPrice = item.price();
                if (resolvedPrice <= 0 && learnedPriceService != null) {
                    resolvedPrice = learnedPriceService.estimatePriceForIngredient(
                            accountId, item.name(), finalAmt, finalUnit
                    );
                }
                created.setPrice(Math.max(0, resolvedPrice));
                created.setSourceNote(enrichedNote != null && enrichedNote.length() > 200
                        ? enrichedNote.substring(0, 200)
                        : (enrichedNote != null && !enrichedNote.isEmpty() ? enrichedNote : null));
                created.setSourceType(safeSource);
                created.setCategory(classifyCategory(item.name()));
                created.setBought(false);
                DanhSachDiCho saved = shoppingRepo.save(created);
                existingAll.add(saved);
                addedCount++;
            }
        }

        List<Map<String, Object>> latest = loadShoppingByScope(accountId)
                .stream().map(this::toDto).toList();
        Map<String, Object> res = new LinkedHashMap<>();
        res.put("items", latest);
        res.put("addedCount", addedCount);
        res.put("updatedCount", updatedCount);
        res.put("coveredByFridgeCount", coveredByFridgeCount);
        res.put("coveredByStaplesCount", coveredByStaplesCount);
        res.put("message", "Đã đồng bộ danh sách mua sắm: thêm mới " + addedCount + " món, gộp thêm " + updatedCount + " món"
                + (coveredByFridgeCount > 0 ? ", đã có đủ trong tủ lạnh " + coveredByFridgeCount + " món" : "")
                + (coveredByStaplesCount > 0 ? ", bỏ qua " + coveredByStaplesCount + " gia vị nền sẵn có." : "."));
        publishShoppingSync(accountId, groupId, "sync_smart", "Đã đồng bộ " + (addedCount + updatedCount) + " nguyên liệu");
        return res;
    }

    public static String normalizeSourceType(String raw) {
        if (raw == null || raw.isBlank()) return "manual";
        String n = raw.trim().toLowerCase(Locale.ROOT);
        return switch (n) {
            case "meal_plan", "recipe", "ai_assistant", "pantry_staple", "receipt" -> n;
            default -> "manual";
        };
    }

    public static String classifyCategory(String name) {
        String n = FridgeController.normalizeName(name);
        if (n.contains("tom") || n.contains("muc") || n.contains("cua") || n.contains("ngheu")
                || n.contains("so ") || n.contains("ca hoi") || n.contains("ca loc") || n.contains("ca thu")
                || n.contains("ca ngu") || n.contains("ca basa") || n.contains("ca dieu")
                || n.contains("ca nuc") || n.contains("ca tra") || n.contains("hai san")
                || n.contains("cha ca") || n.contains("ca ") || n.equals("ca")) {
            return "Cá và hải sản";
        }
        if (n.contains("thit") || n.contains("suon") || n.contains("ba chi") || n.contains("ga")
                || n.contains("vit") || n.contains("gio lua") || n.contains("cha lua") || n.contains("xuc xich")
                || n.contains("lap xuong")) {
            return "Thịt";
        }
        if (n.contains("trung") || n.contains("sua") || n.contains("pho mai") || n.contains("bo lat")
                || n.contains("yaourt") || n.contains("yogurt")) {
            return "Trứng và sữa";
        }
        if (n.contains("gao") || n.contains("bun") || n.contains("pho") || n.contains("banh mi")
                || n.contains("mi ") || n.contains("nui") || n.contains("yen mach") || n.contains("bot mi")
                || n.contains("bot nang") || n.contains("bot gao") || n.contains("ngu coc")
                || n.contains("hat kho") || n.contains("hat dieu") || n.contains("hanh nhan")
                || n.contains("dau phong") || n.contains("dau xanh") || n.contains("dau do")
                || n.contains("dau den") || n.contains("moc nhi") || n.contains("nam huong kho")) {
            return "Thực phẩm khô";
        }
        if (n.contains("nuoc mam") || n.contains("nuoc tuong") || n.contains("xi dau") || n.contains("hat nem")
                || n.contains("muoi") || n.contains("duong") || n.contains("tieu") || n.contains("dau an")
                || n.contains("dau o liu") || n.contains("dau hao") || n.contains("giam") || n.contains("tuong ot")
                || n.contains("sa te") || n.contains("mat ong") || n.contains("mayonnaise") || n.contains("bot ngot")
                || n.contains("toi") || n.contains("gung") || n.contains("sa ") || n.contains("nghe")
                || n.contains("xot") || n.contains("mut")) {
            return "Gia vị";
        }
        if (n.contains("rau") || n.contains("cai") || n.contains("can o") || n.contains("tan o")
                || n.contains("mong toi") || n.contains("xa lach") || n.contains("ngo ri") || n.contains("hanh")
                || n.contains("ca chua") || n.contains("ca rot") || n.contains("khoai") || n.contains("bi ")
                || n.contains("bau") || n.contains("muop") || n.contains("dua leo") || n.contains("su su")
                || n.contains("nam") || n.contains("gia do") || n.contains("dau bap") || n.contains("dau que")
                || n.contains("bong cai") || n.contains("sup lo") || n.contains("ot chuong") || n.contains("chuoi")
                || n.contains("tao") || n.contains("cam") || n.contains("chanh") || n.contains("dau tay")
                || n.contains("viet quat") || n.contains("nho")) {
            return "Rau củ";
        }
        return "Các nhóm khác";
    }

    private static double roundAmount(double v) {
        return Math.round(v * 10.0) / 10.0;
    }

    private static String combineNotes(String a, String b) {
        String s1 = a == null ? "" : a.trim();
        String s2 = b == null ? "" : b.trim();
        if (s1.isEmpty()) return s2;
        if (s2.isEmpty() || s1.contains(s2)) return s1;
        String joined = s1 + " • " + s2;
        return joined.length() > 200 ? joined.substring(0, 197) + "..." : joined;
    }

    private UUID requireAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) {
            return uuid;
        }
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
    }

    private DanhSachDiCho findOwnedItem(UUID id, UUID accountId) {
        UUID groupId = resolveGroupId(accountId);
        return shoppingRepo.findById(id)
                .filter(i -> i.getAccountId().equals(accountId)
                        || (groupId != null && groupId.equals(i.getFamilyGroupId())))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy món hàng."));
    }
}
