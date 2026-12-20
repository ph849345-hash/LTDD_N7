import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/nutrition_models.dart';
import 'api_service.dart';

/// Client REST API cho phân hệ Dinh dưỡng & Hồ sơ sức khỏe (`/api/nutrition/**`).
/// Hỗ trợ lưu tạm trên bộ nhớ khi ứng dụng chạy Demo Mode offline (không cấu hình API_BASE_URL).
class NutritionApi {
  NutritionApi(this.api, {http.Client? client}) : _client = client ?? http.Client();

  final ApiService api;
  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 12);

  // Dữ liệu tạm chỉ dùng trong Demo Mode offline khi chưa kết nối Backend
  static HealthProfileData? _demoProfile;
  static final List<WeightHistoryEntry> _demoHistory = [];
  static final List<FoodDiaryEntry> _demoDiary = [];
  static final Set<String> _demoDeductedSessions = {};

  static void resetDemoCache() {
    _demoProfile = null;
    _demoHistory.clear();
    _demoDiary.clear();
    _demoDeductedSessions.clear();
  }

  Map<String, String> _headers() => {
        'Content-Type': 'application/json; charset=UTF-8',
        if (api.accessToken != null && api.accessToken!.isNotEmpty)
          'Authorization': 'Bearer ${api.accessToken}',
      };

  Map<String, dynamic> _decode(http.Response resp) {
    final text = utf8.decode(resp.bodyBytes);
    if (text.trim().isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(text);
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{'data': decoded};
  }

  Never _throwHttpError(http.Response resp, String fallback) {
    final body = _decode(resp);
    final msg = body['message']?.toString().trim();
    throw Exception((msg != null && msg.isNotEmpty) ? msg : fallback);
  }

  Future<HealthOverviewData> getHealthOverview() async {
    if (!api.isConfigured) {
      return _buildDemoOverview(null);
    }
    final resp = await _client
        .get(Uri.parse('${api.baseUrl}/api/nutrition/health-profile'), headers: _headers())
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể tải hồ sơ sức khỏe.');
    }
    return HealthOverviewData.fromJson(_decode(resp));
  }

  Future<HealthOverviewData> saveHealthProfile({
    required int age,
    required String gender,
    required double heightCm,
    required double weightKg,
    required String activityLevel,
    required String weightGoal,
    double? targetWeightKg,
    required List<String> dietModes,
    required List<String> allergies,
    required List<String> dislikes,
    bool pregnantOrMedicalCondition = false,
    String? healthNote,
  }) async {
    if (!api.isConfigured) {
      if ((age < 18 || pregnantOrMedicalCondition) && weightGoal == 'giam_can') {
        throw Exception(
          'Không tự động áp dụng mục tiêu giảm cân cho trẻ dưới 18 tuổi, phụ nữ mang thai hoặc người có bệnh lý đặc biệt.',
        );
      }
      final bmi = BmiEvaluation.compute(weightKg: weightKg, heightCm: heightCm, age: age);
      _demoProfile = HealthProfileData(
        accountId: 'demo-user',
        age: age,
        gender: gender,
        genderLabel: _labelOf(kHealthGenders, gender, 'Khác'),
        heightCm: heightCm,
        weightKg: weightKg,
        activityLevel: activityLevel,
        activityLevelLabel: _labelOf(kActivityLevels, activityLevel, 'Ít vận động'),
        weightGoal: weightGoal,
        weightGoalLabel: _labelOf(kWeightGoals, weightGoal, 'Duy trì cân nặng'),
        targetWeightKg: targetWeightKg,
        dietModes: dietModes.isEmpty ? const ['can_bang'] : List<String>.from(dietModes),
        allergies: List<String>.from(allergies),
        dislikes: List<String>.from(dislikes),
        pregnantOrMedicalCondition: pregnantOrMedicalCondition,
        healthNote: healthNote,
        updatedAt: DateTime.now(),
      );
      final today = DateTime.now();
      final todayKey = _formatDate(today);
      final idx = _demoHistory.lastIndexWhere((e) => _formatDate(e.recordedDate) == todayKey);
      final entry = WeightHistoryEntry(
        id: idx >= 0 ? _demoHistory[idx].id : 'demo-w-${DateTime.now().millisecondsSinceEpoch}',
        recordedDate: DateTime(today.year, today.month, today.day),
        weightKg: weightKg,
        heightCm: heightCm,
        bmi: bmi.bmi,
        note: idx >= 0 ? 'Cập nhật từ hồ sơ sức khỏe' : 'Khởi tạo hồ sơ sức khỏe',
        createdAt: DateTime.now(),
      );
      if (idx >= 0) {
        _demoHistory[idx] = entry;
      } else {
        _demoHistory.add(entry);
      }
      return _buildDemoOverview('Đã lưu hồ sơ sức khỏe (Chế độ Demo).');
    }

    final payload = <String, dynamic>{
      'age': age,
      'gender': gender,
      'heightCm': heightCm,
      'weightKg': weightKg,
      'activityLevel': activityLevel,
      'weightGoal': weightGoal,
      'targetWeightKg': targetWeightKg,
      'dietModes': dietModes,
      'allergies': allergies,
      'dislikes': dislikes,
      'pregnantOrMedicalCondition': pregnantOrMedicalCondition,
      'healthNote': healthNote,
    };
    final resp = await _client
        .put(
          Uri.parse('${api.baseUrl}/api/nutrition/health-profile'),
          headers: _headers(),
          body: jsonEncode(payload),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể lưu hồ sơ sức khỏe.');
    }
    return HealthOverviewData.fromJson(_decode(resp));
  }

  Future<BmiEvaluation> calculateBmi({
    required int age,
    required double heightCm,
    required double weightKg,
  }) async {
    if (!api.isConfigured) {
      return BmiEvaluation.compute(weightKg: weightKg, heightCm: heightCm, age: age);
    }
    final resp = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/nutrition/bmi/calculate'),
          headers: _headers(),
          body: jsonEncode({
            'age': age,
            'heightCm': heightCm,
            'weightKg': weightKg,
          }),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể tính chỉ số BMI.');
    }
    return BmiEvaluation.fromJson(_decode(resp));
  }

  Future<HealthOverviewData> addWeightEntry({
    required double weightKg,
    double? heightCm,
    DateTime? recordedDate,
    String? note,
  }) async {
    if (!api.isConfigured) {
      if (weightKg <= 0 || weightKg > 400) {
        throw Exception('Cân nặng phải lớn hơn 0 kg.');
      }
      final date = recordedDate ?? DateTime.now();
      final effectiveH = heightCm ?? _demoProfile?.heightCm;
      final bmiVal = effectiveH != null
          ? ((weightKg / ((effectiveH / 100) * (effectiveH / 100))) * 10).round() / 10.0
          : null;
      _demoHistory.add(
        WeightHistoryEntry(
          id: 'demo-w-${DateTime.now().microsecondsSinceEpoch}',
          recordedDate: DateTime(date.year, date.month, date.day),
          weightKg: weightKg,
          heightCm: effectiveH,
          bmi: bmiVal,
          note: (note == null || note.trim().isEmpty) ? null : note.trim(),
          createdAt: DateTime.now(),
        ),
      );
      _demoHistory.sort((a, b) => a.recordedDate.compareTo(b.recordedDate));
      if (_demoProfile != null && _demoHistory.isNotEmpty) {
        final latest = _demoHistory.last;
        _demoProfile = HealthProfileData(
          accountId: _demoProfile!.accountId,
          age: _demoProfile!.age,
          gender: _demoProfile!.gender,
          genderLabel: _demoProfile!.genderLabel,
          heightCm: latest.heightCm ?? _demoProfile!.heightCm,
          weightKg: latest.weightKg,
          activityLevel: _demoProfile!.activityLevel,
          activityLevelLabel: _demoProfile!.activityLevelLabel,
          weightGoal: _demoProfile!.weightGoal,
          weightGoalLabel: _demoProfile!.weightGoalLabel,
          targetWeightKg: _demoProfile!.targetWeightKg,
          dietModes: _demoProfile!.dietModes,
          allergies: _demoProfile!.allergies,
          dislikes: _demoProfile!.dislikes,
          pregnantOrMedicalCondition: _demoProfile!.pregnantOrMedicalCondition,
          healthNote: _demoProfile!.healthNote,
          updatedAt: DateTime.now(),
        );
      }
      return _buildDemoOverview('Đã ghi nhận mốc cân nặng mới (Chế độ Demo).');
    }

    final payload = <String, dynamic>{
      'weightKg': weightKg,
      if (heightCm != null) 'heightCm': heightCm,
      if (recordedDate != null) 'recordedDate': _formatDate(recordedDate),
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    };
    final resp = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/nutrition/weight-history'),
          headers: _headers(),
          body: jsonEncode(payload),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể ghi nhận cân nặng.');
    }
    return HealthOverviewData.fromJson(_decode(resp));
  }

  Future<HealthOverviewData> deleteWeightEntry(String entryId) async {
    if (!api.isConfigured) {
      _demoHistory.removeWhere((e) => e.id == entryId);
      return _buildDemoOverview('Đã xóa mốc cân nặng.');
    }
    final resp = await _client
        .delete(
          Uri.parse('${api.baseUrl}/api/nutrition/weight-history/$entryId'),
          headers: _headers(),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể xóa mốc cân nặng.');
    }
    return HealthOverviewData.fromJson(_decode(resp));
  }

  HealthOverviewData _buildDemoOverview(String? message) {
    final sorted = List<WeightHistoryEntry>.from(_demoHistory)
      ..sort((a, b) => a.recordedDate.compareTo(b.recordedDate));
    final withDeltas = <WeightHistoryEntry>[];
    double? prev;
    for (final e in sorted) {
      final delta = prev == null ? null : ((e.weightKg - prev) * 10).round() / 10.0;
      prev = e.weightKg;
      withDeltas.add(WeightHistoryEntry(
        id: e.id,
        recordedDate: e.recordedDate,
        weightKg: e.weightKg,
        heightCm: e.heightCm,
        bmi: e.bmi,
        deltaFromPreviousKg: delta,
        note: e.note,
        createdAt: e.createdAt,
      ));
    }
    WeightSummary summary = WeightSummary.empty;
    if (withDeltas.isNotEmpty) {
      final start = withDeltas.first.weightKg;
      final latest = withDeltas.last.weightKg;
      final minW = withDeltas.map((e) => e.weightKg).reduce((a, b) => a < b ? a : b);
      final maxW = withDeltas.map((e) => e.weightKg).reduce((a, b) => a > b ? a : b);
      summary = WeightSummary(
        totalEntries: withDeltas.length,
        startWeightKg: start,
        latestWeightKg: latest,
        totalChangeKg: ((latest - start) * 10).round() / 10.0,
        minWeightKg: minW,
        maxWeightKg: maxW,
      );
    }
    final p = _demoProfile;
    final bmi = p == null
        ? null
        : BmiEvaluation.compute(weightKg: p.weightKg, heightCm: p.heightCm, age: p.age);
    return HealthOverviewData(
      configured: p != null,
      profile: p,
      bmi: bmi,
      weightHistory: withDeltas,
      weightSummary: summary,
      message: message,
    );
  }

  static String _formatDate(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  static String _labelOf(List<HealthOptionItem> items, String key, String fallback) {
    for (final i in items) {
      if (i.key == key) return i.label;
    }
    return fallback;
  }

  // ═══════════════════════════════════════════════════════════════════
  // TRA CỨU THỰC PHẨM CHUẨN USDA, DINH DƯỠNG CÔNG THỨC, HOÀN THÀNH NẤU & NHẬT KÝ
  // ═══════════════════════════════════════════════════════════════════

  Future<List<NutritionFoodItem>> searchFoods(String query, {String? cookingState, int limit = 20}) async {
    if (!api.isConfigured) {
      final q = query.toLowerCase().trim();
      return LocalUsdaNutritionHelper.catalog.where((f) {
        if (cookingState != null && cookingState.isNotEmpty && f.cookingState != cookingState) {
          return false;
        }
        return q.isEmpty || f.nameVi.toLowerCase().contains(q) || f.foodGroup.toLowerCase().contains(q);
      }).take(limit).toList();
    }

    final uri = Uri.parse('${api.baseUrl}/api/nutrition/foods/search').replace(
      queryParameters: {
        'q': query,
        if (cookingState != null && cookingState.isNotEmpty) 'state': cookingState,
        'limit': '$limit',
      },
    );
    final resp = await _client.get(uri, headers: _headers()).timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không tìm được dữ liệu thực phẩm.');
    final body = _decode(resp);
    return ((body['foods'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(NutritionFoodItem.fromJson)
        .toList();
  }

  Future<RecipeNutritionSummary> getRecipeNutrition({
    required String recipeId,
    required String recipeName,
    required int servings,
    required List<Map<String, dynamic>> ingredientsPayload,
  }) async {
    final isUuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(recipeId);

    if (api.isConfigured) {
      final resp = await _client
          .post(
            Uri.parse('${api.baseUrl}/api/nutrition/recipes/calculate'),
            headers: _headers(),
            body: jsonEncode({
              if (isUuid) 'recipeId': recipeId,
              'recipeName': recipeName,
              'servings': servings,
              'ingredients': ingredientsPayload,
            }),
          )
          .timeout(_timeout);
      if (resp.statusCode >= 400) {
        _throwHttpError(resp, 'Không thể tính dinh dưỡng cho công thức.');
      }
      return RecipeNutritionSummary.fromJson(_decode(resp));
    }

    return calculateOfflineRecipeNutrition(
      recipeId: recipeId,
      recipeName: recipeName,
      servings: servings,
      ingredientsPayload: ingredientsPayload,
    );
  }

  static RecipeNutritionSummary calculateOfflineRecipeNutrition({
    String? recipeId,
    required String recipeName,
    required int servings,
    required List<Map<String, dynamic>> ingredientsPayload,
  }) {
    final breakdowns = <IngredientNutritionBreakdown>[];
    MacroValues total = MacroValues.zero;
    double totalGrams = 0;
    int matched = 0;
    final missing = <String>[];

    for (final raw in ingredientsPayload) {
      final name = raw['name']?.toString() ?? '';
      final qty = (raw['quantity'] as num?)?.toDouble() ?? 1.0;
      final unit = raw['unit']?.toString() ?? 'g';
      final state = raw['cookingState']?.toString();
      final explicitW = (raw['weightGrams'] as num?)?.toDouble();

      final food = LocalUsdaNutritionHelper.match(name, preferredState: state);
      final w = (explicitW != null && explicitW > 0)
          ? explicitW
          : LocalUsdaNutritionHelper.estimateGrams(qty, unit, food);
      totalGrams += w;

      if (food == null) {
        missing.add(name);
        breakdowns.add(IngredientNutritionBreakdown(
          ingredientName: name,
          amount: qty,
          unit: unit,
          weightGrams: w,
          weightEstimatedFromUnit: explicitW == null,
          hasNutritionData: false,
          cookingState: state ?? 'song',
          cookingStateLabel: state == 'chin' ? 'Đã chế biến' : 'Nguyên liệu sống',
          notice: 'Chưa có dữ liệu dinh dưỡng chuẩn cho nguyên liệu này.',
        ));
      } else {
        matched++;
        final itemTotal = food.per100g.scale(w / 100.0);
        total = total + itemTotal;
        breakdowns.add(IngredientNutritionBreakdown(
          ingredientName: name,
          amount: qty,
          unit: unit,
          weightGrams: w,
          weightEstimatedFromUnit: explicitW == null,
          hasNutritionData: true,
          foodId: food.id,
          matchedFoodName: food.nameVi,
          foodGroup: food.foodGroup,
          cookingState: food.cookingState,
          cookingStateLabel: food.cookingStateLabel,
          dataSource: food.dataSource,
          per100g: food.per100g,
          total: itemTotal,
        ));
      }
    }
    final safeServings = servings > 0 ? servings : 1;
    return RecipeNutritionSummary(
      recipeId: recipeId,
      recipeName: recipeName,
      servings: safeServings,
      matchedIngredientCount: matched,
      totalIngredientCount: breakdowns.length,
      missingIngredients: missing,
      totalWeightGrams: ((totalGrams * 10).round()) / 10.0,
      total: total,
      perServing: total.scale(1.0 / safeServings),
      ingredients: breakdowns,
      disclaimer:
          'Số liệu dinh dưỡng tham khảo theo USDA FoodData Central (phân biệt sống/chín). Lượng dầu, đường, muối thực tế có thể thay đổi tùy khẩu vị.',
    );
  }

  Future<({CompleteCookingResult result, List<dynamic>? rawFridgeItems})> completeCooking({
    required String cookingSessionId,
    required String recipeId,
    required String recipeName,
    required int cookedServings,
    required double eatenServings,
    required String mealType,
    required bool deductFridge,
    required bool saveToDiary,
    String? note,
    List<Map<String, dynamic>>? customIngredients,
    Future<void> Function()? offlineDeductCallback,
  }) async {
    final isUuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(recipeId);

    if (api.isConfigured) {
      final resp = await _client
          .post(
            Uri.parse('${api.baseUrl}/api/nutrition/cooking/complete'),
            headers: _headers(),
            body: jsonEncode({
              'cookingSessionId': cookingSessionId,
              if (isUuid) 'recipeId': recipeId,
              'recipeName': recipeName,
              'cookedServings': cookedServings,
              'eatenServings': eatenServings,
              'mealType': mealType,
              'mealDate': _formatDate(DateTime.now()),
              'deductFridge': deductFridge,
              'saveToDiary': saveToDiary,
              if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
              if (customIngredients != null && customIngredients.isNotEmpty)
                'customIngredients': customIngredients,
            }),
          )
          .timeout(_timeout);
      if (resp.statusCode >= 400) {
        _throwHttpError(resp, 'Không thể hoàn tất cập nhật dinh dưỡng & tủ lạnh.');
      }
      final body = _decode(resp);
      return (
        result: CompleteCookingResult.fromJson(body),
        rawFridgeItems: body['fridgeItems'] as List<dynamic>?,
      );
    }

    // Chế độ Demo/Offline có chống trùng lặp theo cookingSessionId
    final summary = calculateOfflineRecipeNutrition(
      recipeId: recipeId,
      recipeName: recipeName,
      servings: cookedServings,
      ingredientsPayload: customIngredients ?? const [],
    );
    final eatenMacro = summary.perServing.scale(eatenServings);
    final eatenGrams = ((summary.totalWeightGrams / (cookedServings > 0 ? cookedServings : 1)) * eatenServings * 10).round() / 10.0;

    bool fridgeDeducted = false;
    bool alreadyDeducted = false;
    if (deductFridge) {
      if (_demoDeductedSessions.contains(cookingSessionId)) {
        alreadyDeducted = true;
      } else {
        _demoDeductedSessions.add(cookingSessionId);
        if (offlineDeductCallback != null) await offlineDeductCallback();
        fridgeDeducted = true;
      }
    }

    bool diarySaved = false;
    bool alreadySavedToDiary = false;
    FoodDiaryEntry? entry;
    if (saveToDiary) {
      final existing = _demoDiary.cast<FoodDiaryEntry?>().firstWhere(
            (e) => e?.cookingSessionId == cookingSessionId,
            orElse: () => null,
          );
      if (existing != null) {
        alreadySavedToDiary = true;
        entry = existing;
      } else {
        entry = FoodDiaryEntry(
          id: 'diary-${DateTime.now().millisecondsSinceEpoch}',
          mealDate: DateTime.now(),
          mealType: mealType,
          mealLabel: mealLabelOf(mealType),
          dishName: recipeName,
          source: 'recipe_cooking',
          recipeId: recipeId,
          cookingSessionId: cookingSessionId,
          servingMultiplier: eatenServings,
          weightGrams: eatenGrams,
          nutrition: eatenMacro,
          note: note,
        );
        _demoDiary.add(entry);
        diarySaved = true;
      }
    }

    final parts = <String>[];
    if (deductFridge) {
      parts.add(alreadyDeducted
          ? 'Nguyên liệu tủ lạnh đã trừ trước đó (không trừ trùng).'
          : 'Đã tự động trừ nguyên liệu trong tủ lạnh.');
    }
    if (saveToDiary) {
      parts.add(alreadySavedToDiary
          ? 'Món ăn đã được lưu nhật ký trước đó (không lưu trùng).'
          : 'Đã lưu ${eatenMacro.calories.round()} kcal vào Nhật ký dinh dưỡng.');
    }

    return (
      result: CompleteCookingResult(
        cookingSessionId: cookingSessionId,
        recipeNutrition: summary,
        eatenServings: eatenServings,
        eatenWeightGrams: eatenGrams,
        eatenNutrition: eatenMacro,
        fridgeDeducted: fridgeDeducted,
        alreadyDeducted: alreadyDeducted,
        diarySaved: diarySaved,
        alreadySavedToDiary: alreadySavedToDiary,
        diaryEntry: entry,
        message: parts.isEmpty ? 'Đã hoàn thành món "$recipeName".' : parts.join(' '),
      ),
      rawFridgeItems: null,
    );
  }

  Future<DailyFoodDiary> getDailyDiary({DateTime? date}) async {
    final target = date ?? DateTime.now();
    if (!api.isConfigured) {
      final list = _demoDiary
          .where((e) =>
              e.mealDate.year == target.year &&
              e.mealDate.month == target.month &&
              e.mealDate.day == target.day)
          .toList();
      MacroValues totals = MacroValues.zero;
      for (final e in list) {
        totals = totals + e.nutrition;
      }
      return DailyFoodDiary(
        date: target,
        totals: totals,
        goal: const DailyNutritionGoal(
          guidanceNote: 'Mức tham khảo 2.000 kcal/ngày (Chế độ Demo).',
        ),
        entries: list,
      );
    }

    final uri = Uri.parse('${api.baseUrl}/api/nutrition/diary').replace(
      queryParameters: {'date': _formatDate(target)},
    );
    final resp = await _client.get(uri, headers: _headers()).timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không tải được nhật ký dinh dưỡng.');
    return DailyFoodDiary.fromJson(_decode(resp));
  }

  Future<void> deleteDiaryEntry(String entryId) async {
    if (!api.isConfigured) {
      _demoDiary.removeWhere((e) => e.id == entryId);
      return;
    }
    final resp = await _client
        .delete(Uri.parse('${api.baseUrl}/api/nutrition/diary/$entryId'), headers: _headers())
        .timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không thể xóa mục nhật ký.');
  }

  Future<FoodDiaryEntry> addManualDiaryEntry({
    required DateTime mealDate,
    required String mealType,
    required String dishName,
    required double servingMultiplier,
    required double weightGrams,
    required MacroValues nutrition,
    String? note,
  }) async {
    if (!api.isConfigured) {
      final entry = FoodDiaryEntry(
        id: 'diary-${DateTime.now().millisecondsSinceEpoch}',
        mealDate: mealDate,
        mealType: mealType,
        mealLabel: mealLabelOf(mealType),
        dishName: dishName,
        source: 'manual',
        servingMultiplier: servingMultiplier,
        weightGrams: weightGrams,
        nutrition: nutrition,
        note: note,
      );
      _demoDiary.add(entry);
      return entry;
    }
    final resp = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/nutrition/diary'),
          headers: _headers(),
          body: jsonEncode({
            'mealDate': _formatDate(mealDate),
            'mealType': mealType,
            'dishName': dishName,
            'source': 'manual',
            'servingMultiplier': servingMultiplier,
            'weightGrams': weightGrams,
            'nutrition': nutrition.toJson(),
            if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          }),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không thể thêm vào nhật ký dinh dưỡng.');
    final body = _decode(resp);
    return FoodDiaryEntry.fromJson(body['entry'] as Map<String, dynamic>);
  }

  static String mealLabelOf(String key) => switch (key) {
        'sang' => 'Bữa sáng',
        'trua' => 'Bữa trưa',
        'toi' => 'Bữa tối',
        _ => 'Bữa phụ',
      };
}
