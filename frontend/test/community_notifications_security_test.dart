import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/community_hub_sheets.dart';
import 'package:smartcook/screens/community_screen.dart';
import 'package:smartcook/screens/notifications_screen.dart';
import 'package:smartcook/screens/settings_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/services/engagement_api.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/post_comments_sheet.dart';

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
    EngagementApi.demoHiddenPostIds.clear();
    EngagementApi.demoBlockedUsers.clear();
    EngagementApi.postMetaCache.clear();
    EngagementApi.commentMetaCache.clear();
  });

  group('Modules 9, 10, 11: Community, Notifications & Security tests', () {
    testWidgets('CommunityScreen shows hubs, search, trending filter, post types, vote & share without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapWithTheme(Scaffold(body: CommunityScreen(state: state))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Thử thách'), findsOneWidget);
      expect(find.text('Nấu cùng nhau'), findsOneWidget);
      expect(find.text('Nhật ký bếp'), findsOneWidget);
      expect(find.text('Thịnh hành'), findsOneWidget);
      expect(find.text('Đang theo dõi'), findsOneWidget);

      // Scroll to Bình chọn on first post and tap
      await tester.scrollUntilVisible(
        find.textContaining('Bình chọn'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.tap(find.textContaining('Bình chọn').first);
      await tester.pump();
      expect(find.textContaining('Bình chọn (1)'), findsWidgets);

      // Scroll back up to composer
      await tester.scrollUntilVisible(
        find.text('Bạn đang nghĩ gì về món ăn hôm nay?'),
        -220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      // Open CreateCommunityPostSheet -> verify post type selector ('Hỏi đáp / Giải cứu', 'Video', 'Công thức')
      await tester.tap(find.text('Bạn đang nghĩ gì về món ăn hôm nay?'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Hỏi đáp / Giải cứu'), findsWidgets);
      expect(find.text('Công thức'), findsWidgets);
      expect(find.text('Thực đơn'), findsWidgets);
      expect(find.text('Video'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PostCommentsThread pins author comment to top and toggles comment reactions', (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);
      final post = CommunityPost(
        id: 'p-1',
        author: 'Chủ bếp',
        text: 'Canh cà chua',
        likes: 1,
        comments: 2,
        isOwner: true,
        commentsList: [
          PostComment(id: 'c-1', author: 'An', content: 'Nhìn ngon quá', timeAgo: '2p'),
          PostComment(id: 'c-2', author: 'Bình', content: 'Cho xin công thức ạ', timeAgo: '1p'),
        ],
      );

      EngagementApi.metaForComment('c-2').pinned = true;

      await tester.pumpWidget(
        _wrapWithTheme(
          Scaffold(
            body: PostCommentsThread(
              post: post,
              comments: post.commentsList,
              onReplyTap: (_) {},
              onPinTap: (_) {},
              onReactTap: (_, __) {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Đã ghim'), findsOneWidget);
      expect(find.text('Bỏ ghim'), findsOneWidget);
      expect(find.text('Thả cảm xúc'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ChallengesAndBadgesScreen logs progress and unlocks badge, NotificationSettings & Moderation load', (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      // 1. Join & finish 3-dish challenge to earn badge
      await tester.pumpWidget(_wrapWithTheme(ChallengesAndBadgesScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Tuần lễ ăn rau xanh'), findsOneWidget);
      await tester.tap(find.text('Tham gia thử thách').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      for (int i = 0; i < 3; i++) {
        await tester.tap(find.text('Ghi nhận đã nấu +1 món').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('Bếp xanh'), findsOneWidget);
      expect(find.text('Đã hoàn thành & nhận huy hiệu!'), findsOneWidget);

      // 2. NotificationSettingsScreen & NotificationsScreen render cleanly
      await tester.pumpWidget(_wrapWithTheme(NotificationsScreen(state: state)));
      await tester.pump();
      expect(find.text('Thông báo'), findsOneWidget);

      await tester.pumpWidget(_wrapWithTheme(NotificationSettingsScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Có người thả cảm xúc bài viết'), findsOneWidget);
      expect(find.text('Nhắc lịch thực đơn & nấu ăn'), findsOneWidget);

      // 3. SettingsScreen uses Facebook-style grouped list + Liquid Glass without "Phần 1/2" or "Hiện thêm"
      await tester.pumpWidget(_wrapWithTheme(SettingsScreen(state: state)));
      await tester.pump();
      expect(find.text('Tài khoản'), findsOneWidget);
      expect(find.text('Trải nghiệm nấu ăn'), findsOneWidget);
      expect(find.text('Phần 1'), findsNothing);
      expect(find.text('Hiện thêm'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Thiết lập số lượng người ăn'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Thiết lập số lượng người ăn'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Thanh điều hướng thông minh'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Thanh điều hướng thông minh'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Hiệu ứng Liquid Glass'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Hiệu ứng Liquid Glass'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Chế độ hiệu năng'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chế độ hiệu năng'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Đổi mật khẩu'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Đổi mật khẩu'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Quản lý bài viết, bình luận & bài ẩn'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Quản lý bài viết, bình luận & bài ẩn'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Người dùng đã chặn'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Người dùng đã chặn'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Quản lý loại thông báo'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Quản lý loại thông báo'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Phiên bản ứng dụng'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Phiên bản ứng dụng'), findsOneWidget);

      // Live search filter works without diacritics and restores groups when cleared
      await tester.scrollUntilVisible(
        find.byType(TextField).first,
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(find.byType(TextField).first, 'mat khau');
      await tester.pump();
      expect(find.text('Đổi mật khẩu'), findsOneWidget);
      expect(find.text('Tài khoản'), findsNothing);
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pump();
      expect(find.text('Tài khoản'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    test('EngagementApi calls backend share, vote, and report endpoints accurately', () async {
      final calls = <String>[];
      final mockClient = MockClient((req) async {
        calls.add('${req.method} ${req.url.path}');
        if (req.url.path.endsWith('/share')) {
          return http.Response(jsonEncode({'shares': 4, 'shareLink': 'https://smartcook.app/posts/p1'}), 200);
        }
        if (req.url.path.endsWith('/vote')) {
          return http.Response(jsonEncode({'voted': true, 'voteCount': 9}), 200);
        }
        if (req.url.path.endsWith('/reports')) {
          return http.Response(jsonEncode({'reported': true, 'message': 'OK'}), 200);
        }
        return http.Response('{}', 200);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081')..accessToken = 'tok';
      final engagement = EngagementApi(api, client: mockClient);

      final shareRes = await engagement.sharePost('p1');
      expect(shareRes.shares, 4);

      final meta = await engagement.toggleVote('p1');
      expect(meta.voted, isTrue);
      expect(meta.voteCount, 9);

      final rep = await engagement.reportContent(targetType: 'post', targetId: 'p1', reason: 'Spam');
      expect(rep, 'OK');
      expect(calls, containsAll(['POST /api/community/posts/p1/share', 'POST /api/community/posts/p1/vote', 'POST /api/engagement/reports']));
    });

    testWidgets('CreateCommunityPostSheet dish picker scrolls cleanly with 80+ suggestions on 393x852', (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);
      for (int i = 1; i <= 80; i++) {
        state.recipes.add(
          Recipe(
            id: 'extra-$i',
            name: 'Món ngon SmartCook số $i',
            description: 'Mô tả món ngon SmartCook số $i',
            category: 'Bữa trưa',
            minutes: 25,
            difficulty: 'Dễ',
            cost: 35000,
            servings: 2,
            imageUrl: 'assets/images/food_placeholder.png',
            ingredients: const [],
            steps: const ['Bước 1'],
          ),
        );
      }

      await tester.pumpWidget(_wrapWithTheme(Scaffold(body: CommunityScreen(state: state))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Bạn đang nghĩ gì về món ăn hôm nay?'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byTooltip('Gắn tên món ăn'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Gợi ý từ SmartCook'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Text-only CommunityPost keeps empty imageUrls and renders no fallback image', (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final fromLegacyServer = CommunityPost.fromJson({
        'id': 'legacy-text-only',
        'author': 'Nguyen Thao Hien',
        'text': 'Hôm nay nấu món gì đây ???',
        'imageUrl': 'assets/images/food_hero.png',
        'imageUrls': ['assets/images/food_hero.png'],
        'likes': 0,
        'comments': 0,
      });
      expect(fromLegacyServer.hasImages, isFalse);
      expect(fromLegacyServer.imageUrls, isEmpty);
      expect(fromLegacyServer.imageUrl, isEmpty);

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);
      state.posts = [
        CommunityPost(
          id: 'fresh-text-only',
          author: 'Nguyen Thao Hien',
          text: 'Hôm nay nấu món gì đây ???',
          likes: 0,
          comments: 0,
          isOwner: true,
        ),
      ];

      await tester.pumpWidget(_wrapWithTheme(Scaffold(body: CommunityScreen(state: state))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final card = find.byKey(const ValueKey('community-post-fresh-text-only'));
      await tester.scrollUntilVisible(
        card,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(card, findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('Hôm nay nấu món gì đây ???')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.byType(Image)), findsNothing);
      expect(tester.takeException(), isNull);
    });

    test('AppState.refreshFeed hydrates postType, shares, voteCount and videoUrl after cold start', () async {
      EngagementApi.postMetaCache.clear();
      final client = MockClient((req) async {
        if (req.url.path == '/api/community/posts') {
          return http.Response(
            jsonEncode({
              'page': 0,
              'size': 10,
              'hasMore': false,
              'posts': [
                {
                  'id': 'q-old',
                  'author': 'Nguyen Thao Hien',
                  'text': 'Hôm nay nấu món gì đây ???',
                  'postType': 'question',
                  'videoUrl': 'https://example.com/demo.mp4',
                  'shares': 2,
                  'voteCount': 5,
                  'voted': true,
                  'likes': 1,
                  'comments': 0,
                  'imageUrl': null,
                  'imageUrls': [],
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });
      final state = AppState(apiService: ApiService(baseUrl: 'http://localhost:8081', client: client));
      addTearDown(state.dispose);

      await state.refreshFeed();

      final meta = EngagementApi.metaForPost('q-old');
      expect(meta.postType, equals('question'));
      expect(meta.postTypeLabel, equals('Hỏi đáp & Giải cứu'));
      expect(meta.videoUrl, equals('https://example.com/demo.mp4'));
      expect(meta.shares, equals(2));
      expect(meta.voteCount, equals(5));
      expect(meta.voted, isTrue);
    });

    testWidgets('Redesigned SettingsScreen updates servings, theme modes, glass, performance & sheets across viewports', (tester) async {
      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      Widget buildApp() => AnimatedBuilder(
            animation: state,
            builder: (_, __) => SmartCookGlassScope(
              data: SmartCookGlassData(
                enabled: state.liquidGlassEnabled,
                performanceMode: state.performanceMode,
              ),
              child: SmartCookMotionScope(
                data: SmartCookMotionData(
                  userEnabled: state.motionEnabled,
                  systemDisableAnimations: false,
                ),
                child: MaterialApp(
                  theme: AppTheme.light,
                  darkTheme: AppTheme.dark,
                  themeMode: state.themePreference.flutterThemeMode,
                  home: SettingsScreen(state: state),
                ),
              ),
            ),
          );

      for (final size in [const Size(360, 780), const Size(840, 900)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(buildApp());
        await tester.pump();
        expect(find.text('Tài khoản'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(buildApp());
      await tester.pump();

      // Open Servings bottom sheet, bump from 2 to 3, save and verify AppState persists
      await tester.scrollUntilVisible(
        find.text('Thiết lập số lượng người ăn'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Thiết lập số lượng người ăn'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Số lượng người ăn mặc định'), findsOneWidget);
      await tester.tap(find.byTooltip('Tăng số người'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.text('Lưu số người ăn (3 người)'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      expect(state.servings, 3);
      expect(state.familyServingCount, 3);
      expect(find.text('3 người'), findsOneWidget);

      // Switch to Dark Mode, toggle Liquid Glass off, and switch Performance Mode to Power Saver
      await tester.scrollUntilVisible(
        find.text('Chế độ sáng / tối'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Tối').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(state.themePreference, SmartCookThemePreference.dark);

      await tester.scrollUntilVisible(
        find.text('Hiệu ứng Liquid Glass'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Hiệu ứng Liquid Glass'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(state.liquidGlassEnabled, isFalse);

      await tester.scrollUntilVisible(
        find.text('Chế độ hiệu năng'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Chế độ hiệu năng'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(state.performanceMode, SmartCookPerformanceMode.powerSaver);

      // Open Help sheet cleanly without overflow
      await tester.scrollUntilVisible(
        find.text('Hướng dẫn sử dụng SmartCook'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Hướng dẫn sử dụng SmartCook'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Quét tủ lạnh thông minh bằng AI'), findsOneWidget);
      await tester.tap(find.text('Đóng'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));

      expect(tester.takeException(), isNull);
    });
  });
}
