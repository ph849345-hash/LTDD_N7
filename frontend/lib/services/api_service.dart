import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

/// API client: giao tiếp với Spring Boot Backend qua REST API.
class ApiService {
  ApiService({String? baseUrl, http.Client? client})
      : baseUrl = baseUrl ?? const String.fromEnvironment('API_BASE_URL'),
        _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  String? accessToken;

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json; charset=utf-8',
        if (accessToken != null) 'Authorization': 'Bearer $accessToken',
      };

  // Auth
  Future<Map<String, dynamic>> login(String identifier, String password) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: _headers,
      body: jsonEncode({
        'identifier': identifier,
        'email': identifier,
        'password': password,
      }),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể đăng nhập.');
    }
    accessToken = body['accessToken'] as String?;
    return body;
  }

  Future<Map<String, dynamic>> register(String name, String email, String password) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/auth/register'),
      headers: _headers,
      body: jsonEncode({'fullName': name, 'email': email, 'password': password}),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể tạo tài khoản.');
    accessToken = body['accessToken'] as String?;
    return body;
  }

  Future<Map<String, dynamic>> requestRegistrationOtp({
    required String fullName,
    required String phone,
    required String password,
    String? email,
  }) async {
    return _postAuthJson(
      '/api/auth/register/request-otp',
      {
        'fullName': fullName,
        'phone': phone,
        'password': password,
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      },
      fallbackError: 'Không thể gửi mã xác thực OTP.',
    );
  }

  Future<Map<String, dynamic>> verifyRegistrationOtp({
    required String fullName,
    required String phone,
    required String password,
    required String otp,
    String? email,
  }) async {
    return _postAuthJson(
      '/api/auth/register/verify-otp',
      {
        'fullName': fullName,
        'phone': phone,
        'password': password,
        'otp': otp,
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      },
      fallbackError: 'Xác thực OTP thất bại.',
    );
  }

  Future<Map<String, dynamic>> _postAuthJson(
    String path,
    Map<String, dynamic> payload, {
    required String fallbackError,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: _headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));
      final body = _decode(response);
      if (response.statusCode >= 400) {
        throw Exception(body['message'] ?? fallbackError);
      }
      return body;
    } on TimeoutException {
      throw Exception('Kết nối tới máy chủ bị quá thời gian. Vui lòng kiểm tra Backend và Android SMS Gateway.');
    } on http.ClientException {
      throw Exception('Không thể kết nối tới máy chủ API. Kiểm tra Backend đang chạy và địa chỉ API_BASE_URL.');
    }
  }

  Future<void> logout() async {
    if (!isConfigured || accessToken == null) return;
    try {
      await _client.post(Uri.parse('$baseUrl/api/auth/logout'), headers: _headers).timeout(const Duration(seconds: 8));
    } catch (_) {}
    accessToken = null;
  }

  // Preferences
  Future<Map<String, dynamic>> getThemePreference() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/preferences/theme'),
      headers: _headers,
    ).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được tùy chọn giao diện.');
    }
    return body;
  }

  Future<Map<String, dynamic>> saveThemePreference(String seasonalTheme, String themeMode) async {
    final response = await http.put(
      Uri.parse('$baseUrl/api/preferences/theme'),
      headers: _headers,
      body: jsonEncode({
        'seasonalTheme': seasonalTheme,
        'themeMode': themeMode,
      }),
    ).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không lưu được tùy chọn giao diện.');
    }
    return body;
  }

  // Recipes
  Future<List<dynamic>> getRecipes({String? search, String? category}) async {
    final query = <String, String>{};
    if (search != null && search.isNotEmpty) query['search'] = search;
    if (category != null && category.isNotEmpty && category != 'Tất cả') query['category'] = category;

    final uri = Uri.parse('$baseUrl/api/recipes').replace(queryParameters: query.isEmpty ? null : query);
    final response = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được danh sách công thức.');
    return (body['recipes'] as List<dynamic>? ?? []);
  }

  Future<bool> toggleFavoriteRecipe(String id) async {
    final response = await http.post(Uri.parse('$baseUrl/api/recipes/$id/favorite'), headers: _headers).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể lưu món.');
    return body['saved'] == true;
  }

  // Fridge
  Future<List<dynamic>> getFridgeItems() async {
    final response = await http.get(Uri.parse('$baseUrl/api/fridge/items'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được tủ lạnh.');
    return (body['items'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> addFridgeItem(Map<String, dynamic> item) async {
    final response = await http.post(Uri.parse('$baseUrl/api/fridge/items'), headers: _headers, body: jsonEncode(item)).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể lưu nguyên liệu.');
    return (body['item'] as Map<String, dynamic>? ?? body);
  }

  Future<Map<String, dynamic>> updateFridgeItem(String id, Map<String, dynamic> item) async {
    final response = await http.patch(Uri.parse('$baseUrl/api/fridge/items/$id'), headers: _headers, body: jsonEncode(item)).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể cập nhật nguyên liệu.');
    return (body['item'] as Map<String, dynamic>? ?? body);
  }

  Future<void> deleteFridgeItem(String id) async {
    final response = await http.delete(Uri.parse('$baseUrl/api/fridge/items/$id'), headers: _headers).timeout(const Duration(seconds: 15));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể xóa nguyên liệu.');
  }

  // Shopping
  Future<List<dynamic>> getShoppingItems() async {
    final response = await http.get(Uri.parse('$baseUrl/api/shopping/items'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được danh sách đi chợ.');
    return (body['items'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> addShoppingItem(String name, double amount, String unit, int price) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/shopping/items'),
      headers: _headers,
      body: jsonEncode({'name': name, 'amount': amount, 'unit': unit, 'price': price}),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể thêm món hàng.');
    return (body['item'] as Map<String, dynamic>? ?? body);
  }

  Future<void> toggleShoppingItem(String id) async {
    final response = await http.patch(Uri.parse('$baseUrl/api/shopping/items/$id/toggle'), headers: _headers).timeout(const Duration(seconds: 10));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể cập nhật.');
  }

  Future<void> deleteShoppingItem(String id) async {
    final response = await http.delete(Uri.parse('$baseUrl/api/shopping/items/$id'), headers: _headers).timeout(const Duration(seconds: 10));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể xóa.');
  }

  Future<int> addBoughtToFridge() async {
    final response = await http.post(Uri.parse('$baseUrl/api/shopping/add-to-fridge'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể chuyển vào tủ lạnh.');
    return (body['addedCount'] as num?)?.toInt() ?? 0;
  }

  // Community (có phân trang & quyền riêng tư)
  Future<Map<String, dynamic>> getCommunityPostsPage({int page = 0, int size = 10}) async {
    final uri = Uri.parse('$baseUrl/api/community/posts').replace(
      queryParameters: {'page': '$page', 'size': '$size'},
    );
    final response = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được bảng tin cộng đồng.');
    return body;
  }

  Future<List<dynamic>> getCommunityPosts() async {
    final body = await getCommunityPostsPage(page: 0, size: 15);
    return (body['posts'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> getUserPostsPage(
    String userId, {
    int page = 0,
    int size = 10,
    String privacy = 'all',
  }) async {
    final uri = Uri.parse('$baseUrl/api/community/users/$userId/posts').replace(
      queryParameters: {'page': '$page', 'size': '$size', 'privacy': privacy},
    );
    final response = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được bài viết.');
    return body;
  }

  /// Tải lên danh sách ảnh gốc nguyên bản (không nén, không resize) bằng Multipart/Form-Data.
  Future<List<String>> uploadCommunityImages(List<XFile> files) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/community/upload'));
    if (accessToken != null) request.headers['Authorization'] = 'Bearer $accessToken';
    for (final file in files) {
      final bytes = await file.readAsBytes();
      final filename = _resolveUploadFilename(file, defaultExt: 'jpg');
      request.files.add(http.MultipartFile.fromBytes('files', bytes, filename: filename));
    }
    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể tải ảnh lên máy chủ.');
    }
    final rawUrls = body['urls'] as List<dynamic>? ?? [];
    return rawUrls
        .map((e) => e?.toString() ?? '')
        .where((e) => e.isNotEmpty)
        .map((u) => u.startsWith('/api/') ? '$baseUrl$u' : u)
        .toList();
  }

  Future<Map<String, dynamic>> createCommunityPost(
    String text, {
    String? dishName,
    List<String>? imageUrls,
    String? privacy,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/community/posts'),
      headers: _headers,
      body: jsonEncode({
        'text': text,
        'dishName': dishName,
        if (imageUrls != null && imageUrls.isNotEmpty) 'imageUrls': imageUrls,
        if (imageUrls != null && imageUrls.isNotEmpty) 'imageUrl': imageUrls.first,
        if (privacy != null) 'privacy': privacy,
      }),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể đăng bài.');
    return (body['post'] as Map<String, dynamic>? ?? body);
  }

  Future<Map<String, dynamic>> updateCommunityPost(String id, Map<String, dynamic> payload) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/api/community/posts/$id'),
      headers: _headers,
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể cập nhật bài viết.');
    return (body['post'] as Map<String, dynamic>? ?? body);
  }

  Future<void> deleteCommunityPost(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/api/community/posts/$id'),
      headers: _headers,
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể xóa bài viết.');
  }

  Future<Map<String, dynamic>> likeCommunityPostResult(String id) async {
    final response = await http.post(Uri.parse('$baseUrl/api/community/posts/$id/like'), headers: _headers).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể thả tim.');
    return body;
  }

  Future<int> likeCommunityPost(String id) async {
    final body = await likeCommunityPostResult(id);
    return (body['likes'] as num?)?.toInt() ?? 0;
  }

  Future<List<dynamic>> getPostComments(String id) async {
    final response = await http.get(Uri.parse('$baseUrl/api/community/posts/$id/comments'), headers: _headers).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được bình luận.');
    return (body['comments'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> addPostComment(String id, String content) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/community/posts/$id/comments'),
      headers: _headers,
      body: jsonEncode({'content': content}),
    ).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không gửi được bình luận.');
    return (body['comment'] as Map<String, dynamic>? ?? body);
  }

  // Profile & Social
  Future<Map<String, dynamic>> getMyProfile() async {
    final response = await http.get(Uri.parse('$baseUrl/api/profile'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được hồ sơ cá nhân.');
    return (body['profile'] as Map<String, dynamic>? ?? body);
  }

  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> payload) async {
    final response = await http.put(
      Uri.parse('$baseUrl/api/profile'),
      headers: _headers,
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể lưu hồ sơ.');
    return (body['profile'] as Map<String, dynamic>? ?? body);
  }

  Future<Map<String, dynamic>> renameDisplayName(String fullName) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/profile/rename'),
      headers: _headers,
      body: jsonEncode({'fullName': fullName}),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể đổi tên hiển thị.');
    }
    return body;
  }

  Future<Map<String, dynamic>> getUserProfile(String userId) async {
    final response = await http.get(Uri.parse('$baseUrl/api/users/$userId'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tìm thấy hồ sơ người dùng.');
    return (body['profile'] as Map<String, dynamic>? ?? body);
  }

  Future<List<dynamic>> getNewestUsers({int limit = 20}) async {
    final uri = Uri.parse('$baseUrl/api/users/new').replace(queryParameters: {'limit': '$limit'});
    final response = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được danh sách người dùng mới.');
    return (body['users'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> getSuggestedUsers({int limit = 20}) async {
    final uri = Uri.parse('$baseUrl/api/users/suggestions').replace(queryParameters: {'limit': '$limit'});
    final response = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được gợi ý kết nối.');
    return (body['users'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> searchUsers(String q, {int limit = 25}) async {
    final uri = Uri.parse('$baseUrl/api/users/search').replace(queryParameters: {'q': q, 'limit': '$limit'});
    final response = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Lỗi tìm kiếm người dùng.');
    return (body['users'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> followUser(String userId) async {
    final response = await http.post(Uri.parse('$baseUrl/api/users/$userId/follow'), headers: _headers).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể theo dõi.');
    return body;
  }

  Future<Map<String, dynamic>> unfollowUser(String userId) async {
    final response = await http.delete(Uri.parse('$baseUrl/api/users/$userId/follow'), headers: _headers).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể bỏ theo dõi.');
    return body;
  }

  Future<List<dynamic>> getFollowers(String userId) async {
    final response = await http.get(Uri.parse('$baseUrl/api/users/$userId/followers'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được danh sách người theo dõi.');
    return (body['users'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> getFollowing(String userId) async {
    final response = await http.get(Uri.parse('$baseUrl/api/users/$userId/following'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được danh sách đang theo dõi.');
    return (body['users'] as List<dynamic>? ?? []);
  }

  // Stories (Tin 24 giờ)
  Future<List<dynamic>> getStories() async {
    final response = await http.get(Uri.parse('$baseUrl/api/stories'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được Tin.');
    return (body['stories'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> getUserStories(String userId) async {
    final response = await http.get(Uri.parse('$baseUrl/api/stories/user/$userId'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được Tin của người dùng.');
    return (body['stories'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> createStory({
    String? content,
    String? imageUrl,
    String? thumbnailUrl,
    String? backgroundColor,
    String privacy = 'public',
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/stories'),
      headers: _headers,
      body: jsonEncode({
        if (content != null && content.isNotEmpty) 'content': content,
        if (imageUrl != null && imageUrl.isNotEmpty) 'imageUrl': imageUrl,
        if (thumbnailUrl != null && thumbnailUrl.isNotEmpty) 'thumbnailUrl': thumbnailUrl,
        if (backgroundColor != null && backgroundColor.isNotEmpty) 'backgroundColor': backgroundColor,
        'privacy': privacy,
      }),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể đăng Tin.');
    return (body['story'] as Map<String, dynamic>? ?? body);
  }

  Future<void> markStoryViewed(String storyId) async {
    if (!isConfigured || accessToken == null) return;
    try {
      await http.post(Uri.parse('$baseUrl/api/stories/$storyId/view'), headers: _headers).timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  Future<void> deleteStory(String storyId) async {
    final response = await http.delete(Uri.parse('$baseUrl/api/stories/$storyId'), headers: _headers).timeout(const Duration(seconds: 10));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể xóa Tin.');
  }

  // Notifications
  Future<List<dynamic>> getNotifications() async {
    final response = await http.get(Uri.parse('$baseUrl/api/notifications'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được thông báo.');
    return (body['notifications'] as List<dynamic>? ?? []);
  }

  Future<void> markNotificationRead(String id) async {
    await http.patch(Uri.parse('$baseUrl/api/notifications/$id/read'), headers: _headers).timeout(const Duration(seconds: 8));
  }

  // AI
  Future<Map<String, dynamic>> recognizeIngredients(XFile image) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/ai/ingredients/recognize'));
    if (accessToken != null) request.headers['Authorization'] = 'Bearer $accessToken';
    final bytes = await image.readAsBytes();
    final filename = _resolveUploadFilename(image, defaultExt: 'jpg');
    request.files.add(http.MultipartFile.fromBytes('image', bytes, filename: filename));
    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Dịch vụ nhận diện AI chưa sẵn sàng.');
    return body;
  }

  String _resolveUploadFilename(XFile file, {String defaultExt = 'jpg'}) {
    String name = file.name.trim();
    if (name.isEmpty && !file.path.startsWith('blob:') && !file.path.startsWith('data:')) {
      final segments = file.path.split(RegExp(r'[/\\]'));
      if (segments.isNotEmpty) {
        name = segments.last.trim();
      }
    }
    if (name.isEmpty) name = 'image';
    if (name.contains('.') && !name.endsWith('.')) {
      return name;
    }
    final ext = _extensionFromMime(file.mimeType) ?? defaultExt;
    return '$name.$ext';
  }

  String? _extensionFromMime(String? mime) {
    switch (mime?.toLowerCase().trim()) {
      case 'image/png':
        return 'png';
      case 'image/webp':
        return 'webp';
      case 'image/gif':
        return 'gif';
      case 'image/heic':
        return 'heic';
      case 'image/heif':
        return 'heif';
      case 'image/jpeg':
      case 'image/jpg':
        return 'jpg';
      default:
        return null;
    }
  }

  Future<Map<String, dynamic>> chatWithAi(String message) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/chat'),
      headers: _headers,
      body: jsonEncode({'message': message}),
    ).timeout(const Duration(seconds: 30));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Trợ lý AI đang bận.');
    return body;
  }

  Map<String, dynamic> _decode(http.Response response) {
    if (response.body.isEmpty) return <String, dynamic>{};
    try {
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      return {'message': 'Phản hồi từ máy chủ không đúng định dạng.'};
    }
  }
}
