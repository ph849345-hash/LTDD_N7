import 'dart:async';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/meal_planner.dart';
import '../models/app_models.dart';
import '../services/kitchen_platform_service.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';

class MealPrepTimelineScreen extends StatefulWidget {
  const MealPrepTimelineScreen({
    super.key,
    required this.state,
    this.initialDishes = const [],
    this.mealTitle,
    this.servings = 2,
  });

  final AppState state;
  final List<Recipe> initialDishes;
  final String? mealTitle;
  final int servings;

  @override
  State<MealPrepTimelineScreen> createState() => _MealPrepTimelineScreenState();
}

class _MealPrepTimelineScreenState extends State<MealPrepTimelineScreen> {
  final Set<String> _selectedIds = {};
  final Set<int> _doneSteps = {};
  bool _loading = false;
  bool _reverseMode = true;
  TimeOfDay _targetServeTime = const TimeOfDay(hour: 18, minute: 30);
  Map<String, dynamic>? _timeline;

  Timer? _activeTimer;
  int _timerSecondsLeft = 0;
  String? _activeTimerLabel;

  String _formatClock(TimeOfDay tod) =>
      '${tod.hour.toString().padLeft(2, '0')}:${tod.minute.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    widget.state.cookingTimersTick.addListener(_onGlobalTick);
    for (final r in widget.initialDishes) {
      _selectedIds.add(r.id);
    }
    if (_selectedIds.isEmpty) {
      // Nếu mở trực tiếp từ lối tắt Home, tự nạp các món trong Thực đơn hôm nay hoặc 3 món tiêu biểu
      final plan = widget.state.mealPlan;
      if (plan != null) {
        final todayIdx = (DateTime.now().weekday - DateTime.monday).clamp(0, 6);
        final todayMeals = (todayIdx < plan.days.length)
            ? plan.days[todayIdx]
            : const <PlannedMeal>[];
        for (final m in todayMeals.take(4)) {
          _selectedIds.add(m.recipe.id);
        }
      }
      if (_selectedIds.isEmpty) {
        for (final r in widget.state.recipes.take(2)) {
          _selectedIds.add(r.id);
        }
      }
    }
    smartCookKitchenPlatform.setKeepScreenOn(true);
    _generateTimeline();
  }

  void _onGlobalTick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _activeTimer?.cancel();
    widget.state.cookingTimersTick.removeListener(_onGlobalTick);
    smartCookKitchenPlatform.setKeepScreenOn(false);
    super.dispose();
  }

  Future<void> _pickTargetServeTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _targetServeTime,
    );
    if (picked != null && mounted) {
      setState(() {
        _reverseMode = true;
        _targetServeTime = picked;
      });
      await _generateTimeline();
    }
  }

  Future<void> _generateTimeline() async {
    if (_selectedIds.isEmpty) {
      setState(() => _timeline = null);
      return;
    }
    setState(() {
      _loading = true;
      _doneSteps.clear();
    });

    final targetStr = _reverseMode ? _formatClock(_targetServeTime) : null;

    if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
      try {
        final data = await widget.state.kitchenApi.buildMealPrepTimeline(
          recipeIds: _selectedIds.toList(),
          servings: widget.servings,
          targetServeTime: targetStr,
        );
        if (mounted) {
          setState(() => _timeline = data);
          setState(() => _loading = false);
          return;
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _timeline = _buildLocalTimeline(targetStr);
        _loading = false;
      });
    }
  }

  Map<String, dynamic> _buildLocalTimeline([String? targetServeClock]) {
    final dishes = widget.state.recipes.where((r) => _selectedIds.contains(r.id)).toList();
    final prep = <Map<String, dynamic>>[];
    final slow = <Map<String, dynamic>>[];
    final fast = <Map<String, dynamic>>[];
    final finish = <Map<String, dynamic>>[];

    for (final d in dishes) {
      for (int i = 0; i < d.steps.length; i++) {
        final text = d.steps[i];
        final lower = text.toLowerCase();
        final match = RegExp(r'(\d+)\s*phút').firstMatch(lower);
        final mins = match != null ? (int.tryParse(match.group(1)!) ?? 5) : 5;
        final isSlow = mins >= 12 ||
            lower.contains('hầm') ||
            lower.contains('kho') ||
            lower.contains('ninh') ||
            lower.contains('ướp');

        if (i == 0 || lower.contains('rửa') || lower.contains('sơ chế') || lower.contains('cắt') || lower.contains('ướp')) {
          prep.add({
            'recipeId': d.id,
            'dishName': d.name,
            'phaseTitle': 'Sơ chế & Chuẩn bị',
            'station': 'Bàn sơ chế',
            'instruction': text,
            'durationMinutes': mins.clamp(3, 15),
            'isPassiveTimer': isSlow && lower.contains('ướp'),
          });
        } else if (i == d.steps.length - 1) {
          finish.add({
            'recipeId': d.id,
            'dishName': d.name,
            'phaseTitle': 'Hoàn thiện & Lên mâm',
            'station': 'Ra mâm nóng',
            'instruction': text,
            'durationMinutes': mins.clamp(2, 8),
            'isPassiveTimer': false,
          });
        } else if (isSlow) {
          slow.add({
            'recipeId': d.id,
            'dishName': d.name,
            'phaseTitle': 'Nấu nền / Hầm / Nướng trước',
            'station': 'Bếp 1 • Hầm/Kho',
            'instruction': text,
            'durationMinutes': mins.clamp(10, 45),
            'isPassiveTimer': true,
          });
        } else {
          fast.add({
            'recipeId': d.id,
            'dishName': d.name,
            'phaseTitle': 'Chế biến nhanh trên bếp',
            'station': 'Bếp 2 • Xào/Canh',
            'instruction': text,
            'durationMinutes': mins.clamp(3, 15),
            'isPassiveTimer': false,
          });
        }
      }
    }

    final combined = [...prep, ...slow, ...fast, ...finish];
    int cursor = 0;
    int seqTotal = 0;
    int maxEnd = 0;
    for (int i = 0; i < combined.length; i++) {
      final step = combined[i];
      final dur = step['durationMinutes'] as int;
      final passive = step['isPassiveTimer'] == true;
      seqTotal += dur;
      step['index'] = i;
      step['startMinute'] = cursor;
      if (cursor + dur > maxEnd) maxEnd = cursor + dur;
      cursor += passive ? (dur ~/ 3).clamp(2, dur) : dur;
    }
    final totalParallel = cursor > maxEnd ? cursor : maxEnd;

    String? startClockStr;
    if (targetServeClock != null && targetServeClock.contains(':')) {
      final parts = targetServeClock.split(':');
      final hh = int.tryParse(parts[0]) ?? 18;
      final mm = int.tryParse(parts[1]) ?? 30;
      final serveTotalMins = hh * 60 + mm;
      int startTotalMins = serveTotalMins - totalParallel;
      while (startTotalMins < 0) {
        startTotalMins += 24 * 60;
      }
      String fmtMin(int absMin) {
        final m = absMin % (24 * 60);
        return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
      }

      startClockStr = fmtMin(startTotalMins);
      for (final step in combined) {
        final s = step['startMinute'] as int;
        final dur = step['durationMinutes'] as int;
        final e = (s + dur) > totalParallel ? totalParallel : (s + dur);
        step['startClock'] = fmtMin(startTotalMins + s);
        step['endClock'] = fmtMin(startTotalMins + e);
        step['minutesBeforeServe'] = (totalParallel - s).clamp(0, totalParallel);
      }
    }

    return {
      'totalMinutes': totalParallel,
      'sequentialMinutes': seqTotal,
      'savedMinutes': (seqTotal - totalParallel).clamp(0, 999),
      if (targetServeClock != null) 'targetServeTime': targetServeClock,
      if (startClockStr != null) 'recommendedStartClock': startClockStr,
      'steps': combined,
      'tips': [
        if (startClockStr != null && targetServeClock != null)
          'Chế độ tính ngược: hãy vào bếp lúc $startClockStr để cả ${dishes.length} món chín nóng cùng lúc đúng $targetServeClock.',
        'Sơ chế toàn bộ rau củ trước khi xử lý thịt/cá để giữ thớt sạch.',
        'Các bước hầm/kho/ướp đưa lên trước kèm hẹn giờ để làm món khác song song.',
      ],
    };
  }

  void _startStepTimer(String label, int minutes, {String? recipeId}) {
    final recipe = recipeId != null
        ? widget.state.recipes.cast<Recipe?>().firstWhere(
              (r) => r?.id == recipeId,
              orElse: () => null,
            )
        : null;
    widget.state.startCookingTimer(
      id: 'timeline-$label-${DateTime.now().millisecondsSinceEpoch}',
      recipe: recipe,
      label: label,
      totalSeconds: minutes * 60,
    );
    setState(() {
      _activeTimerLabel = label;
      _timerSecondsLeft = minutes * 60;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã bật hẹn giờ "$label" (${minutes}p) trên thanh nổi!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final steps = (_timeline?['steps'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final totalMins = (_timeline?['totalMinutes'] as num?)?.toInt() ?? 0;
    final savedMins = (_timeline?['savedMinutes'] as num?)?.toInt() ?? 0;
    final tips = (_timeline?['tips'] as List<dynamic>? ?? []).map((e) => e.toString()).toList();
    final candidateDishes = widget.state.recipes.take(10).toList();

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: Text(widget.mealTitle ?? 'Nấu cả mâm cơm (${_selectedIds.length} món)'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
        children: [
          const SectionTitle('Chọn các món trong mâm'),
          const SizedBox(height: 8),
          SmartCookHorizontalStrip.children(
            height: 42,
            spacing: 8,
            children: candidateDishes.map((r) {
              final selected = _selectedIds.contains(r.id);
              return Center(
                child: SmartCookGlassChip(
                  label: r.name,
                  selected: selected,
                  onTap: () {
                    setState(() {
                      if (selected && _selectedIds.length > 1) {
                        _selectedIds.remove(r.id);
                      } else if (!selected && _selectedIds.length < 5) {
                        _selectedIds.add(r.id);
                      }
                    });
                    _generateTimeline();
                  },
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          // Chế độ Điều phối giờ ra món ngược (Reverse Cooking Timeline)
          LiquidGlassBox(
            key: const ValueKey('reverse-timeline-controls'),
            level: LiquidGlassLevel.subtle,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Điều phối giờ ra món ngược', style: t.label),
                          Text(
                            _reverseMode
                                ? 'Mục tiêu: Dọn mâm nóng lúc ${_formatClock(_targetServeTime)}'
                                : 'Đang tính xuôi từ phút 00',
                            style: t.caption.copyWith(color: _reverseMode ? c.primary : c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      key: const ValueKey('reverse-timeline-switch'),
                      value: _reverseMode,
                      onChanged: (v) {
                        setState(() => _reverseMode = v);
                        _generateTimeline();
                      },
                    ),
                  ],
                ),
                if (_reverseMode) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final preset in const [
                        TimeOfDay(hour: 11, minute: 30),
                        TimeOfDay(hour: 12, minute: 0),
                        TimeOfDay(hour: 18, minute: 30),
                        TimeOfDay(hour: 19, minute: 30),
                      ])
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(_formatClock(preset), style: t.caption),
                          selected: _targetServeTime.hour == preset.hour &&
                              _targetServeTime.minute == preset.minute,
                          onSelected: (_) {
                            setState(() => _targetServeTime = preset);
                            _generateTimeline();
                          },
                        ),
                      ActionChip(
                        key: const ValueKey('reverse-pick-time-btn'),
                        visualDensity: VisualDensity.compact,
                        label: Text('Chọn giờ khác', style: t.caption.copyWith(color: c.primary)),
                        onPressed: _pickTargetServeTime,
                      ),
                    ],
                  ),
                ],
                if (_timeline?['recommendedStartClock'] != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '⏰ Bắt đầu vào bếp lúc ${_timeline!['recommendedStartClock']} để cả mâm chín nóng cùng lúc đúng ${_timeline!['targetServeTime']}',
                      style: t.caption.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          LiquidGlassBox(
            level: LiquidGlassLevel.standard,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SmartCookSvgIcon('timer', size: 20, color: c.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tổng thời gian ước tính: $totalMins phút',
                        style: t.h3,
                      ),
                    ),
                    if (savedMins > 0)
                      ScTag(
                        'Tiết kiệm ${savedMins}p',
                        color: c.success.withValues(alpha: 0.16),
                        textColor: c.success,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Hoàn thành ${_doneSteps.length}/${steps.length} bước • Gối đầu các món kho/hầm với xào/luộc.',
                  style: t.caption,
                ),
                if (_activeTimerLabel != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: c.primaryDeep,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const SmartCookSvgIcon('timer', size: 16, color: Colors.white),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _activeTimerLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${(_timerSecondsLeft ~/ 60).toString().padLeft(2, '0')}:${(_timerSecondsLeft % 60).toString().padLeft(2, '0')}',
                          style: t.label.copyWith(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (tips.isNotEmpty) ...[
            const SizedBox(height: 12),
            SmartCookCard(
              backgroundColor: c.primarySoft,
              borderColor: c.primary.withValues(alpha: 0.35),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: tips
                    .map(
                      (tip) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $tip', style: t.caption.copyWith(color: c.primaryDeep)),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else
            ...steps.asMap().entries.map((entry) {
              final idx = entry.key;
              final step = entry.value;
              final done = _doneSteps.contains(idx);
              final dishName = (step['dishName'] ?? '').toString();
              final phase = (step['phaseTitle'] ?? '').toString();
              final dur = (step['durationMinutes'] as num?)?.toInt() ?? 5;
              final startMin = (step['startMinute'] as num?)?.toInt() ?? 0;
              final startClock = step['startClock']?.toString();
              final endClock = step['endClock']?.toString();
              final station = step['station']?.toString();
              final timeLabel = (startClock != null && endClock != null)
                  ? '$startClock–$endClock'
                  : '${startMin}p';

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SmartCookCard(
                  onTap: () => setState(() {
                    if (done) {
                      _doneSteps.remove(idx);
                    } else {
                      _doneSteps.add(idx);
                    }
                  }),
                  backgroundColor: done ? c.success.withValues(alpha: 0.08) : null,
                  borderColor: done ? c.success.withValues(alpha: 0.4) : null,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: done,
                        activeColor: c.success,
                        onChanged: (_) => setState(() {
                          if (done) {
                            _doneSteps.remove(idx);
                          } else {
                            _doneSteps.add(idx);
                          }
                        }),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                ScTag('$timeLabel • $dishName'),
                                if (station != null && station.isNotEmpty)
                                  ScTag(station, color: c.primarySoft, textColor: c.primaryDeep),
                                ScTag(phase, color: c.surfaceSecondary, textColor: c.textSecondary),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              (step['instruction'] ?? '').toString(),
                              style: t.bodySmall.copyWith(
                                decoration: done ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _startStepTimer(
                          '$dishName (${dur}p)',
                          dur,
                          recipeId: step['recipeId']?.toString(),
                        ),
                        child: Text('${dur}p ▶', style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
