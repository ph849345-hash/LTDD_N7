import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/core/meal_planner.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/fridge_screen.dart';
import 'package:smartcook/screens/meal_prep_timeline_screen.dart';
import 'package:smartcook/screens/monthly_report_screen.dart';
import 'package:smartcook/screens/profile_screen.dart';
import 'package:smartcook/screens/shopping_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/services/engagement_api.dart';
import 'package:smartcook/services/kitchen_platform_service.dart';
import 'package:smartcook/services/nutrition_api.dart';
import 'package:smartcook/services/offline_sync_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/barcode_scanner_sheet.dart';
import 'package:smartcook/widgets/floating_cooking_timer_bar.dart';
import 'package:smartcook/widgets/offline_sync_banner.dart';
import 'package:smartcook/widgets/server_connection_sheet.dart';

http.Response _jsonResp(Object data, [int statusCode = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(data)),
      statusCode,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

Widget _wrapPhone(Widget child) => SmartCookMotionScope(
      data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
      child: MaterialApp(
        theme: AppTheme.light,
        home: child,
      ),
    );

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class _TestKitchenPlatformService implements KitchenPlatformService {
  String? liveBarcodeToReturn = '8935049500544';
  int liveScanCalls = 0;
  int keepScreenOnCalls = 0;
  int timerAlertCalls = 0;
  final List<Map<String, dynamic>> widgetUpdates = [];

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    keepScreenOnCalls++;
  }

  @override
  Future<void> triggerTimerDoneAlert({
    required String title,
    required String body,
  }) async {
    timerAlertCalls++;
  }

  @override
  Future<bool> showLocalReminder({
    required int id,
    required String title,
    required String body,
  }) async =>
      true;

  @override
  Future<bool> ensureNotificationPermission() async => true;

  @override
  Future<bool> scheduleBackgroundSync({int intervalMinutes = 360}) async => true;

  @override
  Future<bool> scheduleReminderAfter({
    required int id,
    required int delaySeconds,
    required String title,
    required String body,
  }) async =>
      true;

  @override
  Future<bool> shareText({required String subject, required String text}) async => true;

  @override
  Future<bool> shareImage({
    required Uint8List bytes,
    required String fileName,
    String caption = '',
  }) async =>
      true;

  @override
  Future<String?> scanLiveBarcode() async {
    liveScanCalls++;
    return liveBarcodeToReturn;
  }

  @override
  Future<LiveBarcodeCapture?> scanLiveBarcodeCapture() async {
    final code = await scanLiveBarcode();
    if (code == null || code.trim().isEmpty) return null;
    return LiveBarcodeCapture(barcode: code.trim());
  }

  @override
  Future<String?> captureCameraPhoto({int maxWidth = 1920, int imageQuality = 90}) async => null;

  @override
  Future<void> updateHomeWidget({
    required String mealHeadline,
    required String mealSubline,
    required int expiringCount,
    required String expiringPreview,
    required int shoppingPendingCount,
  }) async {
    widgetUpdates.add({
      'mealHeadline': mealHeadline,
      'mealSubline': mealSubline,
      'expiringCount': expiringCount,
      'expiringPreview': expiringPreview,
      'shoppingPendingCount': shoppingPendingCount,
    });
  }
}

Recipe _sampleRecipe(String id, String name, int minutes, List<RecipeIngredient> ings) => Recipe(
      id: id,
      name: name,
      category: 'Món mặn',
      minutes: minutes,
      difficulty: 'Dễ',
      cost: 45000,
      servings: 2,
      description: 'Món ngon gia đình $name',
      ingredients: ings,
      steps: const ['Sơ chế nguyên liệu', 'Nấu chín đều và nêm nếm', 'Dọn ra đĩa nóng'],
      stepDurations: const [4, 10, 2],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _TestKitchenPlatformService platform;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NutritionApi.resetDemoCache();
    platform = _TestKitchenPlatformService();
    setDebugKitchenPlatformOverride(platform);
  });

  tearDown(() {
    setDebugKitchenPlatformOverride(null);
  });

  group('SmartCook 8 Kitchen & Ecosystem Upgrades', () {
    testWidgets('1. BarcodeScannerSheet live camera scan triggers lookup cleanly', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(Scaffold(body: BarcodeScannerSheet(state: state))));
      await tester.pump();

      expect(find.byKey(const ValueKey('barcode-live-scan-btn')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('barcode-live-scan-btn')));
      await tester.pump(const Duration(milliseconds: 450));

      expect(platform.liveScanCalls, 1);
      expect(find.text('Nước mắm Nam Ngư 500ml'), findsOneWidget);
    });

    testWidgets('2. FloatingCookingTimerBar ticks, pauses, resumes & dismisses cleanly',
        (tester) async {
      _setPhoneViewport(tester);
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapPhone(
          Scaffold(
            body: Column(
              children: [FloatingCookingTimerBar(state: state)],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('floating-cooking-timer-bar')), findsNothing);

      final r = _sampleRecipe('r-timer', 'Trứng chiên hành', 10, const []);
      final entry = state.startCookingTimer(
        id: 'timer-step-1',
        recipe: r,
        label: 'Áp chảo mặt vàng',
        totalSeconds: 120,
        isMainStep: true,
        stepIndex: 1,
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('floating-cooking-timer-bar')), findsOneWidget);
      expect(find.text('Áp chảo mặt vàng'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      expect(entry.remainingSeconds, 118);

      await tester.tap(find.byKey(const ValueKey('floating-timer-toggle-btn')));
      await tester.pump();
      expect(state.cookingTimers.first.isRunning, isFalse);

      await tester.tap(find.byKey(const ValueKey('floating-timer-close-btn')));
      await tester.pump();
      expect(find.byKey(const ValueKey('floating-cooking-timer-bar')), findsNothing);
    });

    testWidgets('3. ServerConnectionSheet displays saved recent server IPs and allows switching & deleting',
        (tester) async {
      _setPhoneViewport(tester);
      SharedPreferences.setMockInitialValues({
        'smartcook_recent_server_urls_v1': [
          'http://10.52.202.102:8081',
          'http://192.168.1.55:8081',
        ],
      });

      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/health') {
          return _jsonResp({'status': 'UP'});
        }
        return _jsonResp({});
      });

      final state = AppState(apiService: ApiService(baseUrl: '', client: mockHttp));
      await state.loadPreferences();
      addTearDown(state.dispose);

      expect(state.recentServerUrls.length, 2);

      await tester.pumpWidget(_wrapPhone(Scaffold(body: ServerConnectionSheet(state: state))));
      await tester.pump();

      expect(find.byKey(const ValueKey('server-recent-hosts-wrap')), findsOneWidget);
      expect(find.text('ZeroTier • 10.52.202.102'), findsOneWidget);
      expect(find.text('LAN • 192.168.1.55'), findsOneWidget);

      await state.removeRecentServerUrl('http://192.168.1.55:8081');
      await tester.pump();
      expect(state.recentServerUrls, ['http://10.52.202.102:8081']);
    });

    testWidgets('4. OfflineSyncService & OfflineSyncBanner queue & replay diary/learning/cooking ops',
        (tester) async {
      _setPhoneViewport(tester);
      final calledEndpoints = <String>[];
      final mockHttp = MockClient((req) async {
        calledEndpoints.add('${req.method} ${req.url.path}');
        if (req.url.path == '/api/nutrition/diary' && req.method == 'POST') {
          return _jsonResp({'id': 'srv-diary-1', 'foodName': 'Phở bò tái'});
        }
        if (req.url.path == '/api/nutrition/diary/diary-old-9' && req.method == 'DELETE') {
          return _jsonResp({'deleted': true});
        }
        if (req.url.path == '/api/learning/lessons/lesson-vn-1/complete' && req.method == 'POST') {
          return _jsonResp({'completed': true});
        }
        if (req.url.path == '/api/nutrition/cooking/complete' && req.method == 'POST') {
          return _jsonResp({
            'cookingSessionId': 'cook-sess-1',
            'eatenServings': 1.0,
            'eatenWeightGrams': 250.0,
            'fridgeDeducted': true,
            'alreadyDeducted': false,
            'diarySaved': true,
            'recipeNutrition': {
              'perServing': {'calories': 420.0, 'protein': 24.0, 'carb': 48.0, 'fat': 12.0},
              'totalForRecipe': {'calories': 840.0, 'protein': 48.0, 'carb': 96.0, 'fat': 24.0},
            },
            'eatenNutrition': {'calories': 420.0, 'protein': 24.0, 'carb': 48.0, 'fat': 12.0},
          });
        }
        return _jsonResp({});
      });

      final api = ApiService(baseUrl: 'http://127.0.0.1:8081', client: mockHttp);
      api.accessToken = 'jwt-sync-test';
      final state = AppState(apiService: api);
      state.isLoggedIn = true;
      addTearDown(state.dispose);

      await state.enqueueOfflineDiaryAdd(
        clientTempId: 'offline-diary-1',
        payload: {'foodName': 'Phở bò tái', 'calories': 420, 'mealType': 'Bữa sáng'},
      );
      await state.enqueueOfflineDiaryDelete('diary-old-9');
      await state.enqueueOfflineRecipeComplete({
        'cookingSessionId': 'cook-sess-1',
        'recipeId': 'r-1',
        'recipeName': 'Cơm tấm sườn',
        'cookedServings': 2,
        'eatenServings': 1.0,
        'mealType': 'Bữa trưa',
        'deductFridge': true,
        'saveToDiary': true,
      });
      await OfflineSyncService().enqueuePendingOp({
        'type': 'learning_lesson_complete',
        'itemId': 'lesson-vn-1',
      });
      state.pendingOfflineOpsCount = (await OfflineSyncService().loadPendingOps()).length;
      expect(state.pendingOfflineOpsCount, 4);

      await tester.pumpWidget(_wrapPhone(Scaffold(body: OfflineSyncBanner(state: state))));
      await tester.pump();
      expect(find.byKey(const ValueKey('offline-sync-banner')), findsOneWidget);
      expect(find.textContaining('4 thay đổi ngoại tuyến'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('offline-sync-now-btn')));
      await tester.pumpAndSettle();

      expect(state.pendingOfflineOpsCount, 0);
      expect(calledEndpoints, contains('POST /api/nutrition/diary'));
      expect(calledEndpoints, contains('DELETE /api/nutrition/diary/diary-old-9'));
      expect(calledEndpoints, contains('POST /api/learning/lessons/lesson-vn-1/complete'));
      expect(calledEndpoints, contains('POST /api/nutrition/cooking/complete'));
    });

    testWidgets('5. Pantry Staples excludes available staples in MealPlanner and pushes missing item on Mark Out',
        (tester) async {
      _setPhoneViewport(tester);
      final state = AppState(apiService: ApiService(baseUrl: ''));
      await state.loadPreferences();
      addTearDown(state.dispose);

      expect(state.pantryStaples.any((s) => s.name == 'Nước mắm' && s.inStock), isTrue);

      final r = _sampleRecipe('r-pantry', 'Cá kho tộ', 25, [
        RecipeIngredient('Cá ba sa', 300, 'g'),
        RecipeIngredient('Nước mắm', 2, 'muỗng canh'),
      ]);
      final plan = MealPlanResult(
        days: [
          [PlannedMeal(day: 0, slot: MealSlot.dinner, recipe: r, cost: 45000)],
        ],
        budget: 500000,
        members: 2,
      );

      final summary = MealPlanner.aggregatedIngredients(
        plan,
        const [],
        availableStapleNames: state.availableStapleNames,
      );
      final fishSauce = summary.firstWhere((e) => e.name == 'Nước mắm');
      expect(fishSauce.inStaple, isTrue);

      final shoppingNeeds = MealPlanner.shoppingNeeds(
        plan,
        const [],
        availableStapleNames: state.availableStapleNames,
      );
      expect(shoppingNeeds.any((n) => n.name == 'Nước mắm'), isFalse);
      expect(shoppingNeeds.any((n) => n.name == 'Cá ba sa'), isTrue);

      await tester.pumpWidget(_wrapPhone(Scaffold(body: FridgeScreen(state: state))));
      await tester.pump();
      expect(find.byKey(const ValueKey('pantry-staples-card')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('pantry-staples-toggle-btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('pantry-mark-out-Nước mắm')));
      await tester.pumpAndSettle();

      expect(
        state.pantryStaples.firstWhere((s) => s.name == 'Nước mắm').inStock,
        isFalse,
      );
      expect(state.shoppingItems.any((i) => i.name == 'Nước mắm'), isTrue);
    });

    testWidgets('6. MealPrepTimelineScreen Reverse Mode computes wall-clock schedule for 18:30',
        (tester) async {
      _setPhoneViewport(tester);
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      final r1 = _sampleRecipe('r1', 'Thịt kho trứng', 25, const []);
      final r2 = _sampleRecipe('r2', 'Canh rau ngót', 15, const []);
      state.recipes = [r1, r2];

      await tester.pumpWidget(
        _wrapPhone(MealPrepTimelineScreen(state: state, initialDishes: [r1, r2], servings: 2)),
      );
      await tester.pumpAndSettle();

      // Mặc định đã bật Chế độ tính giờ ngược cho bữa tối 18:30
      expect(find.byKey(const ValueKey('reverse-timeline-controls')), findsOneWidget);
      expect(find.byKey(const ValueKey('reverse-pick-time-btn')), findsOneWidget);
      expect(find.textContaining('Bắt đầu vào bếp lúc'), findsOneWidget);
      expect(find.textContaining('đúng 18:30'), findsWidgets);

      // Tắt đi -> quay về tính xuôi từ phút 00, rồi bật lại -> hiện lại 18:30
      await tester.ensureVisible(find.byKey(const ValueKey('reverse-timeline-switch')));
      await tester.tap(find.byKey(const ValueKey('reverse-timeline-switch')));
      await tester.pumpAndSettle();
      expect(find.text('Đang tính xuôi từ phút 00'), findsOneWidget);
      expect(find.byKey(const ValueKey('reverse-pick-time-btn')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('reverse-timeline-switch')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reverse-pick-time-btn')), findsOneWidget);
      expect(find.textContaining('đúng 18:30'), findsWidgets);
    });

    testWidgets('7. LearnedIngredientPrices displays hints on ShoppingScreen & section on MonthlyReportScreen',
        (tester) async {
      _setPhoneViewport(tester);
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      state.learnedPrices = [
        const LearnedIngredientPrice(
          name: 'Nước mắm Nam Ngư',
          normalizedName: 'nuoc mam nam ngu',
          unit: 'chai',
          latestUnitPriceVnd: 28000,
          avgUnitPriceVnd: 28000,
          preferredStore: 'WinMart',
          sampleCount: 3,
          lastPurchasedDate: '2026-12-28',
        ),
      ];
      state.shoppingItems.add(
        ShoppingItem(
          id: 'shop-lp-1',
          name: 'Nước mắm Nam Ngư',
          amount: 1,
          unit: 'chai',
          price: 0,
        ),
      );

      expect(state.findLearnedPrice('Nước mắm Nam Ngư')?.avgUnitPriceVnd, 28000);

      await tester.pumpWidget(_wrapPhone(ShoppingScreen(state: state)));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.textContaining('Giá quen mua: ~28.000 đ/chai • WinMart'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Giá quen mua: ~28.000 đ/chai • WinMart'), findsOneWidget);

      await tester.pumpWidget(_wrapPhone(MonthlyReportScreen(state: state)));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.textContaining('Đơn giá thực tế đã học từ hóa đơn'), findsOneWidget);
      expect(find.textContaining('WinMart'), findsWidgets);
    });

    test('8. AppState triggers Android Home Widget updates with live fridge/shopping/meal data',
        () async {
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      state.fridgeItems.add(
        FridgeItem(
          id: 'f-exp-1',
          name: 'Thịt ba chỉ',
          quantity: 300,
          unit: 'g',
          expiry: DateTime.now().add(const Duration(days: 1)),
        ),
      );
      await state.addShoppingItem('Cà chua', 3, 'quả', 12000);

      expect(platform.widgetUpdates, isNotEmpty);
      final lastUpdate = platform.widgetUpdates.last;
      expect(lastUpdate['expiringCount'], greaterThanOrEqualTo(1));
      expect(lastUpdate['expiringPreview'].toString(), contains('Thịt ba chỉ'));
      expect(lastUpdate['shoppingPendingCount'], greaterThanOrEqualTo(1));
    });

    testWidgets(
        '9. ProfileScreen syncs newly published Community post immediately and supports pull-to-refresh from header & posts list',
        (tester) async {
      _setPhoneViewport(tester);
      int userPostsFetchCount = 0;
      bool serverHasSecondPost = false;

      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/profile') {
          return _jsonResp({
            'profile': {
              'id': 'u-phuc',
              'fullName': 'Nguyễn Hoàng Phúc',
              'username': 'phucnguyen',
              'postsCount': serverHasSecondPost ? 2 : 0,
              'recipesCount': 0,
              'followersCount': 12,
              'followingCount': 5,
            },
          });
        }
        if (req.url.path == '/api/stories') {
          return _jsonResp({'stories': []});
        }
        if (req.url.path == '/api/community/posts') {
          return _jsonResp({'posts': [], 'hasMore': false, 'page': 0});
        }
        if (req.url.path == '/api/community/users/u-phuc/posts') {
          userPostsFetchCount++;
          final posts = serverHasSecondPost
              ? [
                  {
                    'id': 'post-trung-op-la',
                    'authorId': 'u-phuc',
                    'authorName': 'Nguyễn Hoàng Phúc',
                    'postType': 'recipe',
                    'title': 'Công thức: trứng ốp la rim chua ngọt',
                    'dishName': 'trứng ốp la rim chua ngọt',
                    'content': '[trứng ốp la rim chua ngọt] mn tham khảo thử món này nhé @@@',
                    'privacy': 'public',
                    'isOwner': true,
                    'likes': 0,
                    'commentsCount': 0,
                  },
                ]
              : <Map<String, dynamic>>[];
          return _jsonResp({'posts': posts, 'hasMore': false, 'page': 0});
        }
        if (req.url.path == '/api/community/users/u-phuc/recipes') {
          return _jsonResp({'recipes': []});
        }
        return _jsonResp({});
      });

      final api = ApiService(baseUrl: 'http://127.0.0.1:8081', client: mockHttp);
      api.accessToken = 'jwt-phuc';
      final state = AppState(apiService: api);
      state.isLoggedIn = true;
      state.currentUserId = 'u-phuc';
      state.displayName = 'Nguyễn Hoàng Phúc';
      state.myProfile = UserProfile(
        id: 'u-phuc',
        fullName: 'Nguyễn Hoàng Phúc',
        username: 'phucnguyen',
      );
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(Scaffold(body: ProfileScreen(state: state))));
      await tester.pumpAndSettle();

      final initialFetches = userPostsFetchCount;
      expect(initialFetches, greaterThanOrEqualTo(1));
      expect(find.text('Kéo xuống để làm mới'), findsOneWidget);
      expect(find.text('Chưa có bài viết nào', skipOffstage: false), findsOneWidget);

      // Simulate server gaining a new post and user pulling down from the top header (NestedScrollView depth 0)
      serverHasSecondPost = true;
      await tester.fling(find.byType(NestedScrollView), const Offset(0, 340), 900);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(userPostsFetchCount, greaterThan(initialFetches));
      expect(find.text('Công thức: trứng ốp la rim chua ngọt'), findsOneWidget);

      // Also test pulling down directly inside the Bài viết tab (inner ListView RefreshIndicator)
      final beforeInnerPull = userPostsFetchCount;
      final innerList = find.byWidgetPredicate(
        (w) =>
            w is ListView &&
            w.scrollDirection == Axis.vertical &&
            w.physics is AlwaysScrollableScrollPhysics,
      );
      expect(innerList, findsOneWidget);
      await tester.fling(innerList, const Offset(0, 340), 900);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(userPostsFetchCount, greaterThan(beforeInnerPull));

      // Also verify instant local sync when user creates another typed post without reloading
      final liveCreated = EngagementApi.parsePost({
        'id': 'post-instant-2',
        'authorId': 'u-phuc',
        'authorName': 'Nguyễn Hoàng Phúc',
        'postType': 'recipe',
        'title': 'Công thức: Canh chua cá lóc',
        'dishName': 'Canh chua cá lóc',
        'content': 'Món ngon bữa tối',
        'privacy': 'public',
        'isOwner': true,
      });
      state.registerPublishedPost(liveCreated);
      await tester.pump();
      expect(find.text('Công thức: Canh chua cá lóc'), findsOneWidget);

      // Advance past the 3s status banner auto-dismiss timer so no pending timers remain
      await tester.pump(const Duration(seconds: 4));
    });
  });
}
