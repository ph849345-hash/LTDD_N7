import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import 'ai_screen.dart';
import 'family_personalization_screen.dart';
import 'notifications_screen.dart';
import 'recipe_screen.dart';
import 'shopping_screen.dart';
import 'theme_settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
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
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 16),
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
                            height: 212,
                            width: double.infinity,
                            borderRadius: SmartCookRadius.xl,
                          ),
                          Container(
                            height: 212,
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
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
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

          // Quick Actions (Colorful Minimalism với 3 sắc thái riêng)
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(22, 22, 22, 12),
            sliver: SliverToBoxAdapter(child: SectionTitle('Lối tắt cho căn bếp')),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverToBoxAdapter(
              child: SmartCookReveal(
                delayMs: 60,
                child: Row(
                  children: [
                    Expanded(
                      child: _ShortcutCard(
                        title: 'Tủ lạnh',
                        subtitle: '${state.fridgeItems.length} nguyên liệu',
                        icon: 'fridge',
                        iconColor: c.teal,
                        badgeColor: c.teal.withValues(alpha: c.isDark ? 0.20 : 0.14),
                        onTap: () => state.setTab(1),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ShortcutCard(
                        title: 'Thực đơn',
                        subtitle: 'Lên kế hoạch',
                        icon: 'calendar',
                        iconColor: c.peach,
                        badgeColor: c.peach.withValues(alpha: c.isDark ? 0.20 : 0.16),
                        onTap: () => state.setTab(2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ShortcutCard(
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
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
            sliver: SliverToBoxAdapter(
              child: SmartCookCard(
                onTap: () => Navigator.push(
                  context,
                  smartCookPageRoute(context, FamilyPersonalizationScreen(state: state)),
                ),
                backgroundColor: c.primarySoft,
                borderColor: c.primary.withValues(alpha: 0.28),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 12),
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
      },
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

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.badgeColor,
    required this.onTap,
  });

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
      padding: const EdgeInsets.all(12),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Center(
              child: SmartCookSvgIcon(icon, size: 19, color: iconColor),
            ),
          ),
          const SizedBox(height: 10),
          Text(title, style: t.label.copyWith(fontSize: 13)),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.caption.copyWith(fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}
