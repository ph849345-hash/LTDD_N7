package vn.smartcook.nutrition;

import java.text.Normalizer;
import java.util.*;
import org.springframework.stereotype.Service;
import static vn.smartcook.nutrition.NutritionWorkflowDtos.round1;
import vn.smartcook.nutrition.NutritionWorkflowDtos.*;

@Service
public class NutritionFoodService {
    private static final long CATALOG_TTL_MS = 5 * 60 * 1000L;

    private record CatalogCache(
            List<ThucPhamDinhDuong> orderedAll,
            Map<UUID, ThucPhamDinhDuong> byId,
            long loadedAtMillis
    ) { }

    private final ThucPhamDinhDuongRepository foodRepo;
    private volatile CatalogCache catalogCache;

    public NutritionFoodService(ThucPhamDinhDuongRepository foodRepo) {
        this.foodRepo = foodRepo;
    }

    public void evictCache() {
        catalogCache = null;
    }

    private CatalogCache getCatalog() {
        long now = System.currentTimeMillis();
        CatalogCache snap = catalogCache;
        if (snap != null && (now - snap.loadedAtMillis()) < CATALOG_TTL_MS) {
            return snap;
        }
        synchronized (this) {
            snap = catalogCache;
            if (snap != null && (System.currentTimeMillis() - snap.loadedAtMillis()) < CATALOG_TTL_MS) {
                return snap;
            }
            List<ThucPhamDinhDuong> rawOrdered = foodRepo.findAllByOrderByNameViAsc();
            List<ThucPhamDinhDuong> list = (rawOrdered != null && !rawOrdered.isEmpty())
                    ? rawOrdered
                    : Optional.ofNullable(foodRepo.findAll()).orElse(List.of());
            List<ThucPhamDinhDuong> sorted = new ArrayList<>(list);
            if (rawOrdered == null || rawOrdered.isEmpty()) {
                sorted.sort(Comparator.comparing(
                        f -> f.getNameVi() == null ? "" : f.getNameVi(),
                        String.CASE_INSENSITIVE_ORDER));
            }
            Map<UUID, ThucPhamDinhDuong> map = new HashMap<>(Math.max(16, sorted.size() * 2));
            for (ThucPhamDinhDuong f : sorted) {
                if (f.getId() != null) map.put(f.getId(), f);
            }
            CatalogCache fresh = new CatalogCache(
                    Collections.unmodifiableList(sorted),
                    Collections.unmodifiableMap(map),
                    System.currentTimeMillis()
            );
            catalogCache = fresh;
            return fresh;
        }
    }

    public List<NutritionFoodDto> searchFoods(String query, String cookingState, int limit) {
        String normQ = normalize(query);
        String stateFilter = normalizeState(cookingState);
        int cap = Math.max(1, Math.min(limit, 50));

        List<ThucPhamDinhDuong> all = getCatalog().orderedAll();
        List<ScoredFood> scored = new ArrayList<>();
        for (ThucPhamDinhDuong food : all) {
            if (stateFilter != null && !stateFilter.equalsIgnoreCase(food.getCookingState())) {
                continue;
            }
            if (normQ.isEmpty()) {
                scored.add(new ScoredFood(food, 10));
                continue;
            }
            int score = scoreMatch(normQ, food, stateFilter);
            if (score > 0) {
                scored.add(new ScoredFood(food, score));
            }
        }
        scored.sort((a, b) -> {
            int cmp = Integer.compare(b.score(), a.score());
            if (cmp != 0) return cmp;
            return a.food().getNameVi().compareToIgnoreCase(b.food().getNameVi());
        });
        return scored.stream().limit(cap).map(s -> NutritionFoodDto.from(s.food())).toList();
    }

    public Optional<ThucPhamDinhDuong> findBestMatch(String ingredientName, String preferredState, UUID explicitFoodId) {
        CatalogCache cache = getCatalog();
        if (explicitFoodId != null) {
            ThucPhamDinhDuong cached = cache.byId().get(explicitFoodId);
            if (cached != null) return Optional.of(cached);
            Optional<ThucPhamDinhDuong> exact = foodRepo.findById(explicitFoodId);
            if (exact.isPresent()) return exact;
        }
        String norm = normalize(ingredientName);
        if (norm.isEmpty()) return Optional.empty();

        String desiredState = normalizeState(preferredState);
        if (desiredState == null) {
            desiredState = inferCookingState(norm);
        }

        List<ThucPhamDinhDuong> all = cache.orderedAll();
        ThucPhamDinhDuong best = null;
        int bestScore = 0;
        for (ThucPhamDinhDuong food : all) {
            int score = scoreMatch(norm, food, desiredState);
            if (score > bestScore) {
                bestScore = score;
                best = food;
            }
        }
        return bestScore >= 40 ? Optional.ofNullable(best) : Optional.empty();
    }

    public IngredientNutritionBreakdown evaluateIngredient(IngredientLookupInput input) {
        String rawName = input != null && input.name() != null ? input.name().trim() : "";
        double amount = (input != null && input.quantity() != null && input.quantity() > 0) ? input.quantity() : 1.0;
        String unit = (input != null && input.unit() != null && !input.unit().isBlank()) ? input.unit().trim() : "g";

        Optional<ThucPhamDinhDuong> matchedOpt = findBestMatch(
                rawName,
                input != null ? input.cookingState() : null,
                input != null ? input.foodId() : null
        );

        double weightGrams;
        boolean estimatedFromUnit;
        if (input != null && input.weightGrams() != null && input.weightGrams() > 0) {
            weightGrams = round1(input.weightGrams());
            estimatedFromUnit = false;
        } else {
            GramEstimate est = estimateGrams(amount, unit, matchedOpt.orElse(null));
            weightGrams = est.grams();
            estimatedFromUnit = est.estimated();
        }

        if (matchedOpt.isEmpty()) {
            String state = normalizeState(input != null ? input.cookingState() : null);
            if (state == null) state = inferCookingState(normalize(rawName));
            return new IngredientNutritionBreakdown(
                    rawName,
                    amount,
                    unit,
                    weightGrams,
                    estimatedFromUnit,
                    false,
                    null,
                    null,
                    null,
                    state,
                    "chin".equals(state) ? "Đã chế biến" : "Nguyên liệu sống",
                    null,
                    null,
                    null,
                    "Chưa có dữ liệu dinh dưỡng chuẩn cho nguyên liệu này — hãy tìm chọn thực phẩm tương ứng."
            );
        }

        ThucPhamDinhDuong food = matchedOpt.get();
        MacroValues per100g = new MacroValues(
                food.getCaloriesPer100g().doubleValue(),
                food.getProteinPer100g().doubleValue(),
                food.getCarbPer100g().doubleValue(),
                food.getFatPer100g().doubleValue(),
                food.getFiberPer100g().doubleValue(),
                food.getSugarPer100g().doubleValue(),
                food.getSodiumMgPer100g().doubleValue()
        );
        MacroValues total = per100g.scale(weightGrams / 100.0);
        String state = food.getCookingState();
        String notice = estimatedFromUnit
                ? "Khối lượng được quy đổi tham khảo từ đơn vị \"" + unit + "\" — bạn có thể chỉnh gram thực tế."
                : null;

        return new IngredientNutritionBreakdown(
                rawName.isEmpty() ? food.getNameVi() : rawName,
                amount,
                unit,
                weightGrams,
                estimatedFromUnit,
                true,
                food.getId(),
                food.getNameVi(),
                food.getFoodGroup(),
                state,
                "chin".equalsIgnoreCase(state) ? "Đã chế biến" : "Nguyên liệu sống",
                food.getDataSource(),
                per100g,
                total,
                notice
        );
    }

    public List<IngredientNutritionBreakdown> evaluateBatch(List<IngredientLookupInput> inputs) {
        if (inputs == null || inputs.isEmpty()) return List.of();
        return inputs.stream().map(this::evaluateIngredient).toList();
    }

    public record GramEstimate(double grams, boolean estimated) { }

    public GramEstimate estimateGrams(double amount, String unit, ThucPhamDinhDuong food) {
        String u = normalize(unit);
        double safeAmt = amount > 0 ? amount : 1.0;

        if (u.equals("g") || u.equals("gr") || u.equals("gram") || u.equals("gam")) {
            return new GramEstimate(round1(safeAmt), false);
        }
        if (u.equals("kg") || u.equals("kilogram")) {
            return new GramEstimate(round1(safeAmt * 1000.0), false);
        }
        if (u.equals("ml")) {
            return new GramEstimate(round1(safeAmt), false);
        }
        if (u.equals("l") || u.equals("lit")) {
            return new GramEstimate(round1(safeAmt * 1000.0), false);
        }
        if (u.contains("muong ca phe") || u.contains("muong cafe") || u.equals("tsp") || u.equals("thia ca phe")) {
            return new GramEstimate(round1(safeAmt * 5.0), true);
        }
        if (u.contains("muong canh") || u.equals("tbsp") || u.equals("thia canh")
                || u.equals("muong") || u.equals("thia")) {
            return new GramEstimate(round1(safeAmt * 15.0), true);
        }
        if (food != null && food.getServingWeightGrams() != null && food.getServingWeightGrams().doubleValue() > 0) {
            String defU = normalize(food.getDefaultUnit());
            if (!defU.equals("g") && !defU.equals("ml") && (u.equals(defU)
                    || (isPieceUnit(u) && isPieceUnit(defU)))) {
                return new GramEstimate(round1(safeAmt * food.getServingWeightGrams().doubleValue()), true);
            }
        }
        String foodName = food != null ? normalize(food.getNameVi()) : "";
        double perUnit = switch (u) {
            case "qua", "trai" -> foodName.contains("trung") ? 55.0 : 100.0;
            case "cu" -> 110.0;
            case "bo", "mo" -> 200.0;
            case "lat" -> 3.0;
            case "tep" -> 4.0;
            case "nhanh" -> 12.0;
            case "mieng", "khuc" -> 100.0;
            case "con" -> 180.0;
            case "chen", "bat" -> 150.0;
            case "to", "dia", "phan" -> 250.0;
            case "o" -> 90.0;
            case "hop", "lon", "goi", "tui" -> 150.0;
            case "vi" -> 300.0;
            case "chai", "hu" -> 200.0;
            case "cay" -> foodName.contains("xuc xich") ? 50.0 : 15.0;
            default -> food != null && food.getServingWeightGrams() != null
                    ? food.getServingWeightGrams().doubleValue()
                    : 100.0;
        };
        return new GramEstimate(round1(safeAmt * perUnit), true);
    }

    private boolean isPieceUnit(String u) {
        return u.equals("qua") || u.equals("trai") || u.equals("cu") || u.equals("mieng") || u.equals("o");
    }

    private int scoreMatch(String normQuery, ThucPhamDinhDuong food, String desiredState) {
        String foodNorm = normalize(food.getNormalizedName());
        String foodVi = normalize(food.getNameVi());
        String foodEn = normalize(food.getNameEn());

        int baseScore = 0;

        // 1. Khớp chính xác hoàn toàn
        if (normQuery.equals(foodNorm) || normQuery.equals(foodVi) || (!foodEn.isEmpty() && normQuery.equals(foodEn))) {
            baseScore = 140;
        }

        // 2. Khớp từ khóa chuẩn (ưu tiên từ khóa dài hơn để "bo dau phong" thắng "bo", "dau hu chien" thắng "dau hu")
        if (baseScore == 0 && food.getSearchKeywords() != null && !food.getSearchKeywords().isBlank()) {
            for (String rawKw : food.getSearchKeywords().split(",")) {
                String kw = normalize(rawKw);
                if (kw.isEmpty()) continue;
                if (normQuery.equals(kw)) {
                    baseScore = Math.max(baseScore, 130 + Math.min(20, kw.length()));
                } else if (containsWholePhrase(normQuery, kw)) {
                    // Cụm dài >= 2 từ khớp nguyên cụm trong tên nguyên liệu (VD: "thit bo thai lat" chứa "thit bo")
                    int bonus = kw.contains(" ") ? 95 + Math.min(25, kw.length()) : (kw.length() >= 3 ? 65 + kw.length() : 0);
                    baseScore = Math.max(baseScore, bonus);
                } else if (normQuery.length() >= 3 && containsWholePhrase(kw, normQuery)) {
                    baseScore = Math.max(baseScore, 75 + Math.min(20, normQuery.length()));
                }
            }
        }

        // 3. Khớp cụm từ trên tên chuẩn hóa / tên tiếng Việt
        if (baseScore == 0) {
            if (containsWholePhrase(normQuery, foodNorm) && (foodNorm.contains(" ") || foodNorm.length() >= 3)) {
                baseScore = 80 + Math.min(20, foodNorm.length());
            } else if (normQuery.length() >= 3 && containsWholePhrase(foodVi, normQuery)) {
                baseScore = 70 + Math.min(20, normQuery.length());
            }
        }

        if (baseScore == 0) return 0;

        // 4. Tránh nhầm từ ngắn gây sai ngữ nghĩa (VD: "bo dau phong" không được khớp "bo lat" hay "bo trai")
        if ((normQuery.contains("bo dau phong") || normQuery.contains("bo lac"))
                && (foodNorm.equals("bo trai") || foodNorm.equals("bo lat"))) {
            return 0;
        }
        if ((normQuery.equals("bo") || normQuery.contains("bo sap") || normQuery.contains("bo 034")
                || normQuery.contains("bo trai") || normQuery.contains("qua bo") || normQuery.contains("trai bo"))
                && "song".equalsIgnoreCase(desiredState)
                && foodNorm.equals("bo lat")) {
            return 0;
        }
        if ((normQuery.contains("bo lat") || normQuery.contains("bo dong vat") || normQuery.contains("bo tuong"))
                && foodNorm.equals("bo trai")) {
            return 0;
        }
        if (normQuery.contains("mang cut") && foodNorm.startsWith("mang ") && !foodNorm.equals("mang cut")) {
            return 0;
        }
        if (!normQuery.contains("mang cut") && normQuery.contains("mang") && foodNorm.equals("mang cut")) {
            return 0;
        }
        if ((normQuery.contains("chanh day") || normQuery.contains("chanh leo")) && foodNorm.equals("chanh")) {
            return 0;
        }
        if (!normQuery.contains("chanh day") && !normQuery.contains("chanh leo") && foodNorm.equals("chanh day")) {
            return 0;
        }
        if (normQuery.contains("dua luoi") && (foodNorm.equals("dua hau") || foodNorm.equals("dua leo") || foodNorm.equals("dua thom"))) {
            return 0;
        }
        if (normQuery.contains("dua hau") && !foodNorm.equals("dua hau")) {
            return 0;
        }
        if (normQuery.contains("mam tom") && foodNorm.equals("nuoc mam")) {
            return 0;
        }
        if (normQuery.contains("nuoc cot dua") && foodNorm.equals("nuoc dua")) {
            return 0;
        }
        if (normQuery.contains("rau thom") && foodNorm.equals("dua thom")) {
            return 0;
        }
        if ((normQuery.contains("ca chua") || normQuery.contains("ca rot") || normQuery.contains("ca tim") || normQuery.contains("ca phao"))
                && foodNorm.equals("ca phi le")) {
            return 0;
        }

        // 5. Cộng điểm khớp trạng thái chế biến sống / chín
        if (desiredState != null) {
            if (desiredState.equalsIgnoreCase(food.getCookingState())) {
                baseScore += 18;
            } else {
                baseScore -= 6;
            }
        }

        return baseScore;
    }

    public static String inferCookingState(String normalizedName) {
        if (normalizedName == null || normalizedName.isBlank()) return "song";
        String n = " " + normalizedName + " ";
        String[] cookedHints = {
                " chin ", " luoc ", " chien ", " ran ", " xao ", " nuong ", " kho ", " hap ", " ham ",
                " ram ", " con du ", " thua ", " com ", " bun ", " pho ", " banh mi ", " cha ca ",
                " cha lua ", " pate ", " sua ", " pho mai ", " nuoc mam ", " nuoc tuong ", " hat nem ",
                " dau hao ", " tuong ot ", " giam ", " bo dau phong ", " nuoc cot dua "
        };
        for (String h : cookedHints) {
            if (n.contains(h)) return "chin";
        }
        return "song";
    }

    public static String normalizeState(String state) {
        if (state == null || state.isBlank()) return null;
        String s = normalize(state);
        if (s.equals("chin") || s.equals("cooked") || s.contains("che bien") || s.contains("nau chin")) {
            return "chin";
        }
        if (s.equals("song") || s.equals("raw") || s.contains("tuoi")) {
            return "song";
        }
        return null;
    }

    public static boolean containsWholePhrase(String haystack, String needle) {
        if (haystack == null || needle == null || needle.isEmpty()) return false;
        String paddedHay = " " + haystack.trim() + " ";
        String paddedNeedle = " " + needle.trim() + " ";
        return paddedHay.contains(paddedNeedle);
    }

    public static String normalize(String input) {
        if (input == null) return "";
        String lower = input.toLowerCase(Locale.ROOT).replace('đ', 'd');
        String decomposed = Normalizer.normalize(lower, Normalizer.Form.NFD)
                .replaceAll("\\p{InCombiningDiacriticalMarks}+", "");
        return decomposed.replaceAll("[^a-z0-9]+", " ").trim().replaceAll("\\s+", " ");
    }

    private record ScoredFood(ThucPhamDinhDuong food, int score) { }
}
