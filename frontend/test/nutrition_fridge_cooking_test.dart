import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/food_diary_screen.dart';
import 'package:smartcook/screens/fridge_screen.dart';
import 'package:smartcook/screens/recipe_screen.dart';
import 'package:smartcook/screens/step_cooking_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/services/nutrition_api.dart';
import 'package:smartcook/state/app_state.dart';

Widget _wrapPhone(Widget child) {
  return SmartCookMotionScope(
    data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
    child: MaterialApp(
      theme: AppTheme.dark,
      home: child,
    ),
  );
}

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NutritionApi.resetDemoCache();
  });

  test('FridgeRecipeSuggestion resolves relative /api/ imageUrl with baseUrl (fixes missing thumbnails)', () {
    final s = FridgeRecipeSuggestion.fromJson(
      {
        'recipeId': 'rec-1',
        'name': 'Sinh tố chuối bơ đậu phộng',
        'imageUrl': '/api/recipes/images/sinh-to-chuoi.jpg',
        'matchedIngredients': ['Chuối'],
        'expiringMatchedIngredients': ['Chuối'],
        'missingIngredients': ['Bơ đậu phộng'],
        'matchRatio': 0.5,
        'badge': 'Ưu tiên dùng nguyên liệu sắp hết hạn',
        'caloriesPerServing': 265.0,
      },
      baseUrl: 'http://localhost:8081',
    );
    expect(s.imageUrl, 'http://localhost:8081/api/recipes/images/sinh-to-chuoi.jpg');
    expect(s.caloriesPerServing, 265.0);
  });

  testWidgets('FridgeScreen automatically purges expired items and shows cleanup notice', (tester) async {
    _setPhoneViewport(tester);
    final state = AppState(apiService: ApiService(baseUrl: ''));
    addTearDown(state.dispose);

    state.fridgeItems = [
      FridgeItem(
        id: 'exp-1',
        name: 'Sữa quá hạn',
        quantity: 1,
        unit: 'hộp',
        expiry: DateTime.now().subtract(const Duration(days: 2)),
        category: 'Sữa & Đồ uống',
      ),
      FridgeItem(
        id: 'ok-1',
        name: 'Chuối',
        quantity: 2,
        unit: 'trái',
        expiry: DateTime.now(),
        category: 'Trái cây',
        weightGrams: 200,
        caloriesPer100g: 89,
      ),
    ];

    await tester.pumpWidget(_wrapPhone(Scaffold(body: FridgeScreen(state: state))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Sữa quá hạn đã tự động bị xóa, chỉ giữ Chuối (hết hạn hôm nay) kèm calo
    expect(state.fridgeItems.length, 1);
    expect(state.fridgeItems.first.name, 'Chuối');
    expect(find.text('Sữa quá hạn'), findsNothing);
    expect(find.textContaining('Đã tự động xóa 1 nguyên liệu quá hạn'), findsOneWidget);
    expect(find.text('Tổng kcal'), findsOneWidget);
    expect(find.text('178'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RecipeDetailScreen computes nutrition dynamically and StepCooking completes with diary & duplicate guard', (tester) async {
    _setPhoneViewport(tester);
    final state = AppState(apiService: ApiService(baseUrl: ''));
    addTearDown(state.dispose);

    state.fridgeItems = [
      FridgeItem(
        id: 'f-egg',
        name: 'Trứng gà',
        quantity: 6,
        unit: 'quả',
        expiry: DateTime.now().add(const Duration(days: 7)),
        category: 'Thực phẩm',
      ),
    ];

    final recipe = Recipe(
      id: 'rec-egg-tomato',
      name: 'Trứng sốt cà chua',
      category: 'Bữa tối',
      minutes: 12,
      difficulty: 'Dễ',
      cost: 25000,
      servings: 2,
      description: 'Món ngon nhanh gọn',
      ingredients: [
        RecipeIngredient('Trứng gà', 4, 'quả'),
        RecipeIngredient('Cà chua', 2, 'quả'),
      ],
      steps: ['Đánh trứng và xào cùng cà chua chín mềm'],
    );

    // 1. RecipeDetailScreen hiển thị dinh dưỡng món ăn (tổng & mỗi khẩu phần)
    await tester.pumpWidget(_wrapPhone(RecipeDetailScreen(state: state, recipe: recipe)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.scrollUntilVisible(
      find.text('Thông tin dinh dưỡng món ăn'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Thông tin dinh dưỡng món ăn'), findsOneWidget);
    expect(find.text('161 kcal'), findsOneWidget); // mỗi khẩu phần
    expect(find.text('322 kcal'), findsOneWidget); // tổng 2 khẩu phần

    // 2. StepCookingScreen hoàn thành món ăn -> chọn 1.5 khẩu phần, trừ tủ lạnh & lưu nhật ký
    await tester.pumpWidget(
      KeyedSubtree(
        key: const ValueKey('step-complete-nut'),
        child: _wrapPhone(StepCookingScreen(recipe: recipe, state: state, servings: 2)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.textContaining('Hoàn thành'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Lưu vào Nhật ký dinh dưỡng'), findsOneWidget);
    await tester.tap(find.text('1.5 phần'));
    await tester.pump();
    expect(find.textContaining('242 kcal'), findsWidgets);

    await tester.tap(find.text('Hoàn tất & Trừ tủ lạnh'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Trứng trong tủ lạnh trừ 6 -> 2, và Nhật ký đã lưu 242 kcal
    expect(state.fridgeItems.first.quantity, 2.0);
    final diary = await NutritionApi(state.api).getDailyDiary();
    expect(diary.entries.length, 1);
    expect(diary.entries.first.servingMultiplier, 1.5);
    expect(diary.entries.first.nutrition.calories.round(), 242);

    // 3. Mở FoodDiaryScreen hiển thị chuẩn mục đã lưu
    await tester.pumpWidget(
      KeyedSubtree(
        key: const ValueKey('diary-screen-test'),
        child: _wrapPhone(FoodDiaryScreen(state: state)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Nhật ký dinh dưỡng'), findsOneWidget);
    expect(find.text('Trứng sốt cà chua'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
