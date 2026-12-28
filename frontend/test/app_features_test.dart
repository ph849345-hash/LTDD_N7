import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/core/theme_unlock_engine.dart';
import 'package:smartcook/core/zodiac_data.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/main_shell.dart';
import 'package:smartcook/screens/planner_screen.dart';
import 'package:smartcook/screens/theme_settings_screen.dart';
import 'package:smartcook/screens/theme_sheets.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/smartcook_bottom_nav.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppState Core Features Tests', () {
    late AppState state;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      state = AppState();
    });

    tearDown(() {
      state.dispose();
    });

    test('Initial state contains default recipes, fridge items, shopping items', () {
      expect(state.recipes.isNotEmpty, isTrue);
      expect(state.fridgeItems.isNotEmpty, isTrue);
      expect(state.shoppingItems.isNotEmpty, isTrue);
      expect(state.posts.isNotEmpty, isTrue);
      expect(state.notifications.isNotEmpty, isTrue);
    });

    test('Adding and removing fridge items updates counts', () async {
      final initialCount = state.fridgeItems.length;
      final newItem = FridgeItem(
        id: 'test-item-1',
        name: 'Thịt bò Úc',
        quantity: 500,
        unit: 'g',
        expiry: DateTime.now().add(const Duration(days: 5)),
        category: 'Thực phẩm',
      );
      await state.addFridgeItem(newItem);
      expect(state.fridgeItems.length, equals(initialCount + 1));
      expect(state.fridgeItems.first.name, equals('Thịt bò Úc'));

      await state.removeFridgeItem(newItem.id);
      expect(state.fridgeItems.length, equals(initialCount));
    });

    test('Toggling shopping item and transferring to fridge', () async {
      final initialFridgeCount = state.fridgeItems.length;
      final item = state.shoppingItems.first;
      expect(item.bought, isFalse);

      await state.toggleBought(item);
      expect(item.bought, isTrue);

      await state.transferBoughtToFridge();
      expect(state.fridgeItems.length, greaterThanOrEqualTo(initialFridgeCount));
      expect(state.shoppingItems.contains(item), isFalse);
    });

    test('Recipe favorite toggle updates state', () async {
      final recipe = state.recipes.first;
      final initialSaved = recipe.saved;

      await state.toggleSaved(recipe);
      expect(recipe.saved, equals(!initialSaved));
    });

    test('Community post like, bookmark, follow and add post work', () async {
      final post = state.posts.first;
      final initialLikes = post.likes;
      final initialLiked = post.liked;

      await state.toggleLike(post);
      expect(post.liked, equals(!initialLiked));
      expect(post.likes, equals(initialLiked ? initialLikes - 1 : initialLikes + 1));

      state.toggleBookmarkPost(post);
      expect(post.bookmarked, isTrue);

      state.toggleFollowAuthor(post);
      expect(post.followingAuthor, isTrue);

      final initialPostCount = state.posts.length;
      await state.addPost('Đã nấu món mới siêu ngon!');
      expect(state.posts.length, equals(initialPostCount + 1));
      expect(state.posts.first.text, equals('Đã nấu món mới siêu ngon!'));
    });

    test('Notifications can be marked as read', () {
      final unread = state.notifications.firstWhere((n) => !n.isRead);
      state.markNotificationRead(unread.id);
      expect(unread.isRead, isTrue);
    });

    test('Generating meal plan updates planned recipes', () {
      state.generateMealPlan(600000);
      expect(state.plannedRecipes.isNotEmpty, isTrue);
      expect(state.weeklyBudget, equals(600000));
    });

    test('Onboarding flag changes state', () {
      expect(state.hasSeenOnboarding, isFalse);
      state.completeOnboarding();
      expect(state.hasSeenOnboarding, isTrue);
    });

    test('Seasonal theme and Light/Dark preference persist and apply cleanly', () async {
      await state.setSeasonalTheme(SmartCookSeason.autumn);
      await state.setThemePreference(SmartCookThemePreference.dark);
      expect(state.seasonalTheme, equals(SmartCookSeason.autumn));
      expect(state.themePreference, equals(SmartCookThemePreference.dark));
      expect(state.effectiveSeason, equals(SmartCookSeason.autumn));

      state.setPreviewSeason(SmartCookSeason.spring);
      expect(state.effectiveSeason, equals(SmartCookSeason.spring));
      expect(state.seasonalTheme, equals(SmartCookSeason.autumn));

      // Reload from mocked SharedPreferences
      final reloaded = AppState();
      await reloaded.loadPreferences();
      expect(reloaded.seasonalTheme, equals(SmartCookSeason.autumn));
      expect(reloaded.themePreference, equals(SmartCookThemePreference.dark));
      reloaded.dispose();
    });

    test('Vietnamese phone validation and OTP requires configured backend', () async {
      expect(AppState.isValidVietnamesePhone('0912345678'), isTrue);
      expect(AppState.isValidVietnamesePhone('+84912345678'), isTrue);
      expect(AppState.isValidVietnamesePhone('0123456789'), isFalse);
      expect(AppState.normalizeVietnamesePhone('+84987654321'), equals('0987654321'));

      // Không giả lập gửi SMS thành công khi chưa có Backend
      expect(
        () => state.requestPhoneRegistrationOtp(
          fullName: 'Minh Anh',
          phone: '0912345678',
          password: 'Password123',
        ),
        throwsException,
      );
    });

    test('Each verified recipe image is unique and unverified recipes use safe placeholders', () {
      final verifiedUrls = state.recipes
          .map((r) => r.imageUrl)
          .where((u) => !SmartCookAssetResolver.isPlaceholderPostImage(u))
          .toList();
      expect(verifiedUrls.toSet().length, equals(verifiedUrls.length));
      for (final r in state.recipes) {
        expect(r.imageUrl.endsWith('food_hero.png'), isFalse);
      }
      final fridgeImages = state.fridgeItems.map((f) => f.resolvedImageUrl).toSet();
      expect(fridgeImages.length, equals(state.fridgeItems.length));
    });

    test('Motion, Liquid Glass & Performance preferences persist independently across reloads', () async {
      expect(state.motionEnabled, isTrue);
      expect(state.liquidGlassEnabled, isTrue);
      expect(state.performanceMode, equals(SmartCookPerformanceMode.normal));
      await state.setMotionEnabled(false);
      await state.setLiquidGlassEnabled(false);
      await state.setPerformanceMode(SmartCookPerformanceMode.powerSaver);
      expect(state.motionEnabled, isFalse);
      expect(state.liquidGlassEnabled, isFalse);
      expect(state.performanceMode, equals(SmartCookPerformanceMode.powerSaver));

      const powerSaverGlass = SmartCookGlassData(
        enabled: true,
        performanceMode: SmartCookPerformanceMode.powerSaver,
      );
      expect(powerSaverGlass.useBackdropBlur, isFalse);

      await state.toggleFavoriteSeason(SmartCookSeason.summer);
      expect(state.favoriteSeasons.contains(SmartCookSeason.summer.key), isTrue);

      final reloaded = AppState();
      await reloaded.loadPreferences();
      expect(reloaded.motionEnabled, isFalse);
      expect(reloaded.liquidGlassEnabled, isFalse);
      expect(reloaded.performanceMode, equals(SmartCookPerformanceMode.powerSaver));
      expect(reloaded.favoriteSeasons.contains(SmartCookSeason.summer.key), isTrue);
      reloaded.dispose();

      const disabledMotion = SmartCookMotionData(
        userEnabled: false,
        systemDisableAnimations: false,
      );
      expect(disabledMotion.enabled, isFalse);
      expect(disabledMotion.ms(280), equals(Duration.zero));
      expect(disabledMotion.curve(Curves.easeOutCubic), equals(Curves.linear));

      const sysDisabled = SmartCookMotionData(
        userEnabled: true,
        systemDisableAnimations: true,
      );
      expect(sysDisabled.enabled, isFalse);
      expect(sysDisabled.ms(280), equals(Duration.zero));
    });

    test('All 36 themes build valid Light & Dark palettes, Glass tokens, and 5 VIP collections', () {
      expect(SmartCookSeason.values.length, equals(36));
      final vipThemes = SmartCookSeason.values.where((s) => s.isVipTier).toList();
      expect(vipThemes.length, equals(27));
      expect(
        vipThemes.where((s) => s.collection == ThemeCollection.blackpink).length,
        equals(4),
      );
      expect(
        vipThemes.where((s) => s.collection == ThemeCollection.bts).length,
        equals(4),
      );
      expect(
        vipThemes.where((s) => s.collection == ThemeCollection.festivals).length,
        greaterThanOrEqualTo(6),
      );
      expect(
        vipThemes.where((s) => s.collection == ThemeCollection.seasons).length,
        greaterThanOrEqualTo(6),
      );
      expect(
        vipThemes.where((s) => s.collection == ThemeCollection.countries).length,
        greaterThanOrEqualTo(6),
      );

      final darkClassic = SmartCookColors.forSeason(SmartCookSeason.classic, Brightness.dark);
      expect(darkClassic.background, equals(const Color(0xFF0D1F17)));
      expect(darkClassic.surface, equals(const Color(0xFF1A2E22)));
      expect(darkClassic.textPrimary, equals(const Color(0xFFECF4EF)));
      expect(darkClassic.primary, equals(const Color(0xFF6BB89A)));

      final lightPrimaries = <int>{};
      final lightBackgrounds = <int>{};
      final darkBackgrounds = <int>{};

      for (final season in SmartCookSeason.values) {
        final light = SmartCookColors.forSeason(season, Brightness.light);
        final dark = SmartCookColors.forSeason(season, Brightness.dark);
        expect(light.isDark, isFalse);
        expect(dark.isDark, isTrue);
        expect(light.background, isNot(equals(dark.background)));
        // Never pure black in dark mode
        expect(dark.background, isNot(equals(const Color(0xFF000000))));
        expect(dark.background.computeLuminance(), greaterThan(0.005));
        // Apple Liquid Glass tokens 4 cấp độ đồng bộ theo từng chủ đề Light (Trắng kính) & Dark (Charcoal kính)
        expect(light.glassFill.a, greaterThan(0));
        expect(dark.glassFill.a, greaterThan(0));
        expect(light.glassBorder.a, greaterThan(0));
        expect(light.glassSpecularHighlight.a, greaterThan(0));

        final gSubtle = light.glassSpec(LiquidGlassLevel.subtle);
        final gStandard = light.glassSpec(LiquidGlassLevel.standard);
        final gFloating = light.glassSpec(LiquidGlassLevel.floating);
        final gPremium = light.glassSpec(LiquidGlassLevel.premium);
        expect(gSubtle.blurIntensity, lessThan(gStandard.blurIntensity));
        expect(gStandard.blurIntensity, lessThan(gFloating.blurIntensity));
        expect(gFloating.blurIntensity, lessThan(gPremium.blurIntensity));
        expect(gSubtle.glassOpacity, lessThan(gFloating.glassOpacity));
        expect(gFloating.shadowDepth, greaterThan(gStandard.shadowDepth));
        // Kính nổi Light Mode phải giữ nền trắng/ngà sáng rõ, không bị chìm
        expect(gFloating.baseTint.computeLuminance(), greaterThan(0.75));

        final darkFloating = dark.glassSpec(LiquidGlassLevel.floating);
        expect(darkFloating.isDark, isTrue);
        expect(darkFloating.glassOpacity, inInclusiveRange(0.58, 0.78));
        // Dark Mode sử dụng Charcoal / Black Glass sâu, không sáng chói
        expect(darkFloating.baseTint.computeLuminance(), lessThan(0.08));

        lightPrimaries.add(light.primary.toARGB32());
        lightBackgrounds.add(light.background.toARGB32());
        darkBackgrounds.add(dark.background.toARGB32());
      }

      // All 36 themes must have distinct primary and background colors
      expect(lightPrimaries.length, equals(SmartCookSeason.values.length));
      expect(lightBackgrounds.length, equals(SmartCookSeason.values.length));
      expect(darkBackgrounds.length, equals(SmartCookSeason.values.length));
    });

    test('Zodiac catalog resolves all 12 zodiac signs accurately', () {
      expect(ZodiacCatalog.all.length, equals(12));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 3, 25))?.key, equals('aries'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 5, 1))?.key, equals('taurus'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 6, 1))?.key, equals('gemini'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 7, 1))?.key, equals('cancer'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 8, 1))?.key, equals('leo'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 9, 1))?.key, equals('virgo'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 10, 1))?.key, equals('libra'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 11, 1))?.key, equals('scorpio'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 12, 1))?.key, equals('sagittarius'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 12, 25))?.key, equals('capricorn'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 1, 25))?.key, equals('aquarius'));
      expect(ZodiacCatalog.fromBirthday(DateTime(2000, 3, 1))?.key, equals('pisces'));
    });

    test('7-day rename cooldown, Vietnamese Unicode preservation, privacy & story expiry', () async {
      const vietnameseName = 'Nguyễn Văn Phúc';
      final msg = await state.renameDisplayName(vietnameseName);
      expect(state.displayName, equals(vietnameseName));
      expect(msg, contains('Đổi tên thành công'));

      // Đổi lần 2 ngay lập tức phải bị chặn bởi quy tắc 7 ngày
      expect(
        () => state.renameDisplayName('Đặng Thị Hồng'),
        throwsException,
      );

      // Bài viết riêng tư không lọt vào bảng tin công khai
      await state.addPost('Bữa cơm gia đình Việt Nam', privacy: 'Chỉ mình tôi');
      expect(state.publicFeedPosts.any((p) => p.text == 'Bữa cơm gia đình Việt Nam'), isFalse);
      expect(state.myPrivatePosts.any((p) => p.text == 'Bữa cơm gia đình Việt Nam'), isTrue);

      // Story hết hạn sau 24 giờ không hiển thị trong activeStories
      final activeStory = await state.addStory(content: 'Thảo mộc thiên nhiên', privacy: 'Công khai');
      expect(state.activeStories.any((s) => s.id == activeStory.id), isTrue);

      final expiredStory = StoryItem(
        id: 'expired-1',
        authorId: 'u1',
        authorName: 'Minh Anh',
        content: 'Hết hạn',
        createdAt: DateTime.now().subtract(const Duration(hours: 26)),
        expiresAt: DateTime.now().subtract(const Duration(hours: 2)),
      );
      state.stories.add(expiredStory);
      expect(state.activeStories.any((s) => s.id == 'expired-1'), isFalse);
    });

    test('MealPlanner builds diverse 7-day plan for 11 members and supports meal swap', () {
      expect(state.recipes.length, greaterThanOrEqualTo(25));

      state.generateMealPlan(
        1500000,
        memberCount: 11,
        maxMinutes: null,
        preferFridge: true,
        syncShopping: false,
        seed: 42,
      );

      final plan = state.mealPlan;
      expect(plan, isNotNull);
      expect(plan!.days.length, equals(7));
      for (final dayMeals in plan.days) {
        expect(dayMeals.length, equals(3));
        // Không trùng món trong cùng 1 ngày
        expect(dayMeals.map((m) => m.recipe.id).toSet().length, equals(3));
      }
      // Hết tình trạng chỉ quanh quẩn 3 món dù chọn 11 người
      expect(plan.distinctRecipeCount, greaterThanOrEqualTo(12));
      expect(plan.members, equals(11));

      final beforeSwapId = plan.days[0][1].recipe.id;
      final swapped = state.swapPlannedMeal(0, 1, seed: 99);
      expect(swapped, isTrue);
      expect(plan.days[0][1].recipe.id, isNot(equals(beforeSwapId)));
    });

    testWidgets('PlannerScreen generates multi-day meals and switches days interactively', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      state.generateMealPlan(800000, memberCount: 5, syncShopping: false, seed: 7);
      await tester.pumpWidget(
        SmartCookMotionScope(
          data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(body: PlannerScreen(state: state)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final daysOfWeek = ['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'CN'];
      final todayIdx = (DateTime.now().weekday - 1).clamp(0, 6);
      expect(find.textContaining('Bữa ăn ${daysOfWeek[todayIdx]}'), findsOneWidget);

      await tester.drag(find.byKey(const ValueKey('planner-day-chips')), const Offset(280, 0));
      await tester.pump();
      await tester.ensureVisible(find.text('Thứ 2'));
      await tester.tap(find.text('Thứ 2'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final day0FirstDish = state.mealPlan!.days[0][0].recipe.name;
      await tester.scrollUntilVisible(
        find.textContaining('Bữa ăn Thứ 2'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.textContaining('Bữa ăn Thứ 2'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(day0FirstDish),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.text(day0FirstDish), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Thứ 3'),
        -220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Thứ 3'));
      await tester.pump();
      await tester.tap(find.text('Thứ 3'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.scrollUntilVisible(
        find.textContaining('Bữa ăn Thứ 3'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.textContaining('Bữa ăn Thứ 3'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byTooltip('Đổi món khác').first,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      final beforeId = state.mealPlan!.days[1][0].recipe.id;
      await tester.tap(find.byTooltip('Đổi món khác').first);
      await tester.pump();
      expect(state.mealPlan!.days[1][0].recipe.id, isNot(equals(beforeId)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('MainShell updates bottom nav pill indicator across all 5 tabs when smart nav is off', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      await state.setSmartNavEnabled(false);

      await tester.pumpWidget(
        SmartCookMotionScope(
          data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
          child: MaterialApp(
            theme: AppTheme.light,
            home: MainShell(state: state),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final navFinder = find.byType(SmartCookBottomNavigation);
      final labels = ['Khám phá', 'Tủ lạnh', 'Thực đơn', 'Cộng đồng', 'Cá nhân'];

      for (final i in [1, 2, 3, 4, 0]) {
        await tester.tap(find.descendant(of: navFinder, matching: find.text(labels[i])));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final nav = tester.widget<SmartCookBottomNavigation>(navFinder);
        expect(nav.currentIndex, equals(i));
        final orbFinder = find.descendant(
          of: navFinder,
          matching: find.byKey(const ValueKey('smart-nav-sliding-orb')),
        );
        expect(orbFinder, findsOneWidget);
        final orbBox = tester.getRect(orbFinder);
        final tabCenter = tester.getCenter(
          find.descendant(of: navFinder, matching: find.text(labels[i])),
        );
        expect(orbBox.center.dx, closeTo(tabCenter.dx, 2.5));
      }

      // Chuyển tab qua state.setTab (ví dụ bấm lối tắt từ trang Khám phá)
      state.setTab(2);
      await tester.pump();
      expect(tester.widget<SmartCookBottomNavigation>(navFinder).currentIndex, equals(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('SmartCookBottomNavigation defaults to Thực đơn only, extends body seamlessly, and expands both sides on tap', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      expect(state.smartNavEnabled, isTrue);

      await tester.pumpWidget(
        SmartCookMotionScope(
          data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
          child: MaterialApp(
            theme: AppTheme.light,
            home: MainShell(state: state),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Kiểm tra đã bỏ lớp nền phía sau thanh điều hướng (extendBody == true)
      final mainScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(mainScaffold.extendBody, isTrue);

      final navFinder = find.byType(SmartCookBottomNavigation);
      // Trạng thái mặc định thu gọn: dạng hình tròn 70x70 chỉ hiện 'Thực đơn', các mục hai bên ẩn
      final collapsedOrb = find.byKey(const ValueKey('smart-nav-collapsed'));
      expect(collapsedOrb, findsOneWidget);
      final orbSize = tester.getSize(collapsedOrb);
      expect(orbSize.width, equals(70.0));
      expect(orbSize.height, equals(70.0));
      expect(find.descendant(of: navFinder, matching: find.text('Thực đơn')), findsOneWidget);
      expect(find.descendant(of: navFinder, matching: find.text('Khám phá')), findsNothing);
      expect(find.descendant(of: navFinder, matching: find.text('Cá nhân')), findsNothing);

      // Chạm nút Thực đơn -> mở rộng ra 2 bên đầy đủ 5 mục
      await tester.tap(find.descendant(of: navFinder, matching: find.text('Thực đơn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));

      for (final label in ['Khám phá', 'Tủ lạnh', 'Thực đơn', 'Cộng đồng', 'Cá nhân']) {
        expect(find.descendant(of: navFinder, matching: find.text(label)), findsOneWidget);
      }

      // Chạm 'Cá nhân' -> chuyển sang tab 4 và tự thu gọn lại về trung tâm
      await tester.tap(find.descendant(of: navFinder, matching: find.text('Cá nhân')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(state.selectedTab, equals(4));
      expect(find.descendant(of: navFinder, matching: find.text('Khám phá')), findsNothing);
      expect(find.descendant(of: navFinder, matching: find.text('Thực đơn')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('Challenge & VIP unlock engine scales difficulty after 2 unlocks and blocks locked apply', () async {
      // Tất cả 30 chủ đề Challenge & VIP đều khởi đầu ở trạng thái khóa
      for (final s in SmartCookSeason.values) {
        if (s.requiresUnlock) {
          expect(state.isThemeUnlocked(s), isFalse);
        } else {
          expect(state.isThemeUnlocked(s), isTrue);
        }
      }

      // Cho phép xem trước Blackpink VIP nhưng từ chối áp dụng khi chưa mở khóa
      state.setPreviewSeason(SmartCookSeason.blackpink);
      expect(state.effectiveSeason, equals(SmartCookSeason.blackpink));
      final blocked = await state.setSeasonalTheme(SmartCookSeason.blackpink);
      expect(blocked, isFalse);
      expect(state.seasonalTheme, equals(SmartCookSeason.classic));

      // Hoàn thành mục tiêu dễ ban đầu (Lưu 1 món + Điểm danh -> mở Mùa Gặt Vàng)
      await state.toggleSaved(state.recipes.first);
      await state.checkInDaily();
      expect(state.streakDays, equals(1));
      expect(state.userExp, greaterThanOrEqualTo(55));
      expect(state.themeStatus(SmartCookSeason.harvestSeason).canUnlockNow, isTrue);
      expect(await state.unlockTheme(SmartCookSeason.harvestSeason), isTrue);
      expect(await state.setSeasonalTheme(SmartCookSeason.harvestSeason), isTrue);
      expect(state.seasonalTheme, equals(SmartCookSeason.harvestSeason));

      // Độ khó chủ đề chưa mở tăng nhẹ sau khi mở >= 2 chủ đề đặc biệt
      final franceBefore = state.themeStatus(SmartCookSeason.countryFrance);
      final beforeFranceExpTarget = franceBefore.conditions
          .firstWhere((c) => c.type == UnlockConditionType.exp)
          .targetValue;

      await state.markRecipeCompletedManually(state.recipes.first);
      await state.submitRecipeReview(state.recipes.first, rating: 5, comment: 'Ngon xuất sắc');
      await state.checkInDaily(); // Không cộng trùng ngày, giữ an toàn
      await state.markRecipeCompletedManually(state.recipes[1]); // EXP = 40 + 50 + 35 + 50 > 50
      expect(state.themeStatus(SmartCookSeason.countryItaly).canUnlockNow, isTrue);
      expect(await state.unlockTheme(SmartCookSeason.countryItaly), isTrue);

      final franceAfter = state.themeStatus(SmartCookSeason.countryFrance);
      final afterFranceExpTarget = franceAfter.conditions
          .firstWhere((c) => c.type == UnlockConditionType.exp)
          .targetValue;
      expect(franceAfter.difficultyScaledUp, isTrue);
      expect(afterFranceExpTarget, greaterThan(beforeFranceExpTarget));

      // Nộp bài kiểm tra kiến thức đạt 100/100
      final quizMsg = await state.submitKitchenQuizScore(100);
      expect(quizMsg, contains('100/100'));
      expect(state.quizBestScore, equals(100));
    });

    testWidgets('ThemeSettingsScreen filters VIP via sheet, previews live mockup, blocks locked apply, and toggles motion/Liquid Glass independently', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(
        AnimatedBuilder(
          animation: state,
          builder: (_, __) => SmartCookGlassScope(
            data: SmartCookGlassData(enabled: state.liquidGlassEnabled),
            child: SmartCookMotionScope(
              data: SmartCookMotionData(
                userEnabled: state.motionEnabled,
                systemDisableAnimations: false,
              ),
              child: MaterialApp(
                theme: AppTheme.build(state.effectiveSeason, Brightness.light),
                home: ThemeSettingsScreen(state: state),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Cuộn tới nút "Hiện thêm (30 chủ đề)" -> bấm để mở toàn bộ 36 chủ đề
      await tester.scrollUntilVisible(
        find.text('Hiện thêm (30 chủ đề)'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.text('Hiện thêm (30 chủ đề)'), findsOneWidget);
      await tester.tap(find.text('Hiện thêm (30 chủ đề)'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Thu gọn bớt chủ đề'), findsOneWidget);

      // Cuộn lại lên thanh Bộ lọc Liquid Glass gọn đẹp -> mở Bottom Sheet Bộ lọc
      await tester.scrollUntilVisible(
        find.text('Bộ lọc'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.tap(find.text('Bộ lọc'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(ThemeFilterSheet), findsOneWidget);
      expect(find.text('Bộ lọc Thư viện Chủ đề'), findsOneWidget);

      // Chọn phân loại VIP trong Bottom Sheet -> Áp dụng
      await tester.tap(
        find.descendant(
          of: find.byType(ThemeFilterSheet),
          matching: find.widgetWithText(ChoiceChip, 'VIP'),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Áp dụng'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Cuộn nhẹ xem danh sách VIP gồm BTS Purple Galaxy & BLACKPINK Velvet Rose
      await tester.scrollUntilVisible(
        find.text('BLACKPINK Velvet Rose'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.text('BTS Purple Galaxy'), findsOneWidget);
      expect(find.text('BLACKPINK Velvet Rose'), findsOneWidget);

      // Nhấn xem trước chủ đề VIP đang khóa -> mở ThemePreviewAndUnlockSheet mô phỏng thực tế
      await tester.tap(find.text('BLACKPINK Velvet Rose'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(ThemePreviewAndUnlockSheet), findsOneWidget);
      expect(state.previewSeason, equals(SmartCookSeason.blackpink));
      expect(state.seasonalTheme, equals(SmartCookSeason.classic));
      expect(find.text('Chi tiêu thực đơn tuần'), findsOneWidget);
      expect(find.text('485.000 đ'), findsOneWidget);
      expect(find.text('Chưa thể áp dụng'), findsOneWidget);

      // Bấm "Chưa thể áp dụng" khi chưa đủ điều kiện -> từ chối áp dụng và hiện hướng dẫn mở khóa
      await tester.tap(find.text('Chưa thể áp dụng'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(state.seasonalTheme, equals(SmartCookSeason.classic));
      expect(find.textContaining('Chưa thể áp dụng! Bạn cần hoàn thành'), findsOneWidget);

      // Tắt Liquid Glass ngay trong Preview Sheet -> độc lập với hiệu ứng chuyển động
      final previewSwitches = find.descendant(
        of: find.byType(ThemePreviewAndUnlockSheet),
        matching: find.byType(Switch),
      );
      await tester.tap(previewSwitches.last);
      await tester.pump();
      expect(state.liquidGlassEnabled, isFalse);
      expect(state.motionEnabled, isTrue);

      // Đóng Preview Sheet -> giữ nguyên chế độ xem thử nhưng không áp dụng vào app
      await tester.tap(find.text('Tiếp tục xem thử'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Chưa thể áp dụng • Nhấn Mục tiêu để mở khóa'), findsOneWidget);

      // Cuộn về đầu trang và tắt công tắc Hiệu ứng chuyển động -> độc lập hoàn toàn với Liquid Glass
      await tester.scrollUntilVisible(
        find.text('Hiệu ứng chuyển động'),
        -350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final screenMotionSwitch = find.descendant(
        of: find.byType(ThemeSettingsScreen),
        matching: find.byType(Switch),
      ).first;
      await tester.ensureVisible(screenMotionSwitch);
      await tester.tap(screenMotionSwitch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(state.motionEnabled, isFalse);
      expect(state.liquidGlassEnabled, isFalse);

      // Kiểm tra Đặt lại bộ lọc -> khôi phục đủ Tất cả chủ đề (36)
      await tester.scrollUntilVisible(
        find.text('Bộ lọc'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Bộ lọc'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Đặt lại').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Tất cả chủ đề (36)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
