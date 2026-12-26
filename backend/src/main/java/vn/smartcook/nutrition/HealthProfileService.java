package vn.smartcook.nutrition;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.Period;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.nutrition.NutritionHealthDtos.*;
import vn.smartcook.nutrition.NutritionWorkflowDtos.RecipeNutritionSummary;
import vn.smartcook.personalization.DietaryTagClassifier;
import vn.smartcook.personalization.SoThichAnUong;
import vn.smartcook.personalization.SoThichAnUongRepository;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.NguyenLieuCongThuc;

@Service
public class HealthProfileService {
    public static final String MEDICAL_DISCLAIMER =
            "Chỉ số BMI và thông tin sức khỏe chỉ mang tính tham khảo dinh dưỡng, không thay thế chẩn đoán hay tư vấn y tế.";

    private static final Set<String> VALID_GENDERS = Set.of("nam", "nu", "khac");
    private static final Set<String> VALID_ACTIVITIES = Set.of(
            "it_van_dong", "van_dong_nhe", "van_dong_vua", "van_dong_nhieu"
    );
    private static final Set<String> VALID_GOALS = Set.of(
            "giam_can", "tang_can", "duy_tri", "lanh_manh"
    );
    private static final Set<String> VALID_DIETS = Set.of(
            "can_bang", "an_chay", "it_duong", "it_chat_beo", "giau_protein", "han_che_muoi"
    );
    private static final Set<String> VALID_ACTIVITY_TYPES = Set.of(
            "di_bo", "chay_bo", "dap_xe", "tap_gym", "yoga", "khac"
    );
    private static final Set<String> VALID_INTENSITIES = Set.of("nhe", "trung_binh", "cao");
    public static final String ACTIVITY_ESTIMATE_DISCLAIMER =
            "Lượng calo tiêu hao chỉ là ước tính tham khảo theo cân nặng và cường độ tự nhập, chưa kết nối đo bước chân tự động.";

    private final HoSoSucKhoeRepository healthProfileRepo;
    private final LichSuCanNangRepository weightHistoryRepo;
    private final SoThichAnUongRepository foodPrefRepo;
    private final TaiKhoanRepository accountRepo;

    private NhatKyHoatDongRepository activityRepo;
    private CongThucRepository recipeRepo;
    private MucTieuDinhDuongRepository goalRepo;
    private RecipeNutritionService recipeNutritionService;

    @Autowired(required = false)
    public void setActivityRepo(NhatKyHoatDongRepository activityRepo) {
        this.activityRepo = activityRepo;
    }

    @Autowired(required = false)
    public void setRecipeRepo(CongThucRepository recipeRepo) {
        this.recipeRepo = recipeRepo;
    }

    @Autowired(required = false)
    public void setGoalRepo(MucTieuDinhDuongRepository goalRepo) {
        this.goalRepo = goalRepo;
    }

    @Autowired(required = false)
    public void setRecipeNutritionService(RecipeNutritionService recipeNutritionService) {
        this.recipeNutritionService = recipeNutritionService;
    }

    public HealthProfileService(
            HoSoSucKhoeRepository healthProfileRepo,
            LichSuCanNangRepository weightHistoryRepo,
            SoThichAnUongRepository foodPrefRepo,
            TaiKhoanRepository accountRepo
    ) {
        this.healthProfileRepo = healthProfileRepo;
        this.weightHistoryRepo = weightHistoryRepo;
        this.foodPrefRepo = foodPrefRepo;
        this.accountRepo = accountRepo;
    }

    public BmiEvaluationDto evaluateBmi(double weightKg, double heightCm, int age) {
        return evaluateBmi(weightKg, heightCm, age, false);
    }

    /**
     * Tính chỉ số BMI = Cân nặng (kg) / (Chiều cao (m)^2).
     * Áp dụng phân loại WHO cho người trưởng thành khỏe mạnh (>= 18 tuổi), không áp dụng cho trẻ em (< 18 tuổi)
     * và ghi rõ lưu ý khi đang mang thai / có bệnh lý đặc biệt.
     */
    public BmiEvaluationDto evaluateBmi(
            double weightKg,
            double heightCm,
            int age,
            boolean pregnantOrMedicalCondition
    ) {
        validateAge(age);
        validateHeight(heightCm);
        validateWeight(weightKg);

        double heightM = heightCm / 100.0;
        double rawBmi = weightKg / (heightM * heightM);
        double bmi = round1(rawBmi);

        if (age < 18) {
            return new BmiEvaluationDto(
                    bmi,
                    false,
                    false,
                    "child_not_applicable",
                    "Không áp dụng phân loại BMI người trưởng thành",
                    "Lưu ý nhi khoa (dưới 18 tuổi)",
                    null,
                    null,
                    "Trẻ em và thanh thiếu niên dưới 18 tuổi cần đánh giá BMI theo biểu đồ bách phân vị (BMI-for-age) của WHO theo tuổi và giới tính, không dùng ngưỡng người trưởng thành.",
                    MEDICAL_DISCLAIMER
            );
        }

        if (pregnantOrMedicalCondition) {
            return new BmiEvaluationDto(
                    bmi,
                    true,
                    false,
                    "special_condition",
                    "Theo dõi riêng (Thai kỳ / Bệnh lý)",
                    "Lưu ý cho phụ nữ mang thai & bệnh lý đặc biệt",
                    null,
                    null,
                    "Chỉ số BMI được tính theo cân nặng và chiều cao hiện tại (" + bmi + "), tuy nhiên phân loại chuẩn và mức cân nặng lý tưởng thông thường không áp dụng tự động trong thai kỳ hoặc khi có bệnh lý đặc biệt. Hãy tham khảo bác sĩ điều trị.",
                    MEDICAL_DISCLAIMER
            );
        }

        String code;
        String label;
        String guidance;
        if (bmi < 18.5) {
            code = "underweight";
            label = "Thiếu cân";
            guidance = "BMI đang dưới ngưỡng 18.5. Bạn có thể cân nhắc chế độ ăn đủ năng lượng, giàu đạm lành mạnh và kết hợp vận động tăng cơ.";
        } else if (bmi < 25.0) {
            code = "normal";
            label = "Bình thường";
            guidance = "BMI đang nằm trong ngưỡng cân đối (18.5 – 24.9). Hãy duy trì chế độ ăn đa dạng, cân bằng và vận động đều đặn.";
        } else if (bmi < 30.0) {
            code = "overweight";
            label = "Thừa cân";
            guidance = "BMI đang trong khoảng 25.0 – 29.9. Nên ưu tiên bữa ăn giàu rau xanh, đạm nạc, hạn chế đường/dầu mỡ và tăng vận động hợp lý.";
        } else {
            code = "obese";
            label = "Béo phì";
            guidance = "BMI từ 30.0 trở lên. Bạn nên xây dựng lộ trình ăn uống lành mạnh bền vững và tham khảo ý kiến bác sĩ hoặc chuyên gia dinh dưỡng.";
        }

        double minHealthy = round1(18.5 * heightM * heightM);
        double maxHealthy = round1(24.9 * heightM * heightM);

        return new BmiEvaluationDto(
                bmi,
                true,
                true,
                code,
                label,
                "Chuẩn WHO cho người trưởng thành (≥ 18 tuổi)",
                minHealthy,
                maxHealthy,
                guidance,
                MEDICAL_DISCLAIMER
        );
    }

    @Transactional(readOnly = true)
    public HealthOverviewResponse getHealthOverview(UUID accountId) {
        Optional<HoSoSucKhoe> opt = healthProfileRepo.findById(accountId);
        List<LichSuCanNang> rawHistory = weightHistoryRepo.findByAccountIdOrderByRecordedDateAscCreatedAtAsc(accountId);
        List<WeightHistoryEntryDto> historyDtos = toWeightHistoryDtos(rawHistory);
        WeightSummaryDto summary = buildWeightSummary(historyDtos);
        SuggestedDefaultsDto defaults = buildSuggestedDefaults(accountId);

        if (opt.isEmpty()) {
            return new HealthOverviewResponse(
                    false,
                    null,
                    null,
                    historyDtos,
                    summary,
                    defaults,
                    null
            );
        }

        HoSoSucKhoe entity = opt.get();
        BmiEvaluationDto bmi = evaluateBmi(
                entity.getWeightKg().doubleValue(),
                entity.getHeightCm().doubleValue(),
                entity.getAge(),
                entity.isPregnantOrMedicalCondition()
        );
        return new HealthOverviewResponse(
                true,
                toProfileDto(entity),
                bmi,
                historyDtos,
                summary,
                defaults,
                null
        );
    }

    @Transactional
    public HealthOverviewResponse saveHealthProfile(UUID accountId, HealthProfileRequest req) {
        if (req == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Dữ liệu hồ sơ sức khỏe không được để trống.");
        }
        int age = req.age() == null ? -1 : req.age();
        double heightCm = req.heightCm() == null ? -1 : req.heightCm();
        double weightKg = req.weightKg() == null ? -1 : req.weightKg();

        validateAge(age);
        validateHeight(heightCm);
        validateWeight(weightKg);

        Double targetWeight = req.targetWeightKg();
        if (targetWeight != null) {
            if (!Double.isFinite(targetWeight) || targetWeight <= 0) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Cân nặng mục tiêu phải lớn hơn 0 kg.");
            }
            if (targetWeight < 2.0 || targetWeight > 400.0) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Cân nặng mục tiêu phải nằm trong khoảng 2 – 400 kg.");
            }
        }

        String gender = normalizeGender(req.gender());
        String activity = normalizeActivity(req.activityLevel());
        String goal = normalizeGoal(req.weightGoal());
        boolean specialCondition = Boolean.TRUE.equals(req.pregnantOrMedicalCondition());

        if ((age < 18 || specialCondition) && "giam_can".equals(goal)) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Không tự động áp dụng mục tiêu giảm cân cho trẻ dưới 18 tuổi, phụ nữ mang thai hoặc người có bệnh lý đặc biệt. Vui lòng chọn 'Ăn uống lành mạnh' hoặc 'Duy trì cân nặng'."
            );
        }

        List<String> dietModes = normalizeDiets(req.dietModes());
        List<String> allergies = sanitizeTags(req.allergies());
        List<String> dislikes = sanitizeTags(req.dislikes());
        String healthNote = sanitizeOptionalText(req.healthNote(), 500);

        BmiEvaluationDto bmiEval = evaluateBmi(weightKg, heightCm, age, specialCondition);

        HoSoSucKhoe entity = healthProfileRepo.findById(accountId).orElseGet(() -> {
            HoSoSucKhoe h = new HoSoSucKhoe();
            h.setAccountId(accountId);
            return h;
        });

        boolean isNew = entity.getHeightCm() == null || entity.getWeightKg() == null;
        BigDecimal nextHeight = scale2(heightCm);
        BigDecimal nextWeight = scale2(weightKg);
        BigDecimal nextTargetWeight = targetWeight == null ? null : scale2(targetWeight);
        boolean weightOrHeightChanged = isNew
                || entity.getWeightKg().compareTo(nextWeight) != 0
                || entity.getHeightCm().compareTo(nextHeight) != 0;
        boolean goalChanged = isNew
                || !Objects.equals(entity.getWeightGoal(), goal)
                || (nextTargetWeight == null ? entity.getTargetWeightKg() != null
                    : entity.getTargetWeightKg() == null || nextTargetWeight.compareTo(entity.getTargetWeightKg()) != 0);

        if (entity.getStartWeightKg() == null || goalChanged) {
            entity.setStartWeightKg(nextWeight);
            entity.setGoalStartDate(LocalDate.now());
        }

        entity.setAge(age);
        entity.setGender(gender);
        entity.setHeightCm(nextHeight);
        entity.setWeightKg(nextWeight);
        entity.setActivityLevel(activity);
        entity.setWeightGoal(goal);
        entity.setTargetWeightKg(nextTargetWeight);
        entity.setDietModes(DietaryTagClassifier.joinCsv(dietModes));
        entity.setAllergies(DietaryTagClassifier.joinCsv(allergies));
        entity.setDislikes(DietaryTagClassifier.joinCsv(dislikes));
        entity.setPregnantOrMedicalCondition(specialCondition);
        entity.setHealthNote(healthNote);
        entity.setBmi(scale2(bmiEval.bmi()));
        entity.setBmiCategory(bmiEval.categoryCode());

        entity = healthProfileRepo.save(entity);

        // Đồng bộ dị ứng, không thích & các chế độ ăn tương ứng sang bảng so_thich_an_uong hiện có
        syncToFoodPreferences(accountId, dietModes, allergies, dislikes);

        // Tự động ghi nhận mốc cân nặng hôm nay khi lần đầu thiết lập hoặc khi cân nặng/chiều cao thay đổi
        if (weightOrHeightChanged) {
            LocalDate today = LocalDate.now();
            Optional<LichSuCanNang> todayEntry =
                    weightHistoryRepo.findTopByAccountIdAndRecordedDateOrderByCreatedAtDesc(accountId, today);
            if (todayEntry.isPresent()) {
                LichSuCanNang existing = todayEntry.get();
                existing.setWeightKg(nextWeight);
                existing.setHeightCm(nextHeight);
                existing.setBmi(scale2(bmiEval.bmi()));
                if (existing.getNote() == null || existing.getNote().isBlank()) {
                    existing.setNote("Cập nhật từ hồ sơ sức khỏe");
                }
                weightHistoryRepo.save(existing);
            } else {
                LichSuCanNang entry = new LichSuCanNang();
                entry.setAccountId(accountId);
                entry.setRecordedDate(today);
                entry.setWeightKg(nextWeight);
                entry.setHeightCm(nextHeight);
                entry.setBmi(scale2(bmiEval.bmi()));
                entry.setNote(isNew ? "Khởi tạo hồ sơ sức khỏe" : "Cập nhật từ hồ sơ sức khỏe");
                weightHistoryRepo.save(entry);
            }
        }

        List<WeightHistoryEntryDto> historyDtos =
                toWeightHistoryDtos(weightHistoryRepo.findByAccountIdOrderByRecordedDateAscCreatedAtAsc(accountId));
        return new HealthOverviewResponse(
                true,
                toProfileDto(entity),
                bmiEval,
                historyDtos,
                buildWeightSummary(historyDtos),
                buildSuggestedDefaults(accountId),
                "Đã lưu hồ sơ sức khỏe và cập nhật chỉ số BMI."
        );
    }

    @Transactional(readOnly = true)
    public List<WeightHistoryEntryDto> listWeightHistory(UUID accountId) {
        return listWeightHistory(accountId, "all");
    }

    @Transactional(readOnly = true)
    public List<WeightHistoryEntryDto> listWeightHistory(UUID accountId, String period) {
        List<LichSuCanNang> raw = weightHistoryRepo.findByAccountIdOrderByRecordedDateAscCreatedAtAsc(accountId);
        LocalDate cutoff = periodStartDate(period);
        if (cutoff != null) {
            raw = raw.stream()
                    .filter(e -> e.getRecordedDate() != null && !e.getRecordedDate().isBefore(cutoff))
                    .toList();
        }
        return toWeightHistoryDtos(raw);
    }

    @Transactional(readOnly = true)
    public WeightSummaryDto summarizeEntries(List<WeightHistoryEntryDto> entries) {
        return buildWeightSummary(entries);
    }

    @Transactional
    public HealthOverviewResponse addWeightEntry(UUID accountId, WeightEntryRequest req) {
        if (req == null || req.weightKg() == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập cân nặng (kg).");
        }
        double weightKg = req.weightKg();
        validateWeight(weightKg);

        LocalDate date = req.recordedDate() != null ? req.recordedDate() : LocalDate.now();
        if (date.isAfter(LocalDate.now().plusDays(1))) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ngày ghi nhận cân nặng không được ở tương lai.");
        }

        Optional<HoSoSucKhoe> profileOpt = healthProfileRepo.findById(accountId);
        Double effectiveHeight = req.heightCm();
        if (effectiveHeight != null) {
            validateHeight(effectiveHeight);
        } else if (profileOpt.isPresent()) {
            effectiveHeight = profileOpt.get().getHeightCm().doubleValue();
        }

        Double computedBmi = null;
        if (effectiveHeight != null) {
            double hM = effectiveHeight / 100.0;
            computedBmi = round1(weightKg / (hM * hM));
        }

        LichSuCanNang entry = new LichSuCanNang();
        entry.setAccountId(accountId);
        entry.setRecordedDate(date);
        entry.setWeightKg(scale2(weightKg));
        entry.setHeightCm(effectiveHeight == null ? null : scale2(effectiveHeight));
        entry.setBmi(computedBmi == null ? null : scale2(computedBmi));
        entry.setNote(sanitizeOptionalText(req.note(), 300));
        weightHistoryRepo.save(entry);

        List<LichSuCanNang> allEntries = weightHistoryRepo.findByAccountIdOrderByRecordedDateAscCreatedAtAsc(accountId);
        if (profileOpt.isPresent() && !allEntries.isEmpty()) {
            LichSuCanNang latest = allEntries.get(allEntries.size() - 1);
            HoSoSucKhoe p = profileOpt.get();
            p.setWeightKg(latest.getWeightKg());
            if (latest.getHeightCm() != null) {
                p.setHeightCm(latest.getHeightCm());
            }
            BmiEvaluationDto latestBmi = evaluateBmi(
                    p.getWeightKg().doubleValue(),
                    p.getHeightCm().doubleValue(),
                    p.getAge(),
                    p.isPregnantOrMedicalCondition()
            );
            p.setBmi(scale2(latestBmi.bmi()));
            p.setBmiCategory(latestBmi.categoryCode());
            healthProfileRepo.save(p);
        }

        HealthOverviewResponse overview = getHealthOverview(accountId);
        return new HealthOverviewResponse(
                overview.configured(),
                overview.profile(),
                overview.bmi(),
                overview.weightHistory(),
                overview.weightSummary(),
                overview.suggestedDefaults(),
                "Đã ghi nhận mốc cân nặng mới."
        );
    }

    @Transactional
    public HealthOverviewResponse deleteWeightEntry(UUID accountId, UUID entryId) {
        LichSuCanNang entry = weightHistoryRepo.findByIdAndAccountId(entryId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bản ghi cân nặng."));
        weightHistoryRepo.delete(entry);

        List<LichSuCanNang> remaining = weightHistoryRepo.findByAccountIdOrderByRecordedDateAscCreatedAtAsc(accountId);
        Optional<HoSoSucKhoe> profileOpt = healthProfileRepo.findById(accountId);
        if (profileOpt.isPresent() && !remaining.isEmpty()) {
            LichSuCanNang latest = remaining.get(remaining.size() - 1);
            HoSoSucKhoe p = profileOpt.get();
            p.setWeightKg(latest.getWeightKg());
            BmiEvaluationDto latestBmi = evaluateBmi(
                    p.getWeightKg().doubleValue(),
                    p.getHeightCm().doubleValue(),
                    p.getAge(),
                    p.isPregnantOrMedicalCondition()
            );
            p.setBmi(scale2(latestBmi.bmi()));
            p.setBmiCategory(latestBmi.categoryCode());
            healthProfileRepo.save(p);
        }

        HealthOverviewResponse overview = getHealthOverview(accountId);
        return new HealthOverviewResponse(
                overview.configured(),
                overview.profile(),
                overview.bmi(),
                overview.weightHistory(),
                overview.weightSummary(),
                overview.suggestedDefaults(),
                "Đã xóa mốc cân nặng."
        );
    }

    private void syncToFoodPreferences(
            UUID accountId,
            List<String> healthDiets,
            List<String> allergies,
            List<String> dislikes
    ) {
        SoThichAnUong pref = foodPrefRepo.findById(accountId).orElseGet(() -> {
            SoThichAnUong p = new SoThichAnUong();
            p.setAccountId(accountId);
            return p;
        });

        List<String> mappedDiets = new ArrayList<>();
        for (String d : healthDiets) {
            switch (d) {
                case "an_chay" -> mappedDiets.add(DietaryTagClassifier.DIET_VEGETARIAN);
                case "it_chat_beo" -> mappedDiets.add(DietaryTagClassifier.DIET_LOW_OIL);
                case "it_duong" -> mappedDiets.add(DietaryTagClassifier.DIET_LOW_SUGAR);
                case "giau_protein" -> mappedDiets.add(DietaryTagClassifier.DIET_HIGH_PROTEIN);
                case "han_che_muoi" -> mappedDiets.add("han_che_muoi");
                default -> { }
            }
        }
        pref.setDiets(DietaryTagClassifier.joinCsv(mappedDiets));
        pref.setAllergies(DietaryTagClassifier.joinCsv(allergies));
        pref.setDislikes(DietaryTagClassifier.joinCsv(dislikes));
        foodPrefRepo.save(pref);
    }

    @Transactional(readOnly = true)
    public List<ActivityLogDto> listActivities(UUID accountId, String period) {
        if (activityRepo == null) return List.of();
        LocalDate cutoff = periodStartDate(period);
        List<NhatKyHoatDong> rows = cutoff == null
                ? activityRepo.findByAccountIdOrderByActivityDateDescCreatedAtDesc(accountId)
                : activityRepo.findByAccountIdAndActivityDateGreaterThanEqualOrderByActivityDateDescCreatedAtDesc(accountId, cutoff);
        return rows.stream().map(HealthProfileService::toActivityDto).toList();
    }

    public ActivitySummaryDto summarizeActivities(List<ActivityLogDto> list) {
        int mins = list.stream().mapToInt(ActivityLogDto::durationMinutes).sum();
        double cal = list.stream().mapToDouble(ActivityLogDto::estimatedCaloriesKcal).sum();
        return new ActivitySummaryDto(
                list.size(),
                mins,
                round1(cal),
                ACTIVITY_ESTIMATE_DISCLAIMER
        );
    }

    @Transactional
    public ActivityLogDto addActivity(UUID accountId, ActivityLogRequest req) {
        if (activityRepo == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Nhật ký hoạt động chưa sẵn sàng.");
        }
        if (req == null || req.durationMinutes() == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập thời gian tập luyện (phút).");
        }
        int mins = req.durationMinutes();
        if (mins < 1 || mins > 600) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thời gian hoạt động phải từ 1 đến 600 phút.");
        }
        LocalDate date = req.activityDate() != null ? req.activityDate() : LocalDate.now();
        if (date.isAfter(LocalDate.now().plusDays(1))) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ngày ghi nhận hoạt động không được ở tương lai.");
        }

        String type = normalizeActivityType(req.activityType());
        String intensity = normalizeIntensity(req.intensity());
        double weightKg = healthProfileRepo.findById(accountId)
                .map(h -> h.getWeightKg().doubleValue())
                .orElse(60.0);
        double estKcal = estimateActivityCalories(type, intensity, mins, weightKg);

        NhatKyHoatDong entity = new NhatKyHoatDong();
        entity.setAccountId(accountId);
        entity.setActivityType(type);
        entity.setActivityDate(date);
        entity.setDurationMinutes(mins);
        entity.setIntensity(intensity);
        entity.setEstimatedCaloriesKcal(BigDecimal.valueOf(estKcal).setScale(1, RoundingMode.HALF_UP));
        entity.setNote(sanitizeOptionalText(req.note(), 300));
        NhatKyHoatDong saved = activityRepo.save(entity);
        return toActivityDto(saved);
    }

    @Transactional
    public void deleteActivity(UUID accountId, UUID activityId) {
        if (activityRepo == null) return;
        NhatKyHoatDong row = activityRepo.findByIdAndAccountId(activityId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy nhật ký hoạt động."));
        activityRepo.delete(row);
    }

    @Transactional(readOnly = true)
    public HealthReportResponse getHealthReport(UUID accountId, String period) {
        String normalizedPeriod = normalizePeriod(period);
        String pLabel = periodLabel(normalizedPeriod);
        LocalDate toDate = LocalDate.now();
        LocalDate fromDate = periodStartDate(normalizedPeriod);

        HealthOverviewResponse overview = getHealthOverview(accountId);
        List<WeightHistoryEntryDto> filteredWeights = listWeightHistory(accountId, normalizedPeriod);
        WeightSummaryDto filteredSummary = buildWeightSummary(filteredWeights);
        List<ActivityLogDto> activities = listActivities(accountId, normalizedPeriod);
        ActivitySummaryDto activitySummary = summarizeActivities(activities);

        if (!overview.configured() || overview.profile() == null) {
            return new HealthReportResponse(
                    false, normalizedPeriod, pLabel, fromDate, toDate,
                    null, null, filteredSummary, filteredWeights, null,
                    0, 0, 2000, 75, 250, 65,
                    "Hãy hoàn thiện Hồ sơ sức khỏe để nhận báo cáo cá nhân hóa và thực đơn gợi ý.",
                    activities, activitySummary, List.of(), false, null
            );
        }

        HealthProfileDto p = overview.profile();
        HoSoSucKhoe rawEntity = healthProfileRepo.findById(accountId).orElse(null);
        boolean restricted = p.age() < 18 || p.pregnantOrMedicalCondition();
        String safetyNotice = p.age() < 18
                ? "Hồ sơ dưới 18 tuổi: không tự động áp dụng chế độ giảm cân hay thâm hụt calo người trưởng thành."
                : (p.pregnantOrMedicalCondition()
                    ? "Đã bật chế độ Thai kỳ / Bệnh lý đặc biệt: hệ thống loại bỏ các món kiêng cữ, không gợi ý ăn kiêng giảm cân và giữ mức dinh dưỡng an toàn. Hãy hỏi ý kiến bác sĩ cho phác đồ riêng."
                    : null);

        double genderOffset = switch (p.gender()) {
            case "nam" -> 5.0;
            case "nu" -> -161.0;
            default -> -78.0;
        };
        double bmr = Math.max(800.0, 10.0 * p.weightKg() + 6.25 * p.heightCm() - 5.0 * p.age() + genderOffset);
        double factor = switch (p.activityLevel()) {
            case "van_dong_nhe" -> 1.375;
            case "van_dong_vua" -> 1.55;
            case "van_dong_nhieu" -> 1.725;
            default -> 1.2;
        };
        double tdee = bmr * factor;

        int recCal;
        double recProt;
        double recCarb;
        double recFat;
        String calNote;
        Optional<MucTieuDinhDuong> savedGoal = goalRepo != null ? goalRepo.findById(accountId) : Optional.empty();
        if (savedGoal.isPresent() && !savedGoal.get().isAutoCalculated()) {
            MucTieuDinhDuong g = savedGoal.get();
            recCal = g.getDailyCalories();
            recProt = g.getProteinG().doubleValue();
            recCarb = g.getCarbG().doubleValue();
            recFat = g.getFatG().doubleValue();
            calNote = "Đang dùng mục tiêu dinh dưỡng tùy chỉnh cá nhân.";
        } else if (restricted) {
            recCal = p.age() < 18 ? 1800 : 2100;
            recProt = round1(recCal * 0.16 / 4.0);
            recCarb = round1(recCal * 0.54 / 4.0);
            recFat = round1(recCal * 0.30 / 9.0);
            calNote = safetyNotice;
        } else {
            double targetCal = switch (p.weightGoal()) {
                case "giam_can" -> Math.max("nu".equals(p.gender()) ? 1300.0 : 1500.0, tdee - 300.0);
                case "tang_can" -> tdee + 300.0;
                default -> tdee;
            };
            recCal = (int) Math.round(targetCal / 10.0) * 10;
            double pRatio = p.dietModes().contains("giau_protein") ? 0.25 : 0.18;
            double fRatio = p.dietModes().contains("it_chat_beo") ? 0.22 : 0.27;
            double cRatio = Math.max(0.35, 1.0 - pRatio - fRatio);
            recProt = round1(recCal * pRatio / 4.0);
            recCarb = round1(recCal * cRatio / 4.0);
            recFat = round1(recCal * fRatio / 9.0);
            calNote = "BMR ước tính " + Math.round(bmr) + " kcal • TDEE ước tính " + Math.round(tdee) + " kcal/ngày (chỉ mang tính tham khảo).";
        }

        WeightGoalProgressDto goalProgress = buildGoalProgress(p, rawEntity, overview.weightHistory());
        List<PersonalizedMealItemDto> dailyMenu = buildPersonalizedMenu(p);

        return new HealthReportResponse(
                true,
                normalizedPeriod,
                pLabel,
                fromDate,
                toDate,
                overview.bmi(),
                p,
                filteredSummary,
                filteredWeights,
                goalProgress,
                round1(bmr),
                round1(tdee),
                recCal,
                recProt,
                recCarb,
                recFat,
                calNote,
                activities,
                activitySummary,
                dailyMenu,
                restricted,
                safetyNotice
        );
    }

    private WeightGoalProgressDto buildGoalProgress(
            HealthProfileDto p,
            HoSoSucKhoe rawEntity,
            List<WeightHistoryEntryDto> fullHistory
    ) {
        double current = round1(p.weightKg());
        Double target = p.targetWeightKg();
        Double start = rawEntity != null && rawEntity.getStartWeightKg() != null
                ? round1(rawEntity.getStartWeightKg().doubleValue())
                : (!fullHistory.isEmpty() ? round1(fullHistory.get(0).weightKg()) : current);

        if (target == null) {
            return new WeightGoalProgressDto(
                    p.weightGoal(),
                    p.weightGoalLabel(),
                    start,
                    current,
                    null,
                    null,
                    0.0,
                    false,
                    "Bạn chưa đặt cân nặng mục tiêu. Hãy nhập cân nặng mục tiêu ở phần Thông tin cơ thể để theo dõi tiến trình."
            );
        }

        double remaining = round1(target - current);
        boolean reached = Math.abs(remaining) <= 0.3;
        double progressPct;
        String guidance;
        if (reached) {
            progressPct = 100.0;
            guidance = "Bạn đang rất gần hoặc đã đạt mức cân nặng mục tiêu (" + target + " kg). Hãy duy trì ăn uống cân bằng và sinh hoạt ổn định.";
        } else if ("giam_can".equals(p.weightGoal()) && target < start) {
            double totalNeed = start - target;
            double achieved = Math.max(0.0, start - current);
            progressPct = round1(Math.min(100.0, Math.max(0.0, (achieved / totalNeed) * 100.0)));
            guidance = "Còn " + Math.abs(remaining) + " kg để chạm mốc mục tiêu " + target + " kg. Nên giảm chậm, bền vững (khoảng 0.3–0.5 kg/tuần tùy cơ địa).";
        } else if ("tang_can".equals(p.weightGoal()) && target > start) {
            double totalNeed = target - start;
            double achieved = Math.max(0.0, current - start);
            progressPct = round1(Math.min(100.0, Math.max(0.0, (achieved / totalNeed) * 100.0)));
            guidance = "Còn thiếu " + Math.abs(remaining) + " kg để đạt mốc " + target + " kg. Hãy tăng cường bữa phụ lành mạnh và tập luyện kháng lực.";
        } else {
            double dist = Math.abs(current - target);
            progressPct = round1(Math.max(0.0, Math.min(100.0, 100.0 - dist * 10.0)));
            guidance = "Độ lệch hiện tại so với cân nặng mục tiêu là " + round1(dist) + " kg.";
        }

        return new WeightGoalProgressDto(
                p.weightGoal(),
                p.weightGoalLabel(),
                start,
                current,
                target,
                remaining,
                progressPct,
                reached,
                guidance
        );
    }

    private List<PersonalizedMealItemDto> buildPersonalizedMenu(HealthProfileDto profile) {
        if (recipeRepo == null) return List.of();
        List<CongThuc> all = recipeRepo.findAll();
        if (all.isEmpty()) return List.of();

        List<String> allergies = profile.allergies() != null ? profile.allergies() : List.of();
        List<String> dislikes = profile.dislikes() != null ? profile.dislikes() : List.of();
        List<String> diets = profile.dietModes() != null ? profile.dietModes() : List.of("can_bang");
        boolean restrictedPregnancy = profile.pregnantOrMedicalCondition();
        boolean isChild = profile.age() < 18;

        List<CongThuc> safePool = new ArrayList<>();
        for (CongThuc r : all) {
            if ("private".equalsIgnoreCase(r.getPrivacy())) continue;
            if (!DietaryTagClassifier.findConflictingTerms(r, allergies).isEmpty()) continue;

            List<String> audiences = DietaryTagClassifier.computeSuitableAudiences(r);
            if (restrictedPregnancy && !audiences.contains(DietaryTagClassifier.AUDIENCE_PREGNANT)) continue;
            if (isChild && !audiences.contains(DietaryTagClassifier.AUDIENCE_CHILDREN)) continue;

            List<String> tags = DietaryTagClassifier.computeDietaryTags(r);
            if (diets.contains("an_chay") && !tags.contains(DietaryTagClassifier.DIET_VEGETARIAN)) continue;
            if (diets.contains("han_che_muoi")
                    && DietaryTagClassifier.normalize(r.getName()).matches(".*\\b(mam|kho|muoi|rim man)\\b.*")) {
                continue;
            }
            safePool.add(r);
        }
        if (safePool.isEmpty()) return List.of();

        record MealSlotSpec(String key, String label, List<String> keywords) {}
        List<MealSlotSpec> slots = List.of(
                new MealSlotSpec("sang", "Bữa sáng", List.of("chao", "pho", "bun", "trung", "banh mi", "yen mach", "salad", "mi")),
                new MealSlotSpec("trua", "Bữa trưa", List.of("com", "ga", "ca", "thit", "canh", "xao", "suon", "dau")),
                new MealSlotSpec("toi", "Bữa tối", List.of("canh", "hap", "luoc", "salad", "soup", "sup", "ca", "rau", "dau")),
                new MealSlotSpec("phu", "Bữa phụ", List.of("salad", "goi", "sua chua", "sinh to", "che", "trai cay", "banh"))
        );

        Set<UUID> usedIds = new HashSet<>();
        List<PersonalizedMealItemDto> menu = new ArrayList<>();
        for (MealSlotSpec slot : slots) {
            CongThuc best = null;
            int bestScore = Integer.MIN_VALUE;
            for (CongThuc candidate : safePool) {
                if (usedIds.contains(candidate.getId())) continue;
                int score = scoreRecipeForProfileAndSlot(candidate, profile, dislikes, diets, slot.keywords());
                if (score > bestScore) {
                    bestScore = score;
                    best = candidate;
                }
            }
            if (best == null) continue;
            usedIds.add(best.getId());

            boolean verifiedImg = "VERIFIED".equalsIgnoreCase(best.getVerificationStatus())
                    && hasSafeUrl(best.getThumbnailUrl(), best.getImageUrl());
            String imgUrl = verifiedImg
                    ? (best.getThumbnailUrl() != null && !best.getThumbnailUrl().isBlank()
                        ? best.getThumbnailUrl() : best.getImageUrl())
                    : null;

            Double estCal = null;
            Double estProt = null;
            Double estCarb = null;
            Double estFat = null;
            if (recipeNutritionService != null) {
                try {
                    RecipeNutritionSummary ns = recipeNutritionService.calculateForRecipe(best, 1);
                    if (ns != null && ns.perServing() != null && ns.perServing().calories() > 0) {
                        estCal = ns.perServing().calories();
                        estProt = ns.perServing().protein();
                        estCarb = ns.perServing().carb();
                        estFat = ns.perServing().fat();
                    }
                } catch (Exception ignored) { }
            }

            List<String> ingPreview = best.getIngredients() == null
                    ? List.of()
                    : best.getIngredients().stream()
                        .map(NguyenLieuCongThuc::getName)
                        .filter(Objects::nonNull)
                        .map(String::trim)
                        .filter(s -> !s.isEmpty())
                        .limit(5)
                        .toList();

            String reason = buildMealReason(profile, verifiedImg);
            menu.add(new PersonalizedMealItemDto(
                    best.getId(),
                    slot.key(),
                    slot.label(),
                    best.getName(),
                    best.getCategory(),
                    best.getMinutes(),
                    imgUrl,
                    best.getVerificationStatus(),
                    estCal,
                    estProt,
                    estCarb,
                    estFat,
                    ingPreview,
                    verifiedImg,
                    reason
            ));
        }
        return menu;
    }

    private int scoreRecipeForProfileAndSlot(
            CongThuc r,
            HealthProfileDto p,
            List<String> dislikes,
            List<String> diets,
            List<String> slotKeywords
    ) {
        int score = 0;
        if ("VERIFIED".equalsIgnoreCase(r.getVerificationStatus()) && hasSafeUrl(r.getThumbnailUrl(), r.getImageUrl())) {
            score += 65;
        } else {
            score -= 20;
        }
        if ("VERIFIED_LIBRARY".equalsIgnoreCase(r.getRecipeSource())) {
            score += 20;
        }
        if (!DietaryTagClassifier.findConflictingTerms(r, dislikes).isEmpty()) {
            score -= 100;
        }
        String normName = DietaryTagClassifier.normalize(r.getName());
        String normCat = DietaryTagClassifier.normalize(r.getCategory());
        for (String kw : slotKeywords) {
            if (normName.contains(kw) || normCat.contains(kw)) {
                score += 25;
                break;
            }
        }
        List<String> tags = DietaryTagClassifier.computeDietaryTags(r);
        if (diets.contains("it_chat_beo") && tags.contains(DietaryTagClassifier.DIET_LOW_OIL)) score += 18;
        if (diets.contains("it_duong") && tags.contains(DietaryTagClassifier.DIET_LOW_SUGAR)) score += 18;
        if (diets.contains("giau_protein") && tags.contains(DietaryTagClassifier.DIET_HIGH_PROTEIN)) score += 18;
        if ("giam_can".equals(p.weightGoal()) && tags.contains(DietaryTagClassifier.DIET_LOW_OIL)
                && tags.contains(DietaryTagClassifier.DIET_LOW_SUGAR)) {
            score += 22;
        } else if ("tang_can".equals(p.weightGoal()) && tags.contains(DietaryTagClassifier.DIET_HIGH_PROTEIN)) {
            score += 20;
        }
        return score;
    }

    private static boolean hasSafeUrl(String a, String b) {
        return (a != null && !a.isBlank()) || (b != null && !b.isBlank());
    }

    private static String buildMealReason(HealthProfileDto p, boolean hasImg) {
        List<String> parts = new ArrayList<>();
        parts.add(p.weightGoalLabel());
        if (p.pregnantOrMedicalCondition()) {
            parts.add("An toàn thai kỳ/bệnh lý");
        } else if (p.dietModes().contains("it_chat_beo")) {
            parts.add("Ít dầu mỡ");
        } else if (p.dietModes().contains("giau_protein")) {
            parts.add("Giàu đạm");
        } else if (p.dietModes().contains("an_chay")) {
            parts.add("Món chay");
        }
        if (p.allergies() != null && !p.allergies().isEmpty()) {
            parts.add("Không chứa dị ứng");
        }
        if (!hasImg) {
            parts.add("Chưa có ảnh xác thực");
        }
        return String.join(" • ", parts);
    }

    private SuggestedDefaultsDto buildSuggestedDefaults(UUID accountId) {
        Integer derivedAge = accountRepo.findById(accountId)
                .map(TaiKhoan::getBirthday)
                .map(bd -> {
                    int years = Period.between(bd, LocalDate.now()).getYears();
                    return (years >= 1 && years <= 120) ? years : null;
                })
                .orElse(null);

        Optional<SoThichAnUong> prefOpt = foodPrefRepo.findById(accountId);
        if (prefOpt.isEmpty()) {
            return new SuggestedDefaultsDto(derivedAge, List.of("can_bang"), List.of(), List.of());
        }
        SoThichAnUong pref = prefOpt.get();
        List<String> diets = new ArrayList<>();
        for (String d : DietaryTagClassifier.splitCsv(pref.getDiets())) {
            switch (d) {
                case DietaryTagClassifier.DIET_VEGETARIAN -> diets.add("an_chay");
                case DietaryTagClassifier.DIET_LOW_OIL -> diets.add("it_chat_beo");
                case DietaryTagClassifier.DIET_LOW_SUGAR -> diets.add("it_duong");
                case DietaryTagClassifier.DIET_HIGH_PROTEIN -> diets.add("giau_protein");
                case "han_che_muoi" -> diets.add("han_che_muoi");
                default -> { }
            }
        }
        if (diets.isEmpty()) diets.add("can_bang");
        return new SuggestedDefaultsDto(
                derivedAge,
                diets,
                DietaryTagClassifier.splitCsv(pref.getAllergies()),
                DietaryTagClassifier.splitCsv(pref.getDislikes())
        );
    }

    private List<WeightHistoryEntryDto> toWeightHistoryDtos(List<LichSuCanNang> entries) {
        List<WeightHistoryEntryDto> out = new ArrayList<>(entries.size());
        Double prev = null;
        for (LichSuCanNang e : entries) {
            double w = e.getWeightKg().doubleValue();
            Double delta = prev == null ? null : round1(w - prev);
            prev = w;
            out.add(new WeightHistoryEntryDto(
                    e.getId(),
                    e.getRecordedDate(),
                    w,
                    e.getHeightCm() == null ? null : e.getHeightCm().doubleValue(),
                    e.getBmi() == null ? null : e.getBmi().doubleValue(),
                    delta,
                    e.getNote(),
                    e.getCreatedAt()
            ));
        }
        return out;
    }

    private WeightSummaryDto buildWeightSummary(List<WeightHistoryEntryDto> history) {
        if (history.isEmpty()) {
            return new WeightSummaryDto(0, null, null, null, null, null);
        }
        double start = history.get(0).weightKg();
        double latest = history.get(history.size() - 1).weightKg();
        double min = history.stream().mapToDouble(WeightHistoryEntryDto::weightKg).min().orElse(latest);
        double max = history.stream().mapToDouble(WeightHistoryEntryDto::weightKg).max().orElse(latest);
        return new WeightSummaryDto(
                history.size(),
                round1(start),
                round1(latest),
                round1(latest - start),
                round1(min),
                round1(max)
        );
    }

    private HealthProfileDto toProfileDto(HoSoSucKhoe e) {
        return new HealthProfileDto(
                e.getAccountId(),
                e.getAge(),
                e.getGender(),
                genderLabel(e.getGender()),
                e.getHeightCm().doubleValue(),
                e.getWeightKg().doubleValue(),
                e.getActivityLevel(),
                activityLabel(e.getActivityLevel()),
                e.getWeightGoal(),
                goalLabel(e.getWeightGoal()),
                e.getTargetWeightKg() == null ? null : e.getTargetWeightKg().doubleValue(),
                DietaryTagClassifier.splitCsv(e.getDietModes()),
                DietaryTagClassifier.splitCsv(e.getAllergies()),
                DietaryTagClassifier.splitCsv(e.getDislikes()),
                e.isPregnantOrMedicalCondition(),
                e.getHealthNote(),
                e.getUpdatedAt()
        );
    }

    private static void validateAge(int age) {
        if (age <= 0 || age > 120) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tuổi phải nằm trong khoảng từ 1 đến 120.");
        }
    }

    private static void validateHeight(double heightCm) {
        if (!Double.isFinite(heightCm) || heightCm <= 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Chiều cao phải lớn hơn 0 cm.");
        }
        if (heightCm < 30.0 || heightCm > 260.0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Chiều cao hợp lệ nằm trong khoảng 30 – 260 cm.");
        }
    }

    private static void validateWeight(double weightKg) {
        if (!Double.isFinite(weightKg) || weightKg <= 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Cân nặng phải lớn hơn 0 kg.");
        }
        if (weightKg < 2.0 || weightKg > 400.0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Cân nặng hợp lệ nằm trong khoảng 2 – 400 kg.");
        }
    }

    private static String normalizeGender(String raw) {
        String s = DietaryTagClassifier.normalize(raw);
        if (s.equals("nam") || s.equals("male") || s.equals("m")) return "nam";
        if (s.equals("nu") || s.equals("female") || s.equals("f")) return "nu";
        return VALID_GENDERS.contains(s) ? s : "khac";
    }

    private static String normalizeActivity(String raw) {
        String s = DietaryTagClassifier.normalize(raw).replace(' ', '_');
        if (VALID_ACTIVITIES.contains(s)) return s;
        if (s.contains("nhieu")) return "van_dong_nhieu";
        if (s.contains("vua")) return "van_dong_vua";
        if (s.contains("nhe")) return "van_dong_nhe";
        return "it_van_dong";
    }

    private static String normalizeGoal(String raw) {
        String s = DietaryTagClassifier.normalize(raw).replace(' ', '_');
        if (VALID_GOALS.contains(s)) return s;
        if (s.contains("giam")) return "giam_can";
        if (s.contains("tang")) return "tang_can";
        if (s.contains("lanh") || s.contains("khoe")) return "lanh_manh";
        return "duy_tri";
    }

    private static List<String> normalizeDiets(List<String> rawList) {
        if (rawList == null || rawList.isEmpty()) return List.of("can_bang");
        LinkedHashSet<String> out = new LinkedHashSet<>();
        for (String item : rawList) {
            String s = DietaryTagClassifier.normalize(item).replace(' ', '_');
            if (VALID_DIETS.contains(s)) {
                out.add(s);
            } else if (s.contains("chay")) {
                out.add("an_chay");
            } else if (s.contains("duong")) {
                out.add("it_duong");
            } else if (s.contains("beo") || s.contains("dau")) {
                out.add("it_chat_beo");
            } else if (s.contains("protein") || s.contains("dam")) {
                out.add("giau_protein");
            } else if (s.contains("muoi") || s.contains("natri")) {
                out.add("han_che_muoi");
            } else if (s.contains("can_bang")) {
                out.add("can_bang");
            }
        }
        return out.isEmpty() ? List.of("can_bang") : new ArrayList<>(out);
    }

    private static List<String> sanitizeTags(List<String> raw) {
        if (raw == null) return List.of();
        LinkedHashSet<String> seen = new LinkedHashSet<>();
        List<String> out = new ArrayList<>();
        for (String item : raw) {
            if (item == null) continue;
            String t = item.trim();
            if (t.isEmpty()) continue;
            if (t.length() > 60) t = t.substring(0, 60);
            String key = DietaryTagClassifier.normalize(t);
            if (!key.isEmpty() && seen.add(key)) {
                out.add(t);
            }
        }
        return out;
    }

    private static String sanitizeOptionalText(String raw, int maxLen) {
        if (raw == null) return null;
        String t = raw.trim();
        if (t.isEmpty()) return null;
        return t.length() > maxLen ? t.substring(0, maxLen) : t;
    }

    private static BigDecimal scale2(double v) {
        return BigDecimal.valueOf(v).setScale(2, RoundingMode.HALF_UP);
    }

    private static double round1(double v) {
        return Math.round(v * 10.0) / 10.0;
    }

    private static String genderLabel(String key) {
        return switch (key == null ? "" : key) {
            case "nam" -> "Nam";
            case "nu" -> "Nữ";
            default -> "Khác";
        };
    }

    private static String activityLabel(String key) {
        return switch (key == null ? "" : key) {
            case "van_dong_nhe" -> "Vận động nhẹ";
            case "van_dong_vua" -> "Vận động vừa";
            case "van_dong_nhieu" -> "Vận động nhiều";
            default -> "Ít vận động";
        };
    }

    private static String goalLabel(String key) {
        return switch (key == null ? "" : key) {
            case "giam_can" -> "Giảm cân";
            case "tang_can" -> "Tăng cân";
            case "lanh_manh" -> "Ăn uống lành mạnh";
            default -> "Duy trì cân nặng";
        };
    }

    private static String normalizePeriod(String raw) {
        if (raw == null || raw.isBlank()) return "all";
        String s = raw.trim().toLowerCase(Locale.ROOT);
        return switch (s) {
            case "7d", "7days", "7" -> "7d";
            case "30d", "30days", "1m", "30" -> "30d";
            case "3m", "90d", "90" -> "3m";
            case "6m", "180d" -> "6m";
            case "1y", "12m", "365d" -> "1y";
            default -> "all";
        };
    }

    private static String periodLabel(String period) {
        return switch (period) {
            case "7d" -> "7 ngày";
            case "30d" -> "30 ngày";
            case "3m" -> "3 tháng";
            case "6m" -> "6 tháng";
            case "1y" -> "1 năm";
            default -> "Tất cả thời gian";
        };
    }

    private static LocalDate periodStartDate(String period) {
        LocalDate now = LocalDate.now();
        return switch (normalizePeriod(period)) {
            case "7d" -> now.minusDays(6);
            case "30d" -> now.minusDays(29);
            case "3m" -> now.minusMonths(3);
            case "6m" -> now.minusMonths(6);
            case "1y" -> now.minusYears(1);
            default -> null;
        };
    }

    private static String normalizeActivityType(String raw) {
        String s = DietaryTagClassifier.normalize(raw).replace(' ', '_');
        if (VALID_ACTIVITY_TYPES.contains(s)) return s;
        if (s.contains("di_bo") || s.contains("walk")) return "di_bo";
        if (s.contains("chay") || s.contains("run") || s.contains("jog")) return "chay_bo";
        if (s.contains("dap") || s.contains("xe") || s.contains("cycl")) return "dap_xe";
        if (s.contains("gym") || s.contains("ta") || s.contains("khang_luc")) return "tap_gym";
        if (s.contains("yoga") || s.contains("gian_co")) return "yoga";
        return "khac";
    }

    private static String activityTypeLabel(String type) {
        return switch (type == null ? "" : type) {
            case "di_bo" -> "Đi bộ";
            case "chay_bo" -> "Chạy bộ";
            case "dap_xe" -> "Đạp xe";
            case "tap_gym" -> "Tập gym";
            case "yoga" -> "Yoga";
            default -> "Hoạt động khác";
        };
    }

    private static String normalizeIntensity(String raw) {
        String s = DietaryTagClassifier.normalize(raw).replace(' ', '_');
        if (VALID_INTENSITIES.contains(s)) return s;
        if (s.contains("cao") || s.contains("manh") || s.contains("high")) return "cao";
        if (s.contains("nhe") || s.contains("low")) return "nhe";
        return "trung_binh";
    }

    private static String intensityLabel(String intensity) {
        return switch (intensity == null ? "" : intensity) {
            case "nhe" -> "Nhẹ";
            case "cao" -> "Cao";
            default -> "Trung bình";
        };
    }

    private static double estimateActivityCalories(String type, String intensity, int mins, double weightKg) {
        double baseMet = switch (type) {
            case "chay_bo" -> 8.0;
            case "dap_xe" -> 6.0;
            case "tap_gym" -> 5.0;
            case "yoga" -> 3.0;
            case "di_bo" -> 3.5;
            default -> 4.0;
        };
        double mult = switch (intensity) {
            case "nhe" -> 0.80;
            case "cao" -> 1.25;
            default -> 1.0;
        };
        return round1(baseMet * mult * Math.max(25.0, weightKg) * (mins / 60.0));
    }

    private static ActivityLogDto toActivityDto(NhatKyHoatDong e) {
        double kcal = e.getEstimatedCaloriesKcal() != null ? e.getEstimatedCaloriesKcal().doubleValue() : 0.0;
        return new ActivityLogDto(
                e.getId(),
                e.getActivityType(),
                activityTypeLabel(e.getActivityType()),
                e.getActivityDate(),
                e.getDurationMinutes(),
                e.getIntensity(),
                intensityLabel(e.getIntensity()),
                kcal,
                true,
                e.getNote(),
                e.getCreatedAt()
        );
    }
}
