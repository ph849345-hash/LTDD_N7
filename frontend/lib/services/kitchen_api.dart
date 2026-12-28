import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'api_service.dart';

/// Client API cho các tính năng bếp nâng cao:
/// - Quét hóa đơn siêu thị (Receipt OCR)
/// - Thống kê Chống lãng phí thực phẩm (Zero-Waste)
/// - Timeline Nấu cả mâm cơm
/// - Nhóm gia đình dùng chung Tủ lạnh & Đi chợ
/// - Báo cáo tổng hợp tháng (Sức khỏe + Macro + Chi tiêu)
/// - Đồng bộ thông báo nhắc nhở thông minh
class KitchenApi {
  KitchenApi(this.api);
  final ApiService api;

  http.Client get _client => api.client;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json; charset=utf-8',
        if (api.accessToken != null && api.accessToken!.isNotEmpty)
          'Authorization': 'Bearer ${api.accessToken}',
      };

  Map<String, dynamic> _decode(http.Response res) {
    final text = utf8.decode(res.bodyBytes);
    if (text.trim().isEmpty) return {};
    try {
      final parsed = jsonDecode(text);
      return parsed is Map<String, dynamic> ? parsed : {};
    } catch (_) {
      return {'message': text};
    }
  }

  Future<Map<String, dynamic>> scanReceipt(XFile image) async {
    final req = http.MultipartRequest(
      'POST',
      Uri.parse('${api.baseUrl}/api/kitchen/receipts/scan'),
    );
    if (api.accessToken != null && api.accessToken!.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer ${api.accessToken}';
    }
    final bytes = await image.readAsBytes();
    final filename = image.name.isNotEmpty ? image.name : 'receipt.jpg';
    req.files.add(http.MultipartFile.fromBytes('image', bytes, filename: filename));
    final streamed = await _client.send(req).timeout(const Duration(seconds: 45));
    final res = await http.Response.fromStream(streamed);
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không đọc được hóa đơn.');
    }
    return body;
  }

  Future<Map<String, dynamic>> confirmReceipt({
    required String storeName,
    required String purchaseDate,
    required int totalAmountVnd,
    required List<Map<String, dynamic>> items,
    bool importToFridge = true,
    bool syncToShoppingExpense = true,
  }) async {
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/kitchen/receipts/confirm'),
          headers: _headers,
          body: jsonEncode({
            'storeName': storeName,
            'purchaseDate': purchaseDate,
            'totalAmountVnd': totalAmountVnd,
            'items': items,
            'importToFridge': importToFridge,
            'syncToShoppingExpense': syncToShoppingExpense,
          }),
        )
        .timeout(const Duration(seconds: 20));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không lưu được hóa đơn.');
    }
    return body;
  }

  Future<List<Map<String, dynamic>>> getReceipts() async {
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/kitchen/receipts'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được lịch sử hóa đơn.');
    return (body['receipts'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Map<String, dynamic>> getZeroWasteSummary({int days = 30}) async {
    final res = await _client
        .get(
          Uri.parse('${api.baseUrl}/api/kitchen/zero-waste/summary?days=$days'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được thống kê chống lãng phí.');
    }
    return body;
  }

  Future<Map<String, dynamic>> buildMealPrepTimeline({
    required List<String> recipeIds,
    int servings = 2,
  }) async {
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/kitchen/meal-prep-timeline'),
          headers: _headers,
          body: jsonEncode({
            'recipeIds': recipeIds,
            'servings': servings,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tạo được lịch trình nấu cả mâm.');
    }
    return body;
  }

  Future<Map<String, dynamic>> getMonthlyReport({int days = 30}) async {
    final res = await _client
        .get(
          Uri.parse('${api.baseUrl}/api/kitchen/monthly-report?days=$days'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được báo cáo tháng.');
    }
    return body;
  }

  Future<Map<String, dynamic>> getFamilyGroup() async {
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/family-group'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tải được thông tin nhóm gia đình.');
    }
    return body;
  }

  Future<Map<String, dynamic>> createFamilyGroup({
    required String name,
    String? nickname,
  }) async {
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/family-group'),
          headers: _headers,
          body: jsonEncode({
            'name': name,
            if (nickname != null && nickname.trim().isNotEmpty) 'nickname': nickname.trim(),
          }),
        )
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tạo được nhóm gia đình.');
    }
    return body;
  }

  Future<Map<String, dynamic>> joinFamilyGroup({
    required String inviteCode,
    String? nickname,
  }) async {
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/family-group/join'),
          headers: _headers,
          body: jsonEncode({
            'inviteCode': inviteCode.trim().toUpperCase(),
            if (nickname != null && nickname.trim().isNotEmpty) 'nickname': nickname.trim(),
          }),
        )
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tham gia được nhóm gia đình.');
    }
    return body;
  }

  Future<Map<String, dynamic>> regenerateFamilyInviteCode() async {
    final res = await _client
        .post(Uri.parse('${api.baseUrl}/api/family-group/regenerate-code'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không đổi được mã mời.');
    }
    return body;
  }

  Future<Map<String, dynamic>> leaveFamilyGroup() async {
    final res = await _client
        .delete(Uri.parse('${api.baseUrl}/api/family-group/leave'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không rời được nhóm gia đình.');
    }
    return body;
  }

  Future<Map<String, dynamic>> syncNotificationReminders() async {
    final res = await _client
        .post(Uri.parse('${api.baseUrl}/api/notifications/sync-reminders'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không đồng bộ được nhắc nhở.');
    }
    return body;
  }

  Future<Map<String, dynamic>> lookupBarcode(String code) async {
    final clean = code.replaceAll(RegExp(r'[^0-9]'), '');
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/kitchen/barcode/$clean'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không tra cứu được mã vạch.');
    }
    return body;
  }

  Future<Map<String, dynamic>> scanBarcodeImage(XFile image) async {
    final req = http.MultipartRequest(
      'POST',
      Uri.parse('${api.baseUrl}/api/kitchen/barcode/scan-image'),
    );
    if (api.accessToken != null && api.accessToken!.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer ${api.accessToken}';
    }
    final bytes = await image.readAsBytes();
    final filename = image.name.isNotEmpty ? image.name : 'barcode.jpg';
    req.files.add(http.MultipartFile.fromBytes('image', bytes, filename: filename));
    final streamed = await _client.send(req).timeout(const Duration(seconds: 30));
    final res = await http.Response.fromStream(streamed);
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không đọc được ảnh mã vạch.');
    }
    return body;
  }

  Future<Map<String, dynamic>> saveCustomBarcode(Map<String, dynamic> payload) async {
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/kitchen/barcode/custom'),
          headers: _headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) {
      throw Exception(body['message'] ?? 'Không lưu được sản phẩm mã vạch.');
    }
    return body;
  }
}
