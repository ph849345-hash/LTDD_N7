import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/meal_planner.dart';
import '../models/app_models.dart';
import '../screens/recipe_screen.dart';
import '../screens/step_cooking_screen.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'liquid_glass.dart';
import 'sc_icon.dart';

/// Thẻ công thức trực quan chuẩn 16:9 dùng trong SmartCook AI & gợi ý món ăn.
/// Đảm bảo hiển thị rõ ảnh đã xác minh (hoặc placeholder an toàn + nhãn "Ảnh minh họa AI"),
/// thông số dinh dưỡng / mức khớp nguyên liệu và 4 nút thao tác thực tế.
/// Chỉ rebuild khi chính công thức hoặc trạng thái yêu thích của nó thay đổi.
class RecipeVisualCard extends StatefulWidget {
  const RecipeVisualCard({
    super.key,
    required this.state,
    required this.recipe,
    this.matchPercent,
    this.matchedIngredients = const [],
    this.missingIngredients = const [],
    this.caloriesPerServing,
    this.isAiRecipeIdea = false,
    this.heroTagPrefix = 'ai-visual',
  });

  final AppState state;
  final Recipe recipe;
  final int? matchPercent;
  final List<String> matchedIngredients;
  final List<String> missingIngredients;
  final num? caloriesPerServing;
  final bool isAiRecipeIdea;
  final String heroTagPrefix;

  @override
  State<RecipeVisualCard> createState() => _RecipeVisualCardState();
}

class _RecipeVisualCardState extends State<RecipeVisualCard> {
  int _sig = 0;

  static String _formatCost(int cost) {
    if (cost <= 0) return '';
    final s = cost.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final pos = s.length - i;
      buf.write(s[i]);
      if (pos > 1 && pos % 3 == 1) buf.write('.');
    }
    return '${buf.toString()} đ';
  }

  Recipe _resolveLatestRecipe() {
    if (widget.recipe.id.isNotEmpty) {
      for (final r in widget.state.recipes) {
        if (r.id == widget.recipe.id) return r;
      }
    }
    return widget.recipe;
  }

  int _computeSignature() {
    final r = _resolveLatestRecipe();
    return Object.hash(
      r.id,
      r.imageUrl,
      r.imageType,
      r.verificationStatus,
      r.cost,
      widget.state.isRecipeSaved(r),
    );
  }

  @override
  void initState() {
    super.initState();
    _sig = _computeSignature();
    widget.state.addListener(_onStateChanged);
  }

  @override
  void didUpdateWidget(covariant RecipeVisualCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onStateChanged);
      widget.state.addListener(_onStateChanged);
    }
    _sig = _computeSignature();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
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
    final c = context.scColors;
    final t = context.scText;
    final resolved = _resolveLatestRecipe();
    final isSaved = widget.state.isRecipeSaved(resolved);
    final costText = _formatCost(resolved.cost);

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        child: LiquidGlassBox(
          level: LiquidGlassLevel.standard,
          borderRadius: BorderRadius.circular(18),
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                // 1. Ảnh món ăn nổi bật tỷ lệ 16:9
                Stack(
                  children: [
                    GestureDetector(
                      onTap: () => _openRecipe(context, resolved),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: SmartCookFoodImage(
                          imagePath: resolved.imageUrl,
                          title: resolved.name,
                          imageType: resolved.imageType,
                          verificationStatus: resolved.verificationStatus,
                          width: double.infinity,
                          borderRadius: 14,
                          fallbackIcon: 'recipe',
                        ),
                      ),
                    ),
                  if (widget.isAiRecipeIdea || widget.matchPercent != null)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Wrap(
                        spacing: 6,
                        children: [
                          if (widget.matchPercent != null)
                            _OverlayPill(
                              label: 'Khớp ${widget.matchPercent}%',
                              bg: c.primary.withValues(alpha: 0.90),
                              fg: Colors.white,
                            ),
                          if (widget.isAiRecipeIdea)
                            _OverlayPill(
                              label: 'Công thức AI gợi ý',
                              bg: Colors.black.withValues(alpha: 0.72),
                              fg: Colors.amberAccent,
                            ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Material(
                        color: c.surface.withValues(alpha: 0.90),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _handleToggleFavorite(context, resolved),
                          child: Padding(
                            padding: const EdgeInsets.all(7),
                            child: SmartCookSvgIcon(
                              'heart',
                              selected: isSaved,
                              size: 18,
                              color: c.textSecondary,
                              selectedColor: c.error,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 2. Tên món & thông số chế biến
                Text(
                  resolved.name,
                  style: t.h3.copyWith(fontSize: 16, fontWeight: FontWeight.w800),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _MetaItem(icon: 'clock', text: '${resolved.minutes} phút', color: c.textSecondary),
                    _MetaItem(icon: 'chef-hat', text: resolved.difficulty, color: c.textSecondary),
                    _MetaItem(icon: 'community', text: '${resolved.servings} người', color: c.textSecondary),
                  if (widget.caloriesPerServing != null && widget.caloriesPerServing! > 0)
                    _MetaItem(
                      icon: 'flame',
                      text: '~${widget.caloriesPerServing!.round()} kcal/người',
                      color: c.primary,
                    ),
                  if (costText.isNotEmpty)
                    _MetaItem(
                      icon: 'serving',
                      text: costText,
                      color: c.primaryDeep,
                    ),
                ],
              ),

              // 3. Nguyên liệu đang có & nguyên liệu còn thiếu
              if (widget.matchedIngredients.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Đang có: ${widget.matchedIngredients.take(5).join(', ')}',
                  style: t.caption.copyWith(color: c.success, fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (widget.missingIngredients.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Còn thiếu: ${widget.missingIngredients.take(5).join(', ')}',
                  style: t.caption.copyWith(color: c.warning, fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],

              const SizedBox(height: 10),
              // 4. Hàng nút thao tác đầy đủ
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  FilledButton.icon(
                    onPressed: () => _openRecipe(context, resolved),
                    icon: const SmartCookSvgIcon('recipe', size: 14, color: Colors.white),
                    label: const Text('Xem công thức'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _handleToggleFavorite(context, resolved),
                    icon: SmartCookSvgIcon(
                      'heart',
                      selected: isSaved,
                      size: 14,
                      color: isSaved ? c.error : c.primary,
                      selectedColor: c.error,
                    ),
                    label: Text(isSaved ? 'Đã thích' : 'Yêu thích'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _promptAddToMealPlan(context, resolved),
                    icon: SmartCookSvgIcon('calendar', size: 14, color: c.primary),
                    label: const Text('Thêm thực đơn'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openShoppingSheet(context, resolved),
                    icon: SmartCookSvgIcon('cart', size: 14, color: c.primary),
                    label: Text(
                      widget.missingIngredients.isNotEmpty
                          ? 'Cần mua (${widget.missingIngredients.length})'
                          : 'Nguyên liệu mua',
                    ),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      smartCookPageRoute(
                        context,
                        StepCookingScreen(recipe: resolved, state: widget.state),
                      ),
                    ),
                    icon: SmartCookSvgIcon('play', size: 13, color: c.primary),
                    label: const Text('Bắt đầu nấu'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openRecipe(BuildContext context, Recipe resolved) {
    Navigator.push(
      context,
      smartCookPageRoute(
        context,
        RecipeDetailScreen(state: widget.state, recipe: resolved),
      ),
    );
  }

  Future<void> _handleToggleFavorite(BuildContext context, Recipe resolved) async {
    try {
      await widget.state.toggleSaved(resolved);
      if (!context.mounted) return;
      final savedNow = widget.state.isRecipeSaved(resolved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedNow
                ? 'Đã lưu "${resolved.name}" vào Yêu thích.'
                : 'Đã bỏ "${resolved.name}" khỏi Yêu thích.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _promptAddToMealPlan(BuildContext context, Recipe resolved) async {
    final slot = await SmartCookBottomSheet.show<MealSlot>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Thêm "${resolved.name}" vào Thực đơn',
            style: ctx.scText.h3,
          ),
          const SizedBox(height: 10),
          ListTile(
            leading: const SmartCookSvgIcon('sun', size: 18),
            title: const Text('Bữa sáng hôm nay'),
            onTap: () => Navigator.pop(ctx, MealSlot.breakfast),
          ),
          ListTile(
            leading: const SmartCookSvgIcon('cooking-pot', size: 18),
            title: const Text('Bữa trưa hôm nay'),
            onTap: () => Navigator.pop(ctx, MealSlot.lunch),
          ),
          ListTile(
            leading: const SmartCookSvgIcon('moon', size: 18),
            title: const Text('Bữa tối hôm nay'),
            onTap: () => Navigator.pop(ctx, MealSlot.dinner),
          ),
        ],
      ),
    );
    if (slot == null) return;
    final dayIdx = (DateTime.now().weekday - 1).clamp(0, 6);
    await widget.state.addSingleRecipeToMealPlan(resolved, slot: slot, dayIndex: dayIdx);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã thêm "${resolved.name}" vào thực đơn hôm nay!'),
      ),
    );
  }

  Future<void> _openShoppingSheet(BuildContext context, Recipe resolved) async {
    final List<String> items = widget.missingIngredients.isNotEmpty
        ? widget.missingIngredients
        : resolved.ingredients.map((i) => '${i.name} (${i.amount} ${i.unit})').toList();

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Công thức này chưa liệt kê nguyên liệu mua thêm.')),
      );
      return;
    }

    final selected = List<bool>.filled(items.length, true);
    await SmartCookBottomSheet.show<void>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final checkedCount = selected.where((v) => v).length;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.missingIngredients.isNotEmpty
                    ? 'Nguyên liệu còn thiếu – ${resolved.name}'
                    : 'Nguyên liệu cho món ${resolved.name}',
                style: ctx.scText.h3,
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  itemBuilder: (_, idx) => CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: selected[idx],
                    title: Text(items[idx], style: ctx.scText.bodyMedium),
                    onChanged: (val) => setSheetState(() => selected[idx] = val ?? false),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: checkedCount == 0
                      ? null
                      : () async {
                          var added = 0;
                          for (var i = 0; i < items.length; i++) {
                            if (!selected[i]) continue;
                            final cleanName = items[i].split('(').first.trim();
                            if (cleanName.isEmpty) continue;
                            await widget.state.addShoppingItem(
                              cleanName,
                              1,
                              'phần',
                              0,
                              sourceNote: 'Từ món ${resolved.name}',
                            );
                            added++;
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (context.mounted && added > 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Đã thêm $added nguyên liệu vào Đi chợ.')),
                            );
                          }
                        },
                  icon: const SmartCookSvgIcon('cart', size: 16, color: Colors.white),
                  label: Text('Thêm $checkedCount món vào Đi chợ'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OverlayPill extends StatelessWidget {
  const _OverlayPill({required this.label, required this.bg, required this.fg});
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.text, required this.color});
  final String icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SmartCookSvgIcon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: context.scText.caption.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
