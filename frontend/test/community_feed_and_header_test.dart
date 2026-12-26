import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/community_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/post_author_header.dart';

Widget _wrapWithTheme(
  Widget child, {
  ThemeData? theme,
  bool liquidGlass = false,
}) {
  return SmartCookMotionScope(
    data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
    child: SmartCookGlassScope(
      data: SmartCookGlassData(enabled: liquidGlass),
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(body: child),
      ),
    ),
  );
}

CommunityPost _samplePost({
  required String id,
  required String author,
  String? specialty = 'Đầu bếp tại gia',
  String? roleBadge = 'Đầu bếp',
  bool isDemo = true,
  bool followingAuthor = false,
  DateTime? createdAt,
}) {
  return CommunityPost(
    id: id,
    authorId: 'author-$id',
    author: author,
    authorAvatarUrl: 'assets/images/avatars/chef_minh_anh.jpg',
    authorRole: 'CHEF',
    authorSpecialty: specialty,
    authorRoleBadge: roleBadge,
    authorIsDemo: isDemo,
    isDemo: isDemo,
    followingAuthor: followingAuthor,
    text: 'Chia sẻ món ăn ngon chuẩn vị gia đình.',
    dishName: 'Thịt kho tộ',
    likes: 12,
    comments: 2,
    createdAt: createdAt ?? DateTime.now().subtract(const Duration(minutes: 7)),
  );
}

Map<String, dynamic> _jsonPost({
  required String id,
  required String author,
  required DateTime createdAt,
}) {
  return {
    'id': id,
    'authorId': 'u-$id',
    'author': author,
    'authorAvatarUrl': 'assets/images/avatars/chef_minh_anh.jpg',
    'authorRole': 'CHEF',
    'authorSpecialty': 'Món Việt truyền thống',
    'authorRoleBadge': 'Đầu bếp món Việt',
    'authorIsDemo': true,
    'isDemo': true,
    'title': 'Món ngon $id',
    'text': 'Nội dung bài viết thực tế $id cho cộng đồng SmartCook.',
    'dishName': 'Thịt kho tộ',
    'privacyKey': 'public',
    'privacy': 'Công khai',
    'likes': 5,
    'comments': 1,
    'createdAt': createdAt.toIso8601String(),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PostAuthorHeader 3-zone alignment & name truncation tests', () {
    testWidgets('Short names display completely without ellipsis while long names truncate on 1 line with zero button collision',
        (tester) async {
      tester.view.physicalSize = const Size(440, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final shortName in ['Vy', 'Minh Anh', 'Hoàng Nam', 'Thu Hà', 'Ngọc Linh']) {
        await tester.pumpWidget(
          _wrapWithTheme(
            Padding(
              padding: const EdgeInsets.all(22),
              child: PostAuthorHeader(
                post: _samplePost(id: 'short', author: shortName),
                onAuthorTap: () {},
                onFollow: () {},
                onBookmark: () {},
                onMenuSelected: (_) {},
                menuItems: (_) => const [PopupMenuItem(value: 'hide', child: Text('Ẩn'))],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final textFinder = find.text(shortName);
        expect(textFinder, findsOneWidget);
        final renderPara = tester.renderObject<RenderParagraph>(textFinder);
        expect(renderPara.didExceedMaxLines, isFalse,
            reason: 'Tên ngắn "$shortName" phải hiển thị đầy đủ không bị cắt ...');
      }

      tester.view.physicalSize = const Size(390, 844);
      for (final longName in [
        'Nguyễn Đặng Thành Đạt',
        'Trần Nguyễn Minh Hoàng',
        'Phạm Thị Ngọc Bảo Châu',
      ]) {
        await tester.pumpWidget(
          _wrapWithTheme(
            Padding(
              padding: const EdgeInsets.all(38), // simulates card horizontal padding inside 390px phone
              child: PostAuthorHeader(
                post: _samplePost(id: 'long', author: longName, followingAuthor: false),
                onAuthorTap: () {},
                onFollow: () {},
                onBookmark: () {},
                onMenuSelected: (_) {},
                menuItems: (_) => const [PopupMenuItem(value: 'hide', child: Text('Ẩn'))],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final nameFinder = find.text(longName);
        expect(nameFinder, findsOneWidget);
        final nameRect = tester.getRect(nameFinder);
        final followRect = tester.getRect(find.text('Theo dõi'));
        final avatarRect = tester.getRect(find.byType(ClipRRect).first);

        expect(avatarRect.width, equals(avatarRect.height), reason: 'Avatar tròn không được co méo');
        expect(avatarRect.width, inInclusiveRange(40.0, 44.0));
        expect(nameRect.right, lessThanOrEqualTo(followRect.left + 1.0),
            reason: 'Tên dài "$longName" không được đè lên nút Theo dõi');
        expect(nameRect.height, lessThan(26.0), reason: 'Tên dài chỉ được hiển thị trên 1 dòng');

        final renderPara = tester.renderObject<RenderParagraph>(nameFinder);
        expect(renderPara.didExceedMaxLines, isTrue,
            reason: 'Tên dài trên màn hình hẹp phải cắt gọn bằng ... ở cuối dòng');
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Narrow phone 320px, wide screen 720px, Dark Mode & Liquid Glass keep header intact without overflow',
        (tester) async {
      // Narrow 320px phone with Dark Mode + Liquid Glass ON + "Đang theo dõi" state
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrapWithTheme(
          Padding(
            padding: const EdgeInsets.all(22),
            child: PostAuthorHeader(
              post: _samplePost(
                id: 'narrow',
                author: 'Nguyễn Đặng Thành Đạt',
                followingAuthor: true,
              ),
              onAuthorTap: () {},
              onFollow: () {},
              onBookmark: () {},
              onMenuSelected: (_) {},
              menuItems: (_) => const [PopupMenuItem(value: 'hide', child: Text('Ẩn'))],
            ),
          ),
          theme: AppTheme.build(
            SmartCookSeason.classic,
            Brightness.dark,
            glassEnabled: true,
          ),
          liquidGlass: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Đang theo dõi'), findsOneWidget);
      expect(find.text('Mẫu'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Wide screen 720px: long name should fit cleanly without unnecessary ellipsis
      tester.view.physicalSize = const Size(720, 900);
      await tester.pumpAndSettle();
      final widePara = tester.renderObject<RenderParagraph>(find.text('Nguyễn Đặng Thành Đạt'));
      expect(widePara.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('Facebook-style Pull to Refresh & Infinite Scroll feed sync tests', () {
    testWidgets('Cold load, Infinite Scroll with beforeCursor, Pull to Refresh merge without duplicates, and API error handling',
        (tester) async {
      tester.view.physicalSize = const Size(412, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final baseTime = DateTime(2026, 12, 25, 20, 0);
      final page0Posts = List.generate(
        10,
        (i) => _jsonPost(
          id: 'post-${100 - i}',
          author: i == 0 ? 'Nguyễn Đặng Thành Đạt' : 'Minh Anh',
          createdAt: baseTime.subtract(Duration(minutes: i * 3)),
        ),
      );
      final page1Posts = List.generate(
        4,
        (i) => _jsonPost(
          id: 'post-${90 - i}',
          author: 'Võ Ngọc Linh',
          createdAt: baseTime.subtract(Duration(minutes: 40 + i * 3)),
        ),
      );

      bool simulateNewPost = false;
      bool simulateNetworkError = false;
      final recordedCalls = <String>[];

      final client = MockClient((req) async {
        final jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
        if (req.url.path == '/api/community/stories') {
          return http.Response(jsonEncode({'stories': []}), 200, headers: jsonHeaders);
        }
        if (req.url.path == '/api/community/posts') {
          recordedCalls.add(req.url.query);
          if (simulateNetworkError) {
            return http.Response(jsonEncode({'message': 'Mất kết nối máy chủ'}), 503, headers: jsonHeaders);
          }
          final beforeCursor = req.url.queryParameters['beforeCursor'];
          if (beforeCursor == 'cursor-page-0-end') {
            return http.Response(
              jsonEncode({
                'posts': page1Posts,
                'page': 1,
                'hasMore': false,
                'nextCursor': null,
              }),
              200,
              headers: jsonHeaders,
            );
          }

          final topList = simulateNewPost
              ? [
                  _jsonPost(
                    id: 'post-fresh-999',
                    author: 'Phạm Quốc Bảo',
                    createdAt: baseTime.add(const Duration(minutes: 5)),
                  ),
                  ...page0Posts.take(9),
                ]
              : page0Posts;

          return http.Response(
            jsonEncode({
              'posts': topList,
              'page': 0,
              'hasMore': true,
              'headCursor': 'cursor-head',
              'nextCursor': 'cursor-page-0-end',
            }),
            200,
            headers: jsonHeaders,
          );
        }
        return http.Response('{}', 200, headers: jsonHeaders);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: client);
      final state = AppState(apiService: api);
      addTearDown(state.dispose);

      // 1. Initial load
      await tester.pumpWidget(_wrapWithTheme(CommunityScreen(state: state)));
      await tester.pumpAndSettle();

      expect(state.posts.length, equals(10));
      expect(find.text('Kéo xuống để làm mới'), findsOneWidget);

      // 2. Scroll to bottom triggers Infinite Scroll with beforeCursor once
      final scrollable = find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.text('Bạn đã xem hết bài viết mới nhất trên bảng tin.'),
        500,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();

      expect(state.posts.length, equals(14));
      expect(state.posts.map((p) => p.id).toSet().length, equals(14),
          reason: 'Không được trùng bài viết khi phân trang');
      expect(recordedCalls.any((q) => q.contains('beforeCursor=cursor-page-0-end')), isTrue);

      // 3. Scroll back to top and Pull-to-Refresh when a brand-new post exists
      final scrollCtrl = tester.widget<CustomScrollView>(find.byType(CustomScrollView)).controller!;
      scrollCtrl.jumpTo(0);
      await tester.pumpAndSettle();

      simulateNewPost = true;
      await tester.fling(find.byType(CustomScrollView), const Offset(0, 420), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      // Merged at top without duplicates AND preserved previously loaded tail items!
      expect(state.posts.first.id, equals('post-fresh-999'));
      expect(state.posts.any((p) => p.id == 'post-90'), isTrue,
          reason: 'Không làm mất bài viết các trang cũ người dùng đã cuộn');
      expect(state.posts.map((p) => p.id).toSet().length, equals(state.posts.length));

      // 4. Pull-to-Refresh when no new posts arrive -> preserves count, zero duplicates
      final countAfterUpdate = state.posts.length;
      await tester.fling(find.byType(CustomScrollView), const Offset(0, 420), 1000);
      await tester.pumpAndSettle();
      expect(state.posts.length, equals(countAfterUpdate));

      // 5. Pull-to-Refresh on network failure shows honest error without wiping feed
      simulateNetworkError = true;
      await tester.fling(find.byType(CustomScrollView), const Offset(0, 420), 1000);
      await tester.pumpAndSettle();

      expect(find.text('Không thể kết nối, vui lòng thử lại.'), findsAtLeastNWidgets(1));
      expect(state.posts.length, equals(countAfterUpdate));

      // 6. Like & Bookmark still work after refresh cycle
      await state.toggleBookmarkPost(state.posts.first);
      expect(state.posts.first.bookmarked, isTrue);
      await state.toggleLike(state.posts.first);
      expect(state.posts.first.liked, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
