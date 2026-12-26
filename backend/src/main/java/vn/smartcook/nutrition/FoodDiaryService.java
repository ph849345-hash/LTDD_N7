package vn.smartcook.nutrition;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import static vn.smartcook.nutrition.NutritionWorkflowDtos.round1;
import vn.smartcook.nutrition.NutritionWorkflowDtos.*;

@Service
public class FoodDiaryService {
    private static final Set<String> VALID_MEALS = Set.of("sang", "trua", "toi", "phu");

    private final NhatKyAnUongRepository diaryRepo;
    private final MucTieuDinhDuongRepository goalRepo;
    private final HoSoSucKhoeRepository healthProfileRepo;

    public FoodDiaryService(
            NhatKyAnUongRepository diaryRepo,
            MucTieuDinhDuongRepository goalRepo,
            HoSoSucKhoeRepository healthProfileRepo
    ) {
        this.diaryRepo = diaryRepo;
        this.goalRepo = goalRepo;
        this.healthProfileRepo = healthProfileRepo;
    }

    public DailyNutritionGoalDto resolveDailyGoal(UUID accountId) {
        Optional<HoSoSucKhoe> profileOpt = healthProfileRepo.findById(accountId);
        Optional<MucTieuDinhDuong> savedOpt = goalRepo.findById(accountId);

        if (savedOpt.isPresent() && !savedOpt.get().isAutoCalculated()) {
            MucTieuDinhDuong g = savedOpt.get();
            boolean adultSafe = profileOpt.map(p -> p.getAge() >= 18 && !p.isPregnantOrMedicalCondition()).orElse(true);
            return new DailyNutritionGoalDto(
                    g.getDailyCalories(),
                    g.getProteinG().doubleValue(),
                    g.getCarbG().doubleValue(),
                    g.getFatG().doubleValue(),
                    g.getFiberG().doubleValue(),
                    g.getMaxSugarG().doubleValue(),
                    g.getMaxSodiumMg(),
                    false,
                    adultSafe,
                    "Mục tiêu dinh dưỡng tùy chỉnh theo thiết lập cá nhân."
            );
        }

        if (profileOpt.isEmpty()) {
            return new DailyNutritionGoalDto(
                    2000, 75.0, 250.0, 65.0, 25.0, 50.0, 2000,
                    true, true,
                    "Mức tham khảo mặc định 2.000 kcal/ngày. Hãy cập nhật Hồ sơ sức khỏe để ước tính sát nhu cầu cá nhân hơn."
            );
        }

        HoSoSucKhoe p = profileOpt.get();
        boolean isChild = p.getAge() < 18;
        boolean special = p.isPregnantOrMedicalCondition();

        if (isChild || special) {
            int refCal = isChild ? 1800 : 2100;
            String note = isChild
                    ? "Không áp dụng công thức giảm cân hay ngưỡng người trưởng thành cho trẻ dưới 18 tuổi. Chỉ số chỉ mang tính tham khảo."
                    : "Với phụ nữ mang thai hoặc người có bệnh lý đặc biệt, không tự động áp dụng mức thâm hụt giảm cân. Hãy tham khảo bác sĩ hoặc chuyên gia dinh dưỡng.";
            return new DailyNutritionGoalDto(
                    refCal,
                    round1(refCal * 0.16 / 4.0),
                    round1(refCal * 0.54 / 4.0),
                    round1(refCal * 0.30 / 9.0),
                    25.0,
                    45.0,
                    2000,
                    true,
                    false,
                    note
            );
        }

        // Công thức Mifflin-St Jeor cho người trưởng thành khỏe mạnh (>= 18 tuổi)
        double weight = p.getWeightKg().doubleValue();
        double height = p.getHeightCm().doubleValue();
        int age = p.getAge();
        double genderOffset = switch (p.getGender() != null ? p.getGender() : "khac") {
            case "nam" -> 5.0;
            case "nu" -> -161.0;
            default -> -78.0;
        };
        double bmr = 10.0 * weight + 6.25 * height - 5.0 * age + genderOffset;
        double activityFactor = switch (p.getActivityLevel() != null ? p.getActivityLevel() : "it_van_dong") {
            case "van_dong_nhe" -> 1.375;
            case "van_dong_vua" -> 1.55;
            case "van_dong_nhieu" -> 1.725;
            default -> 1.2;
        };
        double tdee = bmr * activityFactor;

        // Điều chỉnh an toàn, KHÔNG áp dụng thâm hụt cực đoan
        String goalKey = p.getWeightGoal() != null ? p.getWeightGoal() : "duy_tri";
        double targetCal = switch (goalKey) {
            case "giam_can" -> Math.max("nu".equals(p.getGender()) ? 1300.0 : 1500.0, tdee - 300.0);
            case "tang_can" -> tdee + 300.0;
            default -> tdee;
        };
        int kcal = (int) Math.round(targetCal / 10.0) * 10;

        String diets = p.getDietModes() != null ? p.getDietModes().toLowerCase(Locale.ROOT) : "";
        double proteinRatio = diets.contains("giau_protein") ? 0.25 : 0.18;
        double fatRatio = diets.contains("it_chat_beo") ? 0.22 : 0.27;
        double carbRatio = Math.max(0.35, 1.0 - proteinRatio - fatRatio);

        double maxSugar = diets.contains("it_duong") ? 30.0 : 50.0;
        int maxSodium = diets.contains("han_che_muoi") ? 1500 : 2000;

        String note = "Ước tính tham khảo theo tuổi, chiều cao, cân nặng, mức vận động và mục tiêu cá nhân (không thay thế tư vấn y tế).";
        return new DailyNutritionGoalDto(
                kcal,
                round1(kcal * proteinRatio / 4.0),
                round1(kcal * carbRatio / 4.0),
                round1(kcal * fatRatio / 9.0),
                25.0,
                maxSugar,
                maxSodium,
                true,
                true,
                note
        );
    }

    public Map<String, Object> getDailyDiary(UUID accountId, LocalDate date) {
        LocalDate targetDate = date != null ? date : LocalDate.now();
        List<NhatKyAnUong> rows = diaryRepo.findByAccountIdAndMealDateOrderByCreatedAtAsc(accountId, targetDate);

        MacroValues totals = MacroValues.ZERO;
        List<FoodDiaryEntryDto> entries = new ArrayList<>();
        Map<String, List<FoodDiaryEntryDto>> byMeal = new LinkedHashMap<>();
        byMeal.put("sang", new ArrayList<>());
        byMeal.put("trua", new ArrayList<>());
        byMeal.put("toi", new ArrayList<>());
        byMeal.put("phu", new ArrayList<>());

        for (NhatKyAnUong r : rows) {
            FoodDiaryEntryDto dto = toDto(r);
            entries.add(dto);
            byMeal.computeIfAbsent(dto.mealType(), k -> new ArrayList<>()).add(dto);
            totals = totals.add(dto.nutrition());
        }

        DailyNutritionGoalDto goal = resolveDailyGoal(accountId);
        Map<String, Double> progress = new LinkedHashMap<>();
        progress.put("caloriesPct", pct(totals.calories(), goal.dailyCalories()));
        progress.put("proteinPct", pct(totals.protein(), goal.proteinG()));
        progress.put("carbPct", pct(totals.carb(), goal.carbG()));
        progress.put("fatPct", pct(totals.fat(), goal.fatG()));
        progress.put("fiberPct", pct(totals.fiber(), goal.fiberG()));
        progress.put("sugarPct", pct(totals.sugar(), goal.maxSugarG()));
        progress.put("sodiumPct", pct(totals.sodiumMg(), goal.maxSodiumMg()));

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("date", targetDate.toString());
        res.put("totals", totals);
        res.put("goal", goal);
        res.put("progress", progress);
        res.put("entries", entries);
        res.put("byMeal", byMeal);
        return res;
    }

    public Map<String, Object> getWeeklySummary(UUID accountId, LocalDate endDate) {
        LocalDate end = endDate != null ? endDate : LocalDate.now();
        LocalDate start = end.minusDays(6);
        List<NhatKyAnUong> rows = diaryRepo.findByAccountIdAndMealDateBetweenOrderByMealDateAscCreatedAtAsc(
                accountId, start, end);

        Map<LocalDate, MacroValues> perDay = new LinkedHashMap<>();
        for (int i = 0; i < 7; i++) {
            perDay.put(start.plusDays(i), MacroValues.ZERO);
        }
        for (NhatKyAnUong r : rows) {
            MacroValues m = toMacro(r);
            perDay.computeIfPresent(r.getMealDate(), (k, cur) -> cur.add(m));
        }

        List<Map<String, Object>> days = new ArrayList<>();
        MacroValues weekTotal = MacroValues.ZERO;
        int activeDays = 0;
        for (var e : perDay.entrySet()) {
            MacroValues m = e.getValue();
            if (m.calories() > 0) activeDays++;
            weekTotal = weekTotal.add(m);
            Map<String, Object> d = new LinkedHashMap<>();
            d.put("date", e.getKey().toString());
            d.put("calories", m.calories());
            d.put("protein", m.protein());
            d.put("carb", m.carb());
            d.put("fat", m.fat());
            d.put("fiber", m.fiber());
            d.put("sugar", m.sugar());
            d.put("sodiumMg", m.sodiumMg());
            days.add(d);
        }

        int divisor = Math.max(1, activeDays);
        Map<String, Object> res = new LinkedHashMap<>();
        res.put("startDate", start.toString());
        res.put("endDate", end.toString());
        res.put("activeDays", activeDays);
        res.put("goal", resolveDailyGoal(accountId));
        res.put("weekTotal", weekTotal);
        res.put("dailyAverage", weekTotal.scale(1.0 / divisor));
        res.put("days", days);
        return res;
    }

    public record DiarySaveOutcome(FoodDiaryEntryDto entry, boolean duplicateSkipped) { }

    @Transactional
    public DiarySaveOutcome addEntry(UUID accountId, CreateDiaryEntryRequest req) {
        if (req == null || req.dishName() == null || req.dishName().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên món ăn không được để trống.");
        }
        String sessionId = req.cookingSessionId() != null && !req.cookingSessionId().isBlank()
                ? req.cookingSessionId().trim()
                : null;
        if (sessionId != null) {
            Optional<NhatKyAnUong> existing = diaryRepo.findByAccountIdAndCookingSessionId(accountId, sessionId);
            if (existing.isPresent()) {
                return new DiarySaveOutcome(toDto(existing.get()), true);
            }
        }

        String mealType = normalizeMealType(req.mealType());
        double mult = (req.servingMultiplier() != null && req.servingMultiplier() > 0)
                ? req.servingMultiplier()
                : 1.0;
        MacroValues m = req.nutrition() != null ? req.nutrition() : MacroValues.ZERO;

        NhatKyAnUong entity = new NhatKyAnUong();
        entity.setAccountId(accountId);
        entity.setMealDate(req.mealDate() != null ? req.mealDate() : LocalDate.now());
        entity.setMealType(mealType);
        entity.setDishName(req.dishName().trim());
        entity.setSource(req.source() != null && !req.source().isBlank() ? req.source().trim() : "manual");
        entity.setRecipeId(req.recipeId());
        entity.setCookingSessionId(sessionId);
        entity.setImageUrl(req.imageUrl());
        entity.setServingMultiplier(bd(mult, 2));
        if (req.weightGrams() != null && req.weightGrams() > 0) {
            entity.setWeightGrams(bd(req.weightGrams(), 2));
        }
        entity.setCalories(bd(m.calories(), 2));
        entity.setProtein(bd(m.protein(), 2));
        entity.setCarb(bd(m.carb(), 2));
        entity.setFat(bd(m.fat(), 2));
        entity.setFiber(bd(m.fiber(), 2));
        entity.setSugar(bd(m.sugar(), 2));
        entity.setSodiumMg(bd(m.sodiumMg(), 2));
        entity.setNote(req.note() != null ? req.note().trim() : null);

        if (req.ingredients() != null && !req.ingredients().isEmpty()) {
            List<ChiTietNhatKyAnUong> children = new ArrayList<>();
            for (IngredientNutritionBreakdown ing : req.ingredients()) {
                if (ing == null || ing.ingredientName() == null || ing.ingredientName().isBlank()) continue;
                MacroValues im = ing.total() != null ? ing.total() : MacroValues.ZERO;
                ChiTietNhatKyAnUong child = new ChiTietNhatKyAnUong();
                child.setDiary(entity);
                child.setFoodId(ing.foodId());
                child.setIngredientName(ing.ingredientName());
                child.setWeightGrams(bd(Math.max(0, ing.weightGrams()), 2));
                child.setCalories(bd(im.calories(), 2));
                child.setProtein(bd(im.protein(), 2));
                child.setCarb(bd(im.carb(), 2));
                child.setFat(bd(im.fat(), 2));
                child.setFiber(bd(im.fiber(), 2));
                child.setSugar(bd(im.sugar(), 2));
                child.setSodiumMg(bd(im.sodiumMg(), 2));
                children.add(child);
            }
            entity.setDetails(children);
        }

        NhatKyAnUong saved = diaryRepo.save(entity);
        return new DiarySaveOutcome(toDto(saved), false);
    }

    @Transactional
    public FoodDiaryEntryDto updateEntry(UUID accountId, UUID entryId, UpdateDiaryEntryRequest req) {
        NhatKyAnUong entity = diaryRepo.findByIdAndAccountId(entryId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy mục nhật ký ăn uống."));

        if (req.mealType() != null && !req.mealType().isBlank()) {
            entity.setMealType(normalizeMealType(req.mealType()));
        }
        if (req.servingMultiplier() != null && req.servingMultiplier() > 0) {
            double oldMult = entity.getServingMultiplier().doubleValue() > 0
                    ? entity.getServingMultiplier().doubleValue()
                    : 1.0;
            double ratio = req.servingMultiplier() / oldMult;
            entity.setServingMultiplier(bd(req.servingMultiplier(), 2));
            entity.setCalories(bd(entity.getCalories().doubleValue() * ratio, 2));
            entity.setProtein(bd(entity.getProtein().doubleValue() * ratio, 2));
            entity.setCarb(bd(entity.getCarb().doubleValue() * ratio, 2));
            entity.setFat(bd(entity.getFat().doubleValue() * ratio, 2));
            entity.setFiber(bd(entity.getFiber().doubleValue() * ratio, 2));
            entity.setSugar(bd(entity.getSugar().doubleValue() * ratio, 2));
            entity.setSodiumMg(bd(entity.getSodiumMg().doubleValue() * ratio, 2));
            if (entity.getWeightGrams() != null) {
                entity.setWeightGrams(bd(entity.getWeightGrams().doubleValue() * ratio, 2));
            }
        }
        if (req.weightGrams() != null && req.weightGrams() > 0) {
            entity.setWeightGrams(bd(req.weightGrams(), 2));
        }
        if (req.note() != null) {
            entity.setNote(req.note().trim());
        }
        return toDto(diaryRepo.save(entity));
    }

    @Transactional
    public DailyNutritionGoalDto saveDailyGoal(UUID accountId, DailyGoalUpdateRequest req) {
        if (req == null) {
            return resolveDailyGoal(accountId);
        }
        Optional<HoSoSucKhoe> profileOpt = healthProfileRepo.findById(accountId);
        boolean isChildOrSpecial = profileOpt
                .map(p -> p.getAge() < 18 || p.isPregnantOrMedicalCondition())
                .orElse(false);

        boolean auto = Boolean.TRUE.equals(req.autoCalculated());
        if (auto) {
            goalRepo.findById(accountId).ifPresent(g -> {
                g.setAutoCalculated(true);
                goalRepo.save(g);
            });
            return resolveDailyGoal(accountId);
        }

        if (isChildOrSpecial && req.dailyCalories() != null && req.dailyCalories() < 1400) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Không thiết lập mức calo quá thấp cho trẻ em, phụ nữ mang thai hoặc người có bệnh lý đặc biệt."
            );
        }

        int cal = req.dailyCalories() != null ? req.dailyCalories() : 2000;
        if (cal < 1100 || cal > 5000) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Mục tiêu calo/ngày cần nằm trong khoảng an toàn 1.100 – 5.000 kcal."
            );
        }

        MucTieuDinhDuong goal = goalRepo.findById(accountId).orElseGet(() -> {
            MucTieuDinhDuong g = new MucTieuDinhDuong();
            g.setAccountId(accountId);
            return g;
        });
        goal.setAutoCalculated(false);
        goal.setDailyCalories(cal);
        if (req.proteinG() != null && req.proteinG() >= 10) goal.setProteinG(bd(req.proteinG(), 1));
        if (req.carbG() != null && req.carbG() >= 20) goal.setCarbG(bd(req.carbG(), 1));
        if (req.fatG() != null && req.fatG() >= 10) goal.setFatG(bd(req.fatG(), 1));
        if (req.fiberG() != null && req.fiberG() >= 5) goal.setFiberG(bd(req.fiberG(), 1));
        if (req.maxSugarG() != null && req.maxSugarG() >= 5) goal.setMaxSugarG(bd(req.maxSugarG(), 1));
        if (req.maxSodiumMg() != null && req.maxSodiumMg() >= 500) {
            goal.setMaxSodiumMg(Math.min(5000, req.maxSodiumMg()));
        }
        goalRepo.save(goal);
        return resolveDailyGoal(accountId);
    }

    @Transactional
    public void deleteEntry(UUID accountId, UUID entryId) {
        NhatKyAnUong entity = diaryRepo.findByIdAndAccountId(entryId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy mục nhật ký ăn uống."));
        diaryRepo.delete(entity);
    }

    public static String normalizeMealType(String raw) {
        if (raw == null || raw.isBlank()) return "trua";
        String n = NutritionFoodService.normalize(raw);
        if (VALID_MEALS.contains(n)) return n;
        if (n.contains("sang")) return "sang";
        if (n.contains("toi")) return "toi";
        if (n.contains("phu") || n.contains("vat") || n.contains("nhe")) return "phu";
        return "trua";
    }

    public static String mealLabel(String key) {
        return switch (key != null ? key : "trua") {
            case "sang" -> "Bữa sáng";
            case "trua" -> "Bữa trưa";
            case "toi" -> "Bữa tối";
            default -> "Bữa phụ";
        };
    }

    private FoodDiaryEntryDto toDto(NhatKyAnUong r) {
        return new FoodDiaryEntryDto(
                r.getId(),
                r.getMealDate(),
                r.getMealType(),
                mealLabel(r.getMealType()),
                r.getDishName(),
                r.getSource(),
                r.getRecipeId(),
                r.getCookingSessionId(),
                r.getImageUrl(),
                r.getServingMultiplier().doubleValue(),
                r.getWeightGrams() != null ? r.getWeightGrams().doubleValue() : null,
                toMacro(r),
                r.getNote()
        );
    }

    private MacroValues toMacro(NhatKyAnUong r) {
        return new MacroValues(
                r.getCalories().doubleValue(),
                r.getProtein().doubleValue(),
                r.getCarb().doubleValue(),
                r.getFat().doubleValue(),
                r.getFiber().doubleValue(),
                r.getSugar().doubleValue(),
                r.getSodiumMg().doubleValue()
        );
    }

    private BigDecimal bd(double v, int scale) {
        return BigDecimal.valueOf(Math.max(0.0, v)).setScale(scale, RoundingMode.HALF_UP);
    }

    private double pct(double val, double target) {
        if (target <= 0) return 0.0;
        return Math.round((val / target) * 1000.0) / 10.0;
    }
}
