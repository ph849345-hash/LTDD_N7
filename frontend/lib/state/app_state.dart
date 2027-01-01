import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/design_tokens.dart';
import '../core/glass_config.dart';
import '../core/dietary_matcher.dart';
import '../core/kitchen_formatter.dart';
import '../core/meal_planner.dart';
import '../core/recipe_catalog.dart';
import '../core/theme_unlock_engine.dart';
import '../core/zodiac_data.dart';
import '../models/app_models.dart';
import '../models/nutrition_models.dart';
import '../services/api_service.dart';
import '../services/engagement_api.dart';
import '../services/family_sync_client.dart';
import '../services/kitchen_api.dart';
import '../services/kitchen_platform_service.dart';
import '../services/nutrition_api.dart';
import '../services/offline_sync_service.dart';
import '../widgets/smartcook_media_cache.dart';

enum FeedRefreshStatus {
  idle,
  refreshing,
  updated,
  upToDate,
  error,
}

class FeedRefreshResult {
  const FeedRefreshResult({
    required this.status,
    required this.message,
    this.addedCount = 0,
  });

  final FeedRefreshStatus status;
  final String message;
  final int addedCount;
}

enum AiRecipeStage {
  idle,
  searchingLibrary,
  sendingRequest,
  analyzingDish,
  buildingRecipe,
  validatingRecipe,
  ready,
  insufficientInfo,
  validationFailed,
  networkError,
  timeoutError,
  parseError,
  quotaError,
  apiKeyError,
}

extension AiRecipeStageX on AiRecipeStage {
  bool get isLoading =>
      this == AiRecipeStage.searchingLibrary ||
      this == AiRecipeStage.sendingRequest ||
      this == AiRecipeStage.analyzingDish ||
      this == AiRecipeStage.buildingRecipe ||
      this == AiRecipeStage.validatingRecipe;

  bool get isError =>
      this == AiRecipeStage.insufficientInfo ||
      this == AiRecipeStage.validationFailed ||
      this == AiRecipeStage.networkError ||
      this == AiRecipeStage.timeoutError ||
      this == AiRecipeStage.parseError ||
      this == AiRecipeStage.quotaError ||
      this == AiRecipeStage.apiKeyError;

  String get defaultLabel => switch (this) {
        AiRecipeStage.idle => '',
        AiRecipeStage.searchingLibrary => 'Đang tra cứu thư viện công thức SmartCook...',
        AiRecipeStage.sendingRequest => 'Đang gửi yêu cầu tới AI...',
        AiRecipeStage.analyzingDish => 'AI đang phân tích đúng món ăn & vùng miền...',
        AiRecipeStage.buildingRecipe => 'AI đang xây dựng định lượng & các bước nấu...',
        AiRecipeStage.validatingRecipe => 'Đang đối chiếu nguyên liệu, bước làm & dị ứng...',
        AiRecipeStage.ready => 'Đã tạo bản nháp công thức (Cần kiểm tra)',
        AiRecipeStage.insufficientInfo => 'Không tìm được công thức đủ tin cậy',
        AiRecipeStage.validationFailed => 'Bản nháp chưa đạt chuẩn kiểm định',
        AiRecipeStage.networkError => 'Lỗi kết nối mạng tới máy chủ SmartCook',
        AiRecipeStage.timeoutError => 'Hết thời gian chờ phản hồi AI',
        AiRecipeStage.parseError => 'Lỗi xử lý cấu trúc dữ liệu AI',
        AiRecipeStage.quotaError => 'AI tạm giới hạn lượt gọi (429)',
        AiRecipeStage.apiKeyError => 'Chưa cấu hình hoặc AI API Key không hợp lệ',
      };
}

class RecipeDiscoveryResult {
  const RecipeDiscoveryResult({
    required this.query,
    required this.matchType,
    required this.exactMatches,
    required this.similarMatches,
    required this.message,
  });

  final String query;
  final String matchType; // EXACT, SIMILAR, NONE
  final List<Recipe> exactMatches;
  final List<Recipe> similarMatches;
  final String message;

  bool get hasExactMatch => matchType == 'EXACT' && exactMatches.isNotEmpty;
}

class AppState extends ChangeNotifier {
  static const _prefSeasonKey = 'smartcook_seasonal_theme';
  static const _prefModeKey = 'smartcook_theme_mode';
  static const _prefMotionKey = 'smartcook_motion_enabled';
  static const _prefSmartNavKey = 'smartcook_smart_nav_enabled';
  static const _prefLiquidGlassKey = 'smartcook_liquid_glass_enabled';
  static const _prefPerfModeKey = 'smartcook_performance_mode';
  static const _prefFavSeasonsKey = 'smartcook_favorite_seasons';
  static const _prefPostPrivacyKey = 'smartcook_post_privacy';
  static const _prefDemoProfileKey = 'smartcook_demo_profile_v1';
  static const _prefBookmarkedPostsKey = 'smartcook_bookmarked_posts_v1';
  static const _prefPersonalizationKey = 'smartcook_personalization_v1';
  static const _prefThemeProgressKey = 'smartcook_theme_progress_v1';
  static const _prefDefaultServingsKey = 'smartcook_default_servings';
  static const _prefMealPlanKey = 'smartcook_meal_plan_v1';
  static const _prefServerUrlKey = 'smartcook_server_url_v1';
  static const _prefRecentServerUrlsKey = 'smartcook_recent_server_urls_v1';
  static const _prefAuthSessionKey = 'smartcook_auth_session_v1';
  static const _prefHasSeenOnboardingKey = 'smartcook_has_seen_onboarding_v1';

  AppState({ApiService? apiService}) : api = apiService ?? ApiService();

  final ApiService api;
  String get serverUrl => api.baseUrl;
  List<String> recentServerUrls = [];
  List<PantryStaple> pantryStaples = PantryStaple.defaultSeeded();
  List<LearnedIngredientPrice> learnedPrices = [];
  final ValueNotifier<int> cookingTimersTick = ValueNotifier<int>(0);
  final List<CookingTimerEntry> cookingTimers = [];
  Timer? _cookingTicker;
  bool isLoggedIn = false;
  bool preferencesLoaded = false;
  bool busy = false;
  int selectedTab = 0;
  String? currentUserId = 'demo-user-me';
  String displayName = 'Minh Anh';
  String email = 'demo@smartcook.local';
  String? phoneNumber;
  bool phoneVerified = false;
  String? errorMessage;
  bool hasSeenOnboarding = false;

  // Hồ sơ, Mạng xã hội, Phân trang bảng tin & Story
  UserProfile? myProfile;
  String preferredPostPrivacy = 'Công khai';

  int feedPage = 0;
  bool feedHasMore = false;
  bool feedLoading = false;
  bool feedLoadingMore = false;
  String? feedError;
  String? feedNextCursor;
  String? feedHeadCursor;
  FeedRefreshStatus feedRefreshStatus = FeedRefreshStatus.idle;
  int feedLastAddedCount = 0;
  bool _feedHasRemoteData = false;
  final Set<String> _feedTailIds = {};
  final Set<String> _reactingPostIds = {};
  final Set<String> _savingRecipeIds = {};
  final Set<String> _togglingShoppingIds = {};
  final Set<String> _bookmarkingPostIds = {};
  final OfflineSyncService _offlineSync = OfflineSyncService();
  int pendingOfflineOpsCount = 0;
  DateTime? lastOfflineSyncedAt;
  final Set<String> _locallyNotifiedIds = {};
  FamilySyncClient? _familySyncClient;
  Timer? _familySyncDebounce;
  bool familyLiveConnected = false;
  String? lastFamilySyncSummary;
  DateTime? lastFamilySyncAt;

  late final KitchenApi kitchenApi = KitchenApi(api);

  List<StoryItem> stories = [];
  List<SocialUserCard> newUsers = [];
  List<SocialUserCard> suggestedUsers = [];
  bool discoveryLoading = false;
  String? discoveryError;
  final Set<String> _followedAuthorNames = {};
  final Set<String> _followedUserIds = {};
  List<CommunityPost> _remoteBookmarkedPosts = [];
  bool bookmarksLoading = false;

  // Theme & Motion Engine
  SmartCookSeason seasonalTheme = SmartCookSeason.classic;
  SmartCookThemePreference themePreference = SmartCookThemePreference.system;
  SmartCookSeason? previewSeason;
  bool motionEnabled = true;
  bool smartNavEnabled = true;
  bool liquidGlassEnabled = true;
  SmartCookPerformanceMode performanceMode = SmartCookPerformanceMode.normal;
  Set<String> favoriteSeasons = {'classic', 'sakura'};

  SmartCookSeason get effectiveSeason => previewSeason ?? seasonalTheme;

  // Tiến độ mở khóa chủ đề Challenge & VIP (12 điều kiện + tăng độ khó dần)
  int userExp = 0;

  // Khám phá công thức Search-First & Bản nháp AI độc lập (không tự trộn vào thư viện chung)
  AiRecipeStage aiRecipeStage = AiRecipeStage.idle;
  String aiRecipeStatusMessage = '';
  String? aiRecipeErrorCode;
  bool aiRecipeRetryable = true;
  String aiRecipeLastQuery = '';
  List<Recipe> aiDraftRecipes = [];
  RecipeDiscoveryResult? lastRecipeDiscovery;
  bool _aiSearchInFlight = false;
  final List<Timer> _aiStageTimers = [];

  void _cancelAiStageTimers() {
    for (final t in _aiStageTimers) {
      t.cancel();
    }
    _aiStageTimers.clear();
  }

  @override
  void dispose() {
    _cancelAiStageTimers();
    _cookingTicker?.cancel();
    cookingTimersTick.dispose();
    _familySyncDebounce?.cancel();
    _familySyncClient?.dispose();
    SmartCookMediaCache.clear();
    api.close();
    super.dispose();
  }

  CookingTimerEntry? findCookingTimer(String id) {
    for (final t in cookingTimers) {
      if (t.id == id) return t;
    }
    return null;
  }

  void _ensureGlobalCookingTicker() {
    final anyRunning = cookingTimers.any((t) => t.isRunning && t.remainingSeconds > 0);
    if (!anyRunning) {
      _cookingTicker?.cancel();
      _cookingTicker = null;
      return;
    }
    if (_cookingTicker != null && _cookingTicker!.isActive) return;
    _cookingTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
      final completed = <CookingTimerEntry>[];
      bool stillRunning = false;
      for (final entry in cookingTimers) {
        if (!entry.isRunning) continue;
        if (entry.remainingSeconds > 0) {
          entry.remainingSeconds -= 1;
          if (entry.remainingSeconds <= 0) {
            entry.remainingSeconds = 0;
            entry.isRunning = false;
            completed.add(entry);
          } else {
            stillRunning = true;
          }
        } else {
          entry.isRunning = false;
        }
      }
      cookingTimersTick.value += 1;
      for (final done in completed) {
        unawaited(smartCookKitchenPlatform.triggerTimerDoneAlert(
          title: 'Xong hẹn giờ: ${done.label}',
          body: '${done.recipe?.name ?? 'SmartCook'} • Đã hết thời gian, kiểm tra bếp ngay!',
        ));
      }
      if (!stillRunning) {
        timer.cancel();
        _cookingTicker = null;
      }
    });
  }

  CookingTimerEntry startCookingTimer({
    required String id,
    Recipe? recipe,
    required String label,
    required int totalSeconds,
    bool isMainStep = false,
    int? stepIndex,
  }) {
    final safeTotal = totalSeconds < 1 ? 60 : totalSeconds;
    final idx = cookingTimers.indexWhere((t) => t.id == id);
    if (idx >= 0) {
      final cur = cookingTimers[idx];
      if (cur.remainingSeconds <= 0) {
        cur.remainingSeconds = safeTotal;
      }
      cur.totalSeconds = safeTotal;
      cur.isRunning = true;
      cookingTimersTick.value += 1;
      _ensureGlobalCookingTicker();
      return cur;
    }
    final created = CookingTimerEntry(
      id: id,
      recipe: recipe,
      label: label,
      totalSeconds: safeTotal,
      remainingSeconds: safeTotal,
      isRunning: true,
      isMainStep: isMainStep,
      stepIndex: stepIndex,
    );
    cookingTimers.insert(0, created);
    cookingTimersTick.value += 1;
    _ensureGlobalCookingTicker();
    if (!kIsWeb && safeTotal >= 10) {
      unawaited(smartCookKitchenPlatform.scheduleReminderAfter(
        id: 9350 + (id.hashCode.abs() % 50),
        delaySeconds: safeTotal,
        title: 'Xong hẹn giờ: $label',
        body: '${recipe?.name ?? 'SmartCook'} • Kiểm tra món trên bếp ngay.',
      ));
    }
    return created;
  }

  void pauseOrResumeCookingTimer(String id) {
    final entry = findCookingTimer(id);
    if (entry == null) return;
    if (entry.remainingSeconds <= 0) {
      entry.remainingSeconds = entry.totalSeconds;
    }
    entry.isRunning = !entry.isRunning;
    cookingTimersTick.value += 1;
    _ensureGlobalCookingTicker();
    if (!kIsWeb && entry.isRunning && entry.remainingSeconds >= 10) {
      unawaited(smartCookKitchenPlatform.scheduleReminderAfter(
        id: 9350 + (id.hashCode.abs() % 50),
        delaySeconds: entry.remainingSeconds,
        title: 'Xong hẹn giờ: ${entry.label}',
        body: '${entry.recipe?.name ?? 'SmartCook'} • Kiểm tra món trên bếp ngay.',
      ));
    }
  }

  void resetCookingTimer(String id, {int? newSeconds}) {
    final entry = findCookingTimer(id);
    if (entry == null) return;
    final target = newSeconds != null && newSeconds > 0 ? newSeconds : entry.totalSeconds;
    entry.totalSeconds = target;
    entry.remainingSeconds = target;
    entry.isRunning = false;
    cookingTimersTick.value += 1;
    _ensureGlobalCookingTicker();
  }

  void removeCookingTimer(String id) {
    cookingTimers.removeWhere((t) => t.id == id);
    cookingTimersTick.value += 1;
    _ensureGlobalCookingTicker();
  }

  /// Dừng timer nền nếu mọi màn hình lắng nghe (bao gồm FloatingCookingTimerBar) đã đóng.
  void stopCookingTickerIfDetached() {
    if (!hasListeners && !cookingTimersTick.hasListeners) {
      _cookingTicker?.cancel();
      _cookingTicker = null;
    }
  }
  int completedRecipesCount = 0;
  int streakDays = 0;
  String? lastCheckInDate;
  int quizBestScore = 0;
  int earnedBadgesCount = 0;
  int reviewedRecipesCount = 0;
  int completedChallengesCount = 0;
  bool isVip = false;
  String? vipExpiresAt;
  Map<String, dynamic>? learningOverview;
  final Set<String> unlockedThemeKeys = {};
  final Set<String> _completedRecipeIds = {};
  final Set<String> _reviewedRecipeIds = {};
  final Set<String> _expAwardedSavedIds = {};

  ThemeProgressionSnapshot get progressionSnapshot {
    final savedCount = recipes.where(isRecipeSaved).length;
    return ThemeProgressionSnapshot(
      exp: userExp,
      completedRecipesCount: completedRecipesCount,
      streakDays: streakDays,
      quizBestScore: quizBestScore,
      badgesCount: earnedBadgesCount,
      savedRecipesCount: savedCount,
      reviewedRecipesCount: reviewedRecipesCount,
      completedChallengesCount: completedChallengesCount,
      collectedIngredientsCount: fridgeItems.where((f) => !f.isExpired).length,
      unlockedThemeKeys: Set.unmodifiable(unlockedThemeKeys),
    );
  }

  bool isThemeUnlocked(SmartCookSeason season) {
    if (!season.requiresUnlock) return true;
    return unlockedThemeKeys.contains(season.key);
  }

  ThemeUnlockStatus themeStatus(SmartCookSeason season) =>
      ThemeUnlockEngine.evaluate(season, progressionSnapshot);

  bool get checkedInToday => lastCheckInDate == _todayIsoDate();

  static String _todayIsoDate() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  Future<void> _persistThemeProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefThemeProgressKey,
        jsonEncode({
          'exp': userExp,
          'completedRecipesCount': completedRecipesCount,
          'streakDays': streakDays,
          'lastCheckInDate': lastCheckInDate,
          'quizBestScore': quizBestScore,
          'earnedBadgesCount': earnedBadgesCount,
          'reviewedRecipesCount': reviewedRecipesCount,
          'completedChallengesCount': completedChallengesCount,
          'unlockedThemeKeys': unlockedThemeKeys.toList(),
          'completedRecipeIds': _completedRecipeIds.toList(),
          'reviewedRecipeIds': _reviewedRecipeIds.toList(),
          'expAwardedSavedIds': _expAwardedSavedIds.toList(),
        }),
      );
    } catch (_) {}
  }

  void _restoreThemeProgressFromPrefs(SharedPreferences prefs) {
    final raw = prefs.getString(_prefThemeProgressKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      userExp = (map['exp'] as num?)?.toInt() ?? userExp;
      completedRecipesCount =
          (map['completedRecipesCount'] as num?)?.toInt() ?? completedRecipesCount;
      streakDays = (map['streakDays'] as num?)?.toInt() ?? streakDays;
      lastCheckInDate = map['lastCheckInDate']?.toString();
      quizBestScore = (map['quizBestScore'] as num?)?.toInt() ?? quizBestScore;
      earnedBadgesCount =
          (map['earnedBadgesCount'] as num?)?.toInt() ?? earnedBadgesCount;
      reviewedRecipesCount =
          (map['reviewedRecipesCount'] as num?)?.toInt() ?? reviewedRecipesCount;
      completedChallengesCount =
          (map['completedChallengesCount'] as num?)?.toInt() ?? completedChallengesCount;
      if (map['unlockedThemeKeys'] is List) {
        unlockedThemeKeys
          ..clear()
          ..addAll((map['unlockedThemeKeys'] as List).map((e) => e.toString()));
      }
      if (map['completedRecipeIds'] is List) {
        _completedRecipeIds
          ..clear()
          ..addAll((map['completedRecipeIds'] as List).map((e) => e.toString()));
      }
      if (map['reviewedRecipeIds'] is List) {
        _reviewedRecipeIds
          ..clear()
          ..addAll((map['reviewedRecipeIds'] as List).map((e) => e.toString()));
      }
      if (map['expAwardedSavedIds'] is List) {
        _expAwardedSavedIds
          ..clear()
          ..addAll((map['expAwardedSavedIds'] as List).map((e) => e.toString()));
      }
    } catch (_) {}
  }
  bool get demoMode => !api.isConfigured;

  List<CommunityPost> get publicFeedPosts =>
      posts.where((p) => !p.isPrivate).toList();

  List<CommunityPost> get myPrivatePosts =>
      posts.where((p) => p.isPrivate && (p.isOwner || p.authorId == currentUserId || p.author == displayName)).toList();

  List<StoryItem> get activeStories =>
      stories.where((s) => !s.isExpired).toList();

  UserProfile get effectiveMyProfile {
    if (myProfile != null) return myProfile!;
    final z = ZodiacCatalog.fromBirthday(null);
    return UserProfile(
      id: currentUserId ?? 'demo-user-me',
      fullName: displayName,
      email: email,
      phoneNumber: phoneNumber,
      phoneVerified: phoneVerified,
      bio: 'Đam mê nấu ăn lành mạnh mỗi ngày cùng SmartCook.',
      postsCount: posts.where((p) => p.authorId == currentUserId || p.author == displayName || p.isOwner).length,
      followersCount: 0,
      followingCount: _followedUserIds.length,
      isOwner: true,
      zodiacKey: z?.key,
      zodiacName: z?.name,
      zodiacSymbol: z?.symbol,
      zodiacDateRange: z?.dateRange,
    );
  }

  static final RegExp _vnPhoneRegex = RegExp(r'^(0|\+84|84)(3|5|7|8|9)\d{8}$');

  static bool isValidVietnamesePhone(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\s.\-()]'), '');
    return _vnPhoneRegex.hasMatch(cleaned);
  }

  static String normalizeVietnamesePhone(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\s.\-()]'), '');
    if (cleaned.startsWith('+84')) return '0${cleaned.substring(3)}';
    if (cleaned.startsWith('84')) return '0${cleaned.substring(2)}';
    return cleaned;
  }

  Future<void> _persistAuthSession() async {
    if (!api.isConfigured || !isLoggedIn || (api.accessToken ?? '').isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawAvatar = myProfile?.avatarUrl;
      final rawCover = myProfile?.coverUrl;
      await prefs.setString(
        _prefAuthSessionKey,
        jsonEncode({
          'token': api.accessToken,
          'userId': currentUserId,
          'displayName': displayName,
          'email': email,
          'phoneNumber': phoneNumber,
          'phoneVerified': phoneVerified,
          if (rawAvatar != null && rawAvatar.isNotEmpty)
            'avatarUrl': ApiService.toPortableMediaPath(rawAvatar),
          if (rawCover != null && rawCover.isNotEmpty)
            'coverUrl': ApiService.toPortableMediaPath(rawCover),
        }),
      );
    } catch (_) {}
  }

  void _rebaseMutableProfileAndFridgeMedia() {
    if (myProfile != null) {
      myProfile!.avatarUrl =
          ApiService.resolveServerMediaUrl(myProfile!.avatarUrl, baseUrl: api.baseUrl);
      myProfile!.coverUrl =
          ApiService.resolveServerMediaUrl(myProfile!.coverUrl, baseUrl: api.baseUrl);
    }
    for (final item in fridgeItems) {
      if (item.imageUrl != null && item.imageUrl!.isNotEmpty) {
        item.imageUrl =
            ApiService.resolveServerMediaUrl(item.imageUrl, baseUrl: api.baseUrl);
      }
    }
  }

  Future<void> _clearAuthSessionPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefAuthSessionKey);
    } catch (_) {}
  }

  /// Cấu hình địa chỉ máy chủ Backend (ZeroTier / LAN / USB / ngrok) lúc app đang chạy
  /// và lưu vào SharedPreferences để tự kết nối lại ở các lần mở sau.
  Future<({bool ok, String url, String message})> configureServerUrl(
    String rawUrl, {
    bool verifyHealth = true,
  }) async {
    final normalized = ApiService.normalizeServerUrl(rawUrl);
    if (normalized.isEmpty) {
      api.setBaseUrl('');
      stopFamilyLiveSync();
      if (isLoggedIn && currentUserId != 'demo-user-me') {
        api.accessToken = null;
        isLoggedIn = false;
        currentUserId = 'demo-user-me';
      }
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_prefServerUrlKey, '');
        await prefs.remove(_prefAuthSessionKey);
      } catch (_) {}
      notifyListeners();
      return (
        ok: true,
        url: '',
        message: 'Đã chuyển về Chế độ Demo / Ngoại tuyến.',
      );
    }

    if (verifyHealth) {
      final health = await api.checkHealth(normalized);
      if (!health.ok) {
        return health;
      }
    }

    final prevUrl = api.baseUrl;
    api.setBaseUrl(normalized);
    hasSeenOnboarding = true;
    _rebaseMutableProfileAndFridgeMedia();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefServerUrlKey, normalized);
      await prefs.setBool(_prefHasSeenOnboardingKey, true);
      await _recordRecentServerUrl(normalized, prefs);
    } catch (_) {}

    final wasDemoAccount = currentUserId == 'demo-user-me';
    final switchedHost = prevUrl.isNotEmpty && prevUrl != normalized;
    if (wasDemoAccount || (switchedHost && (api.accessToken ?? '').isEmpty)) {
      isLoggedIn = false;
      api.accessToken = null;
      currentUserId = null;
      await _clearAuthSessionPrefs();
    } else if (isLoggedIn && (api.accessToken ?? '').isNotEmpty) {
      unawaited(syncNowWithServer());
    }

    notifyListeners();
    return (
      ok: true,
      url: normalized,
      message: 'Kết nối thành công tới $normalized!',
    );
  }

  Future<void> _recordRecentServerUrl(String normalized, [SharedPreferences? existing]) async {
    if (normalized.trim().isEmpty) return;
    recentServerUrls = [
      normalized,
      ...recentServerUrls.where((u) => u != normalized),
    ].take(5).toList();
    try {
      final prefs = existing ?? await SharedPreferences.getInstance();
      await prefs.setStringList(_prefRecentServerUrlsKey, recentServerUrls);
    } catch (_) {}
  }

  Future<void> removeRecentServerUrl(String url) async {
    recentServerUrls = recentServerUrls.where((u) => u != url).toList();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefRecentServerUrlsKey, recentServerUrls);
    } catch (_) {}
  }

  Future<bool> syncNowWithServer() async {
    if (!api.isConfigured || !isLoggedIn) return false;
    try {
      await syncPendingOfflineOperations();
      await syncAllFromServer();
      await syncThemeFromServer();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedRecentUrls = prefs.getStringList(_prefRecentServerUrlsKey);
      if (savedRecentUrls != null && savedRecentUrls.isNotEmpty) {
        recentServerUrls = savedRecentUrls
            .map(ApiService.normalizeServerUrl)
            .where((u) => u.isNotEmpty)
            .toSet()
            .toList();
      }
      if (prefs.containsKey(_prefServerUrlKey)) {
        final savedServerUrl = prefs.getString(_prefServerUrlKey) ?? '';
        api.setBaseUrl(savedServerUrl);
      }
      if (api.isConfigured && !isLoggedIn) {
        final rawSession = prefs.getString(_prefAuthSessionKey);
        if (rawSession != null && rawSession.isNotEmpty) {
          try {
            final s = jsonDecode(rawSession) as Map<String, dynamic>;
            final tok = s['token']?.toString().trim() ?? '';
            if (tok.isNotEmpty) {
              api.accessToken = tok;
              currentUserId = s['userId']?.toString();
              displayName = (s['displayName'] ?? displayName).toString();
              email = (s['email'] ?? email).toString();
              phoneNumber = s['phoneNumber']?.toString();
              phoneVerified = s['phoneVerified'] == true;
              final cachedAv = ApiService.resolveServerMediaUrl(
                s['avatarUrl']?.toString(),
                baseUrl: api.baseUrl,
              );
              final cachedCov = ApiService.resolveServerMediaUrl(
                s['coverUrl']?.toString(),
                baseUrl: api.baseUrl,
              );
              if (currentUserId != null &&
                  currentUserId!.isNotEmpty &&
                  (cachedAv != null || cachedCov != null)) {
                myProfile ??= UserProfile(
                  id: currentUserId!,
                  fullName: displayName,
                  avatarUrl: cachedAv,
                  coverUrl: cachedCov,
                  email: email,
                  phoneNumber: phoneNumber,
                  phoneVerified: phoneVerified,
                  isOwner: true,
                );
              }
              isLoggedIn = true;
            }
          } catch (_) {}
        }
      }
      final savedOnboarding = prefs.getBool(_prefHasSeenOnboardingKey) ?? false;
      final hasSavedSessionOrServer =
          isLoggedIn ||
          prefs.containsKey(_prefAuthSessionKey) ||
          (prefs.getString(_prefServerUrlKey)?.trim().isNotEmpty ?? false);
      if (savedOnboarding || hasSavedSessionOrServer) {
        hasSeenOnboarding = true;
        if (!savedOnboarding) {
          unawaited(prefs.setBool(_prefHasSeenOnboardingKey, true));
        }
      }
      seasonalTheme = SmartCookSeasonInfo.fromKey(prefs.getString(_prefSeasonKey));
      themePreference = SmartCookThemePreferenceExt.fromKey(prefs.getString(_prefModeKey));
      motionEnabled = prefs.getBool(_prefMotionKey) ?? true;
      smartNavEnabled = prefs.getBool(_prefSmartNavKey) ?? true;
      liquidGlassEnabled = prefs.getBool(_prefLiquidGlassKey) ?? true;
      performanceMode = SmartCookPerformanceMode.fromKey(prefs.getString(_prefPerfModeKey));
      final savedFavs = prefs.getStringList(_prefFavSeasonsKey);
      if (savedFavs != null) {
        favoriteSeasons = savedFavs.toSet();
      }
      final savedPriv = prefs.getString(_prefPostPrivacyKey);
      if (savedPriv == 'Chỉ mình tôi' || savedPriv == 'Công khai') {
        preferredPostPrivacy = savedPriv!;
      }
      final savedBookmarkIds = prefs.getStringList(_prefBookmarkedPostsKey);
      if (savedBookmarkIds != null && !api.isConfigured) {
        final setIds = savedBookmarkIds.toSet();
        for (final p in posts) {
          p.bookmarked = setIds.contains(p.id);
        }
      }
      if (!api.isConfigured || !isLoggedIn) {
        await _loadDemoProfileFromPrefs(prefs);
      }
      await _loadDemoPersonalizationFromPrefs(prefs);
      await _loadDemoHealthFromPrefs();
      final savedServings = prefs.getInt(_prefDefaultServingsKey);
      if (savedServings != null &&
          savedServings >= 1 &&
          savedServings <= 30 &&
          familyMembers.isEmpty) {
        servings = savedServings;
      }
      _restoreThemeProgressFromPrefs(prefs);
      final savedPlanRaw = prefs.getString(_prefMealPlanKey);
      if (savedPlanRaw != null && savedPlanRaw.isNotEmpty) {
        try {
          final parsed = MealPlanResult.fromJson(
            jsonDecode(savedPlanRaw) as Map<String, dynamic>,
            catalogRecipes: recipes,
          );
          if (parsed != null) {
            mealPlan = parsed;
            plannedRecipes = parsed.uniqueRecipes;
            final weekKey = parsed.weekStartDate ?? isoDateKey(selectedWeekMonday);
            _weeklyMealPlans[weekKey] = parsed;
          }
        } catch (_) {}
      }
      if (seasonalTheme.requiresUnlock && !isThemeUnlocked(seasonalTheme)) {
        seasonalTheme = SmartCookSeason.classic;
      }
      final cachedShopping = await _offlineSync.loadShoppingSnapshot();
      if (cachedShopping != null && cachedShopping.isNotEmpty) {
        shoppingItems = cachedShopping;
      }
      final cachedFridge = await _offlineSync.loadFridgeSnapshot(baseUrl: api.baseUrl);
      if (cachedFridge != null && cachedFridge.isNotEmpty) {
        fridgeItems = cachedFridge.where((f) => !f.isExpired).toList();
      }
      final cachedWeekly = await _offlineSync.loadWeeklyPlansSnapshot(catalogRecipes: recipes);
      if (cachedWeekly.isNotEmpty) {
        _weeklyMealPlans.addAll(cachedWeekly);
        final currentWeekKey = isoDateKey(selectedWeekMonday);
        mealPlan ??= _weeklyMealPlans[currentWeekKey];
        if (mealPlan != null) {
          plannedRecipes = mealPlan!.uniqueRecipes;
        }
      }
      final cachedSaved = await _offlineSync.loadSavedRecipesSnapshot();
      if (cachedSaved.isNotEmpty) {
        final byId = {for (final r in recipes) r.id: r};
        for (final sr in cachedSaved) {
          final existing = byId[sr.id];
          if (existing != null) {
            existing.saved = true;
          } else {
            recipes.add(sr);
          }
        }
      }
      final cachedStaples = await _offlineSync.loadPantryStaplesSnapshot();
      if (cachedStaples != null && cachedStaples.isNotEmpty) {
        pantryStaples = cachedStaples;
      }
      final cachedLearned = await _offlineSync.loadLearnedPricesSnapshot();
      if (cachedLearned.isNotEmpty) {
        learnedPrices = cachedLearned;
      }
      pendingOfflineOpsCount = (await _offlineSync.loadPendingOps()).length;
      unawaited(_syncAndroidHomeWidget());
      if (api.isConfigured && isLoggedIn && (api.accessToken ?? '').isNotEmpty) {
        unawaited(syncNowWithServer());
      }
    } catch (_) {
    } finally {
      preferencesLoaded = true;
      notifyListeners();
    }
  }

  Future<void> setPreferredPostPrivacy(String privacy) async {
    preferredPostPrivacy = privacy == 'Chỉ mình tôi' ? 'Chỉ mình tôi' : 'Công khai';
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefPostPrivacyKey, preferredPostPrivacy);
    } catch (_) {}
  }

  Future<void> _loadDemoProfileFromPrefs(SharedPreferences prefs) async {
    final raw = prefs.getString(_prefDemoProfileKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final profile = UserProfile.fromJson(map, baseUrl: api.baseUrl);
      profile.isOwner = true;
      myProfile = profile;
      if (profile.fullName.isNotEmpty) {
        displayName = profile.fullName;
      }
    } catch (_) {}
  }

  Future<void> _persistDemoProfile() async {
    final p = effectiveMyProfile;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefDemoProfileKey,
        jsonEncode({
          'id': p.id,
          'fullName': p.fullName,
          'username': p.username,
          'avatarUrl': p.avatarUrl,
          'coverUrl': p.coverUrl,
          'bio': p.bio,
          'email': p.email,
          'phoneNumber': p.phoneNumber,
          'phoneVerified': p.phoneVerified,
          'birthday': p.birthday?.toIso8601String().substring(0, 10),
          'birthdayVisibility': p.birthdayVisibility,
          'showZodiac': p.showZodiac,
          'discoverable': p.discoverable,
          'lastRenamedAt': p.lastRenamedAt?.toIso8601String(),
          'nextRenameAllowedAt': p.nextRenameAllowedAt?.toIso8601String(),
          'canRenameNow': p.nextRenameAllowedAt == null || !DateTime.now().isBefore(p.nextRenameAllowedAt!),
          'zodiacKey': p.zodiacKey,
          'zodiacName': p.zodiacName,
          'zodiacSymbol': p.zodiacSymbol,
          'zodiacDateRange': p.zodiacDateRange,
        }),
      );
    } catch (_) {}
  }

  Future<void> setMotionEnabled(bool value) async {
    if (motionEnabled == value) return;
    motionEnabled = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefMotionKey, value);
    } catch (_) {}
  }

  Future<void> setSmartNavEnabled(bool value) async {
    if (smartNavEnabled == value) return;
    smartNavEnabled = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefSmartNavKey, value);
    } catch (_) {}
  }

  Future<void> setLiquidGlassEnabled(bool value) async {
    if (liquidGlassEnabled == value) return;
    liquidGlassEnabled = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefLiquidGlassKey, value);
    } catch (_) {}
    if (api.isConfigured && isLoggedIn) {
      try {
        await api.saveThemePreference(
          seasonalTheme.key,
          themePreference.key,
          liquidGlassEnabled: value,
        );
      } catch (_) {}
    }
  }

  Future<void> setPerformanceMode(SmartCookPerformanceMode mode) async {
    if (performanceMode == mode) return;
    performanceMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefPerfModeKey, mode.key);
    } catch (_) {}
  }

  /// Thiết lập số người ăn mặc định (lưu cục bộ khi chưa dùng hồ sơ thành viên gia đình).
  Future<void> setDefaultServings(int count) async {
    final safeCount = count.clamp(1, 30);
    if (servings == safeCount) return;
    servings = safeCount;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefDefaultServingsKey, safeCount);
    } catch (_) {}
  }

  Future<void> toggleFavoriteSeason(SmartCookSeason season) async {
    if (favoriteSeasons.contains(season.key)) {
      favoriteSeasons.remove(season.key);
    } else {
      favoriteSeasons.add(season.key);
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefFavSeasonsKey, favoriteSeasons.toList());
    } catch (_) {}
  }

  Future<bool> unlockTheme(SmartCookSeason season) async {
    if (isThemeUnlocked(season)) return true;
    if (api.isConfigured && isLoggedIn) {
      try {
        final res = await api.unlockThemeRemote(season.key);
        unlockedThemeKeys.add(season.key);
        if (res['progression'] is Map<String, dynamic>) {
          _applyProgressionMap(res['progression'] as Map<String, dynamic>);
        } else {
          userExp = (res['exp'] as num?)?.toInt() ?? userExp;
          streakDays = (res['streakDays'] as num?)?.toInt() ?? streakDays;
          lastCheckInDate = _todayIsoDate();
        }
        notifyListeners();
        await _persistThemeProgress();
        return res['unlocked'] == true || unlockedThemeKeys.contains(season.key);
      } catch (_) {
        return false;
      }
    }
    final status = themeStatus(season);
    if (!status.canUnlockNow) return false;
    unlockedThemeKeys.add(season.key);
    userExp += 30;
    notifyListeners();
    await _persistThemeProgress();
    return true;
  }

  Future<String> checkInDaily() async {
    if (api.isConfigured && isLoggedIn) {
      try {
        final res = await api.checkInDailyRemote();
        if (res['progression'] is Map<String, dynamic>) {
          _applyProgressionMap(res['progression'] as Map<String, dynamic>);
        } else {
          userExp = (res['exp'] as num?)?.toInt() ?? userExp;
          streakDays = (res['streakDays'] as num?)?.toInt() ?? streakDays;
          lastCheckInDate = _todayIsoDate();
        }
        notifyListeners();
        await _persistThemeProgress();
        return (res['message'] ?? 'Điểm danh thành công!').toString();
      } catch (_) {}
    }
    final today = _todayIsoDate();
    if (lastCheckInDate == today) {
      return 'Hôm nay bạn đã điểm danh rồi (Chuỗi $streakDays ngày).';
    }
    streakDays += 1;
    lastCheckInDate = today;
    userExp += 40;
    notifyListeners();
    await _persistThemeProgress();
    return 'Điểm danh thành công! Chuỗi $streakDays ngày liên tục (+40 EXP).';
  }

  Future<String> submitKitchenQuizScore(
    int score, {
    Map<String, int>? answers,
  }) async {
    if (api.isConfigured && isLoggedIn && answers != null && answers.isNotEmpty) {
      final res = await api.submitLearningQuiz(answers);
      if (res['progression'] is Map<String, dynamic>) {
        _applyProgressionMap(res['progression'] as Map<String, dynamic>);
      }
      notifyListeners();
      await _persistThemeProgress();
      return (res['message'] ?? 'Đã hoàn thành bài kiểm tra!').toString();
    }
    final clamped = score.clamp(0, 100);
    final improved = clamped > quizBestScore;
    if (improved) {
      quizBestScore = clamped;
    }
    final gainedExp = clamped >= 60 ? 80 : 25;
    userExp += gainedExp;
    notifyListeners();
    await _persistThemeProgress();
    return clamped >= 60
        ? 'Xuất sắc! Bạn đạt $clamped/100 điểm (+$gainedExp EXP).'
        : 'Bạn đạt $clamped/100 điểm (+$gainedExp EXP). Đạt ≥ 60đ để vượt bài kiểm tra!';
  }

  void _applyProgressionMap(Map<String, dynamic> prog) {
    userExp = (prog['exp'] as num?)?.toInt() ?? userExp;
    completedRecipesCount =
        (prog['completedRecipesCount'] as num?)?.toInt() ?? completedRecipesCount;
    streakDays = (prog['streakDays'] as num?)?.toInt() ?? streakDays;
    if (prog.containsKey('lastCheckInDate')) {
      lastCheckInDate = prog['lastCheckInDate']?.toString();
    }
    quizBestScore = (prog['quizBestScore'] as num?)?.toInt() ?? quizBestScore;
    earnedBadgesCount = (prog['badgesCount'] as num?)?.toInt() ?? earnedBadgesCount;
    reviewedRecipesCount =
        (prog['reviewedRecipesCount'] as num?)?.toInt() ?? reviewedRecipesCount;
    completedChallengesCount =
        (prog['completedChallengesCount'] as num?)?.toInt() ?? completedChallengesCount;
    isVip = prog['vip'] == true;
    vipExpiresAt = prog['vipExpiresAt']?.toString();
    final rawUnlocked = prog['unlockedThemeKeys'];
    if (rawUnlocked is List) {
      unlockedThemeKeys
        ..clear()
        ..addAll(rawUnlocked.map((e) => e.toString()));
    }
  }

  Future<void> refreshLearningOverview() async {
    if (!api.isConfigured || !isLoggedIn) return;
    try {
      final res = await api.getLearningOverview();
      learningOverview = res;
      if (res['progression'] is Map<String, dynamic>) {
        _applyProgressionMap(res['progression'] as Map<String, dynamic>);
      }
      notifyListeners();
      await _persistThemeProgress();
    } catch (_) {}
  }

  Future<Map<String, dynamic>> completeLearningLesson(String lessonId) async {
    if (api.isConfigured && isLoggedIn) {
      try {
        final res = await api.completeLessonRemote(lessonId);
        if (res['progression'] is Map<String, dynamic>) {
          _applyProgressionMap(res['progression'] as Map<String, dynamic>);
        }
        await refreshLearningOverview();
        await _persistThemeProgress();
        notifyListeners();
        return res;
      } catch (_) {
        pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
          'type': 'learning_lesson_complete',
          'itemId': lessonId,
        });
      }
    }
    userExp += 35;
    notifyListeners();
    await _persistThemeProgress();
    return {'message': 'Đã hoàn thành bài học (+35 EXP)!'};
  }

  Future<String> markRecipeCompletedManually(
    Recipe recipe, {
    bool silent = false,
  }) async {
    final isFirst = _completedRecipeIds.add(recipe.id);
    if (isFirst) {
      completedRecipesCount += 1;
      userExp += 50;
    } else {
      userExp += 15;
    }
    if (!silent) {
      notifyListeners();
    }
    await _persistThemeProgress();
    return isFirst
        ? 'Đã đánh dấu hoàn thành món "${recipe.name}" (+50 EXP)!'
        : 'Đã ghi nhận thêm lượt nấu "${recipe.name}" (+15 EXP)!';
  }

  Future<void> syncEngagementProgress({
    required int badgesCount,
    required int completedChallenges,
    bool completedNewChallenge = false,
  }) async {
    bool changed = false;
    if (badgesCount > earnedBadgesCount) {
      earnedBadgesCount = badgesCount;
      changed = true;
    }
    if (completedChallenges > completedChallengesCount) {
      completedChallengesCount = completedChallenges;
      changed = true;
    }
    if (completedNewChallenge) {
      userExp += 60;
      changed = true;
    }
    if (changed) {
      notifyListeners();
      await _persistThemeProgress();
    }
  }

  void setPreviewSeason(SmartCookSeason? season) {
    previewSeason = season;
    notifyListeners();
  }

  Future<bool> setSeasonalTheme(SmartCookSeason season) async {
    if (!isThemeUnlocked(season)) {
      return false;
    }
    seasonalTheme = season;
    previewSeason = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefSeasonKey, season.key);
    } catch (_) {}
    if (api.isConfigured && isLoggedIn) {
      try {
        await api.saveThemePreference(
          seasonalTheme.key,
          themePreference.key,
          liquidGlassEnabled: liquidGlassEnabled,
        );
      } catch (_) {}
    }
    return true;
  }

  Future<void> setThemePreference(SmartCookThemePreference pref) async {
    themePreference = pref;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefModeKey, pref.key);
    } catch (_) {}
    if (api.isConfigured && isLoggedIn) {
      try {
        await api.saveThemePreference(
          seasonalTheme.key,
          themePreference.key,
          liquidGlassEnabled: liquidGlassEnabled,
        );
      } catch (_) {}
    }
  }

  void completeOnboarding() {
    hasSeenOnboarding = true;
    notifyListeners();
    unawaited(_persistHasSeenOnboarding());
  }

  Future<void> _persistHasSeenOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefHasSeenOnboardingKey, true);
    } catch (_) {}
  }

  List<Recipe> recipes = [
    Recipe(
      id: '11111111-1111-1111-1111-111111111111',
      name: 'Cá hồi sốt mật ong',
      category: 'Bữa tối',
      minutes: 25,
      difficulty: 'Dễ',
      cost: 68000,
      servings: 2,
      rating: 4.9,
      description: 'Cá hồi áp chảo vàng nhẹ, phủ sốt mật ong thơm dịu, ăn kèm rau xanh và cơm nóng.',
      imageUrl: 'assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg',
      ingredients: [
        RecipeIngredient('Cá hồi fillet', 300, 'g'),
        RecipeIngredient('Mật ong nguyên chất', 2, 'muỗng canh'),
        RecipeIngredient('Tỏi băm', 2, 'tép'),
        RecipeIngredient('Chanh vàng', 0.5, 'quả'),
        RecipeIngredient('Rau bina hoặc xà lách', 100, 'g'),
      ],
      steps: [
        'Sơ chế cá hồi: Rửa sạch cá hồi, thấm thật khô hai mặt và ướp nhẹ muối tiêu.',
        'Pha sốt mật ong, nước cốt chanh, nước tương và tỏi băm thành hỗn hợp sánh mịn.',
        'Áp chảo cá hồi lửa vừa 3-4 phút mặt da giòn vàng, lật mặt còn lại nấu thêm 2 phút.',
        'Rưới nước sốt vào chảo, rim nhỏ lửa 1-2 phút cho sốt sánh áo đều cá.',
        'Trình bày ra đĩa cùng rau xanh và thưởng thức khi còn nóng hổi.',
      ],
    ),
    Recipe(
      id: '22222222-2222-2222-2222-222222222222',
      name: 'Bún gà trộn thanh mát',
      category: 'Bữa trưa',
      minutes: 20,
      difficulty: 'Dễ',
      cost: 42000,
      servings: 2,
      rating: 4.7,
      description: 'Món trộn thanh nhẹ giải nhiệt với thịt gà xé mềm ngọt, dưa leo giòn mát và nước mắm chua ngọt.',
      imageUrl: 'assets/images/recipes/real_bun_ga_tron.jpg',
      ingredients: [
        RecipeIngredient('Ức gà tươi', 250, 'g'),
        RecipeIngredient('Bún tươi', 300, 'g'),
        RecipeIngredient('Dưa leo', 1, 'quả'),
        RecipeIngredient('Rau thơm các loại', 50, 'g'),
        RecipeIngredient('Đậu phộng rang', 20, 'g'),
      ],
      steps: [
        'Luộc ức gà chín cùng vài lát gừng, ngâm nước lạnh rồi xé sợi vừa ăn.',
        'Sơ chế dưa leo thái lát mỏng, rau thơm nhặt sạch để ráo.',
        'Pha nước mắm chua ngọt tỏi ớt vừa miệng.',
        'Trình bày bún vào tô, xếp gà, dưa leo, rau thơm, rắc đậu phộng và rưới nước sốt.',
      ],
    ),
    Recipe(
      id: '33333333-3333-3333-3333-333333333333',
      name: 'Canh bí xanh nấu tôm',
      category: 'Bữa tối',
      minutes: 18,
      difficulty: 'Rất dễ',
      cost: 35000,
      servings: 3,
      rating: 4.8,
      description: 'Canh bí xanh nấu tôm ngọt thanh tự nhiên, thanh nhiệt cơ thể, phù hợp mọi lứa tuổi trong gia đình.',
      imageUrl: 'assets/images/recipes/real_canh_bi_xanh.jpg',
      ingredients: [
        RecipeIngredient('Bí xanh', 400, 'g'),
        RecipeIngredient('Tôm thẻ tươi', 150, 'g'),
        RecipeIngredient('Hành lá & ngò gai', 20, 'g'),
      ],
      steps: [
        'Sơ chế cắt thái bí xanh lát mỏng. Tôm bóc vỏ, rút chỉ lưng giã giập nhẹ.',
        'Phi thơm hành tím, xào nhanh tôm săn lại và dậy mùi thơm.',
        'Đổ 700ml nước đun sôi, nấu bí xanh chín tới trong 4 phút.',
        'Nêm gia vị vừa miệng, tắt bếp rắc hành lá tiêu xay và trình bày ra tô.',
      ],
    ),
    Recipe(
      id: '44444444-4444-4444-4444-444444444444',
      name: 'Salad bơ trứng lòng đào',
      category: 'Món chay',
      minutes: 12,
      difficulty: 'Rất dễ',
      cost: 39000,
      servings: 1,
      rating: 4.9,
      description: 'Salad tươi mát với bơ sáp béo bùi, trứng gà luộc lòng đào mềm ngậy và sốt chanh mật ong.',
      imageUrl: 'assets/images/recipes/salad_bo_trung.jpg',
      ingredients: [
        RecipeIngredient('Bơ sáp chín', 1, 'quả'),
        RecipeIngredient('Trứng gà', 1, 'quả'),
        RecipeIngredient('Xà lách Romaine', 100, 'g'),
        RecipeIngredient('Cà chua bi', 5, 'quả'),
      ],
      steps: [
        'Luộc trứng gà trong nước sôi 6 phút 30 giây rồi ngâm nước đá bóc vỏ.',
        'Cắt thái rau xà lách, bơ sáp cắt miếng vuông, cà chua bi bổ đôi.',
        'Pha sốt dầu giấm chanh mật ong cùng muối tiêu.',
        'Trình bày rau củ ra đĩa, đặt trứng bổ đôi ở giữa và rưới sốt trước khi ăn.',
      ],
    ),
    ...buildSampleRecipeCatalog(),
  ];

  List<FridgeItem> fridgeItems = [
    FridgeItem(id: 'i1', name: 'Cà chua bi', quantity: 4, unit: 'quả', expiry: DateTime.now().add(const Duration(days: 5)), category: 'Rau củ', addedDate: DateTime.now().subtract(const Duration(days: 1))),
    FridgeItem(id: 'i2', name: 'Trứng gà tươi', quantity: 6, unit: 'quả', expiry: DateTime.now().add(const Duration(days: 2)), category: 'Thực phẩm', addedDate: DateTime.now().subtract(const Duration(days: 2))),
    FridgeItem(id: 'i3', name: 'Cải thìa', quantity: 300, unit: 'g', expiry: DateTime.now().add(const Duration(days: 1)), category: 'Rau củ', addedDate: DateTime.now().subtract(const Duration(days: 3))),
    FridgeItem(id: 'i4', name: 'Sữa tươi', quantity: 1, unit: 'hộp', expiry: DateTime.now().add(const Duration(days: 7)), category: 'Sữa', addedDate: DateTime.now()),
  ];

  List<ShoppingItem> shoppingItems = [
    ShoppingItem(id: 's1', name: 'Thịt gà tươi', amount: 500, unit: 'g', price: 65000),
    ShoppingItem(id: 's2', name: 'Cá hồi fillet', amount: 300, unit: 'g', price: 118000),
    ShoppingItem(id: 's3', name: 'Gia vị sốt mật ong', amount: 1, unit: 'gói', price: 12000, actualPrice: 12000, bought: true),
    ShoppingItem(id: 's4', name: 'Sữa tươi tiệt trùng', amount: 1, unit: 'hộp', price: 32000),
  ];

  List<CommunityPost> posts = [
    CommunityPost(
      id: 'p1',
      authorId: 'demo-user-me',
      author: 'Minh Anh',
      authorUsername: 'chef_minhanh',
      authorAvatarUrl: 'assets/images/avatars/chef_minh_anh.jpg',
      authorRole: 'CHEF',
      authorSpecialty: 'Món Việt truyền thống',
      authorRoleBadge: 'Đầu bếp món Việt',
      authorIsDemo: true,
      title: 'Cá hồi sốt mật ong áp chảo béo vừa đủ',
      text: 'Hôm nay mình thử làm món cá hồi sốt mật ong theo công thức của SmartCook. Sốt ngọt dịu sánh mượt, ăn cùng rau xanh rất hợp!',
      dishName: 'Cá hồi sốt mật ong',
      imageUrl: 'assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg',
      isOwner: true,
      likes: 24,
      comments: 1,
      commentsList: [
        PostComment(
          id: 'c1',
          author: 'Trần Hoàng Nam',
          content: 'Món này nhìn ngon mắt quá, màu sắc rất hài hòa!',
          timeAgo: '10 phút trước',
        ),
      ],
    ),
    CommunityPost(
      id: 'p2',
      authorId: '10000000-0000-4000-a000-000000000005',
      author: 'Võ Ngọc Linh',
      authorUsername: 'ngoclinh_chay',
      authorAvatarUrl: 'assets/images/avatars/chef_ngoc_linh.jpg',
      authorRole: 'CHEF',
      authorSpecialty: 'Ẩm thực chay',
      authorRoleBadge: 'Đầu bếp món chay',
      authorIsDemo: true,
      title: 'Bún gà trộn thanh mát phiên bản dễ nấu',
      text: 'Một bữa cơm trưa nhanh gọn chỉ với thịt gà và dưa leo còn trong tủ lạnh. Đừng quên tận dụng thực phẩm sắp đến hạn nhé!',
      dishName: 'Bún gà trộn thanh mát',
      imageUrl: 'assets/images/recipes/real_bun_ga_tron.jpg',
      likes: 18,
      comments: 0,
    ),
  ];

  List<AppNotification> notifications = [
    AppNotification(
      id: 'n1',
      title: 'Cảnh báo hạn sử dụng',
      content: 'Cải thìa trong tủ lạnh sẽ hết hạn vào ngày mai. Hãy ưu tiên dùng ngay!',
      type: 'fridge',
    ),
    AppNotification(
      id: 'n2',
      title: 'Gợi ý món tối nay',
      content: 'Tủ lạnh bạn đang có cá hồi và mật ong. Món "Cá hồi sốt mật ong" là lựa chọn tuyệt vời hôm nay!',
      type: 'suggestion',
    ),
    AppNotification(
      id: 'n3',
      title: 'Tương tác cộng đồng',
      content: 'Bếp nhà Linh và 12 người khác đã thả tim bài viết của bạn.',
      type: 'community',
    ),
  ];

  int servings = 2;
  int weeklyBudget = 500000;
  int? mealPlanDailyBudget;
  String mealPlanLabel = 'Tuần này';
  String mealPlanScope = 'week';
  List<Recipe> plannedRecipes = [];
  MealPlanResult? mealPlan;
  MealPlanResult? draftMealPlan;
  bool mealPlanLoading = false;
  bool mealPlanDraftLoading = false;
  String? mealPlanDraftError;
  bool _savingMealPlan = false;
  DateTime selectedWeekMonday = mondayOfDate(DateTime.now());
  final Map<String, MealPlanResult> _weeklyMealPlans = {};
  int? mealPlanMaxMinutes = 30;
  bool mealPlanPreferFridge = true;
  bool mealPlanApplyFamilyFilter = true;
  bool mealPlanBudgetSaver = false;

  static DateTime mondayOfDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return normalized.subtract(Duration(days: normalized.weekday - DateTime.monday));
  }

  static String isoDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  // Cá nhân hóa ăn uống & hồ sơ thành viên gia đình (Mục 3)
  DietaryPreferences dietaryPreferences = DietaryPreferences();
  List<FamilyMemberProfile> familyMembers = [];

  // Hồ sơ sức khỏe, BMI & mục tiêu dinh dưỡng đồng bộ toàn app
  HealthProfileData? healthProfile;
  BmiEvaluation? healthBmi;
  List<WeightHistoryEntry> weightHistory = [];
  DailyNutritionGoal? dailyNutritionGoal;

  int get familyServingCount => familyMembers.isEmpty ? servings : familyMembers.length;

  static Set<String> _mapHealthDiets(List<String> modes) {
    final mapped = <String>{};
    for (final d in modes) {
      switch (d) {
        case 'an_chay':
          mapped.add(DietaryMatcher.dietVegetarian);
        case 'it_chat_beo':
          mapped.add(DietaryMatcher.dietLowOil);
        case 'it_duong':
          mapped.add(DietaryMatcher.dietLowSugar);
        case 'giau_protein':
          mapped.add(DietaryMatcher.dietHighProtein);
      }
    }
    return mapped;
  }

  Set<String> get allFamilyAllergies => {
        ...dietaryPreferences.allergies,
        if (healthProfile != null) ...healthProfile!.allergies,
        for (final m in familyMembers) ...m.allergies,
      };

  Set<String> get allFamilyDislikes => {
        ...dietaryPreferences.dislikes,
        if (healthProfile != null) ...healthProfile!.dislikes,
        for (final m in familyMembers) ...m.dislikes,
      };

  Set<String> get allFamilyExcludedIngredients => {
        ...allFamilyAllergies,
        ...allFamilyDislikes,
      };

  Set<String> get allFamilySpecialAudiences => {
        if (healthProfile != null && healthProfile!.pregnantOrMedicalCondition)
          DietaryMatcher.audiencePregnant,
        if (healthProfile != null && healthProfile!.age < 18)
          DietaryMatcher.audienceChildren,
        for (final m in familyMembers)
          if (m.groupType != DietaryMatcher.audienceAdult) m.groupType,
      };

  Set<String> get allFamilyDiets => {
        ...dietaryPreferences.diets,
        if (healthProfile != null) ..._mapHealthDiets(healthProfile!.dietModes),
        for (final m in familyMembers) ...m.diets,
      };

  bool get hasFamilyPersonalization =>
      familyMembers.isNotEmpty ||
      dietaryPreferences.likes.isNotEmpty ||
      dietaryPreferences.diets.isNotEmpty ||
      dietaryPreferences.allergies.isNotEmpty ||
      dietaryPreferences.dislikes.isNotEmpty ||
      (healthProfile != null &&
          (healthProfile!.allergies.isNotEmpty ||
              healthProfile!.dislikes.isNotEmpty ||
              healthProfile!.pregnantOrMedicalCondition ||
              healthProfile!.age < 18 ||
              healthProfile!.dietModes.any((d) => d != 'can_bang')));

  List<String> recipeAllergyConflicts(Recipe r) =>
      DietaryMatcher.findConflictingTerms(r, allFamilyAllergies);

  List<String> recipeDislikeConflicts(Recipe r) =>
      DietaryMatcher.findConflictingTerms(r, allFamilyDislikes);

  bool recipeFitsFamily(Recipe r) => DietaryMatcher.matchesFamilyProfile(
        r,
        requiredAudiences: allFamilySpecialAudiences,
        requiredDiets: allFamilyDiets,
        excludedTerms: allFamilyExcludedIngredients,
      );

  Future<void> _loadDemoPersonalizationFromPrefs(SharedPreferences prefs) async {
    if (api.isConfigured) return;
    final raw = prefs.getString(_prefPersonalizationKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['preferences'] is Map<String, dynamic>) {
        dietaryPreferences = DietaryPreferences.fromJson(map['preferences'] as Map<String, dynamic>);
      }
      if (map['members'] is List) {
        familyMembers = (map['members'] as List)
            .whereType<Map<String, dynamic>>()
            .map(FamilyMemberProfile.fromJson)
            .toList();
      }
    } catch (_) {}
  }

  Future<void> _persistDemoPersonalization() async {
    if (api.isConfigured) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefPersonalizationKey,
        jsonEncode({
          'preferences': dietaryPreferences.toJson(),
          'members': familyMembers.map((m) => m.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  Future<void> refreshPersonalization() async {
    if (!api.isConfigured) return;
    try {
      final res = await api.getPersonalizationOverview();
      if (res['preferences'] is Map<String, dynamic>) {
        dietaryPreferences = DietaryPreferences.fromJson(res['preferences'] as Map<String, dynamic>);
      }
      final rawMembers = res['members'] as List<dynamic>? ?? [];
      familyMembers = rawMembers
          .whereType<Map<String, dynamic>>()
          .map(FamilyMemberProfile.fromJson)
          .toList();
      if (familyMembers.isNotEmpty) {
        servings = familyMembers.length;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<String> saveDietaryPreferences({
    required List<String> likes,
    required List<String> diets,
    required List<String> allergies,
    required List<String> dislikes,
    required bool autoApplyFamilyFilter,
  }) async {
    final next = DietaryPreferences(
      likes: likes,
      diets: diets,
      allergies: allergies,
      dislikes: dislikes,
      autoApplyFamilyFilter: autoApplyFamilyFilter,
    );
    if (api.isConfigured) {
      final res = await api.updateDietaryPreferences(next.toJson());
      if (res['preferences'] is Map<String, dynamic>) {
        dietaryPreferences = DietaryPreferences.fromJson(res['preferences'] as Map<String, dynamic>);
      } else {
        dietaryPreferences = next;
      }
      await refreshHealthAndNutrition();
      notifyListeners();
      return (res['message'] ?? 'Đã lưu thiết lập sở thích ăn uống và dị ứng!').toString();
    }
    dietaryPreferences = next;
    await _persistDemoPersonalization();
    notifyListeners();
    return 'Đã lưu thiết lập sở thích ăn uống và dị ứng!';
  }

  Future<String> addFamilyMember({
    required String name,
    required String groupType,
    int? age,
    List<String> diets = const [],
    List<String> allergies = const [],
    List<String> dislikes = const [],
    String note = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw Exception('Vui lòng nhập tên thành viên.');
    }
    final payload = {
      'name': cleanName,
      'groupType': groupType,
      'age': age,
      'diets': diets,
      'allergies': allergies,
      'dislikes': dislikes,
      'note': note.trim(),
    };
    if (api.isConfigured) {
      final res = await api.createFamilyMember(payload);
      if (res['member'] is Map<String, dynamic>) {
        familyMembers.add(FamilyMemberProfile.fromJson(res['member'] as Map<String, dynamic>));
        servings = familyMembers.length;
      }
      notifyListeners();
      return (res['message'] ?? 'Đã thêm hồ sơ thành viên "$cleanName".').toString();
    }
    familyMembers.add(
      FamilyMemberProfile(
        id: 'member-${DateTime.now().microsecondsSinceEpoch}',
        name: cleanName,
        groupType: groupType,
        age: age,
        diets: diets,
        allergies: allergies,
        dislikes: dislikes,
        note: note.trim(),
      ),
    );
    servings = familyMembers.length;
    await _persistDemoPersonalization();
    notifyListeners();
    return 'Đã thêm hồ sơ thành viên "$cleanName".';
  }

  Future<String> updateFamilyMember(
    String memberId, {
    required String name,
    required String groupType,
    int? age,
    List<String> diets = const [],
    List<String> allergies = const [],
    List<String> dislikes = const [],
    String note = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw Exception('Vui lòng nhập tên thành viên.');
    }
    final payload = {
      'name': cleanName,
      'groupType': groupType,
      'age': age,
      'diets': diets,
      'allergies': allergies,
      'dislikes': dislikes,
      'note': note.trim(),
    };
    if (api.isConfigured) {
      final res = await api.updateFamilyMember(memberId, payload);
      if (res['member'] is Map<String, dynamic>) {
        final updated = FamilyMemberProfile.fromJson(res['member'] as Map<String, dynamic>);
        final idx = familyMembers.indexWhere((m) => m.id == memberId);
        if (idx != -1) familyMembers[idx] = updated;
      }
      notifyListeners();
      return (res['message'] ?? 'Đã cập nhật hồ sơ thành viên "$cleanName".').toString();
    }
    final idx = familyMembers.indexWhere((m) => m.id == memberId);
    if (idx != -1) {
      familyMembers[idx] = FamilyMemberProfile(
        id: memberId,
        name: cleanName,
        groupType: groupType,
        age: age,
        diets: diets,
        allergies: allergies,
        dislikes: dislikes,
        note: note.trim(),
      );
    }
    await _persistDemoPersonalization();
    notifyListeners();
    return 'Đã cập nhật hồ sơ thành viên "$cleanName".';
  }

  Future<String> deleteFamilyMember(String memberId) async {
    if (api.isConfigured) {
      await api.deleteFamilyMember(memberId);
    }
    familyMembers.removeWhere((m) => m.id == memberId);
    if (familyMembers.isNotEmpty) {
      servings = familyMembers.length;
    }
    await _persistDemoPersonalization();
    notifyListeners();
    return 'Đã xóa hồ sơ thành viên.';
  }

  bool isAvailablePantryStaple(String ingredientName) {
    final norm = KitchenFormatter.removeDiacritics(ingredientName).trim();
    if (norm.isEmpty) return false;
    return pantryStaples.any(
      (s) => s.inStock && KitchenFormatter.namesOverlap(s.name, ingredientName),
    );
  }

  Set<String> get availableStapleNames =>
      pantryStaples.where((s) => s.inStock).map((s) => s.name).toSet();

  LearnedIngredientPrice? findLearnedPrice(String ingredientName) {
    for (final lp in learnedPrices) {
      if (KitchenFormatter.namesOverlap(lp.name, ingredientName)) {
        return lp;
      }
    }
    return null;
  }

  int estimateLearnedPriceVnd(
    String ingredientName, {
    double amount = 1.0,
    String unit = 'phần',
  }) {
    final lp = findLearnedPrice(ingredientName);
    if (lp == null || lp.avgUnitPriceVnd <= 0) return 0;
    final normIn = unit.toLowerCase().trim();
    final normRef = lp.unit.toLowerCase().trim();
    double factor = amount > 0 ? amount : 1.0;
    if ((normRef == 'kg' && normIn == 'g') || (normRef == 'l' && normIn == 'ml') || (normRef == 'lít' && normIn == 'ml')) {
      factor = amount / 1000.0;
    } else if ((normRef == 'g' && normIn == 'kg') || (normRef == 'ml' && (normIn == 'l' || normIn == 'lít'))) {
      factor = amount * 1000.0;
    } else if (normRef != normIn) {
      return lp.latestUnitPriceVnd;
    }
    final est = (lp.avgUnitPriceVnd * factor).round();
    return est.clamp(1000, 5000000);
  }

  Future<void> refreshPantryStaples() async {
    if (!api.isConfigured || !isLoggedIn) return;
    try {
      final raw = await kitchenApi.getPantryStaples();
      if (raw.isNotEmpty) {
        pantryStaples = raw.map(PantryStaple.fromJson).toList();
        await _offlineSync.savePantryStaplesSnapshot(pantryStaples);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> refreshLearnedPrices() async {
    if (!api.isConfigured || !isLoggedIn) return;
    try {
      final raw = await kitchenApi.getLearnedPrices();
      learnedPrices = raw.map(LearnedIngredientPrice.fromJson).toList();
      await _offlineSync.saveLearnedPricesSnapshot(learnedPrices);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> togglePantryStaple(PantryStaple staple, {bool? inStock}) async {
    final nextVal = inStock ?? !staple.inStock;
    staple.inStock = nextVal;
    notifyListeners();
    await _offlineSync.savePantryStaplesSnapshot(pantryStaples);
    if (api.isConfigured && isLoggedIn) {
      try {
        final isUuid = RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(staple.id);
        final res = await kitchenApi.toggleOrAddPantryStaple(
          id: isUuid ? staple.id : null,
          name: staple.name,
          inStock: nextVal,
          unit: staple.unit,
          defaultPriceVnd: staple.defaultPriceVnd,
        );
        if (res['staples'] is List) {
          pantryStaples = (res['staples'] as List)
              .whereType<Map>()
              .map((e) => PantryStaple.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          await _offlineSync.savePantryStaplesSnapshot(pantryStaples);
          notifyListeners();
        }
      } catch (_) {}
    }
  }

  Future<void> addCustomPantryStaple(
    String name, {
    String unit = 'chai',
    int priceVnd = 20000,
  }) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final existingIdx = pantryStaples.indexWhere(
      (s) => KitchenFormatter.namesOverlap(s.name, clean),
    );
    if (existingIdx >= 0) {
      await togglePantryStaple(pantryStaples[existingIdx], inStock: true);
      return;
    }
    final local = PantryStaple(
      id: 'st-${DateTime.now().microsecondsSinceEpoch}',
      name: clean,
      unit: unit,
      defaultPriceVnd: priceVnd,
      inStock: true,
    );
    pantryStaples.add(local);
    notifyListeners();
    await _offlineSync.savePantryStaplesSnapshot(pantryStaples);
    if (api.isConfigured && isLoggedIn) {
      try {
        final res = await kitchenApi.toggleOrAddPantryStaple(
          name: clean,
          inStock: true,
          unit: unit,
          defaultPriceVnd: priceVnd,
        );
        if (res['staples'] is List) {
          pantryStaples = (res['staples'] as List)
              .whereType<Map>()
              .map((e) => PantryStaple.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          await _offlineSync.savePantryStaplesSnapshot(pantryStaples);
          notifyListeners();
        }
      } catch (_) {}
    }
  }

  Future<String> markPantryStapleOut(PantryStaple staple) async {
    staple.inStock = false;
    await _offlineSync.savePantryStaplesSnapshot(pantryStaples);
    if (api.isConfigured && isLoggedIn) {
      final isUuid = RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(staple.id);
      if (isUuid) {
        try {
          final res = await kitchenApi.markPantryStapleOut(staple.id);
          if (res['staples'] is List) {
            pantryStaples = (res['staples'] as List)
                .whereType<Map>()
                .map((e) => PantryStaple.fromJson(Map<String, dynamic>.from(e)))
                .toList();
            await _offlineSync.savePantryStaplesSnapshot(pantryStaples);
          }
          final remoteShopping = await api.getShoppingItems();
          shoppingItems = remoteShopping
              .map((s) => ShoppingItem.fromJson(s as Map<String, dynamic>))
              .toList();
          await _offlineSync.saveShoppingSnapshot(shoppingItems);
          notifyListeners();
          unawaited(_syncAndroidHomeWidget());
          return res['message']?.toString() ??
              'Đã đánh dấu hết "${staple.name}" và thêm vào Đi chợ!';
        } catch (_) {}
      }
    }

    final estPrice = estimateLearnedPriceVnd(staple.name, unit: staple.unit);
    await addShoppingItem(
      staple.name,
      1.0,
      staple.unit,
      estPrice > 0 ? estPrice : staple.defaultPriceVnd,
      sourceNote: 'Tủ gia vị nền báo vừa hết',
    );
    notifyListeners();
    return 'Đã đánh dấu hết "${staple.name}" và thêm vào Danh sách đi chợ!';
  }

  Future<void> _syncAndroidHomeWidget() async {
    if (kIsWeb) return;
    final todayIdx = (DateTime.now().weekday - 1).clamp(0, 6);
    final todayMeals = (mealPlan != null && todayIdx < mealPlan!.days.length)
        ? mealPlan!.days[todayIdx]
        : const <PlannedMeal>[];
    final String headline;
    final String subline;
    if (todayMeals.isNotEmpty) {
      headline = todayMeals.map((m) => m.recipe.name).take(2).join(' • ');
      subline = '${todayMeals.length} món hôm nay • ${mealPlan!.members} người';
    } else if (recipes.isNotEmpty) {
      headline = 'Gợi ý: ${recipes.first.name}';
      subline = 'Mở SmartCook để lập thực đơn 7 ngày';
    } else {
      headline = 'Mở SmartCook xem thực đơn hôm nay';
      subline = 'Sáng • Trưa • Tối cá nhân hóa';
    }

    final expiringItems = fridgeItems
        .where((f) => f.daysLeft >= 0 && f.daysLeft <= 2)
        .toList();
    final expiringPreview = expiringItems.isEmpty
        ? 'Tất cả nguyên liệu đang còn hạn tốt'
        : expiringItems.take(3).map((e) => e.name).join(', ');
    final pendingShop = shoppingItems.where((s) => !s.bought).length;

    await smartCookKitchenPlatform.updateHomeWidget(
      mealHeadline: headline,
      mealSubline: subline,
      expiringCount: expiringItems.length,
      expiringPreview: expiringPreview,
      shoppingPendingCount: pendingShop,
    );
  }

  Future<int> addScaledMissingIngredientsToShopping(
    Recipe recipe,
    int targetServings, {
    Set<String> alreadyHaveNames = const {},
    Set<String>? onlyBuyNames,
    Map<int, double>? customAmounts,
    bool unknownPrices = false,
    bool excludePantryStaples = false,
  }) async {
    final safeServings = targetServings.clamp(1, 30);
    final prices = unknownPrices
        ? List<int>.filled(recipe.ingredients.length, 0)
        : KitchenFormatter.distributeRecipeIngredientPrices(recipe, safeServings);
    final note = 'Món: ${recipe.name} ($safeServings người)';
    final haveNorm = alreadyHaveNames.map((e) => e.toLowerCase().trim()).toSet();
    final buyNorm = onlyBuyNames?.map((e) => e.toLowerCase().trim()).toSet();
    int added = 0;

    for (int idx = 0; idx < recipe.ingredients.length; idx++) {
      final ing = recipe.ingredients[idx];
      final ingLower = ing.name.toLowerCase().trim();

      if (buyNorm != null) {
        if (!buyNorm.contains(ingLower)) continue;
      } else {
        if (haveNorm.contains(ingLower)) continue;
        if (excludePantryStaples && isAvailablePantryStaple(ing.name)) continue;
        final inFridge = fridgeItems.any(
          (f) => !f.isExpired && KitchenFormatter.namesOverlap(f.name, ing.name),
        );
        if (inFridge) continue;
        final alreadyQueued = shoppingItems.any(
          (s) =>
              !s.bought &&
              s.name.toLowerCase().trim() == ingLower &&
              (s.sourceNote ?? '') == note,
        );
        if (alreadyQueued) continue;
      }

      final rawAmount = customAmounts?[idx] ?? ing.amountForServings(safeServings, recipe.servings);
      final snapped = KitchenFormatter.snapPracticalQuantity(
        rawAmount,
        ing.unit,
        ingredientName: ing.name,
      );
      final learned = unknownPrices
          ? 0
          : estimateLearnedPriceVnd(ing.name, amount: snapped.amount, unit: snapped.unit);
      final fallbackPrice = idx < prices.length ? prices[idx] : 0;
      final itemPrice = learned > 0 ? learned : fallbackPrice;
      await addShoppingItem(
        ing.name,
        double.parse(snapped.amount.toStringAsFixed(2)),
        snapped.unit,
        itemPrice,
        sourceNote: note,
      );
      added++;
    }
    return added;
  }

  List<RecipeCollection> recipeCollections = [
    RecipeCollection(
      id: 'col-default',
      name: 'Món ngon của tôi',
      description: 'Bộ sưu tập công thức yêu thích của bạn.',
      recipeIds: ['11111111-1111-1111-1111-111111111111'],
    ),
  ];
  final Map<String, List<RecipeReview>> _recipeReviews = {};

  int get unreadNotificationsCount => notifications.where((n) => !n.read).length;
  int get shoppingTotal => shoppingItems
      .where((e) => !e.bought)
      .fold(0, (sum, item) => sum + (item.actualPrice ?? item.price));
  int get boughtTotal => shoppingItems.where((e) => e.bought).fold(0, (sum, item) => sum + (item.actualPrice ?? item.price));
  int get expiringCount => fridgeItems.where((e) => e.daysLeft <= 2 && e.daysLeft >= 0).length;
  int get expiredCount => fridgeItems.where((e) => e.daysLeft < 0).length;

  Future<bool> login(String value, String password) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      final trimmed = value.trim();
      if (api.isConfigured) {
        final result = await api.login(trimmed, password);
        final user = result['user'] as Map<String, dynamic>? ?? {};
        currentUserId = user['id']?.toString();
        displayName = (user['fullName'] ?? 'Bạn').toString();
        email = (user['email'] ?? '').toString();
        phoneNumber = user['phoneNumber']?.toString();
        phoneVerified = user['phoneVerified'] == true;
        final loginAvatar = ApiService.resolveServerMediaUrl(
          user['avatarUrl']?.toString(),
          baseUrl: api.baseUrl,
        );
        if (currentUserId != null && currentUserId!.isNotEmpty) {
          myProfile = UserProfile(
            id: currentUserId!,
            fullName: displayName,
            avatarUrl: loginAvatar,
            email: email,
            phoneNumber: phoneNumber,
            phoneVerified: phoneVerified,
            isOwner: true,
          );
        }
        isLoggedIn = true;
        hasSeenOnboarding = true;
        await _persistHasSeenOnboarding();
        await _persistAuthSession();
        await syncAllFromServer();
        await syncThemeFromServer();
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 450));
        final validEmail = trimmed.contains('@');
        final validPhone = isValidVietnamesePhone(trimmed);
        if ((!validEmail && !validPhone) || password.length < 6) {
          throw Exception('Vui lòng nhập email hoặc số điện thoại hợp lệ và mật khẩu ít nhất 6 ký tự.');
        }
        currentUserId = 'demo-user-me';
        // Giữ lại tên đã đổi nếu đang có khóa đổi tên 7 ngày trong SharedPreferences
        try {
          final prefs = await SharedPreferences.getInstance();
          if (!api.isConfigured || !isLoggedIn) {
        await _loadDemoProfileFromPrefs(prefs);
      }
        } catch (_) {}
        if (myProfile == null) {
          if (validEmail) {
            email = trimmed;
            displayName = trimmed.split('@').first.isEmpty ? 'Minh Anh' : trimmed.split('@').first;
            displayName = displayName[0].toUpperCase() + displayName.substring(1);
          } else {
            phoneNumber = normalizeVietnamesePhone(trimmed);
            phoneVerified = true;
            email = '$phoneNumber@smartcook.local';
            displayName = 'Đầu bếp ${phoneNumber!.substring(phoneNumber!.length - 4)}';
          }
          myProfile = effectiveMyProfile;
          await _persistDemoProfile();
        } else {
          email = validEmail ? trimmed : (myProfile!.email ?? email);
          displayName = myProfile!.fullName;
        }
      }
      isLoggedIn = true;
      hasSeenOnboarding = true;
      unawaited(_persistHasSeenOnboarding());
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Đăng ký nhanh giữ tương thích ngược cho caller cũ.
  Future<bool> register(String name, String value, String password) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      if (api.isConfigured) {
        final result = await api.register(name.trim(), value.trim(), password);
        final user = result['user'] as Map<String, dynamic>? ?? {};
        currentUserId = user['id']?.toString();
        displayName = (user['fullName'] ?? name).toString();
        email = value.trim();
        isLoggedIn = true;
        hasSeenOnboarding = true;
        await _persistHasSeenOnboarding();
        await _persistAuthSession();
        await syncAllFromServer();
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        if (name.trim().length < 2 || !value.contains('@') || password.length < 8) {
          throw Exception('Kiểm tra họ tên, email và mật khẩu (tối thiểu 8 ký tự).');
        }
        displayName = name.trim();
        email = value.trim();
      }
      isLoggedIn = true;
      hasSeenOnboarding = true;
      unawaited(_persistHasSeenOnboarding());
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Bước 1 của luồng đăng ký mới: gửi mã xác thực SMS OTP qua Spring Boot Backend.
  Future<Map<String, dynamic>> requestPhoneRegistrationOtp({
    required String fullName,
    required String phone,
    required String password,
    String? emailValue,
  }) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      if (!api.isConfigured) {
        throw Exception(
          'Chế độ Demo chưa kết nối máy chủ Spring Boot. Để gửi SMS OTP thực tế tới số điện thoại, vui lòng chạy Backend với API_BASE_URL và cấu hình nhà cung cấp SMS.',
        );
      }
      return await api.requestRegistrationOtp(
        fullName: fullName.trim(),
        phone: normalizeVietnamesePhone(phone),
        password: password,
        email: emailValue,
      );
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Bước 2 của luồng đăng ký mới: kiểm tra OTP và kích hoạt tài khoản.
  /// Không tự động đăng nhập; trả kết quả để điều hướng về màn hình Đăng nhập.
  Future<String> verifyPhoneRegistrationOtp({
    required String fullName,
    required String phone,
    required String password,
    required String otp,
    String? emailValue,
  }) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      if (!api.isConfigured) {
        throw Exception('Không thể xác thực OTP khi chưa kết nối Backend Spring Boot.');
      }
      final res = await api.verifyRegistrationOtp(
        fullName: fullName.trim(),
        phone: normalizeVietnamesePhone(phone),
        password: password,
        otp: otp.trim(),
        email: emailValue,
      );
      return (res['message'] ?? 'Đăng ký thành công. Vui lòng đăng nhập lại.').toString();
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Bước 1 của luồng Quên mật khẩu: gửi mã SMS OTP tới số điện thoại gắn với tài khoản.
  Future<Map<String, dynamic>> requestPasswordResetOtp(String rawIdentifier) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      if (!api.isConfigured) {
        throw Exception(
          'Chế độ Demo chưa kết nối máy chủ Spring Boot. Vui lòng chạy Backend với API_BASE_URL để khôi phục mật khẩu qua SMS OTP.',
        );
      }
      final trimmed = rawIdentifier.trim();
      final normalized = trimmed.contains('@') ? trimmed.toLowerCase() : normalizeVietnamesePhone(trimmed);
      return await api.requestForgotPasswordOtp(normalized);
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Bước 2 của luồng Quên mật khẩu: xác thực SMS OTP và cập nhật mật khẩu mới.
  Future<String> resetPasswordWithOtp({
    required String identifier,
    required String otp,
    required String newPassword,
  }) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      if (!api.isConfigured) {
        throw Exception('Không thể đặt lại mật khẩu khi chưa kết nối Backend Spring Boot.');
      }
      final trimmed = identifier.trim();
      final normalized = trimmed.contains('@') ? trimmed.toLowerCase() : normalizeVietnamesePhone(trimmed);
      final res = await api.resetPasswordWithOtp(
        identifier: normalized,
        otp: otp.trim(),
        newPassword: newPassword,
      );
      return (res['message'] ?? 'Đặt lại mật khẩu thành công. Vui lòng đăng nhập lại.').toString();
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Đổi mật khẩu khi người dùng đã đăng nhập trong Cài đặt.
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (currentPassword.isEmpty) {
      throw Exception('Vui lòng nhập mật khẩu hiện tại.');
    }
    if (newPassword.length < 8) {
      throw Exception('Mật khẩu mới phải có tối thiểu 8 ký tự.');
    }
    if (currentPassword == newPassword) {
      throw Exception('Mật khẩu mới phải khác mật khẩu hiện tại.');
    }
    if (api.isConfigured) {
      final res = await api.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return (res['message'] ?? 'Đổi mật khẩu thành công!').toString();
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return 'Đã mô phỏng đổi mật khẩu trong chế độ Demo.';
  }

  Future<void> logout() async {
    await api.logout();
    isLoggedIn = false;
    selectedTab = 0;
    currentUserId = null;
    myProfile = null;
    _remoteBookmarkedPosts = [];
    dietaryPreferences = DietaryPreferences();
    familyMembers = [];
    healthProfile = null;
    healthBmi = null;
    weightHistory = [];
    dailyNutritionGoal = null;
    NutritionApi.resetDemoCache();
    SmartCookMediaCache.clear();
    mealPlan = null;
    draftMealPlan = null;
    mealPlanDraftError = null;
    mealPlanLoading = false;
    mealPlanDraftLoading = false;
    _weeklyMealPlans.clear();
    selectedWeekMonday = mondayOfDate(DateTime.now());
    plannedRecipes = [];
    learningOverview = null;
    isVip = false;
    vipExpiresAt = null;
    unlockedThemeKeys.clear();
    _completedRecipeIds.clear();
    _reviewedRecipeIds.clear();
    _expAwardedSavedIds.clear();
    userExp = 0;
    completedRecipesCount = 0;
    streakDays = 0;
    lastCheckInDate = null;
    quizBestScore = 0;
    earnedBadgesCount = 0;
    reviewedRecipesCount = 0;
    completedChallengesCount = 0;
    if (seasonalTheme.requiresUnlock) {
      seasonalTheme = SmartCookSeason.classic;
    }
    try {
      _familySyncDebounce?.cancel();
      _familySyncClient?.stop();
      familyLiveConnected = false;
      lastFamilySyncSummary = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefMealPlanKey);
      await prefs.remove(_prefThemeProgressKey);
      await prefs.remove(_prefPersonalizationKey);
      await prefs.remove(_prefAuthSessionKey);
    } catch (_) {}
    notifyListeners();
  }

  void setTab(int index) {
    selectedTab = index;
    notifyListeners();
  }

  Future<void> syncThemeFromServer() async {
    if (!api.isConfigured) return;
    try {
      final res = await api.getThemePreference();
      final remoteSeason = SmartCookSeasonInfo.fromKey(res['seasonalTheme']?.toString());
      seasonalTheme = isThemeUnlocked(remoteSeason) ? remoteSeason : SmartCookSeason.classic;
      themePreference = SmartCookThemePreferenceExt.fromKey(res['themeMode']?.toString());
      final remoteGlass = res['liquidGlassEnabled'];
      if (remoteGlass is bool) {
        liquidGlassEnabled = remoteGlass;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefSeasonKey, seasonalTheme.key);
      await prefs.setString(_prefModeKey, themePreference.key);
      await prefs.setBool(_prefLiquidGlassKey, liquidGlassEnabled);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> syncAllFromServer() async {
    if (!api.isConfigured) return;
    try {
      try {
        final profMap = await api.getMyProfile();
        final fetchedId = profMap['id']?.toString().trim() ?? '';
        final fetchedName = profMap['fullName']?.toString().trim() ?? '';
        if (fetchedId.isNotEmpty || fetchedName.isNotEmpty) {
          myProfile = UserProfile.fromJson(profMap, baseUrl: api.baseUrl);
          currentUserId = myProfile!.id;
          if (fetchedName.isNotEmpty) {
            displayName = myProfile!.fullName;
          }
          email = myProfile!.email ?? email;
          phoneNumber = myProfile!.phoneNumber;
          phoneVerified = myProfile!.phoneVerified;
          unawaited(_persistAuthSession());
        }
      } catch (_) {}

      final remoteRecipes = await api.getRecipes();
      if (remoteRecipes.isNotEmpty) {
        recipes = remoteRecipes
            .map((r) => Recipe.fromJson(r as Map<String, dynamic>, baseUrl: api.baseUrl))
            .toList();
      }

      final remoteFridgeBody = await api.getFridgeItemsResponse();
      final remoteFridge = (remoteFridgeBody['items'] as List<dynamic>? ?? []);
      lastAutoRemovedExpiredNames = ((remoteFridgeBody['autoRemovedExpiredNames'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList();
      fridgeItems = remoteFridge
          .map((f) => FridgeItem.fromJson(f as Map<String, dynamic>, baseUrl: api.baseUrl))
          .where((f) => !f.isExpired)
          .toList();

      if (api.isConfigured && isLoggedIn) {
        await syncPendingOfflineOperations();
      }

      final remoteShopping = await api.getShoppingItems();
      shoppingItems = remoteShopping.map((s) => ShoppingItem.fromJson(s as Map<String, dynamic>)).toList();
      await _offlineSync.saveShoppingSnapshot(shoppingItems);
      await _offlineSync.saveFridgeSnapshot(fridgeItems);
      await _offlineSync.saveSavedRecipesSnapshot(savedRecipes);
      startFamilyLiveSync();
      if (!kIsWeb) {
        unawaited(smartCookKitchenPlatform.scheduleBackgroundSync(intervalMinutes: 360));
      }

      await refreshFeed();
      await refreshBookmarkedPosts();
      await refreshStories();
      await refreshRecipeCollections();
      await refreshPersonalization();
      await refreshHealthAndNutrition();
      await refreshLearningOverview();
      await syncMealPlanFromServer();
      await refreshPantryStaples();
      await refreshLearnedPrices();

      final remoteNotifs = await api.getNotifications();
      if (remoteNotifs.isNotEmpty) {
        notifications = remoteNotifs.map((n) => AppNotification.fromJson(n as Map<String, dynamic>)).toList();
        await _dispatchUnreadLocalNotifications();
      }

      notifyListeners();
      unawaited(_syncAndroidHomeWidget());
    } catch (_) {}
  }

  Future<void> syncMealPlanFromServer() async {
    if (!api.isConfigured || !isLoggedIn) return;
    final weekKey = isoDateKey(selectedWeekMonday);
    try {
      final res = await api.getActiveMealPlan(weekStart: weekKey);
      if (res['hasPlan'] == true && res['plan'] is Map<String, dynamic>) {
        final remotePlan = MealPlanResult.fromRemoteDto(
          res['plan'] as Map<String, dynamic>,
          catalogRecipes: recipes,
        );
        if (remotePlan != null) {
          final key = remotePlan.weekStartDate ?? weekKey;
          _weeklyMealPlans[key] = remotePlan;
          mealPlan = remotePlan;
          plannedRecipes = remotePlan.uniqueRecipes;
          servings = remotePlan.members;
          weeklyBudget = remotePlan.budget;
          await _persistMealPlanLocal(remotePlan);
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<void> loadWeekMealPlan(DateTime weekStart) async {
    final monday = mondayOfDate(weekStart);
    final weekKey = isoDateKey(monday);
    selectedWeekMonday = monday;
    final cached = _weeklyMealPlans[weekKey];
    mealPlan = cached;
    plannedRecipes = cached?.uniqueRecipes ?? [];
    if (!api.isConfigured || !isLoggedIn) {
      notifyListeners();
      return;
    }
    mealPlanLoading = true;
    notifyListeners();
    try {
      final res = await api.getActiveMealPlan(weekStart: weekKey);
      if (res['hasPlan'] == true && res['plan'] is Map<String, dynamic>) {
        final remotePlan = MealPlanResult.fromRemoteDto(
          res['plan'] as Map<String, dynamic>,
          catalogRecipes: recipes,
        );
        if (remotePlan != null) {
          _weeklyMealPlans[weekKey] = remotePlan;
          mealPlan = remotePlan;
          plannedRecipes = remotePlan.uniqueRecipes;
        }
      } else if (_weeklyMealPlans[weekKey] == null) {
        mealPlan = null;
        plannedRecipes = [];
      }
    } catch (_) {
      // Giữ cache hiện có nếu mất kết nối tạm thời
    } finally {
      mealPlanLoading = false;
      notifyListeners();
    }
  }

  Future<void> _persistMealPlanLocal(MealPlanResult plan) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefMealPlanKey, jsonEncode(plan.toJson()));
      await _offlineSync.saveWeeklyPlansSnapshot(_weeklyMealPlans);
    } catch (_) {}
  }

  void startFamilyLiveSync() {
    if (!api.isConfigured || !isLoggedIn || (api.accessToken ?? '').isEmpty) return;
    _familySyncClient ??= FamilySyncClient(
      onConnectionChanged: (connected) {
        if (familyLiveConnected == connected) return;
        familyLiveConnected = connected;
        notifyListeners();
      },
      onSyncEvent: (ev) async {
        _familySyncDebounce?.cancel();
        _familySyncDebounce = Timer(const Duration(milliseconds: 550), () async {
          try {
            if (ev.domain == 'fridge') {
              await refreshFridge();
            } else if (ev.domain == 'shopping') {
              final remoteShopping = await api.getShoppingItems();
              shoppingItems = remoteShopping
                  .map((s) => ShoppingItem.fromJson(s as Map<String, dynamic>))
                  .toList();
              await _offlineSync.saveShoppingSnapshot(shoppingItems);
              notifyListeners();
            } else if (ev.domain == 'meal_plan') {
              await syncMealPlanFromServer();
            } else {
              await refreshFridge();
              final remoteShopping = await api.getShoppingItems();
              shoppingItems = remoteShopping
                  .map((s) => ShoppingItem.fromJson(s as Map<String, dynamic>))
                  .toList();
              await _offlineSync.saveShoppingSnapshot(shoppingItems);
              await syncMealPlanFromServer();
            }
            if (ev.summary.isNotEmpty) {
              lastFamilySyncSummary = ev.summary;
            }
            lastFamilySyncAt = DateTime.now();
            notifyListeners();
          } catch (_) {}
        });
      },
    );
    _familySyncClient!.start(
      baseUrl: api.baseUrl,
      accessToken: api.accessToken ?? '',
      currentUserId: currentUserId ?? '',
    );
  }

  void stopFamilyLiveSync() {
    _familySyncDebounce?.cancel();
    _familySyncClient?.stop();
    familyLiveConnected = false;
    notifyListeners();
  }

  Future<void> _saveMealPlanToServer(MealPlanResult plan, {String scope = 'week'}) async {
    final weekKey = plan.weekStartDate ?? isoDateKey(selectedWeekMonday);
    _weeklyMealPlans[weekKey] = plan;
    await _persistMealPlanLocal(plan);
    if (!api.isConfigured || !isLoggedIn) return;
    try {
      final slots = <Map<String, dynamic>>[];
      final uuidRegex = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
      for (var d = 0; d < plan.days.length; d++) {
        for (final m in plan.days[d]) {
          slots.add({
            'dayOrder': d,
            'mealType': m.slot.apiCode,
            if (uuidRegex.hasMatch(m.recipe.id)) 'recipeId': m.recipe.id,
            'dishName': m.recipe.name,
            'imageUrl': m.recipe.imageUrl,
            'servings': plan.members,
            'minutes': m.recipe.minutes,
            'cost': m.cost,
            if (m.estimatedCalories != null) 'estimatedCalories': m.estimatedCalories,
            'aiGenerated': m.aiGenerated,
            'ingredients': [
              for (final i in m.recipe.ingredients)
                {'name': i.name, 'amount': i.amount, 'unit': i.unit},
            ],
            'steps': m.recipe.steps,
          });
        }
      }
      if (slots.isEmpty) return;
      final sig = '${scope}_${weekKey}_${plan.members}_${plan.budget}_${slots.map((s) => '${s['dayOrder']}:${s['mealType']}:${s['dishName']}').join('|').hashCode}';
      final savedRes = await api.saveMealPlanRemote({
        'title': plan.label ?? (scope == 'day' ? 'Thực đơn trong ngày' : 'Thực đơn tuần thông minh'),
        'scope': scope,
        'daysCount': scope == 'day' ? 1 : 7,
        'members': plan.members,
        'budget': plan.budget,
        'budgetSaver': plan.budgetSaver,
        'preferFridge': plan.preferFridge,
        'applyFamilyFilter': mealPlanApplyFamilyFilter,
        if (plan.maxMinutes != null) 'maxMinutes': plan.maxMinutes,
        'weekStartDate': weekKey,
        'source': 'planner',
        'idempotencyKey': sig,
        'slots': slots,
      });
      if (savedRes['plan'] is Map<String, dynamic>) {
        final synced = MealPlanResult.fromRemoteDto(
          savedRes['plan'] as Map<String, dynamic>,
          catalogRecipes: recipes,
        );
        if (synced != null) {
          _weeklyMealPlans[weekKey] = synced;
          mealPlan = synced;
          plannedRecipes = synced.uniqueRecipes;
          await _persistMealPlanLocal(synced);
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<void> _loadDemoHealthFromPrefs() async {
    if (api.isConfigured) return;
    try {
      final nApi = NutritionApi(api);
      final ov = await nApi.getHealthOverview();
      if (ov.configured && ov.profile != null) {
        healthProfile = ov.profile;
        healthBmi = ov.bmi;
        weightHistory = ov.weightHistory;
      }
    } catch (_) {}
  }

  void applyHealthOverview(HealthOverviewData overview) {
    if (overview.configured && overview.profile != null) {
      healthProfile = overview.profile;
      healthBmi = overview.bmi;
      weightHistory = overview.weightHistory;
      final p = overview.profile!;
      dietaryPreferences = DietaryPreferences(
        likes: dietaryPreferences.likes,
        diets: _mapHealthDiets(p.dietModes).toList(),
        allergies: p.allergies,
        dislikes: p.dislikes,
        autoApplyFamilyFilter: dietaryPreferences.autoApplyFamilyFilter,
      );
      if (!api.isConfigured) {
        _persistDemoPersonalization();
      }
      notifyListeners();
    }
  }

  Future<void> refreshHealthAndNutrition() async {
    if (!api.isConfigured) {
      await _loadDemoHealthFromPrefs();
      notifyListeners();
      return;
    }
    try {
      final nApi = NutritionApi(api);
      final ov = await nApi.getHealthOverview();
      if (ov.configured && ov.profile != null) {
        healthProfile = ov.profile;
        healthBmi = ov.bmi;
        weightHistory = ov.weightHistory;
      }
      try {
        dailyNutritionGoal = await nApi.getDailyGoal();
      } catch (_) {}
      notifyListeners();
    } catch (_) {}
  }

  /// Đồng bộ lại state sau khi người dùng bấm Xác nhận một Action Preview từ SmartCook AI Hub.
  Future<void> syncAfterAiActionConfirm(String actionType, Map<String, dynamic>? result) async {
    final t = actionType.toUpperCase();
    if (t == 'CREATE_MEAL_PLAN' || t == 'SAVE_MEAL_PLAN') {
      if (result?['plan'] is Map<String, dynamic>) {
        final remotePlan = MealPlanResult.fromRemoteDto(
          result!['plan'] as Map<String, dynamic>,
          catalogRecipes: recipes,
        );
        if (remotePlan != null) {
          mealPlan = remotePlan;
          plannedRecipes = remotePlan.uniqueRecipes;
          await _persistMealPlanLocal(remotePlan);
        }
      } else {
        await syncMealPlanFromServer();
      }
    } else if (t == 'SAVE_BMI_PROFILE') {
      if (result?['overview'] is Map<String, dynamic>) {
        applyHealthOverview(
          HealthOverviewData.fromJson(result!['overview'] as Map<String, dynamic>),
        );
      } else {
        await refreshHealthAndNutrition();
      }
    } else if (t == 'SAVE_NUTRITION_LOG') {
      await refreshHealthAndNutrition();
    } else if (t == 'CREATE_SHOPPING_LIST') {
      if (api.isConfigured) {
        final remoteShopping = await api.getShoppingItems();
        shoppingItems = remoteShopping
            .map((s) => ShoppingItem.fromJson(s as Map<String, dynamic>))
            .toList();
      }
    } else if (t == 'ADD_FRIDGE_ITEMS') {
      if (api.isConfigured) {
        final remoteFridgeBody = await api.getFridgeItemsResponse();
        final remoteFridge = (remoteFridgeBody['items'] as List<dynamic>? ?? []);
        fridgeItems = remoteFridge
            .map((f) => FridgeItem.fromJson(f as Map<String, dynamic>, baseUrl: api.baseUrl))
            .where((f) => !f.isExpired)
            .toList();
      }
    } else if (t == 'CREATE_COMMUNITY_POST') {
      await refreshFeed();
    } else if (t == 'TOGGLE_FAVORITE_RECIPE') {
      if (api.isConfigured) {
        final remoteRecipes = await api.getRecipes();
        if (remoteRecipes.isNotEmpty) {
          recipes = remoteRecipes
              .map((r) => Recipe.fromJson(r as Map<String, dynamic>, baseUrl: api.baseUrl))
              .toList();
        }
      }
    }
    if (api.isConfigured) {
      await refreshLearningOverview();
    }
    notifyListeners();
  }

  // Recipes
  Future<Recipe> createUserRecipe({
    required String name,
    required String category,
    required int minutes,
    int? prepMinutes,
    int? cookMinutes,
    required String difficulty,
    required int cost,
    required int servings,
    required String description,
    required List<RecipeIngredient> ingredients,
    required List<String> steps,
    XFile? imageFile,
    String privacy = 'public',
  }) async {
    final privacyKey = (privacy == 'private' || privacy == 'Chỉ mình tôi') ? 'private' : 'public';
    final profile = effectiveMyProfile;
    final effectiveTotalMinutes = (prepMinutes != null && cookMinutes != null)
        ? (prepMinutes + cookMinutes).clamp(1, 600)
        : minutes;

    if (api.isConfigured) {
      final createdJson = await api.createRecipe({
        'name': name.trim(),
        'category': category.trim(),
        'minutes': effectiveTotalMinutes,
        if (prepMinutes != null) 'prepMinutes': prepMinutes,
        if (cookMinutes != null) 'cookMinutes': cookMinutes,
        'difficulty': difficulty.trim(),
        'cost': cost,
        'servings': servings,
        'description': description.trim(),
        'privacy': privacyKey,
        'ingredients': ingredients
            .map((i) => {'name': i.name.trim(), 'amount': i.amount, 'unit': i.unit.trim()})
            .toList(),
        'steps': steps.map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
      });
      var created = Recipe.fromJson(createdJson, baseUrl: api.baseUrl);
      if (imageFile != null) {
        try {
          await api.uploadAuthorRecipeImage(created.id, imageFile);
          final fresh = await api.getRecipes();
          for (final item in fresh) {
            if (item is Map<String, dynamic> && item['id']?.toString() == created.id) {
              created = Recipe.fromJson(item, baseUrl: api.baseUrl);
              break;
            }
          }
        } catch (_) {
          // Fallback giữ trải nghiệm mượt nếu bước Vision bận
        }
      }
      recipes.insert(0, created);
      if (myProfile != null) {
        myProfile!.recipesCount += 1;
      }
      notifyListeners();
      return created;
    }

    String? localImg;
    if (imageFile != null) {
      await SmartCookMediaCache.cacheXFile(imageFile);
      localImg = imageFile.path;
    }
    final localRecipe = Recipe(
      id: 'local-recipe-${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      category: category.trim(),
      minutes: effectiveTotalMinutes,
      prepMinutes: prepMinutes,
      cookMinutes: cookMinutes,
      difficulty: difficulty.trim(),
      cost: cost,
      servings: servings,
      description: description.trim().isEmpty
          ? 'Công thức chia sẻ bởi ${profile.fullName}'
          : description.trim(),
      ingredients: ingredients,
      steps: steps,
      authorId: profile.id,
      authorName: profile.fullName,
      authorAvatarUrl: profile.avatarUrl,
      isOwner: true,
      privacyKey: privacyKey,
      privacy: privacyKey == 'private' ? 'Chỉ mình tôi' : 'Công khai',
      createdAt: DateTime.now(),
      imageUrl: localImg,
    );
    recipes.insert(0, localRecipe);
    if (myProfile != null) {
      myProfile!.recipesCount += 1;
    }
    notifyListeners();
    return localRecipe;
  }

  Future<void> deleteUserRecipe(String recipeId) async {
    if (api.isConfigured) {
      await api.deleteRecipe(recipeId);
    }
    final beforeLen = recipes.length;
    recipes.removeWhere((r) => r.id == recipeId);
    for (final col in recipeCollections) {
      col.recipeIds.remove(recipeId);
    }
    if (recipes.length < beforeLen && myProfile != null && myProfile!.recipesCount > 0) {
      myProfile!.recipesCount -= 1;
    }
    notifyListeners();
  }

  void clearAiRecipeState() {
    _cancelAiStageTimers();
    _aiSearchInFlight = false;
    aiRecipeStage = AiRecipeStage.idle;
    aiRecipeStatusMessage = '';
    aiRecipeErrorCode = null;
    aiRecipeRetryable = true;
    notifyListeners();
  }

  static String _normToken(String raw) {
    const map = {
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
    };
    final sb = StringBuffer();
    for (final ch in raw.toLowerCase().trim().split('')) {
      sb.write(map[ch] ?? ch);
    }
    return sb.toString().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Bước 1 (Search-First): Tra cứu công thức chính xác vs tương tự trước khi gợi ý tạo bản nháp AI.
  RecipeDiscoveryResult discoverLocalLibrary(
    String query, {
    String? category,
    String? difficulty,
    String? ingredient,
  }) {
    final cleanQ = query.trim();
    final normQ = _normToken(cleanQ);
    if (normQ.length < 2) {
      final res = RecipeDiscoveryResult(
        query: cleanQ,
        matchType: 'NONE',
        exactMatches: const [],
        similarMatches: const [],
        message: 'Nhập ít nhất 2 ký tự để tìm công thức.',
      );
      lastRecipeDiscovery = res;
      return res;
    }

    final qTokens = normQ
        .split(' ')
        .where((t) => t.length >= 2 && !{'mon', 'cach', 'lam', 'nau'}.contains(t))
        .toList();

    final exact = <Recipe>[];
    final similar = <Recipe>[];
    for (final r in recipes) {
      if (category != null && category != 'Tất cả' && _normToken(r.category) != _normToken(category)) {
        continue;
      }
      if (difficulty != null && difficulty != 'Tất cả') {
        final rd = _normToken(r.difficulty);
        final fd = _normToken(difficulty);
        if (rd != fd && !(fd == 'de' && rd == 'rat de')) continue;
      }
      if (ingredient != null &&
          ingredient.trim().isNotEmpty &&
          !DietaryMatcher.matchesIngredientQuery(r, ingredient)) {
        continue;
      }

      final rName = _normToken(r.name);
      final rDesc = _normToken(r.description);
      if (rName == normQ || rName.contains(normQ)) {
        exact.add(r);
        continue;
      }
      final hitTokens = qTokens.where((tok) => rName.contains(tok) || rDesc.contains(tok)).length;
      final ingHit = r.ingredients.any((i) => _normToken(i.name).contains(normQ));
      if (hitTokens > 0 || ingHit) {
        similar.add(r);
      }
    }

    final matchType = exact.isNotEmpty ? 'EXACT' : (similar.isNotEmpty ? 'SIMILAR' : 'NONE');
    final msg = switch (matchType) {
      'EXACT' => 'Tìm thấy ${exact.length} công thức cho "$cleanQ" trong thư viện.',
      'SIMILAR' =>
        'Món "$cleanQ" hiện chưa có công thức xác thực trong thư viện SmartCook. Dưới đây là ${similar.length} món tương tự tham khảo (không phải cùng món).',
      _ =>
        'Món "$cleanQ" hiện chưa có công thức xác thực trong thư viện SmartCook. Bạn có thể yêu cầu AI tạo bản nháp công thức để tham khảo.',
    };
    final res = RecipeDiscoveryResult(
      query: cleanQ,
      matchType: matchType,
      exactMatches: exact,
      similarMatches: similar.take(6).toList(),
      message: msg,
    );
    lastRecipeDiscovery = res;
    return res;
  }

  /// Bước 2: Người dùng chủ động bấm "Tạo công thức bằng AI" -> luôn trả về bản nháp có kiểm duyệt,
  /// không trùng lặp request và tuyệt đối không tự chèn vào thư viện công khai chung.
  Future<String> generateAiRecipeDrafts({
    required String query,
    String? category,
    String? difficulty,
    String? ingredient,
    String? audience,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.length < 2) {
      aiRecipeStage = AiRecipeStage.validationFailed;
      aiRecipeErrorCode = 'INVALID_INPUT';
      aiRecipeStatusMessage = 'Vui lòng nhập từ khóa món ăn (ít nhất 2 ký tự).';
      aiRecipeRetryable = false;
      notifyListeners();
      return aiRecipeStatusMessage;
    }
    if (_aiSearchInFlight) {
      return aiRecipeStatusMessage.isNotEmpty
          ? aiRecipeStatusMessage
          : 'AI đang xử lý yêu cầu trước đó, vui lòng chờ giây lát...';
    }

    _aiSearchInFlight = true;
    _cancelAiStageTimers();
    aiRecipeLastQuery = cleanQuery;
    aiRecipeErrorCode = null;
    aiRecipeRetryable = true;
    aiRecipeStage = AiRecipeStage.sendingRequest;
    aiRecipeStatusMessage = AiRecipeStage.sendingRequest.defaultLabel;
    notifyListeners();

    if (api.isConfigured) {
      _aiStageTimers.add(Timer(const Duration(milliseconds: 550), () {
        if (!_aiSearchInFlight) return;
        aiRecipeStage = AiRecipeStage.analyzingDish;
        aiRecipeStatusMessage = AiRecipeStage.analyzingDish.defaultLabel;
        notifyListeners();
      }));
      _aiStageTimers.add(Timer(const Duration(milliseconds: 1400), () {
        if (!_aiSearchInFlight) return;
        aiRecipeStage = AiRecipeStage.buildingRecipe;
        aiRecipeStatusMessage = AiRecipeStage.buildingRecipe.defaultLabel;
        notifyListeners();
      }));
      _aiStageTimers.add(Timer(const Duration(milliseconds: 2600), () {
        if (!_aiSearchInFlight) return;
        aiRecipeStage = AiRecipeStage.validatingRecipe;
        aiRecipeStatusMessage = AiRecipeStage.validatingRecipe.defaultLabel;
        notifyListeners();
      }));

      try {
        final res = await api.aiSearchRecipes(
          query: cleanQuery,
          category: category,
          difficulty: difficulty,
          ingredient: ingredient,
          audience: audience,
        );
        _cancelAiStageTimers();

        final statusStr = (res['status'] ?? 'SUCCESS').toString();
        final rawList = (res['drafts'] ?? res['recipes']) as List<dynamic>? ?? [];
        if (statusStr == 'INSUFFICIENT_RELIABLE_INFO' || rawList.isEmpty) {
          aiRecipeStage = AiRecipeStage.insufficientInfo;
          aiRecipeErrorCode = (res['errorCode'] ?? 'INSUFFICIENT_RELIABLE_INFO').toString();
          aiRecipeRetryable = res['retryable'] != false;
          aiRecipeStatusMessage = (res['message'] ??
                  'AI chưa tìm được công thức đủ tin cậy cho "$cleanQuery".')
              .toString();
          aiDraftRecipes = [];
          notifyListeners();
          return aiRecipeStatusMessage;
        }

        final parsedDrafts = rawList
            .whereType<Map<String, dynamic>>()
            .map((e) => Recipe.fromJson(e, baseUrl: api.baseUrl))
            .toList();

        aiDraftRecipes = parsedDrafts;
        aiRecipeStage = AiRecipeStage.ready;
        aiRecipeErrorCode = null;
        aiRecipeRetryable = false;
        aiRecipeStatusMessage = (res['message'] ??
                'Đã tạo ${parsedDrafts.length} bản nháp công thức cho "$cleanQuery" (AI đề xuất – Cần kiểm tra).')
            .toString();
        notifyListeners();
        return aiRecipeStatusMessage;
      } on AiRecipeException catch (e) {
        _cancelAiStageTimers();
        aiRecipeStage = _stageForErrorCode(e.errorCode);
        aiRecipeErrorCode = e.errorCode;
        aiRecipeRetryable = e.retryable;
        aiRecipeStatusMessage = e.message;
        notifyListeners();
        return aiRecipeStatusMessage;
      } catch (e) {
        _cancelAiStageTimers();
        aiRecipeStage = AiRecipeStage.networkError;
        aiRecipeErrorCode = 'NETWORK_ERROR';
        aiRecipeRetryable = true;
        aiRecipeStatusMessage =
            'Không thể hoàn tất yêu cầu AI: ${e.toString().replaceFirst('Exception: ', '')}';
        notifyListeners();
        return aiRecipeStatusMessage;
      } finally {
        _cancelAiStageTimers();
        _aiSearchInFlight = false;
      }
    }

    // Chế độ offline demo: mô phỏng đầy đủ từng bước & trả về bản nháp có kiểm duyệt chuẩn
    try {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      aiRecipeStage = AiRecipeStage.analyzingDish;
      aiRecipeStatusMessage = AiRecipeStage.analyzingDish.defaultLabel;
      notifyListeners();

      await Future<void>.delayed(const Duration(milliseconds: 60));
      aiRecipeStage = AiRecipeStage.validatingRecipe;
      aiRecipeStatusMessage = AiRecipeStage.validatingRecipe.defaultLabel;
      notifyListeners();

      final draft = _buildOfflineValidatedDraft(
        cleanQuery,
        category: category,
        difficulty: difficulty,
      );
      aiDraftRecipes = [draft];
      aiRecipeStage = AiRecipeStage.ready;
      aiRecipeErrorCode = null;
      aiRecipeRetryable = false;
      aiRecipeStatusMessage =
          'Đã tạo bản nháp công thức cho "$cleanQuery" (AI đề xuất – Cần kiểm tra).';
      notifyListeners();
      return aiRecipeStatusMessage;
    } finally {
      _aiSearchInFlight = false;
    }
  }

  /// Giữ tương thích chữ ký cũ, uỷ quyền sang luồng bản nháp an toàn.
  Future<String> aiSearchRecipes({
    required String query,
    String? category,
    String? difficulty,
    String? ingredient,
    String? audience,
  }) {
    return generateAiRecipeDrafts(
      query: query,
      category: category,
      difficulty: difficulty,
      ingredient: ingredient,
      audience: audience,
    );
  }

  static AiRecipeStage _stageForErrorCode(String code) {
    return switch (code) {
      'API_KEY_MISSING' || 'API_KEY_INVALID' => AiRecipeStage.apiKeyError,
      'QUOTA_EXCEEDED' => AiRecipeStage.quotaError,
      'TIMEOUT' => AiRecipeStage.timeoutError,
      'INVALID_JSON' => AiRecipeStage.parseError,
      'VALIDATION_FAILED' => AiRecipeStage.validationFailed,
      'INSUFFICIENT_RELIABLE_INFO' => AiRecipeStage.insufficientInfo,
      _ => AiRecipeStage.networkError,
    };
  }

  Recipe _buildOfflineValidatedDraft(
    String cleanQuery, {
    String? category,
    String? difficulty,
  }) {
    final normQ = _normToken(cleanQuery);
    final isTaiYen = normQ.contains('tai yen');
    if (isTaiYen) {
      return Recipe(
        id: 'ai-draft-${DateTime.now().microsecondsSinceEpoch}',
        name: 'Bánh tai yến truyền thống (Bản nháp AI)',
        category: (category != null && category != 'Tất cả') ? category : 'Bữa sáng',
        minutes: 35,
        prepMinutes: 15,
        cookMinutes: 20,
        difficulty: (difficulty != null && difficulty != 'Tất cả') ? difficulty : 'Dễ',
        cost: 42000,
        servings: 4,
        description:
            'Bánh tai yến miền Tây giòn rìa, mềm dẻo chính giữa với hương nước cốt dừa dịu nhẹ.',
        ingredients: [
          RecipeIngredient('Bột gạo tẻ', 200, 'g', role: 'nguyên liệu chính'),
          RecipeIngredient('Bột năng', 50, 'g', role: 'tạo độ dẻo'),
          RecipeIngredient('Đường cát trắng', 120, 'g', role: 'tạo ngọt'),
          RecipeIngredient('Nước cốt dừa', 150, 'ml', role: 'tạo béo'),
          RecipeIngredient('Nước ấm', 180, 'ml', role: 'hòa bột'),
          RecipeIngredient('Dầu ăn', 350, 'ml', role: 'chiên ngập dầu'),
        ],
        steps: [
          'Pha bột: Hòa tan 200g bột gạo tẻ, 50g bột năng và 120g đường cát trắng với 180ml nước ấm và 150ml nước cốt dừa rồi ủ bột 30 phút (Dấu hiệu đạt: Bột mịn không lợn cợn).',
          'Chiên bánh: Làm nóng 350ml dầu ăn ở lửa vừa, đổ từng muôi bột vào giữa chảo chiên tới khi rìa bánh xòe vàng giòn (Dấu hiệu đạt: Viền xù vàng giòn, giữa nổi chóp).',
        ],
        stepDurations: const [15, 20],
        recipeSource: 'AI_GENERATED',
        contentVerificationStatus: 'AI_UNVERIFIED',
        isAiDraft: true,
        isOwner: true,
        privacyKey: 'private',
        privacy: 'Bản nháp AI (Chưa lưu)',
        tools: const ['Chảo sâu lòng', 'Tô trộn bột', 'Muôi tròn', 'Vợt vớt dầu'],
        tips: const [
          'Ủ bột tối thiểu 30 phút giúp bánh có viền ren đẹp và không bị chai.',
          'Giữ dầu ở lửa vừa; dầu quá nóng làm viền cháy trước khi tâm bánh chín.',
        ],
        safetyNotes: 'Cẩn thận dầu nóng bắn khi đổ bột lỏng vào tâm chảo.',
        regionVariantsNote: 'Miền Tây thường thêm nước cốt dừa; phiên bản lá dứa thay phần nước ấm bằng nước lá dứa.',
        detailedSteps: const [
          AiRecipeStep(
            action: 'Pha & ủ bột',
            instruction: 'Hòa tan bột gạo tẻ, bột năng, đường cát với nước ấm và nước cốt dừa.',
            ingredientsUsed: ['Bột gạo tẻ', 'Bột năng', 'Đường cát trắng', 'Nước ấm', 'Nước cốt dừa'],
            minutes: 15,
            doneCue: 'Bột sánh mịn đều, để nghỉ 30 phút',
          ),
          AiRecipeStep(
            action: 'Chiên vàng giòn',
            instruction: 'Làm nóng chảo sâu lòng với dầu ăn rồi đổ thẳng đứng một muôi bột vào giữa.',
            ingredientsUsed: ['Dầu ăn'],
            minutes: 20,
            doneCue: 'Rìa bánh xòe giòn vàng đều, giữa phồng dẻo',
          ),
        ],
        nutritionEstimate: const AiNutritionEstimate(
          calories: 255,
          protein: 3.1,
          carbs: 43.0,
          fat: 8.2,
          isEstimate: true,
          note: 'Ước lượng tham khảo cho 1 khẩu phần từ công thức AI.',
        ),
        validationSummary: 'Đã đối chiếu đầy đủ 6/6 nguyên liệu và các bước nấu.',
      );
    }

    return Recipe(
      id: 'ai-draft-${DateTime.now().microsecondsSinceEpoch}',
      name: cleanQuery,
      category: (category != null && category != 'Tất cả') ? category : 'Bữa tối',
      minutes: 25,
      prepMinutes: 10,
      cookMinutes: 15,
      difficulty: (difficulty != null && difficulty != 'Tất cả') ? difficulty : 'Dễ',
      cost: 55000,
      servings: 2,
      description: 'Bản nháp gợi ý cho món $cleanQuery để bạn xem, chỉnh sửa và lưu cá nhân.',
      ingredients: [
        RecipeIngredient(cleanQuery, 300, 'g', role: 'nguyên liệu chính'),
        RecipeIngredient('Hành tím băm', 15, 'g', role: 'tạo thơm'),
        RecipeIngredient('Dầu ăn', 1, 'muỗng canh', role: 'chế biến'),
        RecipeIngredient('Nước mắm', 1, 'muỗng canh', role: 'gia vị'),
      ],
      steps: [
        'Sơ chế sạch $cleanQuery và băm nhỏ 15g hành tím (Dấu hiệu đạt: Nguyên liệu ráo nước).',
        'Phi thơm hành tím với 1 muỗng canh dầu ăn, chế biến $cleanQuery cùng 1 muỗng canh nước mắm trong 15 phút tới khi chín đều (Dấu hiệu đạt: Món thơm chín, vị vừa miệng).',
      ],
      stepDurations: const [10, 15],
      recipeSource: 'AI_GENERATED',
      contentVerificationStatus: 'AI_UNVERIFIED',
      isAiDraft: true,
      isOwner: true,
      privacyKey: 'private',
      privacy: 'Bản nháp AI (Chưa lưu)',
      tools: const ['Chảo hoặc nồi', 'Thớt và dao'],
      tips: const ['Nêm nếm từng chút theo khẩu vị gia đình trước khi tắt bếp.'],
      safetyNotes: 'Đảm bảo nguyên liệu tươi sạch và nấu chín kỹ trước khi dùng.',
      validationSummary: 'Đã kiểm tra định lượng & tính nhất quán nguyên liệu.',
    );
  }

  /// Yêu cầu AI điều chỉnh một bản nháp đang mở.
  Future<Recipe> adjustAiRecipeDraft(Recipe draft, String instruction) async {
    final cleanInst = instruction.trim();
    if (cleanInst.length < 2) {
      throw Exception('Vui lòng nhập yêu cầu điều chỉnh cụ thể.');
    }
    if (api.isConfigured) {
      final res = await api.adjustAiDraft(
        draft: draft.toJson(),
        instruction: cleanInst,
      );
      final updatedJson = res['draft'] as Map<String, dynamic>?;
      if (updatedJson == null) {
        throw Exception('Không nhận được bản nháp sau khi điều chỉnh.');
      }
      final updated = Recipe.fromJson(updatedJson, baseUrl: api.baseUrl);
      _replaceDraftInList(draft.id, updated);
      notifyListeners();
      return updated;
    }

    // Chế độ offline demo: áp dụng điều chỉnh đơn giản & cập nhật bản nháp
    final lower = _normToken(cleanInst);
    final updatedIngs = draft.ingredients.map((ing) {
      double nextAmt = ing.amount;
      if ((lower.contains('it ngot') || lower.contains('giam duong')) &&
          _normToken(ing.name).contains('duong')) {
        nextAmt = double.parse((ing.amount * 0.7).toStringAsFixed(1));
      } else if ((lower.contains('it dau') || lower.contains('giam dau')) &&
          _normToken(ing.name).contains('dau')) {
        nextAmt = double.parse((ing.amount * 0.6).toStringAsFixed(1));
      }
      return RecipeIngredient(ing.name, nextAmt > 0 ? nextAmt : 1, ing.unit, role: ing.role);
    }).toList();

    final updated = Recipe(
      id: draft.id,
      name: draft.name,
      category: draft.category,
      minutes: draft.minutes,
      prepMinutes: draft.prepMinutes,
      cookMinutes: draft.cookMinutes,
      difficulty: draft.difficulty,
      cost: draft.cost,
      servings: draft.servings,
      description: '${draft.description} (Đã điều chỉnh: $cleanInst)',
      ingredients: updatedIngs,
      steps: draft.steps,
      stepDurations: draft.stepDurations,
      recipeSource: 'AI_GENERATED',
      contentVerificationStatus: 'AI_UNVERIFIED',
      isAiDraft: true,
      isOwner: true,
      privacyKey: 'private',
      privacy: 'Bản nháp AI (Chưa lưu)',
      tools: draft.tools,
      tips: draft.tips,
      safetyNotes: draft.safetyNotes,
      regionVariantsNote: draft.regionVariantsNote,
      detailedSteps: draft.detailedSteps,
      nutritionEstimate: draft.nutritionEstimate,
      validationSummary: 'Đã điều chỉnh theo yêu cầu "$cleanInst".',
    );
    _replaceDraftInList(draft.id, updated);
    notifyListeners();
    return updated;
  }

  void updateLocalAiDraft(Recipe updated) {
    _replaceDraftInList(updated.id, updated);
    notifyListeners();
  }

  void _replaceDraftInList(String oldId, Recipe replacement) {
    final idx = aiDraftRecipes.indexWhere((d) => d.id == oldId);
    if (idx >= 0) {
      aiDraftRecipes[idx] = replacement;
    } else {
      aiDraftRecipes.insert(0, replacement);
    }
  }

  /// Lưu bản nháp AI (đã xem hoặc đã chỉnh sửa) vào thư viện cá nhân riêng tư (privacy = private),
  /// không tự động đưa vào thư viện công khai chung.
  Future<Recipe> saveAiDraftToPersonalLibrary(Recipe draft, {String? collectionId}) async {
    if (api.isConfigured) {
      final res = await api.saveAiDraftToPersonalLibrary(
        draftPayload: draft.toJson(),
        collectionId: collectionId,
      );
      final savedJson = res['recipe'] as Map<String, dynamic>?;
      if (savedJson == null) {
        throw Exception('Không nhận được công thức sau khi lưu.');
      }
      final saved = Recipe.fromJson(savedJson, baseUrl: api.baseUrl);
      aiDraftRecipes.removeWhere((d) => d.id == draft.id);
      recipes.removeWhere((r) => r.id == saved.id);
      recipes.insert(0, saved);
      if (collectionId != null && collectionId.isNotEmpty) {
        await refreshRecipeCollections();
      }
      notifyListeners();
      return saved;
    }

    // Chế độ offline demo: lưu bản nháp thành công thức cá nhân PRIVATE
    final savedLocal = Recipe(
      id: 'ai-personal-${DateTime.now().microsecondsSinceEpoch}',
      name: draft.name,
      category: draft.category,
      minutes: draft.minutes,
      prepMinutes: draft.prepMinutes,
      cookMinutes: draft.cookMinutes,
      difficulty: draft.difficulty,
      cost: draft.cost,
      servings: draft.servings,
      description: draft.description,
      ingredients: draft.ingredients,
      steps: draft.steps,
      stepDurations: draft.stepDurations,
      authorId: currentUserId,
      authorName: displayName,
      isOwner: true,
      privacyKey: 'private',
      privacy: 'Chỉ mình tôi',
      recipeSource: 'AI_PERSONAL',
      contentVerificationStatus: 'AI_UNVERIFIED',
      isAiDraft: false,
      tools: draft.tools,
      tips: draft.tips,
      safetyNotes: draft.safetyNotes,
      regionVariantsNote: draft.regionVariantsNote,
      detailedSteps: draft.detailedSteps,
      nutritionEstimate: draft.nutritionEstimate,
      validationSummary: draft.validationSummary,
    );
    aiDraftRecipes.removeWhere((d) => d.id == draft.id);
    recipes.insert(0, savedLocal);
    if (collectionId != null && collectionId.isNotEmpty) {
      for (final col in recipeCollections) {
        if (col.id == collectionId && !col.recipeIds.contains(savedLocal.id)) {
          col.recipeIds.add(savedLocal.id);
        }
      }
    }
    notifyListeners();
    return savedLocal;
  }

  /// Báo cáo công thức / bản nháp AI chưa chính xác.
  Future<String> reportRecipeIssue({
    required Recipe recipe,
    required String reason,
    String details = '',
  }) async {
    if (api.isConfigured) {
      final res = await api.reportInaccurateRecipe(
        recipeId: recipe.isAiDraft ? null : recipe.id,
        dishName: recipe.name,
        reason: reason,
        details: details,
        recipeSource: recipe.recipeSource,
        snapshot: recipe.toJson(),
      );
      return (res['message'] ?? 'SmartCook đã tiếp nhận báo cáo.').toString();
    }
    return 'SmartCook đã ghi nhận báo cáo cho "${recipe.name}".';
  }

  bool isRecipeSaved(Recipe recipe) {
    for (final r in recipes) {
      if (r.id == recipe.id) return r.saved;
    }
    return recipe.saved;
  }

  void _setRecipeSavedById(String recipeId, bool saved, {Recipe? target}) {
    if (target != null) {
      target.saved = saved;
    }
    for (final r in recipes) {
      if (r.id == recipeId) {
        r.saved = saved;
      }
    }
  }

  Future<void> toggleSaved(Recipe recipe) async {
    if (!_savingRecipeIds.add(recipe.id)) return;
    final previous = isRecipeSaved(recipe);
    final next = !previous;
    _setRecipeSavedById(recipe.id, next, target: recipe);
    if (next && _expAwardedSavedIds.add(recipe.id)) {
      userExp += 15;
    }
    notifyListeners();
    if (next) {
      _persistThemeProgress();
    }
    await _offlineSync.saveSavedRecipesSnapshot(savedRecipes);
    try {
      if (api.isConfigured) {
        try {
          final saved = await api.toggleFavoriteRecipe(recipe.id);
          _setRecipeSavedById(recipe.id, saved, target: recipe);
          notifyListeners();
        } catch (e) {
          _setRecipeSavedById(recipe.id, previous, target: recipe);
          errorMessage = e.toString().replaceFirst('Exception: ', '');
          notifyListeners();
          rethrow;
        }
      }
    } finally {
      _savingRecipeIds.remove(recipe.id);
    }
  }

  // Đánh giá & nhận xét món ăn (Chức năng 11)
  List<RecipeReview> cachedReviewsFor(String recipeId) =>
      List.unmodifiable(_recipeReviews[recipeId] ?? const []);

  Future<List<RecipeReview>> fetchRecipeReviews(Recipe recipe) async {
    if (api.isConfigured) {
      final res = await api.getRecipeReviews(recipe.id);
      final raw = res['reviews'] as List<dynamic>? ?? [];
      final list = raw
          .map((e) => RecipeReview.fromJson(e as Map<String, dynamic>, baseUrl: api.baseUrl))
          .toList();
      _recipeReviews[recipe.id] = list;
      recipe.rating = (res['rating'] as num?)?.toDouble() ?? recipe.rating;
      recipe.reviewCount = (res['reviewCount'] as num?)?.toInt() ?? list.length;
      notifyListeners();
      return list;
    }
    return cachedReviewsFor(recipe.id);
  }

  Future<String> submitRecipeReview(
    Recipe recipe, {
    required int rating,
    required String comment,
    bool cookedTested = false,
    int? accuracyRating,
    String? feasibilityNote,
  }) async {
    final safeRating = rating.clamp(1, 5);
    final safeAcc = accuracyRating?.clamp(1, 5);
    final cleanComment = comment.trim();
    if (api.isConfigured) {
      final res = await api.submitRecipeReview(
        recipe.id,
        rating: safeRating,
        comment: cleanComment,
        cookedTested: cookedTested,
        accuracyRating: safeAcc,
        feasibilityNote: feasibilityNote,
      );
      recipe.rating = (res['rating'] as num?)?.toDouble() ?? recipe.rating;
      recipe.reviewCount = (res['reviewCount'] as num?)?.toInt() ?? recipe.reviewCount;
      recipe.cookedTestedCount = (res['cookedTestedCount'] as num?)?.toInt() ?? recipe.cookedTestedCount;
      recipe.accuracyRating = (res['accuracyRating'] as num?)?.toDouble() ?? recipe.accuracyRating;
      await fetchRecipeReviews(recipe);
      if (_reviewedRecipeIds.add(recipe.id)) {
        reviewedRecipesCount += 1;
        userExp += cookedTested ? 45 : 35;
      } else {
        userExp += 10;
      }
      await _persistThemeProgress();
      notifyListeners();
      return (res['message'] ?? 'Đã gửi đánh giá món ăn!').toString();
    }

    final list = List<RecipeReview>.from(_recipeReviews[recipe.id] ?? const []);
    final myId = currentUserId ?? 'demo-user-me';
    list.removeWhere((r) => r.isOwner || r.authorId == myId);
    list.insert(
      0,
      RecipeReview(
        id: 'rv-${DateTime.now().microsecondsSinceEpoch}',
        recipeId: recipe.id,
        authorId: myId,
        authorName: displayName,
        authorAvatarUrl: myProfile?.avatarUrl,
        rating: safeRating,
        comment: cleanComment,
        cookedTested: cookedTested,
        accuracyRating: safeAcc,
        feasibilityNote: feasibilityNote,
        isOwner: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
    _recipeReviews[recipe.id] = list;
    final avg = list.fold<int>(0, (s, r) => s + r.rating) / list.length;
    recipe.rating = double.parse(avg.toStringAsFixed(1));
    recipe.reviewCount = list.length;
    recipe.cookedTestedCount = list.where((r) => r.cookedTested).length;
    final accReviews = list.where((r) => r.accuracyRating != null).toList();
    if (accReviews.isNotEmpty) {
      recipe.accuracyRating = double.parse(
        (accReviews.fold<int>(0, (s, r) => s + r.accuracyRating!) / accReviews.length)
            .toStringAsFixed(1),
      );
    }
    if (_reviewedRecipeIds.add(recipe.id)) {
      reviewedRecipesCount += 1;
      userExp += cookedTested ? 45 : 35;
    } else {
      userExp += 10;
    }
    await _persistThemeProgress();
    notifyListeners();
    return cookedTested
        ? 'Cảm ơn bạn đã nấu thử và đánh giá độ chuẩn của công thức!'
        : 'Cảm ơn bạn đã đánh giá món ăn!';
  }

  Future<String> deleteRecipeReview(Recipe recipe, String reviewId) async {
    if (api.isConfigured) {
      final res = await api.deleteRecipeReview(recipe.id, reviewId);
      recipe.rating = (res['rating'] as num?)?.toDouble() ?? 4.8;
      recipe.reviewCount = (res['reviewCount'] as num?)?.toInt() ?? 0;
      await fetchRecipeReviews(recipe);
      return (res['message'] ?? 'Đã xóa đánh giá.').toString();
    }

    final list = List<RecipeReview>.from(_recipeReviews[recipe.id] ?? const []);
    list.removeWhere((r) => r.id == reviewId);
    _recipeReviews[recipe.id] = list;
    if (list.isEmpty) {
      recipe.rating = 4.8;
      recipe.reviewCount = 0;
    } else {
      final avg = list.fold<int>(0, (s, r) => s + r.rating) / list.length;
      recipe.rating = double.parse(avg.toStringAsFixed(1));
      recipe.reviewCount = list.length;
    }
    notifyListeners();
    return 'Đã xóa đánh giá.';
  }

  // Bộ sưu tập công thức cá nhân (Chức năng 12)
  bool isRecipeInAnyCollection(String recipeId) =>
      recipeCollections.any((c) => c.containsRecipe(recipeId));

  List<Recipe> recipesInCollection(RecipeCollection col) =>
      recipes.where((r) => col.containsRecipe(r.id)).toList();

  Future<void> refreshRecipeCollections() async {
    if (!api.isConfigured) return;
    try {
      final raw = await api.getRecipeCollections();
      recipeCollections = raw
          .map((e) => RecipeCollection.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<RecipeCollection> createRecipeCollection({
    required String name,
    String? description,
  }) async {
    final cleanName = name.trim();
    if (cleanName.length < 2) {
      throw Exception('Tên bộ sưu tập phải có ít nhất 2 ký tự.');
    }
    if (api.isConfigured) {
      final createdJson = await api.createRecipeCollection(
        name: cleanName,
        description: description?.trim(),
      );
      final created = RecipeCollection.fromJson(createdJson);
      recipeCollections.add(created);
      notifyListeners();
      return created;
    }
    final local = RecipeCollection(
      id: 'col-${DateTime.now().microsecondsSinceEpoch}',
      name: cleanName,
      description: description?.trim() ?? '',
      createdAt: DateTime.now(),
    );
    recipeCollections.add(local);
    notifyListeners();
    return local;
  }

  Future<void> deleteRecipeCollection(String collectionId) async {
    if (api.isConfigured) {
      await api.deleteRecipeCollection(collectionId);
    }
    recipeCollections.removeWhere((c) => c.id == collectionId);
    notifyListeners();
  }

  Future<bool> toggleRecipeInCollection(String collectionId, String recipeId) async {
    if (api.isConfigured) {
      final res = await api.toggleRecipeInCollection(collectionId, recipeId);
      final inCol = res['inCollection'] == true;
      final serverIds = (res['recipeIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList();
      final idx = recipeCollections.indexWhere((c) => c.id == collectionId);
      if (idx != -1) {
        recipeCollections[idx].recipeIds = serverIds;
      }
      notifyListeners();
      return inCol;
    }

    final idx = recipeCollections.indexWhere((c) => c.id == collectionId);
    if (idx == -1) return false;
    final col = recipeCollections[idx];
    bool inCol;
    if (col.recipeIds.contains(recipeId)) {
      col.recipeIds.remove(recipeId);
      inCol = false;
    } else {
      col.recipeIds.insert(0, recipeId);
      inCol = true;
    }
    notifyListeners();
    return inCol;
  }

  // Fridge
  Future<void> addFridgeItem(FridgeItem item, {XFile? imageFile}) async {
    String? resolvedImageUrl = item.imageUrl;
    if (imageFile != null) {
      if (api.isConfigured) {
        final urls = await api.uploadCommunityImages([imageFile]);
        if (urls.isNotEmpty) resolvedImageUrl = urls.first;
      } else {
        await SmartCookMediaCache.cacheXFile(imageFile);
        resolvedImageUrl = imageFile.path;
      }
    }
    if (api.isConfigured) {
      try {
        final saved = await api.addFridgeItem(
          item.toApiPayload(resolvedImageUrlOverride: resolvedImageUrl),
        );
        item = FridgeItem.fromJson(saved, baseUrl: api.baseUrl);
      } catch (e) {
        final msg = e.toString().toLowerCase();
        if (msg.contains('quá hạn') || msg.contains('hết hạn') || !isLoggedIn) {
          rethrow;
        }
        final offlineId = 'offline-fridge-${DateTime.now().microsecondsSinceEpoch}';
        item = FridgeItem(
          id: offlineId,
          name: item.name,
          quantity: item.quantity,
          unit: item.unit,
          expiry: item.expiry,
          category: item.category,
          addedDate: item.addedDate,
          imageUrl: resolvedImageUrl ?? item.imageUrl,
          foodId: item.foodId,
          matchedFoodName: item.matchedFoodName,
          weightGrams: item.weightGrams,
          cookingState: item.cookingState,
          caloriesPer100g: item.caloriesPer100g,
          proteinPer100g: item.proteinPer100g,
          carbPer100g: item.carbPer100g,
          fatPer100g: item.fatPer100g,
          fiberPer100g: item.fiberPer100g,
          sugarPer100g: item.sugarPer100g,
          sodiumMgPer100g: item.sodiumMgPer100g,
          dataSource: item.dataSource,
          nutritionNotice: item.nutritionNotice,
          weightEstimated: item.weightEstimated,
          freshnessStatus: item.freshnessStatus,
          freshnessNote: item.freshnessNote,
        );
        pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
          'type': 'fridge_add',
          'itemId': offlineId,
          'payload': item.toApiPayload(resolvedImageUrlOverride: resolvedImageUrl),
        });
      }
    } else if (resolvedImageUrl != null) {
      item.imageUrl = resolvedImageUrl;
    }
    fridgeItems.insert(0, item);
    purgeExpiredFridgeItemsLocally();
    await _offlineSync.saveFridgeSnapshot(fridgeItems);
    userExp += 15;
    await _persistThemeProgress();
    notifyListeners();
    unawaited(_syncAndroidHomeWidget());
  }

  Future<void> updateFridgeItem(
    FridgeItem item, {
    XFile? imageFile,
    bool clearImage = false,
  }) async {
    String? nextImageUrl;
    if (imageFile != null) {
      if (api.isConfigured) {
        final urls = await api.uploadCommunityImages([imageFile]);
        if (urls.isNotEmpty) nextImageUrl = urls.first;
      } else {
        await SmartCookMediaCache.cacheXFile(imageFile);
        nextImageUrl = imageFile.path;
      }
    } else if (clearImage) {
      nextImageUrl = '';
    }

    if (api.isConfigured) {
      final payload = item.toApiPayload(
        resolvedImageUrlOverride: nextImageUrl ?? item.imageUrl,
      );
      if (clearImage) {
        payload['imageUrl'] = '';
      }
      try {
        if (item.id.startsWith('offline-')) {
          throw Exception('offline item');
        }
        final saved = await api.updateFridgeItem(item.id, payload);
        final synced = FridgeItem.fromJson(saved, baseUrl: api.baseUrl);
        item.name = synced.name;
        item.quantity = synced.quantity;
        item.unit = synced.unit;
        item.category = synced.category;
        item.expiry = synced.expiry;
        item.addedDate = synced.addedDate ?? item.addedDate;
        item.imageUrl = synced.imageUrl;
        item.foodId = synced.foodId;
        item.weightGrams = synced.weightGrams;
        item.cookingState = synced.cookingState;
        item.caloriesPer100g = synced.caloriesPer100g;
        item.proteinPer100g = synced.proteinPer100g;
        item.carbPer100g = synced.carbPer100g;
        item.fatPer100g = synced.fatPer100g;
        item.fiberPer100g = synced.fiberPer100g;
        item.sugarPer100g = synced.sugarPer100g;
        item.sodiumMgPer100g = synced.sodiumMgPer100g;
      } catch (e) {
        final msg = e.toString().toLowerCase();
        if (msg.contains('quá hạn') || msg.contains('hết hạn')) {
          rethrow;
        }
        if (isLoggedIn) {
          pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
            'type': 'fridge_update',
            'itemId': item.id,
            'payload': payload,
          });
        }
      }
    } else {
      if (clearImage) {
        item.imageUrl = null;
      } else if (nextImageUrl != null && nextImageUrl.isNotEmpty) {
        item.imageUrl = nextImageUrl;
      }
    }
    purgeExpiredFridgeItemsLocally();
    await _offlineSync.saveFridgeSnapshot(fridgeItems);
    notifyListeners();
  }

  Future<void> removeFridgeItem(String id) async {
    if (api.isConfigured) {
      try {
        if (id.startsWith('offline-')) {
          throw Exception('offline item');
        }
        await api.deleteFridgeItem(id);
      } catch (_) {
        if (isLoggedIn) {
          pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
            'type': 'fridge_delete',
            'itemId': id,
          });
        }
      }
    }
    fridgeItems.removeWhere((e) => e.id == id);
    await _offlineSync.saveFridgeSnapshot(fridgeItems);
    notifyListeners();
  }

  /// Tự cập nhật tủ lạnh và trừ số lượng nguyên liệu sau khi nấu xong món ăn.
  Future<String> consumeAfterCooking(Recipe recipe, {int? servings}) async {
    final targetServings = (servings != null && servings > 0) ? servings : recipe.servings;
    final usedPayload = recipe.ingredients
        .map((ing) => {
              'name': ing.name,
              'amount': ing.amountForServings(targetServings, recipe.servings),
              'unit': ing.unit,
            })
        .toList();

    if (api.isConfigured) {
      final isUuid = RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(recipe.id);
      final res = await api.consumeFridgeIngredients(
        recipeId: isUuid ? recipe.id : null,
        servings: isUuid ? targetServings : null,
        ingredients: isUuid ? null : usedPayload,
      );
      final rawItems = res['items'] as List<dynamic>? ?? [];
      fridgeItems = rawItems
          .map((e) => FridgeItem.fromJson(e as Map<String, dynamic>, baseUrl: api.baseUrl))
          .toList();
      notifyListeners();
      return (res['message'] ?? 'Đã cập nhật lại tủ lạnh sau khi nấu!').toString();
    }

    // Chế độ offline/demo: trừ trực tiếp theo hạn sử dụng gần nhất trước (FEFO)
    int touched = 0;
    final sorted = List<FridgeItem>.from(fridgeItems)
      ..sort((a, b) => a.expiry.compareTo(b.expiry));
    final toRemove = <String>{};

    for (final ing in recipe.ingredients) {
      final needed = ing.amountForServings(targetServings, recipe.servings);
      for (final item in sorted) {
        if (toRemove.contains(item.id)) continue;
        if (KitchenFormatter.namesOverlap(item.name, ing.name)) {
          final deductQty =
              KitchenFormatter.convertQuantity(needed, ing.unit, item.unit) ?? needed;
          touched++;
          if (item.quantity <= deductQty + 0.0005) {
            toRemove.add(item.id);
          } else {
            item.quantity = double.parse((item.quantity - deductQty).toStringAsFixed(2));
          }
          break;
        }
      }
    }
    fridgeItems.removeWhere((e) => toRemove.contains(e.id));
    await markRecipeCompletedManually(recipe, silent: true);
    notifyListeners();
    return touched == 0
        ? 'Không tìm thấy nguyên liệu trùng khớp trong tủ lạnh để trừ.'
        : 'Đã tự động trừ $touched nguyên liệu sau khi nấu món "${recipe.name}".';
  }

  List<String> lastAutoRemovedExpiredNames = [];
  Map<String, dynamic>? lastFridgeHealthContext;

  /// Tự động xóa nguyên liệu đã quá hạn sử dụng (lố ngày, daysLeft < 0) khỏi tủ lạnh.
  List<String> purgeExpiredFridgeItemsLocally() {
    final expired = fridgeItems.where((i) => i.isExpired).toList();
    if (expired.isEmpty) return const [];
    final names = expired.map((e) => e.name).toList();
    fridgeItems.removeWhere((i) => i.isExpired);
    lastAutoRemovedExpiredNames = names;
    return names;
  }

  Future<void> refreshFridge() async {
    if (api.isConfigured) {
      final body = await api.getFridgeItemsResponse();
      final raw = (body['items'] as List<dynamic>? ?? []);
      lastAutoRemovedExpiredNames = ((body['autoRemovedExpiredNames'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList();
      fridgeItems = raw
          .map((f) => FridgeItem.fromJson(f as Map<String, dynamic>, baseUrl: api.baseUrl))
          .where((f) => !f.isExpired)
          .toList();
      await _offlineSync.saveFridgeSnapshot(fridgeItems);
    } else {
      purgeExpiredFridgeItemsLocally();
      await _offlineSync.saveFridgeSnapshot(fridgeItems);
    }
    notifyListeners();
  }

  void syncFridgeFromRawJson(List<dynamic> rawItems) {
    fridgeItems = rawItems
        .whereType<Map<String, dynamic>>()
        .map((e) => FridgeItem.fromJson(e, baseUrl: api.baseUrl))
        .where((e) => !e.isExpired)
        .toList();
    notifyListeners();
  }

  Future<List<FridgeRecipeSuggestion>> fetchFridgeSuggestions({
    bool prioritizeExpiring = true,
  }) async {
    if (api.isConfigured) {
      final res = await api.getFridgeRecipeSuggestions(
        prioritizeExpiring: prioritizeExpiring,
      );
      if (res['healthContext'] is Map<String, dynamic>) {
        lastFridgeHealthContext = Map<String, dynamic>.from(res['healthContext'] as Map);
      }
      final raw = res['suggestions'] as List<dynamic>? ?? [];
      return raw
          .map((e) => FridgeRecipeSuggestion.fromJson(
                e as Map<String, dynamic>,
                baseUrl: api.baseUrl,
              ))
          .toList();
    }

    // Fallback offline: tự xóa hết hạn, lọc dị ứng từ hồ sơ cá nhân/gia đình & tính khớp công thức
    purgeExpiredFridgeItemsLocally();
    final usable = fridgeItems.where((i) => !i.isExpired).toList();
    final excludedAllergies = allFamilyExcludedIngredients;
    int excludedCount = 0;
    final results = <FridgeRecipeSuggestion>[];
    for (final r in recipes) {
      if (excludedAllergies.isNotEmpty &&
          DietaryMatcher.findConflictingTerms(r, excludedAllergies).isNotEmpty) {
        excludedCount++;
        continue;
      }
      final matched = <String>[];
      final expiring = <String>[];
      final missing = <String>[];
      for (final ing in r.ingredients) {
        final ingLow = ing.name.toLowerCase();
        final hit = usable.cast<FridgeItem?>().firstWhere(
              (f) => f != null && (f.name.toLowerCase().contains(ingLow) || ingLow.contains(f.name.toLowerCase())),
              orElse: () => null,
            );
        if (hit != null) {
          matched.add(hit.name);
          if (hit.isExpiringSoon) expiring.add(hit.name);
        } else {
          missing.add(ing.name);
        }
      }
      if (matched.isEmpty) continue;
      final ratio = matched.length / (r.ingredients.isEmpty ? 1 : r.ingredients.length);
      final badge = expiring.isNotEmpty
          ? 'Ưu tiên dùng nguyên liệu sắp hết hạn'
          : (missing.isEmpty ? 'Đủ nguyên liệu nấu ngay' : 'Tận dụng đồ còn dư');
      results.add(FridgeRecipeSuggestion(
        recipeId: r.id,
        name: r.name,
        category: r.category,
        minutes: r.minutes,
        difficulty: r.difficulty,
        cost: r.cost,
        servings: r.servings,
        imageUrl: r.imageUrl,
        matchedIngredients: matched,
        expiringMatchedIngredients: expiring,
        missingIngredients: missing,
        matchRatio: ratio,
        badge: badge,
      ));
    }
    lastFridgeHealthContext = {
      'hasHealthProfile': excludedAllergies.isNotEmpty,
      'excludedAllergyCount': excludedCount,
      'allergies': excludedAllergies.toList(),
    };
    results.sort((a, b) {
      final scoreA = a.matchRatio * 100 + (prioritizeExpiring ? a.expiringMatchedIngredients.length * 45 : 0);
      final scoreB = b.matchRatio * 100 + (prioritizeExpiring ? b.expiringMatchedIngredients.length * 45 : 0);
      return scoreB.compareTo(scoreA);
    });
    return results;
  }

  Future<List<LeftoverDishIdea>> fetchLeftoverIdeas() async {
    if (api.isConfigured) {
      final res = await api.generateLeftoverDishIdeas();
      final raw = res['ideas'] as List<dynamic>? ?? [];
      return raw
          .map((e) => LeftoverDishIdea.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    final names = fridgeItems.where((e) => !e.isExpired).map((e) => e.name).toList();
    if (names.isEmpty) return [];
    return [
      LeftoverDishIdea(
        name: 'Món xào/trộn tận dụng ${names.take(3).join(", ")}',
        reason: 'Tận dụng nguyên liệu đang có trong tủ lạnh để chống lãng phí.',
        usedIngredients: names.take(3).toList(),
        minutes: 15,
        quickSteps: 'Sơ chế sạch nguyên liệu, xào hoặc áp chảo nhanh với chút gia vị cho vừa miệng.',
        source: 'SmartCook Demo',
      ),
    ];
  }

  // AI Recognition Flow
  Future<List<FridgeItem>> recognizeIngredients(XFile image) async {
    if (api.isConfigured) {
      final res = await api.recognizeIngredients(image);
      final rawItems = res['suggestedItems'] as List<dynamic>? ?? [];
      return rawItems
          .map((r) => FridgeItem.fromJson(r as Map<String, dynamic>, baseUrl: api.baseUrl))
          .toList();
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      return [
        FridgeItem(id: 'ai-1', name: 'Cà chua bi', quantity: 4, unit: 'quả', expiry: DateTime.now().add(const Duration(days: 5)), category: 'Rau củ'),
        FridgeItem(id: 'ai-2', name: 'Trứng gà tươi', quantity: 6, unit: 'quả', expiry: DateTime.now().add(const Duration(days: 10)), category: 'Thực phẩm'),
        FridgeItem(id: 'ai-3', name: 'Cải thìa', quantity: 300, unit: 'g', expiry: DateTime.now().add(const Duration(days: 2)), category: 'Rau củ'),
      ];
    }
  }

  Future<void> saveConfirmedIngredients(List<FridgeItem> items) async {
    for (final item in items) {
      await addFridgeItem(item);
    }
  }

  // Shopping (hỗ trợ Offline-First Cache + hàng đợi đồng bộ khi mất mạng tạm thời)
  Future<void> addShoppingItem(
    String name,
    double amount,
    String unit,
    int price, {
    String? sourceNote,
  }) async {
    if (api.isConfigured) {
      try {
        final saved = await api.addShoppingItem(
          name,
          amount,
          unit,
          price,
          sourceNote: sourceNote,
        );
        shoppingItems.insert(0, ShoppingItem.fromJson(saved));
        await _offlineSync.saveShoppingSnapshot(shoppingItems);
        unawaited(_syncAndroidHomeWidget());
        notifyListeners();
        return;
      } catch (_) {}
    }
    final tempId = 'offline-${DateTime.now().microsecondsSinceEpoch}';
    shoppingItems.insert(
      0,
      ShoppingItem(
        id: tempId,
        name: name,
        amount: amount,
        unit: unit,
        price: price,
        sourceNote: sourceNote,
      ),
    );
    await _offlineSync.saveShoppingSnapshot(shoppingItems);
    if (api.isConfigured && isLoggedIn) {
      pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
        'type': 'shopping_add',
        'itemId': tempId,
        'name': name,
        'amount': amount,
        'unit': unit,
        'price': price,
        if (sourceNote != null) 'sourceNote': sourceNote,
      });
    }
    unawaited(_syncAndroidHomeWidget());
    notifyListeners();
  }

  Future<void> enqueueOfflineDiaryAdd({
    required String clientTempId,
    required Map<String, dynamic> payload,
  }) async {
    if (!api.isConfigured || !isLoggedIn) return;
    pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
      'type': 'food_diary_add',
      'itemId': clientTempId,
      'payload': payload,
    });
    notifyListeners();
  }

  Future<void> enqueueOfflineDiaryDelete(String entryId) async {
    if (!api.isConfigured || !isLoggedIn) return;
    pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
      'type': 'food_diary_delete',
      'itemId': entryId,
    });
    notifyListeners();
  }

  Future<void> enqueueOfflineRecipeComplete(Map<String, dynamic> payload) async {
    if (!api.isConfigured || !isLoggedIn) return;
    final sid = payload['cookingSessionId']?.toString() ?? 'cook-${DateTime.now().microsecondsSinceEpoch}';
    pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
      'type': 'recipe_cooking_complete',
      'itemId': sid,
      'payload': payload,
    });
    notifyListeners();
  }

  Future<void> clearShoppingItems({bool boughtOnly = false}) async {
    if (api.isConfigured) {
      await api.clearShoppingItems(boughtOnly: boughtOnly);
    }
    if (boughtOnly) {
      shoppingItems.removeWhere((e) => e.bought);
    } else {
      shoppingItems.clear();
    }
    await _offlineSync.saveShoppingSnapshot(shoppingItems);
    notifyListeners();
  }

  Future<void> toggleBought(ShoppingItem item) async {
    if (!_togglingShoppingIds.add(item.id)) return;
    item.bought = !item.bought;
    notifyListeners();
    try {
      await _offlineSync.saveShoppingSnapshot(shoppingItems);
      if (api.isConfigured) {
        try {
          if (item.id.startsWith('offline-')) {
            throw Exception('offline item');
          }
          await api.toggleShoppingItem(item.id);
        } catch (_) {
          if (isLoggedIn) {
            pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
              'type': 'shopping_toggle',
              'itemId': item.id,
            });
            notifyListeners();
          }
        }
      }
    } finally {
      _togglingShoppingIds.remove(item.id);
    }
  }

  Future<void> updateShoppingItemPrice(ShoppingItem item, int? actualPrice) async {
    item.actualPrice = actualPrice != null && actualPrice >= 0 ? actualPrice : null;
    notifyListeners();
    await _offlineSync.saveShoppingSnapshot(shoppingItems);
    if (api.isConfigured) {
      try {
        if (item.id.startsWith('offline-')) {
          throw Exception('offline item');
        }
        final saved = await api.updateShoppingItemPrice(item.id, item.actualPrice);
        item.actualPrice = (saved['actualPrice'] as num?)?.toInt();
        await _offlineSync.saveShoppingSnapshot(shoppingItems);
        unawaited(refreshLearnedPrices());
        notifyListeners();
      } catch (_) {
        if (isLoggedIn) {
          pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
            'type': 'shopping_price',
            'itemId': item.id,
            'actualPrice': item.actualPrice,
          });
          notifyListeners();
        }
      }
    }
  }

  Future<void> updateShoppingItemQuantity(
    ShoppingItem item,
    double newAmount, {
    String? unit,
  }) async {
    if (newAmount <= 0) return;
    final prevAmount = item.amount;
    if (item.price > 0 && prevAmount > 0) {
      final scaled = ((item.price * (newAmount / prevAmount)) / 1000).round() * 1000;
      item.price = scaled.clamp(1000, 2000000);
    }
    item.amount = double.parse(newAmount.toStringAsFixed(2));
    if (unit != null && unit.trim().isNotEmpty) {
      item.unit = unit.trim();
    }
    notifyListeners();
    await _offlineSync.saveShoppingSnapshot(shoppingItems);
    if (api.isConfigured) {
      try {
        if (item.id.startsWith('offline-')) {
          throw Exception('offline item');
        }
        final saved = await api.updateShoppingItem(
          item.id,
          amount: item.amount,
          unit: item.unit,
          price: item.price,
        );
        item.amount = (saved['amount'] as num?)?.toDouble() ?? item.amount;
        item.unit = (saved['unit'] ?? item.unit).toString();
        item.price = (saved['price'] as num?)?.toInt() ?? item.price;
        await _offlineSync.saveShoppingSnapshot(shoppingItems);
        notifyListeners();
      } catch (_) {
        if (isLoggedIn) {
          pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
            'type': 'shopping_update',
            'itemId': item.id,
            'amount': item.amount,
            'unit': item.unit,
            'price': item.price,
          });
          notifyListeners();
        }
      }
    }
  }

  Future<void> replaceShoppingItemWithSubstitute(
    ShoppingItem item,
    String newName,
    int newPrice,
  ) async {
    item.name = newName.trim();
    item.price = newPrice <= 0 ? 0 : (newPrice < 1000 ? 1000 : newPrice);
    item.actualPrice = null;
    notifyListeners();
    await _offlineSync.saveShoppingSnapshot(shoppingItems);
    if (api.isConfigured) {
      try {
        final saved = await api.updateShoppingItem(
          item.id,
          name: item.name,
          price: item.price,
        );
        item.name = (saved['name'] ?? item.name).toString();
        item.price = (saved['price'] as num?)?.toInt() ?? item.price;
        await _offlineSync.saveShoppingSnapshot(shoppingItems);
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<int> deductFridgeMatchesFromShopping() async {
    final activeFridge = fridgeItems.where((f) => !f.isExpired).toList();
    if (activeFridge.isEmpty) return 0;

    final matches = shoppingItems.where((s) {
      if (s.bought) return false;
      return activeFridge.any((f) => MealPlanner.namesOverlap(s.name, f.name));
    }).toList();

    for (final m in matches) {
      if (api.isConfigured) {
        try {
          await api.deleteShoppingItem(m.id);
        } catch (_) {}
      }
      shoppingItems.removeWhere((e) => e.id == m.id);
    }
    if (matches.isNotEmpty) {
      notifyListeners();
    }
    return matches.length;
  }

  Future<void> removeShoppingItem(String id) async {
    shoppingItems.removeWhere((e) => e.id == id);
    notifyListeners();
    await _offlineSync.saveShoppingSnapshot(shoppingItems);
    if (api.isConfigured) {
      try {
        if (id.startsWith('offline-')) {
          pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
            'type': 'shopping_delete',
            'itemId': id,
          });
          notifyListeners();
          return;
        }
        await api.deleteShoppingItem(id);
      } catch (_) {
        if (isLoggedIn) {
          pendingOfflineOpsCount = await _offlineSync.enqueuePendingOp({
            'type': 'shopping_delete',
            'itemId': id,
          });
          notifyListeners();
        }
      }
    }
  }

  Future<int> syncPendingOfflineOperations() async {
    if (!api.isConfigured || !isLoggedIn) return 0;
    final queue = await _offlineSync.loadPendingOps();
    if (queue.isEmpty) {
      if (pendingOfflineOpsCount != 0) {
        pendingOfflineOpsCount = 0;
        notifyListeners();
      }
      return 0;
    }

    int applied = 0;
    final remaining = <Map<String, dynamic>>[];
    final idMap = <String, String>{};

    for (final rawOp in queue) {
      final op = Map<String, dynamic>.from(rawOp);
      final type = op['type']?.toString() ?? '';
      var itemId = op['itemId']?.toString() ?? '';
      if (idMap.containsKey(itemId)) {
        itemId = idMap[itemId]!;
      }

      try {
        if (type == 'shopping_add') {
          final saved = await api.addShoppingItem(
            (op['name'] ?? 'Nguyên liệu').toString(),
            (op['amount'] as num?)?.toDouble() ?? 1.0,
            (op['unit'] ?? 'phần').toString(),
            (op['price'] as num?)?.toInt() ?? 0,
            sourceNote: op['sourceNote']?.toString(),
          );
          final realId = saved['id']?.toString();
          if (realId != null && realId.isNotEmpty && itemId.isNotEmpty) {
            idMap[itemId] = realId;
          }
          applied++;
        } else if (type == 'shopping_toggle' && itemId.isNotEmpty) {
          await api.toggleShoppingItem(itemId);
          applied++;
        } else if (type == 'shopping_price' && itemId.isNotEmpty) {
          await api.updateShoppingItemPrice(itemId, (op['actualPrice'] as num?)?.toInt());
          applied++;
        } else if (type == 'shopping_update' && itemId.isNotEmpty) {
          await api.updateShoppingItem(
            itemId,
            amount: (op['amount'] as num?)?.toDouble(),
            unit: op['unit']?.toString(),
            price: (op['price'] as num?)?.toInt(),
          );
          applied++;
        } else if (type == 'shopping_delete' && itemId.isNotEmpty) {
          await api.deleteShoppingItem(itemId);
          applied++;
        } else if (type == 'fridge_add' && op['payload'] is Map) {
          final saved = await api.addFridgeItem(Map<String, dynamic>.from(op['payload'] as Map));
          final realId = saved['id']?.toString();
          if (realId != null && realId.isNotEmpty && itemId.isNotEmpty) {
            idMap[itemId] = realId;
          }
          applied++;
        } else if (type == 'fridge_update' && itemId.isNotEmpty && op['payload'] is Map) {
          await api.updateFridgeItem(itemId, Map<String, dynamic>.from(op['payload'] as Map));
          applied++;
        } else if (type == 'fridge_delete' && itemId.isNotEmpty) {
          await api.deleteFridgeItem(itemId);
          applied++;
        } else if (type == 'food_diary_add' && op['payload'] is Map) {
          final body = Map<String, dynamic>.from(op['payload'] as Map);
          final resp = await api.client
              .post(
                Uri.parse('${api.baseUrl}/api/nutrition/diary'),
                headers: {
                  'Content-Type': 'application/json; charset=utf-8',
                  if (api.accessToken != null && api.accessToken!.isNotEmpty)
                    'Authorization': 'Bearer ${api.accessToken}',
                },
                body: jsonEncode(body),
              )
              .timeout(const Duration(seconds: 15));
          if (resp.statusCode >= 400) {
            throw Exception('Sync diary add failed (${resp.statusCode})');
          }
          applied++;
        } else if (type == 'food_diary_delete' && itemId.isNotEmpty) {
          if (!itemId.startsWith('offline-')) {
            await NutritionApi(api).deleteDiaryEntry(itemId);
          }
          applied++;
        } else if (type == 'learning_lesson_complete' && itemId.isNotEmpty) {
          await api.completeLessonRemote(itemId);
          applied++;
        } else if (type == 'recipe_cooking_complete' && op['payload'] is Map) {
          final p = Map<String, dynamic>.from(op['payload'] as Map);
          await NutritionApi(api).completeCooking(
            cookingSessionId: (p['cookingSessionId'] ?? itemId).toString(),
            recipeId: (p['recipeId'] ?? '').toString(),
            recipeName: (p['recipeName'] ?? 'Món ăn').toString(),
            cookedServings: (p['cookedServings'] as num?)?.toInt() ?? 1,
            eatenServings: (p['eatenServings'] as num?)?.toDouble() ?? 1.0,
            mealType: (p['mealType'] ?? 'trua').toString(),
            deductFridge: p['deductFridge'] == true,
            saveToDiary: p['saveToDiary'] == true,
            customIngredients: (p['customIngredients'] as List?)
                ?.whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList(),
          );
          applied++;
        }
      } catch (_) {
        op['itemId'] = itemId;
        remaining.add(op);
      }
    }

    await _offlineSync.savePendingOps(remaining);
    pendingOfflineOpsCount = remaining.length;
    if (applied > 0) {
      lastOfflineSyncedAt = DateTime.now();
      try {
        final remoteShopping = await api.getShoppingItems();
        shoppingItems = remoteShopping
            .map((s) => ShoppingItem.fromJson(s as Map<String, dynamic>))
            .toList();
        await _offlineSync.saveShoppingSnapshot(shoppingItems);
        await refreshFridge();
        await refreshLearningOverview();
        unawaited(_syncAndroidHomeWidget());
      } catch (_) {}
    }
    notifyListeners();
    return applied;
  }

  Future<int> syncSmartNotificationReminders() async {
    if (!api.isConfigured || !isLoggedIn) return 0;
    try {
      await smartCookKitchenPlatform.ensureNotificationPermission();
      final res = await kitchenApi.syncNotificationReminders();
      final list = (res['notifications'] as List<dynamic>? ?? []);
      if (list.isNotEmpty) {
        notifications = list.map((n) => AppNotification.fromJson(n as Map<String, dynamic>)).toList();
        await _dispatchUnreadLocalNotifications();
        notifyListeners();
      }
      return (res['createdCount'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _dispatchUnreadLocalNotifications() async {
    int sent = 0;
    for (final n in notifications) {
      if (n.isRead || sent >= 2) continue;
      if (!_locallyNotifiedIds.add(n.id)) continue;
      await smartCookKitchenPlatform.showLocalReminder(
        id: n.id.hashCode & 0x7fffffff,
        title: n.title,
        body: n.content,
      );
      sent++;
    }
  }

  Future<void> removeShoppingGroup(List<ShoppingItem> items) async {
    if (items.isEmpty) return;
    final ids = items.map((e) => e.id).toSet();
    if (api.isConfigured) {
      for (int i = 0; i < items.length; i += 8) {
        final chunk = items.skip(i).take(8).toList();
        await Future.wait(
          chunk.map((item) async {
            try {
              await api.deleteShoppingItem(item.id);
            } catch (_) {}
          }),
        );
      }
    }
    shoppingItems.removeWhere((e) => ids.contains(e.id));
    notifyListeners();
  }

  Future<int> transferBoughtToFridge() async {
    int count = 0;
    if (api.isConfigured) {
      try {
        count = await api.addBoughtToFridge();
        await syncAllFromServer();
        return count;
      } catch (_) {}
    }
    final bought = shoppingItems.where((e) => e.bought).toList();
    final now = DateTime.now();
    for (final b in bought) {
      FridgeItem? existing;
      double addQty = b.amount;
      for (final f in fridgeItems) {
        if (f.isExpired) continue;
        if (!KitchenFormatter.namesOverlap(f.name, b.name)) continue;
        final converted = KitchenFormatter.convertQuantity(b.amount, b.unit, f.unit);
        if (converted != null) {
          existing = f;
          addQty = converted;
          break;
        }
      }
      if (existing != null) {
        existing.quantity = double.parse((existing.quantity + addQty).toStringAsFixed(2));
      } else {
        fridgeItems.add(FridgeItem(
          id: '${now.microsecondsSinceEpoch}-$count',
          name: b.name,
          quantity: b.amount,
          unit: b.unit,
          addedDate: now,
          expiry: now.add(const Duration(days: 4)),
        ));
      }
      count++;
    }
    shoppingItems.removeWhere((e) => e.bought);
    notifyListeners();
    return count;
  }

  // Planner
  List<Recipe> _recipesForMealPlan({
    required bool applyFamilyFilter,
    required List<String> extraNotes,
  }) {
    if (!applyFamilyFilter || !hasFamilyPersonalization) return recipes;
    final strictMatches = recipes.where(recipeFitsFamily).toList();
    if (strictMatches.length >= 3) {
      extraNotes.add('Đã tự động lọc thực đơn phù hợp hồ sơ gia đình & loại trừ nguyên liệu dị ứng/không thích.');
      return strictMatches;
    }
    final allergySafe = recipes
        .where((r) => DietaryMatcher.matchesFamilyProfile(
              r,
              requiredAudiences: allFamilySpecialAudiences,
              requiredDiets: const {},
              excludedTerms: allFamilyAllergies,
            ))
        .toList();
    if (allergySafe.isNotEmpty) {
      extraNotes.add(
        'Một số tiêu chí khẩu vị quá chặt nên đã mở rộng nhẹ (vẫn tuyệt đối tránh nguyên liệu dị ứng & nhóm nhạy cảm).',
      );
      return allergySafe;
    }
    return recipes;
  }

  void generateMealPlan(
    int budget, {
    int memberCount = 3,
    int? maxMinutes,
    bool preferFridge = true,
    bool applyFamilyFilter = true,
    bool syncShopping = true,
    bool budgetSaver = false,
    String scope = 'week',
    int selectedDayIndex = 0,
    int? seed,
  }) {
    final safeScope = scope == 'day' ? 'day' : 'week';
    if (safeScope == 'week') {
      weeklyBudget = budget;
    } else {
      mealPlanDailyBudget = budget;
    }
    mealPlanScope = safeScope;
    servings = memberCount;
    mealPlanMaxMinutes = maxMinutes;
    mealPlanPreferFridge = preferFridge;
    mealPlanApplyFamilyFilter = applyFamilyFilter;
    mealPlanBudgetSaver = budgetSaver;

    final extraNotes = <String>[];
    final candidateRecipes = _recipesForMealPlan(
      applyFamilyFilter: applyFamilyFilter,
      extraNotes: extraNotes,
    );

    late MealPlanResult plan;
    if (safeScope == 'day') {
      final safeDay = selectedDayIndex.clamp(0, MealPlanner.daysInWeek - 1);
      final basePlan = (mealPlan != null && mealPlan!.days.length == MealPlanner.daysInWeek)
          ? mealPlan!
          : MealPlanner.generate(
              recipes: candidateRecipes,
              fridge: fridgeItems,
              budget: weeklyBudget,
              members: memberCount,
              maxMinutes: maxMinutes,
              preferFridge: preferFridge,
              budgetSaver: budgetSaver,
              seed: seed,
            );
      final updatedDays = [
        for (final d in basePlan.days) List<PlannedMeal>.from(d),
      ];
      final effectiveSeed = seed ?? DateTime.now().microsecondsSinceEpoch;
      final newDayMeals = MealPlanner.generateSingleDay(
        day: safeDay,
        recipes: candidateRecipes,
        fridge: fridgeItems,
        dailyBudget: budget,
        members: memberCount,
        maxMinutes: maxMinutes,
        preferFridge: preferFridge,
        budgetSaver: budgetSaver,
        existingPlan: basePlan,
        seed: effectiveSeed,
      );
      updatedDays[safeDay] = newDayMeals;

      final dayNames = ['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'CN'];
      final savCost = newDayMeals.fold<int>(0, (s, m) => s + m.cost);
      String formatDots(int v) {
        final s = v.abs().toString();
        final b = StringBuffer();
        for (int i = 0; i < s.length; i++) {
          b.write(s[i]);
          final rem = s.length - i;
          if (rem > 1 && rem % 3 == 1) b.write('.');
        }
        return '${v < 0 ? '-' : ''}${b.toString()} đ';
      }

      final dayNotes = <String>[
        ...extraNotes,
        'Đã cập nhật thực đơn riêng cho ${dayNames[safeDay]} (ngân sách ngày: ${formatDots(budget)}).',
      ];
      if (savCost > budget) {
        dayNotes.add(
          'Ngân sách ngày ${dayNames[safeDay]} (${formatDots(budget)}) chưa đủ cho 3 bữa rẻ nhất hiện có (${formatDots(savCost)}, vượt ${formatDots(savCost - budget)}).',
        );
      }
      if (budgetSaver) {
        final stdDay = MealPlanner.generateSingleDay(
          day: safeDay,
          recipes: candidateRecipes,
          fridge: fridgeItems,
          dailyBudget: budget,
          members: memberCount,
          maxMinutes: maxMinutes,
          preferFridge: preferFridge,
          budgetSaver: false,
          existingPlan: basePlan,
          seed: effectiveSeed,
        );
        final stdCost = stdDay.fold<int>(0, (s, m) => s + m.cost);
        final diff = stdCost - savCost;
        if (diff > 0) {
          dayNotes.add('Chế độ tiết kiệm: giảm khoảng ${formatDots(diff)} so với thực đơn thường.');
        } else {
          dayNotes.add('Chế độ tiết kiệm: đã ưu tiên tối đa các món chi phí thấp.');
        }
      }
      plan = MealPlanResult(
        days: updatedDays,
        budget: weeklyBudget,
        members: memberCount,
        maxMinutes: maxMinutes,
        preferFridge: preferFridge,
        budgetSaver: budgetSaver,
        notes: dayNotes,
      );
    } else {
      plan = MealPlanner.generate(
        recipes: candidateRecipes,
        fridge: fridgeItems,
        budget: budget,
        members: memberCount,
        maxMinutes: maxMinutes,
        preferFridge: preferFridge,
        budgetSaver: budgetSaver,
        seed: seed,
      );
      if (extraNotes.isNotEmpty) {
        plan.notes.insertAll(0, extraNotes);
      }
    }

    mealPlan = plan;
    plannedRecipes = plan.uniqueRecipes;
    _saveMealPlanToServer(plan, scope: safeScope);

    if (syncShopping) {
      addMealPlanToShopping(dayIndex: safeScope == 'day' ? selectedDayIndex : null);
    }
    notifyListeners();
  }

  /// Thêm nhanh 1 món (ví dụ từ AI RecipeVisualCard) vào ngày & bữa chỉ định trong Thực đơn.
  Future<void> addSingleRecipeToMealPlan(
    Recipe recipe, {
    MealSlot slot = MealSlot.dinner,
    int dayIndex = 0,
  }) async {
    final safeDay = dayIndex.clamp(0, MealPlanner.daysInWeek - 1);
    final baseDays = (mealPlan != null && mealPlan!.days.length == MealPlanner.daysInWeek)
        ? [for (final d in mealPlan!.days) List<PlannedMeal>.from(d)]
        : List.generate(MealPlanner.daysInWeek, (_) => <PlannedMeal>[]);

    final dayMeals = baseDays[safeDay];
    dayMeals.removeWhere((m) => m.slot == slot && m.recipe.id == recipe.id);
    dayMeals.add(PlannedMeal(
      day: safeDay,
      slot: slot,
      recipe: recipe,
      cost: recipe.costForServings(servings),
    ));

    final updated = MealPlanResult(
      days: baseDays,
      budget: weeklyBudget,
      members: servings,
      maxMinutes: mealPlanMaxMinutes,
      preferFridge: mealPlanPreferFridge,
      budgetSaver: mealPlanBudgetSaver,
      label: mealPlan?.label ?? 'Thực đơn tuần',
      notes: [
        'Đã thêm "${recipe.name}" vào thực đơn.',
        ...?mealPlan?.notes.take(4),
      ],
    );
    mealPlan = updated;
    plannedRecipes = updated.uniqueRecipes;
    notifyListeners();
    await _saveMealPlanToServer(updated, scope: mealPlanScope);
  }

  /// Tải & kiểm duyệt ảnh AI Vision cho tác giả công thức.
  Future<String> uploadAndVerifyAuthorRecipeImage(String recipeId, XFile file) async {
    if (!api.isConfigured) {
      throw Exception('Cần kết nối máy chủ để xác minh ảnh.');
    }
    final res = await api.uploadAuthorRecipeImage(recipeId, file);
    await _refreshRecipesCatalogFromServer();
    final result = res['result'] as Map<String, dynamic>?;
    return result?['note']?.toString() ?? 'Đã cập nhật hình ảnh công thức.';
  }

  /// Tìm & kiểm duyệt ảnh thông minh cho công thức đang thiếu hoặc chờ xác minh.
  Future<String> curateAndVerifyRecipeImage(
    String recipeId, {
    bool forceRefresh = false,
  }) async {
    if (!api.isConfigured) {
      throw Exception('Cần kết nối máy chủ để tìm ảnh món ăn.');
    }
    final res = await api.curateRecipeImage(recipeId, forceRefresh: forceRefresh, allowAi: true);
    await _refreshRecipesCatalogFromServer();
    final result = res['result'] as Map<String, dynamic>?;
    return result?['note']?.toString() ?? 'Đã kiểm tra hình ảnh món ăn.';
  }

  Future<void> _refreshRecipesCatalogFromServer() async {
    if (!api.isConfigured) return;
    try {
      final list = await api.getRecipes();
      if (list.isNotEmpty) {
        recipes = list
            .map((r) => Recipe.fromJson(r as Map<String, dynamic>, baseUrl: api.baseUrl))
            .toList();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<int> addMealPlanToShopping({int? dayIndex}) async {
    final plan = mealPlan;
    if (plan == null) return 0;
    final aggregated = MealPlanner.aggregatedIngredients(
      plan,
      fridgeItems,
      dayIndex: dayIndex,
      availableStapleNames: availableStapleNames,
    ).where((e) => !e.inFridge && !e.inStaple).toList();
    final planNote = 'Thực đơn tuần (${plan.members} người)';
    if (api.isConfigured && isLoggedIn && aggregated.isNotEmpty) {
      try {
        final smartItems = aggregated.map((need) {
          final qty = (need.missingAmount != null && need.missingAmount! > 0)
              ? need.missingAmount!
              : need.amount;
          final snapped = KitchenFormatter.snapPracticalQuantity(
            qty,
            need.unit,
            ingredientName: need.name,
          );
          final roundedPrice = need.price <= 0
              ? estimateLearnedPriceVnd(need.name, amount: snapped.amount, unit: snapped.unit)
              : ((need.price / 1000).round() * 1000).clamp(2000, 500000);
          return {
            'name': need.name,
            'amount': double.parse(snapped.amount.toStringAsFixed(2)),
            'unit': snapped.unit,
            'estimatedPrice': roundedPrice,
            'sourceNote': planNote,
          };
        }).toList();
        await api.syncSmartShopping(
          smartItems,
          sourceType: 'meal_plan',
          replaceSameSource: true,
          deductFridge: true,
        );
        final remoteShopping = await api.getShoppingItems();
        shoppingItems = remoteShopping
            .map((s) => ShoppingItem.fromJson(s as Map<String, dynamic>))
            .toList();
        notifyListeners();
        return smartItems.length;
      } catch (_) {}
    }
    int added = 0;
    for (final need in aggregated) {
      final alreadyQueued = shoppingItems.any(
        (s) => !s.bought && MealPlanner.namesOverlap(s.name, need.name),
      );
      if (!alreadyQueued) {
        final qty = (need.missingAmount != null && need.missingAmount! > 0)
            ? need.missingAmount!
            : need.amount;
        final snapped = KitchenFormatter.snapPracticalQuantity(
          qty,
          need.unit,
          ingredientName: need.name,
        );
        final roundedPrice = need.price <= 0
            ? estimateLearnedPriceVnd(need.name, amount: snapped.amount, unit: snapped.unit)
            : ((need.price / 1000).round() * 1000).clamp(2000, 500000);
        final amount = double.parse(snapped.amount.toStringAsFixed(2));
        if (api.isConfigured) {
          await addShoppingItem(
            need.name,
            amount,
            snapped.unit,
            roundedPrice,
            sourceNote: planNote,
          );
        } else {
          shoppingItems.insert(
            0,
            ShoppingItem(
              id: '${DateTime.now().microsecondsSinceEpoch}-$added',
              name: need.name,
              amount: amount,
              unit: snapped.unit,
              price: roundedPrice,
              sourceNote: planNote,
              sourceType: 'meal_plan',
            ),
          );
        }
        added++;
      }
    }
    if (!api.isConfigured && added > 0) {
      notifyListeners();
    }
    return added;
  }

  /// Tạo bản XEM TRƯỚC thực đơn AI (không ghi đè kế hoạch chính thức cho đến khi người dùng xác nhận).
  Future<bool> generateAiMealPlanDraft(
    int budget, {
    int memberCount = 3,
    int? maxMinutes,
    bool preferFridge = true,
    bool applyFamilyFilter = true,
    bool budgetSaver = false,
    String scope = 'week',
    int selectedDayIndex = 0,
    bool includeSnack = false,
    int? seed,
  }) async {
    final safeScope = scope == 'day' ? 'day' : 'week';
    if (safeScope == 'week') {
      weeklyBudget = budget;
    } else {
      mealPlanDailyBudget = budget;
    }
    mealPlanScope = safeScope;
    servings = memberCount;
    mealPlanMaxMinutes = maxMinutes;
    mealPlanPreferFridge = preferFridge;
    mealPlanApplyFamilyFilter = applyFamilyFilter;
    mealPlanBudgetSaver = budgetSaver;

    mealPlanDraftLoading = true;
    mealPlanDraftError = null;
    notifyListeners();

    final weekKey = isoDateKey(selectedWeekMonday);
    final safeDay = selectedDayIndex.clamp(0, MealPlanner.daysInWeek - 1);

    try {
      if (api.isConfigured && isLoggedIn) {
        final res = await api.generateMealPlanDraft({
          'scope': safeScope,
          'daysCount': safeScope == 'day' ? 1 : 7,
          'mealsPerDay': includeSnack ? 4 : 3,
          'members': memberCount,
          'budget': safeScope == 'day' ? budget * 7 : budget,
          if (maxMinutes != null) 'maxMinutes': maxMinutes,
          'preferFridge': preferFridge,
          'budgetSaver': budgetSaver,
          'applyFamilyFilter': applyFamilyFilter,
          'weekStart': weekKey,
        });
        final planMap = res['plan'] as Map<String, dynamic>?;
        final parsed = planMap != null
            ? MealPlanResult.fromRemoteDto(planMap, catalogRecipes: recipes, isDraft: true)
            : null;
        if (parsed != null) {
          if (safeScope == 'day') {
            final baseDays = mealPlan != null && mealPlan!.days.length == 7
                ? [for (final d in mealPlan!.days) List<PlannedMeal>.from(d)]
                : List.generate(7, (_) => <PlannedMeal>[]);
            baseDays[safeDay] = [
              for (final m in parsed.days.first) m.copyWith(day: safeDay),
            ];
            draftMealPlan = parsed.copyWith(
              days: baseDays,
              weekStartDate: weekKey,
              isDraft: true,
            );
          } else {
            draftMealPlan = parsed.copyWith(weekStartDate: weekKey, isDraft: true);
          }
          mealPlanDraftLoading = false;
          notifyListeners();
          return true;
        }
      }

      // Offline / Demo / Fallback an toàn tôn trọng dị ứng & tủ lạnh thật
      final extraNotes = <String>[];
      final candidateRecipes = _recipesForMealPlan(
        applyFamilyFilter: applyFamilyFilter,
        extraNotes: extraNotes,
      );
      if (safeScope == 'day') {
        final baseDays = mealPlan != null && mealPlan!.days.length == 7
            ? [for (final d in mealPlan!.days) List<PlannedMeal>.from(d)]
            : List.generate(7, (_) => <PlannedMeal>[]);
        final dayMeals = MealPlanner.generateSingleDay(
          day: safeDay,
          recipes: candidateRecipes,
          fridge: fridgeItems,
          dailyBudget: budget,
          members: memberCount,
          maxMinutes: maxMinutes,
          preferFridge: preferFridge,
          budgetSaver: budgetSaver,
          existingPlan: mealPlan,
          seed: seed,
        );
        baseDays[safeDay] = dayMeals;
        draftMealPlan = MealPlanResult(
          days: baseDays,
          budget: weeklyBudget,
          members: memberCount,
          maxMinutes: maxMinutes,
          preferFridge: preferFridge,
          budgetSaver: budgetSaver,
          weekStartDate: weekKey,
          isDraft: true,
          label: 'Thực đơn ${['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'CN'][safeDay]}',
          notes: extraNotes,
        );
      } else {
        final gen = MealPlanner.generate(
          recipes: candidateRecipes,
          fridge: fridgeItems,
          budget: budget,
          members: memberCount,
          maxMinutes: maxMinutes,
          preferFridge: preferFridge,
          budgetSaver: budgetSaver,
          seed: seed,
        );
        draftMealPlan = gen.copyWith(
          weekStartDate: weekKey,
          isDraft: true,
          label: 'Thực đơn tuần ($memberCount người)',
          notes: [...extraNotes, ...gen.notes],
        );
      }
      mealPlanDraftLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      mealPlanDraftError = e.toString().replaceFirst('Exception: ', '');
      mealPlanDraftLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Đổi riêng 1 món trong bản xem trước AI (giữ nguyên toàn bộ các món khác).
  Future<({bool ok, String message})> swapDraftMeal(
    int dayIndex,
    int slotIndex, {
    int? seed,
  }) async {
    final draft = draftMealPlan;
    if (draft == null || dayIndex < 0 || dayIndex >= draft.days.length) {
      return (ok: false, message: 'Không tìm thấy bản xem trước thực đơn.');
    }
    if (slotIndex < 0 || slotIndex >= draft.days[dayIndex].length) {
      return (ok: false, message: 'Không tìm thấy bữa ăn cần đổi.');
    }
    final currentMeal = draft.days[dayIndex][slotIndex];
    final excludeIds = <String>{
      currentMeal.recipe.id,
      for (final m in draft.days[dayIndex]) m.recipe.id,
    };

    if (api.isConfigured && isLoggedIn) {
      try {
        final res = await api.generateMealPlanSlot({
          'mealType': currentMeal.slot.apiCode,
          'dayOrder': dayIndex,
          'members': draft.members,
          'budget': draft.budget,
          if (draft.maxMinutes != null) 'maxMinutes': draft.maxMinutes,
          'preferFridge': draft.preferFridge,
          'budgetSaver': draft.budgetSaver,
          'applyFamilyFilter': mealPlanApplyFamilyFilter,
          'currentRecipeId': currentMeal.recipe.id,
          'excludeRecipeIds': excludeIds.toList(),
        });
        if (res['found'] == true && res['slot'] is Map) {
          final replacement = MealPlanResult.plannedMealFromRemoteSlot(
            Map<String, dynamic>.from(res['slot'] as Map),
            catalogRecipes: recipes,
            members: draft.members,
          );
          final nextDays = [for (final d in draft.days) List<PlannedMeal>.from(d)];
          nextDays[dayIndex][slotIndex] = replacement;
          draftMealPlan = draft.copyWith(days: nextDays);
          notifyListeners();
          return (ok: true, message: 'Đã đổi sang món "${replacement.recipe.name}".');
        }
        return (
          ok: false,
          message: res['message']?.toString() ?? 'Không tìm thấy món thay thế phù hợp điều kiện hiện tại.',
        );
      } catch (_) {
        // Fallback sang bộ lọc cục bộ bên dưới
      }
    }

    final candidates = _recipesForMealPlan(
      applyFamilyFilter: mealPlanApplyFamilyFilter,
      extraNotes: [],
    );
    final replacement = MealPlanner.swap(
      plan: draft,
      day: dayIndex,
      slotIndex: slotIndex,
      recipes: candidates,
      fridge: fridgeItems,
      strictMaxMinutes: true,
      seed: seed,
    );
    if (replacement == null) {
      return (
        ok: false,
        message: 'Không tìm thấy món thay thế phù hợp ngân sách, thời gian nấu và bộ lọc dị ứng hiện tại.',
      );
    }
    final nextDays = [for (final d in draft.days) List<PlannedMeal>.from(d)];
    nextDays[dayIndex][slotIndex] = replacement;
    draftMealPlan = draft.copyWith(days: nextDays);
    notifyListeners();
    return (ok: true, message: 'Đã đổi sang món "${replacement.recipe.name}".');
  }

  void removeDraftMeal(int dayIndex, int slotIndex) {
    final draft = draftMealPlan;
    if (draft == null || dayIndex < 0 || dayIndex >= draft.days.length) return;
    if (slotIndex < 0 || slotIndex >= draft.days[dayIndex].length) return;
    final nextDays = [for (final d in draft.days) List<PlannedMeal>.from(d)];
    nextDays[dayIndex].removeAt(slotIndex);
    draftMealPlan = draft.copyWith(days: nextDays);
    notifyListeners();
  }

  void addRecipeToDraftMeal(
    Recipe recipe, {
    required int dayIndex,
    required MealSlot slot,
  }) {
    final draft = draftMealPlan;
    if (draft == null) return;
    final safeDay = dayIndex.clamp(0, draft.days.length - 1);
    final nextDays = [for (final d in draft.days) List<PlannedMeal>.from(d)];
    final matches = draft.preferFridge
        ? [
            for (final ing in recipe.ingredients)
              if (fridgeItems.any((f) => !f.isExpired && !f.isSpoiled && MealPlanner.namesOverlap(ing.name, f.name)))
                ing.name,
          ]
        : const <String>[];
    nextDays[safeDay].add(
      PlannedMeal(
        day: safeDay,
        slot: slot,
        recipe: recipe,
        cost: recipe.costForServings(draft.members),
        fridgeMatches: matches,
      ),
    );
    draftMealPlan = draft.copyWith(days: nextDays);
    notifyListeners();
  }

  void discardDraftMealPlan() {
    draftMealPlan = null;
    mealPlanDraftError = null;
    notifyListeners();
  }

  /// Xác nhận lưu bản xem trước AI vào kế hoạch tuần chính thức (chống bấm lưu trùng).
  Future<bool> confirmSaveDraftMealPlan({bool syncShoppingAfter = false}) async {
    final draft = draftMealPlan;
    if (draft == null || _savingMealPlan) return false;
    _savingMealPlan = true;
    try {
      final weekKey = draft.weekStartDate ?? isoDateKey(selectedWeekMonday);
      final saved = draft.copyWith(isDraft: false, weekStartDate: weekKey);
      mealPlan = saved;
      plannedRecipes = saved.uniqueRecipes;
      draftMealPlan = null;
      _weeklyMealPlans[weekKey] = saved;
      notifyListeners();
      await _saveMealPlanToServer(saved, scope: mealPlanScope);
      if (syncShoppingAfter) {
        await addMealPlanToShopping();
      }
      return true;
    } finally {
      _savingMealPlan = false;
      notifyListeners();
    }
  }

  /// Đổi một bữa cụ thể (sáng/trưa/tối/phụ) trong ngày [dayIndex] sang món khác.
  bool swapPlannedMeal(int dayIndex, int slotIndex, {int? seed}) {
    final current = mealPlan;
    if (current == null || dayIndex < 0 || dayIndex >= current.days.length) return false;
    if (slotIndex < 0 || slotIndex >= current.days[dayIndex].length) return false;

    final candidateRecipes = _recipesForMealPlan(
      applyFamilyFilter: mealPlanApplyFamilyFilter,
      extraNotes: [],
    );
    final replacement = MealPlanner.swap(
      plan: current,
      day: dayIndex,
      slotIndex: slotIndex,
      recipes: candidateRecipes,
      fridge: fridgeItems,
      seed: seed,
    );
    if (replacement == null) return false;

    current.days[dayIndex][slotIndex] = replacement;
    plannedRecipes = current.uniqueRecipes;
    final weekKey = current.weekStartDate ?? isoDateKey(selectedWeekMonday);
    _weeklyMealPlans[weekKey] = current;
    final slotId = replacement.slotId;
    if (api.isConfigured && isLoggedIn && current.id != null && slotId != null && slotId.isNotEmpty) {
      unawaited(
        api.updateMealPlanSlotRemote(current.id!, slotId, {
          'recipeId': replacement.recipe.id,
          'servings': current.members,
        }),
      );
    } else {
      _saveMealPlanToServer(current, scope: mealPlanScope);
    }
    notifyListeners();
    return true;
  }

  Future<({bool ok, String message})> swapSavedMealSmart(int dayIndex, int slotIndex) async {
    final current = mealPlan;
    if (current == null || dayIndex < 0 || dayIndex >= current.days.length) {
      return (ok: false, message: 'Chưa có kế hoạch để đổi món.');
    }
    if (slotIndex < 0 || slotIndex >= current.days[dayIndex].length) {
      return (ok: false, message: 'Không tìm thấy món cần đổi.');
    }
    final curMeal = current.days[dayIndex][slotIndex];
    final excludeIds = <String>{
      curMeal.recipe.id,
      for (final m in current.days[dayIndex]) m.recipe.id,
    };
    if (api.isConfigured && isLoggedIn) {
      try {
        final res = await api.generateMealPlanSlot({
          'mealType': curMeal.slot.apiCode,
          'dayOrder': dayIndex,
          'members': current.members,
          'budget': current.budget,
          if (current.maxMinutes != null) 'maxMinutes': current.maxMinutes,
          'preferFridge': current.preferFridge,
          'budgetSaver': current.budgetSaver,
          'applyFamilyFilter': mealPlanApplyFamilyFilter,
          'currentRecipeId': curMeal.recipe.id,
          'excludeRecipeIds': excludeIds.toList(),
        });
        if (res['found'] == true && res['slot'] is Map) {
          final next = MealPlanResult.plannedMealFromRemoteSlot(
            Map<String, dynamic>.from(res['slot'] as Map),
            catalogRecipes: recipes,
            members: current.members,
          ).copyWith(slotId: curMeal.slotId);
          current.days[dayIndex][slotIndex] = next;
          plannedRecipes = current.uniqueRecipes;
          notifyListeners();
          if (current.id != null && curMeal.slotId != null && curMeal.slotId!.isNotEmpty) {
            await api.updateMealPlanSlotRemote(current.id!, curMeal.slotId!, {
              'recipeId': next.recipe.id,
              'servings': current.members,
            });
          } else {
            await _saveMealPlanToServer(current, scope: mealPlanScope);
          }
          return (ok: true, message: 'Đã đổi sang món "${next.recipe.name}".');
        }
        return (
          ok: false,
          message: res['message']?.toString() ?? 'Không tìm thấy món phù hợp bộ lọc hiện tại.',
        );
      } catch (_) {}
    }
    final changed = swapPlannedMeal(dayIndex, slotIndex);
    return changed
        ? (ok: true, message: 'Đã đổi sang món "${current.days[dayIndex][slotIndex].recipe.name}".')
        : (ok: false, message: 'Không tìm thấy món thay thế phù hợp điều kiện hiện tại.');
  }

  Future<void> removePlannedMeal(int dayIndex, int slotIndex) async {
    final current = mealPlan;
    if (current == null || dayIndex < 0 || dayIndex >= current.days.length) return;
    if (slotIndex < 0 || slotIndex >= current.days[dayIndex].length) return;
    final removed = current.days[dayIndex].removeAt(slotIndex);
    plannedRecipes = current.uniqueRecipes;
    final weekKey = current.weekStartDate ?? isoDateKey(selectedWeekMonday);
    _weeklyMealPlans[weekKey] = current;
    notifyListeners();
    if (api.isConfigured && isLoggedIn && current.id != null && removed.slotId != null && removed.slotId!.isNotEmpty) {
      try {
        await api.deleteMealPlanSlotRemote(current.id!, removed.slotId!);
        return;
      } catch (_) {}
    }
    if (current.allMeals.isNotEmpty) {
      await _saveMealPlanToServer(current, scope: mealPlanScope);
    } else {
      await _persistMealPlanLocal(current);
    }
  }

  Future<void> addRecipeToSavedDay(
    Recipe recipe, {
    required int dayIndex,
    required MealSlot slot,
  }) async {
    final weekKey = isoDateKey(selectedWeekMonday);
    final safeDay = dayIndex.clamp(0, MealPlanner.daysInWeek - 1);
    final base = mealPlan ??
        MealPlanResult(
          days: List.generate(7, (_) => <PlannedMeal>[]),
          budget: weeklyBudget,
          members: servings,
          maxMinutes: mealPlanMaxMinutes,
          preferFridge: mealPlanPreferFridge,
          budgetSaver: mealPlanBudgetSaver,
          weekStartDate: weekKey,
          label: 'Thực đơn tuần ($servings người)',
        );
    final nextDays = [for (final d in base.days) List<PlannedMeal>.from(d)];
    final matches = base.preferFridge
        ? [
            for (final ing in recipe.ingredients)
              if (fridgeItems.any((f) => !f.isExpired && !f.isSpoiled && MealPlanner.namesOverlap(ing.name, f.name)))
                ing.name,
          ]
        : const <String>[];
    nextDays[safeDay].add(
      PlannedMeal(
        day: safeDay,
        slot: slot,
        recipe: recipe,
        cost: recipe.costForServings(base.members),
        fridgeMatches: matches,
      ),
    );
    final updated = base.copyWith(days: nextDays, weekStartDate: weekKey);
    mealPlan = updated;
    plannedRecipes = updated.uniqueRecipes;
    _weeklyMealPlans[weekKey] = updated;
    notifyListeners();

    if (api.isConfigured && isLoggedIn && updated.id != null) {
      try {
        final res = await api.addMealPlanSlotRemote(updated.id!, {
          'dayOrder': safeDay,
          'mealType': slot.apiCode,
          'recipeId': recipe.id,
          'servings': updated.members,
        });
        if (res['plan'] is Map<String, dynamic>) {
          final synced = MealPlanResult.fromRemoteDto(
            res['plan'] as Map<String, dynamic>,
            catalogRecipes: recipes,
          );
          if (synced != null) {
            mealPlan = synced;
            _weeklyMealPlans[weekKey] = synced;
            await _persistMealPlanLocal(synced);
            notifyListeners();
          }
        }
        return;
      } catch (_) {}
    }
    await _saveMealPlanToServer(updated, scope: mealPlanScope);
  }

  // Community (Phân trang Cursor, Hợp nhất theo ID không trùng, Pull-to-Refresh & Infinite Scroll)
  Future<FeedRefreshResult> refreshFeed() async {
    if (feedLoading) {
      return const FeedRefreshResult(
        status: FeedRefreshStatus.refreshing,
        message: 'Đang cập nhật bài viết...',
      );
    }
    feedLoading = true;
    feedError = null;
    feedRefreshStatus = FeedRefreshStatus.refreshing;
    notifyListeners();

    try {
      if (api.isConfigured) {
        final res = await api.getCommunityPostsPage(page: 0, size: 10);
        final rawList = (res['posts'] as List<dynamic>? ?? []);
        final loaded = rawList
            .map((p) => EngagementApi.parsePost(p as Map<String, dynamic>, baseUrl: api.baseUrl))
            .toList();

        final prevPublicIds = _feedHasRemoteData
            ? posts.where((p) => !p.isPrivate).map((p) => p.id).toSet()
            : <String>{};
        final addedCount = _feedHasRemoteData
            ? loaded.where((p) => !prevPublicIds.contains(p.id)).length
            : 0;

        // Hợp nhất theo ID ổn định: cập nhật trang đầu mới nhất, bảo toàn các trang cũ đã cuộn
        // và bảo toàn bài viết riêng tư cục bộ của chủ tài khoản.
        final tailPreserved = _feedHasRemoteData
            ? posts.where((p) => !p.isPrivate && _feedTailIds.contains(p.id)).toList()
            : <CommunityPost>[];
        final myPrivateLocal = posts.where((p) => p.isPrivate && p.isOwner).toList();
        final seenIds = <String>{};
        final merged = <CommunityPost>[];
        for (final p in [...loaded, ...tailPreserved, ...myPrivateLocal]) {
          if (seenIds.add(p.id)) merged.add(p);
        }
        posts = merged;

        feedHeadCursor = res['headCursor']?.toString();
        if (tailPreserved.isEmpty) {
          feedPage = (res['page'] as num?)?.toInt() ?? 0;
          feedHasMore = res['hasMore'] == true;
          feedNextCursor = res['nextCursor']?.toString();
        }
        _feedHasRemoteData = true;
        feedLastAddedCount = addedCount;
        feedRefreshStatus =
            addedCount > 0 ? FeedRefreshStatus.updated : FeedRefreshStatus.upToDate;

        return FeedRefreshResult(
          status: feedRefreshStatus,
          addedCount: addedCount,
          message: addedCount > 0
              ? 'Đã cập nhật • +$addedCount bài viết mới'
              : 'Không có bài viết mới',
        );
      } else {
        feedPage = 0;
        feedHasMore = false;
        feedLastAddedCount = 0;
        feedRefreshStatus = FeedRefreshStatus.upToDate;
        return const FeedRefreshResult(
          status: FeedRefreshStatus.upToDate,
          message: 'Không có bài viết mới',
        );
      }
    } catch (e) {
      feedError = e.toString().replaceFirst('Exception: ', '');
      feedRefreshStatus = FeedRefreshStatus.error;
      return const FeedRefreshResult(
        status: FeedRefreshStatus.error,
        message: 'Không thể kết nối, vui lòng thử lại.',
      );
    } finally {
      feedLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFeed() async {
    if (feedLoadingMore || feedLoading || !feedHasMore) return;
    if (!api.isConfigured) {
      feedHasMore = false;
      notifyListeners();
      return;
    }

    feedLoadingMore = true;
    feedError = null;
    notifyListeners();

    try {
      final nextPage = feedPage + 1;
      final res = await api.getCommunityPostsPage(
        page: nextPage,
        size: 10,
        beforeCursor: feedNextCursor,
      );
      final rawList = (res['posts'] as List<dynamic>? ?? []);
      final incoming = rawList
          .map((p) => EngagementApi.parsePost(p as Map<String, dynamic>, baseUrl: api.baseUrl))
          .toList();

      final existingIds = posts.map((e) => e.id).toSet();
      for (final item in incoming) {
        _feedTailIds.add(item.id);
        if (existingIds.add(item.id)) {
          posts.add(item);
        }
      }
      feedPage = (res['page'] as num?)?.toInt() ?? nextPage;
      feedHasMore = res['hasMore'] == true;
      feedNextCursor = res['nextCursor']?.toString();
    } catch (e) {
      feedError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      feedLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> toggleLike(CommunityPost post) => reactToPost(post);

  /// Nháy đúp vào ảnh bài viết: luôn thả tim `❤️ Yêu thích`, thay thế cảm xúc khác
  /// (nếu có) nhưng KHÔNG gỡ tim nếu đã thả `love` (idempotent).
  Future<bool> lovePostFromDoubleTap(
    CommunityPost post, {
    bool requireAuth = true,
  }) =>
      reactToPost(post, reaction: 'love', setOnly: true, requireAuth: requireAuth);

  /// Thả hoặc đổi biểu tượng cảm xúc kiểu Facebook cho bài viết.
  /// * Nếu [setOnly] == true: luôn đặt sang [reaction] (thường là 'love' khi nháy đúp ảnh),
  ///   không bao giờ tự gỡ nếu đã trùng cảm xúc.
  /// * Nếu [reaction] == null: gỡ cảm xúc hiện tại (hoặc mặc định `'love'` nếu chưa thả).
  /// * Nếu [reaction] trùng cảm xúc hiện tại (`!setOnly`): gỡ cảm xúc.
  /// * Nếu [reaction] khác cảm xúc hiện tại: chuyển sang cảm xúc mới (giữ nguyên tổng số lượt).
  Future<bool> reactToPost(
    CommunityPost post, {
    String? reaction,
    bool setOnly = false,
    bool requireAuth = false,
  }) async {
    final hasSession = isLoggedIn ||
        (api.accessToken != null && api.accessToken!.trim().isNotEmpty);
    if (requireAuth && api.isConfigured && !hasSession) {
      errorMessage = 'Vui lòng đăng nhập để thả cảm xúc.';
      notifyListeners();
      return false;
    }
    if (_reactingPostIds.contains(post.id)) return false;

    final prevReaction = post.myReaction ?? (post.liked ? 'love' : null);
    if (setOnly && reaction != null && prevReaction == reaction) {
      // Đã thả đúng cảm xúc này rồi -> giữ nguyên trạng thái, tránh gửi trùng request.
      return true;
    }

    final snapshotLiked = post.liked;
    final snapshotLikes = post.likes;
    final snapshotMyReaction = post.myReaction;
    final snapshotReactions = Map<String, int>.from(post.reactions);

    final updatedMap = Map<String, int>.from(post.reactions);
    String? nextReaction;
    int nextLikes = post.likes;

    if (prevReaction == null) {
      nextReaction = reaction ?? 'love';
      nextLikes = post.likes + 1;
      updatedMap[nextReaction] = (updatedMap[nextReaction] ?? 0) + 1;
    } else if (!setOnly && (reaction == null || reaction == prevReaction)) {
      nextReaction = null;
      nextLikes = (post.likes - 1).clamp(0, 1 << 30);
      final prevCount = (updatedMap[prevReaction] ?? 1) - 1;
      if (prevCount <= 0) {
        updatedMap.remove(prevReaction);
      } else {
        updatedMap[prevReaction] = prevCount;
      }
    } else {
      nextReaction = reaction ?? prevReaction;
      if (nextReaction != prevReaction) {
        final prevCount = (updatedMap[prevReaction] ?? 1) - 1;
        if (prevCount <= 0) {
          updatedMap.remove(prevReaction);
        } else {
          updatedMap[prevReaction] = prevCount;
        }
        updatedMap[nextReaction] = (updatedMap[nextReaction] ?? 0) + 1;
      }
    }

    _syncPostLikeState(
      post.id,
      nextReaction != null,
      nextLikes,
      myReaction: nextReaction,
      reactions: updatedMap,
      target: post,
    );
    notifyListeners();

    if (api.isConfigured) {
      _reactingPostIds.add(post.id);
      try {
        final res = await api.reactToCommunityPost(
          post.id,
          reaction: reaction,
          setOnly: setOnly,
        );
        final serverLikes = (res['likes'] as num?)?.toInt() ?? post.likes;
        final serverReaction = res['myReaction']?.toString().trim();
        final resolvedReaction = (serverReaction != null && serverReaction.isNotEmpty)
            ? serverReaction
            : (res.containsKey('liked')
                ? (res['liked'] == true ? (nextReaction ?? 'love') : null)
                : nextReaction);
        final parsedMap = <String, int>{};
        if (res['reactions'] is Map) {
          for (final entry in (res['reactions'] as Map).entries) {
            final v = (entry.value is num) ? (entry.value as num).toInt() : 0;
            if (v > 0) parsedMap[entry.key.toString()] = v;
          }
        } else {
          parsedMap.addAll(updatedMap);
        }
        _syncPostLikeState(
          post.id,
          resolvedReaction != null,
          serverLikes,
          myReaction: resolvedReaction,
          reactions: parsedMap,
          target: post,
        );
        notifyListeners();
        return true;
      } catch (e) {
        // Hoàn tác chính xác khi gọi API thất bại
        _syncPostLikeState(
          post.id,
          snapshotLiked,
          snapshotLikes,
          myReaction: snapshotMyReaction,
          reactions: snapshotReactions,
          target: post,
        );
        errorMessage = e.toString().replaceFirst('Exception: ', '');
        notifyListeners();
        return false;
      } finally {
        _reactingPostIds.remove(post.id);
      }
    }
    return true;
  }

  void _syncPostLikeState(
    String postId,
    bool liked,
    int likes, {
    String? myReaction,
    Map<String, int>? reactions,
    CommunityPost? target,
  }) {
    final resolvedMap = reactions != null ? Map<String, int>.from(reactions) : null;
    if (target != null) {
      target.liked = liked;
      target.likes = likes;
      target.myReaction = myReaction;
      if (resolvedMap != null) {
        target.reactions = Map<String, int>.from(resolvedMap);
      }
    }
    for (final p in [...posts, ..._remoteBookmarkedPosts]) {
      if (p.id == postId) {
        p.liked = liked;
        p.likes = likes;
        p.myReaction = myReaction;
        if (resolvedMap != null) {
          p.reactions = Map<String, int>.from(resolvedMap);
        }
      }
    }
  }

  List<CommunityPost> get savedPosts {
    final seen = <String>{};
    final combined = <CommunityPost>[];
    for (final p in _remoteBookmarkedPosts) {
      if (p.bookmarked && seen.add(p.id)) combined.add(p);
    }
    for (final p in posts) {
      if (p.bookmarked && seen.add(p.id)) combined.add(p);
    }
    return combined;
  }

  List<Recipe> get savedRecipes => recipes.where((r) => r.saved).toList();

  Future<void> refreshBookmarkedPosts() async {
    if (!api.isConfigured) {
      _remoteBookmarkedPosts = posts.where((p) => p.bookmarked).toList();
      notifyListeners();
      return;
    }
    bookmarksLoading = true;
    notifyListeners();
    try {
      final raw = await api.getBookmarkedPosts();
      final loaded = raw
          .map((p) => EngagementApi.parsePost(p as Map<String, dynamic>, baseUrl: api.baseUrl))
          .toList();
      final savedIds = <String>{};
      for (final item in loaded) {
        item.bookmarked = true;
        savedIds.add(item.id);
      }
      _remoteBookmarkedPosts = loaded;
      for (final p in posts) {
        p.bookmarked = savedIds.contains(p.id);
      }
    } catch (_) {
      // Giữ danh sách hiện có nếu mất kết nối tạm thời
    } finally {
      bookmarksLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleBookmarkPost(CommunityPost post) async {
    if (!_bookmarkingPostIds.add(post.id)) return;
    final nextSaved = !post.bookmarked;
    _applyBookmarkState(post, nextSaved);
    notifyListeners();

    try {
      if (api.isConfigured) {
        try {
          final res = await api.toggleBookmarkCommunityPost(post.id);
          final confirmed = res.containsKey('bookmarked')
              ? res['bookmarked'] == true
              : nextSaved;
          _applyBookmarkState(post, confirmed);
          notifyListeners();
        } catch (_) {}
        return;
      }

      try {
        final prefs = await SharedPreferences.getInstance();
        final ids = savedPosts.map((e) => e.id).toList();
        await prefs.setStringList(_prefBookmarkedPostsKey, ids);
      } catch (_) {}
    } finally {
      _bookmarkingPostIds.remove(post.id);
    }
  }

  void _applyBookmarkState(CommunityPost target, bool bookmarked) {
    target.bookmarked = bookmarked;
    for (final p in posts) {
      if (p.id == target.id) p.bookmarked = bookmarked;
    }
    if (bookmarked) {
      final idx = _remoteBookmarkedPosts.indexWhere((p) => p.id == target.id);
      if (idx != -1) {
        _remoteBookmarkedPosts[idx] = target;
      } else {
        _remoteBookmarkedPosts.insert(0, target);
      }
    } else {
      _remoteBookmarkedPosts.removeWhere((p) => p.id == target.id);
    }
  }

  Future<void> toggleFollowAuthor(CommunityPost post) async {
    final targetId = post.authorId;
    if (api.isConfigured && targetId != null && targetId.isNotEmpty && targetId != currentUserId) {
      await toggleFollowUser(targetId, currentlyFollowing: post.followingAuthor);
      return;
    }
    post.followingAuthor = !post.followingAuthor;
    if (post.followingAuthor) {
      _followedAuthorNames.add(post.author);
    } else {
      _followedAuthorNames.remove(post.author);
    }
    notifyListeners();
  }

  Future<Map<String, dynamic>> toggleFollowUser(
    String targetUserId, {
    required bool currentlyFollowing,
  }) async {
    if (targetUserId == currentUserId) {
      throw Exception('Bạn không thể tự theo dõi chính mình.');
    }
    Map<String, dynamic> result;
    if (api.isConfigured) {
      result = currentlyFollowing
          ? await api.unfollowUser(targetUserId)
          : await api.followUser(targetUserId);
    } else {
      if (currentlyFollowing) {
        _followedUserIds.remove(targetUserId);
      } else {
        _followedUserIds.add(targetUserId);
      }
      final delta = currentlyFollowing ? -1 : 1;
      int nextFollowers = 0;
      for (final p in _offlineSeedCatalog) {
        if (p.id == targetUserId) {
          p.followersCount = (p.followersCount + delta).clamp(0, 1 << 20);
          p.isFollowing = !currentlyFollowing;
          nextFollowers = p.followersCount;
        }
      }
      result = {
        'userId': targetUserId,
        'isFollowing': !currentlyFollowing,
        'isFollowedBy': false,
        'isMutualFollow': false,
        if (nextFollowers > 0) 'followersCount': nextFollowers,
      };
    }

    final nowFollowing = result['isFollowing'] == true;
    if (nowFollowing) {
      _followedUserIds.add(targetUserId);
    } else {
      _followedUserIds.remove(targetUserId);
    }

    for (final p in posts) {
      if (p.authorId == targetUserId) p.followingAuthor = nowFollowing;
    }
    for (final u in [...newUsers, ...suggestedUsers]) {
      if (u.id == targetUserId) {
        u.isFollowing = nowFollowing;
        if (result['followersCount'] is num) {
          u.followersCount = (result['followersCount'] as num).toInt();
        }
        u.isMutualFollow = result['isMutualFollow'] == true;
      }
    }
    if (myProfile != null) {
      myProfile!.followingCount =
          (myProfile!.followingCount + (nowFollowing ? 1 : -1)).clamp(0, 1 << 30);
    }
    notifyListeners();
    return result;
  }

  Future<PostComment?> addComment(
    String postId,
    String content, {
    String? parentId,
    CommunityPost? targetPost,
    List<XFile> imageFiles = const [],
    List<String> imageUrls = const [],
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty && imageFiles.isEmpty && imageUrls.isEmpty) {
      throw Exception('Vui lòng nhập nội dung hoặc đính kèm hình ảnh bình luận.');
    }

    final matches = <CommunityPost>[
      if (targetPost != null) targetPost,
      ...posts.where((p) => p.id == postId),
      ..._remoteBookmarkedPosts.where((p) => p.id == postId),
    ];
    if (matches.isEmpty) return null;
    final seenObjects = <int>{};
    final uniqueTargets = <CommunityPost>[];
    for (final m in matches) {
      if (seenObjects.add(identityHashCode(m))) {
        uniqueTargets.add(m);
      }
    }

    if (api.isConfigured) {
      final hasSession = isLoggedIn ||
          (api.accessToken != null && api.accessToken!.trim().isNotEmpty);
      if (!hasSession) {
        throw Exception('Vui lòng đăng nhập để bình luận.');
      }
      final uploadedUrls = <String>[
        for (final u in imageUrls)
          if (u.trim().isNotEmpty) u.trim(),
      ];
      if (imageFiles.isNotEmpty) {
        final uploaded = await api.uploadCommunityImages(imageFiles);
        if (uploaded.isEmpty) {
          throw Exception('Tải ảnh lên thất bại, vui lòng thử lại.');
        }
        uploadedUrls.addAll(uploaded);
      }
      final saved = await api.addPostComment(
        postId,
        trimmed,
        parentId: parentId,
        imageUrls: uploadedUrls,
      );
      EngagementApi.captureCommentMetaFromJson(saved);
      final comment = PostComment.fromJson(saved, baseUrl: api.baseUrl);
      for (final target in uniqueTargets) {
        if (!target.commentsList.any((c) => c.id.isNotEmpty && c.id == comment.id)) {
          target.commentsList.add(comment);
        }
        target.comments = target.commentsList.length > target.comments + 1
            ? target.commentsList.length
            : target.comments + 1;
      }
      notifyListeners();
      return comment;
    }

    String? resolvedRootParentId;
    String? replyToAuthor;
    if (parentId != null && parentId.isNotEmpty) {
      final targetParent = uniqueTargets.first.commentsList
          .where((c) => c.id == parentId)
          .firstOrNull;
      if (targetParent != null) {
        resolvedRootParentId = (targetParent.parentId != null && targetParent.parentId!.isNotEmpty)
            ? targetParent.parentId
            : targetParent.id;
        replyToAuthor = targetParent.author;
      }
    }

    final localImages = <String>[
      for (final u in imageUrls)
        if (u.trim().isNotEmpty) u.trim(),
    ];
    for (final f in imageFiles) {
      var localKey = f.path.trim();
      if (localKey.isEmpty) {
        localKey = 'local-comment-img-${DateTime.now().microsecondsSinceEpoch}-${localImages.length}';
      }
      try {
        final bytes = await f.readAsBytes();
        if (bytes.isNotEmpty) {
          EngagementApi.localCommentImageBytes[localKey] = bytes;
        }
      } catch (_) {}
      localImages.add(localKey);
    }

    final primaryPost = uniqueTargets.first;
    final comment = PostComment(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      authorId: currentUserId,
      author: displayName,
      authorAvatarUrl: myProfile?.avatarUrl,
      content: trimmed,
      timeAgo: 'Vừa xong',
      parentId: resolvedRootParentId,
      replyToAuthor: replyToAuthor,
      isPostAuthor: primaryPost.isOwner ||
          (primaryPost.authorId != null && primaryPost.authorId == currentUserId),
      imageUrls: localImages,
    );
    for (final target in uniqueTargets) {
      target.commentsList.add(comment);
      target.comments++;
    }
    notifyListeners();
    return comment;
  }

  /// Đưa bài viết vừa đăng (bao gồm bài theo loại Công thức/Thực đơn/Hỏi đáp/Video)
  /// vào đầu danh sách chung ngay lập tức để Trang cá nhân & Cộng đồng đồng bộ tức thì.
  void registerPublishedPost(CommunityPost created) {
    final idx = posts.indexWhere((e) => e.id == created.id);
    if (idx >= 0) {
      posts[idx] = created;
    } else {
      posts.insert(0, created);
      if (myProfile != null) {
        myProfile!.postsCount += 1;
      }
    }
    notifyListeners();
  }

  Future<void> addPost(
    String text, {
    String? dishName,
    List<XFile> imageFiles = const [],
    String privacy = 'Công khai',
  }) async {
    final privacyKey = privacy == 'Chỉ mình tôi' ? 'private' : 'public';
    if (api.isConfigured) {
      List<String> uploadedUrls = const [];
      if (imageFiles.isNotEmpty) {
        uploadedUrls = await api.uploadCommunityImages(imageFiles);
      }
      final saved = await api.createCommunityPost(
        text,
        dishName: dishName,
        imageUrls: uploadedUrls,
        privacy: privacyKey,
      );
      final created = EngagementApi.parsePost(saved, baseUrl: api.baseUrl);
      if (!posts.any((e) => e.id == created.id)) {
        posts.insert(0, created);
      }
      if (myProfile != null) myProfile!.postsCount++;
      notifyListeners();
      return;
    }

    for (final f in imageFiles) {
      await SmartCookMediaCache.cacheXFile(f);
    }
    final localPaths = imageFiles.map((f) => f.path).toList();
    posts.insert(
      0,
      CommunityPost(
        id: DateTime.now().toIso8601String(),
        authorId: currentUserId ?? 'demo-user-me',
        author: displayName,
        authorAvatarUrl: myProfile?.avatarUrl,
        text: text,
        dishName: dishName,
        privacy: privacy,
        privacyKey: privacyKey,
        isOwner: true,
        createdAt: DateTime.now(),
        imageUrl: localPaths.isNotEmpty ? localPaths.first : null,
        imageUrls: localPaths,
        likes: 0,
        comments: 0,
        liked: false,
      ),
    );
    if (myProfile != null) myProfile!.postsCount++;
    notifyListeners();
  }

  void _syncUpdatedPostInMemory(CommunityPost updated) {
    final idx = posts.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      posts[idx] = updated;
    } else if (!updated.isPrivate) {
      posts.insert(0, updated);
    }
    final bIdx = _remoteBookmarkedPosts.indexWhere((e) => e.id == updated.id);
    if (bIdx != -1) {
      _remoteBookmarkedPosts[bIdx] = updated;
    }
  }

  Future<void> updatePost(
    CommunityPost post, {
    String? text,
    String? dishName,
    String? privacy,
  }) async {
    final privKey = privacy == null
        ? null
        : (privacy == 'Chỉ mình tôi' || privacy == 'private' ? 'private' : 'public');
    if (api.isConfigured) {
      final payload = <String, dynamic>{
        if (text != null) 'text': text.trim(),
        if (dishName != null) 'dishName': dishName.trim().isEmpty ? null : dishName.trim(),
        if (privKey != null) 'privacy': privKey,
      };
      final saved = await api.updateCommunityPost(post.id, payload);
      final updated = EngagementApi.parsePost(saved, baseUrl: api.baseUrl);
      _syncUpdatedPostInMemory(updated);
      notifyListeners();
      return;
    }

    final idx = posts.indexWhere((e) => e.id == post.id);
    if (idx != -1) {
      final cur = posts[idx];
      final effectivePrivKey = privKey ?? cur.privacyKey;
      final updated = CommunityPost(
        id: cur.id,
        authorId: cur.authorId,
        author: cur.author,
        authorAvatarUrl: cur.authorAvatarUrl,
        text: text != null ? text.trim() : cur.text,
        likes: cur.likes,
        comments: cur.comments,
        liked: cur.liked,
        myReaction: cur.myReaction,
        reactions: cur.reactions,
        bookmarked: cur.bookmarked,
        followingAuthor: cur.followingAuthor,
        isOwner: cur.isOwner,
        dishName: dishName ?? cur.dishName,
        privacy: effectivePrivKey == 'private' ? 'Chỉ mình tôi' : 'Công khai',
        privacyKey: effectivePrivKey,
        createdAt: cur.createdAt,
        imageUrl: cur.imageUrl,
        imageUrls: cur.imageUrls,
        commentsList: cur.commentsList,
      );
      _syncUpdatedPostInMemory(updated);
      notifyListeners();
    }
  }

  Future<void> deletePost(CommunityPost post) async {
    if (api.isConfigured) {
      await api.deleteCommunityPost(post.id);
    }
    posts.removeWhere((p) => p.id == post.id);
    _remoteBookmarkedPosts.removeWhere((p) => p.id == post.id);
    if (myProfile != null && myProfile!.postsCount > 0) {
      myProfile!.postsCount--;
    }
    notifyListeners();
  }

  // Stories (Tin 24 giờ — tách biệt hoàn toàn với Bài viết)
  Future<void> refreshStories() async {
    if (!api.isConfigured) {
      stories.removeWhere((s) => s.isExpired);
      notifyListeners();
      return;
    }
    try {
      final raw = await api.getStories();
      stories = raw
          .map((s) => StoryItem.fromJson(s as Map<String, dynamic>, baseUrl: api.baseUrl))
          .where((s) => !s.isExpired)
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<StoryItem> addStory({
    String? content,
    XFile? imageFile,
    String? backgroundColor,
    String privacy = 'Công khai',
  }) async {
    final privacyKey = privacy == 'Chỉ mình tôi' ? 'private' : 'public';
    if (api.isConfigured) {
      String? uploadedUrl;
      if (imageFile != null) {
        final urls = await api.uploadCommunityImages([imageFile]);
        if (urls.isNotEmpty) uploadedUrl = urls.first;
      }
      final saved = await api.createStory(
        content: content,
        imageUrl: uploadedUrl,
        backgroundColor: backgroundColor,
        privacy: privacyKey,
      );
      final story = StoryItem.fromJson(saved, baseUrl: api.baseUrl);
      stories.insert(0, story);
      notifyListeners();
      return story;
    }

    if (imageFile != null) {
      await SmartCookMediaCache.cacheXFile(imageFile);
    }
    final now = DateTime.now();
    final story = StoryItem(
      id: 'story-${now.microsecondsSinceEpoch}',
      authorId: currentUserId ?? 'demo-user-me',
      authorName: displayName,
      authorAvatarUrl: myProfile?.avatarUrl,
      content: content,
      imageUrl: imageFile?.path,
      backgroundColor: backgroundColor,
      privacy: privacy,
      privacyKey: privacyKey,
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
      viewedByMe: false,
      isOwner: true,
      viewsCount: 0,
    );
    stories.insert(0, story);
    notifyListeners();
    return story;
  }

  Future<void> markStoryViewed(StoryItem story) async {
    if (!story.viewedByMe) {
      story.viewedByMe = true;
      notifyListeners();
    }
    if (api.isConfigured) {
      await api.markStoryViewed(story.id);
    }
  }

  Future<void> deleteStory(StoryItem story) async {
    if (api.isConfigured) {
      await api.deleteStory(story.id);
    }
    stories.removeWhere((s) => s.id == story.id);
    notifyListeners();
  }

  // Profile, Đổi tên 7 ngày & Khám phá người dùng
  Future<UserProfile> refreshMyProfile() async {
    if (api.isConfigured) {
      final map = await api.getMyProfile();
      myProfile = UserProfile.fromJson(map, baseUrl: api.baseUrl);
      currentUserId = myProfile!.id;
      displayName = myProfile!.fullName;
      unawaited(_persistAuthSession());
      notifyListeners();
      return myProfile!;
    }
    myProfile = effectiveMyProfile;
    notifyListeners();
    return myProfile!;
  }

  Future<UserProfile> updateMyProfile({
    String? username,
    String? bio,
    XFile? avatarFile,
    bool clearAvatar = false,
    XFile? coverFile,
    DateTime? birthday,
    bool clearBirthday = false,
    String? birthdayVisibility,
    bool? showZodiac,
    bool? discoverable,
  }) async {
    String? avatarUrl = clearAvatar ? null : myProfile?.avatarUrl;
    String? coverUrl = myProfile?.coverUrl;

    if (api.isConfigured) {
      if (avatarFile != null) {
        final urls = await api.uploadCommunityImages([avatarFile]);
        if (urls.isNotEmpty) avatarUrl = urls.first;
      }
      if (coverFile != null) {
        final urls = await api.uploadCommunityImages([coverFile]);
        if (urls.isNotEmpty) coverUrl = urls.first;
      }
      final payload = <String, dynamic>{
        if (username != null) 'username': username.trim(),
        if (bio != null) 'bio': bio.trim(),
        if (clearAvatar)
          'avatarUrl': null
        else if (avatarFile != null && avatarUrl != null)
          'avatarUrl': ApiService.toPortableMediaPath(avatarUrl),
        if (coverFile != null && coverUrl != null)
          'coverUrl': ApiService.toPortableMediaPath(coverUrl),
        if (clearBirthday)
          'birthday': null
        else if (birthday != null)
          'birthday': birthday.toIso8601String().substring(0, 10),
        if (birthdayVisibility != null) 'birthdayVisibility': birthdayVisibility,
        if (showZodiac != null) 'showZodiac': showZodiac,
        if (discoverable != null) 'discoverable': discoverable,
      };
      final map = await api.updateProfile(payload);
      myProfile = UserProfile.fromJson(map, baseUrl: api.baseUrl);
      displayName = myProfile!.fullName;
      unawaited(_persistAuthSession());
      if ((avatarFile != null || clearAvatar) &&
          posts.any((p) => p.authorId == currentUserId)) {
        unawaited(refreshFeed());
      }
      notifyListeners();
      return myProfile!;
    }

    final current = effectiveMyProfile;
    if (clearAvatar) {
      current.avatarUrl = null;
    } else if (avatarFile != null) {
      await SmartCookMediaCache.cacheXFile(avatarFile);
      current.avatarUrl = avatarFile.path;
    }
    if (coverFile != null) {
      await SmartCookMediaCache.cacheXFile(coverFile);
      current.coverUrl = coverFile.path;
    }
    if (username != null) {
      current.username = username.trim().isEmpty ? null : username.trim().toLowerCase();
    }
    if (bio != null) {
      current.bio = bio.trim().isEmpty ? null : bio.trim();
    }
    if (clearBirthday) {
      current.birthday = null;
      current.zodiacKey = null;
      current.zodiacName = null;
      current.zodiacSymbol = null;
      current.zodiacDateRange = null;
    } else if (birthday != null) {
      if (birthday.isAfter(DateTime.now())) {
        throw Exception('Ngày sinh không được nằm trong tương lai.');
      }
      current.birthday = birthday;
      final z = ZodiacCatalog.fromBirthday(birthday);
      current.zodiacKey = z?.key;
      current.zodiacName = z?.name;
      current.zodiacSymbol = z?.symbol;
      current.zodiacDateRange = z?.dateRange;
    }
    if (birthdayVisibility != null) current.birthdayVisibility = birthdayVisibility;
    if (showZodiac != null) current.showZodiac = showZodiac;
    if (discoverable != null) current.discoverable = discoverable;

    myProfile = current;
    await _persistDemoProfile();
    notifyListeners();
    return current;
  }

  Future<String> renameDisplayName(String rawNewName) async {
    final newName = rawNewName.trim();
    if (newName.length < 2) {
      throw Exception('Tên hiển thị phải có ít nhất 2 ký tự.');
    }

    if (api.isConfigured) {
      final res = await api.renameDisplayName(newName);
      if (res['profile'] is Map<String, dynamic>) {
        myProfile = UserProfile.fromJson(res['profile'] as Map<String, dynamic>, baseUrl: api.baseUrl);
        displayName = myProfile!.fullName;
      } else {
        displayName = newName;
      }
      notifyListeners();
      return (res['message'] ?? 'Đổi tên thành công! Bạn có thể đổi tên tiếp theo sau 7 ngày.').toString();
    }

    final current = effectiveMyProfile;
    final now = DateTime.now();
    if (current.nextRenameAllowedAt != null && now.isBefore(current.nextRenameAllowedAt!)) {
      final dt = current.nextRenameAllowedAt!;
      final formatted =
          '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
      throw Exception('Bạn chỉ có thể đổi tên sau 7 ngày. Có thể đổi lại từ ngày $formatted.');
    }
    if (newName == current.fullName) {
      throw Exception('Tên mới phải khác tên hiển thị hiện tại.');
    }

    final nextAllowed = now.add(const Duration(days: 7));
    current.fullName = newName;
    current.lastRenamedAt = now;
    current.nextRenameAllowedAt = nextAllowed;
    current.canRenameNow = false;
    displayName = newName;
    myProfile = current;
    await _persistDemoProfile();
    notifyListeners();

    final formatted =
        '${nextAllowed.day.toString().padLeft(2, '0')}/${nextAllowed.month.toString().padLeft(2, '0')}/${nextAllowed.year}';
    return 'Đổi tên thành công! Bạn có thể đổi tên tiếp theo vào ngày $formatted.';
  }

  String socialDiscoveryFilter = 'all';

  late final List<SocialUserCard> _offlineSeedCatalog = _buildOfflineDemoPersonas();

  static List<SocialUserCard> _buildOfflineDemoPersonas() => [
        SocialUserCard(
          id: '10000000-0000-4000-a000-000000000001',
          fullName: 'Nguyễn Minh Anh',
          username: 'chef_minhanh',
          avatarUrl: 'assets/images/avatars/chef_minh_anh.jpg',
          coverUrl: 'assets/images/banners/home_hero.jpg',
          bio: 'Đầu bếp món Việt truyền thống • Đam mê vị cơm nhà, kỹ thuật kho tộ & mẹo bếp Việt.',
          communityRole: 'CHEF',
          specialty: 'Món Việt truyền thống',
          roleBadge: 'Đầu bếp món Việt',
          specialtyGroup: 'chef',
          isDemo: true,
          postsCount: 4,
          recipesCount: 4,
          followersCount: 7,
          createdAt: DateTime.now().subtract(const Duration(days: 45)),
        ),
        SocialUserCard(
          id: '10000000-0000-4000-a000-000000000002',
          fullName: 'Trần Hoàng Nam',
          username: 'bep_hoangnam',
          avatarUrl: 'assets/images/avatars/chef_hoang_nam.jpg',
          coverUrl: 'assets/images/banners/autumn_banner.jpg',
          bio: 'Đầu bếp gia đình • Thiết kế mâm cơm 3 món cân bằng trong 35 phút cho nhà bận rộn.',
          communityRole: 'CHEF',
          specialty: 'Món ăn gia đình',
          roleBadge: 'Đầu bếp gia đình',
          specialtyGroup: 'family',
          isDemo: true,
          postsCount: 4,
          recipesCount: 4,
          followersCount: 6,
          createdAt: DateTime.now().subtract(const Duration(days: 40)),
        ),
        SocialUserCard(
          id: '10000000-0000-4000-a000-000000000003',
          fullName: 'Lê Thu Hà',
          username: 'thuha_healthy',
          avatarUrl: 'assets/images/avatars/chef_thu_ha.jpg',
          coverUrl: 'assets/images/banners/summer_banner.jpg',
          bio: 'Chuyên món ăn lành mạnh & Eat Clean • Giữ vị ngon tự nhiên ít dầu mỡ.',
          communityRole: 'CHEF',
          specialty: 'Món ăn healthy',
          roleBadge: 'Chuyên gia Healthy',
          specialtyGroup: 'healthy',
          isDemo: true,
          postsCount: 4,
          recipesCount: 4,
          followersCount: 6,
          createdAt: DateTime.now().subtract(const Duration(days: 36)),
        ),
        SocialUserCard(
          id: '10000000-0000-4000-a000-000000000004',
          fullName: 'Phạm Quốc Bảo',
          username: 'quocbao_bakery',
          avatarUrl: 'assets/images/avatars/chef_quoc_bao.jpg',
          coverUrl: 'assets/images/banners/food_hero.jpg',
          bio: 'Đầu bếp bánh & món tráng miệng • Cân đong chuẩn xác, bánh flan mịn, bánh Việt.',
          communityRole: 'CHEF',
          specialty: 'Làm bánh & tráng miệng',
          roleBadge: 'Đầu bếp bánh',
          specialtyGroup: 'bakery',
          isDemo: true,
          postsCount: 4,
          recipesCount: 4,
          followersCount: 5,
          createdAt: DateTime.now().subtract(const Duration(days: 32)),
        ),
        SocialUserCard(
          id: '10000000-0000-4000-a000-000000000005',
          fullName: 'Võ Ngọc Linh',
          username: 'ngoclinh_chay',
          avatarUrl: 'assets/images/avatars/chef_ngoc_linh.jpg',
          coverUrl: 'assets/images/banners/spring_banner.jpg',
          bio: 'Đầu bếp ẩm thực chay • Tôn vinh vị ngọt tự nhiên từ rau củ, nấm hương & đậu hũ.',
          communityRole: 'CHEF',
          specialty: 'Ẩm thực chay',
          roleBadge: 'Đầu bếp món chay',
          specialtyGroup: 'vegetarian',
          isDemo: true,
          postsCount: 4,
          recipesCount: 4,
          followersCount: 5,
          createdAt: DateTime.now().subtract(const Duration(days: 28)),
        ),
        SocialUserCard(
          id: '10000000-0000-4000-a000-000000000006',
          fullName: 'Nguyễn Khánh Vy',
          username: 'khanhvy_homecook',
          avatarUrl: 'assets/images/avatars/member_khanh_vy.jpg',
          coverUrl: 'assets/images/banners/spring_banner.jpg',
          bio: 'Yêu thích nấu ăn tại nhà • Sưu tầm mâm cơm cuối tuần ấm cúng.',
          communityRole: 'MEMBER',
          specialty: 'Món ăn gia đình',
          roleBadge: 'Yêu nấu ăn',
          specialtyGroup: 'family',
          isDemo: true,
          postsCount: 2,
          recipesCount: 0,
          followersCount: 4,
          createdAt: DateTime.now().subtract(const Duration(days: 22)),
        ),
        SocialUserCard(
          id: '10000000-0000-4000-a000-000000000007',
          fullName: 'Trần Đức Minh',
          username: 'ducminh_explorer',
          avatarUrl: 'assets/images/avatars/member_duc_minh.jpg',
          coverUrl: 'assets/images/banners/winter_banner.jpg',
          bio: 'Người thích khám phá món mới • Trải nghiệm nấu món đặc sản 3 miền mỗi tuần.',
          communityRole: 'MEMBER',
          specialty: 'Khám phá món mới',
          roleBadge: 'Khám phá ẩm thực',
          specialtyGroup: 'home_cook',
          isDemo: true,
          postsCount: 1,
          recipesCount: 0,
          followersCount: 3,
          createdAt: DateTime.now().subtract(const Duration(days: 18)),
        ),
        SocialUserCard(
          id: '10000000-0000-4000-a000-000000000008',
          fullName: 'Phạm Thảo Nhi',
          username: 'thaonhi_tapnau',
          avatarUrl: 'assets/images/avatars/member_thao_nhi.jpg',
          coverUrl: 'assets/images/banners/summer_banner.jpg',
          bio: 'Người mới học nấu ăn • Bắt đầu từ các món canh, trứng sốt đơn giản.',
          communityRole: 'BEGINNER',
          specialty: 'Người mới học nấu ăn',
          roleBadge: 'Người mới học nấu',
          specialtyGroup: 'beginner',
          isDemo: true,
          postsCount: 1,
          recipesCount: 0,
          followersCount: 4,
          createdAt: DateTime.now().subtract(const Duration(days: 14)),
        ),
        SocialUserCard(
          id: '10000000-0000-4000-a000-000000000009',
          fullName: 'Lê Gia Hân',
          username: 'giahan_sweet',
          avatarUrl: 'assets/images/avatars/member_gia_han.jpg',
          coverUrl: 'assets/images/banners/food_hero.jpg',
          bio: 'Yêu thích làm bánh • Mê làm bánh flan, pancake ít đường cuối tuần.',
          communityRole: 'MEMBER',
          specialty: 'Yêu thích làm bánh',
          roleBadge: 'Tín đồ làm bánh',
          specialtyGroup: 'bakery',
          isDemo: true,
          postsCount: 1,
          recipesCount: 0,
          followersCount: 3,
          createdAt: DateTime.now().subtract(const Duration(days: 11)),
        ),
        SocialUserCard(
          id: '10000000-0000-4000-a000-000000000010',
          fullName: 'Đặng Thành Đạt',
          username: 'thanhdat_bepnha',
          avatarUrl: 'assets/images/avatars/member_thanh_dat.jpg',
          coverUrl: 'assets/images/banners/autumn_banner.jpg',
          bio: 'Chia sẻ các bữa ăn gia đình • Cuối tuần nấu lẩu & món nướng sum họp.',
          communityRole: 'MEMBER',
          specialty: 'Bữa ăn gia đình',
          roleBadge: 'Đầu bếp tại gia',
          specialtyGroup: 'family',
          isDemo: true,
          postsCount: 1,
          recipesCount: 0,
          followersCount: 3,
          createdAt: DateTime.now().subtract(const Duration(days: 9)),
        ),
      ];

  static bool matchesSocialFilter(SocialUserCard u, String roleFilter) {
    final rf = roleFilter.trim().toLowerCase();
    if (rf.isEmpty || rf == 'all') return true;
    final grp = (u.specialtyGroup ?? '').toLowerCase();
    final spec = (u.specialty ?? '').toLowerCase();
    return switch (rf) {
      'chef' => u.isChef,
      'member' => !u.isChef,
      'beginner' => u.communityRole.toUpperCase() == 'BEGINNER' || grp == 'beginner' || spec.contains('mới học'),
      'vegetarian' => grp == 'vegetarian' || spec.contains('chay'),
      'bakery' => grp == 'bakery' || spec.contains('bánh'),
      'family' => grp == 'family' || spec.contains('gia đình'),
      'healthy' => grp == 'healthy' || spec.contains('healthy') || spec.contains('lành mạnh'),
      _ => true,
    };
  }

  List<SocialUserCard> searchOfflineUsers(String query, {String role = 'all'}) {
    final q = _normToken(query);
    return _offlineSeedCatalog.where((u) {
      u.isFollowing = _followedUserIds.contains(u.id);
      if (!matchesSocialFilter(u, role)) return false;
      if (q.isEmpty) return true;
      return _normToken(u.fullName).contains(q) ||
          _normToken(u.username ?? '').contains(q) ||
          _normToken(u.specialty ?? '').contains(q) ||
          _normToken(u.roleBadge ?? '').contains(q) ||
          _normToken(u.bio ?? '').contains(q);
    }).toList();
  }

  static const Map<String, List<String>> _offlineFollowersByUser = {
    '10000000-0000-4000-a000-000000000001': [
      '10000000-0000-4000-a000-000000000002',
      '10000000-0000-4000-a000-000000000003',
      '10000000-0000-4000-a000-000000000004',
      '10000000-0000-4000-a000-000000000006',
      '10000000-0000-4000-a000-000000000007',
      '10000000-0000-4000-a000-000000000008',
      '10000000-0000-4000-a000-000000000010',
    ],
    '10000000-0000-4000-a000-000000000002': [
      '10000000-0000-4000-a000-000000000001',
      '10000000-0000-4000-a000-000000000003',
      '10000000-0000-4000-a000-000000000005',
      '10000000-0000-4000-a000-000000000006',
      '10000000-0000-4000-a000-000000000009',
      '10000000-0000-4000-a000-000000000010',
    ],
    '10000000-0000-4000-a000-000000000003': [
      '10000000-0000-4000-a000-000000000001',
      '10000000-0000-4000-a000-000000000002',
      '10000000-0000-4000-a000-000000000005',
      '10000000-0000-4000-a000-000000000006',
      '10000000-0000-4000-a000-000000000007',
      '10000000-0000-4000-a000-000000000008',
    ],
    '10000000-0000-4000-a000-000000000004': [
      '10000000-0000-4000-a000-000000000001',
      '10000000-0000-4000-a000-000000000002',
      '10000000-0000-4000-a000-000000000005',
      '10000000-0000-4000-a000-000000000006',
      '10000000-0000-4000-a000-000000000009',
    ],
    '10000000-0000-4000-a000-000000000005': [
      '10000000-0000-4000-a000-000000000001',
      '10000000-0000-4000-a000-000000000002',
      '10000000-0000-4000-a000-000000000003',
      '10000000-0000-4000-a000-000000000008',
      '10000000-0000-4000-a000-000000000010',
    ],
    '10000000-0000-4000-a000-000000000006': [
      '10000000-0000-4000-a000-000000000001',
      '10000000-0000-4000-a000-000000000002',
      '10000000-0000-4000-a000-000000000003',
      '10000000-0000-4000-a000-000000000010',
    ],
    '10000000-0000-4000-a000-000000000007': [
      '10000000-0000-4000-a000-000000000002',
      '10000000-0000-4000-a000-000000000006',
      '10000000-0000-4000-a000-000000000008',
    ],
    '10000000-0000-4000-a000-000000000008': [
      '10000000-0000-4000-a000-000000000001',
      '10000000-0000-4000-a000-000000000003',
      '10000000-0000-4000-a000-000000000006',
      '10000000-0000-4000-a000-000000000009',
    ],
    '10000000-0000-4000-a000-000000000009': [
      '10000000-0000-4000-a000-000000000004',
      '10000000-0000-4000-a000-000000000006',
      '10000000-0000-4000-a000-000000000008',
    ],
    '10000000-0000-4000-a000-000000000010': [
      '10000000-0000-4000-a000-000000000002',
      '10000000-0000-4000-a000-000000000006',
      '10000000-0000-4000-a000-000000000007',
    ],
  };

  static const Map<String, List<String>> _offlineChefRecipeNames = {
    '10000000-0000-4000-a000-000000000001': [
      'thịt kho tộ',
      'bún thịt nướng chả giò',
      'canh bí xanh nấu tôm',
      'cá hồi sốt mật ong',
    ],
    '10000000-0000-4000-a000-000000000002': [
      'canh cần ô cá thác lác',
      'canh cần ô nấu thịt bằm',
      'cơm sườn trứng',
      'trứng sốt cà chua',
    ],
    '10000000-0000-4000-a000-000000000003': [
      'salad bơ trứng lòng đào',
      'bún gà trộn thanh mát',
      'cơm gà nướng chanh',
      'cá nướng lá chuối',
    ],
    '10000000-0000-4000-a000-000000000004': [
      'bánh pancake trái cây',
      'bánh mì thịt nướng rau củ',
      'bánh bắp kẹp thịt xé đậu đen',
      'bánh bắp phô mai bò xé',
    ],
    '10000000-0000-4000-a000-000000000005': [
      'canh cần ô đậu hũ nấm chay',
      'đậu hũ sốt cà chua',
      'cải xanh xào tỏi',
      'súp nấm kem',
    ],
  };

  Recipe? findLinkedRecipe(CommunityPost post) {
    final lid = post.linkedRecipeId?.trim() ?? '';
    if (lid.isNotEmpty) {
      for (final r in recipes) {
        if (r.id == lid) return r;
      }
    }
    final dish = _normToken(post.dishName ?? '');
    if (dish.isEmpty) return null;
    for (final r in recipes) {
      if (_normToken(r.name) == dish) return r;
    }
    if (dish.length >= 4) {
      for (final r in recipes) {
        final rn = _normToken(r.name);
        if (rn.contains(dish) || dish.contains(rn)) return r;
      }
    }
    return null;
  }

  List<Recipe> findOfflineRecipesForUser(String userId) {
    final mappedNames = _offlineChefRecipeNames[userId] ?? const <String>[];
    return recipes.where((r) {
      if (r.isPrivate) return false;
      if (r.authorId == userId) return true;
      return mappedNames.contains(r.name.trim().toLowerCase());
    }).toList();
  }

  List<CommunityPost> findOfflinePostsForUser(String userId) {
    final fromState = posts.where((p) => !p.isPrivate && p.authorId == userId).toList();
    final persona = _offlineSeedCatalog.cast<SocialUserCard?>().firstWhere(
          (u) => u?.id == userId,
          orElse: () => null,
        );
    if (persona == null) return fromState;

    final seedPosts = _buildOfflinePostsForPersona(persona);
    final seenIds = fromState.map((e) => e.id).toSet();
    final merged = List<CommunityPost>.from(fromState);
    for (final sp in seedPosts) {
      if (seenIds.add(sp.id)) merged.add(sp);
    }
    return merged;
  }

  List<CommunityPost> _buildOfflinePostsForPersona(SocialUserCard u) {
    final specs = switch (u.id) {
      '10000000-0000-4000-a000-000000000001' => [
          (
            'op-01',
            'Thịt kho tộ đậm đà cho mâm cơm tối cuối tuần',
            'Kho nhỏ lửa với nước dừa tươi để miếng thịt mềm tan, nước kho sánh vàng ôm lấy hạt cơm nóng. Ai thích ăn cay nhớ thêm vài lát ớt hiểm nhé.',
            'Thịt kho tộ',
            'assets/images/recipes/thit_kho_to.jpg',
            26,
          ),
          (
            'op-02',
            'Bún thịt nướng chả giò thơm lừng vị sả ướp',
            'Bí quyết để thịt nướng không bị khô là ướp thêm chút mật ong và dầu điều trước khi nướng áp chảo hoặc nồi chiên không dầu.',
            'Bún thịt nướng chả giò',
            'assets/images/recipes/bun_thit_nuong_cha_gio.jpg',
            19,
          ),
          (
            'op-03',
            'Mẹo khử mùi cá nước ngọt và canh bí xanh nấu tôm ngọt tự nhiên',
            'Chỉ cần bóp nhẹ cá hoặc tôm với ít gừng đập giập và muối hạt rồi tráng sạch, nồi canh sẽ trong veo và dậy hương hẳn.',
            'Canh bí xanh nấu tôm',
            'assets/images/recipes/real_canh_bi_xanh.jpg',
            15,
          ),
        ],
      '10000000-0000-4000-a000-000000000002' => [
          (
            'op-04',
            'Canh cần ô cá thác lác thanh mát giải nhiệt chiều hè',
            'Chả cá thác lác quết đều cùng hành thì là cho dai giòn, thả vào nước sôi vừa chín tới giúp tô canh ngọt thanh không ngấy.',
            'Canh cần ô cá thác lác',
            'assets/images/recipes/canh_can_o_ca_thac_lac.jpg',
            21,
          ),
          (
            'op-05',
            'Gợi ý cơm sườn trứng đủ chất chỉ 30 phút buổi tối',
            'Cắt sườn mỏng vừa ăn, áp chảo lửa vừa giữ độ mọng kết hợp trứng ốp la lòng đào cho cả nhà ăn ngon miệng.',
            'Cơm sườn trứng',
            'assets/images/recipes/com_suon_trung.jpg',
            17,
          ),
        ],
      '10000000-0000-4000-a000-000000000003' => [
          (
            'op-06',
            'Salad bơ trứng lòng đào sốt chanh mật ong',
            'Bơ sáp béo tự nhiên thay thế hoàn toàn sốt mayonnaise nhiều calo. Trứng luộc đúng 6 phút 30 giây sẽ giữ lòng đào dẻo mịn.',
            'Salad bơ trứng lòng đào',
            'assets/images/recipes/salad_bo_trung.jpg',
            28,
          ),
          (
            'op-07',
            'Cơm gà nướng chanh thảo mộc cho ngày bận rộn',
            'Ướp ức gà với vỏ chanh vàng bào mịn, tỏi băm và chút dầu ô liu giúp thịt mềm ẩm, giữ trọn đạm sạch cho bữa trưa.',
            'Cơm gà nướng chanh',
            'assets/images/recipes/com_ga_nuong_chanh.jpg',
            16,
          ),
        ],
      '10000000-0000-4000-a000-000000000004' => [
          (
            'op-08',
            'Bánh pancake trái cây xốp nhẹ không cần lò nướng',
            'Đánh nhẹ bột đến khi vừa quyện, không khuấy quá kỹ để giữ bánh tơi xốp và nổi bọt khí đều khi áp chảo chống dính.',
            'Bánh pancake trái cây',
            'assets/images/recipes/banh_pancake_trai_cay.jpg',
            24,
          ),
          (
            'op-09',
            'Cách căn nhiệt chiên bánh mì thịt nướng giòn rụm',
            'Làm nóng chảo vừa đủ trước khi cho bánh và phần nhân thịt xé vào, giữ độ giòn ngoài mềm trong đến tận bữa xế.',
            'Bánh mì thịt nướng rau củ',
            'assets/images/recipes/banh_mi_thit_nuong_rau_cu.jpg',
            14,
          ),
        ],
      '10000000-0000-4000-a000-000000000005' => [
          (
            'op-10',
            'Canh cần ô đậu hũ nấm chay ngọt thanh từ rau củ',
            'Ninh nhẹ nấm đông cô và củ cải tạo nước dùng ngọt hậu tự nhiên mà không cần nhiều hạt nêm.',
            'Canh cần ô đậu hũ nấm chay',
            'assets/images/recipes/canh_can_o_dau_hu_nam_chay.jpg',
            22,
          ),
          (
            'op-11',
            'Đậu hũ sốt cà chua thấm vị đưa cơm ngày rằm',
            'Thấm khô miếng đậu hũ rồi chiên vàng giòn vỏ ngoài, sốt cùng cà chua chín nhuyễn giúp gia vị bám đều.',
            'Đậu hũ sốt cà chua',
            'assets/images/recipes/dau_hu_sot_ca_chua.jpg',
            18,
          ),
        ],
      '10000000-0000-4000-a000-000000000006' => [
          (
            'op-12',
            'Cuối tuần vào bếp nấu bún gà trộn thanh mát cho cả nhà',
            'Lần đầu thử nêm sốt theo định lượng trong SmartCook mà ai ở nhà cũng khen vừa vị!',
            'Bún gà trộn thanh mát',
            'assets/images/recipes/real_bun_ga_tron.jpg',
            12,
          ),
        ],
      '10000000-0000-4000-a000-000000000007' => [
          (
            'op-13',
            'Trải nghiệm nấu hủ tiếu cá hồi thanh ngọt buổi sáng',
            'Sự kết hợp giữa cá hồi béo ngậy và nước dùng thanh nhẹ hóa ra cực kỳ hợp khẩu vị!',
            'Hủ tiếu cá hồi',
            'assets/images/recipes/hu_tieu_ca_hoi.jpg',
            11,
          ),
        ],
      '10000000-0000-4000-a000-000000000008' => [
          (
            'op-14',
            'Thành phẩm đĩa trứng sốt cà chua đầu tiên của người mới học nấu',
            'Nhờ hướng dẫn canh lửa vừa 5 phút nên phần sốt không bị khét mà trứng rất mềm thơm.',
            'Trứng sốt cà chua',
            'assets/images/recipes/trung_sot_ca_chua.jpg',
            15,
          ),
        ],
      '10000000-0000-4000-a000-000000000009' => [
          (
            'op-15',
            'Bánh pancake trái cây ít đường cho bữa sáng cuối tuần',
            'Thay đường trắng bằng chuối chín nghiền và chút mật ong, mùi thơm dịu mà không bị ngọt gắt.',
            'Bánh pancake trái cây',
            'assets/images/recipes/banh_pancake_trai_cay.jpg',
            13,
          ),
        ],
      '10000000-0000-4000-a000-000000000010' => [
          (
            'op-16',
            'Tối nay nhà mình làm gà nướng bơ tỏi đổi vị',
            'Cánh gà thấm vị bơ tỏi vàng ươm, ăn kèm salad giòn tan làm cả bàn ăn hết sạch trong tích tắc.',
            'Gà nướng bơ tỏi',
            'assets/images/recipes/ga_nuong_bo_toi.jpg',
            14,
          ),
        ],
      _ => const <(String, String, String, String, String, int)>[],
    };

    return specs
        .map(
          (item) => CommunityPost(
            id: item.$1,
            authorId: u.id,
            author: u.fullName,
            authorUsername: u.username,
            authorAvatarUrl: u.avatarUrl,
            authorRole: u.communityRole,
            authorSpecialty: u.specialty,
            authorRoleBadge: u.roleBadge,
            authorIsDemo: u.isDemo,
            isDemo: true,
            title: item.$2,
            text: item.$3,
            dishName: item.$4,
            imageUrl: item.$5,
            likes: item.$6,
            comments: 2,
            followingAuthor: _followedUserIds.contains(u.id),
            createdAt: DateTime.now().subtract(const Duration(days: 2)),
          ),
        )
        .toList();
  }

  List<SocialUserCard> getOfflineFollowList(String userId, {required bool showFollowers}) {
    final ids = <String>[];
    if (showFollowers) {
      ids.addAll(_offlineFollowersByUser[userId] ?? const <String>[]);
    } else {
      for (final entry in _offlineFollowersByUser.entries) {
        if (entry.value.contains(userId)) {
          ids.add(entry.key);
        }
      }
    }
    final result = <SocialUserCard>[];
    for (final id in ids) {
      final match = _offlineSeedCatalog.cast<SocialUserCard?>().firstWhere(
            (u) => u?.id == id,
            orElse: () => null,
          );
      if (match != null) {
        match.isFollowing = _followedUserIds.contains(match.id);
        match.isFollowedBy = _followedUserIds.contains(userId);
        result.add(match);
      }
    }
    if (showFollowers && _followedUserIds.contains(userId)) {
      result.insert(
        0,
        SocialUserCard(
          id: currentUserId ?? 'demo-user-me',
          fullName: displayName,
          username: myProfile?.username ?? 'ban_smartcook',
          avatarUrl: myProfile?.avatarUrl ?? 'assets/images/avatars/chef_minh_anh.jpg',
          bio: myProfile?.bio ?? 'Thành viên SmartCook',
          isFollowing: false,
          isFollowedBy: false,
        ),
      );
    }
    return result;
  }

  UserProfile? findOfflineUserProfile(String userId) {
    for (final u in _offlineSeedCatalog) {
      if (u.id == userId) {
        final offlinePosts = findOfflinePostsForUser(userId);
        final offlineRecipes = findOfflineRecipesForUser(userId);
        final offlineFollowing = getOfflineFollowList(userId, showFollowers: false);
        return UserProfile(
          id: u.id,
          fullName: u.fullName,
          username: u.username,
          avatarUrl: u.avatarUrl,
          coverUrl: u.coverUrl,
          bio: u.bio,
          communityRole: u.communityRole,
          specialty: u.specialty,
          roleBadge: u.roleBadge,
          specialtyGroup: u.specialtyGroup,
          isDemo: u.isDemo,
          postsCount: offlinePosts.length > u.postsCount ? offlinePosts.length : u.postsCount,
          recipesCount: offlineRecipes.length > u.recipesCount ? offlineRecipes.length : u.recipesCount,
          followersCount: u.followersCount,
          followingCount: offlineFollowing.length,
          isFollowing: _followedUserIds.contains(u.id),
          createdAt: u.createdAt,
        );
      }
    }
    return null;
  }

  Future<void> loadSocialDiscovery({String role = 'all'}) async {
    if (discoveryLoading && socialDiscoveryFilter == role) return;
    socialDiscoveryFilter = role;
    discoveryError = null;
    if (!api.isConfigured) {
      final filtered = _offlineSeedCatalog.where((u) {
        u.isFollowing = _followedUserIds.contains(u.id);
        return matchesSocialFilter(u, role);
      }).toList();
      suggestedUsers = filtered.where((u) => !u.isFollowing).toList();
      newUsers = List<SocialUserCard>.from(filtered)
        ..sort((a, b) => (b.createdAt ?? DateTime(2020)).compareTo(a.createdAt ?? DateTime(2020)));
      discoveryLoading = false;
      Future.microtask(notifyListeners);
      return;
    }

    discoveryLoading = true;
    Future.microtask(notifyListeners);
    try {
      final rawNew = await api.getNewestUsers(limit: 30, role: role);
      final rawSug = await api.getSuggestedUsers(limit: 30, role: role);
      newUsers = rawNew
          .map((e) => SocialUserCard.fromJson(e as Map<String, dynamic>, baseUrl: api.baseUrl))
          .toList();
      suggestedUsers = rawSug
          .map((e) => SocialUserCard.fromJson(e as Map<String, dynamic>, baseUrl: api.baseUrl))
          .toList();
    } catch (e) {
      discoveryError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      discoveryLoading = false;
      notifyListeners();
    }
  }

  // Notifications
  Future<void> markNotificationRead(String id) async {
    final notif = notifications.firstWhere((n) => n.id == id, orElse: () => notifications.first);
    notif.read = true;
    notifyListeners();
    if (api.isConfigured) {
      try {
        await api.markNotificationRead(id);
      } catch (_) {}
    }
  }
}
