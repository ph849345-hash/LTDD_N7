import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/meal_planner.dart';
import '../models/app_models.dart';
import '../widgets/common.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';

String formatPlannerVnd(int amount) {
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

String formatShortDayMonth(DateTime d) {
  final dd = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  return '$dd/$mm';
}

/// Card tóm tắt Kế hoạch của gia đình (ngân sách, số thành viên, tiến trình thực tế).
class PlannerFamilyOverviewCard extends StatelessWidget {
  const PlannerFamilyOverviewCard({
    super.key,
    required this.plan,
    required this.weekMonday,
    required this.scope,
    required this.selectedDayIndex,
    required this.dayLabels,
    required this.targetWeeklyBudget,
    required this.targetDailyBudget,
    required this.members,
    required this.actualSpentShopping,
    required this.isLoading,
  });

  final MealPlanResult? plan;
  final DateTime weekMonday;
  final String scope;
  final int selectedDayIndex;
  final List<String> dayLabels;
  final int targetWeeklyBudget;
  final int targetDailyBudget;
  final int members;
  final int actualSpentShopping;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final weekSunday = weekMonday.add(const Duration(days: 6));
    final activeMembers = plan?.members ?? members;
    final estimatedTotal = plan?.totalCost ?? 0;
    final selectedDayCost = plan?.dayCost(selectedDayIndex) ?? 0;
    final plannedMeals = plan?.allMeals.length ?? 0;
    final plannedDays = plan?.plannedDayCount ?? 0;

    final dayOverBudget = scope == 'day' &&
        plan != null &&
        targetDailyBudget > 0 &&
        selectedDayCost > targetDailyBudget;
    final isAlert = dayOverBudget || (plan?.overBudget ?? false);
    final budgetRatio = plan == null
        ? 0.0
        : (scope == 'day' && targetDailyBudget > 0
            ? (selectedDayCost / targetDailyBudget).clamp(0.0, 1.0)
            : (targetWeeklyBudget > 0 ? (estimatedTotal / targetWeeklyBudget).clamp(0.0, 1.0) : 0.0));

    return SmartCookCard(
      backgroundColor: c.primarySoft,
      borderColor: isAlert ? c.error.withValues(alpha: 0.42) : c.primary.withValues(alpha: 0.25),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan?.label ?? 'Kế hoạch của gia đình',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.h3.copyWith(color: c.primaryDeep),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatShortDayMonth(weekMonday)} – ${formatShortDayMonth(weekSunday)}/${weekSunday.year} • $activeMembers người',
                      style: t.caption.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ScTag(
                scope == 'day' ? dayLabels[selectedDayIndex] : '7 ngày',
                color: c.primary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  plan != null
                      ? (scope == 'day' && targetDailyBudget > 0
                          ? '${dayLabels[selectedDayIndex]}: ${formatPlannerVnd(selectedDayCost)} / ${formatPlannerVnd(targetDailyBudget)}'
                          : 'Dự tính: ${formatPlannerVnd(estimatedTotal)} / ${formatPlannerVnd(targetWeeklyBudget)}')
                      : 'Ngân sách mục tiêu: ${formatPlannerVnd(targetWeeklyBudget)} • Chưa có lịch',
                  style: t.label.copyWith(
                    color: isAlert ? c.error : c.primary,
                    fontSize: 13.5,
                  ),
                ),
              ),
              Text(
                '$plannedMeals bữa ($plannedDays/7 ngày)',
                style: t.caption.copyWith(
                  color: c.primaryDeep,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (actualSpentShopping > 0) ...[
            const SizedBox(height: 3),
            Text(
              'Đã chi đi chợ thực tế: ${formatPlannerVnd(actualSpentShopping)}',
              style: t.caption.copyWith(color: c.success, fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: budgetRatio,
              minHeight: 7,
              backgroundColor: c.surface,
              color: isAlert ? c.error : c.primary,
            ),
          ),
          if (isLoading) ...[
            const SizedBox(height: 6),
            Text('Đang đồng bộ thực đơn tuần...', style: t.caption),
          ] else if (plan != null && plan!.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              plan!.notes.first,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.caption.copyWith(
                color: isAlert ? c.error : c.primaryDeep,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Khu vực Lịch thực đơn 7 ngày: chuyển tuần trước/sau, Theo tuần/Theo ngày, dải 7 ngày vuốt ngang mượt.
class PlannerWeekCalendarBar extends StatelessWidget {
  const PlannerWeekCalendarBar({
    super.key,
    required this.weekMonday,
    required this.selectedDayIndex,
    required this.scope,
    required this.dayLabels,
    required this.plan,
    required this.onSelectDay,
    required this.onChangeWeek,
    required this.onChangeScope,
    required this.onJumpToToday,
  });

  final DateTime weekMonday;
  final int selectedDayIndex;
  final String scope;
  final List<String> dayLabels;
  final MealPlanResult? plan;
  final ValueChanged<int> onSelectDay;
  final ValueChanged<int> onChangeWeek;
  final ValueChanged<String> onChangeScope;
  final VoidCallback onJumpToToday;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayMonday = today.subtract(Duration(days: today.weekday - DateTime.monday));
    final todayIdx = (today.weekday - 1).clamp(0, 6);
    final isAtToday = weekMonday.year == todayMonday.year &&
        weekMonday.month == todayMonday.month &&
        weekMonday.day == todayMonday.day &&
        selectedDayIndex == todayIdx;
    final sunday = weekMonday.add(const Duration(days: 6));
    final totalMeals = plan?.allMeals.length ?? 0;
    final plannedDays = plan?.plannedDayCount ?? 0;

    return SmartCookCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tháng ${weekMonday.month}/${weekMonday.year}',
                      style: t.h3.copyWith(fontSize: 16),
                    ),
                    Text(
                      '${formatShortDayMonth(weekMonday)} – ${formatShortDayMonth(sunday)}',
                      style: t.caption,
                    ),
                  ],
                ),
              ),
              if (!isAtToday) ...[
                InkWell(
                  onTap: onJumpToToday,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.primary.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      'Hôm nay',
                      style: t.caption.copyWith(
                        fontSize: 11.5,
                        color: c.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              _WeekStepButton(
                tooltip: 'Tuần trước',
                icon: Icons.chevron_left_rounded,
                onTap: () => onChangeWeek(-1),
              ),
              const SizedBox(width: 8),
              _WeekStepButton(
                tooltip: 'Tuần sau',
                icon: Icons.chevron_right_rounded,
                onTap: () => onChangeWeek(1),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _ScopePillToggle(
                scope: scope,
                onChangeScope: onChangeScope,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  totalMeals > 0
                      ? '$totalMeals bữa • $plannedDays/7 ngày'
                      : 'Chưa có thực đơn tuần',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(
                    color: c.primaryDeep,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SmartCookHorizontalStrip(
            key: const ValueKey('planner-day-chips'),
            height: 84,
            spacing: 8,
            selectedIndex: selectedDayIndex,
            itemCount: dayLabels.length,
            itemBuilder: (_, i) {
              final dayDate = weekMonday.add(Duration(days: i));
              final isSelected = selectedDayIndex == i;
              final isToday = dayDate.year == today.year &&
                  dayDate.month == today.month &&
                  dayDate.day == today.day;
              final mealsCount = (plan != null && i < plan!.days.length)
                  ? plan!.days[i].length
                  : 0;
              final isComplete = mealsCount >= 3;
              final isPartial = mealsCount > 0 && mealsCount < 3;

              return _CalendarDayTile(
                key: ValueKey('planner-day-tile-$i'),
                dayLabel: dayLabels[i],
                dateLabel: formatShortDayMonth(dayDate),
                isSelected: isSelected,
                isToday: isToday,
                mealsCount: mealsCount,
                statusColor: isComplete
                    ? (isSelected ? c.buttonPrimaryFg : c.primary)
                    : (isPartial
                        ? (isSelected ? c.buttonPrimaryFg : c.warning)
                        : (isSelected
                            ? c.buttonPrimaryFg.withValues(alpha: 0.45)
                            : c.divider)),
                onTap: () => onSelectDay(i),
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 14, color: c.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  totalMeals > 0
                      ? 'Tuần này: $totalMeals bữa • $plannedDays/7 ngày có thực đơn • ${7 - plannedDays} ngày trống'
                      : 'Chưa có thực đơn nào cho tuần này • Chọn ngày để thêm hoặc tạo bằng AI',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(color: c.textSecondary, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekStepButton extends StatelessWidget {
  const _WeekStepButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    return Tooltip(
      message: tooltip,
      child: LiquidGlassBox(
        level: LiquidGlassLevel.subtle,
        width: 32,
        height: 32,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Center(
          child: Icon(icon, size: 19, color: c.textPrimary),
        ),
      ),
    );
  }
}

class _ScopePillToggle extends StatelessWidget {
  const _ScopePillToggle({
    required this.scope,
    required this.onChangeScope,
  });

  final String scope;
  final ValueChanged<String> onChangeScope;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    Widget buildOption(String val, String label) {
      final active = scope == val;
      return InkWell(
        onTap: () => onChangeScope(val),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: active ? c.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: t.caption.copyWith(
              fontSize: 11.5,
              color: active ? c.buttonPrimaryFg : c.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.surfaceSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          buildOption('week', 'Theo tuần'),
          buildOption('day', 'Theo ngày'),
        ],
      ),
    );
  }
}

class _CalendarDayTile extends StatelessWidget {
  const _CalendarDayTile({
    super.key,
    required this.dayLabel,
    required this.dateLabel,
    required this.isSelected,
    required this.isToday,
    required this.mealsCount,
    required this.statusColor,
    required this.onTap,
  });

  final String dayLabel;
  final String dateLabel;
  final bool isSelected;
  final bool isToday;
  final int mealsCount;
  final Color statusColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final glassOn = context.scGlass.enabled;

    final bgColor = isSelected
        ? c.primary
        : (glassOn
            ? c.glassSpec(LiquidGlassLevel.subtle, nested: context.scGlassDepth > 0).baseTint
            : c.surfaceSecondary);
    final border = isSelected
        ? c.primary
        : (isToday ? c.primary.withValues(alpha: 0.7) : c.divider);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 66,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: isToday || isSelected ? 1.5 : 1),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      dayLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isSelected ? c.buttonPrimaryFg : c.textSecondary,
                      ),
                    ),
                  ),
                  if (isToday) ...[
                    const SizedBox(width: 3),
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected ? c.buttonPrimaryFg : c.primary,
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                dateLabel,
                style: t.label.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? c.buttonPrimaryFg : c.textPrimary,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (mealsCount == 0)
                    Container(
                      width: 14,
                      height: 3,
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    )
                  else ...[
                    for (int k = 0; k < mealsCount.clamp(1, 3); k++) ...[
                      if (k > 0) const SizedBox(width: 3),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: statusColor,
                        ),
                      ),
                    ],
                    if (mealsCount > 3) ...[
                      const SizedBox(width: 3),
                      Text(
                        '+',
                        style: t.caption.copyWith(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dòng thời gian (Timeline) bữa ăn trong ngày đang chọn (Sáng / Trưa / Tối / Bữa phụ tùy chọn).
class PlannerDayTimelineSection extends StatelessWidget {
  const PlannerDayTimelineSection({
    super.key,
    required this.dayIndex,
    required this.dayLabel,
    required this.dayDate,
    required this.dayMeals,
    required this.activeMembers,
    required this.onOpenRecipe,
    required this.onSwapMeal,
    required this.onRemoveMeal,
    required this.onAddDishToSlot,
    required this.onGenerateDayAi,
    this.onStartMealPrep,
  });

  final int dayIndex;
  final String dayLabel;
  final DateTime dayDate;
  final List<PlannedMeal> dayMeals;
  final int activeMembers;
  final ValueChanged<Recipe> onOpenRecipe;
  final void Function(int dayIndex, int flatIndex) onSwapMeal;
  final void Function(int dayIndex, int flatIndex) onRemoveMeal;
  final void Function(MealSlot slot) onAddDishToSlot;
  final VoidCallback onGenerateDayAi;
  final VoidCallback? onStartMealPrep;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final indexed = <int, List<({int flatIdx, PlannedMeal meal})>>{};
    for (var i = 0; i < dayMeals.length; i++) {
      final m = dayMeals[i];
      indexed.putIfAbsent(m.slot.index, () => []).add((flatIdx: i, meal: m));
    }

    if (dayMeals.isEmpty) {
      return SmartCookCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: c.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: SmartCookSvgIcon('calendar', size: 22, color: c.primary),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Ngày này chưa có thực đơn.',
              style: t.h3.copyWith(fontSize: 15.5),
            ),
            const SizedBox(height: 4),
            Text(
              '$dayLabel – ${formatShortDayMonth(dayDate)} chưa được sắp xếp bữa ăn. Bạn có thể tự chọn món hoặc để AI gợi ý.',
              textAlign: TextAlign.center,
              style: t.caption,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SmartCookButton(
                    label: 'Thêm món',
                    icon: 'plus',
                    secondary: true,
                    height: 44,
                    onPressed: () => onAddDishToSlot(MealSlot.lunch),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SmartCookButton(
                    label: 'Gợi ý món bằng AI',
                    icon: 'ai',
                    height: 44,
                    onPressed: onGenerateDayAi,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        if (onStartMealPrep != null && dayMeals.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Align(
              alignment: Alignment.centerRight,
              child: ActionChip(
                key: const ValueKey('planner-cook-full-meal-btn'),
                avatar: SmartCookSvgIcon('timer', size: 15, color: c.primary),
                label: Text(
                  'Nấu cả mâm (${dayMeals.map((e) => e.recipe.id).toSet().length} món)',
                  style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                ),
                backgroundColor: c.primarySoft,
                side: BorderSide(color: c.primary.withValues(alpha: 0.35)),
                onPressed: onStartMealPrep,
              ),
            ),
          ),
        ],
        for (int sIdx = 0; sIdx < MealSlot.values.length; sIdx++) ...[
          _TimelineSlotRow(
            slot: MealSlot.values[sIdx],
            entries: indexed[sIdx] ?? const [],
            activeMembers: activeMembers,
            isLast: sIdx == MealSlot.values.length - 1,
            onOpenRecipe: onOpenRecipe,
            onSwapMeal: (flatIdx) => onSwapMeal(dayIndex, flatIdx),
            onRemoveMeal: (flatIdx) => onRemoveMeal(dayIndex, flatIdx),
            onAddDish: () => onAddDishToSlot(MealSlot.values[sIdx]),
          ),
        ],
      ],
    );
  }
}

class _TimelineSlotRow extends StatelessWidget {
  const _TimelineSlotRow({
    required this.slot,
    required this.entries,
    required this.activeMembers,
    required this.isLast,
    required this.onOpenRecipe,
    required this.onSwapMeal,
    required this.onRemoveMeal,
    required this.onAddDish,
  });

  final MealSlot slot;
  final List<({int flatIdx, PlannedMeal meal})> entries;
  final int activeMembers;
  final bool isLast;
  final ValueChanged<Recipe> onOpenRecipe;
  final ValueChanged<int> onSwapMeal;
  final ValueChanged<int> onRemoveMeal;
  final VoidCallback onAddDish;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final hasMeals = entries.isNotEmpty;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 52,
            child: Column(
              children: [
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: hasMeals ? c.primary : c.surfaceSecondary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: hasMeals ? c.primary : c.divider),
                  ),
                  child: Text(
                    slot == MealSlot.breakfast
                        ? 'Sáng'
                        : (slot == MealSlot.lunch
                            ? 'Trưa'
                            : (slot == MealSlot.dinner ? 'Tối' : 'Phụ')),
                    style: t.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: hasMeals ? c.buttonPrimaryFg : c.textSecondary,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: c.divider,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!hasMeals)
                    LiquidGlassBox(
                      level: LiquidGlassLevel.subtle,
                      borderRadius: BorderRadius.circular(14),
                      onTap: onAddDish,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Icon(Icons.add_circle_outline_rounded, size: 17, color: c.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Thêm món cho ${slot.label}',
                              style: t.caption.copyWith(
                                color: c.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    for (int k = 0; k < entries.length; k++) ...[
                      if (k > 0) const SizedBox(height: 8),
                      _MealTimelineDishCard(
                        meal: entries[k].meal,
                        activeMembers: activeMembers,
                        onOpenRecipe: () => onOpenRecipe(entries[k].meal.recipe),
                        onSwap: () => onSwapMeal(entries[k].flatIdx),
                        onRemove: () => onRemoveMeal(entries[k].flatIdx),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: InkWell(
                        onTap: onAddDish,
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          child: Text(
                            '+ Thêm món khác',
                            style: t.caption.copyWith(
                              color: c.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MealTimelineDishCard extends StatelessWidget {
  const _MealTimelineDishCard({
    required this.meal,
    required this.activeMembers,
    required this.onOpenRecipe,
    required this.onSwap,
    required this.onRemove,
  });

  final PlannedMeal meal;
  final int activeMembers;
  final VoidCallback onOpenRecipe;
  final VoidCallback onSwap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final r = meal.recipe;
    final kcal = meal.estimatedCalories;

    return SmartCookCard(
      onTap: onOpenRecipe,
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ScTag(meal.slot.label),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: meal.aiGenerated
                                ? c.warning.withValues(alpha: 0.14)
                                : c.success.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            meal.aiGenerated ? 'AI gợi ý' : 'Đã xác thực',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: meal.aiGenerated ? c.warning : c.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.h3.copyWith(fontSize: 14.2),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        Text('${r.minutes}p', style: t.caption),
                        Text(
                          meal.cost > 0 ? formatPlannerVnd(meal.cost) : 'Chưa rõ giá',
                          style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                        ),
                        if (kcal != null && kcal > 0)
                          Text('${kcal.round()} kcal', style: t.caption),
                      ],
                    ),
                    if (meal.fridgeMatches.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Tủ lạnh có: ${meal.fridgeMatches.take(3).join(', ')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(color: c.success, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    onTap: onOpenRecipe,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Text(
                        'Xem công thức',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(
                          color: c.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Đổi món khác',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                padding: const EdgeInsets.all(6),
                onPressed: onSwap,
                icon: SmartCookSvgIcon('refresh', size: 17, color: c.primary),
              ),
              IconButton(
                tooltip: 'Xóa khỏi kế hoạch',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                padding: const EdgeInsets.all(6),
                onPressed: onRemove,
                icon: SmartCookSvgIcon('trash', size: 16, color: c.error),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
