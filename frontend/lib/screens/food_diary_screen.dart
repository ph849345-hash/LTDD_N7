import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../core/app_theme.dart';
import '../models/nutrition_models.dart';
import '../services/image_capture.dart';
import '../services/nutrition_api.dart';
import '../state/app_state.dart';
import '../widgets/ai_cards.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/offline_sync_banner.dart';
import '../widgets/sc_icon.dart';
import '../widgets/barcode_scanner_sheet.dart';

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
  final ImagePicker _picker = ImagePicker();
  late DateTime _selectedDate;
  bool _loading = true;
  bool _showWeekly = false;
  String? _error;
  DailyFoodDiary? _diary;
  Map<String, dynamic>? _weeklySummary;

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
      Map<String, dynamic>? weekly;
      try {
        weekly = await _api.getWeeklyDiarySummary(endDate: _selectedDate);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _diary = data;
        _weeklySummary = weekly;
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
      if (entry.id.startsWith('offline-')) {
        await widget.state.enqueueOfflineDiaryDelete(entry.id);
      } else {
        await _api.deleteDiaryEntry(entry.id);
      }
      if (!mounted) return;
      setState(() {
        if (_diary != null) {
          final updated = _diary!.entries.where((e) => e.id != entry.id).toList();
          MacroValues nextTotals = MacroValues.zero;
          for (final item in updated) {
            nextTotals = nextTotals + item.nutrition;
          }
          _diary = DailyFoodDiary(
            date: _diary!.date,
            totals: nextTotals,
            goal: _diary!.goal,
            entries: updated,
          );
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xóa "${entry.dishName}" khỏi nhật ký.')),
      );
      if (!entry.id.startsWith('offline-')) _load();
    } catch (e) {
      if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
        await widget.state.enqueueOfflineDiaryDelete(entry.id);
        if (!mounted) return;
        setState(() {
          if (_diary != null) {
            final updated = _diary!.entries.where((it) => it.id != entry.id).toList();
            MacroValues nextTotals = MacroValues.zero;
            for (final item in updated) {
              nextTotals = nextTotals + item.nutrition;
            }
            _diary = DailyFoodDiary(
              date: _diary!.date,
              totals: nextTotals,
              goal: _diary!.goal,
              entries: updated,
            );
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đang ngoại tuyến: đã xếp hàng xóa "${entry.dishName}".')),
        );
        return;
      }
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
            return SmartCookGlassSheetContainer(
              maxHeightFactor: 0.82,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                                if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
                                  final tempId = 'offline-diary-${DateTime.now().microsecondsSinceEpoch}';
                                  await widget.state.enqueueOfflineDiaryAdd(
                                    clientTempId: tempId,
                                    payload: {
                                      'mealDate': DateFormat('yyyy-MM-dd').format(_selectedDate),
                                      'mealType': mealType,
                                      'dishName': selectedFood!.nameVi,
                                      'source': 'manual',
                                      'servingMultiplier': 1.0,
                                      'weightGrams': safeGrams,
                                      'nutrition': preview.toJson(),
                                    },
                                  );
                                  if (mounted) {
                                    setState(() {
                                      if (_diary != null) {
                                        final localEntry = FoodDiaryEntry(
                                          id: tempId,
                                          mealDate: _selectedDate,
                                          mealType: mealType,
                                          mealLabel: NutritionApi.mealLabelOf(mealType),
                                          dishName: selectedFood!.nameVi,
                                          source: 'manual',
                                          servingMultiplier: 1.0,
                                          weightGrams: safeGrams,
                                          nutrition: preview,
                                        );
                                        final updated = [localEntry, ..._diary!.entries];
                                        _diary = DailyFoodDiary(
                                          date: _diary!.date,
                                          totals: _diary!.totals + preview,
                                          goal: _diary!.goal,
                                          entries: updated,
                                        );
                                      }
                                    });
                                  }
                                  if (ctx.mounted) Navigator.pop(ctx, false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Đang ngoại tuyến: đã lưu món vào hàng đợi tự đồng bộ!'),
                                      ),
                                    );
                                  }
                                  return;
                                }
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
            tooltip: 'Quét ảnh món ăn bằng AI',
            visualDensity: VisualDensity.compact,
            onPressed: _scanMealPhotoAi,
            icon: SmartCookSvgIcon('camera', size: 19, color: c.primary),
          ),
          IconButton(
            key: const ValueKey('diary-barcode-btn'),
            tooltip: 'Quét mã vạch sản phẩm',
            visualDensity: VisualDensity.compact,
            onPressed: () => BarcodeScannerSheet.show(
              context,
              state: widget.state,
              initialTarget: 'diary',
              onAddedToDiary: _load,
            ),
            icon: SmartCookSvgIcon('barcode', size: 19, color: c.primary),
          ),
          IconButton(
            tooltip: 'Thống kê 7 ngày',
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _showWeekly = !_showWeekly),
            icon: SmartCookSvgIcon('chart', size: 19, color: _showWeekly ? c.primary : c.textSecondary),
          ),
          IconButton(
            tooltip: 'Chỉnh mục tiêu calo ngày',
            visualDensity: VisualDensity.compact,
            onPressed: _openCustomizeGoalDialog,
            icon: SmartCookSvgIcon('settings', size: 19, color: c.textSecondary),
          ),
          IconButton(
            tooltip: 'Thêm thực phẩm thủ công',
            visualDensity: VisualDensity.compact,
            onPressed: _openAddManualFoodSheet,
            icon: SmartCookSvgIcon('plus', size: 20, color: c.primary),
          ),
        ],
      ),
      body: Column(
        children: [
          AnimatedBuilder(
            animation: widget.state,
            builder: (context, _) => OfflineSyncBanner(state: widget.state),
          ),
          Expanded(
            child: _loading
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
          ),
        ],
      ),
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

          if (_showWeekly && _weeklySummary != null) ...[
            _buildWeeklySummaryCard(context, _weeklySummary!),
            const SizedBox(height: 16),
          ],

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
                                tooltip: 'Chỉnh khẩu phần hoặc bữa ăn',
                                onPressed: () => _openEditEntryDialog(entry),
                                icon: SmartCookSvgIcon('edit', size: 16, color: c.primary),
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

          Row(
            children: [
              Expanded(
                flex: 3,
                child: SmartCookButton(
                  label: 'Thêm thủ công (USDA)',
                  icon: 'plus',
                  secondary: true,
                  onPressed: _openAddManualFoodSheet,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: SmartCookButton(
                  key: const ValueKey('diary-barcode-bottom-btn'),
                  label: 'Mã vạch',
                  icon: 'barcode',
                  secondary: true,
                  onPressed: () => BarcodeScannerSheet.show(
                    context,
                    state: widget.state,
                    initialTarget: 'diary',
                    onAddedToDiary: _load,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklySummaryCard(BuildContext context, Map<String, dynamic> wk) {
    final c = context.scColors;
    final t = context.scText;
    final avg = (wk['averageCalories'] as num?)?.toDouble() ?? 0;
    final days = (wk['days'] as List<dynamic>? ?? []).whereType<Map>().toList();
    final goalCal = ((_diary?.goal.dailyCalories ?? 2000)).clamp(500, 6000);

    return LiquidGlassBox(
      level: LiquidGlassLevel.standard,
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmartCookSvgIcon('chart', size: 17, color: c.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Thống kê 7 ngày gần nhất',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'TB ${avg.round()} kcal/ngày',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (days.isNotEmpty)
            SizedBox(
              height: 88,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: days.map((d) {
                  final cal = (d['calories'] as num?)?.toDouble() ?? 0;
                  final ratio = (cal / goalCal).clamp(0.06, 1.0);
                  final rawDate = d['date']?.toString() ?? '';
                  final shortDay = rawDate.length >= 10 ? rawDate.substring(8, 10) : rawDate;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${cal.round()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption.copyWith(fontSize: 9.5),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            height: 44 * ratio,
                            decoration: BoxDecoration(
                              color: cal > goalCal ? c.warning : c.primary,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            shortDay,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption.copyWith(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _scanMealPhotoAi() async {
    final c = context.scColors;
    final t = context.scText;
    final source = await SmartCookBottomSheet.show<ImageSource>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 14),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: SmartCookSvgIcon('camera', color: c.primary),
            title: Text('Chụp ảnh món ăn bằng Camera', style: t.label),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: SmartCookSvgIcon('image', color: c.primary),
            title: Text('Chọn ảnh món ăn từ thư viện', style: t.label),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;
    final picked = await pickSmartCookImage(context, _picker, source: source, imageQuality: 88, maxWidth: 1600);
    if (picked == null || !mounted) return;

    if (!widget.state.api.isConfigured || !widget.state.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cần kết nối SmartCook Backend để dùng Vision AI nhận diện ảnh món ăn.')),
      );
      return;
    }

    try {
      final res = await widget.state.api.recognizeMealNutrition(picked, mealType: _defaultMealForNow());
      final preview = res['actionPreview'] is Map ? Map<String, dynamic>.from(res['actionPreview'] as Map) : null;
      if (!mounted || preview == null) return;
      await SmartCookBottomSheet.show<void>(
        context: context,
        builder: (sCtx) => LiquidGlassBox(
          level: LiquidGlassLevel.modal,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Phân tích dinh dưỡng từ ảnh (AI)', style: t.h3),
                if (res['disclaimer'] != null) ...[
                  const SizedBox(height: 4),
                  Text('⚠️ ${res['disclaimer']}', style: t.caption.copyWith(color: c.warning)),
                ],
                AiActionPreviewCard(
                  state: widget.state,
                  actionPreview: preview,
                  onActionUpdated: (updated) {
                    if (updated['status'] == 'CONFIRMED' && mounted) {
                      Navigator.pop(sCtx);
                      _load();
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _openEditEntryDialog(FoodDiaryEntry entry) async {
    String meal = entry.mealType;
    final multCtrl = TextEditingController(text: entry.servingMultiplier.toString());
    final saved = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'edit',
      title: 'Sửa: ${entry.dishName}',
      content: StatefulBuilder(
        builder: (ctx, setDlg) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: {'sang', 'trua', 'toi', 'phu'}.contains(meal) ? meal : 'trua',
              decoration: const InputDecoration(labelText: 'Bữa ăn'),
              items: const [
                DropdownMenuItem(value: 'sang', child: Text('Bữa sáng')),
                DropdownMenuItem(value: 'trua', child: Text('Bữa trưa')),
                DropdownMenuItem(value: 'toi', child: Text('Bữa tối')),
                DropdownMenuItem(value: 'phu', child: Text('Bữa phụ')),
              ],
              onChanged: (v) => setDlg(() => meal = v ?? 'trua'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: multCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Số khẩu phần (x)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Lưu')),
      ],
    );
    final parsedMult = double.tryParse(multCtrl.text.trim()) ?? entry.servingMultiplier;
    multCtrl.dispose();
    if (saved == true && mounted) {
      try {
        await _api.updateDiaryEntry(
          entryId: entry.id,
          mealType: meal,
          servingMultiplier: parsedMult.clamp(0.25, 10.0),
        );
        _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
          );
        }
      }
    }
  }

  Future<void> _openCustomizeGoalDialog() async {
    final g = _diary?.goal;
    final calCtrl = TextEditingController(text: (g?.dailyCalories ?? 2000).toString());
    final proCtrl = TextEditingController(text: (g?.proteinG ?? 75).round().toString());
    final carbCtrl = TextEditingController(text: (g?.carbG ?? 250).round().toString());
    final fatCtrl = TextEditingController(text: (g?.fatG ?? 65).round().toString());
    bool autoCalc = g?.autoCalculated ?? true;

    final saved = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'target',
      title: 'Mục tiêu dinh dưỡng ngày',
      content: StatefulBuilder(
        builder: (ctx, setDlg) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tự động tính theo BMI & Hồ sơ sức khỏe'),
              value: autoCalc,
              onChanged: (v) => setDlg(() => autoCalc = v),
            ),
            if (!autoCalc) ...[
              TextField(controller: calCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Calo mục tiêu (kcal)')),
              const SizedBox(height: 8),
              TextField(controller: proCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Protein (g)')),
              const SizedBox(height: 8),
              TextField(controller: carbCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Carb (g)')),
              const SizedBox(height: 8),
              TextField(controller: fatCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Chất béo (g)')),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cập nhật')),
      ],
    );
    final cal = int.tryParse(calCtrl.text.trim());
    final pro = double.tryParse(proCtrl.text.trim());
    final carb = double.tryParse(carbCtrl.text.trim());
    final fat = double.tryParse(fatCtrl.text.trim());
    calCtrl.dispose();
    proCtrl.dispose();
    carbCtrl.dispose();
    fatCtrl.dispose();
    if (saved == true && mounted) {
      try {
        await _api.updateDailyGoal(
          autoCalculated: autoCalc,
          dailyCalories: cal,
          proteinG: pro,
          carbG: carb,
          fatG: fat,
        );
        _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
          );
        }
      }
    }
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
