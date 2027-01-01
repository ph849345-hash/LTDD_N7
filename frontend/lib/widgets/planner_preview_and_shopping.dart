import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/kitchen_formatter.dart';
import '../core/meal_planner.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/planner_calendar_bar.dart';
import '../widgets/sc_icon.dart';

/// Khu vực Xem trước thực đơn AI trước khi lưu chính thức:
/// cho phép duyệt từng ngày, đổi từng món riêng lẻ, xóa, thêm thủ công và xác nhận lưu.
class PlannerAiPreviewCard extends StatefulWidget {
  const PlannerAiPreviewCard({
    super.key,
    required this.draft,
    required this.dayLabels,
    this.initialDayIndex = 0,
    required this.onOpenRecipe,
    required this.onSwapSlot,
    required this.onRemoveSlot,
    required this.onAddDishToDay,
    required this.onConfirmSave,
    required this.onDiscard,
  });

  final MealPlanResult draft;
  final List<String> dayLabels;
  final int initialDayIndex;
  final ValueChanged<Recipe> onOpenRecipe;
  final Future<void> Function(int dayIndex, int slotIndex) onSwapSlot;
  final void Function(int dayIndex, int slotIndex) onRemoveSlot;
  final ValueChanged<int> onAddDishToDay;
  final Future<void> Function() onConfirmSave;
  final VoidCallback onDiscard;

  @override
  State<PlannerAiPreviewCard> createState() => _PlannerAiPreviewCardState();
}

class _PlannerAiPreviewCardState extends State<PlannerAiPreviewCard> {
  int previewDayIndex = 0;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    previewDayIndex = _preferredNonEmptyDay(widget.draft, widget.initialDayIndex);
  }

  @override
  void didUpdateWidget(covariant PlannerAiPreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.draft != widget.draft &&
        (previewDayIndex >= widget.draft.days.length ||
            widget.draft.days[previewDayIndex].isEmpty)) {
      previewDayIndex = _preferredNonEmptyDay(widget.draft, widget.initialDayIndex);
    }
  }

  int _preferredNonEmptyDay(MealPlanResult plan, int preferred) {
    if (preferred >= 0 &&
        preferred < plan.days.length &&
        plan.days[preferred].isNotEmpty) {
      return preferred;
    }
    for (int i = 0; i < plan.days.length; i++) {
      if (plan.days[i].isNotEmpty) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final draft = widget.draft;
    final dayMeals = previewDayIndex < draft.days.length
        ? draft.days[previewDayIndex]
        : const <PlannedMeal>[];

    return SmartCookCard(
      key: const ValueKey('planner-ai-preview'),
      backgroundColor: c.primarySoft.withValues(alpha: 0.72),
      borderColor: c.primary.withValues(alpha: 0.45),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmartCookSvgIcon('ai', size: 19, color: c.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Xem trước thực đơn AI',
                      style: t.h3.copyWith(color: c.primaryDeep),
                    ),
                    Text(
                      'Chưa lưu chính thức • ${draft.members} người • ${formatPlannerVnd(draft.totalCost)}',
                      style: t.caption.copyWith(
                        color: draft.overBudget ? c.error : c.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: saving ? null : widget.onDiscard,
                child: const Text('Hủy'),
              ),
            ],
          ),
          if (draft.notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              draft.notes.first,
              style: t.caption.copyWith(
                color: draft.overBudget ? c.error : c.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          SmartCookHorizontalStrip(
            height: 36,
            spacing: 6,
            selectedIndex: previewDayIndex,
            itemCount: widget.dayLabels.length,
            itemBuilder: (_, i) {
              final hasItems = i < draft.days.length && draft.days[i].isNotEmpty;
              final active = previewDayIndex == i;
              return ChoiceChip(
                label: Text('${widget.dayLabels[i]}${hasItems ? ' (${draft.days[i].length})' : ''}'),
                selected: active,
                onSelected: (_) => setState(() => previewDayIndex = i),
                selectedColor: c.primary,
                backgroundColor: c.surface,
                side: BorderSide(color: active ? c.primary : c.divider),
                labelStyle: t.caption.copyWith(
                  fontSize: 11.5,
                  color: active ? c.buttonPrimaryFg : c.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          if (dayMeals.isEmpty)
            SmartCookCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${widget.dayLabels[previewDayIndex]} chưa có món trong bản xem trước.',
                      style: t.caption,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => widget.onAddDishToDay(previewDayIndex),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Thêm món'),
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                for (int i = 0; i < dayMeals.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _DraftMealRow(
                    meal: dayMeals[i],
                    onOpenRecipe: () => widget.onOpenRecipe(dayMeals[i].recipe),
                    onSwap: () => widget.onSwapSlot(previewDayIndex, i),
                    onRemove: () => widget.onRemoveSlot(previewDayIndex, i),
                  ),
                ],
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => widget.onAddDishToDay(previewDayIndex),
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                    label: const Text('Thêm món thủ công'),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),
          SmartCookButton(
            label: saving ? 'Đang lưu kế hoạch...' : 'Lưu vào kế hoạch tuần',
            icon: 'check',
            loading: saving,
            onPressed: saving
                ? null
                : () async {
                    setState(() => saving = true);
                    try {
                      await widget.onConfirmSave();
                    } finally {
                      if (mounted) setState(() => saving = false);
                    }
                  },
          ),
        ],
      ),
    );
  }
}

class _DraftMealRow extends StatelessWidget {
  const _DraftMealRow({
    required this.meal,
    required this.onOpenRecipe,
    required this.onSwap,
    required this.onRemove,
  });

  final PlannedMeal meal;
  final VoidCallback onOpenRecipe;
  final VoidCallback onSwap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final r = meal.recipe;
    final mainIngs = r.ingredients.take(3).map((e) => e.name).join(', ');
    return SmartCookCard(
      onTap: onOpenRecipe,
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SmartCookFoodImage(
            imagePath: r.imageUrl,
            thumbnailPath: r.displayThumbnailUrl,
            imageType: r.imageType,
            verificationStatus: r.verificationStatus,
            title: r.name,
            width: 58,
            height: 58,
            borderRadius: 11,
            compact: true,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ScTag(meal.slot.label),
                    Text(
                      meal.aiGenerated ? 'AI gợi ý' : 'Đã xác thực',
                      style: t.caption.copyWith(
                        fontSize: 10.5,
                        color: meal.aiGenerated ? c.warning : c.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  r.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  '${r.minutes}p • ${meal.difficulty ?? r.difficulty} • ${meal.cost > 0 ? formatPlannerVnd(meal.cost) : 'Chưa rõ giá'}'
                  '${meal.estimatedCalories != null ? ' • ${meal.estimatedCalories!.round()} kcal' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(color: c.primary),
                ),
                if (mainIngs.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Chính: $mainIngs',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
          Column(
            children: [
              IconButton(
                tooltip: 'Đổi món dự kiến',
                visualDensity: VisualDensity.compact,
                onPressed: onSwap,
                icon: SmartCookSvgIcon('refresh', size: 16, color: c.primary),
              ),
              IconButton(
                tooltip: 'Xóa món khỏi bản nháp',
                visualDensity: VisualDensity.compact,
                onPressed: onRemove,
                icon: SmartCookSvgIcon('trash', size: 15, color: c.error),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Khu vực Danh sách đi chợ tự động & đồng bộ từ thực đơn (dùng chung AppState / ShoppingController).
class PlannerShoppingSection extends StatefulWidget {
  const PlannerShoppingSection({
    super.key,
    required this.state,
    required this.plan,
    required this.scope,
    required this.selectedDayIndex,
    required this.onSyncToShopping,
    required this.onOpenFullShopping,
    required this.onAddManualShopping,
  });

  final AppState state;
  final MealPlanResult? plan;
  final String scope;
  final int selectedDayIndex;
  final Future<void> Function() onSyncToShopping;
  final VoidCallback onOpenFullShopping;
  final VoidCallback onAddManualShopping;

  @override
  State<PlannerShoppingSection> createState() => _PlannerShoppingSectionState();
}

class _PlannerShoppingSectionState extends State<PlannerShoppingSection> {
  static const List<String> _categories = [
    'Tất cả',
    'Rau củ',
    'Thịt',
    'Cá và hải sản',
    'Trứng và sữa',
    'Gia vị',
    'Thực phẩm khô',
    'Các nhóm khác',
  ];

  bool ingredientsExpanded = false;
  String selectedCategory = 'Tất cả';

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final plan = widget.plan;
    final allIngs = plan != null
        ? MealPlanner.aggregatedIngredients(
            plan,
            widget.state.fridgeItems,
            dayIndex: widget.scope == 'day' ? widget.selectedDayIndex : null,
            availableStapleNames: widget.state.availableStapleNames,
          )
        : const <PlanIngredientSummary>[];
    final missingCount = allIngs.where((e) => !e.inFridge && !e.inStaple).length;
    final filteredIngs = selectedCategory == 'Tất cả'
        ? allIngs
        : allIngs.where((e) => e.category == selectedCategory).toList();

    final shoppingItems = widget.state.shoppingItems;
    final boughtCount = shoppingItems.where((e) => e.bought).length;

    return SmartCookCard(
      key: const ValueKey('planner-shopping-section'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (plan != null) ...[
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => ingredientsExpanded = !ingredientsExpanded),
              child: Row(
                children: [
                  SmartCookSvgIcon('ingredient', size: 18, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tổng nguyên liệu cần chuẩn bị', style: t.label),
                        const SizedBox(height: 2),
                        Text(
                          'Còn cần mua $missingCount / tổng ${allIngs.length} nguyên liệu',
                          style: t.caption.copyWith(
                            color: missingCount > 0 ? c.primary : c.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (shoppingItems.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Đã mua $boughtCount/${shoppingItems.length}',
                        style: t.caption.copyWith(
                          color: c.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  Icon(
                    ingredientsExpanded ? Icons.expand_less : Icons.expand_more,
                    color: c.textSecondary,
                  ),
                ],
              ),
            ),
            if (ingredientsExpanded) ...[
              const SizedBox(height: 10),
              SmartCookHorizontalStrip(
                height: 34,
                spacing: 6,
                selectedIndex: _categories.indexOf(selectedCategory),
                itemCount: _categories.length,
                itemBuilder: (_, i) {
                  final cat = _categories[i];
                  final active = selectedCategory == cat;
                  return ChoiceChip(
                    label: Text(cat),
                    selected: active,
                    onSelected: (_) => setState(() => selectedCategory = cat),
                    selectedColor: c.primary,
                    backgroundColor: c.surfaceSecondary,
                    side: BorderSide(color: active ? c.primary : c.divider),
                    labelStyle: t.caption.copyWith(
                      fontSize: 11,
                      color: active ? c.buttonPrimaryFg : c.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 8),
              if (filteredIngs.isEmpty)
                Text('Không có nguyên liệu nào trong nhóm này.', style: t.caption)
              else
                ...filteredIngs.map((ing) {
                  final qtyLabel = ing.missingAmount != null &&
                          ing.missingAmount! > 0 &&
                          ing.missingAmount! < ing.amount
                      ? 'Cần ${KitchenFormatter.formatQuantity(ing.amount, ing.unit, ingredientName: ing.name)} • Mua ${KitchenFormatter.formatQuantity(ing.missingAmount!, ing.unit, ingredientName: ing.name)}'
                      : KitchenFormatter.formatQuantity(ing.amount, ing.unit, ingredientName: ing.name);
                  final statusBg = ing.inFridge
                      ? c.success.withValues(alpha: 0.14)
                      : (ing.needsFridgeCheck
                          ? c.warning.withValues(alpha: 0.15)
                          : c.primarySoft);
                  final statusFg = ing.inFridge
                      ? c.success
                      : (ing.needsFridgeCheck ? c.warning : c.primary);
                  final statusText = ing.inStaple
                      ? 'Gia vị nền'
                      : (ing.inFridge
                          ? 'Có sẵn'
                          : (ing.needsFridgeCheck ? 'Cần kiểm tra tủ lạnh' : 'Cần mua'));

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${ing.name} ($qtyLabel)',
                                style: t.bodySmall.copyWith(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (ing.dishNames.isNotEmpty)
                                Text(
                                  '${ing.category} • Dùng cho: ${ing.dishNames.join(', ')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.caption.copyWith(fontSize: 11),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusText,
                            style: t.caption.copyWith(
                              color: statusFg,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
            const SizedBox(height: 12),
            SmartCookButton(
              label: 'Tạo danh sách đi chợ từ thực đơn',
              icon: 'plus',
              onPressed: widget.onSyncToShopping,
            ),
          ],
          if (shoppingItems.isNotEmpty) ...[
            if (plan != null) const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Đã mua $boughtCount/${shoppingItems.length} nguyên liệu',
                    style: t.label.copyWith(color: c.primaryDeep),
                  ),
                ),
                TextButton.icon(
                  onPressed: widget.onAddManualShopping,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Thêm'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ...shoppingItems.take(5).map((item) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Checkbox(
                      value: item.bought,
                      visualDensity: VisualDensity.compact,
                      activeColor: c.primary,
                      onChanged: (_) => widget.state.toggleBought(item),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item.name} • ${KitchenFormatter.formatQuantity(item.amount, item.unit, ingredientName: item.name)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall.copyWith(
                              color: item.bought ? c.textSecondary : c.textPrimary,
                              decoration: item.bought ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          if (item.sourceNote != null && item.sourceNote!.isNotEmpty)
                            Text(
                              item.sourceNote!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.caption.copyWith(fontSize: 10.5),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Giảm số lượng đi chợ',
                      visualDensity: VisualDensity.compact,
                      onPressed: item.amount > 1
                          ? () => widget.state.updateShoppingItemQuantity(
                                item,
                                (item.amount - 1).clamp(0.5, 9999),
                              )
                          : null,
                      icon: const Icon(Icons.remove_circle_outline_rounded, size: 17),
                    ),
                    IconButton(
                      tooltip: 'Tăng số lượng đi chợ',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => widget.state.updateShoppingItemQuantity(
                        item,
                        item.amount + 1,
                      ),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                    ),
                    IconButton(
                      tooltip: 'Xóa nguyên liệu đi chợ',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => widget.state.removeShoppingItem(item.id),
                      icon: Icon(Icons.close_rounded, size: 17, color: c.error),
                    ),
                  ],
                ),
              );
            }),
            if (shoppingItems.length > 5)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Và ${shoppingItems.length - 5} nguyên liệu khác trong danh sách đi chợ...',
                  style: t.caption,
                ),
              ),
          ],
          const SizedBox(height: 10),
          SmartCookButton(
            label: 'Mở danh sách đi chợ từ thực đơn này',
            icon: 'cart',
            secondary: true,
            onPressed: widget.onOpenFullShopping,
          ),
        ],
      ),
    );
  }
}
