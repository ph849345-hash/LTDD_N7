import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class AiRecipeException implements Exception {
  AiRecipeException(this.errorCode, this.message, {this.retryable = true});

  final String errorCode;
  final String message;
  final bool retryable;

  @override
  String toString() => message;
}

/// API client: giao tiếp với Spring Boot Backend qua REST API.
class ApiService {
  ApiService({String? baseUrl, http.Client? client})
      : _baseUrl = normalizeServerUrl(
          baseUrl ?? const String.fromEnvironment('API_BASE_URL'),
        ),
        _client = client ?? http.Client() {
    activeBaseUrl = _baseUrl;
  }

  /// URL backend đang hoạt động gần nhất (dùng làm fallback cho các widget/model
  /// khi dữ liệu cũ được khôi phục từ bộ nhớ đệm hoặc chưa truyền explicit `baseUrl`).
  static String activeBaseUrl = normalizeServerUrl(
    const String.fromEnvironment('API_BASE_URL'),
  );

  String _baseUrl;
  final http.Client _client;
  String? accessToken;

  String get baseUrl => _baseUrl;

  void setBaseUrl(String? rawUrl) {
    _baseUrl = normalizeServerUrl(rawUrl ?? '');
    activeBaseUrl = _baseUrl;
  }

  /// Chuẩn hóa chuỗi người dùng nhập (ví dụ `https://xxxx.ngrok-free.app/`,
  /// `xxxx.ngrok-free.app`, `192.168.1.5:8081`, hoặc `127.0.0.1`) thành URL gốc hợp lệ
  /// không có dấu `/` cuối. Với domain ngrok, luôn dùng HTTPS và bỏ `:8081` nếu lỡ nhập.
  static String normalizeServerUrl(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    if (s.isEmpty) return '';
    final lower = s.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      final slashIdx = s.indexOf('/');
      final hostPart = slashIdx >= 0 ? s.substring(0, slashIdx) : s;
      final restPart = slashIdx >= 0 ? s.substring(slashIdx) : '';
      if (hostPart.toLowerCase().contains('ngrok')) {
        final cleanHost = hostPart.replaceFirst(RegExp(r':(80|443|8080|8081)$'), '');
        return 'https://$cleanHost$restPart';
      }
      final hasPort = hostPart.contains(':');
      s = hasPort ? 'http://$hostPart$restPart' : 'http://$hostPart:8081$restPart';
      return s;
    }
    final parsed = Uri.tryParse(s);
    if (parsed != null && parsed.host.toLowerCase().contains('ngrok')) {
      final pathPart = parsed.path == '/' ? '' : parsed.path;
      final cleanPort = (parsed.hasPort &&
              parsed.port != 80 &&
              parsed.port != 443 &&
              parsed.port != 8080 &&
              parsed.port != 8081)
          ? ':${parsed.port}'
          : '';
      return 'https://${parsed.host}$cleanPort$pathPart';
    }
    return s;
  }

  /// Dùng chung 1 persistent `http.Client` (keep-alive) và đóng khi `AppState.dispose()`.
  http.Client get client => _client;

  void close() {
    _client.close();
  }

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  static const List<String> _internalMediaPrefixes = [
    '/api/community/media/',
    '/api/recipes/images/',
    '/api/learning/images/',
    '/api/fridge/images/',
    '/api/ai/media/',
  ];

  static bool _isLocalOrTunnelHost(String host) {
    final h = host.toLowerCase();
    if (h.isEmpty) return false;
    if (h == 'localhost' ||
        h == '127.0.0.1' ||
        h == '10.0.2.2' ||
        h == '0.0.0.0' ||
        h.contains('ngrok')) {
      return true;
    }
    if (h.startsWith('10.') || h.startsWith('192.168.')) return true;
    if (h.startsWith('172.')) {
      final segs = h.split('.');
      if (segs.length >= 2) {
        final second = int.tryParse(segs[1]);
        return second != null && second >= 16 && second <= 31;
      }
    }
    return false;
  }

  /// Trích xuất đường dẫn nội bộ (`/api/...`) từ cả URL tương đối lẫn URL cũ dính host tạm
  /// (`http://localhost:8081/api/...`, `http://192.168.x.x:8081/api/...`, `https://old.ngrok-free.app/api/...`).
  /// Trả về `null` nếu đây là ảnh tài sản cục bộ (`assets/...`), ảnh ngoài internet, hoặc file thiết bị.
  static String? extractInternalMediaPath(String? raw) {
    final s = raw?.trim() ?? '';
    if (s.isEmpty) return null;
    final lower = s.toLowerCase();
    if (lower.startsWith('assets/') ||
        lower.startsWith('svg-') ||
        lower.startsWith('blob:') ||
        lower.startsWith('data:')) {
      return null;
    }
    if (s.startsWith('/api/')) return s;
    if (s.startsWith('api/')) return '/$s';
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      return null;
    }
    final uri = Uri.tryParse(s);
    if (uri == null || !uri.path.toLowerCase().startsWith('/api/')) {
      return null;
    }
    final lowerPath = uri.path.toLowerCase();
    final isKnownPrefix = _internalMediaPrefixes.any(lowerPath.startsWith);
    if (isKnownPrefix || _isLocalOrTunnelHost(uri.host)) {
      return uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
    }
    return null;
  }

  /// Chuyển đổi URL media về dạng di động `/api/...` trước khi gửi lưu lên SQL Server.
  static String toPortableMediaPath(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return '';
    return extractInternalMediaPath(clean) ?? clean;
  }

  /// Chuẩn hóa & nối đường dẫn ảnh/media nội bộ vào `baseUrl` đang hoạt động.
  /// Tự động viết lại host cũ (`localhost:8081`, `127.0.0.1`, URL `ngrok` cũ...) sang host hiện tại.
  static String? resolveServerMediaUrl(String? raw, {String? baseUrl}) {
    final s = raw?.trim() ?? '';
    if (s.isEmpty) return null;
    final internalPath = extractInternalMediaPath(s);
    if (internalPath != null) {
      final chosen = baseUrl != null ? normalizeServerUrl(baseUrl) : activeBaseUrl;
      if (chosen.isNotEmpty) {
        return '$chosen$internalPath';
      }
      return internalPath;
    }
    return s;
  }

  static Map<String, String>? mediaHeadersForUrl(String url) {
    if (url.toLowerCase().contains('ngrok')) {
      return const {'ngrok-skip-browser-warning': 'true'};
    }
    return null;
  }

  static void applyNgrokHeaderIfNeeded(Map<String, String> headers, String targetUrl) {
    if (targetUrl.toLowerCase().contains('ngrok')) {
      headers['ngrok-skip-browser-warning'] = 'true';
    }
  }

  void _prepareMultipartHeaders(http.MultipartRequest request) {
    if (accessToken != null && accessToken!.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }
    applyNgrokHeaderIfNeeded(request.headers, request.url.toString());
  }

  String? resolveMediaUrl(String? raw) =>
      resolveServerMediaUrl(raw, baseUrl: _baseUrl);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json; charset=utf-8',
        if (accessToken != null) 'Authorization': 'Bearer $accessToken',
        if (_baseUrl.toLowerCase().contains('ngrok'))
          'ngrok-skip-browser-warning': 'true',
      };

  /// Kiểm tra kết nối tới máy chủ SmartCook Backend qua `/api/health`.
  Future<({bool ok, String url, String message})> checkHealth([String? candidateUrl]) async {
    final target = candidateUrl != null ? normalizeServerUrl(candidateUrl) : _baseUrl;
    if (target.isEmpty) {
      return (
        ok: false,
        url: '',
        message: 'Chưa nhập URL ngrok hoặc IP máy chủ (VD: https://xxxx.ngrok-free.app).',
      );
    }
    try {
      final resp = await _client.get(
        Uri.parse('$target/api/health'),
        headers: {
          'Accept': 'application/json',
          if (target.toLowerCase().contains('ngrok'))
            'ngrok-skip-browser-warning': 'true',
        },
      ).timeout(const Duration(seconds: 8));

      if (resp.statusCode == 200) {
        final text = utf8.decode(resp.bodyBytes);
        if (text.contains('SmartCook') || text.contains('"UP"')) {
          return (
            ok: true,
            url: target,
            message: 'Kết nối thành công tới $target!',
          );
        }
      }
      return (
        ok: false,
        url: target,
        message: 'Máy chủ phản hồi mã HTTP ${resp.statusCode} (không phải SmartCook API).',
      );
    } catch (_) {
      return (
        ok: false,
        url: target,
        message:
            'Không kết nối được tới $target. Kiểm tra Backend cổng 8081 đang chạy và ngrok đang mở (start-smartcook.bat ngrok) hoặc cùng mạng Wi-Fi.',
      );
    }
  }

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

  Future<Map<String, dynamic>> requestForgotPasswordOtp(String identifier) async {
    return _postAuthJson(
      '/api/auth/forgot-password/request-otp',
      {'identifier': identifier.trim()},
      fallbackError: 'Không thể gửi mã OTP khôi phục mật khẩu.',
    );
  }

  Future<Map<String, dynamic>> resetPasswordWithOtp({
    required String identifier,
    required String otp,
    required String newPassword,
  }) async {
    return _postAuthJson(
      '/api/auth/forgot-password/reset',
      {
        'identifier': identifier.trim(),
        'otp': otp.trim(),
        'newPassword': newPassword,
      },
      fallbackError: 'Không thể đặt lại mật khẩu.',
    );
  }

  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    return _postAuthJson(
      '/api/auth/change-password',
      {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
      fallbackError: 'Không thể đổi mật khẩu.',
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
    final response = await _client.get(
      Uri.parse('$baseUrl/api/preferences/theme'),
      headers: _headers,
    ).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được tùy chọn giao diện.');
    }
    return body;
  }

  Future<Map<String, dynamic>> saveThemePreference(
    String seasonalTheme,
    String themeMode, {
    bool? liquidGlassEnabled,
  }) async {
    final payload = <String, dynamic>{
      'seasonalTheme': seasonalTheme,
      'themeMode': themeMode,
    };
    if (liquidGlassEnabled != null) {
      payload['liquidGlassEnabled'] = liquidGlassEnabled;
    }
    final response = await _client.put(
      Uri.parse('$baseUrl/api/preferences/theme'),
      headers: _headers,
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không lưu được tùy chọn giao diện.');
    }
    return body;
  }

  // Recipes
  Future<List<dynamic>> getRecipes({
    String? search,
    String? category,
    String? ingredient,
    String? difficulty,
    String? audience,
    String? diet,
    String? exclude,
    bool familyFit = false,
    bool favoritesOnly = false,
  }) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) query['search'] = search.trim();
    if (category != null && category.isNotEmpty && category != 'Tất cả') query['category'] = category;
    if (ingredient != null && ingredient.trim().isNotEmpty) query['ingredient'] = ingredient.trim();
    if (difficulty != null && difficulty.isNotEmpty && difficulty != 'Tất cả') query['difficulty'] = difficulty;
    if (audience != null && audience.trim().isNotEmpty && audience != 'Tất cả') query['audience'] = audience.trim();
    if (diet != null && diet.trim().isNotEmpty && diet != 'Tất cả') query['diet'] = diet.trim();
    if (exclude != null && exclude.trim().isNotEmpty) query['exclude'] = exclude.trim();
    if (familyFit) query['familyFit'] = 'true';
    if (favoritesOnly) query['favoritesOnly'] = 'true';

    final uri = Uri.parse('$baseUrl/api/recipes').replace(queryParameters: query.isEmpty ? null : query);
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được danh sách công thức.');
    return (body['recipes'] as List<dynamic>? ?? []);
  }

  // Personalization & Family Profiles
  Future<Map<String, dynamic>> getPersonalizationOverview() async {
    final response = await _client
        .get(Uri.parse('$baseUrl/api/personalization'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được hồ sơ cá nhân hóa.');
    }
    return body;
  }

  Future<Map<String, dynamic>> updateDietaryPreferences(Map<String, dynamic> payload) async {
    final response = await _client
        .put(
          Uri.parse('$baseUrl/api/personalization/preferences'),
          headers: _headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể lưu sở thích ăn uống.');
    }
    return body;
  }

  Future<Map<String, dynamic>> createFamilyMember(Map<String, dynamic> payload) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/personalization/members'),
          headers: _headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể thêm hồ sơ thành viên.');
    }
    return body;
  }

  Future<Map<String, dynamic>> updateFamilyMember(String id, Map<String, dynamic> payload) async {
    final response = await _client
        .patch(
          Uri.parse('$baseUrl/api/personalization/members/$id'),
          headers: _headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể cập nhật hồ sơ thành viên.');
    }
    return body;
  }

  Future<void> deleteFamilyMember(String id) async {
    final response = await _client
        .delete(Uri.parse('$baseUrl/api/personalization/members/$id'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode >= 400) {
      throw Exception(_decode(response)['message'] ?? 'Không thể xóa hồ sơ thành viên.');
    }
  }

  Future<Map<String, dynamic>> discoverRecipes({
    required String query,
    String? category,
    String? difficulty,
    String? ingredient,
  }) async {
    final qp = <String, String>{
      'query': query.trim(),
      if (category != null && category != 'Tất cả') 'category': category,
      if (difficulty != null && difficulty != 'Tất cả') 'difficulty': difficulty,
      if (ingredient != null && ingredient.trim().isNotEmpty) 'ingredient': ingredient.trim(),
    };
    final uri = Uri.parse('$baseUrl/api/recipes/discover').replace(queryParameters: qp);
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 12));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể tra cứu thư viện công thức.');
    }
    return body;
  }

  Future<Map<String, dynamic>> aiSearchRecipes({
    required String query,
    String? category,
    String? difficulty,
    String? ingredient,
    String? audience,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl/api/recipes/ai-search'),
            headers: _headers,
            body: jsonEncode({
              'query': query.trim(),
              if (category != null && category != 'Tất cả') 'category': category,
              if (difficulty != null && difficulty != 'Tất cả') 'difficulty': difficulty,
              if (ingredient != null && ingredient.trim().isNotEmpty) 'ingredient': ingredient.trim(),
              if (audience != null && audience.trim().isNotEmpty) 'audience': audience.trim(),
            }),
          )
          .timeout(const Duration(seconds: 32));
      if (response.statusCode >= 400) {
        final errBody = _decode(response);
        final code = (errBody['errorCode'] ?? _mapStatusCodeToErrorCode(response.statusCode)).toString();
        final msg = (errBody['message'] ?? 'AI chưa thể tạo công thức lúc này.').toString();
        throw AiRecipeException(
          code,
          msg,
          retryable: errBody['retryable'] != false,
        );
      }
      final rawText = utf8.decode(response.bodyBytes).trim();
      if (rawText.isEmpty) {
        throw AiRecipeException('INVALID_JSON', 'Máy chủ trả về phản hồi rỗng.');
      }
      final decoded = jsonDecode(rawText);
      if (decoded is! Map<String, dynamic>) {
        throw AiRecipeException('INVALID_JSON', 'Cấu trúc JSON công thức không hợp lệ.');
      }
      return decoded;
    } on AiRecipeException {
      rethrow;
    } on TimeoutException {
      throw AiRecipeException(
        'TIMEOUT',
        'Yêu cầu AI bị hết thời gian chờ (Timeout). Vui lòng thử lại.',
      );
    } on FormatException {
      throw AiRecipeException(
        'INVALID_JSON',
        'Dữ liệu phản hồi từ AI bị lỗi định dạng JSON.',
      );
    } catch (e) {
      throw AiRecipeException(
        'NETWORK_ERROR',
        'Lỗi kết nối mạng tới máy chủ SmartCook: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  static String _mapStatusCodeToErrorCode(int status) {
    return switch (status) {
      401 || 403 => 'API_KEY_INVALID',
      422 => 'VALIDATION_FAILED',
      429 => 'QUOTA_EXCEEDED',
      504 => 'TIMEOUT',
      503 => 'API_KEY_MISSING',
      _ => 'MODEL_UNAVAILABLE',
    };
  }

  Future<Map<String, dynamic>> adjustAiDraft({
    required Map<String, dynamic> draft,
    required String instruction,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/recipes/ai-adjust'),
          headers: _headers,
          body: jsonEncode({'draft': draft, 'instruction': instruction.trim()}),
        )
        .timeout(const Duration(seconds: 28));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw AiRecipeException(
        (body['errorCode'] ?? 'ADJUST_FAILED').toString(),
        (body['message'] ?? 'Không thể điều chỉnh bản nháp lúc này.').toString(),
      );
    }
    return body;
  }

  Future<Map<String, dynamic>> saveAiDraftToPersonalLibrary({
    required Map<String, dynamic> draftPayload,
    String? collectionId,
  }) async {
    final payload = Map<String, dynamic>.from(draftPayload);
    if (collectionId != null && collectionId.isNotEmpty) {
      payload['collectionId'] = collectionId;
    }
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/recipes/ai-save'),
          headers: _headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể lưu bản nháp vào kho cá nhân.');
    }
    return body;
  }

  Future<Map<String, dynamic>> reportInaccurateRecipe({
    String? recipeId,
    required String dishName,
    required String reason,
    String details = '',
    String recipeSource = 'AI_GENERATED',
    Map<String, dynamic>? snapshot,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/recipes/report'),
          headers: _headers,
          body: jsonEncode({
            if (recipeId != null && recipeId.isNotEmpty) 'recipeId': recipeId,
            'dishName': dishName.trim(),
            'reason': reason.trim(),
            'details': details.trim(),
            'recipeSource': recipeSource,
            if (snapshot != null) 'snapshot': snapshot,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể gửi báo cáo công thức.');
    }
    return body;
  }

  Future<bool> toggleFavoriteRecipe(String id) async {
    final response = await _client.post(Uri.parse('$baseUrl/api/recipes/$id/favorite'), headers: _headers).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể lưu món.');
    return body['saved'] == true;
  }

  Future<Map<String, dynamic>> getRecipeReviews(String recipeId) async {
    final response = await _client
        .get(Uri.parse('$baseUrl/api/recipes/$recipeId/reviews'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được đánh giá món ăn.');
    }
    return body;
  }

  Future<Map<String, dynamic>> submitRecipeReview(
    String recipeId, {
    required int rating,
    required String comment,
    bool cookedTested = false,
    int? accuracyRating,
    String? feasibilityNote,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/recipes/$recipeId/reviews'),
          headers: _headers,
          body: jsonEncode({
            'rating': rating,
            'comment': comment,
            'cookedTested': cookedTested,
            if (accuracyRating != null) 'accuracyRating': accuracyRating,
            if (feasibilityNote != null && feasibilityNote.isNotEmpty)
              'feasibilityNote': feasibilityNote,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể gửi đánh giá món ăn.');
    }
    return body;
  }

  Future<Map<String, dynamic>> deleteRecipeReview(String recipeId, String reviewId) async {
    final response = await _client
        .delete(Uri.parse('$baseUrl/api/recipes/$recipeId/reviews/$reviewId'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể xóa đánh giá.');
    }
    return body;
  }

  Future<List<dynamic>> getRecipeCollections() async {
    final response = await _client
        .get(Uri.parse('$baseUrl/api/recipes/collections'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được bộ sưu tập cá nhân.');
    }
    return (body['collections'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> createRecipeCollection({
    required String name,
    String? description,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/recipes/collections'),
          headers: _headers,
          body: jsonEncode({
            'name': name,
            if (description != null) 'description': description,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể tạo bộ sưu tập.');
    }
    return (body['collection'] as Map<String, dynamic>? ?? body);
  }

  Future<void> deleteRecipeCollection(String collectionId) async {
    final response = await _client
        .delete(Uri.parse('$baseUrl/api/recipes/collections/$collectionId'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode >= 400) {
      throw Exception(_decode(response)['message'] ?? 'Không thể xóa bộ sưu tập.');
    }
  }

  Future<Map<String, dynamic>> toggleRecipeInCollection(String collectionId, String recipeId) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/recipes/collections/$collectionId/recipes/$recipeId'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể cập nhật bộ sưu tập.');
    }
    return body;
  }

  Future<List<dynamic>> getUserRecipes(String userId, {String privacy = 'all'}) async {
    final uri = Uri.parse('$baseUrl/api/recipes/user/$userId').replace(
      queryParameters: {'privacy': privacy},
    );
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được công thức đã đăng.');
    }
    return (body['recipes'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> createRecipe(Map<String, dynamic> payload) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/recipes'),
          headers: _headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 20));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể đăng công thức.');
    }
    return (body['recipe'] as Map<String, dynamic>? ?? body);
  }

  Future<void> deleteRecipe(String id) async {
    final response = await _client
        .delete(Uri.parse('$baseUrl/api/recipes/$id'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode >= 400) {
      throw Exception(_decode(response)['message'] ?? 'Không thể xóa công thức.');
    }
  }

  // Quản lý & xác minh ảnh công thức thông minh
  Future<Map<String, dynamic>> getRecipeImages(String recipeId) async {
    final response = await _client
        .get(Uri.parse('$baseUrl/api/recipes/$recipeId/images'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được thông tin ảnh công thức.');
    }
    return body;
  }

  Future<Map<String, dynamic>> uploadAuthorRecipeImage(String recipeId, XFile file) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/recipes/$recipeId/images/upload'),
    );
    _prepareMultipartHeaders(request);
    final bytes = await file.readAsBytes();
    final filename = _resolveUploadFilename(file, defaultExt: 'jpg');
    request.files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    final streamed = await request.send().timeout(const Duration(seconds: 45));
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể tải ảnh công thức lên.');
    }
    return body;
  }

  Future<Map<String, dynamic>> curateRecipeImage(
    String recipeId, {
    bool forceRefresh = false,
    bool allowAi = true,
  }) async {
    final uri = Uri.parse('$baseUrl/api/recipes/$recipeId/images/curate').replace(
      queryParameters: {
        'forceRefresh': '$forceRefresh',
        'allowAi': '$allowAi',
      },
    );
    final response = await _client.post(uri, headers: _headers).timeout(const Duration(seconds: 45));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Chưa thể tìm & xác minh ảnh lúc này.');
    }
    return body;
  }

  Future<Map<String, dynamic>> selectPrimaryRecipeImage(String recipeId, String imageId) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/recipes/$recipeId/images/$imageId/primary'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể đặt ảnh đại diện.');
    }
    return body;
  }

  Future<void> deleteRecipeImage(String recipeId, String imageId) async {
    final response = await _client
        .delete(
          Uri.parse('$baseUrl/api/recipes/$recipeId/images/$imageId'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode >= 400) {
      throw Exception(_decode(response)['message'] ?? 'Không thể xóa ảnh công thức.');
    }
  }

  Future<Map<String, dynamic>> getImageAuditReport() async {
    final response = await _client
        .get(Uri.parse('$baseUrl/api/recipes/images/audit-report'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không lấy được báo cáo ảnh.');
    }
    return body;
  }

  // Fridge
  Future<Map<String, dynamic>> getFridgeItemsResponse() async {
    final response = await _client.get(Uri.parse('$baseUrl/api/fridge/items'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được tủ lạnh.');
    return body;
  }

  Future<List<dynamic>> getFridgeItems() async {
    final body = await getFridgeItemsResponse();
    return (body['items'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> addFridgeItem(Map<String, dynamic> item) async {
    final response = await _client.post(Uri.parse('$baseUrl/api/fridge/items'), headers: _headers, body: jsonEncode(item)).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể lưu nguyên liệu.');
    return (body['item'] as Map<String, dynamic>? ?? body);
  }

  Future<Map<String, dynamic>> updateFridgeItem(String id, Map<String, dynamic> item) async {
    final response = await _client.patch(Uri.parse('$baseUrl/api/fridge/items/$id'), headers: _headers, body: jsonEncode(item)).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể cập nhật nguyên liệu.');
    return (body['item'] as Map<String, dynamic>? ?? body);
  }

  Future<void> deleteFridgeItem(String id) async {
    final response = await _client.delete(Uri.parse('$baseUrl/api/fridge/items/$id'), headers: _headers).timeout(const Duration(seconds: 15));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể xóa nguyên liệu.');
  }

  Future<Map<String, dynamic>> getFridgeAlerts() async {
    final response = await _client.get(Uri.parse('$baseUrl/api/fridge/items/alerts'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được cảnh báo hạn sử dụng.');
    return body;
  }

  Future<Map<String, dynamic>> consumeFridgeIngredients({
    String? recipeId,
    int? servings,
    List<Map<String, dynamic>>? ingredients,
  }) async {
    final payload = <String, dynamic>{
      if (recipeId != null && recipeId.isNotEmpty) 'recipeId': recipeId,
      if (servings != null && servings > 0) 'servings': servings,
      if (ingredients != null && ingredients.isNotEmpty) 'ingredients': ingredients,
    };
    final response = await _client.post(
      Uri.parse('$baseUrl/api/fridge/items/consume'),
      headers: _headers,
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể trừ nguyên liệu sau khi nấu.');
    return body;
  }

  Future<Map<String, dynamic>> getFridgeRecipeSuggestions({
    bool prioritizeExpiring = true,
    bool includeLeftoverAi = false,
  }) async {
    final uri = Uri.parse('$baseUrl/api/fridge/items/suggestions').replace(
      queryParameters: {
        'prioritizeExpiring': '$prioritizeExpiring',
        'includeLeftoverAi': '$includeLeftoverAi',
      },
    );
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 25));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được gợi ý món ăn.');
    return body;
  }

  Future<Map<String, dynamic>> generateLeftoverDishIdeas() async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/fridge/items/leftover-ideas'),
      headers: _headers,
    ).timeout(const Duration(seconds: 35));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể tạo gợi ý món tận dụng đồ dư.');
    return body;
  }

  // Shopping
  Future<List<dynamic>> getShoppingItems() async {
    final response = await _client.get(Uri.parse('$baseUrl/api/shopping/items'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được danh sách đi chợ.');
    return (body['items'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> addShoppingItem(
    String name,
    double amount,
    String unit,
    int price, {
    String? sourceNote,
  }) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/shopping/items'),
      headers: _headers,
      body: jsonEncode({
        'name': name,
        'amount': amount,
        'unit': unit,
        'price': price,
        if (sourceNote != null && sourceNote.trim().isNotEmpty) 'sourceNote': sourceNote.trim(),
      }),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể thêm món hàng.');
    return (body['item'] as Map<String, dynamic>? ?? body);
  }

  Future<void> toggleShoppingItem(String id) async {
    final response = await _client.patch(Uri.parse('$baseUrl/api/shopping/items/$id/toggle'), headers: _headers).timeout(const Duration(seconds: 10));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể cập nhật.');
  }

  Future<Map<String, dynamic>> updateShoppingItemPrice(String id, int? actualPrice) async {
    final response = await _client
        .patch(
          Uri.parse('$baseUrl/api/shopping/items/$id/price'),
          headers: _headers,
          body: jsonEncode({'actualPrice': actualPrice}),
        )
        .timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể cập nhật giá thực tế.');
    }
    return (body['item'] as Map<String, dynamic>? ?? body);
  }

  Future<Map<String, dynamic>> updateShoppingItem(
    String id, {
    String? name,
    double? amount,
    String? unit,
    int? price,
    int? actualPrice,
  }) async {
    final response = await _client
        .patch(
          Uri.parse('$baseUrl/api/shopping/items/$id'),
          headers: _headers,
          body: jsonEncode({
            if (name != null) 'name': name,
            if (amount != null) 'amount': amount,
            if (unit != null) 'unit': unit,
            if (price != null) 'price': price,
            if (actualPrice != null) 'actualPrice': actualPrice,
          }),
        )
        .timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể cập nhật món đi chợ.');
    }
    return (body['item'] as Map<String, dynamic>? ?? body);
  }

  Future<void> deleteShoppingItem(String id) async {
    final response = await _client.delete(Uri.parse('$baseUrl/api/shopping/items/$id'), headers: _headers).timeout(const Duration(seconds: 10));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể xóa.');
  }

  Future<void> clearShoppingItems({bool boughtOnly = false}) async {
    final uri = Uri.parse('$baseUrl/api/shopping/items').replace(
      queryParameters: {'boughtOnly': '$boughtOnly'},
    );
    final response = await _client.delete(uri, headers: _headers).timeout(const Duration(seconds: 12));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể dọn danh sách đi chợ.');
  }

  Future<int> addBoughtToFridge() async {
    final response = await _client.post(Uri.parse('$baseUrl/api/shopping/add-to-fridge'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể chuyển vào tủ lạnh.');
    return (body['addedCount'] as num?)?.toInt() ?? 0;
  }

  Future<Map<String, dynamic>> syncSmartShopping(
    List<Map<String, dynamic>> items, {
    String sourceType = 'meal_plan',
    bool replaceSameSource = true,
    bool deductFridge = true,
  }) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/shopping/sync-smart'),
      headers: _headers,
      body: jsonEncode({
        'items': items,
        'sourceType': sourceType,
        'replaceSameSource': replaceSameSource,
        'deductFridge': deductFridge,
      }),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không đồng bộ được danh sách đi chợ.');
    return body;
  }

  // Community (hỗ trợ cursor pagination, phân trang ổn định & quyền riêng tư)
  Future<Map<String, dynamic>> getCommunityPostsPage({
    int page = 0,
    int size = 10,
    String? beforeCursor,
    String? afterCursor,
    String postType = 'all',
    String sort = 'latest',
    String query = '',
    bool followingOnly = false,
  }) async {
    final params = <String, String>{
      'page': '$page',
      'size': '$size',
      if (beforeCursor != null && beforeCursor.isNotEmpty) 'beforeCursor': beforeCursor,
      if (afterCursor != null && afterCursor.isNotEmpty) 'afterCursor': afterCursor,
      if (postType != 'all') 'postType': postType,
      if (sort != 'latest') 'sort': sort,
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (followingOnly) 'followingOnly': 'true',
    };
    final uri = Uri.parse('$baseUrl/api/community/posts').replace(
      queryParameters: params,
    );
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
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
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được bài viết.');
    return body;
  }

  /// Tải lên danh sách ảnh gốc nguyên bản (không nén, không resize) bằng Multipart/Form-Data.
  Future<List<String>> uploadCommunityImages(List<XFile> files) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/community/upload'));
    _prepareMultipartHeaders(request);
    for (final file in files) {
      final bytes = await file.readAsBytes();
      final filename = _resolveUploadFilename(file, defaultExt: 'jpg');
      request.files.add(http.MultipartFile.fromBytes('files', bytes, filename: filename));
    }
    final streamed = await _client.send(request).timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể tải ảnh lên máy chủ.');
    }
    final rawUrls = body['urls'] as List<dynamic>? ?? [];
    return rawUrls
        .map((e) => e?.toString() ?? '')
        .where((e) => e.isNotEmpty)
        .map((u) => resolveMediaUrl(u) ?? u)
        .toList();
  }

  Future<Map<String, dynamic>> createCommunityPost(
    String text, {
    String? dishName,
    List<String>? imageUrls,
    String? privacy,
  }) async {
    final response = await _client.post(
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
    final response = await _client.patch(
      Uri.parse('$baseUrl/api/community/posts/$id'),
      headers: _headers,
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể cập nhật bài viết.');
    return (body['post'] as Map<String, dynamic>? ?? body);
  }

  Future<void> deleteCommunityPost(String id) async {
    final response = await _client.delete(
      Uri.parse('$baseUrl/api/community/posts/$id'),
      headers: _headers,
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể xóa bài viết.');
  }

  Future<Map<String, dynamic>> reactToCommunityPost(
    String id, {
    String? reaction,
    bool setOnly = false,
  }) async {
    final payload = <String, dynamic>{
      if (reaction != null) 'reaction': reaction,
      if (setOnly) 'setOnly': true,
    };
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/community/posts/$id/like'),
          headers: _headers,
          body: payload.isNotEmpty ? jsonEncode(payload) : null,
        )
        .timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể thả cảm xúc.');
    return body;
  }

  Future<Map<String, dynamic>> likeCommunityPostResult(String id) =>
      reactToCommunityPost(id);

  Future<int> likeCommunityPost(String id) async {
    final body = await likeCommunityPostResult(id);
    return (body['likes'] as num?)?.toInt() ?? 0;
  }

  Future<List<dynamic>> getBookmarkedPosts() async {
    final response = await _client
        .get(Uri.parse('$baseUrl/api/community/bookmarks'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được bài viết đã lưu.');
    }
    return (body['posts'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> toggleBookmarkCommunityPost(String id) async {
    final response = await _client
        .post(Uri.parse('$baseUrl/api/community/posts/$id/bookmark'), headers: _headers)
        .timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không thể cập nhật trạng thái lưu bài viết.');
    }
    return body;
  }

  Future<List<dynamic>> getPostComments(String id) async {
    final response = await _client.get(Uri.parse('$baseUrl/api/community/posts/$id/comments'), headers: _headers).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được bình luận.');
    return (body['comments'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> addPostComment(
    String id,
    String content, {
    String? parentId,
    List<String> imageUrls = const [],
  }) async {
    final cleanedImages = imageUrls
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final payload = <String, dynamic>{
      'content': content,
      if (parentId != null && parentId.isNotEmpty) 'parentId': parentId,
      if (cleanedImages.isNotEmpty) 'imageUrls': cleanedImages,
      if (cleanedImages.isNotEmpty) 'imageUrl': cleanedImages.first,
    };
    final response = await _client.post(
      Uri.parse('$baseUrl/api/community/posts/$id/comments'),
      headers: _headers,
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không gửi được bình luận.');
    return (body['comment'] as Map<String, dynamic>? ?? body);
  }

  // Profile & Social
  Future<Map<String, dynamic>> getMyProfile() async {
    final response = await _client.get(Uri.parse('$baseUrl/api/profile'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được hồ sơ cá nhân.');
    return (body['profile'] as Map<String, dynamic>? ?? body);
  }

  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> payload) async {
    final response = await _client.put(
      Uri.parse('$baseUrl/api/profile'),
      headers: _headers,
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể lưu hồ sơ.');
    return (body['profile'] as Map<String, dynamic>? ?? body);
  }

  Future<Map<String, dynamic>> renameDisplayName(String fullName) async {
    final response = await _client.post(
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
    final response = await _client.get(Uri.parse('$baseUrl/api/users/$userId'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tìm thấy hồ sơ người dùng.');
    return (body['profile'] as Map<String, dynamic>? ?? body);
  }

  Future<List<dynamic>> getNewestUsers({int limit = 20, String role = 'all'}) async {
    final qp = {'limit': '$limit', if (role != 'all' && role.isNotEmpty) 'role': role};
    final uri = Uri.parse('$baseUrl/api/users/new').replace(queryParameters: qp);
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được danh sách người dùng mới.');
    return (body['users'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> getSuggestedUsers({int limit = 20, String role = 'all'}) async {
    final qp = {'limit': '$limit', if (role != 'all' && role.isNotEmpty) 'role': role};
    final uri = Uri.parse('$baseUrl/api/users/suggestions').replace(queryParameters: qp);
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được gợi ý kết nối.');
    return (body['users'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> searchUsers(String q, {int limit = 25, String role = 'all'}) async {
    final qp = {'q': q, 'limit': '$limit', if (role != 'all' && role.isNotEmpty) 'role': role};
    final uri = Uri.parse('$baseUrl/api/users/search').replace(queryParameters: qp);
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Lỗi tìm kiếm người dùng.');
    return (body['users'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> followUser(String userId) async {
    final response = await _client.post(Uri.parse('$baseUrl/api/users/$userId/follow'), headers: _headers).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể theo dõi.');
    return body;
  }

  Future<Map<String, dynamic>> unfollowUser(String userId) async {
    final response = await _client.delete(Uri.parse('$baseUrl/api/users/$userId/follow'), headers: _headers).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể bỏ theo dõi.');
    return body;
  }

  Future<List<dynamic>> getFollowers(String userId) async {
    final response = await _client.get(Uri.parse('$baseUrl/api/users/$userId/followers'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được danh sách người theo dõi.');
    return (body['users'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> getFollowing(String userId) async {
    final response = await _client.get(Uri.parse('$baseUrl/api/users/$userId/following'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được danh sách đang theo dõi.');
    return (body['users'] as List<dynamic>? ?? []);
  }

  // Stories (Tin 24 giờ)
  Future<List<dynamic>> getStories() async {
    final response = await _client.get(Uri.parse('$baseUrl/api/stories'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được Tin.');
    return (body['stories'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> getUserStories(String userId) async {
    final response = await _client.get(Uri.parse('$baseUrl/api/stories/user/$userId'), headers: _headers).timeout(const Duration(seconds: 15));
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
    final response = await _client.post(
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
      await _client.post(Uri.parse('$baseUrl/api/stories/$storyId/view'), headers: _headers).timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  Future<void> deleteStory(String storyId) async {
    final response = await _client.delete(Uri.parse('$baseUrl/api/stories/$storyId'), headers: _headers).timeout(const Duration(seconds: 10));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không thể xóa Tin.');
  }

  // Notifications
  Future<List<dynamic>> getNotifications() async {
    final response = await _client.get(Uri.parse('$baseUrl/api/notifications'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được thông báo.');
    return (body['notifications'] as List<dynamic>? ?? []);
  }

  Future<void> markNotificationRead(String id) async {
    await _client.patch(Uri.parse('$baseUrl/api/notifications/$id/read'), headers: _headers).timeout(const Duration(seconds: 8));
  }

  Future<void> createNotificationReminder({
    required String title,
    required String content,
    String type = 'meal_plan',
  }) async {
    if (!isConfigured) return;
    try {
      await _client
          .post(
            Uri.parse('$baseUrl/api/notifications/reminders'),
            headers: _headers,
            body: jsonEncode({
              'title': title,
              'content': content,
              'type': type,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  // AI
  Future<Map<String, dynamic>> recognizeIngredients(
    XFile image, {
    bool stagePreview = false,
    bool persistToChat = false,
    String? sessionId,
    String? userMessage,
  }) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/ai/ingredients/recognize'));
    _prepareMultipartHeaders(request);
    if (stagePreview) request.fields['stagePreview'] = 'true';
    if (persistToChat) request.fields['persistToChat'] = 'true';
    if (sessionId != null && sessionId.isNotEmpty) request.fields['sessionId'] = sessionId;
    if (userMessage != null && userMessage.isNotEmpty) request.fields['userMessage'] = userMessage;
    final bytes = await image.readAsBytes();
    final filename = _resolveUploadFilename(image, defaultExt: 'jpg');
    request.files.add(http.MultipartFile.fromBytes('image', bytes, filename: filename));
    final streamed = await _client.send(request).timeout(const Duration(seconds: 90));
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Dịch vụ nhận diện AI chưa sẵn sàng.');
    return body;
  }

  Future<Map<String, dynamic>> uploadAiChatImage(XFile image) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/ai/chat/upload'));
    _prepareMultipartHeaders(request);
    final bytes = await image.readAsBytes();
    final filename = _resolveUploadFilename(image, defaultExt: 'jpg');
    request.files.add(http.MultipartFile.fromBytes('image', bytes, filename: filename));
    final streamed = await request.send().timeout(const Duration(seconds: 30));
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response);
    if (response.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải lên được hình ảnh.');
    }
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

  Future<Map<String, dynamic>> chatWithAi(
    String message, {
    Map<String, dynamic>? context,
    List<Map<String, String>>? history,
    String? sessionId,
    List<String>? imageUrls,
    String? mode,
  }) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/ai/chat'),
      headers: _headers,
      body: jsonEncode({
        'message': message,
        if (context != null) 'context': context,
        if (history != null && history.isNotEmpty) 'history': history,
        if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
        if (imageUrls != null && imageUrls.isNotEmpty) 'imageUrls': imageUrls,
        if (mode != null && mode.isNotEmpty) 'mode': mode,
      }),
    ).timeout(const Duration(seconds: 30));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Trợ lý AI đang bận.');
    return body;
  }

  Future<Map<String, dynamic>> recognizeMealNutrition(
    XFile image, {
    String? mealType,
    String? sessionId,
    String? userMessage,
  }) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/ai/meals/recognize'));
    _prepareMultipartHeaders(request);
    if (mealType != null && mealType.isNotEmpty) request.fields['mealType'] = mealType;
    if (sessionId != null && sessionId.isNotEmpty) request.fields['sessionId'] = sessionId;
    if (userMessage != null && userMessage.isNotEmpty) request.fields['userMessage'] = userMessage;
    final bytes = await image.readAsBytes();
    final filename = _resolveUploadFilename(image, defaultExt: 'jpg');
    request.files.add(http.MultipartFile.fromBytes('image', bytes, filename: filename));
    final streamed = await _client.send(request).timeout(const Duration(seconds: 90));
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không phân tích được ảnh bữa ăn.');
    return body;
  }

  Future<Map<String, dynamic>> draftCommunityPostAi({
    String? description,
    String? dishName,
    String? imageUrl,
    String privacy = 'public',
  }) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/ai/community/draft'),
      headers: _headers,
      body: jsonEncode({
        if (description != null) 'description': description,
        if (dishName != null) 'dishName': dishName,
        if (imageUrl != null) 'imageUrl': imageUrl,
        'privacy': privacy,
      }),
    ).timeout(const Duration(seconds: 25));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể soạn bài cộng đồng AI.');
    return body;
  }

  Future<List<dynamic>> getAiConversations() async {
    final response = await _client.get(Uri.parse('$baseUrl/api/ai/conversations'), headers: _headers).timeout(const Duration(seconds: 12));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được lịch sử trò chuyện AI.');
    return (body['conversations'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> getAiConversationMessages(String sessionId) async {
    final response = await _client.get(Uri.parse('$baseUrl/api/ai/conversations/$sessionId/messages'), headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được tin nhắn hội thoại.');
    return (body['messages'] as List<dynamic>? ?? []);
  }

  Future<void> deleteAiConversation(String sessionId) async {
    final response = await _client.delete(Uri.parse('$baseUrl/api/ai/conversations/$sessionId'), headers: _headers).timeout(const Duration(seconds: 10));
    if (response.statusCode >= 400) throw Exception(_decode(response)['message'] ?? 'Không xóa được hội thoại.');
  }

  Future<Map<String, dynamic>> confirmAiAction(
    String actionId, {
    Map<String, dynamic>? overrides,
  }) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/ai/actions/$actionId/confirm'),
      headers: _headers,
      body: overrides != null ? jsonEncode(overrides) : '{}',
    ).timeout(const Duration(seconds: 20));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể xác nhận hành động AI.');
    return body;
  }

  Future<Map<String, dynamic>> cancelAiAction(String actionId) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/ai/actions/$actionId/cancel'),
      headers: _headers,
      body: '{}',
    ).timeout(const Duration(seconds: 12));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể hủy hành động AI.');
    return body;
  }

  // Meal Plans (Lưu bền vững SQL Server)
  Future<Map<String, dynamic>> getActiveMealPlan({String? weekStart}) async {
    final uri = Uri.parse('$baseUrl/api/meal-plans/active').replace(
      queryParameters: {
        if (weekStart != null && weekStart.isNotEmpty) 'weekStart': weekStart,
      },
    );
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 12));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được thực đơn đã lưu.');
    return body;
  }

  Future<Map<String, dynamic>> generateMealPlanDraft(Map<String, dynamic> params) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/meal-plans/generate'),
      headers: _headers,
      body: jsonEncode(params),
    ).timeout(const Duration(seconds: 20));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể tạo thực đơn cá nhân.');
    return body;
  }

  Future<Map<String, dynamic>> generateMealPlanSlot(Map<String, dynamic> params) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/meal-plans/generate-slot'),
      headers: _headers,
      body: jsonEncode(params),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể gợi ý món thay thế.');
    return body;
  }

  Future<Map<String, dynamic>> saveMealPlanRemote(Map<String, dynamic> planPayload) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/meal-plans'),
      headers: _headers,
      body: jsonEncode(planPayload),
    ).timeout(const Duration(seconds: 20));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể lưu thực đơn.');
    return body;
  }

  Future<Map<String, dynamic>> addMealPlanSlotRemote(String planId, Map<String, dynamic> slotPayload) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/meal-plans/$planId/slots'),
      headers: _headers,
      body: jsonEncode(slotPayload),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể thêm món vào kế hoạch.');
    return body;
  }

  Future<Map<String, dynamic>> updateMealPlanSlotRemote(
    String planId,
    String slotId,
    Map<String, dynamic> bodyPayload,
  ) async {
    final response = await _client.patch(
      Uri.parse('$baseUrl/api/meal-plans/$planId/slots/$slotId'),
      headers: _headers,
      body: jsonEncode(bodyPayload),
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể cập nhật bữa ăn.');
    return body;
  }

  Future<Map<String, dynamic>> deleteMealPlanSlotRemote(String planId, String slotId) async {
    final response = await _client.delete(
      Uri.parse('$baseUrl/api/meal-plans/$planId/slots/$slotId'),
      headers: _headers,
    ).timeout(const Duration(seconds: 15));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể xóa món khỏi kế hoạch.');
    return body;
  }

  // Learning, Progression & Theme Unlock Verification
  Future<Map<String, dynamic>> getLearningOverview() async {
    final response = await _client.get(Uri.parse('$baseUrl/api/learning/overview'), headers: _headers).timeout(const Duration(seconds: 12));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được lộ trình học nấu ăn.');
    return body;
  }

  Future<Map<String, dynamic>> checkInDailyRemote() async {
    final response = await _client.post(Uri.parse('$baseUrl/api/learning/check-in'), headers: _headers, body: '{}').timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể điểm danh hôm nay.');
    return body;
  }

  Future<Map<String, dynamic>> completeLessonRemote(String lessonId) async {
    final response = await _client.post(Uri.parse('$baseUrl/api/learning/lessons/$lessonId/complete'), headers: _headers, body: '{}').timeout(const Duration(seconds: 12));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể hoàn thành bài học.');
    return body;
  }

  Future<List<dynamic>> getLearningQuiz({String? topicCode}) async {
    final uri = Uri.parse('$baseUrl/api/learning/quiz').replace(
      queryParameters: {if (topicCode != null && topicCode.isNotEmpty) 'topicCode': topicCode},
    );
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được câu hỏi kiểm tra.');
    return (body['questions'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> submitLearningQuiz(Map<String, int> answers) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/learning/quiz/submit'),
      headers: _headers,
      body: jsonEncode({'answers': answers}),
    ).timeout(const Duration(seconds: 12));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Không chấm được bài kiểm tra.');
    return body;
  }

  Future<Map<String, dynamic>> unlockThemeRemote(String seasonKey) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/api/themes/unlock/$seasonKey'),
      headers: _headers,
      body: '{}',
    ).timeout(const Duration(seconds: 12));
    final body = _decode(response);
    if (response.statusCode >= 400) throw Exception(body['message'] ?? 'Chưa đủ điều kiện mở khóa chủ đề.');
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
