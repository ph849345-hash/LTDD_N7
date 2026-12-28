import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/core/meal_planner.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/family_group_screen.dart';
import 'package:smartcook/screens/home_screen.dart';
import 'package:smartcook/screens/meal_prep_timeline_screen.dart';
import 'package:smartcook/screens/monthly_report_screen.dart';
import 'package:smartcook/screens/receipt_scan_screen.dart';
import 'package:smartcook/screens/shopping_screen.dart';
import 'package:smartcook/screens/step_cooking_screen.dart';
import 'package:smartcook/screens/zero_waste_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/services/nutrition_api.dart';
import 'package:smartcook/services/offline_sync_service.dart';
import 'package:smartcook/services/voice_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/planner_calendar_bar.dart';

http.Response _jsonResponse(Object data, [int statusCode = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(data)),
      statusCode,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

Widget _wrapPhone(Widget child, {bool dark = false}) {
  return SmartCookMotionScope(
    data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
    child: MaterialApp(
      theme: dark ? AppTheme.dark : AppTheme.light,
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

Recipe _sampleRecipe(String id, String name, {int mins = 20}) => Recipe(
      id: id,
      name: name,
      category: 'Món trưa',
      minutes: mins,
      difficulty: 'Dễ',
      cost: 55000,
      servings: 2,
      description: 'Món ngon gia đình',
      ingredients: [
        RecipeIngredient('Thịt bò', 200, 'g'),
        RecipeIngredient('Hành lá', 2, 'nhánh'),
      ],
      steps: const [
        'Sơ chế và ướp thịt bò trong 10 phút.',
        'Xào thịt bò lửa lớn trong 3 phút.',
        'Trình bày ra đĩa và thưởng thức.',
      ],
    );

class _MockCookingVoiceService implements VoiceService {
  _MockCookingVoiceService(this.outcome);
  final VoiceListenOutcome outcome;

  @override
  bool get isSttSupported => true;

  @override
  bool get isTtsSupported => true;

  @override
  bool get isHandsFreeSupported => true;

  @override
  bool get isHandsFreeActive => false;

  @override
  Stream<VoiceHandsFreeEvent> get handsFreeStream =>
      const Stream<VoiceHandsFreeEvent>.empty();

  @override
  Future<bool> startHandsFree() async => true;

  @override
  Future<void> stopHandsFree() async {}

  @override
  Future<void> refreshCapabilities() async {}

  @override
  Future<Map<String, dynamic>> getDiagnostics() async => {
        'stt': true,
        'tts': true,
        'micGranted': outcome.errorCode != 'MIC_PERMISSION_DENIED',
        'viTtsReady': true,
        'guide': 'Mock voice ready',
      };

  @override
  Future<String?> listenVietnamese({
    String prompt = '',
    Duration timeout = const Duration(seconds: 8),
  }) async =>
      outcome.text;

  @override
  Future<VoiceListenOutcome> listenVietnameseWithFeedback({
    String prompt = '',
    Duration timeout = const Duration(seconds: 8),
  }) async =>
      outcome;

  @override
  Future<bool> speak(String text) async => true;

  @override
  Future<void> stopSpeaking() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NutritionApi.resetDemoCache();
  });

  tearDown(() {
    setDebugVoiceServiceOverride(null);
  });

  group('Advanced Kitchen Ecosystem Tests', () {
    testWidgets('HomeScreen shortcuts show Receipt Scanner + 4 default tiles and expand/collapse cleanly',
        (tester) async {
      _setPhoneViewport(tester);
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);
      state.displayName = 'Phúc';
      state.recipes = [_sampleRecipe('r1', 'Bò xào hành')];
      state.fridgeItems = [
        FridgeItem(
          id: 'f1',
          name: 'Cà chua',
          quantity: 3,
          unit: 'quả',
          expiry: DateTime.now().add(const Duration(days: 1)),
        ),
      ];

      await tester.pumpWidget(_wrapPhone(Scaffold(body: HomeScreen(state: state))));
      await tester.pump();

      expect(find.byKey(const ValueKey('home-shortcut-fridge')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-shortcut-planner')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-shortcut-shopping')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-shortcut-receipt')), findsOneWidget);
      expect(find.text('Quét hóa đơn'), findsOneWidget);

      // Các chức năng mở rộng ẩn mặc định cho tới khi bấm Hiện thêm
      expect(find.byKey(const ValueKey('home-shortcut-barcode')), findsNothing);
      expect(find.byKey(const ValueKey('home-shortcut-mealprep')), findsNothing);
      expect(find.byKey(const ValueKey('home-shortcut-zerowaste')), findsNothing);
      expect(find.byKey(const ValueKey('home-shortcut-family-group')), findsNothing);
      expect(find.byKey(const ValueKey('home-shortcut-monthly-report')), findsNothing);
      expect(find.byKey(const ValueKey('home-shortcuts-toggle-btn')), findsOneWidget);

      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('home-shortcuts-toggle-btn'))),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('home-shortcuts-toggle-btn')));
      await tester.pump();

      expect(find.byKey(const ValueKey('home-shortcut-barcode')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-shortcut-mealprep')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-shortcut-zerowaste')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-shortcut-family-group')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-shortcut-monthly-report')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-shortcut-learning')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-shortcut-ai')), findsOneWidget);
      expect(find.text('Thu gọn bớt chức năng'), findsOneWidget);

      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('home-shortcuts-toggle-btn'))),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('home-shortcuts-toggle-btn')));
      await tester.pump();

      expect(find.byKey(const ValueKey('home-shortcut-mealprep')), findsNothing);
      expect(find.byKey(const ValueKey('home-shortcuts-toggle-btn')), findsOneWidget);
      expect(find.text('Hiện thêm (7 chức năng)'), findsOneWidget);
    });

    testWidgets('StepCookingScreen supports parallel timers, wakelock toggle, and Vietnamese voice commands',
        (tester) async {
      _setPhoneViewport(tester);
      setDebugVoiceServiceOverride(
        _MockCookingVoiceService(const VoiceListenOutcome(text: 'Bước tiếp')),
      );
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);
      final recipe = _sampleRecipe('step-1', 'Bò lúc lắc');

      await tester.pumpWidget(
        _wrapPhone(StepCookingScreen(recipe: recipe, state: state, servings: 2)),
      );
      await tester.pump();

      expect(find.textContaining('Bước 1 / 3'), findsOneWidget);
      expect(find.byKey(const ValueKey('step-wakelock-btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('step-voice-cmd-btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('step-add-parallel-timer-btn')), findsOneWidget);

      // Thêm bộ hẹn giờ song song +3p
      final add3p = find.widgetWithText(ActionChip, '+3p song song');
      await Scrollable.ensureVisible(tester.element(add3p), alignment: 0.5);
      await tester.pump();
      await tester.tap(add3p);
      await tester.pump();

      expect(find.byKey(const ValueKey('step-parallel-timers-card')), findsOneWidget);
      expect(find.text('Hẹn giờ 3p'), findsOneWidget);
      expect(find.text('03:00'), findsOneWidget);

      // Kiểm tra đếm lùi 2 giây
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('02:58'), findsOneWidget);

      // Chuyển bước bằng giọng nói rảnh tay
      await tester.tap(find.byKey(const ValueKey('step-voice-cmd-btn')));
      await tester.pump();
      expect(find.textContaining('Bước 2 / 3'), findsOneWidget);
      // Chờ SnackBar trước đóng hẳn để SnackBar lỗi Micro kế tiếp hiển thị ngay
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 300));

      // Kiểm tra phản hồi rõ ràng khi micro bị từ chối quyền
      setDebugVoiceServiceOverride(
        _MockCookingVoiceService(const VoiceListenOutcome(
          errorCode: 'MIC_PERMISSION_DENIED',
          errorMessage: 'Ứng dụng chưa có quyền Micro. Hãy cấp quyền trong Cài đặt.',
        )),
      );
      await tester.tap(find.byKey(const ValueKey('step-voice-cmd-btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.textContaining('quyền Micro'), findsOneWidget);
    });

    testWidgets('OfflineSyncService queues offline shopping edits, shows ShoppingScreen banner, and replays online',
        (tester) async {
      _setPhoneViewport(tester);
      var online = false;
      var syncCalls = 0;

      final client = MockClient((req) async {
        if (!online) {
          throw Exception('Network unreachable');
        }
        syncCalls++;
        if (req.url.path.endsWith('/toggle')) {
          return _jsonResponse({'ok': true});
        }
        if (req.url.path.endsWith('/price')) {
          return _jsonResponse({'ok': true});
        }
        if (req.url.path == '/api/shopping/items' && req.method == 'GET') {
          return _jsonResponse({
            'items': [
              {
                'id': 'sp-1',
                'name': 'Thịt bò',
                'amount': 300,
                'unit': 'g',
                'price': 65000,
                'actualPrice': 62000,
                'bought': true,
              },
            ],
          });
        }
        return _jsonResponse({'ok': true});
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: client)..accessToken = 'jwt-token';
      final state = AppState(apiService: api)..isLoggedIn = true;
      addTearDown(state.dispose);

      final item = ShoppingItem(
        id: 'sp-1',
        name: 'Thịt bò',
        amount: 300,
        unit: 'g',
        price: 65000,
      );
      state.shoppingItems = [item];

      // Mạng mất -> tự lưu snapshot và đẩy vào hàng đợi offline
      await state.toggleBought(item);
      await state.updateShoppingItemPrice(item, 62000);
      expect(state.pendingOfflineOpsCount, 2);

      final cachedOps = await OfflineSyncService().loadPendingOps();
      expect(cachedOps.length, 2);
      final snap = await OfflineSyncService().loadShoppingSnapshot();
      expect(snap?.first.actualPrice, 62000);

      await tester.pumpWidget(_wrapPhone(ShoppingScreen(state: state)));
      await tester.pump();
      expect(find.byKey(const ValueKey('shopping-offline-sync-banner')), findsOneWidget);
      expect(find.textContaining('ngoại tuyến 2 thay đổi'), findsOneWidget);

      // Mạng có lại -> đồng bộ và xóa hàng đợi
      online = true;
      await Scrollable.ensureVisible(
        tester.element(find.text('Đồng bộ')),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(find.text('Đồng bộ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(syncCalls, greaterThanOrEqualTo(2));
      expect(state.pendingOfflineOpsCount, 0);
      expect(find.byKey(const ValueKey('shopping-offline-sync-banner')), findsNothing);
    });

    testWidgets('ReceiptScanScreen, ZeroWasteScreen, MealPrepTimeline, FamilyGroupScreen & MonthlyReportScreen render cleanly',
        (tester) async {
      _setPhoneViewport(tester);
      final client = MockClient((req) async {
        final p = req.url.path;
        if (p == '/api/kitchen/receipts') {
          return _jsonResponse({'receipts': []});
        }
        if (p == '/api/kitchen/zero-waste/summary') {
          return _jsonResponse({
            'impactLevel': 'Bếp Xanh Zero-Waste',
            'savedRatePercent': 92,
            'usedTimelyCount': 10,
            'rescuedExpiringCount': 4,
            'expiredWastedCount': 1,
            'estimatedSavedVnd': 240000,
            'estimatedWastedVnd': 18000,
            'recentEntries': [],
          });
        }
        if (p == '/api/kitchen/meal-prep-timeline') {
          return _jsonResponse({
            'totalMinutes': 22,
            'sequentialMinutes': 34,
            'savedMinutes': 12,
            'servings': 2,
            'steps': [
              {
                'index': 0,
                'phaseTitle': 'Sơ chế song song',
                'dishName': 'Canh bí đỏ & Bò xào',
                'instruction': 'Rửa sạch bí đỏ và thái lát thịt bò trước.',
                'startMinute': 0,
                'durationMinutes': 6,
              },
              {
                'index': 1,
                'phaseTitle': 'Đứng bếp',
                'dishName': 'Canh bí đỏ',
                'instruction': 'Đun sôi nồi canh bí đỏ trong 10 phút.',
                'startMinute': 6,
                'durationMinutes': 10,
              },
            ],
          });
        }
        if (p == '/api/family-group' && req.method == 'GET') {
          return _jsonResponse({'hasGroup': false});
        }
        if (p == '/api/family-group' && req.method == 'POST') {
          return _jsonResponse({
            'hasGroup': true,
            'group': {
              'name': 'Nhà mình',
              'inviteCode': 'SC9988',
              'sharedFridgeCount': 5,
              'sharedShoppingCount': 2,
            },
            'members': [
              {'name': 'Phúc', 'role': 'OWNER', 'isMe': true},
            ],
          });
        }
        if (p == '/api/kitchen/monthly-report') {
          return _jsonResponse({
            'days': 30,
            'periodStart': '2026-11-27',
            'periodEnd': '2026-12-27',
            'health': {'bmi': 21.8, 'bmiCategory': 'Bình thường', 'weightKg': 60.0, 'targetWeightKg': 58.0},
            'nutrition': {
              'loggedMealsCount': 24,
              'avgDailyCalories': 1850,
              'avgDailyProteinG': 72,
              'avgDailyCarbG': 215,
              'avgDailyFatG': 50,
            },
            'spending': {'plannedVnd': 2200000, 'actualVnd': 1980000, 'boughtItemsCount': 18},
            'zeroWaste': {'savedRatePercent': 92, 'estimatedSavedVnd': 240000},
          });
        }
        if (p == '/api/community/posts') {
          return _jsonResponse({'id': 'post-new'});
        }
        return _jsonResponse({'ok': true});
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: client)..accessToken = 'jwt';
      final state = AppState(apiService: api)..isLoggedIn = true;
      addTearDown(state.dispose);

      // 1. ReceiptScanScreen (Light mode)
      await tester.pumpWidget(_wrapPhone(ReceiptScanScreen(state: state)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('receipt-add-manual-btn')));
      await tester.pumpAndSettle();
      final dialogFields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
      await tester.enterText(dialogFields.at(0), 'Thịt ba chỉ');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('receipt-confirm-btn')), findsOneWidget);

      // 2. ZeroWasteScreen
      await tester.pumpWidget(_wrapPhone(ZeroWasteScreen(state: state)));
      await tester.pumpAndSettle();
      expect(find.text('92%'), findsOneWidget);
      expect(find.text('Bếp Xanh Zero-Waste'), findsOneWidget);

      // 3. PlannerDayTimelineSection 'Nấu cả mâm' + MealPrepTimelineScreen
      var startedMealPrep = false;
      final rA = _sampleRecipe('a1', 'Canh bí đỏ', mins: 18);
      final rB = _sampleRecipe('b1', 'Bò xào hành', mins: 12);
      state.recipes = [rA, rB];
      await tester.pumpWidget(
        _wrapPhone(
          Scaffold(
            body: SingleChildScrollView(
              child: PlannerDayTimelineSection(
                dayIndex: 0,
                dayLabel: 'Thứ 2',
                dayDate: DateTime(2026, 12, 27),
                dayMeals: [
                  PlannedMeal(day: 0, slot: MealSlot.lunch, recipe: rA, cost: 35000),
                  PlannedMeal(day: 0, slot: MealSlot.dinner, recipe: rB, cost: 65000),
                ],
                activeMembers: 2,
                onOpenRecipe: (_) {},
                onSwapMeal: (_, __) {},
                onRemoveMeal: (_, __) {},
                onAddDishToSlot: (_) {},
                onGenerateDayAi: () {},
                onStartMealPrep: () => startedMealPrep = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('planner-cook-full-meal-btn')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('planner-cook-full-meal-btn')));
      expect(startedMealPrep, isTrue);

      await tester.pumpWidget(
        _wrapPhone(MealPrepTimelineScreen(state: state, initialDishes: [rA, rB], servings: 2)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('22 phút'), findsOneWidget);
      expect(find.textContaining('Sơ chế song song'), findsOneWidget);

      // 4. FamilyGroupScreen (Dark mode)
      await tester.pumpWidget(_wrapPhone(FamilyGroupScreen(state: state), dark: true));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('family-create-btn')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('family-create-btn')));
      await tester.pumpAndSettle();
      expect(find.text('SC9988'), findsOneWidget);
      expect(find.byKey(const ValueKey('family-leave-btn')), findsOneWidget);

      // 5. MonthlyReportScreen (Dark mode)
      await tester.pumpWidget(_wrapPhone(MonthlyReportScreen(state: state), dark: true));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('report-export-png-btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('report-copy-btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('report-share-community-btn')), findsOneWidget);
      expect(find.textContaining('1850 kcal'), findsOneWidget);
    });
  });
}
