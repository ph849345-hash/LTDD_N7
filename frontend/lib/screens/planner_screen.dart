import 'dart:async';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/meal_planner.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/sc_icon.dart';
import 'family_personalization_screen.dart';
import 'shopping_screen.dart';
import 'recipe_screen.dart';

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key, required this.state});
  final AppState state;

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  late final TextEditingController budget;
  late final TextEditingController dailyBudget;
  int members = 3;
  bool prioritizeFridge = true;
  bool applyFamilyFilter = true;
  bool syncToShopping = false;
  bool budgetSaver = false;
  bool ingredientsExpanded = false;
  String scope = 'week';
  String duration = '30 phút';
  int selectedDayIndex = 0;

  final daysOfWeek = ['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'CN'];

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
    widget.state.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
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

  String _formatQtyText(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  String _formatPlannerVnd(int amount) {
    final s = amount.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final posFromRight = s.length - i;
      buf.write(s[i]);
      if (posFromRight > 1 && posFromRight % 3 == 1) {
        buf.write('.');
      }
    }
    return '${amount < 0 ? '-' : ''}${buf.toString()} đ';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final mealPlan = widget.state.mealPlan;
    final dayMeals = (mealPlan != null && selectedDayIndex < mealPlan.days.length)
        ? mealPlan.days[selectedDayIndex]
        : const <PlannedMeal>[];
    final legacyPlan = widget.state.plannedRecipes;
    final activeMembers = mealPlan?.members ?? members;
    final totalBudget = widget.state.weeklyBudget;
    final estimatedTotal = mealPlan?.totalCost ?? 0;
    final parsedDailyBudget = int.tryParse(dailyBudget.text.trim()) ??
        widget.state.mealPlanDailyBudget ??
        (totalBudget ~/ 7);
    final selectedDayCost = mealPlan?.dayCost(selectedDayIndex) ?? 0;
    final dayOverBudget = scope == 'day' &&
        mealPlan != null &&
        parsedDailyBudget > 0 &&
        selectedDayCost > parsedDailyBudget;
    final isAlert = dayOverBudget || (mealPlan?.overBudget ?? false);
    final budgetRatio = scope == 'day' && parsedDailyBudget > 0 && mealPlan != null
        ? (selectedDayCost / parsedDailyBudget).clamp(0.0, 1.0)
        : (totalBudget > 0 ? (estimatedTotal / totalBudget).clamp(0.0, 1.0) : 0.0);

    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
            sliver: SliverToBoxAdapter(
              child: SmartCookHeader(
                title: 'Thực đơn tuần',
                subtitle: 'Cân đối khẩu phần và ngân sách gia đình',
                trailing: IconButton(
                  onPressed: () => Navigator.push(
                    context,
                    smartCookPageRoute(context, ShoppingScreen(state: widget.state)),
                  ),
                  icon: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: SmartCookSvgIcon('cart', size: 19, color: c.primary),
                  ),
                ),
              ),
            ),
          ),

          // Budget Overview Card
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
            sliver: SliverToBoxAdapter(
              child: SmartCookCard(
                backgroundColor: c.primarySoft,
                borderColor: c.primary.withValues(alpha: 0.25),
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Kế hoạch của gia đình',
                            style: t.h3.copyWith(color: c.primaryDeep),
                          ),
                        ),
                        ScTag(scope == 'day' ? daysOfWeek[selectedDayIndex] : '7 ngày'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      mealPlan != null
                          ? (scope == 'day' && parsedDailyBudget > 0
                              ? 'Ngày ${daysOfWeek[selectedDayIndex]}: ${_formatPlannerVnd(selectedDayCost)} / ngân sách ${_formatPlannerVnd(parsedDailyBudget)} • $activeMembers người'
                              : 'Ước tính tuần: ${_formatPlannerVnd(estimatedTotal)} / ${_formatPlannerVnd(totalBudget)} • $activeMembers người • ${mealPlan.distinctRecipeCount} món riêng')
                          : 'Ngân sách mục tiêu: ${_formatPlannerVnd(totalBudget)} • $members khẩu phần',
                      style: t.label.copyWith(
                        color: isAlert ? c.error : c.primary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: mealPlan != null ? budgetRatio : 0.68,
                        minHeight: 7,
                        backgroundColor: c.surface,
                        color: isAlert ? c.error : c.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      mealPlan != null && mealPlan.notes.isNotEmpty
                          ? mealPlan.notes.join(' ')
                          : 'Cân đối 3 bữa/ngày suốt 7 ngày, tự đổi món và tận dụng nguyên liệu tủ lạnh.',
                      style: t.caption.copyWith(
                        color: isAlert ? c.error : c.primaryDeep,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Day Selector
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                height: 42,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: daysOfWeek.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final selected = selectedDayIndex == i;
                    return ChoiceChip(
                      label: Text(daysOfWeek[i]),
                      selected: selected,
                      onSelected: (_) => setState(() => selectedDayIndex = i),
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
            ),
          ),

          const SliverPadding(padding: EdgeInsets.only(top: 16)),

          // Customization Card
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverToBoxAdapter(
              child: SmartCookCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tùy chỉnh gợi ý', style: t.h3),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Theo tuần')),
                            selected: scope == 'week',
                            onSelected: (_) => setState(() => scope = 'week'),
                            selectedColor: c.primary,
                            backgroundColor: c.surfaceSecondary,
                            side: BorderSide(color: scope == 'week' ? c.primary : c.divider),
                            labelStyle: t.caption.copyWith(
                              color: scope == 'week' ? c.buttonPrimaryFg : c.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Theo ngày')),
                            selected: scope == 'day',
                            onSelected: (_) => setState(() => scope = 'day'),
                            selectedColor: c.primary,
                            backgroundColor: c.surfaceSecondary,
                            side: BorderSide(color: scope == 'day' ? c.primary : c.divider),
                            labelStyle: t.caption.copyWith(
                              color: scope == 'day' ? c.buttonPrimaryFg : c.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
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
                    const SizedBox(height: 12),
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
                        value: syncToShopping,
                        activeThumbColor: c.primary,
                        title: Text('Tự động thêm nguyên liệu vào Đi chợ', style: t.label),
                        subtitle: Text(
                          'Chỉ bật khi bạn muốn đẩy toàn bộ nguyên liệu cả tuần vào Danh sách đi chợ.',
                          style: t.caption,
                        ),
                        onChanged: (v) => setState(() => syncToShopping = v),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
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
                    const SizedBox(height: 4),
                    SmartCookButton(
                      label: 'Tạo thực đơn thông minh AI',
                      icon: 'ai',
                      onPressed: () {
                        final rawText = scope == 'day' ? dailyBudget.text : budget.text;
                        final fallbackAmount = scope == 'day' ? 80000 : 500000;
                        final amount = int.tryParse(rawText.replaceAll(RegExp(r'[^0-9]'), '')) ?? fallbackAmount;
                        widget.state.generateMealPlan(
                          amount,
                          memberCount: members,
                          maxMinutes: _parseMaxMinutes(duration),
                          preferFridge: prioritizeFridge,
                          applyFamilyFilter: applyFamilyFilter,
                          syncShopping: syncToShopping,
                          budgetSaver: budgetSaver,
                          scope: scope,
                          selectedDayIndex: selectedDayIndex,
                        );
                        setState(() {});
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
                        final count = widget.state.mealPlan?.distinctRecipeCount ?? widget.state.plannedRecipes.length;
                        final messenger = ScaffoldMessenger.of(context);
                        messenger.clearSnackBars();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              scope == 'day'
                                  ? 'Đã cập nhật thực đơn ${daysOfWeek[selectedDayIndex]} cho $members người!'
                                  : 'Đã tạo thực đơn 7 ngày ($count món khác nhau) cho $members người!',
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Daily Meals
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
            sliver: SliverToBoxAdapter(
              child: SectionTitle(
                mealPlan != null
                    ? 'Bữa ăn ${daysOfWeek[selectedDayIndex]} • ${_formatPlannerVnd(selectedDayCost)}'
                    : 'Bữa ăn ${daysOfWeek[selectedDayIndex]}',
                trailing: 'Xem chợ',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ShoppingScreen(state: widget.state)),
                ),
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
                          'Ngân sách ${_formatPlannerVnd(parsedDailyBudget)} cho ${daysOfWeek[selectedDayIndex]} chưa đủ cho 3 bữa (${_formatPlannerVnd(selectedDayCost)}, vượt ${_formatPlannerVnd(selectedDayCost - parsedDailyBudget)}). Hệ thống đã ưu tiên các món rẻ nhất hiện có trong kho.',
                          style: t.caption.copyWith(
                            color: c.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          if (dayMeals.isEmpty && legacyPlan.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: 22),
              sliver: SliverToBoxAdapter(
                child: SmartCookEmptyState(
                  title: 'Chưa có thực đơn',
                  description: 'Chọn ngân sách, số người và bấm "Tạo thực đơn thông minh AI" để xem thực đơn từng ngày trong tuần.',
                  icon: 'calendar',
                ),
              ),
            )
          else if (dayMeals.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
              sliver: SliverList.separated(
                itemCount: dayMeals.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final meal = dayMeals[i];
                  final r = meal.recipe;
                  return SmartCookCard(
                    onTap: () => Navigator.push(
                      context,
                      smartCookPageRoute(
                        context,
                        RecipeDetailScreen(state: widget.state, recipe: r),
                      ),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        SmartCookFoodImage(
                          imagePath: r.imageUrl,
                          title: r.name,
                          width: 74,
                          height: 70,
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
                                  ScTag(meal.slot.label),
                                  const SizedBox(width: 6),
                                  Text('${r.minutes}p', style: t.caption),
                                  const Spacer(),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(r.name, style: t.h3.copyWith(fontSize: 14.5)),
                              const SizedBox(height: 3),
                              Text(
                                'Dự tính: ${_formatPlannerVnd(meal.cost)} • $activeMembers người',
                                style: t.caption.copyWith(color: c.primary),
                              ),
                              if (meal.fridgeMatches.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  'Tủ lạnh có: ${meal.fridgeMatches.join(', ')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.caption.copyWith(color: c.success),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Đổi món khác',
                          onPressed: () {
                            final changed = widget.state.swapPlannedMeal(selectedDayIndex, i);
                            if (changed) {
                              setState(() {});
                            }
                          },
                          icon: SmartCookSvgIcon('refresh', size: 18, color: c.primary),
                        ),
                        SmartCookSvgIcon('chevron', size: 18, color: c.textSecondary),
                      ],
                    ),
                  );
                },
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
              sliver: SliverList.separated(
                itemCount: legacyPlan.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final mealLabel = ['Bữa sáng', 'Bữa trưa', 'Bữa tối'][i % 3];
                  final r = legacyPlan[i];
                  return SmartCookCard(
                    onTap: () => Navigator.push(
                      context,
                      smartCookPageRoute(
                        context,
                        RecipeDetailScreen(state: widget.state, recipe: r),
                      ),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        SmartCookFoodImage(
                          imagePath: r.imageUrl,
                          title: r.name,
                          width: 74,
                          height: 70,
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
                              const SizedBox(height: 5),
                              Text(r.name, style: t.h3.copyWith(fontSize: 14.5)),
                              const SizedBox(height: 3),
                              Text(
                                'Dự tính: ${r.costForServings(members)} đ • $members người',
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

          if (mealPlan != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
              sliver: SliverToBoxAdapter(
                child: Builder(
                  builder: (context) {
                    final allIngs = MealPlanner.aggregatedIngredients(
                      mealPlan,
                      widget.state.fridgeItems,
                      dayIndex: scope == 'day' ? selectedDayIndex : null,
                    );
                    final missingCount = allIngs.where((e) => !e.inFridge).length;
                    return SmartCookCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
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
                                Icon(
                                  ingredientsExpanded ? Icons.expand_less : Icons.expand_more,
                                  color: c.textSecondary,
                                ),
                              ],
                            ),
                          ),
                          if (ingredientsExpanded) ...[
                            const SizedBox(height: 10),
                            const Divider(height: 1),
                            const SizedBox(height: 8),
                            if (allIngs.isEmpty)
                              Text('Chưa có nguyên liệu nào.', style: t.caption)
                            else
                              ...allIngs.map(
                                (ing) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${ing.name} (${_formatQtyText(ing.amount)} ${ing.unit})',
                                          style: t.bodySmall.copyWith(color: c.textPrimary),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: ing.inFridge
                                              ? c.success.withValues(alpha: 0.14)
                                              : c.primarySoft,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          ing.inFridge ? 'Có sẵn' : 'Cần mua',
                                          style: t.caption.copyWith(
                                            color: ing.inFridge ? c.success : c.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 30),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  if (mealPlan != null) ...[
                    SmartCookButton(
                      label: 'Tạo danh sách đi chợ từ thực đơn',
                      icon: 'plus',
                      onPressed: () async {
                        final added = await widget.state.addMealPlanToShopping(
                          dayIndex: scope == 'day' ? selectedDayIndex : null,
                        );
                        if (!context.mounted) return;
                        final messenger = ScaffoldMessenger.of(context);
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
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  smartCookPageRoute(context, ShoppingScreen(state: widget.state)),
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  SmartCookButton(
                    label: 'Mở danh sách đi chợ từ thực đơn này',
                    icon: 'cart',
                    secondary: true,
                    onPressed: () => Navigator.push(
                      context,
                      smartCookPageRoute(context, ShoppingScreen(state: widget.state)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
