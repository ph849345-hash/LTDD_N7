import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/core/meal_planner.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/ai_screen.dart';
import 'package:smartcook/screens/planner_screen.dart';
import 'package:smartcook/screens/shopping_screen.dart';
import 'package:smartcook/screens/step_cooking_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/liquid_glass.dart';

Widget _wrapPhone(Widget child) {
  return SmartCookMotionScope(
    data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
    child: MaterialApp(
      theme: AppTheme.light,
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
  });

  group('Module 5 - Smart Meal Planner', () {
    test('MealPlanner budgetSaver weights cheaper dishes and adds savings note', () {
      final state = AppState();
      addTearDown(state.dispose);

      final standard = MealPlanner.generate(
        recipes: state.recipes,
        fridge: state.fridgeItems,
        budget: 700000,
        members: 3,
        seed: 21,
        budgetSaver: false,
      );
      final saver = MealPlanner.generate(
        recipes: state.recipes,
        fridge: state.fridgeItems,
        budget: 700000,
        members: 3,
        seed: 21,
        budgetSaver: true,
      );

      expect(saver.totalCost, lessThanOrEqualTo(standard.totalCost));
      expect(saver.notes.any((n) => n.contains('Chế độ tiết kiệm')), isTrue);
    });

    test('Single-day scope keeps other days and preserves weeklyBudget', () {
      final state = AppState();
      addTearDown(state.dispose);

      state.generateMealPlan(650000, memberCount: 3, syncShopping: false, seed: 10);
      final day0Before = state.mealPlan!.days[0].map((m) => m.recipe.id).toList();

      state.generateMealPlan(
        90000,
        memberCount: 3,
        syncShopping: false,
        scope: 'day',
        selectedDayIndex: 1,
        budgetSaver: true,
        seed: 99,
      );

      expect(state.weeklyBudget, equals(650000));
      expect(state.mealPlanDailyBudget, equals(90000));
      expect(state.mealPlan!.days[0].map((m) => m.recipe.id).toList(), equals(day0Before));
      expect(state.mealPlan!.days[1].length, equals(3));
    });

    test('Tight daily budget (5.000đ) picks cheaper meals instead of capping over-budget penalty', () {
      final state = AppState();
      addTearDown(state.dispose);

      state.generateMealPlan(
        5000,
        memberCount: 1,
        syncShopping: false,
        scope: 'day',
        selectedDayIndex: 1,
        budgetSaver: false,
        seed: 42,
      );

      final tuesdayMeals = state.mealPlan!.days[1];
      expect(tuesdayMeals.length, equals(3));
      final tuesdayCost = state.mealPlan!.dayCost(1);
      final sortedAsc = state.recipes.map((r) => r.costForServings(1)).toList()..sort();
      final medianThreshold = sortedAsc[sortedAsc.length ~/ 2] * 3;
      expect(tuesdayCost, lessThanOrEqualTo(medianThreshold));
      expect(
        state.mealPlan!.notes.any((n) => n.contains('chưa đủ cho 3 bữa rẻ nhất hiện có')),
        isTrue,
      );
    });

    test('ApiService.createNotificationReminder is no-op offline and posts when configured', () async {
      final offline = ApiService();
      await offline.createNotificationReminder(title: 'Test', content: 'Body');

      String? capturedPath;
      Map<String, dynamic>? capturedBody;
      final client = MockClient((req) async {
        capturedPath = req.url.path;
        capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'ok': true}), 201);
      });
      final online = ApiService(baseUrl: 'http://localhost:8080', client: client);
      await online.createNotificationReminder(
        title: 'Nhắc thực đơn hôm nay',
        content: 'Bữa sáng: Phở gà',
      );
      expect(capturedPath, equals('/api/notifications/reminders'));
      expect(capturedBody?['title'], equals('Nhắc thực đơn hôm nay'));
      expect(capturedBody?['type'], equals('meal_plan'));
    });

    testWidgets('PlannerScreen collapsed customization, AI preview swap, save, expandable ingredients & non-duplicating shopping sync on 393x852', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);
      state.shoppingItems.clear();

      await tester.pumpWidget(_wrapPhone(Scaffold(body: PlannerScreen(state: state))));
      await tester.pump();

      // Lịch 7 ngày & Trạng thái trống hiển thị ngay khi mở trang
      expect(find.byKey(const ValueKey('planner-day-chips')), findsOneWidget);
      expect(find.text('Theo tuần'), findsOneWidget);
      expect(find.text('Theo ngày'), findsOneWidget);
      expect(find.text('Ngày này chưa có thực đơn.'), findsOneWidget);

      // Tùy chỉnh gợi ý mặc định thu gọn ("Hiện thêm")
      expect(find.text('Thực đơn tiết kiệm'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Hiện thêm'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Hiện thêm'));
      await tester.pump();
      expect(find.text('Thực đơn tiết kiệm'), findsOneWidget);

      // Chuyển sang Theo ngày ở lịch phía trên để hiện ô ngân sách ngày
      await tester.scrollUntilVisible(
        find.text('Theo ngày'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Theo ngày'));
      await tester.pump();
      await tester.tap(find.text('Theo ngày'));
      await tester.pump();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('daily-budget-field')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('daily-budget-field')));
      expect(find.byKey(const ValueKey('daily-budget-field')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Theo tuần'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Theo tuần'));
      await tester.pump();
      await tester.tap(find.text('Theo tuần'));
      await tester.pump();

      await tester.scrollUntilVisible(
        find.text('Thực đơn tiết kiệm'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Thực đơn tiết kiệm'));
      await tester.pump();
      await tester.tap(find.text('Thực đơn tiết kiệm'));
      await tester.pump();

      // Bấm Tạo thực đơn AI -> mở Xem trước trước khi lưu (chưa ghi đè state.mealPlan)
      await tester.scrollUntilVisible(
        find.text('Tạo thực đơn thông minh AI'),
        -220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Tạo thực đơn thông minh AI'));
      await tester.pump();
      await tester.tap(find.text('Tạo thực đơn thông minh AI'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(state.mealPlan, isNull);
      expect(state.draftMealPlan, isNotNull);
      expect(find.text('Xem trước thực đơn AI'), findsOneWidget);

      // Đổi riêng món đầu tiên của ngày hôm nay trong bản xem trước -> giữ nguyên các món khác
      final todayIdx = (DateTime.now().weekday - 1).clamp(0, 6);
      final dayBeforeSwap = state.draftMealPlan!.days[todayIdx].map((m) => m.recipe.id).toList();
      await tester.scrollUntilVisible(
        find.byTooltip('Đổi món dự kiến').first,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byTooltip('Đổi món dự kiến').first);
      await tester.pump();
      final dayAfterSwap = state.draftMealPlan!.days[todayIdx].map((m) => m.recipe.id).toList();
      expect(dayAfterSwap[0], isNot(equals(dayBeforeSwap[0])));
      expect(dayAfterSwap[1], equals(dayBeforeSwap[1]));

      // Xác nhận Lưu vào kế hoạch tuần
      await tester.scrollUntilVisible(
        find.text('Lưu vào kế hoạch tuần'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Lưu vào kế hoạch tuần'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(state.mealPlan, isNotNull);
      expect(state.draftMealPlan, isNull);

      await tester.scrollUntilVisible(
        find.text('Tổng nguyên liệu cần chuẩn bị'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.textContaining('Còn cần mua '), findsOneWidget);

      await tester.tap(find.text('Tổng nguyên liệu cần chuẩn bị'));
      await tester.pump();
      expect(find.text('Cần mua'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Tạo danh sách đi chợ từ thực đơn'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.tap(find.text('Tạo danh sách đi chợ từ thực đơn'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final countAfterFirstSync = state.shoppingItems.length;
      expect(countAfterFirstSync, greaterThan(0));
      expect(
        state.shoppingItems.every(
          (i) => i.price >= 2000 && i.price % 1000 == 0 && (i.sourceNote?.startsWith('Thực đơn tuần (') ?? false),
        ),
        isTrue,
      );
      expect(find.text('Xem đi chợ'), findsOneWidget);

      // Đồng bộ lại lần 2 không tạo bản ghi trùng lặp
      await tester.tap(find.text('Tạo danh sách đi chợ từ thực đơn'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(state.shoppingItems.length, equals(countAfterFirstSync));
      expect(tester.takeException(), isNull);
    });

    test('MealPlanner.aggregatedIngredients flags needsFridgeCheck when fridge unit is unconvertible', () {
      final dish = Recipe(
        id: 'r-check',
        name: 'Cá kho gừng',
        category: 'Món tối',
        minutes: 25,
        difficulty: 'Dễ',
        cost: 70000,
        servings: 2,
        description: '',
        ingredients: [
          RecipeIngredient('Nước mắm', 30, 'ml'),
        ],
        steps: const ['Kho cá'],
      );
      final plan = MealPlanResult(
        budget: 500000,
        members: 2,
        days: [
          [PlannedMeal(day: 0, slot: MealSlot.dinner, recipe: dish, cost: 70000)],
          for (int i = 1; i < 7; i++) [],
        ],
      );
      final fridge = [
        FridgeItem(
          id: 'f-sauce',
          name: 'Nước mắm',
          quantity: 1,
          unit: 'chai',
          expiry: DateTime.now().add(const Duration(days: 30)),
        ),
      ];
      final agg = MealPlanner.aggregatedIngredients(plan, fridge);
      final sauce = agg.firstWhere((e) => e.name == 'Nước mắm');
      expect(sauce.inFridge, isFalse);
      expect(sauce.needsFridgeCheck, isTrue);
      expect(sauce.dishNames, contains('Cá kho gừng'));
    });

    testWidgets('PlannerScreen week navigation, horizontal swipe & responsive Blackpink/Dark Liquid Glass matrix', (tester) async {
      final viewports = <Size>[
        const Size(360, 740),
        const Size(768, 1024),
        const Size(1280, 800),
      ];
      final state = AppState();
      addTearDown(state.dispose);
      state.generateMealPlan(600000, memberCount: 3, syncShopping: false, seed: 11);

      for (final size in viewports) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          SmartCookGlassScope(
            data: SmartCookGlassData(enabled: size.width < 500),
            child: SmartCookMotionScope(
              data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
              child: MaterialApp(
                theme: AppTheme.build(
                  size.width == 360 ? SmartCookSeason.blackpink : SmartCookSeason.classic,
                  size.width == 360 ? Brightness.dark : Brightness.light,
                ),
                home: Scaffold(body: PlannerScreen(state: state)),
              ),
            ),
          ),
        );
        await tester.pump();

        if (size.width == 360) {
          // Mặc định tự focus đúng ngày hôm nay trong tuần hiện tại, không cần bấm < > để dò
          final todayIdx = (DateTime.now().weekday - 1).clamp(0, 6);
          final todayLabel = ['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'CN'][todayIdx];
          expect(find.textContaining('Bữa ăn $todayLabel'), findsOneWidget);

          // Mở sheet Thêm món -> dùng SmartCookGlassSheetContainer(modal) không bị trong suốt xuyên chữ
          await tester.tap(find.text('Thêm món'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          final sheetContainer = tester.widget<SmartCookGlassSheetContainer>(
            find.byType(SmartCookGlassSheetContainer),
          );
          expect(sheetContainer.level, equals(LiquidGlassLevel.modal));
          await tester.tap(
            find.descendant(
              of: find.byType(SmartCookGlassSheetContainer),
              matching: find.byType(IconButton),
            ).first,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          // Vuốt ngang dải lịch 7 ngày & chuyển tuần kế tiếp -> hiện nút 'Hôm nay' để quay về tức thì
          await tester.drag(find.byKey(const ValueKey('planner-day-chips')), const Offset(160, 0));
          await tester.pump();
          final initialMonday = state.selectedWeekMonday;
          await tester.tap(find.byTooltip('Tuần sau'));
          await tester.pump();
          expect(state.selectedWeekMonday, equals(initialMonday.add(const Duration(days: 7))));
          await tester.scrollUntilVisible(
            find.text('Ngày này chưa có thực đơn.'),
            140,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Ngày này chưa có thực đơn.'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Hôm nay'),
            -140,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Hôm nay'), findsOneWidget);
          await tester.ensureVisible(find.text('Hôm nay'));
          await tester.tap(find.text('Hôm nay'));
          await tester.pump();
          expect(state.selectedWeekMonday, equals(initialMonday));
        }
        expect(tester.takeException(), isNull);
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });

  group('Module 6 - Shopping & Actual Cost Management', () {
    test('ShoppingItem.fromJson parses actualPrice and ApiService patches price', () async {
      final parsed = ShoppingItem.fromJson({
        'id': 's-1',
        'name': 'Cá hồi',
        'amount': 300,
        'unit': 'g',
        'price': 120000,
        'actualPrice': 98000,
        'bought': true,
        'sourceNote': 'Món tối',
      });
      expect(parsed.actualPrice, equals(98000));

      String? method;
      String? path;
      Map<String, dynamic>? sent;
      final client = MockClient((req) async {
        method = req.method;
        path = req.url.path;
        sent = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'item': {'id': 's-1', 'actualPrice': 95000}}),
          200,
        );
      });
      final api = ApiService(baseUrl: 'http://localhost:8080', client: client);
      final res = await api.updateShoppingItemPrice('s-1', 95000);
      expect(method, equals('PATCH'));
      expect(path, equals('/api/shopping/items/s-1/price'));
      expect(sent?['actualPrice'], equals(95000));
      expect(res['actualPrice'], equals(95000));
    });

    testWidgets('ShoppingScreen actualPrice dialog, comparison, budget alert, fridge deduction & substitutes on 393x852', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);
      state.weeklyBudget = 150000;
      state.fridgeItems = [
        FridgeItem(
          id: 'f1',
          name: 'Cà chua bi',
          quantity: 5,
          unit: 'quả',
          expiry: DateTime.now().add(const Duration(days: 3)),
        ),
      ];
      state.shoppingItems = [
        ShoppingItem(id: 's1', name: 'Cá hồi fillet', amount: 300, unit: 'g', price: 120000),
        ShoppingItem(id: 's2', name: 'Cà chua bi', amount: 4, unit: 'quả', price: 20000),
        ShoppingItem(id: 's3', name: 'Thịt bò', amount: 300, unit: 'g', price: 90000),
      ];

      await tester.pumpWidget(_wrapPhone(ShoppingScreen(state: state)));
      await tester.pump();

      expect(find.text('Tổng chi phí dự tính đi chợ'), findsOneWidget);
      expect(find.text('Còn thiếu 3 món cần mua'), findsOneWidget);
      expect(find.textContaining('Vượt ngân sách'), findsOneWidget);
      expect(find.text('So sánh chi phí dự kiến & thực tế'), findsOneWidget);

      // Deduct fridge matches
      await tester.tap(find.text('Trừ nguyên liệu đã có trong tủ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(state.shoppingItems.any((i) => i.name == 'Cà chua bi'), isFalse);
      expect(find.textContaining('Đã trừ 1 nguyên liệu có sẵn trong tủ lạnh.'), findsOneWidget);

      // Enter actualPrice via edit icon for Cá hồi fillet
      await tester.scrollUntilVisible(
        find.text('Cá hồi fillet'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Nhập giá thực tế').first);
      await tester.pump();
      expect(find.text('Nhập giá thực tế'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '100000');
      await tester.tap(find.text('Lưu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(state.shoppingItems.first.actualPrice, equals(100000));
      await tester.scrollUntilVisible(
        find.textContaining('Tiết kiệm:'),
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Tiết kiệm:'), findsWidgets);

      // Open cheaper substitute sheet for Thịt bò
      await tester.scrollUntilVisible(
        find.text('Thịt bò'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Thay thế rẻ hơn').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Thay thế rẻ hơn cho Thịt bò'), findsOneWidget);
      expect(find.text('Thịt heo nạc'), findsOneWidget);

      await tester.tap(find.text('Thịt heo nạc'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(state.shoppingItems.last.name, equals('Thịt heo nạc'));
      expect(state.shoppingItems.last.price, lessThan(90000));
      expect(tester.takeException(), isNull);
    });
  });

  group('Module 7 - Step Cooking Guide', () {
    testWidgets('StepCookingScreen parses step durations, tracks completed steps, shows contextual tips, troubleshooting & fullscreen on 393x852', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);

      final recipe = Recipe(
        id: 'r-cook-1',
        name: 'Cá hồi áp chảo xào rau',
        category: 'Bữa tối',
        minutes: 25,
        difficulty: 'Dễ',
        cost: 80000,
        servings: 2,
        description: 'Món ngon đủ chất',
        ingredients: [
          RecipeIngredient('Cá hồi', 200, 'g'),
          RecipeIngredient('Cải thìa', 200, 'g'),
        ],
        steps: [
          'Áp chảo cá hồi trong 4 phút đến khi da giòn vàng.',
          'Xào nhanh rau cải lửa lớn.',
          'Hầm nước dùng nhẹ 1 giờ nếu cần.',
        ],
      );

      await tester.pumpWidget(_wrapPhone(StepCookingScreen(recipe: recipe, state: state, servings: 2)));
      await tester.pump();

      // Step 1 duration parsed (4 phút -> 04:00) & total time chip
      expect(find.text('04:00'), findsOneWidget);
      expect(find.text('~4 phút'), findsOneWidget);
      expect(find.text('Tổng 25 phút'), findsOneWidget);
      expect(find.textContaining('Mẹo nấu ăn:'), findsOneWidget);

      // Mark step 1 completed
      await tester.tap(find.text('Đánh dấu bước đã xong'));
      await tester.pump();
      expect(find.textContaining('Xong 1/3'), findsOneWidget);

      // Open troubleshooting sheet
      await tester.scrollUntilVisible(
        find.text('Xử lý lỗi khi nấu?'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Xử lý lỗi khi nấu?'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Bị mặn'), findsOneWidget);
      expect(find.text('Bị cháy/khét'), findsOneWidget);
      expect(find.text('Nước dùng đục'), findsOneWidget);
      Navigator.of(tester.element(find.text('Bị mặn'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Open step overview sheet
      await tester.tap(find.byTooltip('Danh sách các bước'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Danh sách các bước'), findsOneWidget);
      await tester.tap(find.text('Bước 2'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Step 2 fallback duration ((1 + 1) * 120 = 240s = 04:00) & xào tip
      expect(find.text('04:00'), findsOneWidget);
      expect(find.textContaining('xào lửa lớn'), findsOneWidget);

      // Jump to Step 3 (1 giờ -> 60:00)
      await tester.tap(find.text('B3'));
      await tester.pump();
      expect(find.text('60:00'), findsOneWidget);
      expect(find.text('~1 giờ'), findsOneWidget);

      // Toggle fullscreen mode
      await tester.tap(find.text('Toàn màn hình'));
      await tester.pump();
      expect(find.text('Thu gọn'), findsOneWidget);
      await tester.tap(find.text('Thu gọn'));
      await tester.pump();
      expect(find.text('Toàn màn hình'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('StepCookingScreen shows neutral SVG action banner for intermediate steps and finished dish photo on last step', (tester) async {
      _setPhoneViewport(tester);
      final recipe = Recipe(
        id: 'r-chay-1',
        name: 'Bún Đậu Chay Thanh Đạm',
        category: 'Món chay',
        minutes: 30,
        difficulty: 'Dễ',
        cost: 45000,
        servings: 2,
        description: 'Món chay thanh đạm',
        ingredients: [RecipeIngredient('Đậu hũ', 200, 'g')],
        steps: const [
          'Rửa sạch rau sống và cắt đậu hũ thành miếng vừa ăn.',
          'Pha nước tương cùng đường, ớt băm và chút nước cốt chanh làm nước chấm.',
          'Bày bún, đậu chiên và rau ra mẹt rồi thưởng thức.',
        ],
      );

      await tester.pumpWidget(_wrapPhone(StepCookingScreen(recipe: recipe)));
      await tester.pump();

      // Bước 1: cắt/rửa -> minh họa SVG (chưa hiện ảnh thành phẩm)
      expect(find.textContaining('Minh họa thao tác'), findsOneWidget);
      expect(find.text('Bước cuối • Ảnh thành phẩm'), findsNothing);
      expect(find.text('Bước tiếp theo'), findsOneWidget);

      // Chuyển sang bước 2: pha nước chấm
      await tester.tap(find.text('Bước tiếp theo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Pha nước chấm & sốt'), findsOneWidget);
      expect(find.textContaining('Khuấy tan đường'), findsOneWidget);
      expect(find.byType(Image), findsNothing);

      // Chuyển sang bước cuối (bước 3): hiện ảnh thành phẩm thật
      await tester.tap(find.text('Bước tiếp theo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Bước cuối • Ảnh thành phẩm'), findsOneWidget);
      expect(find.text('Hoàn thành'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Module 8 - AI Cooking Assistant', () {
    test('ApiService.chatWithAi posts message and context', () async {
      Map<String, dynamic>? sentBody;
      final client = MockClient((req) async {
        sentBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'reply': 'Gợi ý món ngon'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final api = ApiService(baseUrl: 'http://localhost:8080', client: client);
      final res = await api.chatWithAi('Hôm nay nấu gì?', context: {'budget': 500000, 'members': 4});
      expect(sentBody?['message'], equals('Hôm nay nấu gì?'));
      expect((sentBody?['context'] as Map)['budget'], equals(500000));
      expect(res['reply'], equals('Gợi ý món ngon'));
    });

    testWidgets('AiScreen renders 8 quick chips with zero overflow on 393x852 and sends context-aware chat', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(AiScreen(state: state)));
      await tester.pump();

      expect(find.text('Hôm nay nấu gì?'), findsOneWidget);
      expect(find.text('Gợi ý từ nguyên liệu'), findsOneWidget);
      expect(find.text('Nhận diện ảnh tủ lạnh'), findsOneWidget);

      await tester.tap(find.text('Hôm nay nấu gì?'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.scrollUntilVisible(
        find.textContaining('Gợi ý cho'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Gợi ý cho'), findsWidgets);

      await tester.tap(find.text('Cứu món mặn/cháy'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.scrollUntilVisible(
        find.textContaining('Cách cứu món nhanh'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Cách cứu món nhanh'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AiScreen sends diets, likes, conversation history and renders GEMINI AI badge & follow-up chips', (tester) async {
      _setPhoneViewport(tester);
      final payloads = <Map<String, dynamic>>[];
      final client = MockClient((req) async {
        final decoded = jsonDecode(req.body) as Map<String, dynamic>;
        payloads.add(decoded);
        return http.Response(
          jsonEncode({
            'reply': 'Gợi ý món ít dầu:\n• Canh cải thìa nấu trứng (12 phút).',
            'richReply': '🍲 Gợi ý món ít dầu:\n• **Canh cải thìa nấu trứng** (**12 phút**) — thanh mát.\n💡 Mẹo nhỏ: Đổ trứng lúc nước sôi nhẹ.',
            'provider': 'gemini',
            'model': 'gemini-3.5-flash-lite',
            'suggestions': ['Hướng dẫn chi tiết hơn món 1', 'Thay cải thìa bằng rau gì?'],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final state = AppState(apiService: ApiService(baseUrl: 'http://localhost:8081', client: client))
        ..dietaryPreferences = DietaryPreferences(
          likes: ['Thanh đạm'],
          diets: ['ít dầu'],
        );
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(AiScreen(state: state)));
      await tester.pump();
      expect(find.text('AI SPRING BOOT'), findsOneWidget);

      await tester.tap(find.text('Hôm nay nấu gì?'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('GEMINI AI'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Canh cải thìa nấu trứng'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('**'), findsNothing);
      expect(find.textContaining('Canh cải thìa nấu trứng'), findsWidgets);
      final rich = tester.widget<RichText>(
        find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().contains('Canh cải thìa nấu trứng'),
        ).first,
      );
      bool hasBoldDish = false;
      rich.text.visitChildren((span) {
        if (span is TextSpan &&
            span.text == 'Canh cải thìa nấu trứng' &&
            span.style?.fontWeight == FontWeight.w700) {
          hasBoldDish = true;
        }
        return true;
      });
      expect(hasBoldDish, isTrue);
      expect(find.text('Hướng dẫn chi tiết hơn món 1'), findsOneWidget);
      expect((payloads.first['context'] as Map)['diets'], equals(['ít dầu']));
      expect((payloads.first['context'] as Map)['likes'], equals(['Thanh đạm']));

      // Tap follow-up suggestion -> sends history of turn 1
      await tester.tap(find.text('Hướng dẫn chi tiết hơn món 1'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      expect(payloads.length, 2);
      final sentHistory = payloads[1]['history'] as List<dynamic>;
      expect(sentHistory.length, 2);
      expect((sentHistory[0] as Map)['text'], equals('Hôm nay nấu gì?'));
      expect(tester.takeException(), isNull);
    });
  });

  group('Shopping Group Collapse & Cleanup Regression', () {
    testWidgets('ShoppingScreen collapses groups over 5 items and toggles expand', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);
      state.shoppingItems = List.generate(
        8,
        (i) => ShoppingItem(
          id: 'bulk-$i',
          name: 'Nguyên liệu mẫu ${i + 1}',
          amount: 1,
          unit: 'gói',
          price: 10000,
        ),
      );

      await tester.pumpWidget(_wrapPhone(ShoppingScreen(state: state)));
      await tester.pump();

      await tester.scrollUntilVisible(
        find.text('Nguyên liệu mẫu 1'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Nguyên liệu mẫu 1'), findsOneWidget);
      expect(find.text('Nguyên liệu mẫu 6'), findsNothing);
      expect(find.text('Xóa nhóm'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Xem thêm 3 món nữa'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Xem thêm 3 món nữa'), findsOneWidget);
      await tester.tap(find.text('Xem thêm 3 món nữa'));
      await tester.pump();

      await tester.scrollUntilVisible(
        find.textContaining('Thu gọn bớt'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Nguyên liệu mẫu 8'), findsOneWidget);
      expect(find.textContaining('Thu gọn bớt'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
