/// Mô hình dữ liệu Hồ sơ sức khỏe, chỉ số BMI và Lịch sử cân nặng (Giai đoạn 1).
library;

class HealthOptionItem {
  const HealthOptionItem({
    required this.key,
    required this.label,
    this.subtitle = '',
  });

  final String key;
  final String label;
  final String subtitle;
}

const List<HealthOptionItem> kHealthGenders = [
  HealthOptionItem(key: 'nam', label: 'Nam'),
  HealthOptionItem(key: 'nu', label: 'Nữ'),
  HealthOptionItem(key: 'khac', label: 'Khác'),
];

const List<HealthOptionItem> kActivityLevels = [
  HealthOptionItem(
    key: 'it_van_dong',
    label: 'Ít vận động',
    subtitle: 'Ngồi nhiều, ít tập thể dục',
  ),
  HealthOptionItem(
    key: 'van_dong_nhe',
    label: 'Vận động nhẹ',
    subtitle: 'Đi bộ / tập nhẹ 1–3 ngày/tuần',
  ),
  HealthOptionItem(
    key: 'van_dong_vua',
    label: 'Vận động vừa',
    subtitle: 'Tập luyện đều 3–5 ngày/tuần',
  ),
  HealthOptionItem(
    key: 'van_dong_nhieu',
    label: 'Vận động nhiều',
    subtitle: 'Tập cường độ cao 6–7 ngày/tuần',
  ),
];

const List<HealthOptionItem> kWeightGoals = [
  HealthOptionItem(key: 'giam_can', label: 'Giảm cân'),
  HealthOptionItem(key: 'tang_can', label: 'Tăng cân'),
  HealthOptionItem(key: 'duy_tri', label: 'Duy trì cân nặng'),
  HealthOptionItem(key: 'lanh_manh', label: 'Ăn uống lành mạnh'),
];

const List<HealthOptionItem> kHealthDietModes = [
  HealthOptionItem(key: 'can_bang', label: 'Ăn uống cân bằng'),
  HealthOptionItem(key: 'an_chay', label: 'Ăn chay'),
  HealthOptionItem(key: 'it_duong', label: 'Ít đường'),
  HealthOptionItem(key: 'it_chat_beo', label: 'Ít chất béo'),
  HealthOptionItem(key: 'giau_protein', label: 'Giàu protein'),
  HealthOptionItem(key: 'han_che_muoi', label: 'Hạn chế muối'),
];

const List<String> kQuickAllergySuggestions = [
  'Tôm',
  'Cua',
  'Hải sản',
  'Đậu phộng',
  'Sữa',
  'Trứng',
  'Đậu nành',
  'Gluten',
  'Mắm tôm',
];

const List<String> kQuickDislikeSuggestions = [
  'Hành lá',
  'Tỏi',
  'Ngò rí',
  'Ớt',
  'Mắm tôm',
  'Thịt mỡ',
  'Nội tạng',
  'Nấm',
];

class BmiEvaluation {
  const BmiEvaluation({
    required this.bmi,
    required this.isAdult,
    required this.adultClassificationApplicable,
    required this.categoryCode,
    required this.categoryLabel,
    required this.standardName,
    this.minHealthyWeightKg,
    this.maxHealthyWeightKg,
    required this.guidance,
    required this.medicalDisclaimer,
  });

  final double bmi;
  final bool isAdult;
  final bool adultClassificationApplicable;
  final String categoryCode;
  final String categoryLabel;
  final String standardName;
  final double? minHealthyWeightKg;
  final double? maxHealthyWeightKg;
  final String guidance;
  final String medicalDisclaimer;

  static const String defaultDisclaimer =
      'Chỉ số BMI và thông tin sức khỏe chỉ mang tính tham khảo dinh dưỡng, không thay thế chẩn đoán hay tư vấn y tế.';

  factory BmiEvaluation.fromJson(Map<String, dynamic> j) => BmiEvaluation(
        bmi: (j['bmi'] as num?)?.toDouble() ?? 0,
        isAdult: j['isAdult'] == true,
        adultClassificationApplicable: j['adultClassificationApplicable'] == true,
        categoryCode: j['categoryCode']?.toString() ?? 'normal',
        categoryLabel: j['categoryLabel']?.toString() ?? '',
        standardName: j['standardName']?.toString() ?? '',
        minHealthyWeightKg: (j['minHealthyWeightKg'] as num?)?.toDouble(),
        maxHealthyWeightKg: (j['maxHealthyWeightKg'] as num?)?.toDouble(),
        guidance: j['guidance']?.toString() ?? '',
        medicalDisclaimer: j['medicalDisclaimer']?.toString() ?? defaultDisclaimer,
      );

  /// Tính BMI cục bộ trùng khớp 100% logic Backend (phục vụ kiểm tra trước & chế độ Demo offline).
  static BmiEvaluation compute({
    required double weightKg,
    required double heightCm,
    required int age,
  }) {
    if (age <= 0 || age > 120) {
      throw ArgumentError('Tuổi phải nằm trong khoảng từ 1 đến 120.');
    }
    if (!heightCm.isFinite || heightCm <= 0) {
      throw ArgumentError('Chiều cao phải lớn hơn 0 cm.');
    }
    if (heightCm < 30 || heightCm > 260) {
      throw ArgumentError('Chiều cao hợp lệ nằm trong khoảng 30 – 260 cm.');
    }
    if (!weightKg.isFinite || weightKg <= 0) {
      throw ArgumentError('Cân nặng phải lớn hơn 0 kg.');
    }
    if (weightKg < 2 || weightKg > 400) {
      throw ArgumentError('Cân nặng hợp lệ nằm trong khoảng 2 – 400 kg.');
    }

    final hM = heightCm / 100.0;
    final bmi = (weightKg / (hM * hM) * 10).round() / 10.0;

    if (age < 18) {
      return BmiEvaluation(
        bmi: bmi,
        isAdult: false,
        adultClassificationApplicable: false,
        categoryCode: 'child_not_applicable',
        categoryLabel: 'Không áp dụng phân loại BMI người trưởng thành',
        standardName: 'Lưu ý nhi khoa (dưới 18 tuổi)',
        guidance:
            'Trẻ em và thanh thiếu niên dưới 18 tuổi cần đánh giá BMI theo biểu đồ bách phân vị (BMI-for-age) của WHO theo tuổi và giới tính, không dùng ngưỡng người trưởng thành.',
        medicalDisclaimer: defaultDisclaimer,
      );
    }

    late final String code;
    late final String label;
    late final String guidance;
    if (bmi < 18.5) {
      code = 'underweight';
      label = 'Thiếu cân';
      guidance =
          'BMI đang dưới ngưỡng 18.5. Bạn có thể cân nhắc chế độ ăn đủ năng lượng, giàu đạm lành mạnh và kết hợp vận động tăng cơ.';
    } else if (bmi < 25.0) {
      code = 'normal';
      label = 'Bình thường';
      guidance =
          'BMI đang nằm trong ngưỡng cân đối (18.5 – 24.9). Hãy duy trì chế độ ăn đa dạng, cân bằng và vận động đều đặn.';
    } else if (bmi < 30.0) {
      code = 'overweight';
      label = 'Thừa cân';
      guidance =
          'BMI đang trong khoảng 25.0 – 29.9. Nên ưu tiên bữa ăn giàu rau xanh, đạm nạc, hạn chế đường/dầu mỡ và tăng vận động hợp lý.';
    } else {
      code = 'obese';
      label = 'Béo phì';
      guidance =
          'BMI từ 30.0 trở lên. Bạn nên xây dựng lộ trình ăn uống lành mạnh bền vững và tham khảo ý kiến bác sĩ hoặc chuyên gia dinh dưỡng.';
    }

    final minW = (18.5 * hM * hM * 10).round() / 10.0;
    final maxW = (24.9 * hM * hM * 10).round() / 10.0;

    return BmiEvaluation(
      bmi: bmi,
      isAdult: true,
      adultClassificationApplicable: true,
      categoryCode: code,
      categoryLabel: label,
      standardName: 'Chuẩn WHO cho người trưởng thành (≥ 18 tuổi)',
      minHealthyWeightKg: minW,
      maxHealthyWeightKg: maxW,
      guidance: guidance,
      medicalDisclaimer: defaultDisclaimer,
    );
  }
}

class HealthProfileData {
  const HealthProfileData({
    required this.accountId,
    required this.age,
    required this.gender,
    required this.genderLabel,
    required this.heightCm,
    required this.weightKg,
    required this.activityLevel,
    required this.activityLevelLabel,
    required this.weightGoal,
    required this.weightGoalLabel,
    this.targetWeightKg,
    required this.dietModes,
    required this.allergies,
    required this.dislikes,
    this.pregnantOrMedicalCondition = false,
    this.healthNote,
    this.updatedAt,
  });

  final String accountId;
  final int age;
  final String gender;
  final String genderLabel;
  final double heightCm;
  final double weightKg;
  final String activityLevel;
  final String activityLevelLabel;
  final String weightGoal;
  final String weightGoalLabel;
  final double? targetWeightKg;
  final List<String> dietModes;
  final List<String> allergies;
  final List<String> dislikes;
  final bool pregnantOrMedicalCondition;
  final String? healthNote;
  final DateTime? updatedAt;

  factory HealthProfileData.fromJson(Map<String, dynamic> j) => HealthProfileData(
        accountId: j['accountId']?.toString() ?? '',
        age: (j['age'] as num?)?.toInt() ?? 22,
        gender: j['gender']?.toString() ?? 'khac',
        genderLabel: j['genderLabel']?.toString() ?? 'Khác',
        heightCm: (j['heightCm'] as num?)?.toDouble() ?? 165,
        weightKg: (j['weightKg'] as num?)?.toDouble() ?? 58,
        activityLevel: j['activityLevel']?.toString() ?? 'it_van_dong',
        activityLevelLabel: j['activityLevelLabel']?.toString() ?? 'Ít vận động',
        weightGoal: j['weightGoal']?.toString() ?? 'duy_tri',
        weightGoalLabel: j['weightGoalLabel']?.toString() ?? 'Duy trì cân nặng',
        targetWeightKg: (j['targetWeightKg'] as num?)?.toDouble(),
        dietModes: ((j['dietModes'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList(),
        allergies: ((j['allergies'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList(),
        dislikes: ((j['dislikes'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList(),
        pregnantOrMedicalCondition: j['pregnantOrMedicalCondition'] == true,
        healthNote: j['healthNote']?.toString(),
        updatedAt: j['updatedAt'] != null ? DateTime.tryParse(j['updatedAt'].toString()) : null,
      );
}

class WeightHistoryEntry {
  const WeightHistoryEntry({
    required this.id,
    required this.recordedDate,
    required this.weightKg,
    this.heightCm,
    this.bmi,
    this.deltaFromPreviousKg,
    this.note,
    this.createdAt,
  });

  final String id;
  final DateTime recordedDate;
  final double weightKg;
  final double? heightCm;
  final double? bmi;
  final double? deltaFromPreviousKg;
  final String? note;
  final DateTime? createdAt;

  factory WeightHistoryEntry.fromJson(Map<String, dynamic> j) => WeightHistoryEntry(
        id: j['id']?.toString() ?? '',
        recordedDate: DateTime.tryParse(j['recordedDate']?.toString() ?? '') ?? DateTime.now(),
        weightKg: (j['weightKg'] as num?)?.toDouble() ?? 0,
        heightCm: (j['heightCm'] as num?)?.toDouble(),
        bmi: (j['bmi'] as num?)?.toDouble(),
        deltaFromPreviousKg: (j['deltaFromPreviousKg'] as num?)?.toDouble(),
        note: j['note']?.toString(),
        createdAt: j['createdAt'] != null ? DateTime.tryParse(j['createdAt'].toString()) : null,
      );
}

class WeightSummary {
  const WeightSummary({
    required this.totalEntries,
    this.startWeightKg,
    this.latestWeightKg,
    this.totalChangeKg,
    this.minWeightKg,
    this.maxWeightKg,
  });

  final int totalEntries;
  final double? startWeightKg;
  final double? latestWeightKg;
  final double? totalChangeKg;
  final double? minWeightKg;
  final double? maxWeightKg;

  static const WeightSummary empty = WeightSummary(totalEntries: 0);

  factory WeightSummary.fromJson(Map<String, dynamic> j) => WeightSummary(
        totalEntries: (j['totalEntries'] as num?)?.toInt() ?? 0,
        startWeightKg: (j['startWeightKg'] as num?)?.toDouble(),
        latestWeightKg: (j['latestWeightKg'] as num?)?.toDouble(),
        totalChangeKg: (j['totalChangeKg'] as num?)?.toDouble(),
        minWeightKg: (j['minWeightKg'] as num?)?.toDouble(),
        maxWeightKg: (j['maxWeightKg'] as num?)?.toDouble(),
      );
}

class SuggestedHealthDefaults {
  const SuggestedHealthDefaults({
    this.age,
    this.dietModes = const ['can_bang'],
    this.allergies = const [],
    this.dislikes = const [],
  });

  final int? age;
  final List<String> dietModes;
  final List<String> allergies;
  final List<String> dislikes;

  factory SuggestedHealthDefaults.fromJson(Map<String, dynamic> j) => SuggestedHealthDefaults(
        age: (j['age'] as num?)?.toInt(),
        dietModes: ((j['dietModes'] as List<dynamic>?) ?? const ['can_bang'])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList(),
        allergies: ((j['allergies'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList(),
        dislikes: ((j['dislikes'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList(),
      );
}

class HealthOverviewData {
  const HealthOverviewData({
    required this.configured,
    this.profile,
    this.bmi,
    this.weightHistory = const [],
    this.weightSummary = WeightSummary.empty,
    this.suggestedDefaults = const SuggestedHealthDefaults(),
    this.message,
  });

  final bool configured;
  final HealthProfileData? profile;
  final BmiEvaluation? bmi;
  final List<WeightHistoryEntry> weightHistory;
  final WeightSummary weightSummary;
  final SuggestedHealthDefaults suggestedDefaults;
  final String? message;

  factory HealthOverviewData.fromJson(Map<String, dynamic> j) => HealthOverviewData(
        configured: j['configured'] == true,
        profile: j['profile'] is Map<String, dynamic>
            ? HealthProfileData.fromJson(j['profile'] as Map<String, dynamic>)
            : null,
        bmi: j['bmi'] is Map<String, dynamic>
            ? BmiEvaluation.fromJson(j['bmi'] as Map<String, dynamic>)
            : null,
        weightHistory: ((j['weightHistory'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(WeightHistoryEntry.fromJson)
            .toList(),
        weightSummary: j['weightSummary'] is Map<String, dynamic>
            ? WeightSummary.fromJson(j['weightSummary'] as Map<String, dynamic>)
            : WeightSummary.empty,
        suggestedDefaults: j['suggestedDefaults'] is Map<String, dynamic>
            ? SuggestedHealthDefaults.fromJson(j['suggestedDefaults'] as Map<String, dynamic>)
            : const SuggestedHealthDefaults(),
        message: j['message']?.toString(),
      );
}

// ═══════════════════════════════════════════════════════════════════
// MÔ HÌNH DINH DƯỠNG THỰC PHẨM, CÔNG THỨC, HOÀN THÀNH NẤU & NHẬT KÝ
// ═══════════════════════════════════════════════════════════════════

class MacroValues {
  const MacroValues({
    this.calories = 0,
    this.protein = 0,
    this.carb = 0,
    this.fat = 0,
    this.fiber = 0,
    this.sugar = 0,
    this.sodiumMg = 0,
  });

  final double calories;
  final double protein;
  final double carb;
  final double fat;
  final double fiber;
  final double sugar;
  final double sodiumMg;

  static const MacroValues zero = MacroValues();

  static double _r1(double v) => (v * 10).round() / 10.0;

  MacroValues scale(double factor) => MacroValues(
        calories: _r1(calories * factor),
        protein: _r1(protein * factor),
        carb: _r1(carb * factor),
        fat: _r1(fat * factor),
        fiber: _r1(fiber * factor),
        sugar: _r1(sugar * factor),
        sodiumMg: _r1(sodiumMg * factor),
      );

  MacroValues operator +(MacroValues o) => MacroValues(
        calories: _r1(calories + o.calories),
        protein: _r1(protein + o.protein),
        carb: _r1(carb + o.carb),
        fat: _r1(fat + o.fat),
        fiber: _r1(fiber + o.fiber),
        sugar: _r1(sugar + o.sugar),
        sodiumMg: _r1(sodiumMg + o.sodiumMg),
      );

  Map<String, dynamic> toJson() => {
        'calories': calories,
        'protein': protein,
        'carb': carb,
        'fat': fat,
        'fiber': fiber,
        'sugar': sugar,
        'sodiumMg': sodiumMg,
      };

  factory MacroValues.fromJson(Map<String, dynamic>? j) {
    if (j == null) return zero;
    return MacroValues(
      calories: (j['calories'] as num?)?.toDouble() ?? 0,
      protein: (j['protein'] as num?)?.toDouble() ?? 0,
      carb: (j['carb'] as num?)?.toDouble() ?? 0,
      fat: (j['fat'] as num?)?.toDouble() ?? 0,
      fiber: (j['fiber'] as num?)?.toDouble() ?? 0,
      sugar: (j['sugar'] as num?)?.toDouble() ?? 0,
      sodiumMg: (j['sodiumMg'] as num?)?.toDouble() ?? 0,
    );
  }
}

class NutritionFoodItem {
  const NutritionFoodItem({
    required this.id,
    required this.nameVi,
    this.nameEn,
    required this.foodGroup,
    required this.cookingState,
    required this.cookingStateLabel,
    required this.defaultUnit,
    required this.servingWeightGrams,
    required this.per100g,
    this.dataSource = 'USDA FoodData Central',
    this.externalSourceId,
  });

  final String id;
  final String nameVi;
  final String? nameEn;
  final String foodGroup;
  final String cookingState;
  final String cookingStateLabel;
  final String defaultUnit;
  final double servingWeightGrams;
  final MacroValues per100g;
  final String dataSource;
  final String? externalSourceId;

  factory NutritionFoodItem.fromJson(Map<String, dynamic> j) => NutritionFoodItem(
        id: j['id']?.toString() ?? '',
        nameVi: j['nameVi']?.toString() ?? '',
        nameEn: j['nameEn']?.toString(),
        foodGroup: j['foodGroup']?.toString() ?? 'Thực phẩm',
        cookingState: j['cookingState']?.toString() ?? 'song',
        cookingStateLabel: j['cookingStateLabel']?.toString() ??
            (j['cookingState'] == 'chin' ? 'Đã chế biến' : 'Nguyên liệu sống'),
        defaultUnit: j['defaultUnit']?.toString() ?? 'g',
        servingWeightGrams: (j['servingWeightGrams'] as num?)?.toDouble() ?? 100,
        per100g: MacroValues.fromJson(j['per100g'] as Map<String, dynamic>?),
        dataSource: j['dataSource']?.toString() ?? 'USDA FoodData Central',
        externalSourceId: j['externalSourceId']?.toString(),
      );
}

class IngredientNutritionBreakdown {
  const IngredientNutritionBreakdown({
    required this.ingredientName,
    required this.amount,
    required this.unit,
    required this.weightGrams,
    this.weightEstimatedFromUnit = false,
    required this.hasNutritionData,
    this.foodId,
    this.matchedFoodName,
    this.foodGroup,
    this.cookingState = 'song',
    this.cookingStateLabel = 'Nguyên liệu sống',
    this.dataSource,
    this.per100g,
    this.total,
    this.notice,
  });

  final String ingredientName;
  final double amount;
  final String unit;
  final double weightGrams;
  final bool weightEstimatedFromUnit;
  final bool hasNutritionData;
  final String? foodId;
  final String? matchedFoodName;
  final String? foodGroup;
  final String cookingState;
  final String cookingStateLabel;
  final String? dataSource;
  final MacroValues? per100g;
  final MacroValues? total;
  final String? notice;

  factory IngredientNutritionBreakdown.fromJson(Map<String, dynamic> j) =>
      IngredientNutritionBreakdown(
        ingredientName: j['ingredientName']?.toString() ?? '',
        amount: (j['amount'] as num?)?.toDouble() ?? 1,
        unit: j['unit']?.toString() ?? 'g',
        weightGrams: (j['weightGrams'] as num?)?.toDouble() ?? 0,
        weightEstimatedFromUnit: j['weightEstimatedFromUnit'] == true,
        hasNutritionData: j['hasNutritionData'] == true,
        foodId: j['foodId']?.toString(),
        matchedFoodName: j['matchedFoodName']?.toString(),
        foodGroup: j['foodGroup']?.toString(),
        cookingState: j['cookingState']?.toString() ?? 'song',
        cookingStateLabel: j['cookingStateLabel']?.toString() ??
            (j['cookingState'] == 'chin' ? 'Đã chế biến' : 'Nguyên liệu sống'),
        dataSource: j['dataSource']?.toString(),
        per100g: j['per100g'] is Map<String, dynamic>
            ? MacroValues.fromJson(j['per100g'] as Map<String, dynamic>)
            : null,
        total: j['total'] is Map<String, dynamic>
            ? MacroValues.fromJson(j['total'] as Map<String, dynamic>)
            : null,
        notice: j['notice']?.toString(),
      );
}

class RecipeNutritionSummary {
  const RecipeNutritionSummary({
    this.recipeId,
    required this.recipeName,
    required this.servings,
    required this.matchedIngredientCount,
    required this.totalIngredientCount,
    this.missingIngredients = const [],
    required this.totalWeightGrams,
    required this.total,
    required this.perServing,
    this.ingredients = const [],
    this.disclaimer = '',
  });

  final String? recipeId;
  final String recipeName;
  final int servings;
  final int matchedIngredientCount;
  final int totalIngredientCount;
  final List<String> missingIngredients;
  final double totalWeightGrams;
  final MacroValues total;
  final MacroValues perServing;
  final List<IngredientNutritionBreakdown> ingredients;
  final String disclaimer;

  factory RecipeNutritionSummary.fromJson(Map<String, dynamic> j) => RecipeNutritionSummary(
        recipeId: j['recipeId']?.toString(),
        recipeName: j['recipeName']?.toString() ?? '',
        servings: (j['servings'] as num?)?.toInt() ?? 1,
        matchedIngredientCount: (j['matchedIngredientCount'] as num?)?.toInt() ?? 0,
        totalIngredientCount: (j['totalIngredientCount'] as num?)?.toInt() ?? 0,
        missingIngredients: ((j['missingIngredients'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        totalWeightGrams: (j['totalWeightGrams'] as num?)?.toDouble() ?? 0,
        total: MacroValues.fromJson(j['total'] as Map<String, dynamic>?),
        perServing: MacroValues.fromJson(j['perServing'] as Map<String, dynamic>?),
        ingredients: ((j['ingredients'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(IngredientNutritionBreakdown.fromJson)
            .toList(),
        disclaimer: j['disclaimer']?.toString() ?? '',
      );
}

class DailyNutritionGoal {
  const DailyNutritionGoal({
    this.dailyCalories = 2000,
    this.proteinG = 75,
    this.carbG = 250,
    this.fatG = 65,
    this.fiberG = 25,
    this.maxSugarG = 50,
    this.maxSodiumMg = 2000,
    this.autoCalculated = true,
    this.adultEstimateApplicable = true,
    this.guidanceNote = '',
  });

  final int dailyCalories;
  final double proteinG;
  final double carbG;
  final double fatG;
  final double fiberG;
  final double maxSugarG;
  final int maxSodiumMg;
  final bool autoCalculated;
  final bool adultEstimateApplicable;
  final String guidanceNote;

  factory DailyNutritionGoal.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const DailyNutritionGoal();
    return DailyNutritionGoal(
      dailyCalories: (j['dailyCalories'] as num?)?.toInt() ?? 2000,
      proteinG: (j['proteinG'] as num?)?.toDouble() ?? 75,
      carbG: (j['carbG'] as num?)?.toDouble() ?? 250,
      fatG: (j['fatG'] as num?)?.toDouble() ?? 65,
      fiberG: (j['fiberG'] as num?)?.toDouble() ?? 25,
      maxSugarG: (j['maxSugarG'] as num?)?.toDouble() ?? 50,
      maxSodiumMg: (j['maxSodiumMg'] as num?)?.toInt() ?? 2000,
      autoCalculated: j['autoCalculated'] != false,
      adultEstimateApplicable: j['adultEstimateApplicable'] != false,
      guidanceNote: j['guidanceNote']?.toString() ?? '',
    );
  }
}

class FoodDiaryEntry {
  const FoodDiaryEntry({
    required this.id,
    required this.mealDate,
    required this.mealType,
    required this.mealLabel,
    required this.dishName,
    this.source = 'manual',
    this.recipeId,
    this.cookingSessionId,
    this.imageUrl,
    this.servingMultiplier = 1.0,
    this.weightGrams,
    required this.nutrition,
    this.note,
  });

  final String id;
  final DateTime mealDate;
  final String mealType;
  final String mealLabel;
  final String dishName;
  final String source;
  final String? recipeId;
  final String? cookingSessionId;
  final String? imageUrl;
  final double servingMultiplier;
  final double? weightGrams;
  final MacroValues nutrition;
  final String? note;

  factory FoodDiaryEntry.fromJson(Map<String, dynamic> j) => FoodDiaryEntry(
        id: j['id']?.toString() ?? '',
        mealDate: DateTime.tryParse(j['mealDate']?.toString() ?? '') ?? DateTime.now(),
        mealType: j['mealType']?.toString() ?? 'trua',
        mealLabel: j['mealLabel']?.toString() ?? 'Bữa trưa',
        dishName: j['dishName']?.toString() ?? '',
        source: j['source']?.toString() ?? 'manual',
        recipeId: j['recipeId']?.toString(),
        cookingSessionId: j['cookingSessionId']?.toString(),
        imageUrl: j['imageUrl']?.toString(),
        servingMultiplier: (j['servingMultiplier'] as num?)?.toDouble() ?? 1.0,
        weightGrams: (j['weightGrams'] as num?)?.toDouble(),
        nutrition: MacroValues.fromJson(j['nutrition'] as Map<String, dynamic>?),
        note: j['note']?.toString(),
      );
}

class DailyFoodDiary {
  const DailyFoodDiary({
    required this.date,
    required this.totals,
    required this.goal,
    required this.entries,
  });

  final DateTime date;
  final MacroValues totals;
  final DailyNutritionGoal goal;
  final List<FoodDiaryEntry> entries;

  factory DailyFoodDiary.fromJson(Map<String, dynamic> j) => DailyFoodDiary(
        date: DateTime.tryParse(j['date']?.toString() ?? '') ?? DateTime.now(),
        totals: MacroValues.fromJson(j['totals'] as Map<String, dynamic>?),
        goal: DailyNutritionGoal.fromJson(j['goal'] as Map<String, dynamic>?),
        entries: ((j['entries'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(FoodDiaryEntry.fromJson)
            .toList(),
      );
}

class CompleteCookingResult {
  const CompleteCookingResult({
    required this.cookingSessionId,
    required this.recipeNutrition,
    required this.eatenServings,
    required this.eatenWeightGrams,
    required this.eatenNutrition,
    required this.fridgeDeducted,
    required this.alreadyDeducted,
    required this.diarySaved,
    required this.alreadySavedToDiary,
    this.diaryEntry,
    required this.message,
  });

  final String cookingSessionId;
  final RecipeNutritionSummary recipeNutrition;
  final double eatenServings;
  final double eatenWeightGrams;
  final MacroValues eatenNutrition;
  final bool fridgeDeducted;
  final bool alreadyDeducted;
  final bool diarySaved;
  final bool alreadySavedToDiary;
  final FoodDiaryEntry? diaryEntry;
  final String message;

  factory CompleteCookingResult.fromJson(Map<String, dynamic> j) => CompleteCookingResult(
        cookingSessionId: j['cookingSessionId']?.toString() ?? '',
        recipeNutrition: RecipeNutritionSummary.fromJson(
          (j['recipeNutrition'] as Map<String, dynamic>?) ?? const {},
        ),
        eatenServings: (j['eatenServings'] as num?)?.toDouble() ?? 1.0,
        eatenWeightGrams: (j['eatenWeightGrams'] as num?)?.toDouble() ?? 0,
        eatenNutrition: MacroValues.fromJson(j['eatenNutrition'] as Map<String, dynamic>?),
        fridgeDeducted: j['fridgeDeducted'] == true,
        alreadyDeducted: j['alreadyDeducted'] == true,
        diarySaved: j['diarySaved'] == true,
        alreadySavedToDiary: j['alreadySavedToDiary'] == true,
        diaryEntry: j['diaryEntry'] is Map<String, dynamic>
            ? FoodDiaryEntry.fromJson(j['diaryEntry'] as Map<String, dynamic>)
            : null,
        message: j['message']?.toString() ?? 'Đã hoàn thành món ăn.',
      );
}

class FridgeHealthContext {
  const FridgeHealthContext({
    this.hasHealthProfile = false,
    this.excludedAllergyCount = 0,
    this.allergies = const [],
    this.bmi,
    this.weightGoal,
    this.dietModes = const [],
    this.safetyNote,
  });

  final bool hasHealthProfile;
  final int excludedAllergyCount;
  final List<String> allergies;
  final double? bmi;
  final String? weightGoal;
  final List<String> dietModes;
  final String? safetyNote;

  factory FridgeHealthContext.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const FridgeHealthContext();
    return FridgeHealthContext(
      hasHealthProfile: j['hasHealthProfile'] == true,
      excludedAllergyCount: (j['excludedAllergyCount'] as num?)?.toInt() ?? 0,
      allergies: ((j['allergies'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList(),
      bmi: (j['bmi'] as num?)?.toDouble(),
      weightGoal: j['weightGoal']?.toString(),
      dietModes: ((j['dietModes'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList(),
      safetyNote: j['safetyNote']?.toString(),
    );
  }
}

/// Dữ liệu tham khảo USDA FoodData Central cục bộ dùng cho chế độ Demo/Offline (không bịa số cho món lạ).
class LocalUsdaNutritionHelper {
  static final List<NutritionFoodItem> catalog = [
    const NutritionFoodItem(id: 'u-beef-raw', nameVi: 'Thịt bò nạc', foodGroup: 'Thịt & Hải sản', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 100, per100g: MacroValues(calories: 143, protein: 21.4, carb: 0, fat: 5.9, sodiumMg: 58)),
    const NutritionFoodItem(id: 'u-beef-cook', nameVi: 'Thịt bò (đã nấu chín)', foodGroup: 'Thịt & Hải sản', cookingState: 'chin', cookingStateLabel: 'Đã chế biến', defaultUnit: 'g', servingWeightGrams: 100, per100g: MacroValues(calories: 217, protein: 26.1, carb: 0, fat: 11.8, sodiumMg: 66)),
    const NutritionFoodItem(id: 'u-pork-raw', nameVi: 'Thịt heo nạc', foodGroup: 'Thịt & Hải sản', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 100, per100g: MacroValues(calories: 143, protein: 21.4, carb: 0, fat: 5.7, sodiumMg: 52)),
    const NutritionFoodItem(id: 'u-chicken-raw', nameVi: 'Thịt gà', foodGroup: 'Thịt & Hải sản', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 100, per100g: MacroValues(calories: 172, protein: 18.6, carb: 0, fat: 10.2, sodiumMg: 77)),
    const NutritionFoodItem(id: 'u-chicken-breast', nameVi: 'Ức gà không da', foodGroup: 'Thịt & Hải sản', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 100, per100g: MacroValues(calories: 120, protein: 22.5, carb: 0, fat: 2.6, sodiumMg: 45)),
    const NutritionFoodItem(id: 'u-egg-raw', nameVi: 'Trứng gà', foodGroup: 'Thực phẩm', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'quả', servingWeightGrams: 50, per100g: MacroValues(calories: 143, protein: 12.6, carb: 0.7, fat: 9.5, sugar: 0.4, sodiumMg: 142)),
    const NutritionFoodItem(id: 'u-egg-cook', nameVi: 'Trứng gà (luộc/chín)', foodGroup: 'Thực phẩm', cookingState: 'chin', cookingStateLabel: 'Đã chế biến', defaultUnit: 'quả', servingWeightGrams: 50, per100g: MacroValues(calories: 155, protein: 12.6, carb: 1.1, fat: 10.6, sugar: 1.1, sodiumMg: 124)),
    const NutritionFoodItem(id: 'u-salmon', nameVi: 'Cá hồi', foodGroup: 'Thịt & Hải sản', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 100, per100g: MacroValues(calories: 208, protein: 20.4, carb: 0, fat: 13.4, sodiumMg: 59)),
    const NutritionFoodItem(id: 'u-fish', nameVi: 'Cá phi lê', foodGroup: 'Thịt & Hải sản', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 100, per100g: MacroValues(calories: 90, protein: 15.0, carb: 0, fat: 2.9, sodiumMg: 65)),
    const NutritionFoodItem(id: 'u-shrimp', nameVi: 'Tôm tươi', foodGroup: 'Thịt & Hải sản', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 100, per100g: MacroValues(calories: 85, protein: 20.1, carb: 0, fat: 0.5, sodiumMg: 119)),
    const NutritionFoodItem(id: 'u-tofu', nameVi: 'Đậu hũ trắng', foodGroup: 'Thực phẩm', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'miếng', servingWeightGrams: 120, per100g: MacroValues(calories: 76, protein: 8.1, carb: 1.9, fat: 4.8, fiber: 0.3, sugar: 0.6, sodiumMg: 7)),
    const NutritionFoodItem(id: 'u-rice-cook', nameVi: 'Cơm trắng (đã nấu)', foodGroup: 'Thức ăn thừa', cookingState: 'chin', cookingStateLabel: 'Đã chế biến', defaultUnit: 'chén', servingWeightGrams: 150, per100g: MacroValues(calories: 130, protein: 2.7, carb: 28.2, fat: 0.3, fiber: 0.4, sugar: 0.1, sodiumMg: 1)),
    const NutritionFoodItem(id: 'u-bun', nameVi: 'Bún tươi', foodGroup: 'Thực phẩm', cookingState: 'chin', cookingStateLabel: 'Đã chế biến', defaultUnit: 'g', servingWeightGrams: 150, per100g: MacroValues(calories: 109, protein: 1.8, carb: 24.9, fat: 0.2, fiber: 1.0, sugar: 0.1, sodiumMg: 19)),
    const NutritionFoodItem(id: 'u-tomato', nameVi: 'Cà chua', foodGroup: 'Rau củ', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'quả', servingWeightGrams: 100, per100g: MacroValues(calories: 18, protein: 0.9, carb: 3.9, fat: 0.2, fiber: 1.2, sugar: 2.6, sodiumMg: 5)),
    const NutritionFoodItem(id: 'u-cano', nameVi: 'Rau cần ô / Cải cúc', foodGroup: 'Rau củ', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'bó', servingWeightGrams: 200, per100g: MacroValues(calories: 24, protein: 3.4, carb: 3.0, fat: 0.6, fiber: 3.0, sugar: 0.2, sodiumMg: 55)),
    const NutritionFoodItem(id: 'u-bokchoy', nameVi: 'Rau cải thìa / Cải ngọt', foodGroup: 'Rau củ', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'bó', servingWeightGrams: 200, per100g: MacroValues(calories: 13, protein: 1.5, carb: 2.2, fat: 0.2, fiber: 1.0, sugar: 1.2, sodiumMg: 65)),
    const NutritionFoodItem(id: 'u-banana', nameVi: 'Chuối', foodGroup: 'Trái cây', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'trái', servingWeightGrams: 118, per100g: MacroValues(calories: 89, protein: 1.1, carb: 22.8, fat: 0.3, fiber: 2.6, sugar: 12.2, sodiumMg: 1)),
    const NutritionFoodItem(id: 'u-carrot', nameVi: 'Cà rốt', foodGroup: 'Rau củ', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'củ', servingWeightGrams: 100, per100g: MacroValues(calories: 41, protein: 0.9, carb: 9.6, fat: 0.2, fiber: 2.8, sugar: 4.7, sodiumMg: 69)),
    const NutritionFoodItem(id: 'u-pumpkin', nameVi: 'Bí đỏ', foodGroup: 'Rau củ', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 200, per100g: MacroValues(calories: 26, protein: 1.0, carb: 6.5, fat: 0.1, fiber: 0.5, sugar: 2.8, sodiumMg: 1)),
    const NutritionFoodItem(id: 'u-melon', nameVi: 'Bí xanh', foodGroup: 'Rau củ', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 200, per100g: MacroValues(calories: 13, protein: 0.4, carb: 3.0, fat: 0.2, fiber: 2.9, sugar: 1.2, sodiumMg: 111)),
    const NutritionFoodItem(id: 'u-pb', nameVi: 'Bơ đậu phộng', foodGroup: 'Thực phẩm', cookingState: 'chin', cookingStateLabel: 'Đã chế biến', defaultUnit: 'muỗng canh', servingWeightGrams: 16, per100g: MacroValues(calories: 588, protein: 25.1, carb: 20.0, fat: 50.4, fiber: 6.0, sugar: 9.2, sodiumMg: 429)),
    const NutritionFoodItem(id: 'u-milk', nameVi: 'Sữa tươi không đường', foodGroup: 'Sữa & Đồ uống', cookingState: 'chin', cookingStateLabel: 'Đã chế biến', defaultUnit: 'ml', servingWeightGrams: 200, per100g: MacroValues(calories: 61, protein: 3.2, carb: 4.8, fat: 3.3, sugar: 5.1, sodiumMg: 43)),
    const NutritionFoodItem(id: 'u-oil', nameVi: 'Dầu ăn', foodGroup: 'Gia vị', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'ml', servingWeightGrams: 15, per100g: MacroValues(calories: 884, protein: 0, carb: 0, fat: 100.0)),
    const NutritionFoodItem(id: 'u-sugar', nameVi: 'Đường cát', foodGroup: 'Gia vị', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 10, per100g: MacroValues(calories: 387, protein: 0, carb: 100.0, fat: 0, sugar: 99.8, sodiumMg: 1)),
    const NutritionFoodItem(id: 'u-salt', nameVi: 'Muối ăn', foodGroup: 'Gia vị', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'g', servingWeightGrams: 5, per100g: MacroValues(calories: 0, sodiumMg: 38758)),
    const NutritionFoodItem(id: 'u-fishsauce', nameVi: 'Nước mắm', foodGroup: 'Gia vị', cookingState: 'chin', cookingStateLabel: 'Đã chế biến', defaultUnit: 'ml', servingWeightGrams: 15, per100g: MacroValues(calories: 35, protein: 5.1, carb: 3.6, sugar: 3.6, sodiumMg: 7851)),
    const NutritionFoodItem(id: 'u-honey', nameVi: 'Mật ong', foodGroup: 'Gia vị', cookingState: 'song', cookingStateLabel: 'Nguyên liệu sống', defaultUnit: 'ml', servingWeightGrams: 20, per100g: MacroValues(calories: 304, protein: 0.3, carb: 82.4, fiber: 0.2, sugar: 82.1, sodiumMg: 4)),
    const NutritionFoodItem(id: 'u-coco', nameVi: 'Nước cốt dừa', foodGroup: 'Sữa & Đồ uống', cookingState: 'chin', cookingStateLabel: 'Đã chế biến', defaultUnit: 'ml', servingWeightGrams: 100, per100g: MacroValues(calories: 197, protein: 2.0, carb: 2.8, fat: 21.3, sugar: 2.0, sodiumMg: 13)),
  ];

  static NutritionFoodItem? match(String name, {String? preferredState}) {
    final q = name.toLowerCase().trim();
    if (q.isEmpty) return null;
    NutritionFoodItem? best;
    int bestScore = 0;
    for (final f in catalog) {
      final n = f.nameVi.toLowerCase();
      int score = 0;
      if (q == n) {
        score = 100;
      } else if (q.contains('bơ đậu phộng') && n.contains('bơ đậu phộng')) {
        score = 95;
      } else if (q.contains('cần ô') || q.contains('tần ô') || q.contains('cải cúc')) {
        if (f.id == 'u-cano') score = 95;
      } else if (q.contains('cải thìa') || q.contains('cải ngọt') || q.contains('rau cải')) {
        if (f.id == 'u-bokchoy') score = 90;
      } else if (q.contains('cà chua') && f.id == 'u-tomato') {
        score = 92;
      } else if (q.contains('trứng') && f.id.startsWith('u-egg')) {
        score = 90;
      } else if (q.contains('chuối') && f.id == 'u-banana') {
        score = 90;
      } else if (q.contains('ức gà') && f.id == 'u-chicken-breast') {
        score = 92;
      } else if (q.contains('gà') && f.id == 'u-chicken-raw') {
        score = 80;
      } else if (q.contains('thịt bò') && f.id.startsWith('u-beef')) {
        score = 90;
      } else if ((q.contains('thịt heo') || q.contains('thịt bằm') || q.contains('thịt lợn')) && f.id == 'u-pork-raw') {
        score = 88;
      } else if (q.contains('cá hồi') && f.id == 'u-salmon') {
        score = 92;
      } else if (q.contains('tôm') && f.id == 'u-shrimp') {
        score = 88;
      } else if ((q.contains('đậu hũ') || q.contains('đậu phụ')) && f.id == 'u-tofu') {
        score = 88;
      } else if (q.contains('cơm') && f.id == 'u-rice-cook') {
        score = 85;
      } else if (q.contains('bún') && f.id == 'u-bun') {
        score = 85;
      } else if (q.contains('bí đỏ') && f.id == 'u-pumpkin') {
        score = 88;
      } else if (q.contains('bí xanh') && f.id == 'u-melon') {
        score = 88;
      } else if (q.contains('cà rốt') && f.id == 'u-carrot') {
        score = 88;
      } else if (q.contains('sữa') && f.id == 'u-milk') {
        score = 82;
      } else if (q.contains('nước cốt dừa') && f.id == 'u-coco') {
        score = 90;
      } else if (q.contains('mật ong') && f.id == 'u-honey') {
        score = 90;
      } else if (q.contains('dầu ăn') && f.id == 'u-oil') {
        score = 90;
      } else if (q.contains('đường') && f.id == 'u-sugar') {
        score = 85;
      } else if (q.contains('muối') && f.id == 'u-salt') {
        score = 85;
      } else if (q.contains('nước mắm') && f.id == 'u-fishsauce') {
        score = 88;
      } else if (n.contains(q) && q.length >= 3) {
        score = 70;
      }
      if (score > 0 && preferredState != null) {
        score += (f.cookingState == preferredState) ? 12 : -5;
      }
      if (score > bestScore) {
        bestScore = score;
        best = f;
      }
    }
    return best;
  }

  static double estimateGrams(double amount, String unit, NutritionFoodItem? food) {
    final u = unit.toLowerCase().trim();
    if (u == 'g' || u == 'gr' || u == 'gram' || u == 'ml') return amount;
    if (u == 'kg' || u == 'lít' || u == 'l') return amount * 1000;
    if (u.contains('muỗng canh')) return amount * 15;
    if (u.contains('muỗng cà phê')) return amount * 5;
    if (food != null && food.defaultUnit != 'g' && food.defaultUnit != 'ml') {
      return amount * food.servingWeightGrams;
    }
    return amount * (u == 'bó' ? 200 : (u == 'quả' || u == 'trái' ? 100 : 100));
  }
}
