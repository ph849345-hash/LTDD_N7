import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/core/dietary_matcher.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/auth_screen.dart';
import 'package:smartcook/screens/community_screen.dart';
import 'package:smartcook/screens/family_personalization_screen.dart';
import 'package:smartcook/screens/fridge_screen.dart';
import 'package:smartcook/screens/main_shell.dart';
import 'package:smartcook/screens/personal_data_screen.dart';
import 'package:smartcook/screens/profile_screen.dart';
import 'package:smartcook/screens/recipe_screen.dart';
import 'package:smartcook/screens/settings_screen.dart';
import 'package:smartcook/widgets/smartcook_bottom_nav.dart';
import 'package:smartcook/screens/shopping_screen.dart';
import 'package:smartcook/screens/step_cooking_screen.dart';
import 'package:smartcook/screens/user_profile_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/phone_simulator_shell.dart';
import 'package:smartcook/widgets/reaction_bar.dart';
import 'package:smartcook/widgets/sc_icon.dart';

Widget _wrapWithTheme(Widget child) {
  return SmartCookMotionScope(
    data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
    child: MaterialApp(
      theme: AppTheme.light,
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Account Management API & UI tests', () {
    test('ApiService supports forgot-password, change-password and user recipes', () async {
      final calls = <String>[];
      final mockClient = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        if (request.url.path == '/api/auth/forgot-password/request-otp') {
          return http.Response(
            jsonEncode({
              'phone': '0912345678',
              'maskedPhone': '091****678',
              'deliveredToCarrier': true,
              'deliveryMode': 'SMS_PROVIDER',
              'providerName': 'Android SMS Gateway',
              'cooldownSeconds': 60,
              'expiresInSeconds': 300,
              'message': 'Đã gửi OTP khôi phục.',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/api/auth/forgot-password/reset') {
          return http.Response(
            jsonEncode({'reset': true, 'message': 'Đặt lại mật khẩu thành công.'}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/api/auth/change-password') {
          return http.Response(
            jsonEncode({'changed': true, 'message': 'Đổi mật khẩu thành công!'}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.method == 'POST' && request.url.path == '/api/recipes') {
          return http.Response(
            jsonEncode({
              'recipe': {
                'id': 'rec-1',
                'name': 'Trứng hấp',
                'category': 'Bữa sáng',
                'minutes': 15,
                'difficulty': 'Dễ',
                'cost': 20000,
                'servings': 2,
                'description': 'Nhanh gọn',
                'isOwner': true,
                'privacyKey': 'public',
                'privacy': 'Công khai',
                'ingredients': [
                  {'name': 'Trứng', 'amount': 2, 'unit': 'quả'}
                ],
                'steps': ['Đánh trứng và hấp'],
              }
            }),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(jsonEncode({'ok': true}), 200);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: mockClient)..accessToken = 'tok';

      final otpRes = await api.requestForgotPasswordOtp('0912345678');
      expect(otpRes['maskedPhone'], equals('091****678'));

      final resetRes = await api.resetPasswordWithOtp(
        identifier: '0912345678',
        otp: '123456',
        newPassword: 'NewPassword123',
      );
      expect(resetRes['reset'], isTrue);

      final changeRes = await api.changePassword(
        currentPassword: 'NewPassword123',
        newPassword: 'BrandNewPass456',
      );
      expect(changeRes['changed'], isTrue);

      final recipeRes = await api.createRecipe({
        'name': 'Trứng hấp',
        'ingredients': [
          {'name': 'Trứng', 'amount': 2, 'unit': 'quả'}
        ],
        'steps': ['Đánh trứng và hấp'],
      });
      expect(recipeRes['name'], equals('Trứng hấp'));
      expect(calls, containsAll([
        'POST /api/auth/forgot-password/request-otp',
        'POST /api/auth/forgot-password/reset',
        'POST /api/auth/change-password',
        'POST /api/recipes',
      ]));
    });

    testWidgets('ForgotPasswordScreen completes 2-step SMS OTP password reset flow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/auth/forgot-password/request-otp') {
          return http.Response(
            jsonEncode({
              'phone': '0912345678',
              'maskedPhone': '091****678',
              'deliveredToCarrier': true,
              'deliveryMode': 'SMS_PROVIDER',
              'providerName': 'Android SMS Gateway',
              'cooldownSeconds': 60,
              'expiresInSeconds': 300,
              'message': 'Mã OTP đã được gửi qua SMS.',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode({'reset': true, 'message': 'Đặt lại mật khẩu thành công.'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final state = AppState(apiService: ApiService(baseUrl: 'http://localhost:8081', client: mockClient));
      addTearDown(state.dispose);
      await tester.pumpWidget(_wrapWithTheme(AuthScreen(state: state)));
      await tester.pump();

      await tester.ensureVisible(find.text('Quên mật khẩu?'));
      await tester.pump();
      await tester.tap(find.text('Quên mật khẩu?'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.text('Khôi phục mật khẩu qua SMS OTP'), findsOneWidget);

      final fpFields = find.descendant(
        of: find.byType(ForgotPasswordScreen),
        matching: find.byType(TextField),
      );
      await tester.enterText(fpFields.first, '0912345678');
      await tester.ensureVisible(find.text('Gửi mã OTP khôi phục'));
      await tester.pump();
      await tester.tap(find.text('Gửi mã OTP khôi phục'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();

      expect(find.textContaining('Đã gửi SMS qua Android SMS Gateway'), findsOneWidget);
      await tester.enterText(fpFields.at(0), '123456');
      await tester.enterText(fpFields.at(1), 'NewPassword123');
      await tester.enterText(fpFields.at(2), 'NewPassword123');

      await tester.ensureVisible(find.text('Đặt lại mật khẩu'));
      await tester.pump();
      await tester.tap(find.text('Đặt lại mật khẩu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();

      expect(find.text('Đặt lại mật khẩu thành công'), findsOneWidget);
      await tester.tap(find.text('Về trang Đăng nhập'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.text('Đăng nhập tài khoản'), findsOneWidget);
    });

    testWidgets('ProfileScreen displays published recipes under Cong thuc tab', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);
      await state.createUserRecipe(
        name: 'Bánh mì chảo nhà làm',
        category: 'Bữa sáng',
        minutes: 15,
        difficulty: 'Dễ',
        cost: 35000,
        servings: 2,
        description: 'Giòn rụm buổi sáng',
        ingredients: [RecipeIngredient('Trứng gà', 2, 'quả')],
        steps: ['Ốp la trứng với pate'],
        privacy: 'public',
      );

      await tester.pumpWidget(_wrapWithTheme(Scaffold(body: ProfileScreen(state: state))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Công thức'), findsWidgets);
      await tester.tap(find.widgetWithText(Tab, 'Công thức'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      expect(find.text('Bánh mì chảo nhà làm'), findsOneWidget);
      expect(find.text('Đăng công thức mới'), findsOneWidget);
    });

    testWidgets('Dark DatePicker and Tooltip themes configure high-contrast colors', (tester) async {
      final dark = AppTheme.dark;
      final darkColors = SmartCookColors.forSeason(SmartCookSeason.classic, Brightness.dark);
      expect(dark.datePickerTheme.backgroundColor, darkColors.surface);
      expect(dark.datePickerTheme.headerForegroundColor, darkColors.textPrimary);
      expect(dark.tooltipTheme.textStyle?.color, darkColors.textPrimary);

      await tester.pumpWidget(
        MaterialApp(
          theme: dark,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showDatePicker(
                    context: ctx,
                    initialDate: DateTime(2004, 12, 10),
                    firstDate: DateTime(1920),
                    lastDate: DateTime(2026),
                    helpText: 'Chọn ngày sinh của bạn',
                  ),
                  child: const Text('Mở lịch'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở lịch'));
      await tester.pumpAndSettle();

      expect(find.text('Chọn ngày sinh của bạn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PersonalDataScreen displays specific saved posts and supports unbookmarking', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await state.toggleBookmarkPost(state.posts.first);
      await tester.pumpWidget(_wrapWithTheme(PersonalDataScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(find.text('Quản lý dữ liệu cá nhân'), findsOneWidget);
      expect(find.text('Cá hồi sốt mật ong'), findsOneWidget);
      expect(find.textContaining('thử làm món cá hồi sốt mật ong'), findsOneWidget);
      expect(find.text('Xem chi tiết ›'), findsOneWidget);

      await tester.tap(find.text('Xem chi tiết ›'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(find.text('Bình luận'), findsOneWidget);
      await tester.tap(find.byWidgetPredicate((w) => w is SmartCookSvgIcon && w.name == 'close'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();

      await tester.tap(find.byTooltip('Bỏ lưu bài viết'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(find.text('Chưa có bài viết nào được lưu'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Liked heart stays filled on PersonalDataScreen & UserProfile and any user can reply to comments', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      // Post p2 belongs to another author ('Bếp nhà Linh'), not current user
      final otherPost = state.posts.firstWhere((p) => !p.isOwner);
      await state.toggleLike(otherPost);
      await state.toggleBookmarkPost(otherPost);
      await state.addComment(otherPost.id, 'Nước trộn món này ngon lắm!', targetPost: otherPost);

      // 1. PersonalDataScreen renders filled Love reaction for liked saved post
      await tester.pumpWidget(_wrapWithTheme(PersonalDataScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(find.byWidgetPredicate((w) => w is ReactionIconWidget && w.reactionKey == 'love'), findsOneWidget);

      // 2. SocialProfileLayout (visitor viewing post) renders reaction summary & button and allows replying + switching reactions inside & outside
      final targetProfile = UserProfile(id: otherPost.authorId ?? 'demo-user-linh', fullName: otherPost.author);
      await tester.pumpWidget(
        _wrapWithTheme(
          DefaultTabController(
            length: 5,
            child: Builder(
              builder: (ctx) => Scaffold(
                body: SocialProfileLayout(
                  state: state,
                  profile: targetProfile,
                  isOwnProfile: false,
                  tabController: DefaultTabController.of(ctx),
                  posts: [otherPost],
                  stories: const [],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(find.byWidgetPredicate((w) => w is ReactionIconWidget && w.reactionKey == 'love'), findsWidgets);

      // Switch reaction outside post via reaction picker button to 'Haha'
      await tester.ensureVisible(find.byKey(ValueKey('reaction-picker-btn-${otherPost.id}')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('reaction-picker-btn-${otherPost.id}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byWidgetPredicate((w) => w is ReactionIconWidget && w.reactionKey == 'haha').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(otherPost.myReaction, 'haha');
      expect(find.text('Haha'), findsOneWidget);

      // Open comment & reply sheet directly from profile post card (inside post view)
      await tester.ensureVisible(find.textContaining('bình luận'));
      await tester.pump();
      await tester.tap(find.textContaining('bình luận'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();

      // Switch reaction inside post comments sheet to 'Wow'
      await tester.tap(find.byKey(ValueKey('reaction-picker-btn-${otherPost.id}')).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byWidgetPredicate((w) => w is ReactionIconWidget && w.reactionKey == 'wow').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(otherPost.myReaction, 'wow');

      expect(find.text('Trả lời'), findsOneWidget);
      await tester.ensureVisible(find.text('Trả lời'));
      await tester.pump();
      await tester.tap(find.text('Trả lời'));
      await tester.pump();

      expect(find.textContaining('Đang trả lời @'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Cho mình xin tỉ lệ pha sốt nhé!');
      await tester.tap(find.byWidgetPredicate((w) => w is SmartCookSvgIcon && w.name == 'send'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();

      expect(find.textContaining('Cho mình xin tỉ lệ pha sốt nhé!'), findsOneWidget);
      expect(otherPost.commentsList.last.parentId, isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Profile PhotosTab empty state does not overflow on small viewport', (tester) async {
      tester.view.physicalSize = const Size(360, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapWithTheme(
          DefaultTabController(
            length: 5,
            initialIndex: 3,
            child: Builder(
              builder: (ctx) => Scaffold(
                body: SocialProfileLayout(
                  state: state,
                  profile: UserProfile(id: 'demo-user-me', fullName: 'Minh Anh', isOwner: true),
                  isOwnProfile: true,
                  tabController: DefaultTabController.of(ctx),
                  posts: const [],
                  stories: const [],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(find.text('Chưa có ảnh chia sẻ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Post privacy changes across Community, Profile edit dialog, and PrivacySettingsScreen without errors', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final privacies = <String, String>{'post-1': 'public', 'post-2': 'public'};
      final mock = MockClient((req) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (req.url.path == '/api/profile') {
          return http.Response(
            jsonEncode({'profile': {'id': 'u1', 'fullName': 'Hien', 'postsCount': 2}}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path == '/api/community/posts' || req.url.path == '/api/community/users/u1/posts') {
          final privFilter = req.url.queryParameters['privacy'] ?? 'all';
          final list = <Map<String, dynamic>>[];
          for (final id in ['post-1', 'post-2']) {
            final p = privacies[id]!;
            if (privFilter == 'public' && p != 'public') continue;
            if (privFilter == 'private' && p != 'private') continue;
            list.add({
              'id': id,
              'authorId': 'u1',
              'author': 'Hien',
              'text': 'Bài viết $id',
              'privacyKey': p,
              'privacy': p == 'private' ? 'Chỉ mình tôi' : 'Công khai',
              'isOwner': true,
              'likes': 1,
              'liked': true,
              'myReaction': 'love',
              'reactions': {'love': 1},
              'comments': 0,
              'createdAt': DateTime.now().toIso8601String(),
            });
          }
          return http.Response(
            jsonEncode({'posts': list, 'page': 0, 'hasMore': false}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path.startsWith('/api/community/posts/') && req.method == 'PATCH') {
          final id = req.url.pathSegments.last;
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final nextP = (body['privacy'] ?? 'public').toString();
          privacies[id] = nextP;
          return http.Response(
            jsonEncode({
              'post': {
                'id': id,
                'authorId': 'u1',
                'author': 'Hien',
                'text': body['text'] ?? 'Bài viết',
                'privacyKey': nextP,
                'privacy': nextP == 'private' ? 'Chỉ mình tôi' : 'Công khai',
                'isOwner': true,
                'likes': 1,
                'liked': true,
                'myReaction': 'love',
                'reactions': {'love': 1},
                'comments': 0,
                'createdAt': DateTime.now().toIso8601String(),
              }
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(jsonEncode({'posts': [], 'recipes': [], 'stories': []}), 200);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: mock);
      api.accessToken = 'tok';
      final state = AppState(apiService: api)
        ..hasSeenOnboarding = true
        ..isLoggedIn = true
        ..motionEnabled = true
        ..currentUserId = 'u1'
        ..displayName = 'Hien';
      state.setTab(3);
      addTearDown(state.dispose);

      Future<void> pumpFrames([int count = 12]) async {
        for (var i = 0; i < count; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
      }

      await tester.pumpWidget(
        AnimatedBuilder(
          animation: state,
          builder: (context, _) => SmartCookMotionScope(
            data: const SmartCookMotionData(userEnabled: true, systemDisableAnimations: false),
            child: MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: ThemeMode.dark,
              builder: (ctx, child) => PhoneSimulatorShell(
                forceEnable: false,
                apiConnected: true,
                child: child ?? const SizedBox.shrink(),
              ),
              home: MainShell(state: state),
            ),
          ),
        ),
      );
      await pumpFrames();

      // Community: toggle both posts to Chỉ mình tôi (2 -> 1 -> 0)
      await tester.drag(find.byType(CommunityScreen), const Offset(0, -250));
      await pumpFrames();
      final commMore = find.descendant(
        of: find.byType(CommunityScreen),
        matching: find.byWidgetPredicate((w) => w is SmartCookSvgIcon && w.name == 'more'),
      );
      await tester.tap(commMore.first);
      await pumpFrames();
      await tester.tap(find.text('Chuyển sang Chỉ mình tôi'));
      await pumpFrames();

      await tester.tap(commMore.first);
      await pumpFrames();
      await tester.tap(find.text('Chuyển sang Chỉ mình tôi'));
      await pumpFrames();
      expect(state.publicFeedPosts, isEmpty);
      expect(find.text('Chưa có bài viết cộng đồng'), findsOneWidget);

      // Profile: mở thanh điều hướng thông minh -> chọn Cá nhân -> edit post privacy back to Công khai
      final navFinder = find.byType(SmartCookBottomNavigation);
      await tester.tap(find.descendant(of: navFinder, matching: find.text('Thực đơn')));
      await pumpFrames();
      await tester.tap(find.descendant(of: navFinder, matching: find.text('Cá nhân')));
      await pumpFrames();
      await tester.drag(find.byType(ProfileScreen), const Offset(0, -320));
      await pumpFrames();
      final profMore = find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byWidgetPredicate((w) => w is SmartCookSvgIcon && w.name == 'more'),
      );
      await tester.tap(profMore.first);
      await pumpFrames();
      await tester.tap(find.text('Chỉnh sửa / Đổi quyền riêng tư'));
      await pumpFrames();

      await tester.enterText(find.byType(TextField).last, 'Đã cập nhật quyền riêng tư');
      await pumpFrames();
      await tester.tap(find.text('Chỉ mình tôi').last);
      await pumpFrames();
      await tester.tap(find.text('Công khai').last);
      await pumpFrames();
      await tester.tap(find.text('Lưu'));
      await pumpFrames();
      expect(find.text('Đã cập nhật quyền riêng tư'), findsOneWidget);
      expect(state.publicFeedPosts.length, 1);

      // PrivacySettingsScreen renders cleanly inside Material without ListTile or Row assertions
      await tester.tap(find.byWidgetPredicate((w) => w is SmartCookSvgIcon && w.name == 'settings').first);
      await pumpFrames();
      await tester.scrollUntilVisible(
        find.text('Quyền riêng tư').first,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await pumpFrames();
      await tester.tap(find.text('Quyền riêng tư').first);
      await pumpFrames();
      expect(find.byType(PrivacySettingsScreen), findsOneWidget);
      await tester.tap(find.text('Chỉ mình tôi').last);
      await pumpFrames();
      await tester.tap(find.text('Ẩn ngày sinh'));
      await pumpFrames();

      expect(tester.takeException(), isNull);
    });

    test('SmartCookAssetResolver maps banana to chuoi.jpg and avoids cabbage fallback for fruits', () {
      expect(SmartCookAssetResolver.ingredientImage('Chuối', null), 'assets/images/ingredients/chuoi.jpg');
      expect(SmartCookAssetResolver.ingredientImage('Táo đỏ', null), 'svg-ingredient:apple');
      expect(SmartCookAssetResolver.ingredientImage('Dưa hấu', null), 'svg-ingredient:watermelon');
      expect(SmartCookAssetResolver.ingredientImage('Trái cây lạ', null), 'svg-ingredient:fruit');
      expect(
        SmartCookAssetResolver.ingredientImage('Món không rõ', null),
        isNot('assets/images/ingredients/rau_cai.jpg'),
      );
    });

    testWidgets('FridgeScreen supports edit, expiry alert, suggestions, leftover ideas & StepCooking deducts fridge', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);
      state.fridgeItems = [
        FridgeItem(
          id: 'f1',
          name: 'Cà chua bi',
          quantity: 4,
          unit: 'quả',
          category: 'Rau củ',
          addedDate: DateTime.now().subtract(const Duration(days: 1)),
          expiry: DateTime.now().add(const Duration(days: 1)),
        ),
        FridgeItem(
          id: 'f2',
          name: 'Trứng gà',
          quantity: 3,
          unit: 'quả',
          category: 'Thực phẩm',
          addedDate: DateTime.now(),
          expiry: DateTime.now().add(const Duration(days: 8)),
        ),
      ];

      await tester.pumpWidget(_wrapWithTheme(Scaffold(body: FridgeScreen(state: state))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      // Expiry alert banner + purchased/expiry dates visible
      expect(find.textContaining('Cảnh báo hạn sử dụng'), findsOneWidget);
      expect(find.textContaining('Mua '), findsWidgets);

      // Tap card to edit unit & quantity
      await tester.tap(find.text('Cà chua bi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Chỉnh sửa nguyên liệu'), findsOneWidget);
      await tester.tap(find.text('Lưu thay đổi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Scroll down to suggestions + leftover AI button
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Gợi ý nấu từ tủ lạnh'), findsOneWidget);
      await tester.tap(find.text('Gợi ý món tận dụng đồ còn dư (AI)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Tận dụng:'), findsOneWidget);

      // StepCookingScreen deducts fridge ingredients upon completion
      final testRecipe = Recipe(
        id: 'r-test',
        name: 'Trứng chiên cà chua',
        category: 'Bữa tối',
        minutes: 10,
        difficulty: 'Dễ',
        cost: 25000,
        servings: 2,
        description: 'Món nhanh gọn',
        ingredients: [
          RecipeIngredient('Trứng gà', 2, 'quả'),
          RecipeIngredient('Cà chua bi', 4, 'quả'),
        ],
        steps: ['Đánh trứng và chiên với cà chua'],
      );
      await tester.pumpWidget(
        KeyedSubtree(
          key: const ValueKey('step-cooking-test'),
          child: _wrapWithTheme(StepCookingScreen(recipe: testRecipe, state: state, servings: 2)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.textContaining('Hoàn thành'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Tự động trừ nguyên liệu đã dùng khỏi Tủ lạnh'), findsOneWidget);

      await tester.tap(find.text('Hoàn tất & Trừ tủ lạnh'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Cà chua bi (4 - 4 = 0) removed, Trứng gà (3 - 2 = 1) updated!
      expect(state.fridgeItems.length, 1);
      expect(state.fridgeItems.first.name, 'Trứng gà');
      expect(state.fridgeItems.first.quantity, 1.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('FridgeScreen supports smart images for leafy veggies/leftovers and unit popup dropdown', (tester) async {
      // Auto image mapping for manually added herbs/greens and cooked leftovers
      expect(
        SmartCookAssetResolver.ingredientImage('Cần ô', null, category: 'Rau củ'),
        'svg-ingredient:leafy_greens',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Thịt kho còn dư', null, category: 'Thức ăn thừa'),
        'svg-ingredient:leftover_dish',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Món ăn tự thêm', 'http://localhost:8081/api/uploads/my.jpg'),
        'http://localhost:8081/api/uploads/my.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Bông cải xanh', null, category: 'Rau củ'),
        'assets/images/ingredients/bong_cai_xanh.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Xà lách', null, category: 'Rau củ'),
        'assets/images/ingredients/xa_lach.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Cà chua bi', null, category: 'Rau củ'),
        'assets/images/ingredients/ca_chua_bi.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Rau xanh và củ cải đỏ', null, category: 'Rau củ'),
        'assets/images/ingredients/cu_cai_do.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Dâu tây', null, category: 'Trái cây'),
        'assets/images/ingredients/dau_tay.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Việt quất', null, category: 'Trái cây'),
        'assets/images/ingredients/viet_quat.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Nho xanh', null, category: 'Trái cây'),
        'assets/images/ingredients/nho_xanh.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Ớt chuông', null, category: 'Rau củ'),
        'assets/images/ingredients/ot_chuong.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Cam', null, category: 'Trái cây'),
        'assets/images/ingredients/cam.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Nước ép cam', null, category: 'Đồ uống'),
        'assets/images/ingredients/nuoc_cam.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Hạt khô', null, category: 'Đồ khô'),
        'assets/images/ingredients/hat_kho.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Mứt hoặc sốt đỏ', null, category: 'Gia vị'),
        'assets/images/ingredients/mut_sot_do.jpg',
      );
      expect(
        SmartCookAssetResolver.ingredientImage('Xốt hoặc gia vị', null, category: 'Gia vị'),
        'assets/images/ingredients/xot_gia_vi.jpg',
      );

      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);
      state.fridgeItems = [];

      await tester.pumpWidget(_wrapWithTheme(Scaffold(body: FridgeScreen(state: state))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Filter chip for Thức ăn thừa is available after horizontal scroll
      await tester.drag(find.byType(ListView).first, const Offset(-260, 0));
      await tester.pump();
      expect(find.text('Thức ăn thừa'), findsOneWidget);

      // Open Add Ingredient modal (+)
      await tester.tap(find.byTooltip('Thêm nguyên liệu thủ công'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Thêm nguyên liệu mới'), findsOneWidget);
      expect(find.text('Ảnh tự động theo tên & loại'), findsOneWidget);

      // Type leftover dish name
      await tester.enterText(find.byType(TextField).first, 'Thịt kho còn dư');
      await tester.pump();

      // Open unit popup dropdown and choose "đĩa"
      await tester.tap(find.byTooltip('Chọn đơn vị tính'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('bó'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('đĩa'),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('đĩa'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Save
      await tester.tap(find.text('Lưu vào tủ lạnh'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(state.fridgeItems.length, 1);
      expect(state.fridgeItems.first.name, 'Thịt kho còn dư');
      expect(state.fridgeItems.first.unit, 'đĩa');
      expect(state.fridgeItems.first.resolvedImageUrl, 'svg-ingredient:leftover_dish');
      expect(tester.takeException(), isNull);
    });

    testWidgets('RecipeScreen multi-filter, RecipeDetail reviews, prep/cook time & personal collections work end-to-end', (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapWithTheme(RecipeScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Filter by difficulty "Dễ"
      await tester.tap(find.text('Độ khó: Dễ'));
      await tester.pump();
      expect(find.text('Cá hồi sốt mật ong'), findsOneWidget);

      // Open RecipeDetailScreen
      await tester.tap(find.text('Cá hồi sốt mật ong'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Prep time, Cook time, Default servings visible
      expect(find.text('Chuẩn bị'), findsOneWidget);
      expect(find.text('Thời gian nấu'), findsOneWidget);
      expect(find.text('Khẩu phần mặc định'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -260));
      await tester.pump();
      expect(find.textContaining('Mặc định: 2 người'), findsOneWidget);

      // Save into personal collection
      await tester.tap(find.byTooltip('Lưu vào bộ sưu tập cá nhân'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Tạo bộ sưu tập mới'), findsOneWidget);

      // Create new collection "Đãi khách" and auto-add recipe
      await tester.enterText(find.byType(TextField).last, 'Đãi khách');
      await tester.tap(find.text('Tạo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        state.recipeCollections.any((c) => c.name == 'Đãi khách' && c.containsRecipe(state.recipes.first.id)),
        isTrue,
      );

      // Close sheet
      Navigator.of(tester.element(find.text('Tạo bộ sưu tập mới'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Scroll down to Đánh giá & nhận xét and submit a 5-star review
      await tester.scrollUntilVisible(
        find.text('Gửi đánh giá'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Đánh giá & nhận xét'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Món cá hồi rất thơm và vừa miệng!');
      await tester.ensureVisible(find.text('Gửi đánh giá'));
      await tester.pump();
      await tester.tap(find.text('Gửi đánh giá'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Món cá hồi rất thơm và vừa miệng!'), findsWidgets);
      expect(find.text('Cập nhật đánh giá'), findsOneWidget);
      expect(state.recipes.first.reviewCount, 1);
      expect(tester.takeException(), isNull);
    });

    test('DietaryMatcher classifies audiences, diets, and avoids Vietnamese substring false positives', () {
      final vegCarrotSoup = Recipe(
        id: 't-veg',
        name: 'Canh bí đỏ cà rốt đậu hũ',
        category: 'Món chay',
        minutes: 20,
        difficulty: 'Dễ',
        cost: 30000,
        servings: 2,
        description: 'Canh chay thanh đạm, mềm ngọt dễ ăn.',
        ingredients: [
          RecipeIngredient('Bí đỏ', 300, 'g'),
          RecipeIngredient('Cà rốt', 100, 'g'),
          RecipeIngredient('Đậu hũ non', 200, 'g'),
        ],
        steps: ['Nấu canh bí đỏ cà rốt với đậu hũ non'],
      );
      final rawEggSalad = Recipe(
        id: 't-salad',
        name: 'Salad bơ trứng lòng đào',
        category: 'Món chay',
        minutes: 10,
        difficulty: 'Dễ',
        cost: 39000,
        servings: 1,
        description: 'Trứng lòng đào mềm ngậy',
        ingredients: [RecipeIngredient('Trứng gà', 1, 'quả')],
        steps: ['Luộc trứng lòng đào'],
      );

      final vegTags = DietaryMatcher.computeDietaryTags(vegCarrotSoup);
      final vegAudiences = DietaryMatcher.computeSuitableAudiences(vegCarrotSoup);
      expect(vegTags, containsAll(['chay', 'it_dau', 'it_duong', 'giau_dam']));
      expect(vegAudiences, containsAll(['tre_em', 'nguoi_lon_tuoi', 'phu_nu_mang_thai']));

      // "Cà rốt" MUST NOT falsely trigger "Hải sản" or "Cá" allergy!
      expect(DietaryMatcher.findConflictingTerms(vegCarrotSoup, ['Hải sản', 'Cá']), isEmpty);

      // "Trứng lòng đào" MUST be excluded for pregnant women
      final saladAudiences = DietaryMatcher.computeSuitableAudiences(rawEggSalad);
      expect(saladAudiences, isNot(contains('phu_nu_mang_thai')));
    });

    testWidgets('FamilyPersonalizationScreen, RecipeScreen family/audience/diet filters & RecipeDetail allergy/portion scaling work', (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      // 1. Open FamilyPersonalizationScreen -> configure preferences & allergies
      await tester.pumpWidget(_wrapWithTheme(FamilyPersonalizationScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Cá nhân hóa & Gia đình'), findsOneWidget);
      await tester.tap(find.text('Thanh đạm'));
      await tester.pump();

      await tester.drag(find.byType(ListView).first, const Offset(0, -420));
      await tester.pump();
      await tester.tap(find.text('Tôm'));
      await tester.pump();

      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pump();
      await tester.tap(find.text('Lưu thiết lập ăn uống'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(state.dietaryPreferences.likes, contains('Thanh đạm'));
      expect(state.dietaryPreferences.allergies, contains('Tôm'));

      // 2. Switch to Thành viên tab -> add pregnant family member
      await tester.tap(find.text('Thành viên (0)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 150));

      await tester.tap(find.text('Thêm hồ sơ thành viên'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 150));

      await tester.enterText(find.byType(TextField).first, 'Mẹ bầu Lan');
      await tester.tap(find.text('Phụ nữ mang thai'));
      await tester.pump();
      await tester.ensureVisible(find.text('Lưu hồ sơ thành viên'));
      await tester.pump();
      await tester.tap(find.text('Lưu hồ sơ thành viên'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 150));

      expect(state.familyMembers.length, 1);
      expect(state.familyMembers.first.name, 'Mẹ bầu Lan');
      expect(state.familyMembers.first.groupType, 'phu_nu_mang_thai');
      expect(find.text('Mẹ bầu Lan'), findsOneWidget);

      // 3. Open RecipeScreen -> familyFit auto-enabled because allergy was saved; hides shrimp soup & raw-egg salad
      await tester.pumpWidget(
        KeyedSubtree(
          key: const ValueKey('recipe-personalization-test'),
          child: _wrapWithTheme(RecipeScreen(state: state)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.textContaining('Lọc gia đình: 1 thành viên'), findsOneWidget);
      expect(find.text('Canh bí xanh nấu tôm'), findsNothing);
      expect(find.text('Salad bơ trứng lòng đào'), findsNothing);

      // 4. Open RecipeDetailScreen for shrimp soup -> allergy warning + dynamic portion & cost
      final shrimpSoup = state.recipes.firstWhere((r) => r.name.contains('Canh bí xanh nấu tôm'));
      await tester.pumpWidget(
        KeyedSubtree(
          key: const ValueKey('detail-allergy-portion-test'),
          child: _wrapWithTheme(RecipeDetailScreen(state: state, recipe: shrimpSoup)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Cảnh báo dị ứng gia đình!'), findsOneWidget);
      expect(find.textContaining('Tôm'), findsWidgets);

      // Scroll to portion presets & select 6 người (double of default 3 người -> cost 70.000 đ, Bí xanh 800 g)
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -550));
      await tester.pump();
      await tester.tap(find.text('6 người'));
      await tester.pump();
      expect(find.text('800 g'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.textContaining('70.000 đ'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.textContaining('70.000 đ'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Cần ô / Tần ô synonym matching, Cua/Ghẹ & Mắm tôm step exclusion, real image resolver, and PhoneSimulatorShell full-screen toggle do not throw _dependents.isEmpty', (tester) async {
      // 1. Real dish image resolver checks (no meatballs for Bún Đậu!)
      expect(
        SmartCookAssetResolver.recipeImage('1', 'Bún Đậu Chay Thanh Đạm', 'assets/images/food_hero.png'),
        'assets/images/recipes/real_bun_dau_chay.jpg',
      );
      expect(
        SmartCookAssetResolver.recipeImage('2', 'Bún Đậu Mắm Tôm Truyền Thống', 'assets/images/food_hero.png'),
        'assets/images/recipes/real_bun_dau.jpg',
      );
      expect(
        SmartCookAssetResolver.recipeImage('3', 'Canh cần ô nấu thịt bằm', null),
        'assets/images/recipes/real_canh_can_o.jpg',
      );

      // 2. Cua excludes Bánh canh ghẹ & Mắm tôm in steps gets caught
      final banhCanhGhe = Recipe(
        id: 'r-ghe',
        name: 'Bánh canh ghẹ',
        category: 'Bữa trưa',
        minutes: 30,
        difficulty: 'Dễ',
        cost: 55000,
        servings: 2,
        description: 'Bánh canh ghẹ tươi ngọt',
        ingredients: [RecipeIngredient('Ghẹ tươi', 200, 'g')],
        steps: ['Nấu bánh canh ghẹ'],
      );
      expect(DietaryMatcher.findConflictingTerms(banhCanhGhe, ['Cua']), isNotEmpty);

      final stepMamTom = Recipe(
        id: 'r-step-mt',
        name: 'Bún đậu nhà làm',
        category: 'Bữa trưa',
        minutes: 20,
        difficulty: 'Dễ',
        cost: 40000,
        servings: 2,
        description: 'Đậu chiên giòn ăn với bún',
        ingredients: [RecipeIngredient('Đậu hũ', 2, 'bìa'), RecipeIngredient('Bún tươi', 200, 'g')],
        steps: ['Chấm cùng mắm tôm đánh bông với tắc'],
      );
      expect(DietaryMatcher.findConflictingTerms(stepMamTom, ['Mắm tôm']), isNotEmpty);

      // 3. Cần ô / Tần ô / Cải cúc synonym filter on RecipeScreen
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);
      expect(
        state.recipes.where((r) => DietaryMatcher.matchesIngredientQuery(r, 'Cần ô')).length,
        greaterThanOrEqualTo(3),
      );
      expect(
        state.recipes.where((r) => DietaryMatcher.matchesIngredientQuery(r, 'Tần ô')).length,
        greaterThanOrEqualTo(3),
      );

      // 4. PhoneSimulatorShell full-screen toggle & preset switch with live RecipeScreen never throws _dependents.isEmpty
      await tester.pumpWidget(
        SmartCookMotionScope(
          data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
          child: MaterialApp(
            theme: AppTheme.dark,
            builder: (ctx, child) => PhoneSimulatorShell(
              forceEnable: true,
              child: child ?? const SizedBox.shrink(),
            ),
            home: RecipeScreen(state: state),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Toggle Toàn màn hình -> Bật khung điện thoại -> switch iPhone 15
      await tester.tap(find.text('Toàn màn hình'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Bật khung điện thoại'), findsOneWidget);

      await tester.tap(find.text('Bật khung điện thoại'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('iPhone 15'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Open ingredient filter sheet via search bar filter icon -> pick Cần ô -> see Cần ô recipes without crash
      await tester.tap(
        find.byWidgetPredicate((w) => w is SmartCookSvgIcon && w.name == 'filter').first,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Cần ô').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Canh cần ô nấu thịt bằm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Shopping list groups by dish, skips checked ingredients, fixes herb thumbnail, and StepCooking shares finished dish',
      (tester) async {
        // 1. Regression fix: "Rau thơm các loại" must NOT match salmon ("cá" inside "các")
        expect(
          SmartCookAssetResolver.ingredientImage('Rau thơm các loại', null),
          'assets/images/ingredients/rau_thom.jpg',
        );
        expect(
          SmartCookAssetResolver.ingredientImage('Cá hồi fillet', null),
          'assets/images/ingredients/ca_tuoi.jpg',
        );

        await tester.binding.setSurfaceSize(const Size(393, 852));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final state = AppState(apiService: ApiService(baseUrl: ''));
        addTearDown(state.dispose);
        state.fridgeItems = [];
        state.shoppingItems = [];

        final dish = Recipe(
          id: 'r-canh-can-o',
          name: 'Canh cần ô chả cá',
          category: 'Bữa tối',
          minutes: 20,
          difficulty: 'Dễ',
          cost: 45000,
          servings: 3,
          description: 'Canh nóng thanh mát',
          ingredients: [
            RecipeIngredient('Chả cá thác lác', 200, 'g'),
            RecipeIngredient('Rau cần ô', 1, 'bó'),
            RecipeIngredient('Gừng tươi', 1, 'nhánh'),
          ],
          steps: ['Nấu sôi nước gừng rồi thả chả cá và rau cần ô.'],
        );

        // 2. Skipping ticked-off ingredients when adding to Shopping List + tagging dish group
        final added = await state.addScaledMissingIngredientsToShopping(
          dish,
          3,
          alreadyHaveNames: {'Rau cần ô'},
        );
        expect(added, 2);
        expect(state.shoppingItems.length, 2);
        expect(state.shoppingItems.any((i) => i.name == 'Rau cần ô'), isFalse);
        expect(state.shoppingItems.first.sourceNote, 'Món: Canh cần ô chả cá (3 người)');
        expect(state.shoppingItems.every((i) => i.price >= 2000 && i.price % 1000 == 0), isTrue);

        // 3. ShoppingScreen renders dish group header, formatted VND, and supports clearShoppingItems
        await tester.pumpWidget(_wrapWithTheme(ShoppingScreen(state: state)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Tổng chi phí dự tính đi chợ'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Món: Canh cần ô chả cá (3 người)'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Món: Canh cần ô chả cá (3 người)'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Chả cá thác lác'),
          140,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Chả cá thác lác'), findsOneWidget);

        await state.clearShoppingItems(boughtOnly: false);
        await tester.pump();
        expect(state.shoppingItems, isEmpty);

        // 4. StepCookingScreen completion dialog exposes "Chụp ảnh & Khoe thành phẩm" -> opens CreateCommunityPostSheet
        await tester.pumpWidget(
          KeyedSubtree(
            key: const ValueKey('step-cooking-share-test'),
            child: _wrapWithTheme(StepCookingScreen(recipe: dish, state: state, servings: 3)),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.textContaining('Hoàn thành'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Chụp ảnh & Khoe thành phẩm'), findsOneWidget);
        await tester.tap(find.text('Chụp ảnh & Khoe thành phẩm'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(CreateCommunityPostSheet), findsOneWidget);
        expect(find.text('Canh cần ô chả cá'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
