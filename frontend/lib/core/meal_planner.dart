import 'dart:math';

import '../models/app_models.dart';
import 'kitchen_formatter.dart';

/// Các bữa trong ngày của thực đơn tuần (3 bữa chính + bữa phụ tùy chọn).
enum MealSlot { breakfast, lunch, dinner, snack }

extension MealSlotInfo on MealSlot {
  static const List<MealSlot> mainSlots = [
    MealSlot.breakfast,
    MealSlot.lunch,
    MealSlot.dinner,
  ];

  String get label => switch (this) {
        MealSlot.breakfast => 'Bữa sáng',
        MealSlot.lunch => 'Bữa trưa',
        MealSlot.dinner => 'Bữa tối',
        MealSlot.snack => 'Bữa phụ',
      };

  String get apiCode => switch (this) {
        MealSlot.breakfast => 'sang',
        MealSlot.lunch => 'trua',
        MealSlot.dinner => 'toi',
        MealSlot.snack => 'phu',
      };

  /// Tỷ trọng ngân sách mỗi ngày dành cho bữa này.
  double get budgetShare => switch (this) {
        MealSlot.breakfast => 0.2,
        MealSlot.lunch => 0.4,
        MealSlot.dinner => 0.4,
        MealSlot.snack => 0.15,
      };

  /// Công thức có danh mục này được ưu tiên vào bữa tương ứng.
  bool matchesCategory(String category) {
    final c = category.toLowerCase();
    return switch (this) {
      MealSlot.breakfast => c.contains('sáng'),
      MealSlot.lunch => c.contains('trưa') || c.contains('chay'),
      MealSlot.dinner => c.contains('tối') || c.contains('chay'),
      MealSlot.snack => c.contains('phụ') || c.contains('nhẹ') || c.contains('chay'),
    };
  }

  static MealSlot fromCode(String raw) {
    final m = raw.toLowerCase().trim();
    return switch (m) {
      'sang' || 'breakfast' || 'bữa sáng' => MealSlot.breakfast,
      'toi' || 'dinner' || 'bữa tối' => MealSlot.dinner,
      'phu' || 'snack' || 'bữa phụ' => MealSlot.snack,
      _ => MealSlot.lunch,
    };
  }
}

class PlannedMeal {
  PlannedMeal({
    required this.day,
    required this.slot,
    required this.recipe,
    required this.cost,
    this.fridgeMatches = const [],
    this.slotId,
    this.estimatedCalories,
    this.difficulty,
    this.aiGenerated = false,
  });

  final int day;
  final MealSlot slot;
  final Recipe recipe;

  /// Chi phí dự tính cho số thành viên đã chọn.
  final int cost;

  /// Nguyên liệu của món đang có sẵn trong tủ lạnh.
  final List<String> fridgeMatches;
  final String? slotId;
  final double? estimatedCalories;
  final String? difficulty;
  final bool aiGenerated;

  PlannedMeal copyWith({
    int? day,
    MealSlot? slot,
    Recipe? recipe,
    int? cost,
    List<String>? fridgeMatches,
    String? slotId,
    double? estimatedCalories,
    String? difficulty,
    bool? aiGenerated,
  }) =>
      PlannedMeal(
        day: day ?? this.day,
        slot: slot ?? this.slot,
        recipe: recipe ?? this.recipe,
        cost: cost ?? this.cost,
        fridgeMatches: fridgeMatches ?? this.fridgeMatches,
        slotId: slotId ?? this.slotId,
        estimatedCalories: estimatedCalories ?? this.estimatedCalories,
        difficulty: difficulty ?? this.difficulty,
        aiGenerated: aiGenerated ?? this.aiGenerated,
      );

  Map<String, dynamic> toJson() => {
        if (slotId != null) 'slotId': slotId,
        'day': day,
        'slot': slot.name,
        'recipeId': recipe.id,
        'recipe': recipe.toJson(),
        'cost': cost,
        'fridgeMatches': fridgeMatches,
        if (estimatedCalories != null) 'estimatedCalories': estimatedCalories,
        if (difficulty != null) 'difficulty': difficulty,
        'aiGenerated': aiGenerated,
      };
}

class MealPlanResult {
  MealPlanResult({
    required this.days,
    required this.budget,
    required this.members,
    this.maxMinutes,
    this.preferFridge = true,
    this.budgetSaver = false,
    this.notes = const [],
    this.id,
    this.label,
    this.weekStartDate,
    this.isDraft = false,
  });

  final String? id;
  final String? label;
  final String? weekStartDate;
  final bool isDraft;

  /// `days[d]` = danh sách các bữa (sáng/trưa/tối/phụ) của ngày `d` (0 = Thứ 2).
  final List<List<PlannedMeal>> days;
  final int budget;
  final int members;
  final int? maxMinutes;
  final bool preferFridge;
  final bool budgetSaver;
  final List<String> notes;

  Iterable<PlannedMeal> get allMeals => days.expand((d) => d);

  int get totalCost => allMeals.fold(0, (sum, m) => sum + m.cost);

  int dayCost(int day) => (day >= 0 && day < days.length)
      ? days[day].fold(0, (sum, m) => sum + m.cost)
      : 0;

  int get distinctRecipeCount => allMeals.map((m) => m.recipe.id).toSet().length;

  int get plannedDayCount => days.where((d) => d.isNotEmpty).length;

  bool get overBudget => budget > 0 && totalCost > budget;

  List<Recipe> get uniqueRecipes {
    final seen = <String>{};
    return [
      for (final m in allMeals)
        if (seen.add(m.recipe.id)) m.recipe,
    ];
  }

  MealPlanResult copyWith({
    String? id,
    String? label,
    String? weekStartDate,
    bool? isDraft,
    List<List<PlannedMeal>>? days,
    int? budget,
    int? members,
    int? maxMinutes,
    bool? preferFridge,
    bool? budgetSaver,
    List<String>? notes,
  }) =>
      MealPlanResult(
        id: id ?? this.id,
        label: label ?? this.label,
        weekStartDate: weekStartDate ?? this.weekStartDate,
        isDraft: isDraft ?? this.isDraft,
        days: days ?? [for (final d in this.days) List<PlannedMeal>.from(d)],
        budget: budget ?? this.budget,
        members: members ?? this.members,
        maxMinutes: maxMinutes ?? this.maxMinutes,
        preferFridge: preferFridge ?? this.preferFridge,
        budgetSaver: budgetSaver ?? this.budgetSaver,
        notes: notes ?? List<String>.from(this.notes),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        if (label != null) 'label': label,
        if (weekStartDate != null) 'weekStartDate': weekStartDate,
        'budget': budget,
        'members': members,
        if (maxMinutes != null) 'maxMinutes': maxMinutes,
        'preferFridge': preferFridge,
        'budgetSaver': budgetSaver,
        'notes': notes,
        'days': [
          for (final dayList in days) [for (final m in dayList) m.toJson()],
        ],
      };

  static MealPlanResult? fromJson(
    Map<String, dynamic> json, {
    List<Recipe> catalogRecipes = const [],
  }) {
    final byId = {for (final r in catalogRecipes) r.id: r};
    final rawDays = json['days'];
    final days = <List<PlannedMeal>>[];
    if (rawDays is List) {
      for (var dIdx = 0; dIdx < rawDays.length; dIdx++) {
        final rawDay = rawDays[dIdx];
        final list = <PlannedMeal>[];
        if (rawDay is List) {
          for (final rawSlot in rawDay) {
            if (rawSlot is! Map) continue;
            final slotMap = Map<String, dynamic>.from(rawSlot);
            final slotName = slotMap['slot']?.toString() ?? 'lunch';
            final slot = MealSlot.values.firstWhere(
              (s) => s.name == slotName || s.label.toLowerCase() == slotName.toLowerCase(),
              orElse: () => MealSlot.lunch,
            );
            final rId = slotMap['recipeId']?.toString() ??
                (slotMap['recipe'] is Map ? (slotMap['recipe'] as Map)['id']?.toString() : null) ??
                '';
            Recipe? recipe = byId[rId];
            if (recipe == null && slotMap['recipe'] is Map) {
              recipe = Recipe.fromJson(Map<String, dynamic>.from(slotMap['recipe'] as Map));
            }
            if (recipe == null) continue;
            list.add(PlannedMeal(
              slotId: slotMap['slotId']?.toString(),
              day: (slotMap['day'] as num?)?.toInt() ?? dIdx,
              slot: slot,
              recipe: recipe,
              cost: (slotMap['cost'] as num?)?.toInt() ??
                  recipe.costForServings((json['members'] as num?)?.toInt() ?? 2),
              fridgeMatches: (slotMap['fridgeMatches'] as List<dynamic>? ?? [])
                  .map((e) => e.toString())
                  .toList(),
              estimatedCalories: (slotMap['estimatedCalories'] as num?)?.toDouble(),
              difficulty: slotMap['difficulty']?.toString(),
              aiGenerated: slotMap['aiGenerated'] == true,
            ));
          }
        }
        days.add(list);
      }
    }
    if (days.isEmpty) return null;
    while (days.length < 7) {
      days.add(<PlannedMeal>[]);
    }
    return MealPlanResult(
      id: json['id']?.toString(),
      label: json['label']?.toString(),
      weekStartDate: json['weekStartDate']?.toString(),
      days: days.take(7).toList(),
      budget: (json['budget'] as num?)?.toInt() ?? 500000,
      members: (json['members'] as num?)?.toInt() ?? 2,
      maxMinutes: (json['maxMinutes'] as num?)?.toInt(),
      preferFridge: json['preferFridge'] != false,
      budgetSaver: json['budgetSaver'] == true,
      notes: (json['notes'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
    );
  }

  static PlannedMeal plannedMealFromRemoteSlot(
    Map<String, dynamic> row, {
    List<Recipe> catalogRecipes = const [],
    int members = 2,
  }) {
    final byId = {for (final r in catalogRecipes) r.id: r};
    final byName = {
      for (final r in catalogRecipes) KitchenFormatter.normalizeAscii(r.name): r,
    };
    final dayOrder = ((row['dayOrder'] as num?)?.toInt() ?? 0).clamp(0, 6);
    final mealType = (row['mealType']?.toString() ?? 'trua').toLowerCase().trim();
    final slot = MealSlotInfo.fromCode(mealType);
    final rId = row['recipeId']?.toString() ?? '';
    final dishName = row['dishName']?.toString().trim() ?? 'Món ăn SmartCook';
    Recipe? recipe = byId[rId] ?? byName[KitchenFormatter.normalizeAscii(dishName)];
    if (recipe == null) {
      final rawIngs = (row['ingredients'] as List<dynamic>? ?? []).map((i) {
        if (i is Map) {
          return RecipeIngredient(
            (i['name'] ?? '').toString(),
            (i['amount'] as num?)?.toDouble() ?? 1,
            (i['unit'] ?? 'phần').toString(),
          );
        }
        return RecipeIngredient(i.toString(), 1, 'phần');
      }).toList();
      final rawSteps = (row['steps'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
      recipe = Recipe(
        id: rId.isNotEmpty ? rId : 'ai-$dayOrder-$mealType',
        name: dishName,
        category: slot.label,
        minutes: (row['minutes'] as num?)?.toInt() ?? 20,
        difficulty: row['difficulty']?.toString() ?? 'Vừa',
        cost: (row['cost'] as num?)?.toInt() ?? 0,
        servings: (row['servings'] as num?)?.toInt() ?? members,
        description: row['aiGenerated'] == true ? 'Món ăn do SmartCook AI đề xuất.' : '',
        imageUrl: row['imageUrl']?.toString(),
        thumbnailUrl: row['thumbnailUrl']?.toString(),
        imageType: row['imageType']?.toString(),
        verificationStatus: row['verificationStatus']?.toString(),
        isAiGeneratedImage: row['isAiGeneratedImage'] == true,
        ingredients: rawIngs,
        steps: rawSteps.isEmpty ? ['Sơ chế nguyên liệu và chế biến vừa ăn.'] : rawSteps,
      );
    }
    return PlannedMeal(
      slotId: row['id']?.toString(),
      day: dayOrder,
      slot: slot,
      recipe: recipe,
      cost: (row['cost'] as num?)?.toInt() ?? recipe.costForServings(members),
      fridgeMatches: (row['fridgeMatches'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      estimatedCalories: (row['estimatedCalories'] as num?)?.toDouble(),
      difficulty: row['difficulty']?.toString() ?? recipe.difficulty,
      aiGenerated: row['aiGenerated'] == true || rId.isEmpty,
    );
  }

  /// Chuyển đổi dữ liệu DTO từ `GET /api/meal-plans/active` hoặc AI Preview thành `MealPlanResult`.
  static MealPlanResult? fromRemoteDto(
    Map<String, dynamic> dto, {
    List<Recipe> catalogRecipes = const [],
    bool isDraft = false,
  }) {
    final rawSlots = dto['slots'];
    if (rawSlots is! List || rawSlots.isEmpty) return null;
    final members = (dto['members'] as num?)?.toInt() ?? 2;
    final daysCount = ((dto['daysCount'] as num?)?.toInt() ?? 7).clamp(1, 7);
    final days = List.generate(7, (_) => <PlannedMeal>[]);

    for (final raw in rawSlots) {
      if (raw is! Map) continue;
      final row = Map<String, dynamic>.from(raw);
      final pm = plannedMealFromRemoteSlot(row, catalogRecipes: catalogRecipes, members: members);
      days[pm.day].add(pm);
    }

    if (days.take(daysCount).every((d) => d.isEmpty)) return null;
    return MealPlanResult(
      id: dto['id']?.toString(),
      label: dto['title']?.toString(),
      weekStartDate: dto['weekStartDate']?.toString(),
      isDraft: isDraft,
      days: days,
      budget: (dto['budget'] as num?)?.toInt() ?? 500000,
      members: members,
      maxMinutes: (dto['maxMinutes'] as num?)?.toInt(),
      preferFridge: dto['preferFridge'] != false,
      budgetSaver: dto['budgetSaver'] == true,
      notes: [
        if (dto['safetyNote'] != null && dto['safetyNote'].toString().trim().isNotEmpty)
          dto['safetyNote'].toString().trim(),
      ],
    );
  }
}

/// Bộ tạo thực đơn 7 ngày × 3 bữa: đa dạng món, bám ngân sách, thời gian nấu,
/// số thành viên và ưu tiên nguyên liệu đang có trong tủ lạnh.
class MealPlanner {
  static const int daysInWeek = 7;

  static MealPlanResult generate({
    required List<Recipe> recipes,
    required List<FridgeItem> fridge,
    required int budget,
    required int members,
    int? maxMinutes,
    bool preferFridge = true,
    bool budgetSaver = false,
    int? seed,
  }) {
    final effectiveSeed = seed ?? DateTime.now().microsecondsSinceEpoch;
    final rng = Random(effectiveSeed);
    final notes = <String>[];
    final eligible = recipes.where(_isPlannable).toList();
    if (eligible.isEmpty) {
      return MealPlanResult(
        days: List.generate(daysInWeek, (_) => <PlannedMeal>[]),
        budget: budget,
        members: members,
        maxMinutes: maxMinutes,
        preferFridge: preferFridge,
        budgetSaver: budgetSaver,
        notes: ['Chưa có công thức nào để lập thực đơn.'],
      );
    }

    final usage = <String, int>{};
    final lastUsedDay = <String, int>{};
    var chayCount = 0;
    final days = <List<PlannedMeal>>[];
    var relaxedTime = false;

    for (var day = 0; day < daysInWeek; day++) {
      final todays = <PlannedMeal>[];
      for (final slot in MealSlotInfo.mainSlots) {
        final pool = _poolFor(slot, eligible, maxMinutes);
        final candidates = pool.candidates;
        if (pool.relaxedTime) relaxedTime = true;
        final picked = _pickBest(
          candidates: candidates,
          slot: slot,
          day: day,
          todaysIds: todays.map((m) => m.recipe.id).toSet(),
          usage: usage,
          lastUsedDay: lastUsedDay,
          chayCount: chayCount,
          members: members,
          dailyBudget: budget / daysInWeek,
          fridge: fridge,
          preferFridge: preferFridge,
          budgetSaver: budgetSaver,
          rng: rng,
        );
        usage[picked.recipe.id] = (usage[picked.recipe.id] ?? 0) + 1;
        lastUsedDay[picked.recipe.id] = day;
        if (picked.recipe.category.toLowerCase().contains('chay')) chayCount++;
        todays.add(picked);
      }
      days.add(todays);
    }

    if (budgetSaver) {
      final standardPlan = generate(
        recipes: recipes,
        fridge: fridge,
        budget: budget,
        members: members,
        maxMinutes: maxMinutes,
        preferFridge: preferFridge,
        budgetSaver: false,
        seed: effectiveSeed,
      );
      final savings = standardPlan.totalCost - days.expand((d) => d).fold(0, (s, m) => s + m.cost);
      if (savings > 0) {
        notes.add('Chế độ tiết kiệm: giảm khoảng $savings đ so với thực đơn thường.');
      } else {
        notes.add('Chế độ tiết kiệm: đã ưu tiên tối đa các món chi phí thấp.');
      }
    }

    final result = MealPlanResult(
      days: days,
      budget: budget,
      members: members,
      maxMinutes: maxMinutes,
      preferFridge: preferFridge,
      budgetSaver: budgetSaver,
      notes: notes,
    );
    if (relaxedTime) {
      notes.add('Một số bữa có ít món nấu dưới ${maxMinutes ?? 0} phút nên đã mở rộng thời gian nấu.');
    }
    if (result.overBudget) {
      notes.add(
        'Thực đơn dự tính ${result.totalCost} đ, vượt ngân sách ${result.totalCost - budget} đ. '
        'Hãy tăng ngân sách hoặc giảm số thành viên.',
      );
    }
    return result;
  }

  /// Tạo lại thực đơn cho riêng 1 ngày [day] theo [dailyBudget] mà vẫn giữ nguyên các ngày khác.
  static List<PlannedMeal> generateSingleDay({
    required int day,
    required List<Recipe> recipes,
    required List<FridgeItem> fridge,
    required int dailyBudget,
    required int members,
    int? maxMinutes,
    bool preferFridge = true,
    bool budgetSaver = false,
    MealPlanResult? existingPlan,
    int? seed,
  }) {
    final effectiveSeed = seed ?? DateTime.now().microsecondsSinceEpoch;
    final rng = Random(effectiveSeed);
    final eligible = recipes.where(_isPlannable).toList();
    if (eligible.isEmpty) return <PlannedMeal>[];

    final usage = <String, int>{};
    final lastUsedDay = <String, int>{};
    var chayCount = 0;
    if (existingPlan != null) {
      for (var d = 0; d < existingPlan.days.length; d++) {
        if (d == day) continue;
        for (final m in existingPlan.days[d]) {
          usage[m.recipe.id] = (usage[m.recipe.id] ?? 0) + 1;
          lastUsedDay[m.recipe.id] = d;
          if (m.recipe.category.toLowerCase().contains('chay')) chayCount++;
        }
      }
    }

    final todays = <PlannedMeal>[];
    for (final slot in MealSlotInfo.mainSlots) {
      final pool = _poolFor(slot, eligible, maxMinutes);
      final picked = _pickBest(
        candidates: pool.candidates,
        slot: slot,
        day: day,
        todaysIds: todays.map((m) => m.recipe.id).toSet(),
        usage: usage,
        lastUsedDay: lastUsedDay,
        chayCount: chayCount,
        members: members,
        dailyBudget: dailyBudget.toDouble(),
        fridge: fridge,
        preferFridge: preferFridge,
        budgetSaver: budgetSaver,
        rng: rng,
      );
      usage[picked.recipe.id] = (usage[picked.recipe.id] ?? 0) + 1;
      lastUsedDay[picked.recipe.id] = day;
      if (picked.recipe.category.toLowerCase().contains('chay')) chayCount++;
      todays.add(picked);
    }
    return todays;
  }

  /// Đổi riêng một bữa sang món khác (không trùng món đang có trong ngày đó).
  static PlannedMeal? swap({
    required MealPlanResult plan,
    required int day,
    required int slotIndex,
    required List<Recipe> recipes,
    required List<FridgeItem> fridge,
    bool strictMaxMinutes = false,
    int? seed,
  }) {
    final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
    final current = plan.days[day][slotIndex];
    final slot = current.slot;
    final eligible = recipes.where(_isPlannable).toList();
    final poolRes = _poolFor(slot, eligible, plan.maxMinutes);
    var pool = poolRes.candidates
        .where((r) => r.id != current.recipe.id)
        .where((r) => !strictMaxMinutes || plan.maxMinutes == null || r.minutes <= plan.maxMinutes!)
        .toList();
    final todaysIds = <String>{
      for (var i = 0; i < plan.days[day].length; i++)
        if (i != slotIndex) plan.days[day][i].recipe.id,
    };
    final nonDupToday = pool.where((r) => !todaysIds.contains(r.id)).toList();
    if (nonDupToday.isNotEmpty) pool = nonDupToday;
    if (pool.isEmpty) return null;

    final usage = <String, int>{};
    final lastUsedDay = <String, int>{};
    var chayCount = 0;
    for (var d = 0; d < plan.days.length; d++) {
      for (var i = 0; i < plan.days[d].length; i++) {
        if (d == day && i == slotIndex) continue;
        final m = plan.days[d][i];
        usage[m.recipe.id] = (usage[m.recipe.id] ?? 0) + 1;
        lastUsedDay[m.recipe.id] = d;
        if (m.recipe.category.toLowerCase().contains('chay')) chayCount++;
      }
    }
    return _pickBest(
      candidates: pool,
      slot: slot,
      day: day,
      todaysIds: todaysIds,
      usage: usage,
      lastUsedDay: lastUsedDay,
      chayCount: chayCount,
      members: plan.members,
      dailyBudget: plan.budget / daysInWeek,
      fridge: fridge,
      preferFridge: plan.preferFridge,
      budgetSaver: plan.budgetSaver,
      rng: rng,
    ).copyWith(slotId: current.slotId);
  }

  static bool _isPlannable(Recipe r) {
    final c = r.category.toLowerCase();
    return !c.contains('tráng miệng') && !c.contains('đồ uống');
  }

  static ({List<Recipe> candidates, bool relaxedTime}) _poolFor(
    MealSlot slot,
    List<Recipe> eligible,
    int? maxMinutes,
  ) {
    bool fitsTime(Recipe r) => maxMinutes == null || r.minutes <= maxMinutes;

    var pool = eligible.where((r) => slot.matchesCategory(r.category) && fitsTime(r)).toList();
    if (pool.isNotEmpty) return (candidates: pool, relaxedTime: false);

    // Danh mục không khớp: dùng mọi món (trừ món sáng cho bữa trưa/tối) trong giới hạn thời gian.
    pool = eligible
        .where((r) => fitsTime(r) && (slot == MealSlot.breakfast || !MealSlot.breakfast.matchesCategory(r.category)))
        .toList();
    if (pool.isNotEmpty) return (candidates: pool, relaxedTime: false);

    // Vẫn không có món nào đủ nhanh: bỏ giới hạn thời gian cho bữa này.
    pool = eligible.where((r) => slot.matchesCategory(r.category)).toList();
    if (pool.isEmpty) pool = List<Recipe>.from(eligible);
    return (candidates: pool, relaxedTime: true);
  }

  static PlannedMeal _pickBest({
    required List<Recipe> candidates,
    required MealSlot slot,
    required int day,
    required Set<String> todaysIds,
    required Map<String, int> usage,
    required Map<String, int> lastUsedDay,
    required int chayCount,
    required int members,
    required double dailyBudget,
    required List<FridgeItem> fridge,
    required bool preferFridge,
    bool budgetSaver = false,
    required Random rng,
  }) {
    final idealCost = max(1.0, dailyBudget * slot.budgetShare);
    PlannedMeal? best;
    var bestScore = double.negativeInfinity;

    for (final recipe in candidates) {
      final cost = recipe.costForServings(members);
      final matches = preferFridge ? _fridgeMatches(recipe, fridge) : const <String>[];

      var score = 100.0;
      score -= 45.0 * (usage[recipe.id] ?? 0);
      if (todaysIds.contains(recipe.id)) score -= 200;
      final last = lastUsedDay[recipe.id];
      if (last != null && day - last <= 2) score -= 90;

      final knownCost = cost > 0;
      final effectiveCost = knownCost ? cost.toDouble() : idealCost;
      final ratio = effectiveCost / idealCost;
      final tightBudget = dailyBudget < 50000;
      if (budgetSaver) {
        if (!knownCost) {
          score -= 10.0;
        } else if (ratio > 0.85) {
          score -= min(110.0, (ratio - 0.85) * 90) +
              (tightBudget ? min(120.0, (ratio - 1) * 18.0) : 0.0);
        } else {
          score += min(45.0, (1 - ratio) * 45);
        }
        if (knownCost) {
          score += max(0.0, 35.0 - effectiveCost / 2500.0);
        }
      } else {
        if (ratio > 1) {
          score -= tightBudget
              ? min(220.0, (ratio - 1) * 20.0)
              : min(60.0, (ratio - 1) * 60);
        } else if (knownCost) {
          score += min(10.0, (1 - ratio) * 10);
        }
        if (tightBudget && knownCost) {
          score += max(0.0, 35.0 - effectiveCost / 2500.0);
        }
      }

      if (matches.isNotEmpty) {
        score += matches.length * 7.0;
        final expiringSoon = fridge.any(
          (f) => f.daysLeft >= 0 && f.daysLeft <= 3 && matches.any((m) => namesOverlap(m, f.name)),
        );
        if (expiringSoon) score += 12;
      }

      final isChay = recipe.category.toLowerCase().contains('chay');
      if (isChay) score -= 8.0 + (chayCount >= 3 ? 20.0 : 0.0);

      score += rng.nextDouble() * (tightBudget ? 4.0 : (budgetSaver ? 10 : 24));

      if (score > bestScore) {
        bestScore = score;
        best = PlannedMeal(
          day: day,
          slot: slot,
          recipe: recipe,
          cost: cost,
          fridgeMatches: matches,
        );
      }
    }
    return best!;
  }

  static List<String> _fridgeMatches(Recipe recipe, List<FridgeItem> fridge) {
    final found = <String>[];
    for (final ing in recipe.ingredients) {
      if (fridge.any((f) => !f.isExpired && !f.isSpoiled && namesOverlap(ing.name, f.name))) {
        found.add(ing.name);
      }
    }
    return found;
  }

  static bool namesOverlap(String a, String b) => KitchenFormatter.namesOverlap(a, b);

  static String _canonicalUnit(String unit) {
    final u = KitchenFormatter.normalizeAscii(unit);
    if (u == 'gram' || u == 'gr' || u == 'g') return 'g';
    if (u == 'lit' || u == 'l') return 'l';
    if (u == 'trai') return 'quả';
    return unit.trim();
  }

  static double? _convertUnit(double amount, String fromUnit, String toUnit) {
    final f = _canonicalUnit(fromUnit);
    final t = _canonicalUnit(toUnit);
    if (KitchenFormatter.normalizeAscii(f) == KitchenFormatter.normalizeAscii(t)) {
      return amount;
    }
    return KitchenFormatter.convertQuantity(amount, f, t);
  }

  static String classifyIngredientCategory(String name) {
    final n = KitchenFormatter.normalizeAscii(name);
    if (n.contains('tom') ||
        n.contains('muc') ||
        n.contains('cua') ||
        n.contains('ngheu') ||
        n.contains('ca hoi') ||
        n.contains('ca loc') ||
        n.contains('ca thu') ||
        n.contains('ca ngu') ||
        n.contains('ca basa') ||
        n.contains('ca dieu') ||
        n.contains('ca nuc') ||
        n.contains('hai san') ||
        n.contains('cha ca') ||
        n.startsWith('ca ') ||
        n == 'ca') {
      return 'Cá và hải sản';
    }
    if (n.contains('thit') ||
        n.contains('suon') ||
        n.contains('ba chi') ||
        n.contains('ga') ||
        n.contains('vit') ||
        n.contains('gio lua') ||
        n.contains('cha lua') ||
        n.contains('xuc xich')) {
      return 'Thịt';
    }
    if (n.contains('trung') ||
        n.contains('sua') ||
        n.contains('pho mai') ||
        n.contains('bo lat') ||
        n.contains('yaourt') ||
        n.contains('yogurt')) {
      return 'Trứng và sữa';
    }
    if (n.contains('gao') ||
        n.contains('bun') ||
        n.contains('pho') ||
        n.contains('banh mi') ||
        n.contains('mi ') ||
        n.contains('nui') ||
        n.contains('yen mach') ||
        n.contains('bot ') ||
        n.contains('hat kho') ||
        n.contains('hat dieu') ||
        n.contains('hanh nhan') ||
        n.contains('dau phong') ||
        n.contains('dau xanh') ||
        n.contains('dau do') ||
        n.contains('dau den')) {
      return 'Thực phẩm khô';
    }
    if (n.contains('nuoc mam') ||
        n.contains('nuoc tuong') ||
        n.contains('xi dau') ||
        n.contains('hat nem') ||
        n.contains('muoi') ||
        n.contains('duong') ||
        n.contains('tieu') ||
        n.contains('dau an') ||
        n.contains('dau o liu') ||
        n.contains('dau hao') ||
        n.contains('giam') ||
        n.contains('tuong ot') ||
        n.contains('sa te') ||
        n.contains('mat ong') ||
        n.contains('toi') ||
        n.contains('gung') ||
        n.contains('xot') ||
        n.contains('mut')) {
      return 'Gia vị';
    }
    if (n.contains('rau') ||
        n.contains('cai') ||
        n.contains('can o') ||
        n.contains('tan o') ||
        n.contains('mong toi') ||
        n.contains('xa lach') ||
        n.contains('hanh') ||
        n.contains('ca chua') ||
        n.contains('ca rot') ||
        n.contains('khoai') ||
        n.contains('bi ') ||
        n.contains('bau') ||
        n.contains('muop') ||
        n.contains('dua leo') ||
        n.contains('nam') ||
        n.contains('bong cai') ||
        n.contains('sup lo') ||
        n.contains('ot chuong') ||
        n.contains('chuoi') ||
        n.contains('tao') ||
        n.contains('cam') ||
        n.contains('chanh') ||
        n.contains('dau tay') ||
        n.contains('viet quat') ||
        n.contains('nho')) {
      return 'Rau củ';
    }
    return 'Các nhóm khác';
  }

  /// Tổng hợp toàn bộ nguyên liệu của thực đơn (cả tuần hoặc 1 ngày), kèm cờ [inFridge],
  /// trạng thái [needsFridgeCheck] nếu khác đơn vị, và danh sách [dishNames] sử dụng.
  static List<PlanIngredientSummary> aggregatedIngredients(
    MealPlanResult plan,
    List<FridgeItem> fridge, {
    int? dayIndex,
    Set<String> availableStapleNames = const {},
  }) {
    final meals = (dayIndex != null && dayIndex >= 0 && dayIndex < plan.days.length)
        ? plan.days[dayIndex]
        : plan.allMeals;
    final items = <_IngAccumulator>[];
    for (final meal in meals) {
      final recipe = meal.recipe;
      final ingPrices = KitchenFormatter.distributeRecipeIngredientPrices(recipe, plan.members);
      for (int idx = 0; idx < recipe.ingredients.length; idx++) {
        final ing = recipe.ingredients[idx];
        final scaled = ing.amountForServings(plan.members, recipe.servings);
        final snapped = KitchenFormatter.snapPracticalQuantity(
          scaled,
          ing.unit,
          ingredientName: ing.name,
        );
        final estPrice = idx < ingPrices.length ? ingPrices[idx] : 0;

        _IngAccumulator? match;
        double convertedAmt = snapped.amount;
        for (final candidate in items) {
          if (!namesOverlap(candidate.name, ing.name)) continue;
          final converted = _convertUnit(snapped.amount, snapped.unit, candidate.unit);
          if (converted != null) {
            match = candidate;
            convertedAmt = converted;
            break;
          }
        }
        if (match == null) {
          items.add(_IngAccumulator(
            name: ing.name,
            amount: snapped.amount,
            unit: _canonicalUnit(snapped.unit),
            price: estPrice,
            inFridge: false,
            dishNames: [recipe.name],
          ));
        } else {
          match.amount += convertedAmt;
          match.price += estPrice;
          if (!match.dishNames.contains(recipe.name)) {
            match.dishNames.add(recipe.name);
          }
        }
      }
    }

    final usableFridge = fridge.where((f) => !f.isExpired && !f.isSpoiled).toList();
    final list = <PlanIngredientSummary>[];
    for (final e in items) {
      final normDisplay = KitchenFormatter.snapPracticalQuantity(
        e.amount,
        e.unit,
        ingredientName: e.name,
      );
      double coveredInAccUnit = 0.0;
      bool hasAnyUnconvertibleMatch = false;
      for (final f in usableFridge) {
        if (!namesOverlap(e.name, f.name)) continue;
        final conv = _convertUnit(f.quantity, f.unit, normDisplay.unit) ??
            (f.weightGrams != null && f.weightGrams! > 0
                ? _convertUnit(f.weightGrams!, 'g', normDisplay.unit)
                : null);
        if (conv != null) {
          coveredInAccUnit += conv;
        } else {
          hasAnyUnconvertibleMatch = true;
        }
      }

      bool inFridge;
      bool inStaple = false;
      bool needsFridgeCheck = false;
      double? missingAmount;
      int adjustedPrice = e.price;
      if (coveredInAccUnit > 0) {
        final remaining = normDisplay.amount - coveredInAccUnit;
        if (remaining <= 0.05) {
          inFridge = true;
          missingAmount = 0;
        } else {
          inFridge = false;
          missingAmount = double.parse(remaining.toStringAsFixed(2));
          if (normDisplay.amount > 0 && e.price > 0) {
            adjustedPrice = ((e.price * (remaining / normDisplay.amount)) / 1000).round() * 1000;
            if (adjustedPrice < 1000) adjustedPrice = 1000;
          }
        }
      } else if (availableStapleNames.any((s) => KitchenFormatter.namesOverlap(s, e.name))) {
        inFridge = true;
        inStaple = true;
        missingAmount = 0;
      } else if (hasAnyUnconvertibleMatch) {
        inFridge = false;
        needsFridgeCheck = true;
        missingAmount = normDisplay.amount;
      } else {
        inFridge = false;
        missingAmount = normDisplay.amount;
      }

      list.add(PlanIngredientSummary(
        name: e.name,
        amount: normDisplay.amount,
        unit: normDisplay.unit,
        price: adjustedPrice,
        inFridge: inFridge,
        inStaple: inStaple,
        needsFridgeCheck: needsFridgeCheck,
        missingAmount: missingAmount,
        dishNames: List<String>.unmodifiable(e.dishNames),
        category: classifyIngredientCategory(e.name),
      ));
    }

    list.sort((a, b) {
      if (a.inFridge != b.inFridge) return a.inFridge ? 1 : -1;
      return a.name.compareTo(b.name);
    });
    return list;
  }

  /// Tổng hợp nguyên liệu cần mua cho cả tuần (cộng dồn cùng tên + đơn vị),
  /// bỏ qua nguyên liệu đã đủ trong tủ lạnh / tủ gia vị nền và trừ phần còn thiếu nếu tủ lạnh chỉ có một phần.
  static List<PlanShoppingNeed> shoppingNeeds(
    MealPlanResult plan,
    List<FridgeItem> fridge, {
    Set<String> availableStapleNames = const {},
  }) {
    return aggregatedIngredients(
      plan,
      fridge,
      availableStapleNames: availableStapleNames,
    )
        .where((e) => !e.inFridge && !e.inStaple)
        .map((e) => PlanShoppingNeed(
              e.name,
              (e.missingAmount != null && e.missingAmount! > 0) ? e.missingAmount! : e.amount,
              e.unit,
              e.price,
            ))
        .toList();
  }
}

class _IngAccumulator {
  _IngAccumulator({
    required this.name,
    required this.amount,
    required this.unit,
    required this.price,
    required this.inFridge,
    required this.dishNames,
  });
  final String name;
  double amount;
  final String unit;
  int price;
  bool inFridge;
  final List<String> dishNames;
}

class PlanIngredientSummary {
  const PlanIngredientSummary({
    required this.name,
    required this.amount,
    required this.unit,
    required this.price,
    required this.inFridge,
    this.inStaple = false,
    this.needsFridgeCheck = false,
    this.missingAmount,
    this.dishNames = const [],
    this.category = 'Các nhóm khác',
  });
  final String name;
  final double amount;
  final String unit;
  final int price;
  final bool inFridge;
  final bool inStaple;
  final bool needsFridgeCheck;
  final double? missingAmount;
  final List<String> dishNames;
  final String category;
}

class PlanShoppingNeed {
  const PlanShoppingNeed(this.name, this.amount, this.unit, this.price);
  final String name;
  final double amount;
  final String unit;
  final int price;
}
