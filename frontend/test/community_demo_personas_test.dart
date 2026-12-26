import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/screens/community_screen.dart';
import 'package:smartcook/screens/follow_list_screen.dart';
import 'package:smartcook/screens/recipe_screen.dart';
import 'package:smartcook/screens/user_discovery_screen.dart';
import 'package:smartcook/screens/user_profile_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/state/app_state.dart';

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

  group('Part 10 Community Demo Personas & Discovery', () {
    testWidgets('UserDiscoveryScreen shows 10 distinct Vietnamese personas with unique avatars, filter chips, and zero QA accounts',
        (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapWithTheme(UserDiscoveryScreen(state: state)));
      await tester.pumpAndSettle();

      // Ensure 10 unique personas and zero QA tester accounts
      expect(state.newUsers.length, equals(10));
      expect(state.newUsers.where((u) => u.isChef).length, equals(5));
      expect(state.newUsers.where((u) => u.isDemo).length, equals(10));
      expect(
        state.newUsers.map((u) => u.avatarUrl).whereType<String>().toSet().length,
        equals(10),
      );
      expect(find.textContaining('QA'), findsNothing);
      expect(find.textContaining('Audit'), findsNothing);
      final verticalScrollable = find.descendant(
        of: find.byKey(const ValueKey('discovery-main-list')),
        matching: find.byType(Scrollable),
      ).first;
      expect(find.text('Nguyễn Minh Anh'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Võ Ngọc Linh'),
        250,
        scrollable: verticalScrollable,
      );
      expect(find.text('Võ Ngọc Linh'), findsWidgets);
      expect(find.text('Mẫu'), findsWidgets);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('discovery-role-chips')),
        -250,
        scrollable: verticalScrollable,
      );

      final chipScrollable = find.descendant(
        of: find.byKey(const ValueKey('discovery-role-chips')),
        matching: find.byType(Scrollable),
      ).first;

      // Filter by Chef ("Đầu bếp")
      await tester.tap(find.text('Đầu bếp'));
      await tester.pumpAndSettle();
      expect(state.newUsers.length, equals(5));
      expect(state.newUsers.every((u) => u.isChef), isTrue);

      // Scroll horizontal chip strip to Vegetarian ("Món chay") and filter
      await tester.scrollUntilVisible(
        find.text('Món chay'),
        150,
        scrollable: chipScrollable,
      );
      await tester.tap(find.text('Món chay'));
      await tester.pumpAndSettle();
      expect(state.newUsers.length, equals(1));
      expect(state.newUsers.first.fullName, equals('Võ Ngọc Linh'));

      // Reset to all & test search by username/specialty
      await tester.scrollUntilVisible(
        find.text('Tất cả'),
        -200,
        scrollable: chipScrollable,
      );
      await tester.tap(find.text('Tất cả'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'quocbao_bakery');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Phạm Quốc Bảo'), findsWidgets);
      expect(find.text('@quocbao_bakery • Làm bánh & tráng miệng'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Opening persona UserProfileScreen shows chef showcase, real follower count & toggleFollowUser syncs followersCount',
        (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrapWithTheme(
          UserProfileScreen(
            state: state,
            userId: '10000000-0000-4000-a000-000000000001',
            initialName: 'Nguyễn Minh Anh',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nguyễn Minh Anh'), findsWidgets);
      expect(find.text('@chef_minhanh'), findsOneWidget);
      expect(find.text('Đầu bếp món Việt'), findsWidgets);
      expect(find.text('Tài khoản mẫu'), findsOneWidget);
      expect(find.textContaining('Đầu bếp chuyên món việt truyền thống'), findsOneWidget);

      // Initial follower count from real follow graph is 7
      expect(find.text('7'), findsWidgets);

      // Toggle follow button updates follower count cleanly from 7 to 8
      await tester.tap(find.text('Theo dõi').first);
      await tester.pumpAndSettle();
      expect(find.text('8'), findsWidgets);

      // Open Followers sheet and confirm peer persona accounts load with real avatars
      await tester.tap(find.text('Người theo dõi'));
      await tester.pumpAndSettle();
      expect(find.byType(FollowListScreen), findsOneWidget);
      expect(find.text('Trần Hoàng Nam'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('CommunityScreen renders recipe link button ("Xem công thức") and UserProfileScreen hides private posts from other viewers',
        (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((req) async {
        final jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
        if (req.url.path == '/api/users/10000000-0000-4000-a000-000000000005') {
          return http.Response(
            jsonEncode({
              'profile': {
                'id': '10000000-0000-4000-a000-000000000005',
                'fullName': 'Võ Ngọc Linh',
                'username': 'ngoclinh_chay',
                'avatarUrl': 'assets/images/avatars/chef_ngoc_linh.jpg',
                'bio': 'Đầu bếp ẩm thực chay',
                'communityRole': 'CHEF',
                'specialty': 'Ẩm thực chay',
                'roleBadge': 'Đầu bếp món chay',
                'specialtyGroup': 'vegetarian',
                'isDemo': true,
                'postsCount': 1,
                'recipesCount': 0,
                'followersCount': 5,
                'followingCount': 4,
              },
            }),
            200,
            headers: jsonHeaders,
          );
        }
        if (req.url.path == '/api/community/users/10000000-0000-4000-a000-000000000005/posts') {
          return http.Response(
            jsonEncode({
              'posts': [
                {
                  'id': 'pub-chay-1',
                  'authorId': '10000000-0000-4000-a000-000000000005',
                  'author': 'Võ Ngọc Linh',
                  'authorUsername': 'ngoclinh_chay',
                  'authorAvatarUrl': 'assets/images/avatars/chef_ngoc_linh.jpg',
                  'authorRole': 'CHEF',
                  'authorRoleBadge': 'Đầu bếp món chay',
                  'authorIsDemo': true,
                  'isDemo': true,
                  'title': 'Đậu hũ sốt cà chua chuẩn vị',
                  'text': 'Bí quyết chiên đậu hũ giòn rụm trước khi sốt cà.',
                  'dishName': 'Đậu hũ sốt cà chua',
                  'privacyKey': 'public',
                  'privacy': 'Công khai',
                  'likes': 9,
                  'comments': 1,
                },
                {
                  'id': 'priv-leak-test',
                  'authorId': '10000000-0000-4000-a000-000000000005',
                  'author': 'Võ Ngọc Linh',
                  'text': 'Ghi chú riêng tư KHÔNG ĐƯỢC LỘ',
                  'privacyKey': 'private',
                  'privacy': 'Chỉ mình tôi',
                },
              ],
              'page': 0,
              'hasMore': false,
            }),
            200,
            headers: jsonHeaders,
          );
        }
        if (req.url.path.endsWith('/recipes')) {
          return http.Response(jsonEncode({'recipes': []}), 200, headers: jsonHeaders);
        }
        if (req.url.path.endsWith('/stories')) {
          return http.Response(jsonEncode({'stories': []}), 200, headers: jsonHeaders);
        }
        return http.Response('{}', 200, headers: jsonHeaders);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: mockClient);
      final state = AppState(apiService: api);
      addTearDown(state.dispose);

      // 1. Verify UserProfileScreen filters out private post even if API payload returned one, and renders "Xem công thức"
      await tester.pumpWidget(
        _wrapWithTheme(
          UserProfileScreen(
            state: state,
            userId: '10000000-0000-4000-a000-000000000005',
            initialName: 'Võ Ngọc Linh',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Đậu hũ sốt cà chua chuẩn vị'), findsOneWidget);
      expect(find.text('Ghi chú riêng tư KHÔNG ĐƯỢC LỘ'), findsNothing);
      expect(find.text('Xem công thức'), findsOneWidget);

      // Tapping "Xem công thức" navigates straight to RecipeDetailScreen
      await tester.tap(find.text('Xem công thức'));
      await tester.pumpAndSettle();
      expect(find.byType(RecipeDetailScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('CommunityScreen feed displays role badge, demo badge, post title and Xem công thức action', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapWithTheme(Scaffold(body: CommunityScreen(state: state))));
      await tester.pumpAndSettle();

      expect(find.text('Đầu bếp món Việt'), findsWidgets);
      expect(find.text('Mẫu'), findsWidgets);
      expect(find.text('Xem công thức'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
