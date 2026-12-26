import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../models/nutrition_models.dart';
import '../services/nutrition_api.dart';
import 'common.dart';
import 'sc_icon.dart';

/// Màu trạng thái BMI thống nhất cho Light/Dark & mọi chủ đề.
Color healthBmiColor(SmartCookColors c, String categoryCode) {
  return switch (categoryCode) {
    'underweight' => const Color(0xFF2B7DE9),
    'normal' => c.success,
    'overweight' => c.warning,
    'obese' => c.error,
    _ => c.warning,
  };
}

/// 1. Card Tổng quan BMI (Hero Health Dashboard Card với đồng hồ vòng cung & tính lại tức thì).
class BmiHeroDashboardCard extends StatelessWidget {
  const BmiHeroDashboardCard({
    super.key,
    required this.bmi,
    required this.weightKg,
    required this.heightCm,
    this.targetWeightKg,
    this.isLiveDraft = false,
    required this.onShowAnalysis,
    required this.onUpdateWeight,
    required this.onShowHistory,
  });

  final BmiEvaluation bmi;
  final double weightKg;
  final double heightCm;
  final double? targetWeightKg;
  final bool isLiveDraft;
  final VoidCallback onShowAnalysis;
  final VoidCallback onUpdateWeight;
  final VoidCallback onShowHistory;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final statusColor = healthBmiColor(c, bmi.categoryCode);
    final motion = context.scMotion;

    return SmartCookCard(
      padding: const EdgeInsets.all(16),
      borderRadius: SmartCookRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Center(
                  child: SmartCookSvgIcon('heart-pulse', size: 20, color: statusColor),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLiveDraft ? 'Xem trước BMI hiện tại' : 'Chỉ số BMI hiện tại',
                      style: t.h3.copyWith(fontSize: 15.5),
                    ),
                    Text(
                      bmi.standardName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onShowAnalysis,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: SmartCookSvgIcon('info', size: 18, color: c.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final compactArc = constraints.maxWidth < 310;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TweenAnimationBuilder<double>(
                          duration: motion.ms(320),
                          curve: Curves.easeOutCubic,
                          tween: Tween<double>(begin: bmi.bmi, end: bmi.bmi),
                          builder: (_, val, __) => Text(
                            val.toStringAsFixed(1),
                            style: t.display.copyWith(
                              fontSize: compactArc ? 36 : 42,
                              height: 1.0,
                              color: statusColor,
                              letterSpacing: -1.0,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: statusColor.withValues(alpha: 0.42)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                bmi.adultClassificationApplicable
                                    ? Icons.check_circle_rounded
                                    : Icons.info_outline_rounded,
                                size: 13,
                                color: statusColor,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  bmi.categoryLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.caption.copyWith(
                                    color: statusColor,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${weightKg.toStringAsFixed(1)} kg • ${heightCm.toStringAsFixed(0)} cm'
                          '${targetWeightKg != null ? ' • Mục tiêu ${targetWeightKg!.toStringAsFixed(1)} kg' : ''}',
                          style: t.bodySmall.copyWith(
                            color: c.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (bmi.adultClassificationApplicable) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: compactArc ? 104 : 126,
                      height: compactArc ? 86 : 96,
                      child: Column(
                        children: [
                          Expanded(
                            child: CustomPaint(
                              size: Size(compactArc ? 102 : 122, 64),
                              painter: _BmiSemiArcPainter(
                                bmi: bmi.bmi,
                                underColor: const Color(0xFF2B7DE9),
                                normalColor: c.success,
                                overColor: c.warning,
                                obeseColor: c.error,
                                pointerColor: c.textPrimary,
                                trackBg: c.divider.withValues(alpha: 0.35),
                              ),
                            ),
                          ),
                          if (bmi.minHealthyWeightKg != null && bmi.maxHealthyWeightKg != null)
                            Text(
                              '18.5 – 24.9\n(${bmi.minHealthyWeightKg!.toStringAsFixed(0)}–${bmi.maxHealthyWeightKg!.toStringAsFixed(0)} kg)',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.caption.copyWith(
                                fontSize: 9.5,
                                height: 1.2,
                                color: c.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: c.surfaceSecondary.withValues(alpha: context.scGlass.enabled ? 0.58 : 1.0),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: bmi.adultClassificationApplicable
                    ? c.divider.withValues(alpha: 0.6)
                    : c.warning.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              bmi.guidance,
              style: t.caption.copyWith(color: c.textPrimary, height: 1.38),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ActionPill(
                icon: 'info',
                label: 'Xem phân tích BMI',
                primary: true,
                onTap: onShowAnalysis,
              ),
              _ActionPill(
                icon: 'scale',
                label: 'Cập nhật cân nặng',
                onTap: onUpdateWeight,
              ),
              _ActionPill(
                icon: 'chart',
                label: 'Xem lịch sử',
                onTap: onShowHistory,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            bmi.medicalDisclaimer,
            style: t.caption.copyWith(
              fontSize: 10.5,
              color: c.textSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final glass = context.scGlass.enabled;
    final bg = primary
        ? c.buttonPrimaryBg
        : (glass ? c.surfaceElevated.withValues(alpha: 0.64) : c.surfaceSecondary);
    final fg = primary ? c.buttonPrimaryFg : c.textPrimary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: primary
                ? c.primary
                : (glass ? c.glassSpec(LiquidGlassLevel.subtle).borderTint : c.divider),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartCookSvgIcon(icon, size: 14, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: t.caption.copyWith(color: fg, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _BmiSemiArcPainter extends CustomPainter {
  _BmiSemiArcPainter({
    required this.bmi,
    required this.underColor,
    required this.normalColor,
    required this.overColor,
    required this.obeseColor,
    required this.pointerColor,
    required this.trackBg,
  });

  final double bmi;
  final Color underColor;
  final Color normalColor;
  final Color overColor;
  final Color obeseColor;
  final Color pointerColor;
  final Color trackBg;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height - 6;
    final radius = math.min(size.width * 0.44, size.height - 12);
    final rect = Rect.fromCircle(center: Offset(cx, cy), radius: radius);

    const start = math.pi;
    const totalSweep = math.pi;
    const segments = [
      (4.5 / 24.0), // 14..18.5
      (6.5 / 24.0), // 18.5..25.0
      (5.0 / 24.0), // 25..30
      (8.0 / 24.0), // 30..38
    ];
    final colors = [underColor, normalColor, overColor, obeseColor];

    double cursor = start;
    for (int i = 0; i < segments.length; i++) {
      final sw = segments[i] * totalSweep;
      canvas.drawArc(
        rect,
        cursor + 0.02,
        math.max(0.05, sw - 0.04),
        false,
        Paint()
          ..color = colors[i]
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 9.5,
      );
      cursor += sw;
    }

    final frac = ((bmi.clamp(14.0, 38.0) - 14.0) / 24.0).clamp(0.0, 1.0);
    final angle = start + frac * totalSweep;
    final px = cx + math.cos(angle) * radius;
    final py = cy + math.sin(angle) * radius;

    canvas.drawCircle(Offset(px, py), 6.5, Paint()..color = Colors.white);
    canvas.drawCircle(
      Offset(px, py),
      6.5,
      Paint()
        ..color = pointerColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
  }

  @override
  bool shouldRepaint(covariant _BmiSemiArcPainter old) =>
      old.bmi != bmi || old.pointerColor != pointerColor;
}

/// Bottom Sheet phân tích chi tiết BMI (không đưa ra chẩn đoán y khoa).
Future<void> showBmiAnalysisSheet(BuildContext context, BmiEvaluation bmi) {
  final c = context.scColors;
  final t = context.scText;
  final statusColor = healthBmiColor(c, bmi.categoryCode);
  return SmartCookBottomSheet.show<void>(
    context: context,
    wrapWithGlassFrame: true,
    builder: (ctx) => SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(child: SmartCookSvgIcon('heart-pulse', size: 20, color: statusColor)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Phân tích chỉ số BMI (${bmi.bmi.toStringAsFixed(1)})', style: t.h2),
                    Text(bmi.categoryLabel, style: t.caption.copyWith(color: statusColor, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const _AnalysisBlock(
            title: '1. Cách tính',
            body: 'BMI = Cân nặng (kg) / [Chiều cao (m) × Chiều cao (m)]. Đây là phép đo tỷ lệ cân nặng theo chiều cao.',
          ),
          _AnalysisBlock(
            title: '2. Phân loại & Khoảng tham khảo',
            body: bmi.adultClassificationApplicable
                ? '${bmi.standardName}: ${bmi.categoryLabel}. Khoảng cân nặng tham khảo cho chiều cao hiện tại: ${bmi.minHealthyWeightKg?.toStringAsFixed(1) ?? '-'} – ${bmi.maxHealthyWeightKg?.toStringAsFixed(1) ?? '-'} kg.'
                : '${bmi.standardName}. ${bmi.guidance}',
          ),
          _AnalysisBlock(
            title: '3. Ý nghĩa & Gợi ý',
            body: bmi.guidance,
          ),
          const _AnalysisBlock(
            title: '4. Giới hạn của chỉ số BMI',
            body: 'BMI không phân biệt trực tiếp giữa khối cơ và mỡ cơ thể (vận động viên có thể có BMI cao dù lượng mỡ thấp), cũng không đánh giá phân bố mỡ nội tạng hay tình trạng dinh dưỡng vi chất.',
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.warning.withValues(alpha: 0.42)),
            ),
            child: Text(
              bmi.medicalDisclaimer,
              style: t.caption.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 14),
          SmartCookButton(
            label: 'Đã hiểu',
            secondary: true,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    ),
  );
}

class _AnalysisBlock extends StatelessWidget {
  const _AnalysisBlock({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: t.label.copyWith(fontSize: 13.5)),
          const SizedBox(height: 3),
          Text(body, style: t.bodySmall),
        ],
      ),
    );
  }
}

/// 2. Card Biểu đồ Lịch sử cân nặng & BMI với bộ lọc 7 ngày / 30 ngày / 3 tháng / 6 tháng / 1 năm.
class WeightBmiHistoryCard extends StatefulWidget {
  const WeightBmiHistoryCard({
    super.key,
    required this.entries,
    required this.selectedPeriod,
    required this.onSelectPeriod,
    required this.onAddWeight,
    this.onDeleteEntry,
    this.onOpenFullHistory,
    this.targetWeightKg,
    this.loadingPeriod = false,
  });

  final List<WeightHistoryEntry> entries;
  final String selectedPeriod;
  final ValueChanged<String> onSelectPeriod;
  final VoidCallback onAddWeight;
  final ValueChanged<WeightHistoryEntry>? onDeleteEntry;
  final VoidCallback? onOpenFullHistory;
  final double? targetWeightKg;
  final bool loadingPeriod;

  @override
  State<WeightBmiHistoryCard> createState() => _WeightBmiHistoryCardState();
}

class _WeightBmiHistoryCardState extends State<WeightBmiHistoryCard> {
  bool _showBmiLine = true;
  bool _showEntriesList = false;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    return SmartCookCard(
      padding: const EdgeInsets.all(16),
      borderRadius: SmartCookRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmartCookSvgIcon('chart', size: 19, color: c.primary),
              const SizedBox(width: 8),
              Expanded(child: Text('Lịch sử cân nặng & BMI', style: t.h3)),
              InkWell(
                onTap: widget.onAddWeight,
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    '+ Ghi cân nặng',
                    style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: kChartPeriodOptions.map((opt) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: SmartCookGlassChip(
                    label: opt.label,
                    selected: widget.selectedPeriod == opt.key,
                    onTap: () => widget.onSelectPeriod(opt.key),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _SeriesLegendChip(
                color: c.primary,
                label: 'Cân nặng (kg)',
                active: true,
              ),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => setState(() => _showBmiLine = !_showBmiLine),
                child: _SeriesLegendChip(
                  color: c.secondary,
                  label: _showBmiLine ? 'BMI (Đang bật)' : 'BMI (Đang ẩn)',
                  active: _showBmiLine,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (widget.loadingPeriod)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 42),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (widget.entries.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
              decoration: BoxDecoration(
                color: c.surfaceSecondary.withValues(alpha: context.scGlass.enabled ? 0.5 : 1.0),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text(
                    'Chưa có bản ghi cân nặng nào trong khoảng thời gian này.',
                    textAlign: TextAlign.center,
                    style: t.bodySmall.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  SmartCookButton(
                    label: 'Ghi nhận cân nặng đầu tiên',
                    icon: 'add',
                    secondary: true,
                    expand: false,
                    height: 36,
                    onPressed: widget.onAddWeight,
                  ),
                ],
              ),
            )
          else ...[
            SizedBox(
              height: 185,
              width: double.infinity,
              child: CustomPaint(
                painter: _DualWeightBmiChartPainter(
                  entries: widget.entries,
                  showBmi: _showBmiLine,
                  targetWeightKg: widget.targetWeightKg,
                  weightColor: c.primary,
                  bmiColor: c.secondary,
                  gridColor: c.divider.withValues(alpha: 0.7),
                  labelColor: c.textSecondary,
                  surfaceColor: c.surface,
                  targetColor: c.accent,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${widget.entries.length} bản ghi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(color: c.textSecondary, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _showEntriesList = !_showEntriesList),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    _showEntriesList ? 'Ẩn chi tiết' : 'Chi tiết từng lần',
                    style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                  ),
                ),
                if (widget.onOpenFullHistory != null) ...[
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: widget.onOpenFullHistory,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Mở toàn bộ',
                      style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
            if (_showEntriesList) ...[
              const SizedBox(height: 6),
              for (final e in widget.entries.reversed.take(8))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: c.surfaceSecondary.withValues(alpha: context.scGlass.enabled ? 0.5 : 1.0),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${e.weightKg.toStringAsFixed(1)} kg'
                                '${e.bmi != null ? ' • BMI ${e.bmi!.toStringAsFixed(1)}' : ''}',
                                style: t.label.copyWith(fontSize: 13),
                              ),
                              Text(
                                DateFormat('dd/MM/yyyy').format(e.recordedDate) +
                                    (e.note != null && e.note!.isNotEmpty ? ' • ${e.note}' : ''),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.caption.copyWith(color: c.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        if (e.deltaFromPreviousKg != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: (e.deltaFromPreviousKg! <= 0 ? c.success : c.warning)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${e.deltaFromPreviousKg! > 0 ? '+' : ''}${e.deltaFromPreviousKg!.toStringAsFixed(1)} kg',
                              style: t.caption.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: e.deltaFromPreviousKg! <= 0 ? c.success : c.warning,
                              ),
                            ),
                          ),
                        if (widget.onDeleteEntry != null)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => widget.onDeleteEntry!(e),
                            icon: SmartCookSvgIcon('trash', size: 15, color: c.textSecondary),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SeriesLegendChip extends StatelessWidget {
  const _SeriesLegendChip({
    required this.color,
    required this.label,
    required this.active,
  });

  final Color color;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.14) : c.surfaceSecondary,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: active ? color.withValues(alpha: 0.45) : c.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: t.caption.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active ? c.textPrimary : c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DualWeightBmiChartPainter extends CustomPainter {
  _DualWeightBmiChartPainter({
    required this.entries,
    required this.showBmi,
    required this.targetWeightKg,
    required this.weightColor,
    required this.bmiColor,
    required this.gridColor,
    required this.labelColor,
    required this.surfaceColor,
    required this.targetColor,
  });

  final List<WeightHistoryEntry> entries;
  final bool showBmi;
  final double? targetWeightKg;
  final Color weightColor;
  final Color bmiColor;
  final Color gridColor;
  final Color labelColor;
  final Color surfaceColor;
  final Color targetColor;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 38.0;
    const rightPad = 14.0;
    const topPad = 18.0;
    const bottomPad = 26.0;
    final chartW = math.max(1.0, size.width - leftPad - rightPad);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);

    double minY = entries.map((e) => e.weightKg).reduce(math.min);
    double maxY = entries.map((e) => e.weightKg).reduce(math.max);
    if (showBmi) {
      for (final e in entries) {
        if (e.bmi != null) {
          minY = math.min(minY, e.bmi!);
          maxY = math.max(maxY, e.bmi!);
        }
      }
    }
    if (targetWeightKg != null) {
      minY = math.min(minY, targetWeightKg!);
      maxY = math.max(maxY, targetWeightKg!);
    }
    if ((maxY - minY).abs() < 2.0) {
      minY -= 2.0;
      maxY += 2.0;
    } else {
      final pad = (maxY - minY) * 0.16;
      minY = math.max(0.0, minY - pad);
      maxY += pad;
    }
    final range = math.max(1.0, maxY - minY);

    double yFor(double v) => topPad + chartH - ((v - minY) / range) * chartH;
    double xFor(int idx) => entries.length == 1
        ? leftPad + chartW / 2
        : leftPad + (idx / (entries.length - 1)) * chartW;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.9;
    for (int i = 0; i <= 2; i++) {
      final frac = i / 2.0;
      final val = minY + range * (1 - frac);
      final y = topPad + chartH * frac;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - rightPad, y), gridPaint);
      _paintText(canvas, val.toStringAsFixed(1), Offset(2, y - 6), labelColor, 10);
    }

    if (targetWeightKg != null) {
      final ty = yFor(targetWeightKg!);
      final targetPaint = Paint()
        ..color = targetColor
        ..strokeWidth = 1.4;
      double x = leftPad;
      while (x < size.width - rightPad) {
        final end = math.min(x + 6, size.width - rightPad);
        canvas.drawLine(Offset(x, ty), Offset(end, ty), targetPaint);
        x += 10;
      }
    }

    // Vẽ đường BMI trước nếu bật
    if (showBmi) {
      final bmiPts = <Offset>[];
      for (int i = 0; i < entries.length; i++) {
        final b = entries[i].bmi;
        if (b != null) bmiPts.add(Offset(xFor(i), yFor(b)));
      }
      if (bmiPts.length >= 2) {
        final bPath = Path()..moveTo(bmiPts.first.dx, bmiPts.first.dy);
        for (int i = 1; i < bmiPts.length; i++) {
          final prev = bmiPts[i - 1];
          final curr = bmiPts[i];
          final midX = (prev.dx + curr.dx) / 2;
          bPath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
        }
        canvas.drawPath(
          bPath,
          Paint()
            ..color = bmiColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
      }
      for (final pt in bmiPts) {
        canvas.drawCircle(pt, 3.2, Paint()..color = surfaceColor);
        canvas.drawCircle(
          pt,
          3.2,
          Paint()
            ..color = bmiColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
      }
    }

    // Vẽ đường Cân nặng chính mượt mà + dải tô gradient
    final wPts = <Offset>[
      for (int i = 0; i < entries.length; i++) Offset(xFor(i), yFor(entries[i].weightKg)),
    ];
    if (wPts.length >= 2) {
      final smooth = Path()..moveTo(wPts.first.dx, wPts.first.dy);
      for (int i = 1; i < wPts.length; i++) {
        final prev = wPts[i - 1];
        final curr = wPts[i];
        final midX = (prev.dx + curr.dx) / 2;
        smooth.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      }
      final fill = Path.from(smooth)
        ..lineTo(wPts.last.dx, topPad + chartH)
        ..lineTo(wPts.first.dx, topPad + chartH)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              weightColor.withValues(alpha: 0.22),
              weightColor.withValues(alpha: 0.01),
            ],
          ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH)),
      );
      canvas.drawPath(
        smooth,
        Paint()
          ..color = weightColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
    }

    final step = math.max(1, (entries.length / 4).ceil());
    for (int i = 0; i < wPts.length; i++) {
      final pt = wPts[i];
      canvas.drawCircle(pt, 4.2, Paint()..color = surfaceColor);
      canvas.drawCircle(
        pt,
        4.2,
        Paint()
          ..color = weightColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.3,
      );
      if (i == 0 || i == wPts.length - 1 || i % step == 0) {
        final lbl = DateFormat('dd/MM').format(entries[i].recordedDate);
        _paintText(
          canvas,
          lbl,
          Offset((pt.dx - 14).clamp(leftPad - 4, size.width - rightPad - 30), topPad + chartH + 8),
          labelColor,
          9.5,
        );
      }
    }

    // Badge giá trị mới nhất trên đồ thị
    if (wPts.isNotEmpty) {
      final latestPt = wPts.last;
      final tagText = '${entries.last.weightKg.toStringAsFixed(1)} kg';
      final tp = TextPainter(
        text: TextSpan(
          text: tagText,
          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final boxW = tp.width + 12;
      final boxH = tp.height + 6;
      final bx = (latestPt.dx - boxW / 2).clamp(leftPad, size.width - rightPad - boxW);
      final by = math.max(2.0, latestPt.dy - boxH - 8);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(bx, by, boxW, boxH), const Radius.circular(999)),
        Paint()..color = weightColor,
      );
      tp.paint(canvas, Offset(bx + 6, by + 3));
    }
  }

  void _paintText(Canvas canvas, String text, Offset offset, Color color, double fontSize) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: FontWeight.w500),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _DualWeightBmiChartPainter old) =>
      old.entries != entries ||
      old.showBmi != showBmi ||
      old.targetWeightKg != targetWeightKg ||
      old.weightColor != weightColor;
}

/// 4. Card Tiến trình mục tiêu cân nặng.
class GoalWeightProgressCard extends StatelessWidget {
  const GoalWeightProgressCard({
    super.key,
    required this.progress,
    required this.onEditGoal,
  });

  final WeightGoalProgress progress;
  final VoidCallback onEditGoal;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final pct = progress.progressPercent.clamp(0.0, 100.0);

    return SmartCookCard(
      padding: const EdgeInsets.all(16),
      borderRadius: SmartCookRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmartCookSvgIcon('award', size: 19, color: c.primary),
              const SizedBox(width: 8),
              Expanded(child: Text('Tiến trình mục tiêu cân nặng', style: t.h3)),
              InkWell(
                onTap: onEditGoal,
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    'Chỉnh mục tiêu',
                    style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: progress.targetWeightKg == null ? 0.0 : pct / 100.0,
                      strokeWidth: 7,
                      backgroundColor: c.divider.withValues(alpha: 0.4),
                      color: progress.targetReached ? c.success : c.primary,
                      strokeCap: StrokeCap.round,
                    ),
                    Text(
                      progress.targetWeightKg == null ? '--' : '${pct.round()}%',
                      style: t.label.copyWith(
                        fontSize: 13.5,
                        color: progress.targetReached ? c.success : c.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(progress.weightGoalLabel, style: t.h3.copyWith(fontSize: 15)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        if (progress.startWeightKg != null)
                          Text(
                            'Ban đầu: ${progress.startWeightKg!.toStringAsFixed(1)} kg',
                            style: t.caption.copyWith(color: c.textSecondary),
                          ),
                        Text(
                          'Hiện tại: ${progress.currentWeightKg.toStringAsFixed(1)} kg',
                          style: t.caption.copyWith(color: c.textPrimary, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          progress.targetWeightKg != null
                              ? 'Mục tiêu: ${progress.targetWeightKg!.toStringAsFixed(1)} kg'
                              : 'Chưa đặt kg mục tiêu',
                          style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    if (progress.remainingDeltaKg != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        progress.targetReached
                            ? 'Đã đạt mục tiêu đề ra!'
                            : 'Chênh lệch còn lại: ${progress.remainingDeltaKg! > 0 ? '+' : ''}${progress.remainingDeltaKg!.toStringAsFixed(1)} kg',
                        style: t.caption.copyWith(
                          color: progress.targetReached ? c.success : c.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress.targetWeightKg == null ? 0.0 : pct / 100.0,
              minHeight: 7,
              backgroundColor: c.divider.withValues(alpha: 0.4),
              color: progress.targetReached ? c.success : c.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(progress.guidance, style: t.caption.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }
}

/// Bottom Sheet thêm nhật ký vận động thủ công (Đi bộ, Chạy bộ, Đạp xe, Tập gym, Yoga, Khác).
Future<bool> showAddActivitySheet({
  required BuildContext context,
  required NutritionApi nutritionApi,
  required String period,
  required void Function(List<ActivityLogEntry>, ActivityLogSummary, String?) onSaved,
}) async {
  final res = await SmartCookBottomSheet.show<bool>(
    context: context,
    wrapWithGlassFrame: true,
    builder: (ctx) => _AddActivitySheetBody(
      nutritionApi: nutritionApi,
      period: period,
      onSaved: onSaved,
    ),
  );
  return res == true;
}

class _AddActivitySheetBody extends StatefulWidget {
  const _AddActivitySheetBody({
    required this.nutritionApi,
    required this.period,
    required this.onSaved,
  });

  final NutritionApi nutritionApi;
  final String period;
  final void Function(List<ActivityLogEntry>, ActivityLogSummary, String?) onSaved;

  @override
  State<_AddActivitySheetBody> createState() => _AddActivitySheetBodyState();
}

class _AddActivitySheetBodyState extends State<_AddActivitySheetBody> {
  String _type = 'di_bo';
  String _intensity = 'trung_binh';
  DateTime _date = DateTime.now();
  final _minsCtrl = TextEditingController(text: '30');
  final _noteCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _minsCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final mins = int.tryParse(_minsCtrl.text.trim());
    if (mins == null || mins < 1 || mins > 600) {
      setState(() => _error = 'Thời gian tập luyện hợp lệ từ 1 đến 600 phút.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final (list, summary, msg) = await widget.nutritionApi.addActivity(
        activityType: _type,
        activityDate: _date,
        durationMinutes: mins,
        intensity: _intensity,
        note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
        period: widget.period,
      );
      widget.onSaved(list, summary, msg);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ghi nhận hoạt động vận động', style: t.h2),
          const SizedBox(height: 4),
          Text(
            'Lưu nhật ký tập luyện thủ công để ước tính mức tiêu hao tham khảo (chưa tự đồng bộ đồng hồ/bước chân).',
            style: t.bodySmall.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 14),
          Text('Loại hoạt động', style: t.label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kActivityLogTypes.map((item) {
              return SmartCookGlassChip(
                label: item.label,
                selected: _type == item.key,
                onTap: () => setState(() => _type = item.key),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SmartCookTextField(
                  controller: _minsCtrl,
                  label: 'Thời gian (phút)',
                  hint: '30',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(now.year - 2),
                      lastDate: now,
                    );
                    if (picked != null && mounted) setState(() => _date = picked);
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(top: 22),
                    child: Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.surfaceSecondary.withValues(alpha: context.scGlass.enabled ? 0.55 : 1.0),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.divider),
                      ),
                      child: Row(
                        children: [
                          SmartCookSvgIcon('calendar', size: 16, color: c.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              DateFormat('dd/MM/yyyy').format(_date),
                              style: t.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Cường độ', style: t.label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: kActivityIntensities.map((it) {
              return SmartCookGlassChip(
                label: it.label,
                selected: _intensity == it.key,
                onTap: () => setState(() => _intensity = it.key),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          SmartCookTextField(
            controller: _noteCtrl,
            label: 'Ghi chú (tùy chọn)',
            hint: 'VD: Đi bộ công viên buổi sáng',
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: t.bodySmall.copyWith(color: c.error, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 14),
          SmartCookButton(
            label: 'Lưu hoạt động',
            icon: 'check',
            loading: _saving,
            onPressed: _saving ? null : _submit,
          ),
        ],
      ),
    );
  }
}

/// 8. Card Thực đơn "Gợi ý dành riêng cho bạn từ SmartCook"
/// Mặc định thu gọn còn tối đa 2 món tiêu biểu + nút "Xem thêm N món" để tránh kéo dài trang;
/// khi mở rộng hiển thị đầy đủ theo nhóm bữa (Bữa sáng / Bữa trưa / Bữa tối / Bữa phụ) + "Thu gọn".
class PersonalizedSmartCookMenuCard extends StatefulWidget {
  const PersonalizedSmartCookMenuCard({
    super.key,
    required this.dailyMenu,
    required this.safetyRestrictionActive,
    this.safetyNotice,
    required this.onOpenRecipe,
    required this.onAddToWeeklyPlan,
    required this.onOpenDetailedReport,
    this.resolveRecipe,
    this.resolveMediaUrl,
  });

  final List<PersonalizedMealSuggestion> dailyMenu;
  final bool safetyRestrictionActive;
  final String? safetyNotice;
  final ValueChanged<PersonalizedMealSuggestion> onOpenRecipe;
  final ValueChanged<PersonalizedMealSuggestion> onAddToWeeklyPlan;
  final VoidCallback onOpenDetailedReport;
  final Recipe? Function(PersonalizedMealSuggestion item)? resolveRecipe;
  final String? Function(String? raw)? resolveMediaUrl;

  @override
  State<PersonalizedSmartCookMenuCard> createState() =>
      _PersonalizedSmartCookMenuCardState();
}

class _PersonalizedSmartCookMenuCardState
    extends State<PersonalizedSmartCookMenuCard> {
  static const int _collapsedPreviewCount = 2;
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant PersonalizedSmartCookMenuCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dailyMenu.length <= _collapsedPreviewCount && _expanded) {
      _expanded = false;
    }
  }

  ({String imagePath, String? thumbnailPath, String? verificationStatus, String? imageType})
      _resolveUnifiedMealImage(PersonalizedMealSuggestion item) {
    final linked = widget.resolveRecipe?.call(item);
    String? resolveUrl(String? raw) {
      if (raw == null || raw.trim().isEmpty) return null;
      return widget.resolveMediaUrl?.call(raw) ?? raw.trim();
    }

    // Đồng bộ ưu tiên 1 nguồn ảnh đã xác minh theo recipeId (Report/API hoặc Recipe Library)
    if (item.hasVerifiedImage) {
      final resolvedDirect = resolveUrl(item.imageUrl);
      if (resolvedDirect != null && resolvedDirect.isNotEmpty) {
        final linkedThumb = linked != null &&
                (linked.verificationStatus ?? '').toUpperCase() == 'VERIFIED'
            ? resolveUrl(linked.displayThumbnailUrl)
            : null;
        return (
          imagePath: resolvedDirect,
          thumbnailPath: linkedThumb ?? resolvedDirect,
          verificationStatus: item.verificationStatus,
          imageType: linked?.imageType,
        );
      }
    }

    if (linked != null &&
        (linked.verificationStatus ?? '').toUpperCase() == 'VERIFIED') {
      final linkedImg = resolveUrl(linked.imageUrl);
      final linkedThumb = resolveUrl(linked.displayThumbnailUrl);
      final best = (linkedThumb != null && linkedThumb.isNotEmpty)
          ? linkedThumb
          : (linkedImg ?? '');
      if (best.isNotEmpty) {
        return (
          imagePath: linkedImg ?? best,
          thumbnailPath: best,
          verificationStatus: linked.verificationStatus,
          imageType: linked.imageType,
        );
      }
    }

    return (
      imagePath: '',
      thumbnailPath: null,
      verificationStatus: 'PENDING',
      imageType: null,
    );
  }

  List<(String groupLabel, List<PersonalizedMealSuggestion> items)>
      _groupMealsBySlot(List<PersonalizedMealSuggestion> list) {
    const slotOrder = [
      ('sang', 'Bữa sáng'),
      ('trua', 'Bữa trưa'),
      ('toi', 'Bữa tối'),
      ('phu', 'Bữa phụ'),
    ];
    final grouped = <(String, List<PersonalizedMealSuggestion>)>[];
    final handled = <int>{};
    for (final slot in slotOrder) {
      final matches = <PersonalizedMealSuggestion>[];
      for (int i = 0; i < list.length; i++) {
        if (list[i].mealType == slot.$1) {
          matches.add(list[i]);
          handled.add(i);
        }
      }
      if (matches.isNotEmpty) {
        grouped.add((slot.$2, matches));
      }
    }
    final others = <PersonalizedMealSuggestion>[];
    for (int i = 0; i < list.length; i++) {
      if (!handled.contains(i)) others.add(list[i]);
    }
    if (others.isNotEmpty) grouped.add(('Món gợi ý khác', others));
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final total = widget.dailyMenu.length;
    final hasMore = total > _collapsedPreviewCount;
    final remaining = hasMore ? total - _collapsedPreviewCount : 0;
    final previewItems = widget.dailyMenu.take(_collapsedPreviewCount).toList();
    final groupedItems = _expanded
        ? _groupMealsBySlot(widget.dailyMenu)
        : const <(String, List<PersonalizedMealSuggestion>)>[];

    final Widget menuBody = _expanded
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int gIdx = 0; gIdx < groupedItems.length; gIdx++) ...[
                if (gIdx > 0) const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 14,
                        decoration: BoxDecoration(
                          color: c.primary,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        groupedItems[gIdx].$1,
                        style: t.label.copyWith(
                          fontSize: 13,
                          color: c.isDark ? c.primary : c.primaryDeep,
                        ),
                      ),
                    ],
                  ),
                ),
                for (int j = 0; j < groupedItems[gIdx].$2.length; j++) ...[
                  if (j > 0) const SizedBox(height: 8),
                  _buildTile(groupedItems[gIdx].$2[j]),
                ],
              ],
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < previewItems.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _buildTile(previewItems[i]),
              ],
            ],
          );

    return SmartCookCard(
      padding: const EdgeInsets.all(16),
      borderRadius: SmartCookRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmartCookSvgIcon('spark', size: 19, color: c.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Gợi ý dành riêng cho bạn từ SmartCook',
                  style: t.h3,
                ),
              ),
              const SizedBox(width: 6),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onOpenDetailedReport,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: c.primarySoft.withValues(alpha: c.isDark ? 0.25 : 0.88),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.primary.withValues(alpha: 0.38)),
                    ),
                    child: Text(
                      'Báo cáo',
                      style: t.caption.copyWith(
                        color: c.isDark ? c.primary : c.primaryDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Công thức lọc an toàn từ thư viện SmartCook theo hồ sơ của bạn.',
                  style: t.caption.copyWith(color: c.textSecondary),
                ),
              ),
              if (total > 0) ...[
                const SizedBox(width: 8),
                ScTag(
                  '$total món phù hợp',
                  color: c.surfaceSecondary,
                  textColor: c.textPrimary,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (widget.safetyRestrictionActive && widget.safetyNotice != null) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: c.warning.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.warning.withValues(alpha: 0.45)),
              ),
              child: Text(
                widget.safetyNotice!,
                style: t.caption.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          if (widget.dailyMenu.isEmpty)
            Text(
              'Chưa tìm thấy món phù hợp với toàn bộ tiêu chí dị ứng/chế độ ăn hiện tại trong kho. Bạn có thể lưu hồ sơ hoặc điều chỉnh lại danh sách không thích.',
              style: t.bodySmall.copyWith(color: c.textSecondary),
            )
          else ...[
            if (!motion.enabled)
              menuBody
            else
              AnimatedSize(
                duration: motion.ms(220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: menuBody,
              ),
            if (hasMore) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.primary,
                    backgroundColor:
                        c.surfaceElevated.withValues(alpha: context.scGlass.enabled ? 0.72 : 1.0),
                    side: BorderSide(color: c.primary.withValues(alpha: 0.38)),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                  ),
                  label: Text(
                    _expanded ? 'Thu gọn' : 'Xem thêm $remaining món',
                    style: t.label.copyWith(
                      color: c.isDark ? c.primary : c.primaryDeep,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildTile(PersonalizedMealSuggestion item) {
    final resolvedImg = _resolveUnifiedMealImage(item);
    final linked = widget.resolveRecipe?.call(item);
    return _MealSuggestionTile(
      item: item,
      resolvedImagePath: resolvedImg.imagePath,
      resolvedThumbnailPath: resolvedImg.thumbnailPath,
      resolvedVerificationStatus: resolvedImg.verificationStatus,
      resolvedImageType: resolvedImg.imageType,
      difficulty: linked?.difficulty,
      onOpen: () => widget.onOpenRecipe(item),
      onAddToPlan: () => widget.onAddToWeeklyPlan(item),
    );
  }
}

class _MealSuggestionTile extends StatelessWidget {
  const _MealSuggestionTile({
    required this.item,
    required this.resolvedImagePath,
    required this.resolvedThumbnailPath,
    required this.resolvedVerificationStatus,
    required this.resolvedImageType,
    this.difficulty,
    required this.onOpen,
    required this.onAddToPlan,
  });

  final PersonalizedMealSuggestion item;
  final String resolvedImagePath;
  final String? resolvedThumbnailPath;
  final String? resolvedVerificationStatus;
  final String? resolvedImageType;
  final String? difficulty;
  final VoidCallback onOpen;
  final VoidCallback onAddToPlan;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final glass = context.scGlass.enabled;

    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c.surfaceSecondary.withValues(alpha: glass ? 0.64 : 1.0),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.divider.withValues(alpha: 0.72)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SmartCookFoodImage(
              imagePath: resolvedImagePath,
              thumbnailPath: resolvedThumbnailPath,
              verificationStatus: resolvedVerificationStatus,
              imageType: resolvedImageType,
              title: item.dishName,
              width: 76,
              height: 76,
              borderRadius: 12,
              compact: true,
              fallbackIcon: 'recipe',
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ScTag(item.mealLabel),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          [
                            if (item.estimatedCalories != null)
                              '~${item.estimatedCalories!.round()} kcal',
                            '${item.minutes} phút',
                            if (difficulty != null && difficulty!.trim().isNotEmpty)
                              difficulty!.trim(),
                          ].join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.caption.copyWith(
                            color: c.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.dishName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.h3.copyWith(fontSize: 14.5, height: 1.25),
                  ),
                  if (item.ingredientsPreview.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      item.ingredientsPreview.join(', '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(color: c.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    item.reason,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(
                      color: c.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      InkWell(
                        onTap: onOpen,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: c.surface.withValues(alpha: glass ? 0.85 : 1.0),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.divider),
                          ),
                          child: Text(
                            'Xem công thức',
                            style: t.caption.copyWith(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: onAddToPlan,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: c.primarySoft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.primary.withValues(alpha: 0.42)),
                          ),
                          child: Text(
                            '+ Thực đơn',
                            style: t.caption.copyWith(
                              color: c.isDark ? c.primary : c.primaryDeep,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom Sheet Báo cáo phân tích sức khỏe tổng hợp theo khoảng thời gian (kính Modal chuẩn chống xuyên chữ).
Future<void> showDetailedHealthReportSheet({
  required BuildContext context,
  required HealthReportData report,
  required Future<HealthReportData> Function(String period) onLoadPeriod,
}) {
  return SmartCookBottomSheet.show<void>(
    context: context,
    wrapWithGlassFrame: true,
    maxHeightFactor: 0.90,
    padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
    builder: (_) => _HealthReportSheetContent(
      initialReport: report,
      onLoadPeriod: onLoadPeriod,
    ),
  );
}

class _HealthReportSheetContent extends StatefulWidget {
  const _HealthReportSheetContent({
    required this.initialReport,
    required this.onLoadPeriod,
  });

  final HealthReportData initialReport;
  final Future<HealthReportData> Function(String period) onLoadPeriod;

  @override
  State<_HealthReportSheetContent> createState() => _HealthReportSheetContentState();
}

class _HealthReportSheetContentState extends State<_HealthReportSheetContent> {
  late HealthReportData _report;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _report = widget.initialReport;
  }

  Future<void> _switchPeriod(String p) async {
    setState(() => _loading = true);
    try {
      final next = await widget.onLoadPeriod(p);
      if (mounted) {
        setState(() {
          _report = next;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final bmi = _report.bmi;
    final gp = _report.goalProgress;
    final ws = _report.filteredWeightSummary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Header cố định rõ nét (không bị trượt dưới vệt phản chiếu)
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.primarySoft.withValues(alpha: c.isDark ? 0.25 : 0.90),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Center(
                child: SmartCookSvgIcon('chart', size: 18, color: c.primary),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Báo cáo phân tích sức khỏe', style: t.h2.copyWith(fontSize: 18.5)),
                  Text(
                    'Dữ liệu thực tế theo mốc thời gian đã chọn',
                    style: t.caption.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Đóng',
              visualDensity: VisualDensity.compact,
              onPressed: () => Navigator.pop(context),
              icon: SmartCookSvgIcon('close', size: 18, color: c.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 2. Bộ lọc khoảng thời gian
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(right: 8),
          child: Row(
            children: kChartPeriodOptions.map((opt) {
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: SmartCookGlassChip(
                  label: opt.label,
                  selected: _report.period == opt.key,
                  onTap: _loading ? () {} : () => _switchPeriod(opt.key),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        Divider(height: 1, color: c.divider.withValues(alpha: 0.72)),

        // 3. Thân báo cáo cuộn độc lập bên trong modal
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 42),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ReportSummaryRow(
                        label: 'Chỉ số BMI hiện tại',
                        value: bmi != null
                            ? '${bmi.bmi.toStringAsFixed(1)} (${bmi.categoryLabel})'
                            : 'Chưa thiết lập',
                        badgeText: bmi != null && !bmi.adultClassificationApplicable
                            ? 'An toàn đặc biệt'
                            : null,
                      ),
                      _ReportSummaryRow(
                        label: 'Biến động cân nặng (${_report.periodLabel})',
                        value: ws.totalEntries == 0
                            ? 'Chưa có dữ liệu trong khoảng thời gian này'
                            : '${ws.startWeightKg?.toStringAsFixed(1) ?? '-'} → ${ws.latestWeightKg?.toStringAsFixed(1) ?? '-'} kg (${ws.totalChangeKg != null ? '${ws.totalChangeKg! > 0 ? '+' : ''}${ws.totalChangeKg!.toStringAsFixed(1)} kg' : ''})',
                      ),
                      if (gp != null)
                        _ReportSummaryRow(
                          label: 'Tiến trình mục tiêu',
                          value: gp.targetWeightKg != null
                              ? '${gp.progressPercent.round()}% • Mục tiêu ${gp.targetWeightKg!.toStringAsFixed(1)} kg'
                              : gp.weightGoalLabel,
                          progressRatio: gp.targetWeightKg != null
                              ? (gp.progressPercent / 100.0).clamp(0.0, 1.0)
                              : null,
                        ),
                      _ReportSummaryRow(
                        label: 'Nhu cầu năng lượng tham khảo',
                        value: _report.safetyRestrictionActive
                            ? '${_report.recommendedDailyCalories} kcal/ngày (Chế độ an toàn)'
                            : 'BMR ~${_report.bmrKcal.round()} kcal • TDEE ~${_report.tdeeKcal.round()} kcal • Mục tiêu ${_report.recommendedDailyCalories} kcal/ngày',
                      ),
                      _ReportSummaryRow(
                        label: 'Phân bổ Macro tham khảo',
                        value:
                            'Đạm ${_report.recommendedProteinG.round()}g • Carb ${_report.recommendedCarbG.round()}g • Béo ${_report.recommendedFatG.round()}g',
                      ),
                      _ReportSummaryRow(
                        label: 'Nhật ký vận động (${_report.periodLabel})',
                        value:
                            '${_report.activitySummary.totalSessions} buổi • ${_report.activitySummary.totalMinutes} phút • ~${_report.activitySummary.totalEstimatedCaloriesKcal.round()} kcal (ước tính)',
                      ),
                      if (_report.calorieNote.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          _report.calorieNote,
                          style: t.caption.copyWith(color: c.textSecondary, height: 1.35),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.surfaceElevated.withValues(alpha: context.scGlass.enabled ? 0.86 : 1.0),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.divider.withValues(alpha: 0.72)),
                        ),
                        child: Text(
                          BmiEvaluation.defaultDisclaimer,
                          style: t.caption.copyWith(
                            color: c.textSecondary,
                            fontStyle: FontStyle.italic,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),

        const SizedBox(height: 10),
        SmartCookButton(
          label: 'Đóng báo cáo',
          secondary: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

class _ReportSummaryRow extends StatelessWidget {
  const _ReportSummaryRow({
    required this.label,
    required this.value,
    this.badgeText,
    this.progressRatio,
  });

  final String label;
  final String value;
  final String? badgeText;
  final double? progressRatio;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final glass = context.scGlass.enabled;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: (c.isDark ? c.surfaceElevated : c.surface)
              .withValues(alpha: glass ? 0.88 : 1.0),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.divider.withValues(alpha: 0.78)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: t.caption.copyWith(
                      color: c.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (badgeText != null) ...[
                  const SizedBox(width: 6),
                  ScTag(
                    badgeText!,
                    color: c.warning.withValues(alpha: 0.16),
                    textColor: c.warning,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(value, style: t.label.copyWith(fontSize: 13.8, height: 1.3)),
            if (progressRatio != null) ...[
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progressRatio,
                  minHeight: 6,
                  backgroundColor: c.divider.withValues(alpha: 0.55),
                  valueColor: AlwaysStoppedAnimation<Color>(c.primary),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
