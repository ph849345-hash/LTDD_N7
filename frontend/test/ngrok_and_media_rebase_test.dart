import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/services/engagement_api.dart';
import 'package:smartcook/services/kitchen_api.dart';
import 'package:smartcook/services/nutrition_api.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/common.dart';
import 'package:smartcook/widgets/server_connection_sheet.dart';

http.Response _jsonResp(Object data, {int status = 200}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(data)),
    status,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ngrok normalization, media URL rebasing & headers', () {
    test('normalizeServerUrl enforces HTTPS without port 8081 for ngrok domains', () {
      expect(
        ApiService.normalizeServerUrl('smartcook-dev.ngrok-free.app/'),
        'https://smartcook-dev.ngrok-free.app',
      );
      expect(
        ApiService.normalizeServerUrl('http://smartcook-dev.ngrok-free.app:8081/'),
        'https://smartcook-dev.ngrok-free.app',
      );
      expect(
        ApiService.normalizeServerUrl('https://abc.ngrok-free.dev/'),
        'https://abc.ngrok-free.dev',
      );
      expect(
        ApiService.normalizeServerUrl('192.168.1.50'),
        'http://192.168.1.50:8081',
      );
    });

    test('resolveServerMediaUrl rewrites stale localhost/LAN/old-ngrok internal media URLs to active host', () {
      const liveNgrok = 'https://live-2027.ngrok-free.dev';

      expect(
        ApiService.resolveServerMediaUrl(
          'http://localhost:8081/api/community/media/1705583b.png',
          baseUrl: liveNgrok,
        ),
        '$liveNgrok/api/community/media/1705583b.png',
      );
      expect(
        ApiService.resolveServerMediaUrl(
          'http://127.0.0.1:8081/api/community/media/c8af1886.jpg',
          baseUrl: liveNgrok,
        ),
        '$liveNgrok/api/community/media/c8af1886.jpg',
      );
      expect(
        ApiService.resolveServerMediaUrl(
          'https://expired-old.ngrok-free.app/api/community/media/4929b408.jpg',
          baseUrl: liveNgrok,
        ),
        '$liveNgrok/api/community/media/4929b408.jpg',
      );
      expect(
        ApiService.resolveServerMediaUrl(
          '/api/community/media/new.jpg',
          baseUrl: liveNgrok,
        ),
        '$liveNgrok/api/community/media/new.jpg',
      );
      expect(
        ApiService.resolveServerMediaUrl(
          'https://images.unsplash.com/photo-12345',
          baseUrl: liveNgrok,
        ),
        'https://images.unsplash.com/photo-12345',
      );
      expect(
        ApiService.resolveServerMediaUrl(
          'assets/images/avatars/chef_minh_anh.jpg',
          baseUrl: liveNgrok,
        ),
        'assets/images/avatars/chef_minh_anh.jpg',
      );
      expect(
        ApiService.toPortableMediaPath(
          'https://live-2027.ngrok-free.dev/api/community/media/1705583b.png',
        ),
        '/api/community/media/1705583b.png',
      );
    });

    test('UserProfile, CommunityPost (including comments), StoryItem & SocialUserCard rebase stale URLs', () {
      const target = 'https://team-demo.ngrok-free.app';

      final profile = UserProfile.fromJson({
        'id': 'u-phuc',
        'fullName': 'Nguyễn Hoàng Phúc',
        'avatarUrl': 'http://localhost:8081/api/community/media/1705583b.png',
        'coverUrl': 'https://old.ngrok-free.app/api/community/media/c8af1886.jpg',
      }, baseUrl: target);
      expect(profile.avatarUrl, '$target/api/community/media/1705583b.png');
      expect(profile.coverUrl, '$target/api/community/media/c8af1886.jpg');

      final post = CommunityPost.fromJson({
        'id': 'p-1',
        'author': 'Nguyễn Hoàng Phúc',
        'authorAvatarUrl': 'http://localhost:8081/api/community/media/1705583b.png',
        'text': 'Trứng ốp la rim chua ngọt',
        'imageUrl': 'http://localhost:8081/api/community/media/4929b408.jpg',
        'imageUrls': ['http://localhost:8081/api/community/media/4929b408.jpg'],
        'commentsList': [
          {
            'id': 'c-1',
            'author': 'Nguyễn Hoàng Phúc',
            'authorAvatarUrl': 'http://localhost:8081/api/community/media/1705583b.png',
            'content': 'Ngon quá',
            'imageUrl': '/api/community/media/cmt.jpg',
            'imageUrls': ['/api/community/media/cmt.jpg'],
          },
        ],
      }, baseUrl: target);

      expect(post.authorAvatarUrl, '$target/api/community/media/1705583b.png');
      expect(post.imageUrl, '$target/api/community/media/4929b408.jpg');
      expect(post.commentsList.first.authorAvatarUrl, '$target/api/community/media/1705583b.png');
      expect(post.commentsList.first.imageUrl, '$target/api/community/media/cmt.jpg');

      final story = StoryItem.fromJson({
        'id': 's-1',
        'authorId': 'u-phuc',
        'authorName': 'Phúc',
        'authorAvatarUrl': '/api/community/media/1705583b.png',
        'imageUrl': 'http://127.0.0.1:8081/api/community/media/story.jpg',
      }, baseUrl: target);
      expect(story.authorAvatarUrl, '$target/api/community/media/1705583b.png');
      expect(story.imageUrl, '$target/api/community/media/story.jpg');

      final card = SocialUserCard.fromJson({
        'id': 'u-phuc',
        'fullName': 'Nguyễn Hoàng Phúc',
        'avatarUrl': 'http://localhost:8081/api/community/media/1705583b.png',
      }, baseUrl: target);
      expect(card.avatarUrl, '$target/api/community/media/1705583b.png');
    });

    test('ApiService, EngagementApi, KitchenApi & NutritionApi send ngrok-skip-browser-warning header', () async {
      final recorded = <(String path, Map<String, String> headers)>[];
      final mockHttp = MockClient((req) async {
        recorded.add((req.url.path, Map<String, String>.from(req.headers)));
        if (req.url.path == '/api/health') {
          return _jsonResp({'service': 'SmartCook API', 'status': 'UP'});
        }
        if (req.url.path == '/api/community/upload') {
          return _jsonResp({'urls': ['/api/community/media/uploaded.jpg']});
        }
        if (req.url.path == '/api/engagement/blocks') {
          return _jsonResp({'users': []});
        }
        if (req.url.path == '/api/kitchen/barcode/8934563138165') {
          return _jsonResp({'found': false});
        }
        if (req.url.path == '/api/nutrition/health-profile') {
          return _jsonResp({});
        }
        return _jsonResp({});
      });

      final api = ApiService(baseUrl: 'https://live-tunnel.ngrok-free.dev', client: mockHttp)
        ..accessToken = 'jwt-ngrok';

      final health = await api.checkHealth();
      expect(health.ok, isTrue);

      final uploaded = await api.uploadCommunityImages([
        XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'avatar.jpg'),
      ]);
      expect(uploaded, ['https://live-tunnel.ngrok-free.dev/api/community/media/uploaded.jpg']);

      await EngagementApi(api).listBlockedUsers();
      await KitchenApi(api).lookupBarcode('8934563138165');
      await KitchenApi(api).scanReceipt(
        XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'bill.jpg'),
      );
      await NutritionApi(api).getHealthOverview();

      expect(recorded.length, 6);
      for (final entry in recorded) {
        expect(
          entry.$2['ngrok-skip-browser-warning'],
          'true',
          reason: 'Missing ngrok-skip-browser-warning on ${entry.$1}',
        );
      }
    });

    test('AppState.updateMyProfile sends portable /api path & persists avatar across reload/host switch', () async {
      SharedPreferences.setMockInitialValues({});
      final sentProfiles = <Map<String, dynamic>>[];

      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/health') {
          return _jsonResp({'service': 'SmartCook API', 'status': 'UP'});
        }
        if (req.url.path == '/api/auth/login') {
          return _jsonResp({
            'accessToken': 'tok-phuc',
            'user': {
              'id': 'u-phuc',
              'fullName': 'Nguyễn Hoàng Phúc',
              'avatarUrl': 'http://localhost:8081/api/community/media/1705583b.png',
              'phoneVerified': true,
            },
          });
        }
        if (req.url.path == '/api/profile' && req.method == 'PUT') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          sentProfiles.add(body);
          return _jsonResp({
            'id': 'u-phuc',
            'fullName': 'Nguyễn Hoàng Phúc',
            'avatarUrl': body['avatarUrl'],
            'coverUrl': body['coverUrl'] ?? '/api/community/media/cover.jpg',
          });
        }
        if (req.url.path == '/api/profile' || req.url.path == '/api/users/me') {
          return _jsonResp({
            'id': 'u-phuc',
            'fullName': 'Nguyễn Hoàng Phúc',
            'avatarUrl': '/api/community/media/new-avatar.png',
            'coverUrl': '/api/community/media/cover.jpg',
          });
        }
        if (req.url.path == '/api/community/upload') {
          return _jsonResp({'urls': ['/api/community/media/new-avatar.png']});
        }
        if (req.url.path == '/api/fridge/items') {
          return _jsonResp({'items': [], 'autoRemovedExpiredNames': []});
        }
        return _jsonResp({});
      });

      final state = AppState(
        apiService: ApiService(baseUrl: 'https://tunnel-1.ngrok-free.dev', client: mockHttp),
      );
      addTearDown(state.dispose);
      expect(await state.login('phuc@smartcook.vn', 'MatKhau123'), isTrue);

      await state.updateMyProfile(
        avatarFile: XFile.fromData(Uint8List.fromList([7, 8, 9]), name: 'avatar.png'),
      );
      expect(sentProfiles.single['avatarUrl'], '/api/community/media/new-avatar.png');
      expect(
        state.myProfile?.avatarUrl,
        'https://tunnel-1.ngrok-free.dev/api/community/media/new-avatar.png',
      );

      // Khi đổi sang link ngrok mới, URL profile trong RAM được viết lại tức thì
      final switched = await state.configureServerUrl('https://tunnel-2.ngrok-free.dev');
      expect(switched.ok, isTrue);
      expect(
        state.myProfile?.avatarUrl,
        'https://tunnel-2.ngrok-free.dev/api/community/media/new-avatar.png',
      );
    });

    testWidgets('SmartCookFoodImage & SmartCookAvatar resolve /api & stale localhost paths with ngrok header',
        (tester) async {
      ApiService.activeBaseUrl = 'https://img-tunnel.ngrok-free.dev';

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SmartCookFoodImage(
                  imagePath: 'http://localhost:8081/api/community/media/1705583b.png',
                  title: 'Ảnh bìa',
                  width: 200,
                  height: 100,
                ),
                SmartCookAvatar(
                  name: 'Phúc',
                  imagePath: '/api/community/media/c8af1886.jpg',
                  size: 48,
                ),
              ],
            ),
          ),
        ),
      );

      final imgs = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(imgs.length, 2);

      NetworkImage unwrapNetwork(ImageProvider provider) =>
          provider is ResizeImage
              ? provider.imageProvider as NetworkImage
              : provider as NetworkImage;

      final firstNet = unwrapNetwork(imgs[0].image);
      expect(firstNet.url, 'https://img-tunnel.ngrok-free.dev/api/community/media/1705583b.png');
      expect(firstNet.headers?['ngrok-skip-browser-warning'], 'true');

      final secondNet = unwrapNetwork(imgs[1].image);
      expect(secondNet.url, 'https://img-tunnel.ngrok-free.dev/api/community/media/c8af1886.jpg');
      expect(secondNet.headers?['ngrok-skip-browser-warning'], 'true');
    });

    testWidgets('ServerConnectionSheet displays ngrok instructions and ngrok recent chip label',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'smartcook_recent_server_urls_v1': ['https://smartcook-class.ngrok-free.dev'],
      });
      final state = AppState(apiService: ApiService(baseUrl: 'https://smartcook-class.ngrok-free.dev'));
      await state.loadPreferences();
      addTearDown(state.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ServerConnectionSheet(state: state)),
        ),
      );
      await tester.pump();

      expect(find.text('Máy chủ SmartCook (ngrok / LAN)'), findsOneWidget);
      expect(find.text('ngrok • smartcook-class.ngrok-free.dev'), findsOneWidget);
    });
  });
}
