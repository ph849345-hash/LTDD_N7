import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/meal_planner.dart';
import '../models/app_models.dart';

/// Cache ngoại tuyến có cấu trúc + hàng đợi đồng bộ cho SmartCook:
/// - Lưu offline: Danh sách Đi chợ, Tủ lạnh thông minh, Thực đơn tuần (nhiều tuần),
///   Nhật ký dinh dưỡng, và tối đa 50 Công thức đã lưu/yêu thích.
/// - Hàng đợi thay đổi (Pending Ops Queue) cho Đi chợ & Tủ lạnh khi mất mạng tạm thời
///   để tự động đồng bộ lại ngay khi có mạng.
class OfflineSyncService {
  static const String _shoppingCacheKey = 'sc_offline_shopping_v1';
  static const String _fridgeCacheKey = 'sc_offline_fridge_v1';
  static const String _mealPlansCacheKey = 'sc_offline_meal_plans_v1';
  static const String _diaryCachePrefix = 'sc_offline_diary_v1_';
  static const String _recipesCacheKey = 'sc_offline_saved_recipes_v1';
  static const String _pendingOpsKey = 'sc_offline_pending_ops_v1';
  static const String _pantryStaplesCacheKey = 'sc_offline_pantry_staples_v1';
  static const String _learnedPricesCacheKey = 'sc_offline_learned_prices_v1';

  Future<void> saveShoppingSnapshot(List<ShoppingItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(
        items
            .map((e) => {
                  'id': e.id,
                  'name': e.name,
                  'amount': e.amount,
                  'unit': e.unit,
                  'price': e.price,
                  'actualPrice': e.actualPrice,
                  'bought': e.bought,
                  'sourceNote': e.sourceNote,
                  'sourceType': e.sourceType,
                  'category': e.category,
                })
            .toList(),
      );
      await prefs.setString(_shoppingCacheKey, raw);
    } catch (_) {}
  }

  Future<List<ShoppingItem>?> loadShoppingSnapshot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_shoppingCacheKey);
      if (raw == null || raw.isEmpty) return null;
      final list = jsonDecode(raw);
      if (list is! List) return null;
      return list
          .whereType<Map>()
          .map((e) => ShoppingItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveFridgeSnapshot(List<FridgeItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(
        items.map((f) => {
          'id': f.id,
          'name': f.name,
          'quantity': f.quantity,
          'unit': f.unit,
          'category': f.category,
          'purchasedDate': f.addedDate?.toIso8601String().substring(0, 10),
          'expiryDate': f.expiry.toIso8601String().substring(0, 10),
          'imageUrl': f.imageUrl,
          'foodId': f.foodId,
          'matchedFoodName': f.matchedFoodName,
          'cookingState': f.cookingState,
          'weightGrams': f.weightGrams,
          'weightEstimated': f.weightEstimated,
          'caloriesPer100g': f.caloriesPer100g,
          'proteinPer100g': f.proteinPer100g,
          'carbPer100g': f.carbPer100g,
          'fatPer100g': f.fatPer100g,
          'fiberPer100g': f.fiberPer100g,
          'sugarPer100g': f.sugarPer100g,
          'sodiumMgPer100g': f.sodiumMgPer100g,
          'dataSource': f.dataSource,
        }).toList(),
      );
      await prefs.setString(_fridgeCacheKey, raw);
    } catch (_) {}
  }

  Future<List<FridgeItem>?> loadFridgeSnapshot({String baseUrl = ''}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_fridgeCacheKey);
      if (raw == null || raw.isEmpty) return null;
      final list = jsonDecode(raw);
      if (list is! List) return null;
      return list
          .whereType<Map>()
          .map((e) => FridgeItem.fromJson(Map<String, dynamic>.from(e), baseUrl: baseUrl))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveWeeklyPlansSnapshot(Map<String, MealPlanResult> weeklyPlans) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serialized = <String, dynamic>{};
      final keys = weeklyPlans.keys.toList();
      final keepKeys = keys.length > 8 ? keys.sublist(keys.length - 8) : keys;
      for (final k in keepKeys) {
        final plan = weeklyPlans[k];
        if (plan != null) serialized[k] = plan.toJson();
      }
      await prefs.setString(_mealPlansCacheKey, jsonEncode(serialized));
    } catch (_) {}
  }

  Future<Map<String, MealPlanResult>> loadWeeklyPlansSnapshot({
    List<Recipe> catalogRecipes = const [],
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_mealPlansCacheKey);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final out = <String, MealPlanResult>{};
      for (final entry in decoded.entries) {
        if (entry.value is! Map) continue;
        final plan = MealPlanResult.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
          catalogRecipes: catalogRecipes,
        );
        if (plan != null) {
          out[entry.key.toString()] = plan;
        }
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveDiaryJsonSnapshot(String dateIso, Map<String, dynamic> rawJson) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_diaryCachePrefix$dateIso', jsonEncode(rawJson));
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> loadDiaryJsonSnapshot(String dateIso) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_diaryCachePrefix$dateIso');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSavedRecipesSnapshot(List<Recipe> savedRecipes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final toCache = savedRecipes
          .take(50)
          .map((r) => {
                'id': r.id,
                'name': r.name,
                'category': r.category,
                'minutes': r.minutes,
                'difficulty': r.difficulty,
                'cost': r.cost,
                'servings': r.servings,
                'description': r.description,
                'imageUrl': r.imageUrl,
                'thumbnailUrl': r.thumbnailUrl,
                'saved': true,
                'ingredients': r.ingredients
                    .map((i) => {'name': i.name, 'amount': i.amount, 'unit': i.unit})
                    .toList(),
                'steps': r.steps,
              })
          .toList();
      await prefs.setString(_recipesCacheKey, jsonEncode(toCache));
    } catch (_) {}
  }

  Future<List<Recipe>> loadSavedRecipesSnapshot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_recipesCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return list
          .whereType<Map>()
          .map((e) {
            final r = Recipe.fromJson(Map<String, dynamic>.from(e));
            r.saved = true;
            return r;
          })
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> loadPendingOps() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pendingOpsKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> savePendingOps(List<Map<String, dynamic>> ops) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (ops.isEmpty) {
        await prefs.remove(_pendingOpsKey);
      } else {
        await prefs.setString(_pendingOpsKey, jsonEncode(ops));
      }
    } catch (_) {}
  }

  Future<int> enqueuePendingOp(Map<String, dynamic> op) async {
    final queue = await loadPendingOps();
    final type = op['type']?.toString() ?? '';
    final itemId = op['itemId']?.toString() ?? '';

    if (type == 'shopping_toggle' && itemId.isNotEmpty) {
      final existingIdx = queue.indexWhere(
        (e) => e['type'] == 'shopping_toggle' && e['itemId'] == itemId,
      );
      if (existingIdx >= 0) {
        queue.removeAt(existingIdx);
        await savePendingOps(queue);
        return queue.length;
      }
    } else if (type == 'shopping_price' && itemId.isNotEmpty) {
      queue.removeWhere((e) => e['type'] == 'shopping_price' && e['itemId'] == itemId);
    } else if (type == 'shopping_update' && itemId.isNotEmpty) {
      queue.removeWhere((e) => e['type'] == 'shopping_update' && e['itemId'] == itemId);
    } else if (type == 'shopping_delete' && itemId.isNotEmpty) {
      final hadOfflineAdd = queue.any((e) => e['type'] == 'shopping_add' && e['itemId'] == itemId);
      queue.removeWhere((e) => e['itemId'] == itemId);
      if (hadOfflineAdd) {
        await savePendingOps(queue);
        return queue.length;
      }
    } else if (type == 'fridge_update' && itemId.isNotEmpty) {
      queue.removeWhere((e) => e['type'] == 'fridge_update' && e['itemId'] == itemId);
    } else if (type == 'fridge_delete' && itemId.isNotEmpty) {
      final hadOfflineAdd = queue.any((e) => e['type'] == 'fridge_add' && e['itemId'] == itemId);
      queue.removeWhere((e) => e['itemId'] == itemId && e['type'].toString().startsWith('fridge_'));
      if (hadOfflineAdd) {
        await savePendingOps(queue);
        return queue.length;
      }
    } else if (type == 'food_diary_delete' && itemId.isNotEmpty) {
      final hadOfflineAdd = queue.any((e) => e['type'] == 'food_diary_add' && e['itemId'] == itemId);
      queue.removeWhere((e) => e['itemId'] == itemId && e['type'].toString().startsWith('food_diary_'));
      if (hadOfflineAdd) {
        await savePendingOps(queue);
        return queue.length;
      }
    } else if (type == 'learning_lesson_complete' && itemId.isNotEmpty) {
      queue.removeWhere((e) => e['type'] == 'learning_lesson_complete' && e['itemId'] == itemId);
    } else if (type == 'recipe_cooking_complete' && itemId.isNotEmpty) {
      queue.removeWhere((e) => e['type'] == 'recipe_cooking_complete' && e['itemId'] == itemId);
    }

    queue.add({
      ...op,
      'queuedAt': DateTime.now().toIso8601String(),
    });
    await savePendingOps(queue);
    return queue.length;
  }

  Future<void> clearPendingOps() => savePendingOps(const []);

  Future<void> savePantryStaplesSnapshot(List<PantryStaple> staples) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _pantryStaplesCacheKey,
        jsonEncode(staples.map((s) => s.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<List<PantryStaple>?> loadPantryStaplesSnapshot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pantryStaplesCacheKey);
      if (raw == null || raw.isEmpty) return null;
      final list = jsonDecode(raw);
      if (list is! List) return null;
      return list
          .whereType<Map>()
          .map((e) => PantryStaple.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLearnedPricesSnapshot(List<LearnedIngredientPrice> prices) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _learnedPricesCacheKey,
        jsonEncode(prices.map((p) => p.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<List<LearnedIngredientPrice>> loadLearnedPricesSnapshot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_learnedPricesCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return list
          .whereType<Map>()
          .map((e) => LearnedIngredientPrice.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
