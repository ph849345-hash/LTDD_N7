import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';
import '../models/nutrition_models.dart';
import '../services/nutrition_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/sc_icon.dart';

String _formatReportVnd(num amount) {
  final intVal = amount.round();
  final s = intVal.abs().toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    final posFromRight = s.length - i;
    buf.write(s[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) buf.write('.');
  }
  return '${intVal < 0 ? '-' : ''}${buf.toString()} đ';
}

class MonthlyReportScreen extends StatefulWidget {
  const MonthlyReportScreen({super.key, required this.state});
  final AppState state;

  @override
  State<MonthlyReportScreen> createState() => _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends State<MonthlyReportScreen> {
  final GlobalKey _reportCardKey = GlobalKey();
  int _days = 30;
  bool _loading = false;
  bool _exportingImage = false;
  Map<String, dynamic>? _report;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    _report ??= _buildLocalFallback();
    if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
      setState(() => _loading = true);
      try {
        final data = await widget.state.kitchenApi.getMonthlyReport(days: _days);
        if (mounted) setState(() => _report = data);
      } catch (_) {
        DailyFoodDiary? diary;
        try {
          diary = await NutritionApi(widget.state.api).getDailyDiary();
        } catch (_) {}
        if (mounted) setState(() => _report = _buildLocalFallback(diary));
      } finally {
        if (mounted) setState(() => _loading = false);
      }
    } else {
      DailyFoodDiary? diary;
      try {
        diary = await NutritionApi(widget.state.api).getDailyDiary();
      } catch (_) {}
      if (mounted) setState(() => _report = _buildLocalFallback(diary));
    }
  }

  Map<String, dynamic> _buildLocalFallback([DailyFoodDiary? diary]) {
    final plannedSpend = widget.state.shoppingItems.fold<int>(0, (s, e) => s + e.price);
    final actualSpend = widget.state.shoppingItems.fold<int>(
      0,
      (s, e) => s + (e.actualPrice ?? (e.bought ? e.price : 0)),
    );
    final profile = widget.state.healthProfile;
    final bmi = widget.state.healthBmi;
    final goal = widget.state.dailyNutritionGoal;
    final plannedMeals = widget.state.mealPlan?.allMeals.length ?? 0;
    final avgCalories = diary != null && diary.entries.isNotEmpty
        ? diary.totals.calories.round()
        : (goal?.dailyCalories ?? 0);
    final avgProtein = diary != null && diary.entries.isNotEmpty
        ? diary.totals.protein.round()
        : (goal?.proteinG.round() ?? 0);
    final avgCarb = diary != null && diary.entries.isNotEmpty
        ? diary.totals.carb.round()
        : (goal?.carbG.round() ?? 0);
    final avgFat = diary != null && diary.entries.isNotEmpty
        ? diary.totals.fat.round()
        : (goal?.fatG.round() ?? 0);
    return {
      'days': _days,
      'periodStart': DateTime.now().subtract(Duration(days: _days)).toIso8601String().substring(0, 10),
      'periodEnd': DateTime.now().toIso8601String().substring(0, 10),
      'health': {
        'bmi': bmi?.bmi,
        'bmiCategory': bmi?.categoryLabel,
        'weightKg': profile?.weightKg,
        'targetWeightKg': profile?.targetWeightKg,
      },
      'nutrition': {
        'loggedMealsCount': diary?.entries.length ?? plannedMeals,
        'avgDailyCalories': avgCalories,
        'avgDailyProteinG': avgProtein,
        'avgDailyCarbG': avgCarb,
        'avgDailyFatG': avgFat,
      },
      'spending': {
        'plannedVnd': plannedSpend,
        'actualVnd': actualSpend,
        'boughtItemsCount': widget.state.shoppingItems.where((e) => e.bought).length,
      },
      'zeroWaste': {
        'savedRatePercent': widget.state.fridgeItems.isEmpty ? 100 : 95,
        'estimatedSavedVnd': widget.state.fridgeItems.length * 18000,
      },
    };
  }

  Future<void> _exportPngPreview() async {
    if (_exportingImage) return;
    setState(() => _exportingImage = true);
    try {
      final boundary = _reportCardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Khung báo cáo chưa sẵn sàng.');
      }
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null || !mounted) return;
      final bytes = byteData.buffer.asUint8List();

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ảnh Báo cáo PNG đã sẵn sàng'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
                const SizedBox(height: 8),
                Text(
                  'Kích thước: ${(bytes.length / 1024).toStringAsFixed(1)} KB (PNG sắc nét)',
                  style: context.scText.caption,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể kết xuất ảnh: ${e.toString()}')),
      );
    } finally {
      if (mounted) setState(() => _exportingImage = false);
    }
  }

  String _plainSummaryText(Map<String, dynamic> data) {
    final health = Map<String, dynamic>.from((data['health'] as Map?) ?? {});
    final nut = Map<String, dynamic>.from((data['nutrition'] as Map?) ?? {});
    final spend = Map<String, dynamic>.from((data['spending'] as Map?) ?? {});
    final waste = Map<String, dynamic>.from((data['zeroWaste'] as Map?) ?? {});

    return [
      'BÁO CÁO SMARTCOOK ($_days NGÀY: ${data['periodStart']} - ${data['periodEnd']})',
      'Người dùng: ${widget.state.displayName}',
      'Sức khỏe: BMI ${health['bmi'] ?? '--'} (${health['bmiCategory'] ?? 'Chưa cập nhật'}) • Cân nặng ${health['weightKg'] ?? '--'} kg',
      'Dinh dưỡng TB/ngày: ${nut['avgDailyCalories'] ?? 0} kcal • Đạm ${nut['avgDailyProteinG'] ?? 0}g • Đường bột ${nut['avgDailyCarbG'] ?? 0}g • Béo ${nut['avgDailyFatG'] ?? 0}g',
      'Đi chợ: Dự tính ${_formatReportVnd(spend['plannedVnd'] ?? 0)} • Thực chi ${_formatReportVnd(spend['actualVnd'] ?? 0)}',
      'Chống lãng phí: Đạt ${waste['savedRatePercent'] ?? 100}% • Tiết kiệm ước tính ${_formatReportVnd(waste['estimatedSavedVnd'] ?? 0)}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final data = _report ?? _buildLocalFallback();
    final health = Map<String, dynamic>.from((data['health'] as Map?) ?? {});
    final nut = Map<String, dynamic>.from((data['nutrition'] as Map?) ?? {});
    final spend = Map<String, dynamic>.from((data['spending'] as Map?) ?? {});
    final waste = Map<String, dynamic>.from((data['zeroWaste'] as Map?) ?? {});

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Báo cáo Sức khỏe & Chi tiêu'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
        children: [
          SmartCookHorizontalStrip.children(
            height: 40,
            spacing: 8,
            selectedIndex: _days == 7 ? 0 : (_days == 30 ? 1 : 2),
            children: [
              for (final d in [7, 30, 90])
                Center(
                  child: SmartCookGlassChip(
                    label: '$d ngày',
                    selected: _days == d,
                    onTap: () {
                      if (_days != d) {
                        setState(() => _days = d);
                        _loadReport();
                      }
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else ...[
            RepaintBoundary(
              key: _reportCardKey,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(SmartCookRadius.xl),
                  border: Border.all(color: c.primary.withValues(alpha: 0.35), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: c.primary.withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SmartCookSvgIcon('award', size: 22, color: c.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Tổng kết Bếp & Sức khỏe (${_days}d)',
                            style: t.h3,
                          ),
                        ),
                        ScTag(widget.state.displayName),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('${data['periodStart']} → ${data['periodEnd']}', style: t.caption),
                    const Divider(height: 22),
                    _ReportRow(
                      icon: 'heart-pulse',
                      title: 'Chỉ số cơ thể',
                      value: 'BMI ${health['bmi'] ?? '--'} • ${health['weightKg'] ?? '--'} kg',
                      sub: (health['bmiCategory'] ?? 'Cập nhật hồ sơ BMI để theo dõi tiến trình').toString(),
                    ),
                    const SizedBox(height: 12),
                    _ReportRow(
                      icon: 'flame',
                      title: 'Dinh dưỡng TB/ngày (${nut['loggedMealsCount'] ?? 0} bữa)',
                      value: '${nut['avgDailyCalories'] ?? 0} kcal',
                      sub: 'Đạm ${nut['avgDailyProteinG'] ?? 0}g • Carb ${nut['avgDailyCarbG'] ?? 0}g • Béo ${nut['avgDailyFatG'] ?? 0}g',
                    ),
                    const SizedBox(height: 12),
                    _ReportRow(
                      icon: 'cart',
                      title: 'Chi tiêu đi chợ',
                      value: _formatReportVnd(spend['actualVnd'] ?? 0),
                      sub: 'Dự tính: ${_formatReportVnd(spend['plannedVnd'] ?? 0)}',
                    ),
                    const SizedBox(height: 12),
                    _ReportRow(
                      icon: 'leaf',
                      title: 'Chống lãng phí thực phẩm',
                      value: '${waste['savedRatePercent'] ?? 100}% • +${_formatReportVnd(waste['estimatedSavedVnd'] ?? 0)}',
                      sub: 'Tiết kiệm ước tính nhờ dùng nguyên liệu kịp hạn',
                    ),
                    if (widget.state.learnedPrices.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Divider(height: 1),
                      const SizedBox(height: 12),
                      Text(
                        'Đơn giá thực tế đã học từ hóa đơn (${widget.state.learnedPrices.length} mặt hàng)',
                        style: t.caption.copyWith(fontWeight: FontWeight.w700, color: c.primaryDeep),
                      ),
                      const SizedBox(height: 6),
                      ...widget.state.learnedPrices.take(4).map(
                            (lp) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '• ${lp.name} (${lp.preferredStore})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.caption,
                                    ),
                                  ),
                                  Text(
                                    '~${_formatReportVnd(lp.avgUnitPriceVnd)}/${lp.unit}',
                                    style: t.caption.copyWith(fontWeight: FontWeight.w700, color: c.primary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SmartCookButton(
              key: const ValueKey('report-export-png-btn'),
              label: _exportingImage ? 'Đang kết xuất ảnh...' : 'Xuất ảnh Báo cáo (PNG)',
              icon: 'image',
              loading: _exportingImage,
              onPressed: _exportingImage ? null : _exportPngPreview,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SmartCookButton(
                    key: const ValueKey('report-copy-btn'),
                    label: 'Sao chép báo cáo',
                    icon: 'copy',
                    secondary: true,
                    height: 44,
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await Clipboard.setData(ClipboardData(text: _plainSummaryText(data)));
                      if (!mounted) return;
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Đã sao chép báo cáo văn bản.')),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SmartCookButton(
                    key: const ValueKey('report-share-community-btn'),
                    label: 'Chia sẻ Cộng đồng',
                    icon: 'share',
                    secondary: true,
                    height: 44,
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await widget.state.addPost(
                        _plainSummaryText(data),
                        dishName: 'Tổng kết sức khỏe & bếp SmartCook $_days ngày',
                      );
                      if (!mounted) return;
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Đã chia sẻ báo cáo lên Cộng đồng SmartCook!')),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.sub,
  });

  final String icon;
  final String title;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: c.primarySoft,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(child: SmartCookSvgIcon(icon, size: 17, color: c.primary)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: t.caption.copyWith(fontWeight: FontWeight.w700))),
                  Text(value, style: t.label.copyWith(color: c.primary)),
                ],
              ),
              const SizedBox(height: 2),
              Text(sub, style: t.caption),
            ],
          ),
        ),
      ],
    );
  }
}
