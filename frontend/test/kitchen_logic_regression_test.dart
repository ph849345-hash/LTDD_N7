import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/core/kitchen_formatter.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/models/nutrition_models.dart';
import 'package:smartcook/screens/ai_screen.dart';
import 'package:smartcook/screens/home_screen.dart';
import 'package:smartcook/screens/recipe_screen.dart';
import 'package:smartcook/screens/shopping_screen.dart';
import 'package:smartcook/state/app_state.dart';

Widget _wrapTestApp(Widget child) {
  return SmartCookMotionScope(
    data: const SmartCookMotionData(
      userEnabled: false,
      systemDisableAnimations: true,
    ),
    child: MaterialApp(
      theme: AppTheme.light,
      home: child,
    ),
  );
}

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 920);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('KitchenFormatter units, matching, and cost weights', () {
    test('formats sauce spoons and ginger/turmeric into natural Vietnamese units', () {
      expect(
        KitchenFormatter.formatQuantity(0.5, 'muỗng', ingredientName: 'Nước mắm'),
        'nửa muỗng canh',
      );
      expect(
        KitchenFormatter.formatQuantity(0.67, 'muỗng', ingredientName: 'Nước mắm'),
        '2 muỗng cà phê',
      );
      expect(
        KitchenFormatter.formatQuantity(0.33, 'muỗng', ingredientName: 'Nước mắm'),
        '1 muỗng cà phê',
      );
      expect(
        KitchenFormatter.formatQuantity(1.5, 'muỗng canh', ingredientName: 'Nước tương'),
        '1 muỗng canh rưỡi',
      );
      expect(
        KitchenFormatter.formatQuantity(0.4, 'nhánh', ingredientName: 'Gừng tươi'),
        '2 lát',
      );
      expect(
        KitchenFormatter.formatQuantity(0.4, 'củ', ingredientName: 'Gừng'),
        'nửa củ',
      );
      expect(
        KitchenFormatter.formatQuantity(0.5, 'quả', ingredientName: 'Trứng gà'),
        '1 quả',
      );
      expect(
        KitchenFormatter.formatQuantity(0.5, 'quả', ingredientName: 'Chanh vàng'),
        'nửa quả',
      );
      expect(
        KitchenFormatter.formatQuantity(0.4, 'kg', ingredientName: 'Thịt bò'),
        '400 g',
      );
    });

    test('namesOverlap prevents substring false positives and preserves synonyms', () {
      expect(KitchenFormatter.namesOverlap('Cá', 'Cà chua'), isFalse);
      expect(KitchenFormatter.namesOverlap('Cá', 'Cà rốt'), isFalse);
      expect(KitchenFormatter.namesOverlap('Bơ', 'Thịt bò'), isFalse);
      expect(KitchenFormatter.namesOverlap('Bơ', 'Bột mì'), isFalse);
      expect(KitchenFormatter.namesOverlap('Ớt', 'Tương ớt'), isFalse);

      expect(KitchenFormatter.namesOverlap('Hành lá', 'Hành hoa'), isTrue);
      expect(KitchenFormatter.namesOverlap('Nước tương', 'Xì dầu'), isTrue);
      expect(KitchenFormatter.namesOverlap('Trứng gà', 'Trứng'), isTrue);
      expect(KitchenFormatter.namesOverlap('Thịt heo nạc', 'Thịt heo'), isTrue);
    });

    test('LocalUsdaNutritionHelper estimates generic spoons and ginger slices accurately', () {
      expect(LocalUsdaNutritionHelper.estimateGrams(1, 'muỗng', null), 15);
      expect(LocalUsdaNutritionHelper.estimateGrams(2, 'muỗng cà phê', null), 10);
      expect(LocalUsdaNutritionHelper.estimateGrams(3, 'lát', null), 9);
      expect(LocalUsdaNutritionHelper.estimateGrams(2, 'tép', null), 8);
    });

    test('distributeRecipeIngredientPrices weights proteins higher and returns 0 for unknown cost', () {
      final unknownDish = Recipe(
        id: 'u1',
        name: 'Món tự tạo chưa rõ giá',
        category: 'Bữa tối',
        minutes: 20,
        difficulty: 'Dễ',
        cost: 0,
        servings: 2,
        description: 'Thử nghiệm chưa rõ giá',
        ingredients: [
          RecipeIngredient('Cá hồi', 300, 'g'),
          RecipeIngredient('Nước mắm', 1, 'muỗng canh'),
        ],
        steps: ['Nấu chín.'],
      );
      expect(KitchenFormatter.distributeRecipeIngredientPrices(unknownDish, 2), [0, 0]);

      final salmonDish = Recipe(
        id: 's1',
        name: 'Cá hồi áp chảo',
        category: 'Bữa tối',
        minutes: 25,
        difficulty: 'Dễ',
        cost: 120000,
        servings: 2,
        description: 'Món ngon',
        ingredients: [
          RecipeIngredient('Cá hồi fillet', 300, 'g'),
          RecipeIngredient('Tỏi băm', 2, 'tép'),
          RecipeIngredient('Nước mắm', 1, 'muỗng canh'),
        ],
        steps: ['Áp chảo cá hồi.'],
      );
      final prices = KitchenFormatter.distributeRecipeIngredientPrices(salmonDish, 2);
      expect(prices.length, 3);
      expect(prices[0], greaterThan(prices[1]));
      expect(prices[0], greaterThan(prices[2]));
      expect(prices.every((p) => p >= 2000 && p % 1000 == 0), isTrue);
    });
  });

  group('RecipeDetail -> Shopping missing selection, prices & AI rendering', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('selecting 3 missing ingredients adds all 3 and formats units cleanly', (tester) async {
      _usePhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);
      state.fridgeItems.clear();
      state.shoppingItems.clear();

      final dish = Recipe(
        id: 'r-test-3of5',
        name: 'Canh cá gừng cà chua',
        category: 'Bữa tối',
        minutes: 25,
        difficulty: 'Dễ',
        cost: 75000,
        servings: 3,
        description: 'Món canh thanh mát',
        ingredients: [
          RecipeIngredient('Cá lóc', 300, 'g'),
          RecipeIngredient('Gừng tươi', 1, 'nhánh'),
          RecipeIngredient('Nước mắm', 1, 'muỗng'),
          RecipeIngredient('Cà chua', 2, 'quả'),
          RecipeIngredient('Hành lá', 20, 'g'),
        ],
        steps: ['Nấu sôi nước dùng cùng gừng và cà chua, thả cá rồi nêm nước mắm.'],
      );

      await tester.pumpWidget(_wrapTestApp(RecipeDetailScreen(state: state, recipe: dish)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Cuộn tới phần chọn khẩu phần -> chọn 2 người để kiểm tra định lượng (0.7 muỗng -> 2 muỗng cà phê)
      await tester.scrollUntilVisible(
        find.text('2 người'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('2 người'));
      await tester.tap(find.text('2 người'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.scrollUntilVisible(
        find.text('2 muỗng cà phê'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('0.7 muỗng'), findsNothing);
      expect(find.text('2 muỗng cà phê'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Thêm nguyên liệu thiếu (2 người) vào Đi chợ'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Thêm nguyên liệu thiếu (2 người) vào Đi chợ'));
      await tester.pump();

      await tester.tap(find.text('Thêm nguyên liệu thiếu (2 người) vào Đi chợ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Thêm 5 món vào Đi chợ'), findsOneWidget);

      // Bỏ chọn 2 món để còn đúng 3 món cần mua
      await tester.tap(find.text('Cà chua').last);
      await tester.pump();
      await tester.tap(find.text('Hành lá').last);
      await tester.pump();

      expect(find.text('Thêm 3 món vào Đi chợ'), findsOneWidget);
      await tester.tap(find.text('Thêm 3 món vào Đi chợ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(state.shoppingItems.length, 3);
      expect(find.textContaining('Đã thêm 3 nguyên liệu'), findsOneWidget);
    });

    testWidgets('ShoppingScreen handles unknown price (0 đ -> Chưa rõ giá), actualPrice updates & safe substitute sheet', (tester) async {
      _usePhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);
      state.shoppingItems = [
        ShoppingItem(
          id: 'item-unknown',
          name: 'Thịt bò bằm',
          amount: 200,
          unit: 'g',
          price: 0,
        ),
      ];

      await tester.pumpWidget(_wrapTestApp(ShoppingScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.scrollUntilVisible(
        find.byTooltip('Thay thế rẻ hơn'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chưa rõ giá'), findsWidgets);

      // Mở sheet thay thế rẻ hơn cho món chưa rõ giá: không crash ArgumentError.clamp
      await tester.tap(find.byTooltip('Thay thế rẻ hơn'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.textContaining('Giá hiện tại: Chưa rõ giá'), findsOneWidget);
      await tester.tap(find.text('Thịt heo nạc'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(state.shoppingItems.first.name, 'Thịt heo nạc');
      expect(state.shoppingItems.first.price, 0);

      // Cập nhật giá thực tế -> cập nhật shoppingTotal
      await state.updateShoppingItemPrice(state.shoppingItems.first, 32000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(state.shoppingTotal, 32000);
      expect(find.text('Thực tế: 32.000 đ'), findsWidgets);
    });

    testWidgets('AiScreen formats answers cleanly without raw ** asterisks', (tester) async {
      _usePhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);
      state.fridgeItems.clear();
      state.weeklyBudget = 500000;

      await tester.pumpWidget(_wrapTestApp(AiScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.text('Hôm nay nấu gì?'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Món theo ngân sách'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      await tester.scrollUntilVisible(
        find.textContaining('500.000 đ'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('**'), findsNothing);
      expect(find.textContaining('500.000 đ'), findsWidgets);
    });

    testWidgets('HomeScreen outside heart button toggles favorite directly & syncs when changed from inside RecipeDetailScreen', (tester) async {
      _usePhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);
      final targetRecipe = state.recipes.first;
      targetRecipe.saved = false;

      await tester.pumpWidget(_wrapTestApp(Scaffold(body: HomeScreen(state: state))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.scrollUntilVisible(
        find.byTooltip('Lưu yêu thích').first,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byTooltip('Lưu yêu thích').first);
      await tester.pump();

      // 1. Bấm tim ngay bên ngoài trên HomeScreen -> không nhảy sang detail mà cập nhật tim đỏ ngay
      await tester.tap(find.byTooltip('Lưu yêu thích').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(state.isRecipeSaved(targetRecipe), isTrue);
      expect(find.byType(RecipeDetailScreen), findsNothing);
      expect(find.byTooltip('Bỏ yêu thích'), findsOneWidget);

      // 2. Giả lập bỏ yêu thích từ màn hình khác / bên trong chi tiết -> HomeScreen tự đồng bộ mất tim đỏ
      await state.toggleSaved(targetRecipe);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(state.isRecipeSaved(targetRecipe), isFalse);
      expect(find.byTooltip('Bỏ yêu thích'), findsNothing);
    });

    test('FridgeItem parses freshnessStatus (tuoi/sap_hong/hong) and LocalUsdaNutritionHelper matches expanded Vietnamese foods', () {
      final spoiled = FridgeItem.fromJson({
        'id': 'sp-1',
        'name': 'Bánh mì mốc',
        'quantity': 1,
        'unit': 'ổ',
        'expiryDate': '2026-12-20',
        'freshnessStatus': 'hong',
        'freshnessNote': 'Có mốc trắng - không nên ăn',
      });
      final nearlySpoiled = FridgeItem.fromJson({
        'id': 'ns-1',
        'name': 'Rau muống',
        'quantity': 1,
        'unit': 'bó',
        'expiryDate': DateTime.now().add(const Duration(days: 1)).toIso8601String().substring(0, 10),
        'freshnessStatus': 'sap_hong',
        'freshnessNote': 'Lá hơi rũ, nên nấu hôm nay',
      });

      expect(spoiled.isSpoiled, isTrue);
      expect(nearlySpoiled.isNearlySpoiled, isTrue);
      expect(nearlySpoiled.isSpoiled, isFalse);

      expect(LocalUsdaNutritionHelper.match('Giò lụa')?.nameVi, contains('Giò lụa'));
      expect(LocalUsdaNutritionHelper.match('Rau muống')?.nameVi, 'Rau muống');
      expect(LocalUsdaNutritionHelper.match('Nấm kim châm')?.nameVi, contains('Nấm'));
      expect(LocalUsdaNutritionHelper.match('Sữa chua')?.nameVi, contains('Sữa chua'));
      expect(LocalUsdaNutritionHelper.match('Chả cá thác lác')?.nameVi, contains('Chả cá'));
    });
  });
}
