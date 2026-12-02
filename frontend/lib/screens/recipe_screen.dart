import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';
import 'step_cooking_screen.dart';

class RecipeScreen extends StatefulWidget {
  const RecipeScreen({super.key, required this.state});
  final AppState state;

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  final search = TextEditingController();
  String category = 'Tất cả';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final categories = ['Tất cả', 'Bữa sáng', 'Bữa trưa', 'Bữa tối', 'Món chay'];

    return DecorativeScaffold(
      decorationOpacity: 0.75,
      appBar: AppBar(
        title: const Text('Khám phá công thức'),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: SmartCookSearchBar(
              controller: search,
              hint: 'Tìm món ăn theo tên hoặc nguyên liệu...',
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final selected = category == categories[i];
                return ChoiceChip(
                  label: Text(categories[i]),
                  selected: selected,
                  onSelected: (_) => setState(() => category = categories[i]),
                  selectedColor: c.primary,
                  backgroundColor: c.surface,
                  side: BorderSide(color: selected ? c.primary : c.divider),
                  labelStyle: t.caption.copyWith(
                    color: selected ? c.buttonPrimaryFg : c.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: search,
              builder: (context, searchVal, _) {
                final q = searchVal.text.trim().toLowerCase();
                final results = widget.state.recipes.where((r) {
                  final matchCat = category == 'Tất cả' || r.category == category;
                  final matchQuery = q.isEmpty ||
                      r.name.toLowerCase().contains(q) ||
                      r.ingredients.any((i) => i.name.toLowerCase().contains(q));
                  return matchCat && matchQuery;
                }).toList();

                if (results.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: SmartCookEmptyState(
                      title: 'Chưa tìm thấy món phù hợp',
                      description: 'Thử một từ khóa khác hoặc đổi bộ lọc món ăn.',
                      icon: 'search',
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 25),
                  itemCount: results.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final r = results[i];
                    return SmartCookRecipeCard(
                      recipe: r,
                      heroTagPrefix: 'list-recipe',
                      onFavorite: () async {
                        await widget.state.toggleSaved(r);
                        if (mounted) setState(() {});
                      },
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(
                          context,
                          RecipeDetailScreen(
                            state: widget.state,
                            recipe: r,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class RecipeDetailScreen extends StatefulWidget {
  const RecipeDetailScreen({super.key, required this.state, required this.recipe});
  final AppState state;
  final Recipe recipe;

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  late int servings;
  final Set<String> _checkedIngredients = {};

  @override
  void initState() {
    super.initState();
    servings = widget.recipe.servings;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final recipe = widget.recipe;

    return DecorativeScaffold(
      decorationOpacity: 0.55,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 270,
            leading: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: c.surface.withValues(alpha: 0.92),
                  shape: BoxShape.circle,
                ),
                child: SmartCookSvgIcon('back', size: 18, color: c.textPrimary),
              ),
            ),
            actions: [
              IconButton(
                onPressed: () async {
                  await widget.state.toggleSaved(recipe);
                  if (mounted) setState(() {});
                },
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: 0.92),
                    shape: BoxShape.circle,
                  ),
                  child: SmartCookSvgIcon(
                    'heart',
                    selected: recipe.saved,
                    color: c.primary,
                    selectedColor: c.error,
                    size: 18,
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: context.scMotion.enabled
                  ? Hero(
                      tag: 'recipe-${recipe.id}',
                      child: SmartCookFoodImage(
                        imagePath: recipe.imageUrl,
                        title: recipe.name,
                        borderRadius: 0,
                      ),
                    )
                  : SmartCookFoodImage(
                      imagePath: recipe.imageUrl,
                      title: recipe.name,
                      borderRadius: 0,
                    ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Row(
                  children: [
                    ScTag(recipe.category),
                    const Spacer(),
                    SmartCookSvgIcon('star', size: 15, color: c.accent),
                    const SizedBox(width: 4),
                    Text('${recipe.rating}', style: t.label.copyWith(fontSize: 12)),
                    const SizedBox(width: 8),
                    SmartCookSvgIcon('flame', size: 15, color: c.warning),
                    const SizedBox(width: 4),
                    Text('Được yêu thích', style: t.caption),
                  ],
                ),
                const SizedBox(height: 10),
                Text(recipe.name, style: t.display.copyWith(fontSize: 25)),
                const SizedBox(height: 8),
                Text(recipe.description, style: t.bodySmall.copyWith(fontSize: 13.5)),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _Metric(icon: 'clock', value: '${recipe.minutes} phút', label: 'Thời gian'),
                    _Metric(icon: 'spark', value: recipe.difficulty, label: 'Độ khó'),
                    _Metric(icon: 'serving', value: '$servings người', label: 'Khẩu phần'),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(child: SectionTitle('Nguyên liệu cần chuẩn bị')),
                    Container(
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: servings > 1 ? () => setState(() => servings--) : null,
                            icon: SmartCookSvgIcon('minus', size: 15, color: c.primary),
                          ),
                          Text(
                            '$servings người',
                            style: t.label.copyWith(color: c.primaryDeep),
                          ),
                          IconButton(
                            onPressed: () => setState(() => servings++),
                            icon: SmartCookSvgIcon('plus', size: 15, color: c.primary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Tích chọn những nguyên liệu bạn đã có sẵn trong bếp:',
                  style: t.caption,
                ),
                const SizedBox(height: 10),
                ...recipe.ingredients.map((ing) {
                  final isChecked = _checkedIngredients.contains(ing.name);
                  return InkWell(
                    onTap: () {
                      setState(() {
                        if (isChecked) {
                          _checkedIngredients.remove(ing.name);
                        } else {
                          _checkedIngredients.add(ing.name);
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: context.scMotion.ms(180),
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: isChecked ? c.primary : c.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isChecked ? c.primary : c.divider,
                                width: 1.5,
                              ),
                            ),
                            child: isChecked
                                ? Center(child: SmartCookSvgIcon('check', size: 13, color: c.buttonPrimaryFg))
                                : null,
                          ),
                          const SizedBox(width: 10),
                          SmartCookFoodImage(
                            imagePath: ing.imageUrl,
                            title: ing.name,
                            width: 34,
                            height: 34,
                            borderRadius: 9,
                            compact: true,
                            fallbackIcon: 'ingredient',
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              ing.name,
                              style: t.bodyMedium.copyWith(
                                color: isChecked ? c.textSecondary : c.textPrimary,
                                decoration: isChecked ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          Text(
                            '${_amount(ing.amount * servings / recipe.servings)} ${ing.unit}',
                            style: t.label.copyWith(
                              color: isChecked ? c.textSecondary : c.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                Divider(height: 28, color: c.divider),
                const SectionTitle('Cách thực hiện'),
                const SizedBox(height: 12),
                ...List.generate(
                  recipe.steps.length,
                  (i) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: SmartCookCard(
                      padding: const EdgeInsets.all(14),
                      borderRadius: SmartCookRadius.md,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: c.primarySoft,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(
                                    '${i + 1}',
                                    style: t.label.copyWith(color: c.primaryDeep),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(recipe.steps[i], style: t.bodyMedium),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SmartCookCard(
                  backgroundColor: c.accent.withValues(alpha: 0.12),
                  borderColor: c.accent.withValues(alpha: 0.35),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      SmartCookSvgIcon('spark', size: 20, color: c.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Chi phí dự kiến: ${recipe.cost} đ cho ${recipe.servings} người. Chi phí thực tế thay đổi theo nơi mua.',
                          style: t.bodySmall.copyWith(color: c.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SmartCookButton(
                  label: 'Bắt đầu nấu (Bộ đếm thời gian)',
                  icon: 'cooking-pot',
                  onPressed: () => Navigator.push(
                    context,
                    smartCookPageRoute(
                      context,
                      StepCookingScreen(recipe: recipe),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  String _amount(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(1);
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.value, required this.label});
  final String icon, value, label;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
          border: Border.all(color: c.divider),
        ),
        child: Column(
          children: [
            SmartCookSvgIcon(icon, size: 17, color: c.primary),
            const SizedBox(height: 7),
            Text(value, style: t.label.copyWith(fontSize: 12)),
            const SizedBox(height: 2),
            Text(label, style: t.caption.copyWith(fontSize: 10)),
          ],
        ),
      ),
    );
  }
}
