import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import '../widgets/barcode_scanner_sheet.dart';
import 'ai_screen.dart';
import 'family_group_screen.dart';
import 'family_personalization_screen.dart';
import 'learning_hub_screen.dart';
import 'meal_prep_timeline_screen.dart';
import 'monthly_report_screen.dart';
import 'notifications_screen.dart';
import 'receipt_scan_screen.dart';
import 'recipe_screen.dart';
import 'shopping_screen.dart';
import 'theme_settings_screen.dart';
import 'zero_waste_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});
  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with AutomaticKeepAliveClientMixin {
  int _sig = 0;
  bool _shortcutsExpanded = false;

  @override
  bool get wantKeepAlive => true;

  AppState get state => widget.state;

  int _computeSignature() {
    final featured = state.recipes.isNotEmpty ? state.recipes.first : null;
    final latestPost = state.posts.isNotEmpty ? state.posts.first : null;
    return Object.hash(
      state.displayName,
      state.userExp,
      state.streakDays,
      state.unreadNotificationsCount,
      state.hasFamilyPersonalization,
      state.familyMembers.length,
      state.recipes.length,
      featured?.id,
      featured?.imageUrl,
      featured != null && state.isRecipeSaved(featured),
      state.posts.length,
      latestPost?.id,
      latestPost?.likes,
      latestPost?.comments,
      state.fridgeItems.length,
      Object.hashAll(
        state.fridgeItems.map((e) => Object.hash(e.id, e.isExpiringSoon, e.isExpired)),
      ),
      state.plannedRecipes.length,
      state.shoppingItems.length,
    );
  }

  @override
  void initState() {
    super.initState();
    _sig = _computeSignature();
    state.addListener(_onStateChanged);
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onStateChanged);
      widget.state.addListener(_onStateChanged);
    }
    _sig = _computeSignature();
  }

  @override
  void dispose() {
    state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    final next = _computeSignature();
    if (next != _sig) {
      _sig = next;
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = context.scColors;
    final t = context.scText;
    final firstName = state.displayName.trim().isEmpty
        ? 'Bạn'
        : state.displayName.trim().split(' ').last;
    final featured = state.recipes.isNotEmpty ? state.recipes.first : null;
    final latestPost = state.posts.isNotEmpty ? state.posts.first : null;
    final expiringItems =
        state.fridgeItems.where((item) => item.isExpiringSoon && !item.isExpired).toList();

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        cacheExtent: 520,
        slivers: [
          // Header (Subtle Liquid Glass Layer + Circular Floating Controls)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
            sliver: SliverToBoxAdapter(
              child: LiquidGlassBox(
                level: LiquidGlassLevel.standard,
                borderRadius: BorderRadius.circular(22),
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Xin chào, $firstName', style: t.h1),
                          const SizedBox(height: 2),
                          Text('Hôm nay mình nấu món gì nhỉ?', style: t.bodySmall),
                        ],
                      ),
                    ),
                    _CircleAction(
                      icon: 'palette',
                      iconColor: c.primary,
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(context, ThemeSettingsScreen(state: state)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _CircleAction(
                      icon: 'bell',
                      badgeCount: state.unreadNotificationsCount,
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(context, NotificationsScreen(state: state)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SmartCookAvatar(
                      name: state.displayName,
                      imagePath: state.myProfile?.avatarUrl,
                      size: 42,
                      radius: 21,
                      onTap: () => state.setTab(4),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Search Bar
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 12),
            sliver: SliverToBoxAdapter(
              child: SmartCookSearchBar(
                readOnly: true,
                hint: 'Tìm món ăn, nguyên liệu...',
                onTap: () => Navigator.push(
                  context,
                  smartCookPageRoute(context, RecipeScreen(state: state)),
                ),
              ),
            ),
          ),

          // Featured Banner (Soft Layered Depth)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverToBoxAdapter(
              child: SmartCookReveal(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(SmartCookRadius.xl),
                    boxShadow: [
                      BoxShadow(
                        color: c.primaryDeep.withValues(alpha: c.isDark ? 0.30 : 0.14),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(SmartCookRadius.xl),
                    child: LayoutBuilder(
                      builder: (context, constraints) => Stack(
                        children: [
                          const SmartCookFoodImage(
                            imagePath: 'assets/images/banners/home_hero.png',
                            title: 'Bữa ngon cho cả nhà',
                            height: 192,
                            width: double.infinity,
                            borderRadius: SmartCookRadius.xl,
                          ),
                          Container(
                            height: 192,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  c.primaryDeep.withValues(alpha: 0.92),
                                  c.primary.withValues(alpha: 0.22),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 18,
                            top: 12,
                            bottom: 12,
                            width: constraints.maxWidth * 0.62,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ScTag(
                                  'GỢI Ý HÔM NAY',
                                  color: Colors.white.withValues(alpha: 0.22),
                                  textColor: Colors.white,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Bữa ngon\ncho cả nhà',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.display.copyWith(
                                    color: Colors.white,
                                    fontSize: 22,
                                    height: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Khám phá món dễ nấu từ nguyên liệu sẵn có.',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.bodySmall.copyWith(
                                    color: Colors.white.withValues(alpha: 0.92),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                InkWell(
                                  onTap: () => Navigator.push(
                                    context,
                                    smartCookPageRoute(context, RecipeScreen(state: state)),
                                  ),
                                  borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                                  child: LiquidGlassBox(
                                    level: LiquidGlassLevel.floating,
                                    borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                                    tintColor: Colors.white,
                                    borderColor: Colors.white.withValues(alpha: 0.96),
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Xem công thức',
                                          style: t.label.copyWith(
                                            color: c.primaryDeep,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        SmartCookSvgIcon('arrow', size: 15, color: c.primaryDeep),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Nguyên liệu sắp hết hạn (nếu có)
          if (expiringItems.isNotEmpty) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
              sliver: SliverToBoxAdapter(
                child: SmartCookReveal(
                  delayMs: 40,
                  child: LiquidGlassBox(
                    level: LiquidGlassLevel.floating,
                    onTap: () => state.setTab(1),
                    tintColor: c.warning.withValues(alpha: c.isDark ? 0.24 : 0.16),
                    borderColor: c.warning.withValues(alpha: 0.45),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    borderRadius: BorderRadius.circular(SmartCookRadius.md),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: c.warning.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Center(
                            child: SmartCookSvgIcon('fridge', size: 18, color: c.warning),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${expiringItems.length} nguyên liệu sắp hết hạn',
                                style: t.label.copyWith(color: c.warning),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                expiringItems.map((e) => e.name).take(3).join(', '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.bodySmall.copyWith(color: c.textPrimary),
                              ),
                            ],
                          ),
                        ),
                        SmartCookSvgIcon('chevron', size: 16, color: c.warning),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],

          // Lối tắt cho căn bếp (4 lối tắt chính gồm Quét hóa đơn + Hiện thêm tất cả chức năng mở rộng)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  const Expanded(child: SectionTitle('Lối tắt cho căn bếp')),
                  LiquidGlassBox(
                    key: const ValueKey('home-shortcuts-header-toggle'),
                    level: LiquidGlassLevel.subtle,
                    useBackdropFilter: false,
                    onTap: () => setState(() => _shortcutsExpanded = !_shortcutsExpanded),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    borderRadius: BorderRadius.circular(999),
                    borderColor: c.primary.withValues(alpha: 0.35),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _shortcutsExpanded ? 'Thu gọn' : 'Hiện thêm',
                          style: t.caption.copyWith(
                            color: c.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        RotatedBox(
                          quarterTurns: _shortcutsExpanded ? 2 : 0,
                          child: SmartCookSvgIcon('chevron-down', size: 13, color: c.primary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverToBoxAdapter(
              child: SmartCookReveal(
                delayMs: 60,
                child: Builder(
                  builder: (context) {
                    final allShortcuts = <_ShortcutEntry>[
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-fridge'),
                        title: 'Tủ lạnh',
                        subtitle: '${state.fridgeItems.length} nguyên liệu',
                        icon: 'fridge',
                        iconColor: c.teal,
                        badgeColor: c.teal.withValues(alpha: c.isDark ? 0.20 : 0.14),
                        onTap: () => state.setTab(1),
                      ),
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-planner'),
                        title: 'Thực đơn',
                        subtitle: 'Lên kế hoạch',
                        icon: 'calendar',
                        iconColor: c.peach,
                        badgeColor: c.peach.withValues(alpha: c.isDark ? 0.20 : 0.16),
                        onTap: () => state.setTab(2),
                      ),
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-shopping'),
                        title: 'Đi chợ',
                        subtitle: 'Còn ${state.shoppingItems.where((e) => !e.bought).length} món',
                        icon: 'cart',
                        iconColor: c.honey,
                        badgeColor: c.honey.withValues(alpha: c.isDark ? 0.20 : 0.16),
                        onTap: () => Navigator.push(
                          context,
                          smartCookPageRoute(context, ShoppingScreen(state: state)),
                        ),
                      ),
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-receipt'),
                        title: 'Quét hóa đơn',
                        subtitle: 'Nhập bill & giá',
                        icon: 'scan',
                        iconColor: c.primary,
                        badgeColor: c.primary.withValues(alpha: c.isDark ? 0.22 : 0.14),
                        onTap: () => Navigator.push(
                          context,
                          smartCookPageRoute(context, ReceiptScanScreen(state: state)),
                        ),
                      ),
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-barcode'),
                        title: 'Quét mã vạch',
                        subtitle: 'Tra dinh dưỡng',
                        icon: 'barcode',
                        iconColor: c.accent,
                        badgeColor: c.accent.withValues(alpha: c.isDark ? 0.22 : 0.14),
                        onTap: () => BarcodeScannerSheet.show(
                          context,
                          state: state,
                          initialTarget: 'fridge',
                        ),
                      ),
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-mealprep'),
                        title: 'Nấu cả mâm',
                        subtitle: 'Ghép lịch song song',
                        icon: 'timer',
                        iconColor: c.accent,
                        badgeColor: c.accent.withValues(alpha: c.isDark ? 0.20 : 0.14),
                        onTap: () => Navigator.push(
                          context,
                          smartCookPageRoute(context, MealPrepTimelineScreen(state: state)),
                        ),
                      ),
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-zerowaste'),
                        title: 'Chống lãng phí',
                        subtitle: 'Zero-Waste tiết kiệm',
                        icon: 'leaf',
                        iconColor: c.success,
                        badgeColor: c.success.withValues(alpha: c.isDark ? 0.20 : 0.14),
                        onTap: () => Navigator.push(
                          context,
                          smartCookPageRoute(context, ZeroWasteScreen(state: state)),
                        ),
                      ),
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-family-group'),
                        title: 'Gia đình chung',
                        subtitle: 'Đồng bộ nhiều máy',
                        icon: 'community',
                        iconColor: c.teal,
                        badgeColor: c.teal.withValues(alpha: c.isDark ? 0.20 : 0.14),
                        onTap: () => Navigator.push(
                          context,
                          smartCookPageRoute(context, FamilyGroupScreen(state: state)),
                        ),
                      ),
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-monthly-report'),
                        title: 'Báo cáo tháng',
                        subtitle: 'Xuất PNG sức khỏe',
                        icon: 'chart',
                        iconColor: c.primaryDeep,
                        badgeColor: c.primary.withValues(alpha: c.isDark ? 0.20 : 0.14),
                        onTap: () => Navigator.push(
                          context,
                          smartCookPageRoute(context, MonthlyReportScreen(state: state)),
                        ),
                      ),
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-learning'),
                        title: 'Học & Huy hiệu',
                        subtitle: '${state.userExp} EXP • ${state.streakDays} ngày',
                        icon: 'award',
                        iconColor: c.honey,
                        badgeColor: c.honey.withValues(alpha: c.isDark ? 0.20 : 0.16),
                        onTap: () => Navigator.push(
                          context,
                          smartCookPageRoute(context, LearningHubScreen(state: state)),
                        ),
                      ),
                      _ShortcutEntry(
                        key: const ValueKey('home-shortcut-ai'),
                        title: 'Trợ lý bếp AI',
                        subtitle: 'Gợi ý món theo tủ',
                        icon: 'ai',
                        iconColor: c.primary,
                        badgeColor: c.primary.withValues(alpha: c.isDark ? 0.20 : 0.14),
                        onTap: () => Navigator.push(
                          context,
                          smartCookPageRoute(context, AiScreen(state: state)),
                        ),
                      ),
                    ];

                    const defaultCount = 4;
                    final visible = _shortcutsExpanded
                        ? allShortcuts
                        : allShortcuts.take(defaultCount).toList();
                    final extraCount = allShortcuts.length - defaultCount;

                    final rows = <Widget>[];
                    for (int i = 0; i < visible.length; i += 2) {
                      final first = visible[i];
                      final second = (i + 1 < visible.length) ? visible[i + 1] : null;
                      rows.add(
                        Padding(
                          padding: EdgeInsets.only(bottom: i + 2 < visible.length ? 8 : 0),
                          child: Row(
                            children: [
                              Expanded(child: _ShortcutCard.fromEntry(first)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: second != null
                                    ? _ShortcutCard.fromEntry(second)
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: [
                        ...rows,
                        if (extraCount > 0) ...[
                          const SizedBox(height: 8),
                          Center(
                            child: LiquidGlassBox(
                              key: const ValueKey('home-shortcuts-toggle-btn'),
                              level: LiquidGlassLevel.subtle,
                              useBackdropFilter: false,
                              onTap: () => setState(() => _shortcutsExpanded = !_shortcutsExpanded),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              borderRadius: BorderRadius.circular(999),
                              borderColor: c.primary.withValues(alpha: 0.40),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  RotatedBox(
                                    quarterTurns: _shortcutsExpanded ? 2 : 0,
                                    child: SmartCookSvgIcon('chevron-down', size: 14, color: c.primary),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _shortcutsExpanded
                                        ? 'Thu gọn bớt chức năng'
                                        : 'Hiện thêm ($extraCount chức năng)',
                                    style: t.caption.copyWith(
                                      color: c.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
            sliver: SliverToBoxAdapter(
              child: SmartCookCard(
                onTap: () => Navigator.push(
                  context,
                  smartCookPageRoute(context, FamilyPersonalizationScreen(state: state)),
                ),
                backgroundColor: c.primarySoft,
                borderColor: c.primary.withValues(alpha: 0.28),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                borderRadius: SmartCookRadius.md,
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Center(
                        child: SmartCookSvgIcon('community', size: 19, color: c.primary),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cá nhân hóa & Hồ sơ gia đình',
                            style: t.label.copyWith(color: c.primaryDeep),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            state.hasFamilyPersonalization
                                ? '${state.familyMembers.length} thành viên • ${state.allFamilyAllergies.length} dị ứng • Tự lọc món phù hợp'
                                : 'Thiết lập sở thích, thành viên gia đình, dị ứng & chế độ ăn',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption.copyWith(color: c.primaryDeep),
                          ),
                        ],
                      ),
                    ),
                    SmartCookSvgIcon('chevron', size: 16, color: c.primary),
                  ],
                ),
              ),
            ),
          ),

          // Recommended / Trending Recipes (ưu tiên món phù hợp gia đình khi đã thiết lập)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 8),
            sliver: SliverToBoxAdapter(
              child: SectionTitle(
                state.hasFamilyPersonalization
                    ? 'Đề xuất cho gia đình bạn'
                    : 'Đề xuất & Thịnh hành',
                trailing: 'Xem tất cả',
                onTap: () => Navigator.push(
                  context,
                  smartCookPageRoute(context, RecipeScreen(state: state)),
                ),
              ),
            ),
          ),
          Builder(
            builder: (_) {
              List<Recipe> recommended = state.recipes;
              if (state.hasFamilyPersonalization) {
                final strict = state.recipes.where(state.recipeFitsFamily).toList();
                if (strict.isNotEmpty) {
                  recommended = strict;
                } else {
                  final safe = state.recipes
                      .where((r) => state.recipeAllergyConflicts(r).isEmpty)
                      .toList();
                  if (safe.isNotEmpty) recommended = safe;
                }
              }
              final topRecipes = recommended.take(3).toList();
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
                sliver: SliverList.separated(
                  itemCount: topRecipes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final r = topRecipes[i];
                    return SmartCookReveal(
                      delayMs: 80 + i * 35,
                      child: SmartCookRecipeCard(
                        recipe: r,
                        isSaved: state.isRecipeSaved(r),
                        heroTagPrefix: 'home-recipe',
                        allergyWarnings: state.recipeAllergyConflicts(r),
                        onFavorite: () async {
                          try {
                            await state.toggleSaved(r);
                            if (!context.mounted) return;
                            final isNowSaved = state.isRecipeSaved(r);
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isNowSaved
                                        ? 'Đã thêm "${r.name}" vào món yêu thích.'
                                        : 'Đã bỏ "${r.name}" khỏi món yêu thích.',
                                  ),
                                ),
                              );
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(e.toString().replaceFirst('Exception: ', '')),
                                ),
                              );
                          }
                        },
                        onTap: () => Navigator.push(
                          context,
                          smartCookPageRoute(
                            context,
                            RecipeDetailScreen(state: state, recipe: r),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),

          // Community Snapshot
          if (latestPost != null) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 12),
              sliver: SliverToBoxAdapter(
                child: SectionTitle(
                  'Góc cộng đồng',
                  trailing: 'Khám phá',
                  onTap: () => state.setTab(3),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              sliver: SliverToBoxAdapter(
                child: SmartCookCard(
                  onTap: () => state.setTab(3),
                  padding: const EdgeInsets.all(14),
                  elevated: true,
                  child: Row(
                    children: [
                      if (latestPost.hasImages)
                        SmartCookFoodImage(
                          imagePath: latestPost.imageUrl,
                          title: latestPost.dishName ?? 'Món ngon',
                          width: 64,
                          height: 64,
                          borderRadius: 14,
                          compact: true,
                        )
                      else
                        SmartCookAvatar(
                          name: latestPost.author,
                          size: 48,
                          radius: 14,
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${latestPost.author} vừa chia sẻ',
                              style: t.label.copyWith(color: c.primary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              latestPost.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodySmall.copyWith(color: c.textPrimary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SmartCookSvgIcon('chevron', size: 18, color: c.textSecondary),
                    ],
                  ),
                ),
              ),
            ),
          ],

          // AI Promo Card
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(22, 22, 22, 12),
            sliver: SliverToBoxAdapter(child: SectionTitle('Bếp thông minh AI')),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 96),
            sliver: SliverToBoxAdapter(
              child: InkWell(
                onTap: () => Navigator.push(
                  context,
                  smartCookPageRoute(context, AiScreen(state: state)),
                ),
                borderRadius: BorderRadius.circular(SmartCookRadius.lg),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(SmartCookRadius.lg),
                  child: Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [c.primaryDeep, c.primary],
                          ),
                          borderRadius: BorderRadius.circular(SmartCookRadius.lg),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: const Center(
                                child: SmartCookSvgIcon('ai', color: Colors.white, size: 23),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Trợ lý bếp AI',
                                    style: t.h3.copyWith(color: Colors.white),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    featured != null
                                        ? 'Hỏi cách nấu ${featured.name}, thay nguyên liệu hoặc cứu món ăn.'
                                        : 'Hỏi cách nấu, thay nguyên liệu hoặc cứu món ăn.',
                                    style: t.bodySmall.copyWith(
                                      color: Colors.white.withValues(alpha: 0.88),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SmartCookSvgIcon('arrow', color: Colors.white, size: 20),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.icon,
    required this.onTap,
    this.badgeCount = 0,
    this.iconColor,
  });
  final String icon;
  final VoidCallback onTap;
  final int badgeCount;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        LiquidGlassBox(
          level: LiquidGlassLevel.floating,
          width: 42,
          height: 42,
          borderRadius: BorderRadius.circular(21),
          onTap: onTap,
          child: Center(
            child: SmartCookSvgIcon(icon, size: 20, color: iconColor ?? c.textPrimary),
          ),
        ),
        if (badgeCount > 0)
          Positioned(
            right: 7,
            top: 7,
            child: IgnorePointer(
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
              ),
            ),
          ),
      ],
    );
  }
}

class _ShortcutEntry {
  const _ShortcutEntry({
    this.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.badgeColor,
    required this.onTap,
  });

  final Key? key;
  final String title;
  final String subtitle;
  final String icon;
  final Color iconColor;
  final Color badgeColor;
  final VoidCallback onTap;
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.badgeColor,
    required this.onTap,
  });

  factory _ShortcutCard.fromEntry(_ShortcutEntry e) => _ShortcutCard(
        key: e.key,
        title: e.title,
        subtitle: e.subtitle,
        icon: e.icon,
        iconColor: e.iconColor,
        badgeColor: e.badgeColor,
        onTap: e.onTap,
      );

  final String title;
  final String subtitle;
  final String icon;
  final Color iconColor;
  final Color badgeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return SmartCookCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      borderRadius: 16,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Center(
              child: SmartCookSvgIcon(icon, size: 17, color: iconColor),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(fontSize: 10.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
