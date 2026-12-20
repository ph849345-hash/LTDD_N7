package vn.smartcook.nutrition;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.Period;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.nutrition.NutritionHealthDtos.*;
import vn.smartcook.personalization.DietaryTagClassifier;
import vn.smartcook.personalization.SoThichAnUong;
import vn.smartcook.personalization.SoThichAnUongRepository;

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

    private final HoSoSucKhoeRepository healthProfileRepo;
    private final LichSuCanNangRepository weightHistoryRepo;
    private final SoThichAnUongRepository foodPrefRepo;
    private final TaiKhoanRepository accountRepo;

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

    /**
     * Tính chỉ số BMI = Cân nặng (kg) / (Chiều cao (m)^2).
     * Áp dụng phân loại WHO cho người trưởng thành (>= 18 tuổi) và tuyệt đối KHÔNG áp dụng cho trẻ em (< 18 tuổi).
     */
    public BmiEvaluationDto evaluateBmi(double weightKg, double heightCm, int age) {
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
                entity.getAge()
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

        BmiEvaluationDto bmiEval = evaluateBmi(weightKg, heightCm, age);

        HoSoSucKhoe entity = healthProfileRepo.findById(accountId).orElseGet(() -> {
            HoSoSucKhoe h = new HoSoSucKhoe();
            h.setAccountId(accountId);
            return h;
        });

        boolean isNew = entity.getHeightCm() == null || entity.getWeightKg() == null;
        BigDecimal nextHeight = scale2(heightCm);
        BigDecimal nextWeight = scale2(weightKg);
        boolean weightOrHeightChanged = isNew
                || entity.getWeightKg().compareTo(nextWeight) != 0
                || entity.getHeightCm().compareTo(nextHeight) != 0;

        entity.setAge(age);
        entity.setGender(gender);
        entity.setHeightCm(nextHeight);
        entity.setWeightKg(nextWeight);
        entity.setActivityLevel(activity);
        entity.setWeightGoal(goal);
        entity.setTargetWeightKg(targetWeight == null ? null : scale2(targetWeight));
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
        return toWeightHistoryDtos(weightHistoryRepo.findByAccountIdOrderByRecordedDateAscCreatedAtAsc(accountId));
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
                    p.getAge()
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
                    p.getAge()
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
                default -> { }
            }
        }
        pref.setDiets(DietaryTagClassifier.joinCsv(mappedDiets));
        pref.setAllergies(DietaryTagClassifier.joinCsv(allergies));
        pref.setDislikes(DietaryTagClassifier.joinCsv(dislikes));
        foodPrefRepo.save(pref);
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
}
