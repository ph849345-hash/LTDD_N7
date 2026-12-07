import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/design_tokens.dart';
import '../core/zodiac_data.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../widgets/smartcook_media_cache.dart';

class AppState extends ChangeNotifier {
  static const _prefSeasonKey = 'smartcook_seasonal_theme';
  static const _prefModeKey = 'smartcook_theme_mode';
  static const _prefMotionKey = 'smartcook_motion_enabled';
  static const _prefFavSeasonsKey = 'smartcook_favorite_seasons';
  static const _prefPostPrivacyKey = 'smartcook_post_privacy';
  static const _prefDemoProfileKey = 'smartcook_demo_profile_v1';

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
      await _loadDemoProfileFromPrefs(prefs);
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
      imageUrl: 'assets/images/recipes/ca_hoi_sot_mat_ong.jpg',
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
      imageUrl: 'assets/images/recipes/bun_ga_tron.jpg',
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
      imageUrl: 'assets/images/recipes/canh_bi_nau_tom.jpg',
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
  String mealPlanLabel = 'Tuần này';
  List<Recipe> plannedRecipes = [];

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

  Future<void> logout() async {
    await api.logout();
    isLoggedIn = false;
    selectedTab = 0;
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
        recipes = remoteRecipes.map((r) => Recipe.fromJson(r as Map<String, dynamic>)).toList();
      }

      final remoteFridge = await api.getFridgeItems();
      fridgeItems = remoteFridge.map((f) => FridgeItem.fromJson(f as Map<String, dynamic>)).toList();

      final remoteShopping = await api.getShoppingItems();
      shoppingItems = remoteShopping.map((s) => ShoppingItem.fromJson(s as Map<String, dynamic>)).toList();

      await refreshFeed();
      await refreshStories();

      final remoteNotifs = await api.getNotifications();
      if (remoteNotifs.isNotEmpty) {
        notifications = remoteNotifs.map((n) => AppNotification.fromJson(n as Map<String, dynamic>)).toList();
      }

      notifyListeners();
    } catch (_) {}
  }

  // Recipes
  Future<void> toggleSaved(Recipe recipe) async {
    recipe.saved = !recipe.saved;
    notifyListeners();
    if (api.isConfigured) {
      try {
        final saved = await api.toggleFavoriteRecipe(recipe.id);
        recipe.saved = saved;
        notifyListeners();
      } catch (_) {}
    }
  }

  // Fridge
  Future<void> addFridgeItem(FridgeItem item) async {
    if (api.isConfigured) {
      try {
        final saved = await api.addFridgeItem({
          'name': item.name,
          'quantity': item.quantity,
          'unit': item.unit,
          'expiryDate': item.expiry.toIso8601String().substring(0, 10),
        });
        item = FridgeItem.fromJson(saved);
      } catch (_) {}
    }
    fridgeItems.insert(0, item);
    notifyListeners();
  }

  Future<void> updateFridgeItem(FridgeItem item) async {
    if (api.isConfigured) {
      try {
        final saved = await api.updateFridgeItem(item.id, {
          'name': item.name,
          'quantity': item.quantity,
          'unit': item.unit,
          'expiryDate': item.expiry.toIso8601String().substring(0, 10),
        });
        item.name = saved['name'].toString();
        item.quantity = (saved['quantity'] as num?)?.toDouble() ?? item.quantity;
        item.unit = saved['unit'].toString();
      } catch (_) {}
    }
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

  // AI Recognition Flow
  Future<List<FridgeItem>> recognizeIngredients(XFile image) async {
    if (api.isConfigured) {
      final res = await api.recognizeIngredients(image);
      final rawItems = res['suggestedItems'] as List<dynamic>? ?? [];
      return rawItems.map((r) => FridgeItem.fromJson(r as Map<String, dynamic>)).toList();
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
  Future<void> addShoppingItem(String name, double amount, String unit, int price) async {
    if (api.isConfigured) {
      try {
        final saved = await api.addShoppingItem(name, amount, unit, price);
        shoppingItems.add(ShoppingItem.fromJson(saved));
        notifyListeners();
        return;
      } catch (_) {}
    }
    shoppingItems.add(ShoppingItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      amount: amount,
      unit: unit,
      price: price,
    ));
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

  Future<void> removeShoppingItem(String id) async {
    if (api.isConfigured) {
      try {
        await api.deleteShoppingItem(id);
      } catch (_) {}
    }
    shoppingItems.removeWhere((e) => e.id == id);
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
  void generateMealPlan(int budget, {int memberCount = 3}) {
    weeklyBudget = budget;
    servings = memberCount;
    plannedRecipes = recipes.where((r) => r.costForServings(memberCount) <= (budget ~/ 4)).toList();
    if (plannedRecipes.isEmpty) plannedRecipes = recipes.take(3).toList();

    for (final recipe in plannedRecipes) {
      for (final ing in recipe.ingredients) {
        final scaledAmount = ing.amountForServings(memberCount, recipe.servings);
        final inFridge = fridgeItems.any((f) => f.name.toLowerCase().contains(ing.name.toLowerCase()));
        if (!inFridge && !shoppingItems.any((s) => s.name.toLowerCase() == ing.name.toLowerCase())) {
          addShoppingItem(ing.name, scaledAmount, ing.unit, (scaledAmount * 110).round());
        }
      }
    }
    notifyListeners();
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
            .map((p) => CommunityPost.fromJson(p as Map<String, dynamic>, baseUrl: api.baseUrl))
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
          .map((p) => CommunityPost.fromJson(p as Map<String, dynamic>, baseUrl: api.baseUrl))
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

  Future<void> toggleLike(CommunityPost post) async {
    post.liked = !post.liked;
    post.likes += post.liked ? 1 : -1;
    if (post.likes < 0) post.likes = 0;
    notifyListeners();
    if (api.isConfigured) {
      try {
        final res = await api.likeCommunityPostResult(post.id);
        post.likes = (res['likes'] as num?)?.toInt() ?? post.likes;
        if (res.containsKey('liked')) post.liked = res['liked'] == true;
        notifyListeners();
      } catch (_) {}
    }
  }

  void toggleBookmarkPost(CommunityPost post) {
    post.bookmarked = !post.bookmarked;
    notifyListeners();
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

  Future<void> addComment(String postId, String content) async {
    final post = posts.where((p) => p.id == postId).firstOrNull;
    if (post == null) return;
    if (api.isConfigured) {
      final saved = await api.addPostComment(postId, content);
      post.commentsList.add(PostComment.fromJson(saved));
      post.comments++;
      notifyListeners();
      return;
    }
    post.commentsList.add(PostComment(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      author: displayName,
      content: content,
      timeAgo: 'Vừa xong',
    ));
    post.comments++;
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
      final created = CommunityPost.fromJson(saved, baseUrl: api.baseUrl);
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
      final updated = CommunityPost.fromJson(saved, baseUrl: api.baseUrl);
      final idx = posts.indexWhere((e) => e.id == post.id);
      if (idx != -1) {
        posts[idx] = updated;
      }
      notifyListeners();
      return;
    }

    final idx = posts.indexWhere((e) => e.id == post.id);
    if (idx != -1) {
      final cur = posts[idx];
      final effectivePrivKey = privKey ?? cur.privacyKey;
      posts[idx] = CommunityPost(
        id: cur.id,
        authorId: cur.authorId,
        author: cur.author,
        authorAvatarUrl: cur.authorAvatarUrl,
        text: text != null ? text.trim() : cur.text,
        likes: cur.likes,
        comments: cur.comments,
        liked: cur.liked,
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
      notifyListeners();
    }
  }

  Future<void> deletePost(CommunityPost post) async {
    if (api.isConfigured) {
      await api.deleteCommunityPost(post.id);
    }
    posts.removeWhere((p) => p.id == post.id);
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
    XFile? coverFile,
    DateTime? birthday,
    bool clearBirthday = false,
    String? birthdayVisibility,
    bool? showZodiac,
    bool? discoverable,
  }) async {
    String? avatarUrl = myProfile?.avatarUrl;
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
        if (avatarFile != null) 'avatarUrl': avatarUrl,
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
    if (avatarFile != null) {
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
