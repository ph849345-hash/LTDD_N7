import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/core/zodiac_data.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/main_shell.dart';
import 'package:smartcook/screens/planner_screen.dart';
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

    test('Each recipe and ingredient resolves to unique asset path', () {
      final recipeImages = state.recipes.map((r) => r.imageUrl).toSet();
      expect(recipeImages.length, equals(state.recipes.length));
      final fridgeImages = state.fridgeItems.map((f) => f.resolvedImageUrl).toSet();
      expect(fridgeImages.length, equals(state.fridgeItems.length));
    });

    test('Motion preference persists and MotionConfig zeroes durations when disabled', () async {
      expect(state.motionEnabled, isTrue);
      await state.setMotionEnabled(false);
      expect(state.motionEnabled, isFalse);

      await state.toggleFavoriteSeason(SmartCookSeason.summer);
      expect(state.favoriteSeasons.contains(SmartCookSeason.summer.key), isTrue);

      final reloaded = AppState();
      await reloaded.loadPreferences();
      expect(reloaded.motionEnabled, isFalse);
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

    test('All 6 themes build valid Light & Dark palettes with distinct identities', () {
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

        lightPrimaries.add(light.primary.toARGB32());
        lightBackgrounds.add(light.background.toARGB32());
        darkBackgrounds.add(dark.background.toARGB32());
      }

      // All 6 themes must have distinct primary and background colors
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

    testWidgets('MainShell updates bottom nav pill indicator across all 5 tabs', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});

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
        final pill = tester.widget<AnimatedPositioned>(
          find.descendant(of: navFinder, matching: find.byType(AnimatedPositioned)),
        );
        expect(pill.left, closeTo(i * pill.width!, 0.01));
      }

      // Chuyển tab qua state.setTab (ví dụ bấm lối tắt từ trang Khám phá)
      state.setTab(2);
      await tester.pump();
      expect(tester.widget<SmartCookBottomNavigation>(navFinder).currentIndex, equals(2));
      expect(tester.takeException(), isNull);
    });
  });
}
