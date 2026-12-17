import 'dart:math';

import '../models/app_models.dart';

/// Ba bữa chính trong ngày của thực đơn tuần.
enum MealSlot { breakfast, lunch, dinner }

extension MealSlotInfo on MealSlot {
  String get label => switch (this) {
        MealSlot.breakfast => 'Bữa sáng',
        MealSlot.lunch => 'Bữa trưa',
        MealSlot.dinner => 'Bữa tối',
      };

  /// Tỷ trọng ngân sách mỗi ngày dành cho bữa này.
  double get budgetShare => switch (this) {
        MealSlot.breakfast => 0.2,
        MealSlot.lunch => 0.4,
        MealSlot.dinner => 0.4,
      };

  /// Công thức có danh mục này được ưu tiên vào bữa tương ứng.
  bool matchesCategory(String category) {
    final c = category.toLowerCase();
    return switch (this) {
      MealSlot.breakfast => c.contains('sáng'),
      MealSlot.lunch => c.contains('trưa') || c.contains('chay'),
      MealSlot.dinner => c.contains('tối') || c.contains('chay'),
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
  });

  final int day;
  final MealSlot slot;
  final Recipe recipe;

  /// Chi phí dự tính cho số thành viên đã chọn.
  final int cost;

  /// Nguyên liệu của món đang có sẵn trong tủ lạnh.
  final List<String> fridgeMatches;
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
  });

  /// `days[d][s]` = bữa thứ `s` (sáng/trưa/tối) của ngày `d` (0 = Thứ 2).
  final List<List<PlannedMeal>> days;
  final int budget;
  final int members;
  final int? maxMinutes;
  final bool preferFridge;
  final bool budgetSaver;
  final List<String> notes;

  Iterable<PlannedMeal> get allMeals => days.expand((d) => d);

  int get totalCost => allMeals.fold(0, (sum, m) => sum + m.cost);

  int dayCost(int day) => days[day].fold(0, (sum, m) => sum + m.cost);

  int get distinctRecipeCount => allMeals.map((m) => m.recipe.id).toSet().length;

  bool get overBudget => totalCost > budget;

  List<Recipe> get uniqueRecipes {
    final seen = <String>{};
    return [
      for (final m in allMeals)
        if (seen.add(m.recipe.id)) m.recipe,
    ];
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
      for (final slot in MealSlot.values) {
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
    for (final slot in MealSlot.values) {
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
    int? seed,
  }) {
    final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
    final slot = MealSlot.values[slotIndex];
    final current = plan.days[day][slotIndex];
    final eligible = recipes.where(_isPlannable).toList();
    final pool = _poolFor(slot, eligible, plan.maxMinutes).candidates
        .where((r) => r.id != current.recipe.id)
        .toList();
    if (pool.isEmpty) return null;

    final usage = <String, int>{};
    final lastUsedDay = <String, int>{};
    var chayCount = 0;
    for (var d = 0; d < plan.days.length; d++) {
      for (final m in plan.days[d]) {
        if (d == day && m.slot == slot) continue;
        usage[m.recipe.id] = (usage[m.recipe.id] ?? 0) + 1;
        lastUsedDay[m.recipe.id] = d;
        if (m.recipe.category.toLowerCase().contains('chay')) chayCount++;
      }
    }
    final todaysIds = <String>{
      for (final m in plan.days[day])
        if (m.slot != slot) m.recipe.id,
    };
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
    );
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

      final ratio = cost / idealCost;
      final tightBudget = dailyBudget < 50000;
      if (budgetSaver) {
        if (ratio > 0.85) {
          score -= min(110.0, (ratio - 0.85) * 90) +
              (tightBudget ? min(120.0, (ratio - 1) * 18.0) : 0.0);
        } else {
          score += min(45.0, (1 - ratio) * 45);
        }
        score += max(0.0, 35.0 - cost / 2500.0);
      } else {
        if (ratio > 1) {
          score -= tightBudget
              ? min(220.0, (ratio - 1) * 20.0)
              : min(60.0, (ratio - 1) * 60);
        } else {
          score += min(10.0, (1 - ratio) * 10);
        }
        if (tightBudget) {
          score += max(0.0, 35.0 - cost / 2500.0);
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
      if (fridge.any((f) => !f.isExpired && namesOverlap(ing.name, f.name))) {
        found.add(ing.name);
      }
    }
    return found;
  }

  static bool namesOverlap(String a, String b) {
    final x = a.toLowerCase().trim();
    final y = b.toLowerCase().trim();
    if (x.length < 3 || y.length < 3) return false;
    return x.contains(y) || y.contains(x);
  }

  /// Tổng hợp toàn bộ nguyên liệu của thực đơn (cả tuần hoặc 1 ngày), kèm cờ [inFridge].
  static List<PlanIngredientSummary> aggregatedIngredients(
    MealPlanResult plan,
    List<FridgeItem> fridge, {
    int? dayIndex,
  }) {
    final meals = (dayIndex != null && dayIndex >= 0 && dayIndex < plan.days.length)
        ? plan.days[dayIndex]
        : plan.allMeals;
    final map = <String, _IngAccumulator>{};
    for (final meal in meals) {
      final recipe = meal.recipe;
      final ingCount = max(1, recipe.ingredients.length);
      final pricePerIngredient = meal.cost / ingCount;
      for (final ing in recipe.ingredients) {
        final scaled = ing.amountForServings(plan.members, recipe.servings);
        final key = '${ing.name.toLowerCase().trim()}|${ing.unit.toLowerCase().trim()}';
        final inFridge = fridge.any((f) => !f.isExpired && namesOverlap(ing.name, f.name));
        final existing = map[key];
        if (existing == null) {
          map[key] = _IngAccumulator(
            name: ing.name,
            amount: scaled,
            unit: ing.unit,
            price: pricePerIngredient.round(),
            inFridge: inFridge,
          );
        } else {
          existing.amount += scaled;
          existing.price += pricePerIngredient.round();
          existing.inFridge = existing.inFridge || inFridge;
        }
      }
    }
    final list = map.values
        .map((e) => PlanIngredientSummary(
              name: e.name,
              amount: e.amount,
              unit: e.unit,
              price: e.price,
              inFridge: e.inFridge,
            ))
        .toList();
    list.sort((a, b) {
      if (a.inFridge != b.inFridge) return a.inFridge ? 1 : -1;
      return a.name.compareTo(b.name);
    });
    return list;
  }

  /// Tổng hợp nguyên liệu cần mua cho cả tuần (cộng dồn cùng tên + đơn vị),
  /// bỏ qua nguyên liệu đã có trong tủ lạnh.
  static List<PlanShoppingNeed> shoppingNeeds(MealPlanResult plan, List<FridgeItem> fridge) {
    return aggregatedIngredients(plan, fridge)
        .where((e) => !e.inFridge)
        .map((e) => PlanShoppingNeed(e.name, e.amount, e.unit, e.price))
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
  });
  final String name;
  double amount;
  final String unit;
  int price;
  bool inFridge;
}

class PlanIngredientSummary {
  const PlanIngredientSummary(
    {required this.name,
    required this.amount,
    required this.unit,
    required this.price,
    required this.inFridge,}
  );
  final String name;
  final double amount;
  final String unit;
  final int price;
  final bool inFridge;
}

class PlanShoppingNeed {
  const PlanShoppingNeed(this.name, this.amount, this.unit, this.price);
  final String name;
  final double amount;
  final String unit;
  final int price;
}
