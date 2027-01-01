import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/auth_screen.dart';
import 'package:smartcook/screens/family_group_screen.dart';
import 'package:smartcook/screens/fridge_screen.dart';
import 'package:smartcook/screens/step_cooking_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/services/kitchen_platform_service.dart';
import 'package:smartcook/services/nutrition_api.dart';
import 'package:smartcook/services/offline_sync_service.dart';
import 'package:smartcook/services/voice_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/barcode_scanner_sheet.dart';
import 'package:smartcook/widgets/kitchen_share_sheet.dart';
import 'package:smartcook/widgets/scan_overlay.dart';

http.Response _jsonResp(Object data, [int statusCode = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(data)),
      statusCode,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

Widget _wrapPhone(Widget child) => SmartCookMotionScope(
      data: const SmartCookMotionData(userEnabled: true, systemDisableAnimations: false),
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

class _FakeHandsFreeVoiceService implements VoiceService {
  final StreamController<VoiceHandsFreeEvent> controller =
      StreamController<VoiceHandsFreeEvent>.broadcast();
  final List<String> spokenTexts = [];
  bool _active = false;

  @override
  bool get isSttSupported => true;

  @override
  bool get isTtsSupported => true;

  @override
  bool get isHandsFreeSupported => true;

  @override
  bool get isHandsFreeActive => _active;

  @override
  Stream<VoiceHandsFreeEvent> get handsFreeStream => controller.stream;

  @override
  Future<void> refreshCapabilities() async {}

  @override
  Future<Map<String, dynamic>> getDiagnostics() async => {
        'stt': true,
        'tts': true,
        'micGranted': true,
        'viTtsReady': true,
        'handsFree': true,
      };

  @override
  Future<String?> listenVietnamese({
    String prompt = '',
    Duration timeout = const Duration(seconds: 8),
  }) async =>
      null;

  @override
  Future<VoiceListenOutcome> listenVietnameseWithFeedback({
    String prompt = '',
    Duration timeout = const Duration(seconds: 8),
  }) async =>
      const VoiceListenOutcome(text: '');

  @override
  Future<bool> startHandsFree() async {
    _active = true;
    controller.add(const VoiceHandsFreeEvent.state(
      active: true,
      status: 'Đang lắng nghe liên tục...',
    ));
    return true;
  }

  @override
  Future<void> stopHandsFree() async {
    _active = false;
    controller.add(const VoiceHandsFreeEvent.state(
      active: false,
      status: 'Đã tắt chế độ rảnh tay',
    ));
  }

  @override
  Future<bool> speak(String text) async {
    spokenTexts.add(text);
    return true;
  }

  @override
  Future<void> stopSpeaking() async {}
}

class _FakeKitchenPlatformService implements KitchenPlatformService {
  String? lastSharedSubject;
  String? lastSharedText;
  String? lastImageFileName;
  int? lastImageByteLength;
  int? scheduledBackgroundInterval;
  final List<int> scheduledReminderDelays = [];
  String? liveBarcodeResult = '8935049500544';
  int liveBarcodeCalls = 0;
  final List<Map<String, dynamic>> widgetUpdates = [];

  @override
  Future<void> setKeepScreenOn(bool enabled) async {}

  @override
  Future<void> triggerTimerDoneAlert({
    required String title,
    required String body,
  }) async {}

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
  Future<bool> scheduleBackgroundSync({int intervalMinutes = 360}) async {
    scheduledBackgroundInterval = intervalMinutes;
    return true;
  }

  @override
  Future<bool> scheduleReminderAfter({
    required int id,
    required int delaySeconds,
    required String title,
    required String body,
  }) async {
    scheduledReminderDelays.add(delaySeconds);
    return true;
  }

  @override
  Future<bool> shareText({required String subject, required String text}) async {
    lastSharedSubject = subject;
    lastSharedText = text;
    return true;
  }

  @override
  Future<bool> shareImage({
    required Uint8List bytes,
    required String fileName,
    String caption = '',
  }) async {
    lastImageFileName = fileName;
    lastImageByteLength = bytes.length;
    return true;
  }

  @override
  Future<String?> scanLiveBarcode() async {
    liveBarcodeCalls++;
    return liveBarcodeResult;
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String? clipboardCopied;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NutritionApi.resetDemoCache();
    clipboardCopied = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map?;
        clipboardCopied = args?['text']?.toString();
      } else if (call.method == 'Clipboard.getData') {
        return {'text': clipboardCopied};
      }
      return null;
    });
  });

  tearDown(() {
    setDebugVoiceServiceOverride(null);
    setDebugKitchenPlatformOverride(null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('Advanced Scanner, Barcode, Offline Sync, Share & Hands-Free Tests', () {
    testWidgets('SmartCookScanOverlay renders laser viewfinder & 4-stage pipeline for receipt/fridge/barcode',
        (tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        _wrapPhone(
          const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: SmartCookScanOverlay(
                mode: SmartCookScanMode.receipt,
                barcodeHint: '8934673100124',
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Đang phân tích hóa đơn bằng AI Vision'), findsOneWidget);
      expect(find.text('1/4'), findsOneWidget);
      expect(find.text('Chuẩn hóa ánh sáng & làm nét hóa đơn'), findsWidgets);

      // Advance stage timer
      await tester.pump(const Duration(milliseconds: 1050));
      expect(find.text('2/4'), findsOneWidget);
    });

    testWidgets('BarcodeScannerSheet validates GS1, looks up VN catalog offline, and adds to Fridge & Diary',
        (tester) async {
      _setPhoneViewport(tester);
      expect(isValidGs1Barcode('8935049500544'), isTrue);
      expect(isValidGs1Barcode('8934563138165'), isTrue);
      expect(isValidGs1Barcode('8935049500549'), isFalse);

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapPhone(Scaffold(body: FridgeScreen(state: state))),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('fridge-barcode-btn')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('fridge-barcode-btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.text('Quét mã vạch sản phẩm'), findsOneWidget);

      // Lookup offline VN seeded product with valid GS1 check digit (Nước mắm Nam Ngư)
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('barcode-code-input'))),
        alignment: 0.3,
      );
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('barcode-code-input')),
        '8935049500544',
      );
      await tester.pump();
      expect(find.text('Checksum GS1 hợp lệ ✓'), findsOneWidget);

      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('barcode-lookup-btn'))),
        alignment: 0.3,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('barcode-lookup-btn')));
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.text('Nước mắm Nam Ngư 500ml'), findsOneWidget);
      expect(find.text('GS1 ✓'), findsOneWidget);

      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('barcode-add-fridge-btn'))),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('barcode-add-fridge-btn')));
      await tester.pump(const Duration(milliseconds: 350));

      expect(
        state.fridgeItems.any((e) => e.name.contains('Nam Ngư')),
        isTrue,
      );
    });

    testWidgets('BarcodeScannerSheet supports custom barcode creation when product is not found',
        (tester) async {
      _setPhoneViewport(tester);
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapPhone(Scaffold(body: BarcodeScannerSheet(state: state))),
      );
      await tester.pump();

      await tester.enterText(
        find.byKey(const ValueKey('barcode-code-input')),
        '8939999888871',
      );
      await tester.tap(find.byKey(const ValueKey('barcode-lookup-btn')));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byKey(const ValueKey('barcode-custom-name')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('barcode-custom-name')),
        'Nước dừa tươi đóng hộp 330ml',
      );
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('barcode-save-custom-btn'))),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('barcode-save-custom-btn')));
      await tester.pump(const Duration(milliseconds: 350));

      expect(
        state.fridgeItems.any((e) => e.name == 'Nước dừa tươi đóng hộp 330ml'),
        isTrue,
      );
    });

    test('OfflineSyncService caches Fridge/MealPlan/FoodDiary & replays pending Fridge ops online',
        () async {
      final sync = OfflineSyncService();
      final testItem = FridgeItem(
        id: 'offline-fridge-1',
        name: 'Cà rốt hữu cơ',
        quantity: 2,
        unit: 'củ',
        expiry: DateTime.now().add(const Duration(days: 5)),
        category: 'Rau củ',
      );
      await sync.saveFridgeSnapshot([testItem]);
      final restoredFridge = await sync.loadFridgeSnapshot();
      expect(restoredFridge, isNotNull);
      expect(restoredFridge!.length, 1);
      expect(restoredFridge.first.name, 'Cà rốt hữu cơ');

      final diaryJson = {
        'date': '2026-12-28',
        'totals': {'calories': 620.0, 'protein': 25.0, 'carb': 80.0, 'fat': 18.0},
        'goal': {'dailyCalories': 2000, 'proteinG': 90, 'carbG': 240, 'fatG': 65},
        'entries': [],
      };
      await sync.saveDiaryJsonSnapshot('2026-12-28', diaryJson);
      final loadedDiary = await sync.loadDiaryJsonSnapshot('2026-12-28');
      expect((loadedDiary?['totals'] as Map)['calories'], 620.0);

      final recordedUrls = <String>[];
      final mockHttp = MockClient((req) async {
        recordedUrls.add('${req.method} ${req.url.path}');
        if (req.url.path == '/api/fridge/items' && req.method == 'POST') {
          return _jsonResp({
            'id': 'server-f-99',
            'name': 'Cà rốt hữu cơ',
            'quantity': 2,
            'unit': 'củ',
            'category': 'Rau củ',
            'expiryDate': '2027-01-02',
          });
        }
        if (req.url.path.startsWith('/api/fridge/items/') && req.method == 'PATCH') {
          return _jsonResp({
            'id': 'f-existing',
            'name': 'Trứng gà',
            'quantity': 6,
            'unit': 'quả',
            'category': 'Thực phẩm',
            'expiryDate': '2027-01-05',
          });
        }
        return _jsonResp([]);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: mockHttp);
      api.accessToken = 'jwt-test';
      final state = AppState(apiService: api);
      state.isLoggedIn = true;
      addTearDown(state.dispose);

      await sync.enqueuePendingOp({
        'type': 'fridge_add',
        'itemId': 'offline-fridge-1',
        'payload': testItem.toApiPayload(),
      });
      await sync.enqueuePendingOp({
        'type': 'fridge_update',
        'itemId': 'f-existing',
        'payload': {'name': 'Trứng gà', 'quantity': 6, 'unit': 'quả'},
      });

      final applied = await state.syncPendingOfflineOperations();
      expect(applied, 2);
      expect(state.pendingOfflineOpsCount, 0);
      expect(recordedUrls, contains('POST /api/fridge/items'));
      expect(recordedUrls, contains('PATCH /api/fridge/items/f-existing'));
    });

    testWidgets('KitchenShareSheet formats Shopping & MealPlan text, copies to clipboard, and triggers platform share',
        (tester) async {
      _setPhoneViewport(tester);
      final platform = _FakeKitchenPlatformService();
      setDebugKitchenPlatformOverride(platform);

      final shoppingItems = [
        ShoppingItem(
          id: 's1',
          name: 'Thịt bò bắp',
          amount: 500,
          unit: 'g',
          price: 135000,
          bought: false,
          category: 'Thịt & Hải sản',
        ),
        ShoppingItem(
          id: 's2',
          name: 'Hành lá',
          amount: 2,
          unit: 'nhánh',
          price: 5000,
          bought: true,
          category: 'Rau củ',
        ),
      ];

      await tester.pumpWidget(
        _wrapPhone(
          Scaffold(
            body: KitchenShareSheet.shopping(
              items: shoppingItems,
              familyName: 'Gia đình Minh Phúc',
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('share-copy-text-btn')));
      await tester.pump();
      expect(clipboardCopied, contains('DANH SÁCH ĐI CHỢ SMARTCOOK • Gia đình Minh Phúc'));
      expect(clipboardCopied, contains('Thịt bò bắp'));
      // Chỉ món chưa mua bật mặc định -> không gồm Hành lá đã bought=true
      expect(clipboardCopied, isNot(contains('Hành lá')));

      await tester.tap(find.byKey(const ValueKey('share-send-text-btn')));
      await tester.pump();
      expect(platform.lastSharedSubject, 'Danh sách đi chợ SmartCook');
      expect(platform.lastSharedText, contains('Thịt bò bắp'));

      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('share-export-png-btn'))),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('share-export-png-btn')));
        for (int i = 0; i < 30 && platform.lastImageFileName == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pump(const Duration(milliseconds: 120));
      expect(platform.lastImageFileName, startsWith('smartcook_di_cho_'));
      expect(platform.lastImageByteLength ?? 0, greaterThan(500));
    });

    testWidgets('StepCookingScreen executes continuous hands-free voice commands and schedules background timer alarm',
        (tester) async {
      _setPhoneViewport(tester);
      final fakeVoice = _FakeHandsFreeVoiceService();
      final fakePlatform = _FakeKitchenPlatformService();
      setDebugVoiceServiceOverride(fakeVoice);
      setDebugKitchenPlatformOverride(fakePlatform);
      addTearDown(fakeVoice.controller.close);

      final recipe = Recipe(
        id: 'hf-1',
        name: 'Trứng đúc thịt băm',
        category: 'Món mặn',
        minutes: 20,
        difficulty: 'Dễ',
        cost: 42000,
        servings: 2,
        description: 'Món cơm nhà dễ nấu',
        ingredients: [
          RecipeIngredient('Trứng gà', 3, 'quả'),
          RecipeIngredient('Thịt heo xay', 150, 'g'),
        ],
        steps: const [
          'Đánh tan trứng với thịt băm và gia vị.',
          'Chiên nhỏ lửa 6 phút cho vàng đều hai mặt.',
        ],
      );

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapPhone(StepCookingScreen(recipe: recipe, state: state, servings: 2)),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('step-hands-free-toggle')));
      await tester.pump();
      expect(fakeVoice.isHandsFreeActive, isTrue);

      // Voice command: read ingredients
      fakeVoice.controller.add(const VoiceHandsFreeEvent.transcript('Đọc nguyên liệu cần gì'));
      await tester.pump();
      expect(fakeVoice.spokenTexts.last, contains('Trứng gà'));
      expect(fakeVoice.spokenTexts.last, contains('Thịt heo xay'));

      // Voice command: add 5 min parallel timer -> also schedules native alarm
      fakeVoice.controller.add(const VoiceHandsFreeEvent.transcript('Hẹn giờ 5 phút'));
      await tester.pump();
      final verticalScrollable = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('step-parallel-timers-card')),
        140.0,
        scrollable: verticalScrollable,
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('step-parallel-timers-card')), findsOneWidget);
      expect(find.text('Hẹn giờ giọng nói (5p)'), findsOneWidget);
      expect(fakePlatform.scheduledReminderDelays, contains(300));

      // Voice command: next step
      fakeVoice.controller.add(const VoiceHandsFreeEvent.transcript('Bước tiếp'));
      await tester.pump();
      expect(find.text('BƯỚC 2'), findsOneWidget);
    });

    testWidgets('FamilyGroupScreen renders live SSE sync banner when connected to group',
        (tester) async {
      _setPhoneViewport(tester);
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/family-group') {
          return _jsonResp({
            'hasGroup': true,
            'group': {
              'id': 'grp-1',
              'name': 'Bếp Gia đình',
              'inviteCode': 'SMART-88',
              'memberCount': 2,
            },
            'members': [
              {'userId': 'u1', 'displayName': 'Phúc', 'role': 'owner', 'isMe': true},
            ],
          });
        }
        return _jsonResp({});
      });
      final api = ApiService(baseUrl: 'http://localhost:8081', client: mockHttp);
      api.accessToken = 'jwt-1';
      final state = AppState(apiService: api);
      state.isLoggedIn = true;
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(FamilyGroupScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const ValueKey('family-live-sync-banner')), findsOneWidget);
      expect(find.text('Đồng bộ gia đình tự động'), findsOneWidget);
    });

    testWidgets('ServerConnectionSheet normalizes ZeroTier IP, verifies health, updates AuthScreen badge, and auto-restores session',
        (tester) async {
      _setPhoneViewport(tester);
      SharedPreferences.setMockInitialValues({});
      expect(ApiService.normalizeServerUrl('10.52.202.102'), 'http://10.52.202.102:8081');
      expect(ApiService.normalizeServerUrl('192.168.1.10:9090/'), 'http://192.168.1.10:9090');
      expect(ApiService.normalizeServerUrl('https://smartcook.ngrok-free.app/'), 'https://smartcook.ngrok-free.app');
      expect(ApiService.normalizeServerUrl('  '), '');

      final seenHeaders = <Map<String, String>>[];
      final mockHttp = MockClient((req) async {
        seenHeaders.add(Map<String, String>.from(req.headers));
        if (req.url.path == '/api/health') {
          return _jsonResp({'service': 'SmartCook API', 'status': 'UP'});
        }
        if (req.url.path == '/api/auth/login') {
          return _jsonResp({
            'accessToken': 'jwt-zt-1',
            'user': {
              'id': 'u-zt',
              'fullName': 'Phúc ZeroTier',
              'email': 'phuc@smartcook.vn',
              'phoneVerified': true,
            },
          });
        }
        if (req.url.path == '/api/profile' || req.url.path == '/api/users/me') {
          return _jsonResp({
            'profile': {
              'id': 'u-zt',
              'fullName': 'Phúc ZeroTier',
              'email': 'phuc@smartcook.vn',
              'phoneVerified': true,
            },
          });
        }
        if (req.url.path == '/api/fridge/items') {
          return _jsonResp({'items': [], 'autoRemovedExpiredNames': []});
        }
        if (req.url.path == '/api/shopping/items') {
          return _jsonResp([]);
        }
        if (req.url.path == '/api/recipes') {
          return _jsonResp([]);
        }
        return _jsonResp({});
      });

      final state = AppState(apiService: ApiService(baseUrl: '', client: mockHttp));
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(AuthScreen(state: state)));
      await tester.pump();

      expect(find.text('DEMO MODE'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('auth-server-config-btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byKey(const ValueKey('server-url-input')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('server-url-input')), '10.52.202.102');
      await tester.pump();
      expect(find.text('Địa chỉ chuẩn hóa: http://10.52.202.102:8081'), findsOneWidget);

      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('server-connect-save-btn'))),
        alignment: 0.4,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('server-connect-save-btn')));
      await tester.pump(const Duration(milliseconds: 250));

      expect(state.serverUrl, 'http://10.52.202.102:8081');
      expect(state.demoMode, isFalse);

      // Login saves session; fresh AppState restores ZeroTier IP & login automatically
      final loggedIn = await state.login('phuc@smartcook.vn', 'MatKhau123');
      expect(loggedIn, isTrue);

      final restored = AppState(
        apiService: ApiService(baseUrl: 'http://127.0.0.1:8081', client: mockHttp),
      );
      addTearDown(restored.dispose);
      await restored.loadPreferences();
      await tester.pump(const Duration(milliseconds: 150));

      expect(restored.serverUrl, 'http://10.52.202.102:8081');
      expect(restored.isLoggedIn, isTrue);
      expect(restored.api.accessToken, 'jwt-zt-1');
      expect(restored.displayName, 'Phúc ZeroTier');
      expect(seenHeaders, isNotEmpty);
    });
  });
}
