import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../core/app_theme.dart';
import '../models/nutrition_models.dart';
import '../services/nutrition_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';

/// Màn hình Nhật ký dinh dưỡng theo ngày: tổng calo/macro so với mục tiêu cá nhân,
/// phân nhóm 4 bữa (Sáng/Trưa/Tối/Phụ), thêm thực phẩm thủ công từ kho USDA và xóa bản ghi.
class FoodDiaryScreen extends StatefulWidget {
  const FoodDiaryScreen({
    super.key,
    required this.state,
    this.nutritionApi,
    this.initialDate,
  });

  final AppState state;
  final NutritionApi? nutritionApi;
  final DateTime? initialDate;

  @override
  State<FoodDiaryScreen> createState() => _FoodDiaryScreenState();
}

class _FoodDiaryScreenState extends State<FoodDiaryScreen> {
  late final NutritionApi _api;
  late DateTime _selectedDate;
  bool _loading = true;
  String? _error;
  DailyFoodDiary? _diary;

  @override
  void initState() {
    super.initState();
    _api = widget.nutritionApi ?? NutritionApi(widget.state.api);
    final init = widget.initialDate ?? DateTime.now();
    _selectedDate = DateTime(init.year, init.month, init.day);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _api.getDailyDiary(date: _selectedDate);
      if (!mounted) return;
      setState(() {
        _diary = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _deleteEntry(FoodDiaryEntry entry) async {
    try {
      await _api.deleteDiaryEntry(entry.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xóa "${entry.dishName}" khỏi nhật ký.')),
      );
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openAddManualFoodSheet() async {
    final searchCtrl = TextEditingController();
    final gramsCtrl = TextEditingController(text: '100');
    List<NutritionFoodItem> foods = await _api.searchFoods('', limit: 25);
    NutritionFoodItem? selectedFood = foods.isNotEmpty ? foods.first : null;
    String mealType = _defaultMealForNow();
    bool busy = false;
    if (!mounted) {
      searchCtrl.dispose();
      gramsCtrl.dispose();
      return;
    }

    final saved = await SmartCookBottomSheet.show<bool>(
      context: context,
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final grams = double.tryParse(gramsCtrl.text.replaceAll(',', '.')) ?? 100;
            final safeGrams = grams > 0 ? grams : 100.0;
            final preview = selectedFood?.per100g.scale(safeGrams / 100.0);
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
              child: Container(
                height: MediaQuery.sizeOf(ctx).height * 0.80,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(color: c.divider, borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('Thêm thực phẩm vào Nhật ký', style: t.h3),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: const [
                        ('sang', 'Bữa sáng'),
                        ('trua', 'Bữa trưa'),
                        ('toi', 'Bữa tối'),
                        ('phu', 'Bữa phụ'),
                      ].map((pair) {
                        final active = mealType == pair.$1;
                        return ChoiceChip(
                          label: Text(
                            pair.$2,
                            style: t.caption.copyWith(
                              color: active ? c.buttonPrimaryFg : c.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: active,
                          selectedColor: c.primary,
                          checkmarkColor: c.buttonPrimaryFg,
                          onSelected: (_) => setSheet(() => mealType = pair.$1),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: SmartCookTextField(
                            controller: searchCtrl,
                            label: 'Tìm thực phẩm (USDA)',
                            hint: 'VD: Cơm trắng, Thịt bò, Chuối...',
                          ),
                        ),
                        const SizedBox(width: 8),
                        SmartCookButton(
                          label: 'Tìm',
                          expand: false,
                          height: 46,
                          onPressed: () async {
                            final found = await _api.searchFoods(searchCtrl.text.trim(), limit: 25);
                            setSheet(() {
                              foods = found;
                              if (found.isNotEmpty) selectedFood = found.first;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.separated(
                        itemCount: foods.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (_, idx) {
                          final f = foods[idx];
                          final picked = selectedFood?.id == f.id;
                          return SmartCookCard(
                            onTap: () => setSheet(() => selectedFood = f),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            backgroundColor: picked ? c.primarySoft : c.background,
                            borderColor: picked ? c.primary : c.divider,
                            borderRadius: SmartCookRadius.md,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(f.nameVi, style: t.label.copyWith(fontSize: 13)),
                                      Text(
                                        '${f.cookingStateLabel} • ${f.per100g.calories.round()} kcal/100g • Đ ${f.per100g.protein}g • C ${f.per100g.carb}g • B ${f.per100g.fat}g',
                                        style: t.caption,
                                      ),
                                    ],
                                  ),
                                ),
                                if (picked) SmartCookSvgIcon('check', size: 16, color: c.primary),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (selectedFood != null && preview != null) ...[
                      Row(
                        children: [
                          SizedBox(
                            width: 130,
                            child: SmartCookTextField(
                              controller: gramsCtrl,
                              label: 'Khối lượng (g)',
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setSheet(() {}),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SmartCookCard(
                              padding: const EdgeInsets.all(10),
                              backgroundColor: c.primarySoft,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${preview.calories.round()} kcal',
                                    style: t.h3.copyWith(color: c.isDark ? c.primary : c.primaryDeep),
                                  ),
                                  Text(
                                    'Đ ${preview.protein}g • C ${preview.carb}g • B ${preview.fat}g',
                                    style: t.caption,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                    SmartCookButton(
                      label: busy ? 'Đang lưu...' : 'Lưu vào Nhật ký',
                      icon: 'check',
                      onPressed: (busy || selectedFood == null || preview == null)
                          ? null
                          : () async {
                              setSheet(() => busy = true);
                              try {
                                await _api.addManualDiaryEntry(
                                  mealDate: _selectedDate,
                                  mealType: mealType,
                                  dishName: selectedFood!.nameVi,
                                  servingMultiplier: 1.0,
                                  weightGrams: safeGrams,
                                  nutrition: preview,
                                );
                                if (ctx.mounted) Navigator.pop(ctx, true);
                              } catch (e) {
                                setSheet(() => busy = false);
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                                  );
                                }
                              }
                            },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    searchCtrl.dispose();
    gramsCtrl.dispose();
    if (saved == true && mounted) _load();
  }

  static String _defaultMealForNow() {
    final h = DateTime.now().hour;
    if (h < 10) return 'sang';
    if (h < 14) return 'trua';
    if (h < 21) return 'toi';
    return 'phu';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final dateText = DateFormat('dd/MM/yyyy').format(_selectedDate);

    return DecorativeScaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Nhật ký dinh dưỡng', style: t.h3),
        actions: [
          IconButton(
            tooltip: 'Thêm thực phẩm thủ công',
            onPressed: _openAddManualFoodSheet,
            icon: SmartCookSvgIcon('plus', size: 20, color: c.primary),
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, style: t.bodyMedium, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        SmartCookButton(label: 'Thử lại', onPressed: _load),
                      ],
                    ),
                  ),
                )
              : _buildContent(context, dateText),
    );
  }

  Widget _buildContent(BuildContext context, String dateText) {
    final c = context.scColors;
    final t = context.scText;
    final diary = _diary!;
    final tot = diary.totals;
    final goal = diary.goal;
    final calRatio = goal.dailyCalories > 0 ? (tot.calories / goal.dailyCalories).clamp(0.0, 1.5) : 0.0;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // Thanh chuyển ngày
          SmartCookCard(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            borderRadius: SmartCookRadius.pill,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () {
                    setState(() => _selectedDate = _selectedDate.subtract(const Duration(days: 1)));
                    _load();
                  },
                  icon: SmartCookSvgIcon('chevron-left', size: 18, color: c.textPrimary),
                ),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _selectedDate,
                      firstDate: DateTime.now().subtract(const Duration(days: 365)),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null && mounted) {
                      setState(() => _selectedDate = DateTime(picked.year, picked.month, picked.day));
                      _load();
                    }
                  },
                  child: Row(
                    children: [
                      SmartCookSvgIcon('calendar', size: 16, color: c.primary),
                      const SizedBox(width: 6),
                      Text(dateText, style: t.label),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _selectedDate.isBefore(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day))
                      ? () {
                          setState(() => _selectedDate = _selectedDate.add(const Duration(days: 1)));
                          _load();
                        }
                      : null,
                  icon: SmartCookSvgIcon('chevron-right', size: 18, color: c.textPrimary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Tổng dinh dưỡng trong ngày & thanh tiến trình mục tiêu
          SmartCookCard(
            padding: const EdgeInsets.all(16),
            borderRadius: SmartCookRadius.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Năng lượng đã nạp', style: t.caption),
                          const SizedBox(height: 2),
                          Text(
                            '${tot.calories.round()} / ${goal.dailyCalories} kcal',
                            style: t.h2.copyWith(color: c.primary),
                          ),
                        ],
                      ),
                    ),
                    ScTag(
                      '${(calRatio * 100).round()}%',
                      color: calRatio > 1.1 ? c.warning.withValues(alpha: 0.18) : c.primarySoft,
                      textColor: calRatio > 1.1 ? c.warning : (c.isDark ? c.primary : c.primaryDeep),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: calRatio.clamp(0.0, 1.0),
                    minHeight: 10,
                    backgroundColor: c.surfaceSecondary,
                    color: calRatio > 1.1 ? c.warning : c.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _MacroProgressTile(label: 'Protein', value: tot.protein, target: goal.proteinG, unit: 'g', color: c.primary),
                    const SizedBox(width: 8),
                    _MacroProgressTile(label: 'Carb', value: tot.carb, target: goal.carbG, unit: 'g', color: c.accent),
                    const SizedBox(width: 8),
                    _MacroProgressTile(label: 'Chất béo', value: tot.fat, target: goal.fatG, unit: 'g', color: c.warning),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Chất xơ: ${tot.fiber}g / ${goal.fiberG.round()}g  •  Đường: ${tot.sugar}g / ${goal.maxSugarG.round()}g  •  Natri: ${tot.sodiumMg.round()} / ${goal.maxSodiumMg} mg',
                  style: t.caption.copyWith(color: c.textSecondary),
                ),
                if (goal.guidanceNote.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(goal.guidanceNote, style: t.caption.copyWith(color: c.textSecondary)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Danh sách món ăn theo 4 bữa
          ...const [
            ('sang', 'Bữa sáng'),
            ('trua', 'Bữa trưa'),
            ('toi', 'Bữa tối'),
            ('phu', 'Bữa phụ'),
          ].map((pair) {
            final mealItems = diary.entries.where((e) => e.mealType == pair.$1).toList();
            final mealKcal = mealItems.fold<double>(0, (s, e) => s + e.nutrition.calories);
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SmartCookCard(
                padding: const EdgeInsets.all(14),
                borderRadius: SmartCookRadius.md,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(pair.$2, style: t.label),
                        Text(
                          '${mealKcal.round()} kcal',
                          style: t.label.copyWith(color: c.primary),
                        ),
                      ],
                    ),
                    if (mealItems.isEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Chưa ghi nhận món ăn nào.', style: t.caption),
                    ] else ...[
                      const SizedBox(height: 8),
                      ...mealItems.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(entry.dishName, style: t.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                                    Text(
                                      '${entry.servingMultiplier} khẩu phần${entry.weightGrams != null ? ' • ${entry.weightGrams!.round()}g' : ''} • ${entry.nutrition.calories.round()} kcal (Đ ${entry.nutrition.protein}g • C ${entry.nutrition.carb}g • B ${entry.nutrition.fat}g)',
                                      style: t.caption,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Xóa khỏi nhật ký',
                                onPressed: () => _deleteEntry(entry),
                                icon: SmartCookSvgIcon('trash', size: 16, color: c.error),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),

          SmartCookButton(
            label: 'Thêm thực phẩm thủ công (USDA)',
            icon: 'plus',
            secondary: true,
            onPressed: _openAddManualFoodSheet,
          ),
        ],
      ),
    );
  }
}

class _MacroProgressTile extends StatelessWidget {
  const _MacroProgressTile({
    required this.label,
    required this.value,
    required this.target,
    required this.unit,
    required this.color,
  });

  final String label;
  final double value;
  final double target;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final pct = target > 0 ? (value / target).clamp(0.0, 1.0) : 0.0;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c.surfaceSecondary,
          borderRadius: BorderRadius.circular(SmartCookRadius.sm),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: t.caption),
            const SizedBox(height: 2),
            Text('${value.toStringAsFixed(1)}$unit', style: t.label.copyWith(color: color)),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 5,
                backgroundColor: c.divider,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text('/ ${target.round()}$unit', style: t.caption.copyWith(fontSize: 10)),
          ],
        ),
      ),
    );
  }
}
