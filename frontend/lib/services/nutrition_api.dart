import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/dietary_matcher.dart';
import '../models/app_models.dart';
import '../models/nutrition_models.dart';
import 'api_service.dart';
import 'offline_sync_service.dart';

/// Client REST API cho phân hệ Dinh dưỡng & Hồ sơ sức khỏe (`/api/nutrition/**`).
/// Hỗ trợ lưu tạm trên SharedPreferences khi ứng dụng chạy Demo Mode offline (không cấu hình API_BASE_URL).
class NutritionApi {
  NutritionApi(this.api, {http.Client? client}) : _client = client ?? api.client;

  final ApiService api;
  final http.Client _client;
  final OfflineSyncService _offlineSync = OfflineSyncService();

  static const Duration _timeout = Duration(seconds: 12);
  static const String _demoPrefsKey = 'smartcook_demo_health_v2';

  // Dữ liệu tạm chỉ dùng trong Demo Mode offline khi chưa kết nối Backend
  static HealthProfileData? _demoProfile;
  static double? _demoStartWeightKg;
  static final List<WeightHistoryEntry> _demoHistory = [];
  static final List<ActivityLogEntry> _demoActivities = [];
  static final List<FoodDiaryEntry> _demoDiary = [];
  static final Set<String> _demoDeductedSessions = {};
  static bool _demoLoaded = false;

  static void resetDemoCache() {
    _demoProfile = null;
    _demoStartWeightKg = null;
    _demoHistory.clear();
    _demoActivities.clear();
    _demoDiary.clear();
    _demoDeductedSessions.clear();
    _demoLoaded = false;
  }

  Future<void> _ensureDemoLoaded() async {
    if (api.isConfigured || _demoLoaded) return;
    _demoLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_demoPrefsKey);
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['profile'] is Map<String, dynamic>) {
        _demoProfile = HealthProfileData.fromJson(map['profile'] as Map<String, dynamic>);
      }
      _demoStartWeightKg = (map['startWeightKg'] as num?)?.toDouble();
      if (map['history'] is List) {
        _demoHistory
          ..clear()
          ..addAll((map['history'] as List)
              .whereType<Map<String, dynamic>>()
              .map(WeightHistoryEntry.fromJson));
      }
      if (map['activities'] is List) {
        _demoActivities
          ..clear()
          ..addAll((map['activities'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ActivityLogEntry.fromJson));
      }
    } catch (_) {}
  }

  Future<void> _saveDemoPrefs() async {
    if (api.isConfigured) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _demoPrefsKey,
        jsonEncode({
          if (_demoProfile != null) 'profile': _demoProfile!.toJson(),
          if (_demoStartWeightKg != null) 'startWeightKg': _demoStartWeightKg,
          'history': _demoHistory.map((e) => e.toJson()).toList(),
          'activities': _demoActivities.map((e) => e.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  Map<String, String> _headers() => {
        'Content-Type': 'application/json; charset=UTF-8',
        if (api.accessToken != null && api.accessToken!.isNotEmpty)
          'Authorization': 'Bearer ${api.accessToken}',
        if (api.baseUrl.toLowerCase().contains('ngrok'))
          'ngrok-skip-browser-warning': 'true',
      };

  Map<String, dynamic> _decode(http.Response resp) {
    final text = utf8.decode(resp.bodyBytes);
    if (text.trim().isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(text);
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{'data': decoded};
  }

  Never _throwHttpError(http.Response resp, String fallback) {
    final body = _decode(resp);
    final msg = body['message']?.toString().trim();
    throw Exception((msg != null && msg.isNotEmpty) ? msg : fallback);
  }

  Future<HealthOverviewData> getHealthOverview() async {
    if (!api.isConfigured) {
      await _ensureDemoLoaded();
      return _buildDemoOverview(null);
    }
    final resp = await _client
        .get(Uri.parse('${api.baseUrl}/api/nutrition/health-profile'), headers: _headers())
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể tải hồ sơ sức khỏe.');
    }
    return HealthOverviewData.fromJson(_decode(resp));
  }

  Future<HealthOverviewData> saveHealthProfile({
    required int age,
    required String gender,
    required double heightCm,
    required double weightKg,
    required String activityLevel,
    required String weightGoal,
    double? targetWeightKg,
    required List<String> dietModes,
    required List<String> allergies,
    required List<String> dislikes,
    bool pregnantOrMedicalCondition = false,
    String? healthNote,
  }) async {
    if (!api.isConfigured) {
      await _ensureDemoLoaded();
      if ((age < 18 || pregnantOrMedicalCondition) && weightGoal == 'giam_can') {
        throw Exception(
          'Không tự động áp dụng mục tiêu giảm cân cho trẻ dưới 18 tuổi, phụ nữ mang thai hoặc người có bệnh lý đặc biệt.',
        );
      }
      final bmi = BmiEvaluation.compute(
        weightKg: weightKg,
        heightCm: heightCm,
        age: age,
        pregnantOrMedicalCondition: pregnantOrMedicalCondition,
      );
      final goalChanged = _demoProfile == null ||
          _demoProfile!.weightGoal != weightGoal ||
          _demoProfile!.targetWeightKg != targetWeightKg;
      if (_demoStartWeightKg == null || goalChanged) {
        _demoStartWeightKg = weightKg;
      }
      _demoProfile = HealthProfileData(
        accountId: 'demo-user',
        age: age,
        gender: gender,
        genderLabel: _labelOf(kHealthGenders, gender, 'Khác'),
        heightCm: heightCm,
        weightKg: weightKg,
        activityLevel: activityLevel,
        activityLevelLabel: _labelOf(kActivityLevels, activityLevel, 'Ít vận động'),
        weightGoal: weightGoal,
        weightGoalLabel: _labelOf(kWeightGoals, weightGoal, 'Duy trì cân nặng'),
        targetWeightKg: targetWeightKg,
        dietModes: dietModes.isEmpty ? const ['can_bang'] : List<String>.from(dietModes),
        allergies: List<String>.from(allergies),
        dislikes: List<String>.from(dislikes),
        pregnantOrMedicalCondition: pregnantOrMedicalCondition,
        healthNote: healthNote,
        updatedAt: DateTime.now(),
      );
      final today = DateTime.now();
      final todayKey = _formatDate(today);
      final idx = _demoHistory.lastIndexWhere((e) => _formatDate(e.recordedDate) == todayKey);
      final entry = WeightHistoryEntry(
        id: idx >= 0 ? _demoHistory[idx].id : 'demo-w-${DateTime.now().millisecondsSinceEpoch}',
        recordedDate: DateTime(today.year, today.month, today.day),
        weightKg: weightKg,
        heightCm: heightCm,
        bmi: bmi.bmi,
        note: idx >= 0 ? 'Cập nhật từ hồ sơ sức khỏe' : 'Khởi tạo hồ sơ sức khỏe',
        createdAt: DateTime.now(),
      );
      if (idx >= 0) {
        _demoHistory[idx] = entry;
      } else {
        _demoHistory.add(entry);
      }
      await _saveDemoPrefs();
      return _buildDemoOverview('Đã lưu hồ sơ sức khỏe (Chế độ Demo).');
    }

    final payload = <String, dynamic>{
      'age': age,
      'gender': gender,
      'heightCm': heightCm,
      'weightKg': weightKg,
      'activityLevel': activityLevel,
      'weightGoal': weightGoal,
      'targetWeightKg': targetWeightKg,
      'dietModes': dietModes,
      'allergies': allergies,
      'dislikes': dislikes,
      'pregnantOrMedicalCondition': pregnantOrMedicalCondition,
      'healthNote': healthNote,
    };
    final resp = await _client
        .put(
          Uri.parse('${api.baseUrl}/api/nutrition/health-profile'),
          headers: _headers(),
          body: jsonEncode(payload),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể lưu hồ sơ sức khỏe.');
    }
    return HealthOverviewData.fromJson(_decode(resp));
  }

  Future<BmiEvaluation> calculateBmi({
    required int age,
    required double heightCm,
    required double weightKg,
  }) async {
    if (!api.isConfigured) {
      return BmiEvaluation.compute(weightKg: weightKg, heightCm: heightCm, age: age);
    }
    final resp = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/nutrition/bmi/calculate'),
          headers: _headers(),
          body: jsonEncode({
            'age': age,
            'heightCm': heightCm,
            'weightKg': weightKg,
          }),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể tính chỉ số BMI.');
    }
    return BmiEvaluation.fromJson(_decode(resp));
  }

  Future<HealthOverviewData> addWeightEntry({
    required double weightKg,
    double? heightCm,
    DateTime? recordedDate,
    String? note,
  }) async {
    if (!api.isConfigured) {
      await _ensureDemoLoaded();
      if (weightKg <= 0 || weightKg > 400) {
        throw Exception('Cân nặng phải lớn hơn 0 kg.');
      }
      final date = recordedDate ?? DateTime.now();
      final effectiveH = heightCm ?? _demoProfile?.heightCm;
      final bmiVal = effectiveH != null
          ? ((weightKg / ((effectiveH / 100) * (effectiveH / 100))) * 10).round() / 10.0
          : null;
      _demoHistory.add(
        WeightHistoryEntry(
          id: 'demo-w-${DateTime.now().microsecondsSinceEpoch}',
          recordedDate: DateTime(date.year, date.month, date.day),
          weightKg: weightKg,
          heightCm: effectiveH,
          bmi: bmiVal,
          note: (note == null || note.trim().isEmpty) ? null : note.trim(),
          createdAt: DateTime.now(),
        ),
      );
      _demoHistory.sort((a, b) => a.recordedDate.compareTo(b.recordedDate));
      if (_demoProfile != null && _demoHistory.isNotEmpty) {
        final latest = _demoHistory.last;
        _demoProfile = HealthProfileData(
          accountId: _demoProfile!.accountId,
          age: _demoProfile!.age,
          gender: _demoProfile!.gender,
          genderLabel: _demoProfile!.genderLabel,
          heightCm: latest.heightCm ?? _demoProfile!.heightCm,
          weightKg: latest.weightKg,
          activityLevel: _demoProfile!.activityLevel,
          activityLevelLabel: _demoProfile!.activityLevelLabel,
          weightGoal: _demoProfile!.weightGoal,
          weightGoalLabel: _demoProfile!.weightGoalLabel,
          targetWeightKg: _demoProfile!.targetWeightKg,
          dietModes: _demoProfile!.dietModes,
          allergies: _demoProfile!.allergies,
          dislikes: _demoProfile!.dislikes,
          pregnantOrMedicalCondition: _demoProfile!.pregnantOrMedicalCondition,
          healthNote: _demoProfile!.healthNote,
          updatedAt: DateTime.now(),
        );
      }
      await _saveDemoPrefs();
      return _buildDemoOverview('Đã ghi nhận mốc cân nặng mới (Chế độ Demo).');
    }

    final payload = <String, dynamic>{
      'weightKg': weightKg,
      if (heightCm != null) 'heightCm': heightCm,
      if (recordedDate != null) 'recordedDate': _formatDate(recordedDate),
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    };
    final resp = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/nutrition/weight-history'),
          headers: _headers(),
          body: jsonEncode(payload),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể ghi nhận cân nặng.');
    }
    return HealthOverviewData.fromJson(_decode(resp));
  }

  Future<HealthOverviewData> deleteWeightEntry(String entryId) async {
    if (!api.isConfigured) {
      await _ensureDemoLoaded();
      _demoHistory.removeWhere((e) => e.id == entryId);
      await _saveDemoPrefs();
      return _buildDemoOverview('Đã xóa mốc cân nặng.');
    }
    final resp = await _client
        .delete(
          Uri.parse('${api.baseUrl}/api/nutrition/weight-history/$entryId'),
          headers: _headers(),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể xóa mốc cân nặng.');
    }
    return HealthOverviewData.fromJson(_decode(resp));
  }

  Future<List<WeightHistoryEntry>> getWeightHistory({String period = 'all'}) async {
    if (!api.isConfigured) {
      await _ensureDemoLoaded();
      return _filterWeights(_buildDemoOverview(null).weightHistory, period);
    }
    final uri = Uri.parse('${api.baseUrl}/api/nutrition/weight-history')
        .replace(queryParameters: {'period': period});
    final resp = await _client.get(uri, headers: _headers()).timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể tải lịch sử cân nặng.');
    }
    final body = _decode(resp);
    return ((body['entries'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(WeightHistoryEntry.fromJson)
        .toList();
  }

  Future<(List<ActivityLogEntry>, ActivityLogSummary)> listActivities({
    String period = '30d',
  }) async {
    if (!api.isConfigured) {
      await _ensureDemoLoaded();
      final cutoff = _periodCutoff(period);
      final list = _demoActivities
          .where((a) => cutoff == null || !a.activityDate.isBefore(cutoff))
          .toList()
        ..sort((a, b) => b.activityDate.compareTo(a.activityDate));
      return (list, _summarizeDemoActivities(list));
    }
    final uri = Uri.parse('${api.baseUrl}/api/nutrition/activities')
        .replace(queryParameters: {'period': period});
    final resp = await _client.get(uri, headers: _headers()).timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể tải nhật ký hoạt động.');
    }
    final body = _decode(resp);
    final list = ((body['activities'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ActivityLogEntry.fromJson)
        .toList();
    final sum = ActivityLogSummary.fromJson(body['summary'] as Map<String, dynamic>?);
    return (list, sum);
  }

  Future<(List<ActivityLogEntry>, ActivityLogSummary, String?)> addActivity({
    required String activityType,
    required DateTime activityDate,
    required int durationMinutes,
    required String intensity,
    String? note,
    String period = '30d',
  }) async {
    if (!api.isConfigured) {
      await _ensureDemoLoaded();
      final wKg = _demoProfile?.weightKg ?? 60.0;
      final kcal = _estimateActivityKcal(activityType, intensity, durationMinutes, wKg);
      _demoActivities.add(ActivityLogEntry(
        id: 'demo-act-${DateTime.now().microsecondsSinceEpoch}',
        activityType: activityType,
        activityLabel: _labelOf(kActivityLogTypes, activityType, 'Hoạt động khác'),
        activityDate: DateTime(activityDate.year, activityDate.month, activityDate.day),
        durationMinutes: durationMinutes,
        intensity: intensity,
        intensityLabel: _labelOf(kActivityIntensities, intensity, 'Trung bình'),
        estimatedCaloriesKcal: kcal,
        isEstimate: true,
        note: (note != null && note.trim().isNotEmpty) ? note.trim() : null,
        createdAt: DateTime.now(),
      ));
      await _saveDemoPrefs();
      final (list, sum) = await listActivities(period: period);
      return (list, sum, 'Đã ghi nhận hoạt động ($durationMinutes phút).');
    }
    final uri = Uri.parse('${api.baseUrl}/api/nutrition/activities')
        .replace(queryParameters: {'period': period});
    final resp = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({
            'activityType': activityType,
            'activityDate': _formatDate(activityDate),
            'durationMinutes': durationMinutes,
            'intensity': intensity,
            if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          }),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể lưu nhật ký hoạt động.');
    }
    final body = _decode(resp);
    final list = ((body['activities'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ActivityLogEntry.fromJson)
        .toList();
    final sum = ActivityLogSummary.fromJson(body['summary'] as Map<String, dynamic>?);
    return (list, sum, body['message']?.toString());
  }

  Future<(List<ActivityLogEntry>, ActivityLogSummary)> deleteActivity(
    String activityId, {
    String period = '30d',
  }) async {
    if (!api.isConfigured) {
      await _ensureDemoLoaded();
      _demoActivities.removeWhere((a) => a.id == activityId);
      await _saveDemoPrefs();
      return listActivities(period: period);
    }
    final uri = Uri.parse('${api.baseUrl}/api/nutrition/activities/$activityId')
        .replace(queryParameters: {'period': period});
    final resp = await _client.delete(uri, headers: _headers()).timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể xóa nhật ký hoạt động.');
    }
    final body = _decode(resp);
    final list = ((body['activities'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ActivityLogEntry.fromJson)
        .toList();
    final sum = ActivityLogSummary.fromJson(body['summary'] as Map<String, dynamic>?);
    return (list, sum);
  }

  Future<HealthReportData> getHealthReport({
    String period = '30d',
    List<Recipe> fallbackRecipes = const [],
  }) async {
    if (!api.isConfigured) {
      await _ensureDemoLoaded();
      return _buildDemoHealthReport(period, fallbackRecipes);
    }
    final uri = Uri.parse('${api.baseUrl}/api/nutrition/health-report')
        .replace(queryParameters: {'period': period});
    final resp = await _client.get(uri, headers: _headers()).timeout(_timeout);
    if (resp.statusCode >= 400) {
      _throwHttpError(resp, 'Không thể tải báo cáo sức khỏe.');
    }
    return HealthReportData.fromJson(_decode(resp), baseUrl: api.baseUrl);
  }

  HealthOverviewData _buildDemoOverview(String? message) {
    final sorted = List<WeightHistoryEntry>.from(_demoHistory)
      ..sort((a, b) => a.recordedDate.compareTo(b.recordedDate));
    final withDeltas = <WeightHistoryEntry>[];
    double? prev;
    for (final e in sorted) {
      final delta = prev == null ? null : ((e.weightKg - prev) * 10).round() / 10.0;
      prev = e.weightKg;
      withDeltas.add(WeightHistoryEntry(
        id: e.id,
        recordedDate: e.recordedDate,
        weightKg: e.weightKg,
        heightCm: e.heightCm,
        bmi: e.bmi,
        deltaFromPreviousKg: delta,
        note: e.note,
        createdAt: e.createdAt,
      ));
    }
    final summary = _summarizeWeights(withDeltas);
    final p = _demoProfile;
    final bmi = p == null
        ? null
        : BmiEvaluation.compute(
            weightKg: p.weightKg,
            heightCm: p.heightCm,
            age: p.age,
            pregnantOrMedicalCondition: p.pregnantOrMedicalCondition,
          );
    return HealthOverviewData(
      configured: p != null,
      profile: p,
      bmi: bmi,
      weightHistory: withDeltas,
      weightSummary: summary,
      message: message,
    );
  }

  WeightSummary _summarizeWeights(List<WeightHistoryEntry> list) {
    if (list.isEmpty) return WeightSummary.empty;
    final start = list.first.weightKg;
    final latest = list.last.weightKg;
    final minW = list.map((e) => e.weightKg).reduce((a, b) => a < b ? a : b);
    final maxW = list.map((e) => e.weightKg).reduce((a, b) => a > b ? a : b);
    return WeightSummary(
      totalEntries: list.length,
      startWeightKg: start,
      latestWeightKg: latest,
      totalChangeKg: ((latest - start) * 10).round() / 10.0,
      minWeightKg: minW,
      maxWeightKg: maxW,
    );
  }

  List<WeightHistoryEntry> _filterWeights(List<WeightHistoryEntry> all, String period) {
    final cutoff = _periodCutoff(period);
    if (cutoff == null) return all;
    final filtered = all.where((e) => !e.recordedDate.isBefore(cutoff)).toList();
    final out = <WeightHistoryEntry>[];
    double? prev;
    for (final e in filtered) {
      final delta = prev == null ? null : ((e.weightKg - prev) * 10).round() / 10.0;
      prev = e.weightKg;
      out.add(WeightHistoryEntry(
        id: e.id,
        recordedDate: e.recordedDate,
        weightKg: e.weightKg,
        heightCm: e.heightCm,
        bmi: e.bmi,
        deltaFromPreviousKg: delta,
        note: e.note,
        createdAt: e.createdAt,
      ));
    }
    return out;
  }

  HealthReportData _buildDemoHealthReport(String period, List<Recipe> catalog) {
    final ov = _buildDemoOverview(null);
    final filteredW = _filterWeights(ov.weightHistory, period);
    final cutoff = _periodCutoff(period);
    final acts = _demoActivities
        .where((a) => cutoff == null || !a.activityDate.isBefore(cutoff))
        .toList()
      ..sort((a, b) => b.activityDate.compareTo(a.activityDate));
    final actSum = _summarizeDemoActivities(acts);
    final p = ov.profile;
    if (!ov.configured || p == null) {
      return HealthReportData(
        configured: false,
        period: period,
        periodLabel: _labelOf(kChartPeriodOptions, period, '30 ngày'),
        fromDate: cutoff,
        toDate: DateTime.now(),
        filteredWeightSummary: _summarizeWeights(filteredW),
        filteredWeightHistory: filteredW,
        activities: acts,
        activitySummary: actSum,
      );
    }

    final restricted = p.age < 18 || p.pregnantOrMedicalCondition;
    final safetyNotice = p.age < 18
        ? 'Hồ sơ dưới 18 tuổi: không tự động áp dụng chế độ giảm cân hay thâm hụt calo người trưởng thành.'
        : (p.pregnantOrMedicalCondition
            ? 'Đã bật chế độ Thai kỳ / Bệnh lý đặc biệt: hệ thống loại bỏ món kiêng cữ và giữ dinh dưỡng an toàn.'
            : null);

    final gOffset = switch (p.gender) { 'nam' => 5.0, 'nu' => -161.0, _ => -78.0 };
    final bmr = (10.0 * p.weightKg + 6.25 * p.heightCm - 5.0 * p.age + gOffset).clamp(800.0, 5000.0);
    final factor = switch (p.activityLevel) {
      'van_dong_nhe' => 1.375,
      'van_dong_vua' => 1.55,
      'van_dong_nhieu' => 1.725,
      _ => 1.2,
    };
    final tdee = bmr * factor;
    final int recCal;
    final double pR;
    final double fR;
    if (restricted) {
      recCal = p.age < 18 ? 1800 : 2100;
      pR = 0.16;
      fR = 0.30;
    } else {
      final rawTarget = switch (p.weightGoal) {
        'giam_can' => (tdee - 300.0).clamp(p.gender == 'nu' ? 1300.0 : 1500.0, 5000.0),
        'tang_can' => tdee + 300.0,
        _ => tdee,
      };
      recCal = (rawTarget / 10.0).round() * 10;
      pR = p.dietModes.contains('giau_protein') ? 0.25 : 0.18;
      fR = p.dietModes.contains('it_chat_beo') ? 0.22 : 0.27;
    }
    final cR = (1.0 - pR - fR).clamp(0.35, 0.70);

    final startW = _demoStartWeightKg ??
        (ov.weightHistory.isNotEmpty ? ov.weightHistory.first.weightKg : p.weightKg);
    double progressPct = 0.0;
    String goalGuidance = 'Bạn chưa đặt cân nặng mục tiêu.';
    double? remDelta;
    bool reached = false;
    if (p.targetWeightKg != null) {
      remDelta = ((p.targetWeightKg! - p.weightKg) * 10).round() / 10.0;
      reached = remDelta.abs() <= 0.3;
      if (reached) {
        progressPct = 100.0;
        goalGuidance = 'Bạn đã chạm hoặc rất gần cân nặng mục tiêu (${p.targetWeightKg!.toStringAsFixed(1)} kg).';
      } else if (p.weightGoal == 'giam_can' && p.targetWeightKg! < startW) {
        progressPct = (((startW - p.weightKg) / (startW - p.targetWeightKg!)) * 100)
            .clamp(0.0, 100.0);
        goalGuidance = 'Còn ${remDelta.abs().toStringAsFixed(1)} kg để đạt ${p.targetWeightKg!.toStringAsFixed(1)} kg. Hãy giảm chậm và bền vững.';
      } else if (p.weightGoal == 'tang_can' && p.targetWeightKg! > startW) {
        progressPct = (((p.weightKg - startW) / (p.targetWeightKg! - startW)) * 100)
            .clamp(0.0, 100.0);
        goalGuidance = 'Còn ${remDelta.abs().toStringAsFixed(1)} kg để đạt ${p.targetWeightKg!.toStringAsFixed(1)} kg.';
      } else {
        progressPct = (100.0 - remDelta.abs() * 10.0).clamp(0.0, 100.0);
        goalGuidance = 'Độ lệch hiện tại so với mục tiêu: ${remDelta.abs().toStringAsFixed(1)} kg.';
      }
    }

    final menu = _buildDemoPersonalizedMenu(p, catalog);

    return HealthReportData(
      configured: true,
      period: period,
      periodLabel: _labelOf(kChartPeriodOptions, period, '30 ngày'),
      fromDate: cutoff,
      toDate: DateTime.now(),
      bmi: ov.bmi,
      profile: p,
      filteredWeightSummary: _summarizeWeights(filteredW),
      filteredWeightHistory: filteredW,
      goalProgress: WeightGoalProgress(
        weightGoal: p.weightGoal,
        weightGoalLabel: p.weightGoalLabel,
        startWeightKg: startW,
        currentWeightKg: p.weightKg,
        targetWeightKg: p.targetWeightKg,
        remainingDeltaKg: remDelta,
        progressPercent: (progressPct * 10).round() / 10.0,
        targetReached: reached,
        guidance: goalGuidance,
      ),
      bmrKcal: (bmr * 10).round() / 10.0,
      tdeeKcal: (tdee * 10).round() / 10.0,
      recommendedDailyCalories: recCal,
      recommendedProteinG: ((recCal * pR / 4.0) * 10).round() / 10.0,
      recommendedCarbG: ((recCal * cR / 4.0) * 10).round() / 10.0,
      recommendedFatG: ((recCal * fR / 9.0) * 10).round() / 10.0,
      calorieNote: restricted && safetyNotice != null
          ? safetyNotice
          : 'BMR ước tính ${bmr.round()} kcal • TDEE ước tính ${tdee.round()} kcal/ngày.',
      activities: acts,
      activitySummary: actSum,
      dailyMenu: menu,
      safetyRestrictionActive: restricted,
      safetyNotice: safetyNotice,
    );
  }

  List<PersonalizedMealSuggestion> _buildDemoPersonalizedMenu(
    HealthProfileData p,
    List<Recipe> catalog,
  ) {
    if (catalog.isEmpty) return const [];
    final excluded = p.allergies;
    final reqAudiences = <String>{
      if (p.pregnantOrMedicalCondition) DietaryMatcher.audiencePregnant,
      if (p.age < 18) DietaryMatcher.audienceChildren,
    };
    final reqDiets = <String>{
      if (p.dietModes.contains('an_chay')) DietaryMatcher.dietVegetarian,
    };
    final safe = catalog.where((r) {
      if (r.isPrivate) return false;
      return DietaryMatcher.matchesFamilyProfile(
        r,
        requiredAudiences: reqAudiences,
        requiredDiets: reqDiets,
        excludedTerms: excluded,
      );
    }).toList();
    if (safe.isEmpty) return const [];

    const slots = [
      ('sang', 'Bữa sáng', ['Sáng', 'Cháo', 'Phở', 'Bún', 'Trứng', 'Salad']),
      ('trua', 'Bữa trưa', ['Trưa', 'Cơm', 'Canh', 'Cá', 'Gà', 'Thịt']),
      ('toi', 'Bữa tối', ['Tối', 'Canh', 'Hấp', 'Luộc', 'Salad', 'Súp']),
      ('phu', 'Bữa phụ', ['Ăn vặt', 'Salad', 'Gỏi', 'Sinh tố', 'Trái cây']),
    ];

    final used = <String>{};
    final out = <PersonalizedMealSuggestion>[];
    for (final s in slots) {
      Recipe? pick;
      int bestScore = -9999;
      for (final r in safe) {
        if (used.contains(r.id)) continue;
        var sc = 0;
        if ((r.verificationStatus ?? '').toUpperCase() == 'VERIFIED' &&
            r.imageUrl.trim().isNotEmpty) {
          sc += 65;
        } else {
          sc -= 20;
        }
        if (DietaryMatcher.findConflictingTerms(r, p.dislikes).isNotEmpty) sc -= 80;
        for (final kw in s.$3) {
          if (r.name.toLowerCase().contains(kw.toLowerCase()) ||
              r.category.toLowerCase().contains(kw.toLowerCase())) {
            sc += 20;
            break;
          }
        }
        if (sc > bestScore) {
          bestScore = sc;
          pick = r;
        }
      }
      if (pick == null) continue;
      used.add(pick.id);
      final verStatus = pick.verificationStatus ?? 'PENDING';
      final hasImg = verStatus.toUpperCase() == 'VERIFIED' &&
          pick.imageUrl.trim().isNotEmpty;
      MacroValues totalEst = MacroValues.zero;
      for (final ing in pick.ingredients) {
        final matched = LocalUsdaNutritionHelper.match(ing.name);
        if (matched != null) {
          final grams = LocalUsdaNutritionHelper.estimateGrams(ing.amount, ing.unit, matched);
          totalEst = totalEst + matched.per100g.scale(grams / 100.0);
        }
      }
      final perServing = totalEst.scale(1.0 / (pick.servings > 0 ? pick.servings : 1));
      final cal = perServing.calories > 0 ? perServing.calories : null;
      final resolvedRawImg = pick.displayThumbnailUrl.isNotEmpty
          ? pick.displayThumbnailUrl
          : pick.imageUrl;
      final effectiveMenuImg = hasImg
          ? (api.resolveMediaUrl(resolvedRawImg) ?? resolvedRawImg)
          : null;
      out.add(PersonalizedMealSuggestion(
        recipeId: pick.id,
        mealType: s.$1,
        mealLabel: s.$2,
        dishName: pick.name,
        category: pick.category,
        minutes: pick.minutes,
        imageUrl: effectiveMenuImg,
        verificationStatus: verStatus,
        estimatedCalories: cal,
        estimatedProtein: cal != null ? perServing.protein : null,
        estimatedCarb: cal != null ? perServing.carb : null,
        estimatedFat: cal != null ? perServing.fat : null,
        ingredientsPreview: pick.ingredients.take(5).map((e) => e.name).toList(),
        hasVerifiedImage: hasImg,
        reason: '${p.weightGoalLabel}${p.pregnantOrMedicalCondition ? ' • An toàn thai kỳ' : ''}'
            '${p.allergies.isNotEmpty ? ' • Không chứa dị ứng' : ''}'
            '${!hasImg ? ' • Chưa có ảnh xác thực' : ''}',
      ));
    }
    return out;
  }

  ActivityLogSummary _summarizeDemoActivities(List<ActivityLogEntry> list) {
    final mins = list.fold<int>(0, (s, a) => s + a.durationMinutes);
    final kcal = list.fold<double>(0.0, (s, a) => s + a.estimatedCaloriesKcal);
    return ActivityLogSummary(
      totalSessions: list.length,
      totalMinutes: mins,
      totalEstimatedCaloriesKcal: (kcal * 10).round() / 10.0,
      estimateDisclaimer: ActivityLogSummary.empty.estimateDisclaimer,
    );
  }

  static double _estimateActivityKcal(String type, String intensity, int mins, double weightKg) {
    final baseMet = switch (type) {
      'chay_bo' => 8.0,
      'dap_xe' => 6.0,
      'tap_gym' => 5.0,
      'yoga' => 3.0,
      'di_bo' => 3.5,
      _ => 4.0,
    };
    final mult = switch (intensity) { 'nhe' => 0.80, 'cao' => 1.25, _ => 1.0 };
    return ((baseMet * mult * weightKg.clamp(25.0, 250.0) * (mins / 60.0)) * 10).round() / 10.0;
  }

  static DateTime? _periodCutoff(String period) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (period) {
      '7d' => today.subtract(const Duration(days: 6)),
      '30d' => today.subtract(const Duration(days: 29)),
      '3m' => DateTime(today.year, today.month - 3, today.day),
      '6m' => DateTime(today.year, today.month - 6, today.day),
      '1y' => DateTime(today.year - 1, today.month, today.day),
      _ => null,
    };
  }

  static String _formatDate(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  static String _labelOf(List<HealthOptionItem> items, String key, String fallback) {
    for (final i in items) {
      if (i.key == key) return i.label;
    }
    return fallback;
  }

  // ═══════════════════════════════════════════════════════════════════
  // TRA CỨU THỰC PHẨM CHUẨN USDA, DINH DƯỠNG CÔNG THỨC, HOÀN THÀNH NẤU & NHẬT KÝ
  // ═══════════════════════════════════════════════════════════════════

  Future<List<NutritionFoodItem>> searchFoods(String query, {String? cookingState, int limit = 20}) async {
    if (!api.isConfigured) {
      final q = query.toLowerCase().trim();
      return LocalUsdaNutritionHelper.catalog.where((f) {
        if (cookingState != null && cookingState.isNotEmpty && f.cookingState != cookingState) {
          return false;
        }
        return q.isEmpty || f.nameVi.toLowerCase().contains(q) || f.foodGroup.toLowerCase().contains(q);
      }).take(limit).toList();
    }

    final uri = Uri.parse('${api.baseUrl}/api/nutrition/foods/search').replace(
      queryParameters: {
        'q': query,
        if (cookingState != null && cookingState.isNotEmpty) 'state': cookingState,
        'limit': '$limit',
      },
    );
    final resp = await _client.get(uri, headers: _headers()).timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không tìm được dữ liệu thực phẩm.');
    final body = _decode(resp);
    return ((body['foods'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(NutritionFoodItem.fromJson)
        .toList();
  }

  Future<RecipeNutritionSummary> getRecipeNutrition({
    required String recipeId,
    required String recipeName,
    required int servings,
    required List<Map<String, dynamic>> ingredientsPayload,
  }) async {
    final isUuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(recipeId);

    if (api.isConfigured) {
      final resp = await _client
          .post(
            Uri.parse('${api.baseUrl}/api/nutrition/recipes/calculate'),
            headers: _headers(),
            body: jsonEncode({
              if (isUuid) 'recipeId': recipeId,
              'recipeName': recipeName,
              'servings': servings,
              'ingredients': ingredientsPayload,
            }),
          )
          .timeout(_timeout);
      if (resp.statusCode >= 400) {
        _throwHttpError(resp, 'Không thể tính dinh dưỡng cho công thức.');
      }
      return RecipeNutritionSummary.fromJson(_decode(resp));
    }

    return calculateOfflineRecipeNutrition(
      recipeId: recipeId,
      recipeName: recipeName,
      servings: servings,
      ingredientsPayload: ingredientsPayload,
    );
  }

  static RecipeNutritionSummary calculateOfflineRecipeNutrition({
    String? recipeId,
    required String recipeName,
    required int servings,
    required List<Map<String, dynamic>> ingredientsPayload,
  }) {
    final breakdowns = <IngredientNutritionBreakdown>[];
    MacroValues total = MacroValues.zero;
    double totalGrams = 0;
    int matched = 0;
    final missing = <String>[];

    for (final raw in ingredientsPayload) {
      final name = raw['name']?.toString() ?? '';
      final qty = (raw['quantity'] as num?)?.toDouble() ?? 1.0;
      final unit = raw['unit']?.toString() ?? 'g';
      final state = raw['cookingState']?.toString();
      final explicitW = (raw['weightGrams'] as num?)?.toDouble();

      final food = LocalUsdaNutritionHelper.match(name, preferredState: state);
      final w = (explicitW != null && explicitW > 0)
          ? explicitW
          : LocalUsdaNutritionHelper.estimateGrams(qty, unit, food);
      totalGrams += w;

      if (food == null) {
        missing.add(name);
        breakdowns.add(IngredientNutritionBreakdown(
          ingredientName: name,
          amount: qty,
          unit: unit,
          weightGrams: w,
          weightEstimatedFromUnit: explicitW == null,
          hasNutritionData: false,
          cookingState: state ?? 'song',
          cookingStateLabel: state == 'chin' ? 'Đã chế biến' : 'Nguyên liệu sống',
          notice: 'Chưa có dữ liệu dinh dưỡng chuẩn cho nguyên liệu này.',
        ));
      } else {
        matched++;
        final itemTotal = food.per100g.scale(w / 100.0);
        total = total + itemTotal;
        breakdowns.add(IngredientNutritionBreakdown(
          ingredientName: name,
          amount: qty,
          unit: unit,
          weightGrams: w,
          weightEstimatedFromUnit: explicitW == null,
          hasNutritionData: true,
          foodId: food.id,
          matchedFoodName: food.nameVi,
          foodGroup: food.foodGroup,
          cookingState: food.cookingState,
          cookingStateLabel: food.cookingStateLabel,
          dataSource: food.dataSource,
          per100g: food.per100g,
          total: itemTotal,
        ));
      }
    }
    final safeServings = servings > 0 ? servings : 1;
    return RecipeNutritionSummary(
      recipeId: recipeId,
      recipeName: recipeName,
      servings: safeServings,
      matchedIngredientCount: matched,
      totalIngredientCount: breakdowns.length,
      missingIngredients: missing,
      totalWeightGrams: ((totalGrams * 10).round()) / 10.0,
      total: total,
      perServing: total.scale(1.0 / safeServings),
      ingredients: breakdowns,
      disclaimer:
          'Số liệu dinh dưỡng tham khảo theo USDA FoodData Central (phân biệt sống/chín). Lượng dầu, đường, muối thực tế có thể thay đổi tùy khẩu vị.',
    );
  }

  Future<({CompleteCookingResult result, List<dynamic>? rawFridgeItems})> completeCooking({
    required String cookingSessionId,
    required String recipeId,
    required String recipeName,
    required int cookedServings,
    required double eatenServings,
    required String mealType,
    required bool deductFridge,
    required bool saveToDiary,
    String? note,
    List<Map<String, dynamic>>? customIngredients,
    Future<void> Function()? offlineDeductCallback,
  }) async {
    final isUuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(recipeId);

    if (api.isConfigured) {
      final resp = await _client
          .post(
            Uri.parse('${api.baseUrl}/api/nutrition/cooking/complete'),
            headers: _headers(),
            body: jsonEncode({
              'cookingSessionId': cookingSessionId,
              if (isUuid) 'recipeId': recipeId,
              'recipeName': recipeName,
              'cookedServings': cookedServings,
              'eatenServings': eatenServings,
              'mealType': mealType,
              'mealDate': _formatDate(DateTime.now()),
              'deductFridge': deductFridge,
              'saveToDiary': saveToDiary,
              if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
              if (customIngredients != null && customIngredients.isNotEmpty)
                'customIngredients': customIngredients,
            }),
          )
          .timeout(_timeout);
      if (resp.statusCode >= 400) {
        _throwHttpError(resp, 'Không thể hoàn tất cập nhật dinh dưỡng & tủ lạnh.');
      }
      final body = _decode(resp);
      return (
        result: CompleteCookingResult.fromJson(body, baseUrl: api.baseUrl),
        rawFridgeItems: body['fridgeItems'] as List<dynamic>?,
      );
    }

    // Chế độ Demo/Offline có chống trùng lặp theo cookingSessionId
    final summary = calculateOfflineRecipeNutrition(
      recipeId: recipeId,
      recipeName: recipeName,
      servings: cookedServings,
      ingredientsPayload: customIngredients ?? const [],
    );
    final eatenMacro = summary.perServing.scale(eatenServings);
    final eatenGrams = ((summary.totalWeightGrams / (cookedServings > 0 ? cookedServings : 1)) * eatenServings * 10).round() / 10.0;

    bool fridgeDeducted = false;
    bool alreadyDeducted = false;
    if (deductFridge) {
      if (_demoDeductedSessions.contains(cookingSessionId)) {
        alreadyDeducted = true;
      } else {
        _demoDeductedSessions.add(cookingSessionId);
        if (offlineDeductCallback != null) await offlineDeductCallback();
        fridgeDeducted = true;
      }
    }

    bool diarySaved = false;
    bool alreadySavedToDiary = false;
    FoodDiaryEntry? entry;
    if (saveToDiary) {
      final existing = _demoDiary.cast<FoodDiaryEntry?>().firstWhere(
            (e) => e?.cookingSessionId == cookingSessionId,
            orElse: () => null,
          );
      if (existing != null) {
        alreadySavedToDiary = true;
        entry = existing;
      } else {
        entry = FoodDiaryEntry(
          id: 'diary-${DateTime.now().millisecondsSinceEpoch}',
          mealDate: DateTime.now(),
          mealType: mealType,
          mealLabel: mealLabelOf(mealType),
          dishName: recipeName,
          source: 'recipe_cooking',
          recipeId: recipeId,
          cookingSessionId: cookingSessionId,
          servingMultiplier: eatenServings,
          weightGrams: eatenGrams,
          nutrition: eatenMacro,
          note: note,
        );
        _demoDiary.add(entry);
        diarySaved = true;
      }
    }

    final parts = <String>[];
    if (deductFridge) {
      parts.add(alreadyDeducted
          ? 'Nguyên liệu tủ lạnh đã trừ trước đó (không trừ trùng).'
          : 'Đã tự động trừ nguyên liệu trong tủ lạnh.');
    }
    if (saveToDiary) {
      parts.add(alreadySavedToDiary
          ? 'Món ăn đã được lưu nhật ký trước đó (không lưu trùng).'
          : 'Đã lưu ${eatenMacro.calories.round()} kcal vào Nhật ký dinh dưỡng.');
    }

    return (
      result: CompleteCookingResult(
        cookingSessionId: cookingSessionId,
        recipeNutrition: summary,
        eatenServings: eatenServings,
        eatenWeightGrams: eatenGrams,
        eatenNutrition: eatenMacro,
        fridgeDeducted: fridgeDeducted,
        alreadyDeducted: alreadyDeducted,
        diarySaved: diarySaved,
        alreadySavedToDiary: alreadySavedToDiary,
        diaryEntry: entry,
        message: parts.isEmpty ? 'Đã hoàn thành món "$recipeName".' : parts.join(' '),
      ),
      rawFridgeItems: null,
    );
  }

  Future<DailyFoodDiary> getDailyDiary({DateTime? date}) async {
    final target = date ?? DateTime.now();
    if (!api.isConfigured) {
      final list = _demoDiary
          .where((e) =>
              e.mealDate.year == target.year &&
              e.mealDate.month == target.month &&
              e.mealDate.day == target.day)
          .toList();
      MacroValues totals = MacroValues.zero;
      for (final e in list) {
        totals = totals + e.nutrition;
      }
      return DailyFoodDiary(
        date: target,
        totals: totals,
        goal: const DailyNutritionGoal(
          guidanceNote: 'Mức tham khảo 2.000 kcal/ngày (Chế độ Demo).',
        ),
        entries: list,
      );
    }

    final dateKey = _formatDate(target);
    final uri = Uri.parse('${api.baseUrl}/api/nutrition/diary').replace(
      queryParameters: {'date': dateKey},
    );
    try {
      final resp = await _client.get(uri, headers: _headers()).timeout(_timeout);
      if (resp.statusCode >= 400) _throwHttpError(resp, 'Không tải được nhật ký dinh dưỡng.');
      final decoded = _decode(resp);
      await _offlineSync.saveDiaryJsonSnapshot(dateKey, decoded);
      return DailyFoodDiary.fromJson(decoded, baseUrl: api.baseUrl);
    } catch (e) {
      final cached = await _offlineSync.loadDiaryJsonSnapshot(dateKey);
      if (cached != null) {
        return DailyFoodDiary.fromJson(cached, baseUrl: api.baseUrl);
      }
      rethrow;
    }
  }

  Future<void> deleteDiaryEntry(String entryId) async {
    if (!api.isConfigured) {
      _demoDiary.removeWhere((e) => e.id == entryId);
      return;
    }
    final resp = await _client
        .delete(Uri.parse('${api.baseUrl}/api/nutrition/diary/$entryId'), headers: _headers())
        .timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không thể xóa mục nhật ký.');
  }

  Future<FoodDiaryEntry> addManualDiaryEntry({
    required DateTime mealDate,
    required String mealType,
    required String dishName,
    required double servingMultiplier,
    required double weightGrams,
    required MacroValues nutrition,
    String? note,
  }) async {
    if (!api.isConfigured) {
      final entry = FoodDiaryEntry(
        id: 'diary-${DateTime.now().millisecondsSinceEpoch}',
        mealDate: mealDate,
        mealType: mealType,
        mealLabel: mealLabelOf(mealType),
        dishName: dishName,
        source: 'manual',
        servingMultiplier: servingMultiplier,
        weightGrams: weightGrams,
        nutrition: nutrition,
        note: note,
      );
      _demoDiary.add(entry);
      return entry;
    }
    final resp = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/nutrition/diary'),
          headers: _headers(),
          body: jsonEncode({
            'mealDate': _formatDate(mealDate),
            'mealType': mealType,
            'dishName': dishName,
            'source': 'manual',
            'servingMultiplier': servingMultiplier,
            'weightGrams': weightGrams,
            'nutrition': nutrition.toJson(),
            if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          }),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không thể thêm vào nhật ký dinh dưỡng.');
    final body = _decode(resp);
    return FoodDiaryEntry.fromJson(body['entry'] as Map<String, dynamic>, baseUrl: api.baseUrl);
  }

  Future<FoodDiaryEntry> updateDiaryEntry({
    required String entryId,
    String? mealType,
    double? servingMultiplier,
    double? weightGrams,
    String? note,
  }) async {
    if (!api.isConfigured) {
      final idx = _demoDiary.indexWhere((e) => e.id == entryId);
      if (idx < 0) throw Exception('Không tìm thấy mục nhật ký.');
      final old = _demoDiary[idx];
      final ratio = (servingMultiplier != null && servingMultiplier > 0 && old.servingMultiplier > 0)
          ? (servingMultiplier / old.servingMultiplier)
          : 1.0;
      final updated = FoodDiaryEntry(
        id: old.id,
        mealDate: old.mealDate,
        mealType: mealType ?? old.mealType,
        mealLabel: mealLabelOf(mealType ?? old.mealType),
        dishName: old.dishName,
        source: old.source,
        recipeId: old.recipeId,
        cookingSessionId: old.cookingSessionId,
        imageUrl: old.imageUrl,
        servingMultiplier: servingMultiplier ?? old.servingMultiplier,
        weightGrams: weightGrams ?? old.weightGrams,
        nutrition: old.nutrition.scale(ratio),
        note: note ?? old.note,
      );
      _demoDiary[idx] = updated;
      return updated;
    }

    final resp = await _client
        .patch(
          Uri.parse('${api.baseUrl}/api/nutrition/diary/$entryId'),
          headers: _headers(),
          body: jsonEncode({
            if (mealType != null) 'mealType': mealType,
            if (servingMultiplier != null) 'servingMultiplier': servingMultiplier,
            if (weightGrams != null) 'weightGrams': weightGrams,
            if (note != null) 'note': note,
          }),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không thể cập nhật mục nhật ký.');
    final body = _decode(resp);
    return FoodDiaryEntry.fromJson(body['entry'] as Map<String, dynamic>, baseUrl: api.baseUrl);
  }

  Future<Map<String, dynamic>> getWeeklyDiarySummary({DateTime? endDate}) async {
    final end = endDate ?? DateTime.now();
    if (!api.isConfigured) {
      final days = <Map<String, dynamic>>[];
      MacroValues weekTotal = MacroValues.zero;
      int activeDays = 0;
      for (int i = 6; i >= 0; i--) {
        final d = end.subtract(Duration(days: i));
        final entries = _demoDiary.where((e) =>
            e.mealDate.year == d.year && e.mealDate.month == d.month && e.mealDate.day == d.day).toList();
        MacroValues daySum = MacroValues.zero;
        for (final e in entries) {
          daySum = daySum + e.nutrition;
        }
        if (entries.isNotEmpty) activeDays++;
        weekTotal = weekTotal + daySum;
        days.add({
          'date': _formatDate(d),
          'calories': daySum.calories,
          'protein': daySum.protein,
          'carb': daySum.carb,
          'fat': daySum.fat,
          'entriesCount': entries.length,
        });
      }
      return {
        'activeDays': activeDays,
        'weekTotal': weekTotal.toJson(),
        'dailyAverage': weekTotal.scale(1.0 / (activeDays > 0 ? activeDays : 1)).toJson(),
        'days': days,
      };
    }

    final uri = Uri.parse('${api.baseUrl}/api/nutrition/diary/summary').replace(
      queryParameters: {'endDate': _formatDate(end)},
    );
    final resp = await _client.get(uri, headers: _headers()).timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không tải được thống kê tuần.');
    return _decode(resp);
  }

  Future<DailyNutritionGoal> getDailyGoal() async {
    if (!api.isConfigured) {
      await _ensureDemoLoaded();
      final rep = _buildDemoHealthReport('30d', const []);
      return DailyNutritionGoal(
        dailyCalories: rep.recommendedDailyCalories,
        proteinG: rep.recommendedProteinG,
        carbG: rep.recommendedCarbG,
        fatG: rep.recommendedFatG,
        guidanceNote: rep.calorieNote,
      );
    }
    final resp = await _client
        .get(Uri.parse('${api.baseUrl}/api/nutrition/goal'), headers: _headers())
        .timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không tải được mục tiêu dinh dưỡng.');
    final body = _decode(resp);
    return DailyNutritionGoal.fromJson(body['goal'] as Map<String, dynamic>?);
  }

  Future<DailyNutritionGoal> updateDailyGoal({
    required bool autoCalculated,
    int? dailyCalories,
    double? proteinG,
    double? carbG,
    double? fatG,
  }) async {
    if (!api.isConfigured) {
      return DailyNutritionGoal(
        dailyCalories: dailyCalories ?? 2000,
        proteinG: proteinG ?? 75,
        carbG: carbG ?? 250,
        fatG: fatG ?? 65,
        autoCalculated: autoCalculated,
        guidanceNote: 'Mục tiêu dinh dưỡng (Chế độ Demo).',
      );
    }
    final resp = await _client
        .put(
          Uri.parse('${api.baseUrl}/api/nutrition/goal'),
          headers: _headers(),
          body: jsonEncode({
            'autoCalculated': autoCalculated,
            if (dailyCalories != null) 'dailyCalories': dailyCalories,
            if (proteinG != null) 'proteinG': proteinG,
            if (carbG != null) 'carbG': carbG,
            if (fatG != null) 'fatG': fatG,
          }),
        )
        .timeout(_timeout);
    if (resp.statusCode >= 400) _throwHttpError(resp, 'Không thể lưu mục tiêu dinh dưỡng.');
    final body = _decode(resp);
    return DailyNutritionGoal.fromJson(body['goal'] as Map<String, dynamic>);
  }

  static String mealLabelOf(String key) => switch (key) {
        'sang' => 'Bữa sáng',
        'trua' => 'Bữa trưa',
        'toi' => 'Bữa tối',
        _ => 'Bữa phụ',
      };
}
