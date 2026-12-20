import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/design_tokens.dart';
import '../core/dietary_matcher.dart';
import '../core/meal_planner.dart';
import '../core/recipe_catalog.dart';
import '../core/zodiac_data.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../services/engagement_api.dart';
import '../widgets/smartcook_media_cache.dart';

class AppState extends ChangeNotifier {
  static const _prefSeasonKey = 'smartcook_seasonal_theme';
  static const _prefModeKey = 'smartcook_theme_mode';
  static const _prefMotionKey = 'smartcook_motion_enabled';
  static const _prefFavSeasonsKey = 'smartcook_favorite_seasons';
  static const _prefPostPrivacyKey = 'smartcook_post_privacy';
  static const _prefDemoProfileKey = 'smartcook_demo_profile_v1';
  static const _prefBookmarkedPostsKey = 'smartcook_bookmarked_posts_v1';
  static const _prefPersonalizationKey = 'smartcook_personalization_v1';

  AppState({ApiService? apiService}) : api = apiService ?? ApiService();

  final ApiService api;
  bool isLoggedIn = false;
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
  Set<String> favoriteSeasons = {'classic', 'sakura'};

  SmartCookSeason get effectiveSeason => previewSeason ?? seasonalTheme;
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

  Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      seasonalTheme = SmartCookSeasonInfo.fromKey(prefs.getString(_prefSeasonKey));
      themePreference = SmartCookThemePreferenceExt.fromKey(prefs.getString(_prefModeKey));
      motionEnabled = prefs.getBool(_prefMotionKey) ?? true;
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
      await _loadDemoProfileFromPrefs(prefs);
      await _loadDemoPersonalizationFromPrefs(prefs);
      notifyListeners();
    } catch (_) {}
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

  void setPreviewSeason(SmartCookSeason? season) {
    previewSeason = season;
    notifyListeners();
  }

  Future<void> setSeasonalTheme(SmartCookSeason season) async {
    seasonalTheme = season;
    previewSeason = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefSeasonKey, season.key);
    } catch (_) {}
    if (api.isConfigured && isLoggedIn) {
      try {
        await api.saveThemePreference(seasonalTheme.key, themePreference.key);
      } catch (_) {}
    }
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
        await api.saveThemePreference(seasonalTheme.key, themePreference.key);
      } catch (_) {}
    }
  }

  void completeOnboarding() {
    hasSeenOnboarding = true;
    notifyListeners();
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
        RecipeIngredient('Mật ong nguyên chất', 2, 'muỗng'),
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
      text: 'Hôm nay mình thử làm món cá hồi sốt mật ong theo công thức của SmartCook. Sốt ngọt dịu sánh mượt, ăn cùng rau xanh rất hợp!',
      dishName: 'Cá hồi sốt mật ong',
      imageUrl: 'assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg',
      isOwner: true,
      likes: 142,
      comments: 1,
      commentsList: [
        PostComment(
          id: 'c1',
          author: 'Đầu bếp Hoàng',
          content: 'Món này nhìn ngon mắt quá, màu sắc rất hài hòa!',
          timeAgo: '10 phút trước',
        ),
      ],
    ),
    CommunityPost(
      id: 'p2',
      authorId: 'demo-user-linh',
      author: 'Bếp nhà Linh',
      text: 'Một bữa cơm trưa nhanh gọn chỉ với thịt gà và dưa leo còn trong tủ lạnh. Đừng quên tận dụng thực phẩm sắp đến hạn nhé!',
      dishName: 'Bún gà trộn thanh mát',
      imageUrl: 'assets/images/recipes/real_bun_ga_tron.jpg',
      likes: 89,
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
  int? mealPlanMaxMinutes = 30;
  bool mealPlanPreferFridge = true;
  bool mealPlanApplyFamilyFilter = true;
  bool mealPlanBudgetSaver = false;

  // Cá nhân hóa ăn uống & hồ sơ thành viên gia đình (Mục 3)
  DietaryPreferences dietaryPreferences = DietaryPreferences();
  List<FamilyMemberProfile> familyMembers = [];

  int get familyServingCount => familyMembers.isEmpty ? servings : familyMembers.length;

  Set<String> get allFamilyAllergies => {
        ...dietaryPreferences.allergies,
        for (final m in familyMembers) ...m.allergies,
      };

  Set<String> get allFamilyDislikes => {
        ...dietaryPreferences.dislikes,
        for (final m in familyMembers) ...m.dislikes,
      };

  Set<String> get allFamilyExcludedIngredients => {
        ...allFamilyAllergies,
        ...allFamilyDislikes,
      };

  Set<String> get allFamilySpecialAudiences => {
        for (final m in familyMembers)
          if (m.groupType != DietaryMatcher.audienceAdult) m.groupType,
      };

  Set<String> get allFamilyDiets => {
        ...dietaryPreferences.diets,
        for (final m in familyMembers) ...m.diets,
      };

  bool get hasFamilyPersonalization =>
      familyMembers.isNotEmpty ||
      dietaryPreferences.likes.isNotEmpty ||
      dietaryPreferences.diets.isNotEmpty ||
      dietaryPreferences.allergies.isNotEmpty ||
      dietaryPreferences.dislikes.isNotEmpty;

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

  Future<int> addScaledMissingIngredientsToShopping(
    Recipe recipe,
    int targetServings, {
    Set<String> alreadyHaveNames = const {},
  }) async {
    final safeServings = targetServings.clamp(1, 30);
    final scaledCost = recipe.costForServings(safeServings);
    final ingCount = recipe.ingredients.isEmpty ? 1 : recipe.ingredients.length;
    final rawEach = (scaledCost / ingCount).round();
    final priceEach = ((rawEach / 1000).round() * 1000).clamp(2000, 500000);
    final note = 'Món: ${recipe.name} ($safeServings người)';
    final haveNorm = alreadyHaveNames.map((e) => e.toLowerCase().trim()).toSet();
    int added = 0;

    for (final ing in recipe.ingredients) {
      final ingLower = ing.name.toLowerCase().trim();
      if (haveNorm.contains(ingLower)) continue;
      final inFridge = fridgeItems.any(
        (f) =>
            !f.isExpired &&
            (f.name.toLowerCase().contains(ingLower) || ingLower.contains(f.name.toLowerCase())),
      );
      if (inFridge) continue;
      final alreadyQueued = shoppingItems.any(
        (s) =>
            !s.bought &&
            s.name.toLowerCase().trim() == ingLower &&
            (s.sourceNote ?? '') == note,
      );
      if (alreadyQueued) continue;

      final scaledAmount = double.parse(
        ing.amountForServings(safeServings, recipe.servings).toStringAsFixed(2),
      );
      await addShoppingItem(ing.name, scaledAmount, ing.unit, priceEach, sourceNote: note);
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
  int get shoppingTotal => shoppingItems.where((e) => !e.bought).fold(0, (sum, item) => sum + item.price);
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
          await _loadDemoProfileFromPrefs(prefs);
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
        displayName = (user['fullName'] ?? name).toString();
        email = value.trim();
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
    _remoteBookmarkedPosts = [];
    dietaryPreferences = DietaryPreferences();
    familyMembers = [];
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
      seasonalTheme = SmartCookSeasonInfo.fromKey(res['seasonalTheme']?.toString());
      themePreference = SmartCookThemePreferenceExt.fromKey(res['themeMode']?.toString());
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefSeasonKey, seasonalTheme.key);
      await prefs.setString(_prefModeKey, themePreference.key);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> syncAllFromServer() async {
    if (!api.isConfigured) return;
    try {
      try {
        final profMap = await api.getMyProfile();
        myProfile = UserProfile.fromJson(profMap, baseUrl: api.baseUrl);
        currentUserId = myProfile!.id;
        displayName = myProfile!.fullName;
        email = myProfile!.email ?? email;
        phoneNumber = myProfile!.phoneNumber;
        phoneVerified = myProfile!.phoneVerified;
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

      final remoteShopping = await api.getShoppingItems();
      shoppingItems = remoteShopping.map((s) => ShoppingItem.fromJson(s as Map<String, dynamic>)).toList();

      await refreshFeed();
      await refreshBookmarkedPosts();
      await refreshStories();
      await refreshRecipeCollections();
      await refreshPersonalization();

      final remoteNotifs = await api.getNotifications();
      if (remoteNotifs.isNotEmpty) {
        notifications = remoteNotifs.map((n) => AppNotification.fromJson(n as Map<String, dynamic>)).toList();
      }

      notifyListeners();
    } catch (_) {}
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
      String? uploadedImageUrl;
      if (imageFile != null) {
        final urls = await api.uploadCommunityImages([imageFile]);
        if (urls.isNotEmpty) uploadedImageUrl = urls.first;
      }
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
        if (uploadedImageUrl != null) 'imageUrl': uploadedImageUrl,
        'ingredients': ingredients
            .map((i) => {'name': i.name.trim(), 'amount': i.amount, 'unit': i.unit.trim()})
            .toList(),
        'steps': steps.map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
      });
      final created = Recipe.fromJson(createdJson, baseUrl: api.baseUrl);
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

  /// Gọi Gemini AI tạo thêm các công thức món ăn phổ biến theo từ khóa người dùng tìm kiếm.
  Future<String> aiSearchRecipes({
    required String query,
    String? category,
    String? difficulty,
    String? ingredient,
    String? audience,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.length < 2) {
      throw Exception('Vui lòng nhập từ khóa món ăn (ít nhất 2 ký tự).');
    }
    if (api.isConfigured) {
      final res = await api.aiSearchRecipes(
        query: cleanQuery,
        category: category,
        difficulty: difficulty,
        ingredient: ingredient,
        audience: audience,
      );
      final raw = res['recipes'] as List<dynamic>? ?? [];
      final existingIds = recipes.map((r) => r.id).toSet();
      for (final item in raw) {
        final r = Recipe.fromJson(item as Map<String, dynamic>, baseUrl: api.baseUrl);
        if (existingIds.add(r.id)) {
          recipes.insert(0, r);
        }
      }
      notifyListeners();
      return (res['message'] ?? 'AI đã tìm thêm công thức mới!').toString();
    }

    // Chế độ demo offline
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final demoRecipe = Recipe(
      id: 'ai-recipe-${DateTime.now().microsecondsSinceEpoch}',
      name: '$cleanQuery kiểu nhà làm đặc biệt',
      category: (category != null && category != 'Tất cả') ? category : 'Bữa sáng',
      minutes: 20,
      prepMinutes: 8,
      cookMinutes: 12,
      difficulty: (difficulty != null && difficulty != 'Tất cả') ? difficulty : 'Dễ',
      cost: 45000,
      servings: 2,
      description: 'Công thức biến tấu phổ biến cho $cleanQuery, nhanh gọn và dễ làm tại nhà.',
      ingredients: [
        RecipeIngredient(cleanQuery, 2, 'phần'),
        RecipeIngredient('Gia vị cơ bản', 1, 'phần'),
      ],
      steps: [
        'Sơ chế sạch các nguyên liệu chuẩn bị cho món $cleanQuery.',
        'Chế biến và nêm nếm gia vị vừa ăn trên lửa vừa rồi thưởng thức nóng.',
      ],
    );
    recipes.insert(0, demoRecipe);
    notifyListeners();
    return 'AI đã gợi ý thêm 1 công thức mới cho "$cleanQuery"!';
  }

  Future<void> toggleSaved(Recipe recipe) async {
    final previous = recipe.saved;
    recipe.saved = !previous;
    notifyListeners();
    if (api.isConfigured) {
      try {
        final saved = await api.toggleFavoriteRecipe(recipe.id);
        recipe.saved = saved;
        notifyListeners();
      } catch (e) {
        recipe.saved = previous;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
        notifyListeners();
        rethrow;
      }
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
  }) async {
    final safeRating = rating.clamp(1, 5);
    final cleanComment = comment.trim();
    if (api.isConfigured) {
      final res = await api.submitRecipeReview(
        recipe.id,
        rating: safeRating,
        comment: cleanComment,
      );
      recipe.rating = (res['rating'] as num?)?.toDouble() ?? recipe.rating;
      recipe.reviewCount = (res['reviewCount'] as num?)?.toInt() ?? recipe.reviewCount;
      await fetchRecipeReviews(recipe);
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
        isOwner: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
    _recipeReviews[recipe.id] = list;
    final avg = list.fold<int>(0, (s, r) => s + r.rating) / list.length;
    recipe.rating = double.parse(avg.toStringAsFixed(1));
    recipe.reviewCount = list.length;
    notifyListeners();
    return 'Cảm ơn bạn đã đánh giá món ăn!';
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
      final saved = await api.addFridgeItem(
        item.toApiPayload(resolvedImageUrlOverride: resolvedImageUrl),
      );
      item = FridgeItem.fromJson(saved, baseUrl: api.baseUrl);
    } else if (resolvedImageUrl != null) {
      item.imageUrl = resolvedImageUrl;
    }
    fridgeItems.insert(0, item);
    purgeExpiredFridgeItemsLocally();
    notifyListeners();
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
    } else {
      if (clearImage) {
        item.imageUrl = null;
      } else if (nextImageUrl != null && nextImageUrl.isNotEmpty) {
        item.imageUrl = nextImageUrl;
      }
    }
    purgeExpiredFridgeItemsLocally();
    notifyListeners();
  }

  Future<void> removeFridgeItem(String id) async {
    if (api.isConfigured) {
      try {
        await api.deleteFridgeItem(id);
      } catch (_) {}
    }
    fridgeItems.removeWhere((e) => e.id == id);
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
      final targetLower = ing.name.toLowerCase();
      for (final item in sorted) {
        if (toRemove.contains(item.id)) continue;
        final itemLower = item.name.toLowerCase();
        if (itemLower.contains(targetLower) || targetLower.contains(itemLower)) {
          touched++;
          if (item.quantity <= needed + 0.0005) {
            toRemove.add(item.id);
          } else {
            item.quantity = double.parse((item.quantity - needed).toStringAsFixed(2));
          }
          break;
        }
      }
    }
    fridgeItems.removeWhere((e) => toRemove.contains(e.id));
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
    } else {
      purgeExpiredFridgeItemsLocally();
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

  // Shopping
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
        notifyListeners();
        return;
      } catch (_) {}
    }
    shoppingItems.insert(
      0,
      ShoppingItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        amount: amount,
        unit: unit,
        price: price,
        sourceNote: sourceNote,
      ),
    );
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
    notifyListeners();
  }

  Future<void> toggleBought(ShoppingItem item) async {
    item.bought = !item.bought;
    notifyListeners();
    if (api.isConfigured) {
      try {
        await api.toggleShoppingItem(item.id);
      } catch (_) {}
    }
  }

  Future<void> updateShoppingItemPrice(ShoppingItem item, int? actualPrice) async {
    item.actualPrice = actualPrice != null && actualPrice >= 0 ? actualPrice : null;
    notifyListeners();
    if (api.isConfigured) {
      try {
        final saved = await api.updateShoppingItemPrice(item.id, item.actualPrice);
        item.actualPrice = (saved['actualPrice'] as num?)?.toInt();
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> replaceShoppingItemWithSubstitute(
    ShoppingItem item,
    String newName,
    int newPrice,
  ) async {
    item.name = newName.trim();
    item.price = newPrice < 1000 ? 1000 : newPrice;
    item.actualPrice = null;
    notifyListeners();
    if (api.isConfigured) {
      try {
        final saved = await api.updateShoppingItem(
          item.id,
          name: item.name,
          price: item.price,
        );
        item.name = (saved['name'] ?? item.name).toString();
        item.price = (saved['price'] as num?)?.toInt() ?? item.price;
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
    if (api.isConfigured) {
      try {
        await api.deleteShoppingItem(id);
      } catch (_) {}
    }
    shoppingItems.removeWhere((e) => e.id == id);
    notifyListeners();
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
    for (final b in bought) {
      fridgeItems.add(FridgeItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: b.name,
        quantity: b.amount,
        unit: b.unit,
        expiry: DateTime.now().add(const Duration(days: 4)),
      ));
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
    final allergySafe = recipes.where((r) => recipeAllergyConflicts(r).isEmpty).toList();
    if (allergySafe.length >= 3) {
      extraNotes.add(
        'Một số tiêu chí gia đình quá chặt nên đã mở rộng nhẹ (vẫn tuyệt đối tránh nguyên liệu dị ứng).',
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

    if (syncShopping) {
      addMealPlanToShopping(dayIndex: safeScope == 'day' ? selectedDayIndex : null);
    }
    notifyListeners();
  }

  Future<int> addMealPlanToShopping({int? dayIndex}) async {
    final plan = mealPlan;
    if (plan == null) return 0;
    final aggregated = MealPlanner.aggregatedIngredients(
      plan,
      fridgeItems,
      dayIndex: dayIndex,
    ).where((e) => !e.inFridge);
    final planNote = 'Thực đơn tuần (${plan.members} người)';
    int added = 0;
    for (final need in aggregated) {
      final alreadyQueued = shoppingItems.any(
        (s) => !s.bought && s.name.toLowerCase().trim() == need.name.toLowerCase().trim(),
      );
      if (!alreadyQueued) {
        final roundedPrice = ((need.price / 1000).round() * 1000).clamp(2000, 500000);
        final amount = double.parse(need.amount.toStringAsFixed(1));
        if (api.isConfigured) {
          await addShoppingItem(
            need.name,
            amount,
            need.unit,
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
              unit: need.unit,
              price: roundedPrice,
              sourceNote: planNote,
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

  /// Đổi một bữa cụ thể (sáng/trưa/tối) trong ngày [dayIndex] sang món khác.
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
    notifyListeners();
    return true;
  }

  // Community (Phân trang, Chống trùng, Like, Follow & Quyền riêng tư)
  Future<void> refreshFeed() async {
    if (feedLoading) return;
    feedLoading = true;
    feedError = null;
    notifyListeners();

    try {
      if (api.isConfigured) {
        final res = await api.getCommunityPostsPage(page: 0, size: 10);
        final rawList = (res['posts'] as List<dynamic>? ?? []);
        final loaded = rawList
            .map((p) => EngagementApi.parsePost(p as Map<String, dynamic>, baseUrl: api.baseUrl))
            .toList();
        // Bảo toàn các bài viết riêng tư thuộc sở hữu cá nhân ở bộ nhớ cục bộ nếu có
        final myPrivateLocal = posts.where((p) => p.isPrivate && p.isOwner).toList();
        final seenIds = <String>{};
        final merged = <CommunityPost>[];
        for (final p in [...loaded, ...myPrivateLocal]) {
          if (seenIds.add(p.id)) merged.add(p);
        }
        posts = merged;
        feedPage = (res['page'] as num?)?.toInt() ?? 0;
        feedHasMore = res['hasMore'] == true;
      } else {
        feedPage = 0;
        feedHasMore = false;
      }
    } catch (e) {
      feedError = e.toString().replaceFirst('Exception: ', '');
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
      final res = await api.getCommunityPostsPage(page: nextPage, size: 10);
      final rawList = (res['posts'] as List<dynamic>? ?? []);
      final incoming = rawList
          .map((p) => EngagementApi.parsePost(p as Map<String, dynamic>, baseUrl: api.baseUrl))
          .toList();

      final existingIds = posts.map((e) => e.id).toSet();
      for (final item in incoming) {
        if (existingIds.add(item.id)) {
          posts.add(item);
        }
      }
      feedPage = (res['page'] as num?)?.toInt() ?? nextPage;
      feedHasMore = res['hasMore'] == true;
    } catch (e) {
      feedError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      feedLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> toggleLike(CommunityPost post) => reactToPost(post);

  /// Thả hoặc đổi biểu tượng cảm xúc kiểu Facebook cho bài viết.
  /// * Nếu [reaction] == null: bấm nhanh để bật/tắt ('love' hoặc bỏ cảm xúc hiện tại).
  /// * Nếu [reaction] trùng cảm xúc hiện tại: gỡ cảm xúc.
  /// * Nếu [reaction] khác cảm xúc hiện tại: chuyển sang cảm xúc mới (giữ nguyên tổng số lượt).
  Future<void> reactToPost(CommunityPost post, {String? reaction}) async {
    final prevReaction = post.myReaction ?? (post.liked ? 'love' : null);
    final updatedMap = Map<String, int>.from(post.reactions);

    String? nextReaction;
    int nextLikes = post.likes;

    if (prevReaction == null) {
      nextReaction = reaction ?? 'love';
      nextLikes = post.likes + 1;
      updatedMap[nextReaction] = (updatedMap[nextReaction] ?? 0) + 1;
    } else if (reaction == null || reaction == prevReaction) {
      nextReaction = null;
      nextLikes = (post.likes - 1).clamp(0, 1 << 30);
      final prevCount = (updatedMap[prevReaction] ?? 1) - 1;
      if (prevCount <= 0) {
        updatedMap.remove(prevReaction);
      } else {
        updatedMap[prevReaction] = prevCount;
      }
    } else {
      nextReaction = reaction;
      final prevCount = (updatedMap[prevReaction] ?? 1) - 1;
      if (prevCount <= 0) {
        updatedMap.remove(prevReaction);
      } else {
        updatedMap[prevReaction] = prevCount;
      }
      updatedMap[nextReaction] = (updatedMap[nextReaction] ?? 0) + 1;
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
      try {
        final res = await api.reactToCommunityPost(post.id, reaction: reaction);
        final serverLikes = (res['likes'] as num?)?.toInt() ?? post.likes;
        final serverReaction = res['myReaction']?.toString().trim();
        final resolvedReaction = (serverReaction != null && serverReaction.isNotEmpty)
            ? serverReaction
            : (res['liked'] == true ? (nextReaction ?? 'love') : null);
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
      } catch (_) {}
    }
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
    final nextSaved = !post.bookmarked;
    _applyBookmarkState(post, nextSaved);
    notifyListeners();

    if (api.isConfigured) {
      try {
        final res = await api.toggleBookmarkCommunityPost(post.id);
        final confirmed = res['bookmarked'] == true;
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
      result = {
        'userId': targetUserId,
        'isFollowing': !currentlyFollowing,
        'isFollowedBy': false,
        'isMutualFollow': false,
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

  Future<void> addComment(
    String postId,
    String content, {
    String? parentId,
    CommunityPost? targetPost,
  }) async {
    final matches = <CommunityPost>[
      if (targetPost != null) targetPost,
      ...posts.where((p) => p.id == postId),
      ..._remoteBookmarkedPosts.where((p) => p.id == postId),
    ];
    if (matches.isEmpty) return;
    final seenObjects = <int>{};
    final uniqueTargets = <CommunityPost>[];
    for (final m in matches) {
      if (seenObjects.add(identityHashCode(m))) {
        uniqueTargets.add(m);
      }
    }

    if (api.isConfigured) {
      final saved = await api.addPostComment(postId, content, parentId: parentId);
      EngagementApi.captureCommentMetaFromJson(saved);
      final comment = PostComment.fromJson(saved);
      for (final target in uniqueTargets) {
        if (!target.commentsList.any((c) => c.id.isNotEmpty && c.id == comment.id)) {
          target.commentsList.add(comment);
        }
        target.comments = target.commentsList.length > target.comments + 1
            ? target.commentsList.length
            : target.comments + 1;
      }
      notifyListeners();
      return;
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

    final primaryPost = uniqueTargets.first;
    final comment = PostComment(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      authorId: currentUserId,
      author: displayName,
      authorAvatarUrl: myProfile?.avatarUrl,
      content: content,
      timeAgo: 'Vừa xong',
      parentId: resolvedRootParentId,
      replyToAuthor: replyToAuthor,
      isPostAuthor: primaryPost.isOwner ||
          (primaryPost.authorId != null && primaryPost.authorId == currentUserId),
    );
    for (final target in uniqueTargets) {
      target.commentsList.add(comment);
      target.comments++;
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
        if (clearAvatar) 'avatarUrl': null else if (avatarFile != null) 'avatarUrl': avatarUrl,
        if (coverFile != null) 'coverUrl': coverUrl,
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

  Future<void> loadSocialDiscovery() async {
    if (discoveryLoading) return;
    discoveryLoading = true;
    discoveryError = null;
    notifyListeners();
    try {
      if (api.isConfigured) {
        final rawNew = await api.getNewestUsers(limit: 20);
        final rawSug = await api.getSuggestedUsers(limit: 20);
        newUsers = rawNew
            .map((e) => SocialUserCard.fromJson(e as Map<String, dynamic>, baseUrl: api.baseUrl))
            .toList();
        suggestedUsers = rawSug
            .map((e) => SocialUserCard.fromJson(e as Map<String, dynamic>, baseUrl: api.baseUrl))
            .toList();
      } else {
        newUsers = [];
        suggestedUsers = [];
      }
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
