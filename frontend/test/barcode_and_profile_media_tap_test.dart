import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/user_profile_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/services/kitchen_platform_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/barcode_scanner_sheet.dart';
import 'package:smartcook/widgets/post_comments_sheet.dart';
import 'package:smartcook/widgets/post_media_viewer.dart';

http.Response _jsonResp(Object data, {int status = 200}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(data)),
    status,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

class _LiveCaptureKitchenPlatform extends KitchenPlatformService {
  _LiveCaptureKitchenPlatform({this.barcode = '8934673100124', this.imagePath});
  final String barcode;
  final String? imagePath;

  @override
  Future<void> setKeepScreenOn(bool enabled) async {}

  @override
  Future<void> triggerTimerDoneAlert({required String title, required String body}) async {}

  @override
  Future<bool> showLocalReminder({required int id, required String title, required String body}) async => true;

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
  Future<bool> shareImage({required Uint8List bytes, required String fileName, String caption = ''}) async => true;

  @override
  Future<String?> scanLiveBarcode() async => barcode;

  @override
  Future<LiveBarcodeCapture?> scanLiveBarcodeCapture() async =>
      LiveBarcodeCapture(barcode: barcode, imagePath: imagePath);

  @override
  Future<void> updateHomeWidget({
    required String mealHeadline,
    required String mealSubline,
    required int expiringCount,
    required String expiringPreview,
    required int shoppingPendingCount,
  }) async {}
}

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _wrapApp(Widget child) => SmartCookMotionScope(
      data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
      child: MaterialApp(theme: AppTheme.light, home: child),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    setDebugKitchenPlatformOverride(null);
  });

  group('Barcode images without VN samples & Profile post image vs comments', () {
    testWidgets('BarcodeScannerSheet hides quick VN samples, displays lookup image & opens fullscreen viewer',
        (tester) async {
      _setPhoneViewport(tester);
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/kitchen/barcode/8934673100124') {
          return _jsonResp({
            'found': true,
            'checksumValid': true,
            'product': {
              'barcode': '8934673100124',
              'productName': 'Sữa tươi Vinamilk 1L',
              'brand': 'Vinamilk',
              'category': 'Sữa & Đồ uống',
              'unit': 'hộp',
              'weightGrams': 1000,
              'shelfLifeDays': 14,
              'caloriesPer100g': 62,
              'imageUrl': '/api/fridge/images/thumb-barcode-8934673100124.jpg',
              'dataSource': 'SmartCook Catalog',
            },
          });
        }
        return _jsonResp({});
      });

      final state = AppState(
        apiService: ApiService(baseUrl: 'https://demo.ngrok-free.dev', client: mockHttp)
          ..accessToken = 'jwt-bc-1',
      )..isLoggedIn = true;
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapApp(Scaffold(body: BarcodeScannerSheet(state: state))),
      );
      await tester.pump();

      expect(find.textContaining('Mẫu nhanh Việt Nam'), findsNothing);
      expect(find.byKey(const ValueKey('barcode-sample-8934673100124')), findsNothing);

      await tester.enterText(find.byKey(const ValueKey('barcode-code-input')), '8934673100124');
      await tester.tap(find.byKey(const ValueKey('barcode-lookup-btn')));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Sữa tươi Vinamilk 1L'), findsOneWidget);
      expect(find.byKey(const ValueKey('barcode-product-image')), findsOneWidget);
      expect(find.text('Ảnh tra cứu'), findsOneWidget);

      // Chạm ảnh tra cứu -> mở trình xem ảnh toàn màn hình
      await tester.tap(find.byKey(const ValueKey('barcode-product-image')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(SmartCookFullScreenImageViewer), findsOneWidget);
    });

    testWidgets('Live barcode capture displays BOTH scanned frame photo and matched product image',
        (tester) async {
      _setPhoneViewport(tester);
      final pngBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=',
      );
      final tmpDir = Directory.systemTemp.createTempSync('sc_bc_snap_');
      addTearDown(() {
        PaintingBinding.instance.imageCache.clear();
        try {
          if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
        } catch (_) {}
      });
      final snapFile = File('${tmpDir.path}/scan_snap.png')..writeAsBytesSync(pngBytes);

      setDebugKitchenPlatformOverride(
        _LiveCaptureKitchenPlatform(
          barcode: '8935049500544',
          imagePath: snapFile.path,
        ),
      );

      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/kitchen/barcode/8935049500544') {
          return _jsonResp({
            'found': true,
            'checksumValid': true,
            'product': {
              'barcode': '8935049500544',
              'productName': 'Nước mắm Nam Ngư 500ml',
              'brand': 'Masan',
              'category': 'Gia vị',
              'unit': 'chai',
              'weightGrams': 500,
              'shelfLifeDays': 365,
              'caloriesPer100g': 42,
              'imageUrl': '/api/fridge/images/thumb-barcode-8935049500544.jpg',
            },
          });
        }
        return _jsonResp({});
      });

      final state = AppState(
        apiService: ApiService(baseUrl: 'https://demo.ngrok-free.dev', client: mockHttp)
          ..accessToken = 'jwt-bc-2',
      )..isLoggedIn = true;
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapApp(Scaffold(body: BarcodeScannerSheet(state: state))),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('barcode-live-scan-btn')));
      for (var i = 0; i < 4; i++) {
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Nước mắm Nam Ngư 500ml'), findsOneWidget);
      expect(find.byKey(const ValueKey('barcode-product-image')), findsOneWidget);
      expect(find.byKey(const ValueKey('barcode-scanned-image')), findsOneWidget);
      expect(find.text('Ảnh bạn vừa quét'), findsOneWidget);
    });

    testWidgets('SocialProfileLayout opens image viewer on image tap and opens comments ONLY on comment tap',
        (tester) async {
      _setPhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);

      final post = CommunityPost(
        id: 'profile-post-1',
        authorId: 'u-phuc',
        author: 'Nguyễn Hoàng Phúc',
        text: 'Trứng ốp la rim chua ngọt hôm nay làm thử!',
        dishName: 'Trứng ốp la rim chua ngọt',
        likes: 5,
        comments: 2,
        isOwner: true,
        imageUrls: const ['assets/images/recipes/pho_bo.jpg'],
        createdAt: DateTime.now(),
      );
      final profile = UserProfile(
        id: 'u-phuc',
        fullName: 'Nguyễn Hoàng Phúc',
        isOwner: true,
        postsCount: 1,
      );

      final tabController = TabController(length: 5, vsync: const TestVSync());
      addTearDown(tabController.dispose);

      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: SocialProfileLayout(
              state: state,
              profile: profile,
              tabController: tabController,
              posts: [post],
              recipes: const [],
              stories: const [],
              isOwnProfile: true,
              onRefreshNeeded: () async {},
            ),
          ),
        ),
      );
      await tester.pump();

      // 1. Chạm vào nội dung chữ của card KHÔNG tự bật sheet bình luận nữa
      await tester.tap(find.text('Trứng ốp la rim chua ngọt hôm nay làm thử!'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(PostCommentsThread), findsNothing);
      expect(find.byType(SmartCookFullScreenImageViewer), findsNothing);

      // 2. Chạm vào hình ảnh -> đợi qua ngưỡng double-tap -> mở trình xem ảnh toàn màn hình
      await tester.tap(find.byType(SmartCookPostMediaGrid));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SmartCookFullScreenImageViewer), findsOneWidget);
      expect(find.byType(PostCommentsThread), findsNothing);

      // Đóng trình xem ảnh
      await tester.tap(find.byKey(const ValueKey('fullscreen-viewer-close-btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.byType(SmartCookFullScreenImageViewer), findsNothing);

      // 3. Chạm nút Bình luận -> mở đúng trang/sheet bình luận
      await tester.ensureVisible(find.text('Bình luận'));
      await tester.pump();
      await tester.tap(find.text('Bình luận'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(PostCommentsThread), findsOneWidget);
    });

    testWidgets('In-store barcode shows front packaging fallback buttons & scanBarcodeImage forwards hintBarcode',
        (tester) async {
      _setPhoneViewport(tester);
      String capturedRequestText = '';
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/kitchen/barcode/2100450123405') {
          return _jsonResp({
            'found': false,
            'barcode': '2100450123405',
            'checksumValid': true,
            'inStoreWeightBarcode': true,
            'message': 'Mã 2100450123405 là tem cân nội bộ siêu thị (đầu số 20–29).',
          });
        }
        if (req.url.path == '/api/kitchen/barcode/scan-image') {
          capturedRequestText = utf8.decode(req.bodyBytes, allowMalformed: true);
          return _jsonResp({
            'found': false,
            'barcode': '2100450123405',
            'visionSuggestion': {
              'barcode': '2100450123405',
              'productName': 'Thịt ba rọi heo 450g',
              'brand': 'WinMart',
              'weightGrams': 450,
              'caloriesPer100g': 260,
            },
          });
        }
        return _jsonResp({});
      });

      final state = AppState(
        apiService: ApiService(baseUrl: 'https://demo.ngrok-free.dev', client: mockHttp)
          ..accessToken = 'jwt-bc-3',
      )..isLoggedIn = true;
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapApp(Scaffold(body: BarcodeScannerSheet(state: state))),
      );
      await tester.pump();

      await tester.enterText(find.byKey(const ValueKey('barcode-code-input')), '2100450123405');
      await tester.tap(find.byKey(const ValueKey('barcode-lookup-btn')));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Tem cân siêu thị — Chụp mặt trước / tem nhãn'), findsOneWidget);
      expect(find.byKey(const ValueKey('barcode-fallback-camera-btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('barcode-fallback-gallery-btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('barcode-save-custom-diary-btn')), findsOneWidget);

      final scanRes = await state.kitchenApi.scanBarcodeImage(
        XFile.fromData(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]), name: 'front.jpg'),
        hintBarcode: '2100450123405',
      );
      expect(capturedRequestText.contains('2100450123405'), isTrue);
      expect(scanRes['visionSuggestion']?['productName'], 'Thịt ba rọi heo 450g');
    });
  });
}
