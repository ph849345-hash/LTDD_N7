import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/community_screen.dart';
import 'package:smartcook/screens/fridge_screen.dart';
import 'package:smartcook/screens/notifications_screen.dart';
import 'package:smartcook/screens/planner_screen.dart';
import 'package:smartcook/screens/recipe_screen.dart';
import 'package:smartcook/screens/user_discovery_screen.dart';
import 'package:smartcook/screens/user_profile_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/double_tap_heart_image.dart';
import 'package:smartcook/widgets/horizontal_bar.dart';
import 'package:smartcook/widgets/post_comments_sheet.dart';
import 'package:smartcook/widgets/reaction_bar.dart';

// 1x1 PNG pixel hợp lệ
final Uint8List _samplePngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X2dIAAAAASUVORK5CYII=',
);

Widget _wrapTestApp(
  Widget child, {
  bool liquidGlassEnabled = true,
  bool motionEnabled = false,
  ThemeData? theme,
}) {
  return SmartCookGlassScope(
    data: SmartCookGlassData(enabled: liquidGlassEnabled),
    child: SmartCookMotionScope(
      data: SmartCookMotionData(
        userEnabled: motionEnabled,
        systemDisableAnimations: !motionEnabled,
      ),
      child: MaterialApp(
        scrollBehavior: const SmartCookScrollBehavior(),
        theme: theme ?? AppTheme.build(SmartCookSeason.spring, Brightness.light, glassEnabled: liquidGlassEnabled),
        home: child is Scaffold ? child : Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CommentComposerBar.debugPickOverride = null;
  });

  tearDown(() {
    CommentComposerBar.debugPickOverride = null;
  });

  group('1. Thanh danh mục / bộ lọc cuộn ngang mượt trên nhiều thiết bị & Liquid Glass', () {
    testWidgets('SmartCookHorizontalStrip hỗ trợ kéo chuột, lăn bánh xe chuột và không ẩn mất khi chọn mục',
        (tester) async {
      int selectedIdx = 0;
      await tester.pumpWidget(
        _wrapTestApp(
          StatefulBuilder(
            builder: (_, setState) {
              return Scaffold(
                body: SizedBox(
                  width: 320,
                  child: SmartCookHorizontalStrip(
                    key: const ValueKey('test-strip'),
                    height: 44,
                    selectedIndex: selectedIdx,
                    itemCount: 8,
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: () => setState(() => selectedIdx = i),
                      child: Container(
                        width: 110,
                        alignment: Alignment.center,
                        child: Text('Danh mục $i'),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scrollable = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(const ValueKey('test-strip')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrollable.position.pixels, equals(0.0));
      expect(scrollable.position.maxScrollExtent, greaterThan(200.0));

      // Không hiển thị thanh scrollbar dày mặc định
      expect(
        find.descendant(of: find.byKey(const ValueKey('test-strip')), matching: find.byType(Scrollbar)),
        findsNothing,
      );

      // Kéo ngang bằng chuột (Desktop/Web)
      final mouseDrag = await tester.startGesture(
        const Offset(240, 22),
        kind: PointerDeviceKind.mouse,
      );
      await mouseDrag.moveBy(const Offset(-140, 0));
      await mouseDrag.up();
      await tester.pumpAndSettle();
      final afterMouseDrag = scrollable.position.pixels;
      expect(afterMouseDrag, greaterThan(80.0));

      // Lăn bánh xe chuột (PointerScrollEvent dọc) chuyển thành cuộn ngang
      final wheelPointer = TestPointer(77, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(wheelPointer.hover(const Offset(160, 22)));
      await tester.sendEventToBinding(wheelPointer.scroll(const Offset(0, 90)));
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThan(afterMouseDrag));

      // Chọn một mục ở cuối không làm thanh nhảy về vị trí 0
      final savedBeforeTap = scrollable.position.pixels;
      await tester.tap(find.text('Danh mục 3'));
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThanOrEqualTo(savedBeforeTap - 120));
    });

    testWidgets('Thanh danh mục các màn hình chính vuốt ngang mượt ở chiều rộng hẹp (Glass ON & OFF)',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(apiService: ApiService(baseUrl: ''));
      addTearDown(state.dispose);

      for (final glass in [true, false]) {
        // UserDiscoveryScreen
        await tester.pumpWidget(_wrapTestApp(UserDiscoveryScreen(state: state), liquidGlassEnabled: glass));
        await tester.pumpAndSettle();
        final discoveryScroll = find.descendant(
          of: find.byKey(const ValueKey('discovery-role-chips')),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('Món ăn gia đình'),
          180,
          scrollable: discoveryScroll,
        );
        await tester.pumpAndSettle();
        expect(find.text('Món ăn gia đình'), findsOneWidget);

        // RecipeScreen (cả 3 hàng bộ lọc)
        await tester.pumpWidget(_wrapTestApp(RecipeScreen(state: state), liquidGlassEnabled: glass));
        await tester.pumpAndSettle();
        for (final keyStr in [
          'recipe-category-filters',
          'recipe-difficulty-filters',
          'recipe-dietary-filters',
        ]) {
          final s = find.descendant(of: find.byKey(ValueKey(keyStr)), matching: find.byType(Scrollable)).first;
          final sState = tester.state<ScrollableState>(s);
          expect(sState.position.maxScrollExtent, greaterThan(0));
          await tester.drag(s, const Offset(-140, 0));
          await tester.pumpAndSettle();
          expect(sState.position.pixels, greaterThan(20));
        }

        // CommunityScreen filters + FridgeScreen + PlannerScreen + NotificationsScreen + UserProfileScreen
        await tester.pumpWidget(_wrapTestApp(CommunityScreen(state: state), liquidGlassEnabled: glass));
        await tester.pumpAndSettle();
        final commFilters = find.descendant(
          of: find.byKey(const ValueKey('community-feed-filters')),
          matching: find.byType(Scrollable),
        ).first;
        await tester.drag(commFilters, const Offset(-160, 0));
        await tester.pumpAndSettle();
        expect(tester.state<ScrollableState>(commFilters).position.pixels, greaterThan(20));

        await tester.pumpWidget(_wrapTestApp(FridgeScreen(state: state), liquidGlassEnabled: glass));
        await tester.pumpAndSettle();
        final fridgeStrip = find.descendant(
          of: find.byKey(const ValueKey('fridge-category-filters')),
          matching: find.byType(Scrollable),
        ).first;
        expect(tester.state<ScrollableState>(fridgeStrip).position.maxScrollExtent, greaterThan(0));

        await tester.pumpWidget(_wrapTestApp(PlannerScreen(state: state), liquidGlassEnabled: glass));
        await tester.pumpAndSettle();
        final plannerStrip = find.descendant(
          of: find.byKey(const ValueKey('planner-day-chips')),
          matching: find.byType(Scrollable),
        ).first;
        await tester.drag(plannerStrip, const Offset(-180, 0));
        await tester.pumpAndSettle();
        expect(tester.state<ScrollableState>(plannerStrip).position.pixels, greaterThan(20));

        await tester.pumpWidget(_wrapTestApp(NotificationsScreen(state: state), liquidGlassEnabled: glass));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _wrapTestApp(
            UserProfileScreen(state: state, userId: state.currentUserId ?? 'demo-user-me'),
            liquidGlassEnabled: glass,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('2. Cảm xúc Facebook (nhấn giữ, trượt chọn, chạm đơn, nháy đúp tim ảnh & đồng bộ)', () {
    testWidgets('Chạm đơn Thích / Gỡ, nhấn giữ trượt chọn 6 cảm xúc & nháy đúp tim idempotent', (tester) async {
      final post = CommunityPost(
        id: 'p-react-1',
        author: 'Minh Anh',
        title: 'Phở bò tái chín',
        text: 'Nước dùng trong veo.',
        dishName: 'Phở bò',
        imageUrl: 'assets/images/recipes/pho_bo.jpg',
        likes: 4,
        comments: 0,
      );

      final state = AppState();
      state.posts.insert(0, post);

      await tester.pumpWidget(
        _wrapTestApp(
          motionEnabled: true,
          Scaffold(
            body: Center(
              child: ListenableBuilder(
                listenable: state,
                builder: (_, __) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DoubleTapHeartImage(
                      onDoubleTapHeart: () => state.lovePostFromDoubleTap(post),
                      child: const SizedBox(width: 240, height: 140),
                    ),
                    PostReactionControl(
                      post: post,
                      onSelectReaction: (r) => state.reactToPost(post, reaction: r),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      // 1. Nhấn đơn khi chưa thả -> mặc định chọn 👍 Thích (like), likes = 5
      await tester.tap(find.byKey(const ValueKey('reaction-main-btn-p-react-1')));
      await tester.pumpAndSettle();
      expect(post.liked, isTrue);
      expect(post.myReaction, equals('like'));
      expect(post.likes, equals(5));

      // 2. Nhấn đơn lần nữa -> bỏ cảm xúc, likes = 4
      await tester.tap(find.byKey(const ValueKey('reaction-main-btn-p-react-1')));
      await tester.pumpAndSettle();
      expect(post.liked, isFalse);
      expect(post.myReaction, isNull);
      expect(post.likes, equals(4));

      // 3. Nhấn giữ nút cảm xúc -> mở khay 6 biểu tượng và trượt sang 😮 Wow rồi thả tay
      final btnCenter = tester.getCenter(find.byKey(const ValueKey('reaction-main-btn-p-react-1')));
      final lp = await tester.startGesture(btnCenter);
      await tester.pump(const Duration(milliseconds: 650));

      final trayFinder = find.byKey(const ValueKey('reaction-tray-p-react-1'));
      expect(trayFinder, findsOneWidget);
      for (final emoji in ['👍', '❤️', '😆', '😮', '😢', '😡']) {
        expect(find.descendant(of: trayFinder, matching: find.text(emoji)), findsOneWidget);
      }

      // Trượt ngón tay lên vị trí 😮 Wow rồi nhả
      final wowCenter = tester.getCenter(find.byKey(const ValueKey('reaction-tray-option-wow')));
      await lp.moveTo(wowCenter);
      await tester.pump(const Duration(milliseconds: 100));
      await lp.up();
      await tester.pumpAndSettle();
      expect(post.liked, isTrue);
      expect(post.myReaction, equals('wow'));
      expect(post.likes, equals(5));
      expect(trayFinder, findsNothing);

      // 4. Nháy đúp ảnh khi đang thả 'wow' -> đổi thành 'love', tổng likes giữ nguyên 5 + hiện tim động
      final imgCenter = tester.getCenter(find.byType(DoubleTapHeartImage));
      await tester.tapAt(imgCenter);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(imgCenter);
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byKey(const ValueKey('double-tap-heart-overlay')), findsOneWidget);
      expect(post.myReaction, equals('love'));
      expect(post.likes, equals(5));
      await tester.pumpAndSettle();

      // 5. Nháy đúp lại lần nữa khi đã là 'love' -> KHÔNG gỡ tim, likes vẫn là 5
      await tester.tapAt(imgCenter);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(imgCenter);
      await tester.pumpAndSettle();
      expect(post.liked, isTrue);
      expect(post.myReaction, equals('love'));
      expect(post.likes, equals(5));
    });

    test('AppState reaction guard: chặn chưa đăng nhập khi có API, chống gửi trùng setOnly & hoàn tác khi API lỗi',
        () async {
      int likeApiCalls = 0;
      bool shouldFail = false;

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/like')) {
          likeApiCalls++;
          if (shouldFail) {
            return http.Response(jsonEncode({'message': 'Lỗi máy chủ'}), 500);
          }
          final decoded = req.body.isNotEmpty ? jsonDecode(req.body) as Map<String, dynamic> : {};
          return http.Response(
            jsonEncode({
              'liked': true,
              'myReaction': decoded['reaction'] ?? 'love',
              'likes': 1,
              'reactions': {(decoded['reaction'] ?? 'love').toString(): 1},
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: client);
      final state = AppState(apiService: api);
      final post = CommunityPost(id: 'p-api-1', author: 'Chef', text: 'Test', likes: 0, comments: 0);
      state.posts.add(post);

      // Chưa đăng nhập -> từ chối gọi API & không thay đổi likes
      state.isLoggedIn = false;
      api.accessToken = null;
      final rejected = await state.lovePostFromDoubleTap(post);
      expect(rejected, isFalse);
      expect(likeApiCalls, equals(0));
      expect(post.likes, equals(0));

      // Đăng nhập -> nháy đúp thả 'love' (gọi 1 lần)
      api.accessToken = 'tok-123';
      state.isLoggedIn = true;
      expect(await state.lovePostFromDoubleTap(post), isTrue);
      expect(likeApiCalls, equals(1));
      expect(post.myReaction, equals('love'));

      // Nháy đúp thêm lần nữa khi đã 'love' -> idempotent, không gọi thêm API
      expect(await state.lovePostFromDoubleTap(post), isTrue);
      expect(likeApiCalls, equals(1));

      // Thử chuyển sang 'haha' khi API lỗi 500 -> hoàn tác đúng về 'love'
      shouldFail = true;
      expect(await state.reactToPost(post, reaction: 'haha'), isFalse);
      expect(post.liked, isTrue);
      expect(post.myReaction, equals('love'));
      expect(post.likes, equals(1));
    });
  });

  group('3. Bình luận đính kèm hình ảnh (nút +, menu, xem trước, xóa, chỉ ảnh & đồng bộ API)', () {
    testWidgets('Nút + mở menu Thư viện / Camera, xem trước & xóa, gửi bình luận chỉ ảnh và xem phóng to',
        (tester) async {
      final post = CommunityPost(
        id: 'p-cmt-1',
        author: 'Trần Hoàng Nam',
        text: 'Món kho ngon cơm',
        likes: 2,
        comments: 0,
      );
      final state = AppState();
      state.posts.add(post);

      CommentComposerBar.debugPickOverride = (ctx, source) async {
        return XFile.fromData(
          _samplePngBytes,
          name: source == ImageSource.camera ? 'cam.png' : 'gallery.png',
        );
      };

      await tester.pumpWidget(
        _wrapTestApp(
          motionEnabled: true,
          Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showPostCommentsBottomSheet(
                    context: ctx,
                    state: state,
                    post: post,
                  ),
                  child: const Text('Mở bình luận'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mở bình luận'));
      await tester.pumpAndSettle();

      // Nút + hiện bên trái khung nhập bình luận
      expect(find.byKey(const ValueKey('comment-attach-btn')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('comment-attach-btn')));
      await tester.pumpAndSettle();

      expect(find.text('Chọn ảnh từ thư viện'), findsOneWidget);
      expect(find.text('Chụp ảnh bằng camera'), findsOneWidget);

      // Chọn ảnh từ thư viện -> hiển thị thumbnail xem trước
      await tester.tap(find.byKey(const ValueKey('comment-pick-gallery')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('comment-preview-item-0')), findsOneWidget);

      // Xóa ảnh xem trước bằng nút ×
      await tester.tap(find.byKey(const ValueKey('comment-remove-img-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('comment-preview-item-0')), findsNothing);

      // Chụp ảnh từ camera và gửi bình luận CHỈ CÓ ẢNH (không nhập chữ)
      await tester.tap(find.byKey(const ValueKey('comment-attach-btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('comment-pick-camera')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('comment-preview-item-0')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('comment-submit-btn')));
      await tester.pumpAndSettle();

      expect(post.comments, equals(1));
      expect(post.commentsList.length, equals(1));
      expect(post.commentsList.first.content, equals(''));
      expect(post.commentsList.first.imageUrls.length, equals(1));

      // Thumbnail hiển thị trong bong bóng bình luận và bấm vào mở xem phóng to
      final bubbleImg = find.byKey(const ValueKey('comment-bubble-image-0'));
      expect(bubbleImg, findsOneWidget);
      await tester.tap(bubbleImg);
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
    });

    test('Upload ảnh bình luận trước khi gửi metadata & giữ lại nháp nếu upload lỗi', () async {
      bool failUpload = false;
      int uploadCalls = 0;
      int commentCalls = 0;
      Map<String, dynamic>? sentCommentPayload;

      final client = MockClient((req) async {
        if (req.url.path == '/api/community/upload') {
          uploadCalls++;
          if (failUpload) {
            return http.Response.bytes(
              utf8.encode(jsonEncode({'message': 'Upload thất bại'})),
              500,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response.bytes(
            utf8.encode(jsonEncode({'urls': ['/api/community/media/uploaded-cmt.png']})),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path == '/api/community/posts/post-1/comments') {
          commentCalls++;
          sentCommentPayload = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'comment': {
                'id': 'c-1',
                'author': 'Minh Anh',
                'content': sentCommentPayload!['content'],
                'imageUrl': '/api/community/media/uploaded-cmt.png',
                'imageUrls': ['/api/community/media/uploaded-cmt.png'],
                'createdAt': DateTime.now().toIso8601String(),
              }
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: client);
      api.accessToken = 'tok-123';
      final state = AppState(apiService: api)..isLoggedIn = true;
      final post = CommunityPost(id: 'post-1', author: 'Chef', text: 'Test', likes: 0, comments: 0);
      state.posts.add(post);

      final imgFile = XFile.fromData(_samplePngBytes, name: 'test_upload.png');

      // 1. Khi upload lỗi -> KHÔNG tạo bình luận, ném ngoại lệ để UI giữ lại ảnh/chữ nháp
      failUpload = true;
      await expectLater(
        () => state.addComment(post.id, 'Đính kèm thử', imageFiles: [imgFile]),
        throwsException,
      );
      expect(uploadCalls, equals(1));
      expect(commentCalls, equals(0));
      expect(post.comments, equals(0));

      // 2. Khi upload thành công -> tạo bình luận chứa URL máy chủ (không chứa data: Base64)
      failUpload = false;
      final created = await state.addComment(post.id, 'Ảnh thực tế đây ạ', imageFiles: [imgFile]);
      expect(uploadCalls, equals(2));
      expect(commentCalls, equals(1));
      expect(
        sentCommentPayload?['imageUrls'],
        equals(['http://localhost:8081/api/community/media/uploaded-cmt.png']),
      );
      expect(created?.imageUrl, equals('http://localhost:8081/api/community/media/uploaded-cmt.png'));
      expect(post.comments, equals(1));
    });
  });
}
