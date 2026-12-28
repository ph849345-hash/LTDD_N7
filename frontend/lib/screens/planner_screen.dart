import 'dart:async';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/meal_planner.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/planner_calendar_bar.dart';
import '../widgets/planner_preview_and_shopping.dart';
import '../widgets/sc_icon.dart';
import '../widgets/kitchen_share_sheet.dart';
import 'family_personalization_screen.dart';
import 'meal_prep_timeline_screen.dart';
import 'recipe_screen.dart';
import 'shopping_screen.dart';

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key, required this.state});
  final AppState state;

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController budget;
  late final TextEditingController dailyBudget;
  int members = 2;
  bool prioritizeFridge = true;
  bool applyFamilyFilter = true;
  bool syncToShopping = false;
  bool budgetSaver = false;
  bool includeSnack = false;
  bool _customizationExpanded = false;
  String scope = 'week';
  String duration = '30 phút';
  int selectedDayIndex = (DateTime.now().weekday - 1).clamp(0, 6);
  int _sig = 0;

  @override
  bool get wantKeepAlive => true;

  static const List<String> daysOfWeek = [
    'Thứ 2',
    'Thứ 3',
    'Thứ 4',
    'Thứ 5',
    'Thứ 6',
    'Thứ 7',
    'CN',
  ];

  int _computeSignature() {
    final s = widget.state;
    return Object.hash(
      s.selectedWeekMonday.millisecondsSinceEpoch,
      s.mealPlan,
      s.draftMealPlan,
      s.mealPlanLoading,
      s.mealPlanDraftLoading,
      s.mealPlanDraftError,
      s.weeklyBudget,
      s.mealPlanDailyBudget,
      s.plannedRecipes.length,
      s.recipes.length,
      s.shoppingItems.length,
      s.fridgeItems.length,
      s.familyServingCount,
      s.hasFamilyPersonalization,
    );
  }

  @override
  void initState() {
    super.initState();
    budget = TextEditingController(text: widget.state.weeklyBudget.toString());
    dailyBudget = TextEditingController(
      text: (widget.state.mealPlanDailyBudget ?? (widget.state.weeklyBudget ~/ 7)).toString(),
    );
    members = widget.state.familyServingCount;
    prioritizeFridge = widget.state.mealPlanPreferFridge;
    applyFamilyFilter = widget.state.mealPlanApplyFamilyFilter;
    budgetSaver = widget.state.mealPlanBudgetSaver;
    scope = widget.state.mealPlanScope;
    duration = _durationLabel(widget.state.mealPlanMaxMinutes);
    _sig = _computeSignature();
    widget.state.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (!mounted) return;
    final next = _computeSignature();
    if (next != _sig) {
      _sig = next;
      setState(() {});
    }
  }

  String _durationLabel(int? minutes) => switch (minutes) {
        20 => '20 phút',
        30 => '30 phút',
        45 => '45 phút',
        _ => 'Không giới hạn',
      };

  int? _parseMaxMinutes(String label) => switch (label) {
        '20 phút' => 20,
        '30 phút' => 30,
        '45 phút' => 45,
        _ => null,
      };

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    budget.dispose();
    dailyBudget.dispose();
    super.dispose();
  }

  void _openRecipeDetail(Recipe recipe) {
    Navigator.push(
      context,
      smartCookPageRoute(
        context,
        RecipeDetailScreen(state: widget.state, recipe: recipe),
      ),
    );
  }

  Future<void> _triggerAiDraft({String? overrideScope, int? overrideDayIndex}) async {
    final activeScope = overrideScope ?? scope;
    final dayIdx = overrideDayIndex ?? selectedDayIndex;
    final rawText = activeScope == 'day' ? dailyBudget.text : budget.text;
    final fallbackAmount = activeScope == 'day' ? 80000 : 500000;
    final amount = int.tryParse(rawText.replaceAll(RegExp(r'[^0-9]'), '')) ?? fallbackAmount;

    final ok = await widget.state.generateAiMealPlanDraft(
      amount,
      memberCount: members,
      maxMinutes: _parseMaxMinutes(duration),
      preferFridge: prioritizeFridge,
      applyFamilyFilter: applyFamilyFilter,
      budgetSaver: budgetSaver,
      scope: activeScope,
      selectedDayIndex: dayIdx,
      includeSnack: includeSnack,
    );
    if (!mounted) return;
    if (ok) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            activeScope == 'day'
                ? 'AI đã tạo bản xem trước cho ${daysOfWeek[dayIdx]}. Hãy kiểm tra và bấm "Lưu vào kế hoạch tuần".'
                : 'AI đã tạo thực đơn xem trước 7 ngày cho $members người. Hãy kiểm tra trước khi lưu!',
          ),
        ),
      );
    }
  }

  Future<void> _confirmSaveDraft() async {
    final ok = await widget.state.confirmSaveDraftMealPlan(
      syncShoppingAfter: syncToShopping,
    );
    if (!mounted || !ok) return;
    final updatedPlan = widget.state.mealPlan;
    if (updatedPlan != null &&
        selectedDayIndex < updatedPlan.days.length &&
        updatedPlan.days[selectedDayIndex].isNotEmpty) {
      final dishNames = updatedPlan.days[selectedDayIndex]
          .map((m) => '${m.slot.label}: ${m.recipe.name}')
          .join(' • ');
      unawaited(
        widget.state.api.createNotificationReminder(
          title: 'Nhắc thực đơn hôm nay',
          content: '${daysOfWeek[selectedDayIndex]}: $dishNames',
          type: 'meal_plan',
        ),
      );
    }
    final count = updatedPlan?.distinctRecipeCount ?? 0;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          syncToShopping
              ? 'Đã lưu thực đơn ($count món) và đồng bộ danh sách đi chợ!'
              : 'Đã lưu thực đơn ($count món) vào kế hoạch tuần!',
        ),
      ),
    );
  }

  Future<void> _swapSavedMeal(int dayIdx, int slotIdx) async {
    final res = await widget.state.swapSavedMealSmart(dayIdx, slotIdx);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message)),
    );
  }

  Future<void> _swapDraftMeal(int dayIdx, int slotIdx) async {
    final res = await widget.state.swapDraftMeal(dayIdx, slotIdx);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message)),
    );
  }

  Future<void> _showRecipePickerSheet({
    required int dayIndex,
    MealSlot initialSlot = MealSlot.lunch,
    bool forDraft = false,
  }) async {
    final picked = await SmartCookBottomSheet.show<({Recipe recipe, MealSlot slot})>(
      context: context,
      builder: (_) => _RecipePickerSheet(
        state: widget.state,
        dayLabel: daysOfWeek[dayIndex],
        initialSlot: initialSlot,
      ),
    );
    if (picked == null || !mounted) return;
    if (forDraft) {
      widget.state.addRecipeToDraftMeal(
        picked.recipe,
        dayIndex: dayIndex,
        slot: picked.slot,
      );
    } else {
      await widget.state.addRecipeToSavedDay(
        picked.recipe,
        dayIndex: dayIndex,
        slot: picked.slot,
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã thêm "${picked.recipe.name}" vào ${picked.slot.label} ${daysOfWeek[dayIndex]}.',
        ),
      ),
    );
  }

  Future<void> _showAddManualShoppingDialog() async {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController(text: '1');
    final unitCtrl = TextEditingController(text: 'phần');
    try {
      final confirmed = await SmartCookDialog.show<bool>(
        context: context,
        icon: 'plus',
        title: 'Thêm nguyên liệu đi chợ',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartCookTextField(
              controller: nameCtrl,
              label: 'Tên nguyên liệu',
              hint: 'Ví dụ: Hành lá, Thịt bò...',
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SmartCookTextField(
                    controller: amountCtrl,
                    label: 'Số lượng',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SmartCookTextField(
                    controller: unitCtrl,
                    label: 'Đơn vị',
                    hint: 'g, kg, bó, quả...',
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Thêm'),
          ),
        ],
      );
      if (confirmed == true && nameCtrl.text.trim().isNotEmpty) {
        final amt = double.tryParse(amountCtrl.text.replaceAll(',', '.').trim()) ?? 1.0;
        final unit = unitCtrl.text.trim().isEmpty ? 'phần' : unitCtrl.text.trim();
        await widget.state.addShoppingItem(
          nameCtrl.text.trim(),
          amt > 0 ? amt : 1.0,
          unit,
          0,
          sourceNote: 'Thực đơn ${daysOfWeek[selectedDayIndex]}',
        );
      }
    } finally {
      nameCtrl.dispose();
      amountCtrl.dispose();
      unitCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = context.scColors;
    final t = context.scText;
    final weekMonday = widget.state.selectedWeekMonday;
    final selectedDate = weekMonday.add(Duration(days: selectedDayIndex));
    final mealPlan = widget.state.mealPlan;
    final draftPlan = widget.state.draftMealPlan;
    final dayMeals = (mealPlan != null && selectedDayIndex < mealPlan.days.length)
        ? mealPlan.days[selectedDayIndex]
        : const <PlannedMeal>[];
    final legacyPlan = widget.state.plannedRecipes;
    final activeMembers = mealPlan?.members ?? members;
    final totalBudget = widget.state.weeklyBudget;
    final parsedDailyBudget =
        int.tryParse(dailyBudget.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
            widget.state.mealPlanDailyBudget ??
            (totalBudget ~/ 7);
    final selectedDayCost = mealPlan?.dayCost(selectedDayIndex) ?? 0;
    final dayOverBudget = scope == 'day' &&
        mealPlan != null &&
        parsedDailyBudget > 0 &&
        selectedDayCost > parsedDailyBudget;

    final actualSpentShopping = widget.state.shoppingItems
        .where((i) => i.sourceType == 'meal_plan' && i.actualPrice != null)
        .fold<int>(0, (s, i) => s + (i.actualPrice ?? 0));
    final unboughtShoppingCount =
        widget.state.shoppingItems.where((i) => !i.bought).length;

    final summaryBudget = scope == 'day'
        ? parsedDailyBudget
        : (int.tryParse(budget.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? totalBudget);
    final summaryText =
        '$members người · ${formatPlannerVnd(summaryBudget)}/${scope == 'day' ? 'ngày' : 'tuần'} · '
        '${duration == 'Không giới hạn' ? 'Không giới hạn phút' : 'Tối đa $duration'}'
        '${prioritizeFridge ? ' · Ưu tiên tủ lạnh' : ''}'
        '${budgetSaver ? ' · Tiết kiệm' : ''}';

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // 1. Tiêu đề & giỏ đi chợ
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
            sliver: SliverToBoxAdapter(
              child: SmartCookHeader(
                title: 'Thực đơn thông minh',
                subtitle: 'Lịch tuần, gợi ý AI và đi chợ đồng bộ',
                trailing: Tooltip(
                  message: 'Đi chợ từ thực đơn',
                  child: LiquidGlassBox(
                    level: LiquidGlassLevel.floating,
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => Navigator.push(
                      context,
                      smartCookPageRoute(context, ShoppingScreen(state: widget.state)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SmartCookSvgIcon('cart', size: 18, color: c.primary),
                        if (unboughtShoppingCount > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: c.primary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$unboughtShoppingCount',
                              style: t.caption.copyWith(
                                color: c.buttonPrimaryFg,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 1b. Card Kế hoạch gia đình tóm tắt gọn
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 12),
            sliver: SliverToBoxAdapter(
              child: PlannerFamilyOverviewCard(
                plan: mealPlan,
                weekMonday: weekMonday,
                scope: scope,
                selectedDayIndex: selectedDayIndex,
                dayLabels: daysOfWeek,
                targetWeeklyBudget: totalBudget,
                targetDailyBudget: parsedDailyBudget,
                members: members,
                actualSpentShopping: actualSpentShopping,
                isLoading: widget.state.mealPlanLoading,
              ),
            ),
          ),

          // 2. Lịch thực đơn 7 ngày (Ưu tiên số 1 ngay khi mở trang)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverToBoxAdapter(
              child: PlannerWeekCalendarBar(
                weekMonday: weekMonday,
                selectedDayIndex: selectedDayIndex,
                scope: scope,
                dayLabels: daysOfWeek,
                plan: mealPlan,
                onSelectDay: (i) => setState(() => selectedDayIndex = i),
                onChangeWeek: (delta) {
                  final nextMonday = weekMonday.add(Duration(days: delta * 7));
                  widget.state.loadWeekMealPlan(nextMonday);
                },
                onChangeScope: (nextScope) => setState(() => scope = nextScope),
                onJumpToToday: () {
                  final today = DateTime.now();
                  final todayMonday = AppState.mondayOfDate(today);
                  setState(() => selectedDayIndex = (today.weekday - 1).clamp(0, 6));
                  widget.state.loadWeekMealPlan(todayMonday);
                },
              ),
            ),
          ),

          // 3. Danh sách món ăn của ngày đang chọn (Timeline 4 bữa)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
            sliver: SliverToBoxAdapter(
              child: SectionTitle(
                mealPlan != null && dayMeals.isNotEmpty
                    ? 'Bữa ăn ${daysOfWeek[selectedDayIndex]} • ${formatShortDayMonth(selectedDate)} (${formatPlannerVnd(selectedDayCost)})'
                    : 'Bữa ăn ${daysOfWeek[selectedDayIndex]} • ${formatShortDayMonth(selectedDate)}',
                trailing: 'Thêm món',
                onTap: () => _showRecipePickerSheet(dayIndex: selectedDayIndex),
              ),
            ),
          ),

          if (dayOverBudget)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
              sliver: SliverToBoxAdapter(
                child: SmartCookCard(
                  backgroundColor: c.error.withValues(alpha: 0.12),
                  borderColor: c.error.withValues(alpha: 0.38),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.warning_amber_rounded, color: c.error, size: 19),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Ngân sách ${formatPlannerVnd(parsedDailyBudget)} cho ${daysOfWeek[selectedDayIndex]} chưa đủ (${formatPlannerVnd(selectedDayCost)}, vượt ${formatPlannerVnd(selectedDayCost - parsedDailyBudget)}).',
                          style: t.caption.copyWith(color: c.error, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          if (dayMeals.isNotEmpty || mealPlan != null || legacyPlan.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
              sliver: SliverToBoxAdapter(
                child: PlannerDayTimelineSection(
                  dayIndex: selectedDayIndex,
                  dayLabel: daysOfWeek[selectedDayIndex],
                  dayDate: selectedDate,
                  dayMeals: dayMeals,
                  activeMembers: activeMembers,
                  onOpenRecipe: _openRecipeDetail,
                  onSwapMeal: _swapSavedMeal,
                  onRemoveMeal: (d, f) => widget.state.removePlannedMeal(d, f),
                  onAddDishToSlot: (slot) => _showRecipePickerSheet(
                    dayIndex: selectedDayIndex,
                    initialSlot: slot,
                  ),
                  onGenerateDayAi: () => _triggerAiDraft(
                    overrideScope: 'day',
                    overrideDayIndex: selectedDayIndex,
                  ),
                  onStartMealPrep: dayMeals.isEmpty
                      ? null
                      : () => Navigator.push(
                          context,
                          smartCookPageRoute(
                            context,
                            MealPrepTimelineScreen(
                              state: widget.state,
                              initialDishes: dayMeals
                                  .map((m) => m.recipe)
                                  .toList(),
                              mealTitle: 'Nấu mâm ${daysOfWeek[selectedDayIndex]}',
                              servings: activeMembers,
                            ),
                          ),
                        ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
              sliver: SliverList.separated(
                itemCount: legacyPlan.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final mealLabel = ['Bữa sáng', 'Bữa trưa', 'Bữa tối'][i % 3];
                  final r = legacyPlan[i];
                  return SmartCookCard(
                    onTap: () => _openRecipeDetail(r),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        SmartCookFoodImage(
                          imagePath: r.imageUrl,
                          thumbnailPath: r.displayThumbnailUrl,
                          imageType: r.imageType,
                          verificationStatus: r.verificationStatus,
                          title: r.name,
                          width: 68,
                          height: 68,
                          borderRadius: 13,
                          compact: true,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  ScTag(mealLabel),
                                  const Spacer(),
                                  Text('${r.minutes}p', style: t.caption),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                r.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t.h3.copyWith(fontSize: 14.2),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Dự tính: ${formatPlannerVnd(r.costForServings(members))} • $members người',
                                style: t.caption.copyWith(color: c.primary),
                              ),
                            ],
                          ),
                        ),
                        SmartCookSvgIcon('chevron', size: 18, color: c.textSecondary),
                      ],
                    ),
                  );
                },
              ),
            ),

          // 4. Thanh CTA tạo thực đơn AI & Xem trước thực đơn AI
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 2, 22, 14),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  SmartCookButton(
                    label: widget.state.mealPlanDraftLoading
                        ? 'AI đang xây dựng thực đơn...'
                        : 'Tạo thực đơn thông minh AI',
                    icon: 'ai',
                    loading: widget.state.mealPlanDraftLoading,
                    onPressed: widget.state.mealPlanDraftLoading
                        ? null
                        : () => _triggerAiDraft(),
                  ),
                  if (widget.state.mealPlanDraftError != null) ...[
                    const SizedBox(height: 10),
                    SmartCookCard(
                      backgroundColor: c.error.withValues(alpha: 0.1),
                      borderColor: c.error.withValues(alpha: 0.35),
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline_rounded, color: c.error, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.state.mealPlanDraftError!,
                              style: t.caption.copyWith(color: c.error),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _triggerAiDraft(),
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (draftPlan != null) ...[
                    const SizedBox(height: 14),
                    PlannerAiPreviewCard(
                      draft: draftPlan,
                      dayLabels: daysOfWeek,
                      initialDayIndex: selectedDayIndex,
                      onOpenRecipe: _openRecipeDetail,
                      onSwapSlot: _swapDraftMeal,
                      onRemoveSlot: widget.state.removeDraftMeal,
                      onAddDishToDay: (dIdx) => _showRecipePickerSheet(
                        dayIndex: dIdx,
                        forDraft: true,
                      ),
                      onConfirmSave: _confirmSaveDraft,
                      onDiscard: widget.state.discardDraftMealPlan,
                    ),
                  ],
                ],
              ),
            ),
          ),

          // 5. Danh sách đi chợ tự động & đồng bộ
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
            sliver: SliverToBoxAdapter(
              child: PlannerShoppingSection(
                state: widget.state,
                plan: mealPlan,
                scope: scope,
                selectedDayIndex: selectedDayIndex,
                onSyncToShopping: () async {
                  final navigator = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);
                  final shoppingTarget = ShoppingScreen(state: widget.state);
                  final added = await widget.state.addMealPlanToShopping(
                    dayIndex: scope == 'day' ? selectedDayIndex : null,
                  );
                  if (!mounted) return;
                  messenger.clearSnackBars();
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        added > 0
                            ? 'Đã thêm $added nguyên liệu cần mua vào danh sách đi chợ.'
                            : 'Tất cả nguyên liệu cần mua đã có sẵn hoặc đã nằm trong danh sách.',
                      ),
                      action: SnackBarAction(
                        label: 'Xem đi chợ',
                        onPressed: () => navigator.push(
                          smartCookPageRoute(navigator.context, shoppingTarget),
                        ),
                      ),
                    ),
                  );
                },
                onOpenFullShopping: () => Navigator.push(
                  context,
                  smartCookPageRoute(context, ShoppingScreen(state: widget.state)),
                ),
                onAddManualShopping: _showAddManualShoppingDialog,
              ),
            ),
          ),

          if (mealPlan != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
              sliver: SliverToBoxAdapter(
                child: SmartCookButton(
                  key: const ValueKey('planner-share-btn'),
                  label: 'Xuất & Chia sẻ thực đơn (Checklist / Ảnh PNG)',
                  icon: 'share',
                  secondary: true,
                  onPressed: () => KitchenShareSheet.showMealPlan(
                    context,
                    plan: mealPlan,
                    weekMonday: weekMonday,
                  ),
                ),
              ),
            ),

          // 6. Khu vực Tùy chỉnh gợi ý (Mặc định thu gọn, giữ nguyên toàn bộ cài đặt)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 116),
            sliver: SliverToBoxAdapter(
              child: SmartCookCard(
                key: const ValueKey('planner-customization-card'),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _customizationExpanded = !_customizationExpanded),
                      child: Row(
                        children: [
                          SmartCookSvgIcon('settings', size: 18, color: c.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Tùy chỉnh gợi ý', style: t.h3.copyWith(fontSize: 15.5)),
                                const SizedBox(height: 2),
                                Text(
                                  summaryText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.caption,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _customizationExpanded ? 'Thu gọn' : 'Hiện thêm',
                            style: t.caption.copyWith(
                              color: c.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            _customizationExpanded ? Icons.expand_less : Icons.expand_more,
                            color: c.primary,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                    if (_customizationExpanded) ...[
                      const SizedBox(height: 14),
                      const Divider(height: 1),
                      const SizedBox(height: 14),
                      if (scope == 'week')
                        SmartCookTextField(
                          key: const ValueKey('weekly-budget-field'),
                          controller: budget,
                          label: 'Ngân sách trong tuần (VNĐ)',
                          hint: 'Ví dụ: 500000',
                          keyboardType: TextInputType.number,
                        )
                      else
                        SmartCookTextField(
                          key: const ValueKey('daily-budget-field'),
                          controller: dailyBudget,
                          label: 'Ngân sách cho ${daysOfWeek[selectedDayIndex]} (VNĐ)',
                          hint: 'Ví dụ: 100000',
                          keyboardType: TextInputType.number,
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: Text('Số thành viên', style: t.label)),
                          IconButton(
                            onPressed: members > 1 ? () => setState(() => members--) : null,
                            icon: SmartCookSvgIcon('minus', size: 15, color: c.primary),
                          ),
                          Text('$members người', style: t.label.copyWith(color: c.primary)),
                          IconButton(
                            onPressed: () => setState(() => members++),
                            icon: SmartCookSvgIcon('plus', size: 15, color: c.primary),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(child: Text('Thời gian nấu tối đa', style: t.label)),
                          DropdownButton<String>(
                            value: duration,
                            underline: const SizedBox(),
                            dropdownColor: c.surface,
                            items: ['20 phút', '30 phút', '45 phút', 'Không giới hạn']
                                .map((e) => DropdownMenuItem(value: e, child: Text(e, style: t.bodySmall)))
                                .toList(),
                            onChanged: (v) => setState(() => duration = v ?? duration),
                          ),
                        ],
                      ),
                      Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: prioritizeFridge,
                          activeThumbColor: c.primary,
                          title: Text('Ưu tiên nguyên liệu trong tủ lạnh', style: t.label),
                          onChanged: (v) => setState(() => prioritizeFridge = v),
                        ),
                      ),
                      Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: applyFamilyFilter,
                          activeThumbColor: c.primary,
                          title: Text('Áp dụng nhu cầu & dị ứng gia đình', style: t.label),
                          subtitle: Text(
                            widget.state.hasFamilyPersonalization
                                ? '${widget.state.familyMembers.length} thành viên • ${widget.state.allFamilyAllergies.length} dị ứng'
                                : 'Chưa có hồ sơ gia đình • Nhấn bên dưới để thiết lập',
                            style: t.caption,
                          ),
                          onChanged: (v) => setState(() => applyFamilyFilter = v),
                        ),
                      ),
                      Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: budgetSaver,
                          activeThumbColor: c.primary,
                          title: Text('Thực đơn tiết kiệm', style: t.label),
                          subtitle: Text(
                            'Ưu tiên món chi phí thấp và tính mức tiết kiệm so với thực đơn thường.',
                            style: t.caption,
                          ),
                          onChanged: (v) => setState(() => budgetSaver = v),
                        ),
                      ),
                      Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: includeSnack,
                          activeThumbColor: c.primary,
                          title: Text('Bao gồm bữa phụ nhẹ', style: t.label),
                          onChanged: (v) => setState(() => includeSnack = v),
                        ),
                      ),
                      Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: syncToShopping,
                          activeThumbColor: c.primary,
                          title: Text('Tự động thêm nguyên liệu vào Đi chợ', style: t.label),
                          subtitle: Text(
                            'Khi bật, xác nhận lưu thực đơn tuần sẽ tự đồng bộ Danh sách đi chợ.',
                            style: t.caption,
                          ),
                          onChanged: (v) => setState(() => syncToShopping = v),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  smartCookPageRoute(
                                    context,
                                    FamilyPersonalizationScreen(
                                      state: widget.state,
                                      initialTabIndex: 1,
                                    ),
                                  ),
                                ),
                                icon: SmartCookSvgIcon('community', size: 16, color: c.primary),
                                label: Text(
                                  widget.state.familyMembers.isEmpty
                                      ? 'Thiết lập hồ sơ gia đình & dị ứng'
                                      : 'Quản lý ${widget.state.familyMembers.length} thành viên gia đình',
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: c.primary,
                                  side: BorderSide(color: c.primary.withValues(alpha: 0.4)),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                            if (widget.state.familyMembers.isNotEmpty &&
                                members != widget.state.familyMembers.length) ...[
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () => setState(
                                  () => members = widget.state.familyMembers.length,
                                ),
                                child: Text('Dùng ${widget.state.familyMembers.length} người'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecipePickerSheet extends StatefulWidget {
  const _RecipePickerSheet({
    required this.state,
    required this.dayLabel,
    required this.initialSlot,
  });

  final AppState state;
  final String dayLabel;
  final MealSlot initialSlot;

  @override
  State<_RecipePickerSheet> createState() => _RecipePickerSheetState();
}

class _RecipePickerSheetState extends State<_RecipePickerSheet> {
  late MealSlot selectedSlot;
  final TextEditingController searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    selectedSlot = widget.initialSlot;
  }

  @override
  void dispose() {
    searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final q = searchCtrl.text.trim().toLowerCase();
    final safeRecipes = widget.state.recipes.where((r) {
      if (widget.state.hasFamilyPersonalization &&
          widget.state.mealPlanApplyFamilyFilter &&
          !widget.state.recipeFitsFamily(r)) {
        return false;
      }
      if (q.isEmpty) return true;
      return r.name.toLowerCase().contains(q) || r.category.toLowerCase().contains(q);
    }).toList();
    final listHeight = (MediaQuery.sizeOf(context).height * 0.42).clamp(200.0, 380.0);

    return SmartCookGlassSheetContainer(
      level: LiquidGlassLevel.modal,
      maxHeightFactor: 0.84,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Thêm món cho ${widget.dayLabel}', style: t.h3),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                visualDensity: VisualDensity.compact,
                icon: const SmartCookSvgIcon('close', size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: MealSlot.values.map((slot) {
              final active = selectedSlot == slot;
              return ChoiceChip(
                label: Text(slot.label),
                selected: active,
                onSelected: (_) => setState(() => selectedSlot = slot),
                selectedColor: c.primary,
                backgroundColor: c.surface,
                side: BorderSide(color: active ? c.primary : c.divider),
                labelStyle: t.caption.copyWith(
                  color: active ? c.buttonPrimaryFg : c.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          SmartCookTextField(
            controller: searchCtrl,
            label: 'Tìm công thức trong thư viện',
            hint: 'Nhập tên món hoặc bữa...',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: listHeight,
            child: safeRecipes.isEmpty
                ? Center(
                    child: Text(
                      'Không tìm thấy công thức phù hợp bộ lọc hiện tại.',
                      style: t.caption,
                    ),
                  )
                : ListView.separated(
                    itemCount: safeRecipes.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final r = safeRecipes[idx];
                      return SmartCookCard(
                        onTap: () => Navigator.pop(context, (recipe: r, slot: selectedSlot)),
                        glassLevel: LiquidGlassLevel.premium,
                        backgroundColor: c.surface,
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            SmartCookFoodImage(
                              imagePath: r.imageUrl,
                              thumbnailPath: r.displayThumbnailUrl,
                              imageType: r.imageType,
                              verificationStatus: r.verificationStatus,
                              title: r.name,
                              width: 52,
                              height: 52,
                              borderRadius: 10,
                              compact: true,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.label,
                                  ),
                                  Text(
                                    '${r.minutes}p • ${r.difficulty} • ${formatPlannerVnd(r.cost)}',
                                    style: t.caption,
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.add_circle_rounded, color: c.primary, size: 22),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
