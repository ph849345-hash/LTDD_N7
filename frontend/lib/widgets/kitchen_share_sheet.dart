import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/app_theme.dart';
import '../core/kitchen_formatter.dart';
import '../core/meal_planner.dart';
import '../models/app_models.dart';
import '../services/kitchen_platform_service.dart';
import 'common.dart';
import 'liquid_glass.dart';
import 'sc_icon.dart';

enum KitchenShareType { shopping, mealPlan }

/// Bottom Sheet Chia sẻ & Xuất Checklist Đi chợ / Thực đơn tuần
/// dưới dạng Văn bản có định dạng hoặc Ảnh PNG đẹp mắt (RepaintBoundary).
class KitchenShareSheet extends StatefulWidget {
  const KitchenShareSheet._({
    super.key,
    required this.type,
    this.shoppingItems = const [],
    this.mealPlan,
    this.weekMonday,
    this.familyName,
  });

  factory KitchenShareSheet.shopping({
    Key? key,
    required List<ShoppingItem> items,
    String? familyName,
  }) =>
      KitchenShareSheet._(
        key: key,
        type: KitchenShareType.shopping,
        shoppingItems: items,
        familyName: familyName,
      );

  factory KitchenShareSheet.mealPlan({
    Key? key,
    required MealPlanResult plan,
    required DateTime weekMonday,
    String? familyName,
  }) =>
      KitchenShareSheet._(
        key: key,
        type: KitchenShareType.mealPlan,
        mealPlan: plan,
        weekMonday: weekMonday,
        familyName: familyName,
      );

  static Future<void> showShopping(
    BuildContext context, {
    required List<ShoppingItem> items,
    String? familyName,
  }) =>
      SmartCookBottomSheet.show<void>(
        context: context,
        builder: (_) => KitchenShareSheet.shopping(items: items, familyName: familyName),
      );

  static Future<void> showMealPlan(
    BuildContext context, {
    required MealPlanResult plan,
    required DateTime weekMonday,
    String? familyName,
  }) =>
      SmartCookBottomSheet.show<void>(
        context: context,
        builder: (_) => KitchenShareSheet.mealPlan(
          plan: plan,
          weekMonday: weekMonday,
          familyName: familyName,
        ),
      );

  final KitchenShareType type;
  final List<ShoppingItem> shoppingItems;
  final MealPlanResult? mealPlan;
  final DateTime? weekMonday;
  final String? familyName;

  @override
  State<KitchenShareSheet> createState() => _KitchenShareSheetState();
}

class _KitchenShareSheetState extends State<KitchenShareSheet> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  bool _onlyPending = true;
  bool _includePrices = true;
  int? _selectedDayIndex; // null = cả tuần (7 ngày)
  bool _busy = false;

  static const _dayLabels = [
    'Thứ 2',
    'Thứ 3',
    'Thứ 4',
    'Thứ 5',
    'Thứ 6',
    'Thứ 7',
    'Chủ nhật',
  ];

  List<ShoppingItem> get _filteredShopping {
    if (_onlyPending) {
      return widget.shoppingItems.where((e) => !e.bought).toList();
    }
    return widget.shoppingItems;
  }

  String _formatVnd(int v) => NumberFormat('#,###', 'vi_VN').format(v).replaceAll(',', '.');

  String _buildFormattedText() {
    final buf = StringBuffer();
    final family = (widget.familyName != null && widget.familyName!.trim().isNotEmpty)
        ? ' • ${widget.familyName}'
        : '';
    if (widget.type == KitchenShareType.shopping) {
      final items = _filteredShopping;
      buf.writeln('🛒 DANH SÁCH ĐI CHỢ SMARTCOOK$family');
      buf.writeln('Ngày tạo: ${DateFormat('dd/MM/yyyy').format(DateTime.now())}');
      buf.writeln('────────────────────────');
      if (items.isEmpty) {
        buf.writeln('✅ Tất cả nguyên liệu đã mua đủ!');
      } else {
        final byCategory = <String, List<ShoppingItem>>{};
        for (final it in items) {
          final cat = (it.category != null && it.category!.isNotEmpty)
              ? it.category!
              : 'Nguyên liệu chung';
          byCategory.putIfAbsent(cat, () => []).add(it);
        }
        int totalEst = 0;
        for (final entry in byCategory.entries) {
          buf.writeln('\n📦 ${entry.key}:');
          for (final item in entry.value) {
            final mark = item.bought ? '[x]' : '[ ]';
            final qty = KitchenFormatter.formatQuantity(
              item.amount,
              item.unit,
              ingredientName: item.name,
            );
            final priceVal = item.actualPrice ?? item.price;
            totalEst += priceVal;
            final priceSuffix = _includePrices && priceVal > 0 ? ' (~${_formatVnd(priceVal)} đ)' : '';
            buf.writeln('  $mark ${item.name} — $qty$priceSuffix');
          }
        }
        if (_includePrices && totalEst > 0) {
          buf.writeln('\n💰 Tổng dự kiến: ${_formatVnd(totalEst)} đ');
        }
      }
      buf.writeln('\n— Xuất từ Bếp thông minh SmartCook');
      return buf.toString().trim();
    }

    final plan = widget.mealPlan;
    final monday = widget.weekMonday ?? DateTime.now();
    buf.writeln('🍽️ THỰC ĐƠN THÔNG MINH SMARTCOOK$family');
    buf.writeln(
      'Tuần ${DateFormat('dd/MM').format(monday)} – ${DateFormat('dd/MM/yyyy').format(monday.add(const Duration(days: 6)))} (${plan?.members ?? 2} người)',
    );
    buf.writeln('────────────────────────');
    if (plan != null) {
      int totalCost = 0;
      for (int d = 0; d < plan.days.length && d < 7; d++) {
        if (_selectedDayIndex != null && _selectedDayIndex != d) continue;
        final meals = plan.days[d];
        final dayDate = monday.add(Duration(days: d));
        buf.writeln('\n📅 ${_dayLabels[d]} (${DateFormat('dd/MM').format(dayDate)}):');
        if (meals.isEmpty) {
          buf.writeln('  • Chưa lên món');
          continue;
        }
        for (final m in meals) {
          totalCost += m.cost;
          final price = _includePrices && m.cost > 0 ? ' • ~${_formatVnd(m.cost)} đ' : '';
          buf.writeln('  • ${m.slot.label}: ${m.recipe.name} (${m.recipe.minutes}p$price)');
        }
      }
      if (_includePrices && totalCost > 0) {
        buf.writeln('\n💰 Tổng chi phí dự kiến: ${_formatVnd(totalCost)} đ');
      }
    }
    buf.writeln('\n— Xuất từ Bếp thông minh SmartCook');
    return buf.toString().trim();
  }

  Future<void> _copyText() async {
    final txt = _buildFormattedText();
    await Clipboard.setData(ClipboardData(text: txt));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã sao chép checklist có định dạng vào Clipboard!')),
    );
  }

  Future<void> _shareFormattedText() async {
    setState(() => _busy = true);
    try {
      final txt = _buildFormattedText();
      final subject = widget.type == KitchenShareType.shopping
          ? 'Danh sách đi chợ SmartCook'
          : 'Thực đơn SmartCook';
      final ok = await smartCookKitchenPlatform.shareText(subject: subject, text: txt);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Đã mở hộp thoại chia sẻ văn bản!'
                : 'Đã sao chép vào Clipboard để bạn dán vào Zalo / Messenger!',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPngCard() async {
    setState(() => _busy = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final boundary = _cardBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('Không tìm thấy vùng kết xuất ảnh.');
      }
      final ui.Image image = await boundary.toImage(pixelRatio: 2.5);
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Không thể mã hóa ảnh PNG.');
      }
      final bytes = byteData.buffer.asUint8List();
      final fileName = widget.type == KitchenShareType.shopping
          ? 'smartcook_di_cho_${DateFormat('yyyyMMdd').format(DateTime.now())}.png'
          : 'smartcook_thuc_don_${DateFormat('yyyyMMdd').format(DateTime.now())}.png';
      final ok = await smartCookKitchenPlatform.shareImage(
        bytes: bytes,
        fileName: fileName,
        caption: widget.type == KitchenShareType.shopping
            ? 'Danh sách đi chợ SmartCook'
            : 'Thực đơn gia đình SmartCook',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Đã xuất ảnh PNG thành công!'
                : 'Đã chụp ảnh thẻ chia sẻ (${(bytes.length / 1024).round()} KB).',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể xuất ảnh PNG: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final isShopping = widget.type == KitchenShareType.shopping;

    return SmartCookGlassSheetContainer(
      maxHeightFactor: 0.90,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      child: ListView(
        shrinkWrap: true,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: SmartCookSvgIcon('share', size: 20, color: c.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isShopping ? 'Chia sẻ danh sách đi chợ' : 'Xuất & Chia sẻ thực đơn',
                      style: t.h3,
                    ),
                    Text(
                      'Sao chép checklist Zalo/Messenger hoặc xuất ảnh PNG',
                      style: t.caption,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: SmartCookSvgIcon('close', size: 18, color: c.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Tùy chọn lọc nội dung
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (isShopping)
                FilterChip(
                  label: Text('Chỉ món chưa mua', style: t.caption),
                  selected: _onlyPending,
                  onSelected: (v) => setState(() => _onlyPending = v),
                ),
              FilterChip(
                label: Text('Kèm chi phí dự kiến', style: t.caption),
                selected: _includePrices,
                onSelected: (v) => setState(() => _includePrices = v),
              ),
              if (!isShopping && widget.mealPlan != null) ...[
                ChoiceChip(
                  label: Text('Cả tuần', style: t.caption),
                  selected: _selectedDayIndex == null,
                  onSelected: (_) => setState(() => _selectedDayIndex = null),
                ),
                for (int i = 0; i < 7; i++)
                  if (i < widget.mealPlan!.days.length && widget.mealPlan!.days[i].isNotEmpty)
                    ChoiceChip(
                      label: Text(_dayLabels[i], style: t.caption),
                      selected: _selectedDayIndex == i,
                      onSelected: (_) => setState(() => _selectedDayIndex = i),
                    ),
              ],
            ],
          ),
          const SizedBox(height: 14),

          // Thẻ Preview dùng để xuất PNG
          RepaintBoundary(
            key: _cardBoundaryKey,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: c.isDark
                      ? [const Color(0xFF17271E), const Color(0xFF0E1713)]
                      : [const Color(0xFFF3FAF5), const Color(0xFFFFFFFF)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.primary.withValues(alpha: 0.35), width: 1.4),
              ),
              child: isShopping
                  ? _buildShoppingPoster(context)
                  : _buildMealPlanPoster(context),
            ),
          ),
          const SizedBox(height: 14),

          // Các nút hành động chia sẻ
          Row(
            children: [
              Expanded(
                child: SmartCookButton(
                  key: const ValueKey('share-copy-text-btn'),
                  label: 'Sao chép chữ',
                  icon: 'copy',
                  secondary: true,
                  height: 44,
                  onPressed: _busy ? null : _copyText,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SmartCookButton(
                  key: const ValueKey('share-send-text-btn'),
                  label: 'Gửi tin nhắn',
                  icon: 'share',
                  secondary: true,
                  height: 44,
                  onPressed: _busy ? null : _shareFormattedText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SmartCookButton(
            key: const ValueKey('share-export-png-btn'),
            label: 'Xuất & Chia sẻ ảnh PNG',
            icon: 'image',
            onPressed: _busy ? null : _exportPngCard,
          ),
        ],
      ),
    );
  }

  Widget _buildShoppingPoster(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final items = _filteredShopping;
    final total = items.fold<int>(0, (s, e) => s + (e.actualPrice ?? e.price));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SmartCookSvgIcon('shopping', size: 18, color: c.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'DANH SÁCH ĐI CHỢ SMARTCOOK',
                style: t.label.copyWith(color: c.primary, letterSpacing: 0.4),
              ),
            ),
            Text(DateFormat('dd/MM/yyyy').format(DateTime.now()), style: t.caption),
          ],
        ),
        if (widget.familyName != null && widget.familyName!.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(widget.familyName!, style: t.caption),
        ],
        const Divider(height: 18),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text('Đã mua đầy đủ toàn bộ nguyên liệu!', style: t.bodyMedium),
          )
        else
          ...items.take(18).map((item) {
            final qty = KitchenFormatter.formatQuantity(
              item.amount,
              item.unit,
              ingredientName: item.name,
            );
            final priceVal = item.actualPrice ?? item.price;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SmartCookSvgIcon(
                    item.bought ? 'check' : 'plus',
                    size: 13,
                    color: item.bought ? c.success : c.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${item.name} ($qty)',
                      style: t.bodySmall.copyWith(
                        decoration: item.bought ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                  if (_includePrices && priceVal > 0)
                    Text(
                      '${_formatVnd(priceVal)}đ',
                      style: t.caption.copyWith(fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            );
          }),
        if (items.length > 18)
          Text('... và ${items.length - 18} nguyên liệu khác', style: t.caption),
        if (_includePrices && total > 0) ...[
          const Divider(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tổng dự kiến (${items.length} món)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_formatVnd(total)} đ',
                style: t.label.copyWith(color: c.primary, fontSize: 15),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildMealPlanPoster(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final plan = widget.mealPlan;
    final monday = widget.weekMonday ?? DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SmartCookSvgIcon('meal-plan', size: 18, color: c.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'THỰC ĐƠN THÔNG MINH SMARTCOOK',
                style: t.label.copyWith(color: c.primary, letterSpacing: 0.4),
              ),
            ),
            Text(
              '${DateFormat('dd/MM').format(monday)}–${DateFormat('dd/MM').format(monday.add(const Duration(days: 6)))}',
              style: t.caption,
            ),
          ],
        ),
        const Divider(height: 18),
        if (plan == null)
          Text('Chưa có thực đơn tuần.', style: t.bodyMedium)
        else ...[
          for (int d = 0; d < plan.days.length && d < 7; d++)
            if (_selectedDayIndex == null || _selectedDayIndex == d) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_dayLabels[d]} • ${DateFormat('dd/MM').format(monday.add(Duration(days: d)))}',
                      style: t.caption.copyWith(
                        color: c.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (plan.days[d].isEmpty)
                      Text('  Chưa xếp món', style: t.caption)
                    else
                      for (final m in plan.days[d])
                        Padding(
                          padding: const EdgeInsets.only(left: 8, top: 2),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '• ${m.slot.label}: ${m.recipe.name}',
                                  style: t.bodySmall,
                                ),
                              ),
                              if (_includePrices && m.cost > 0)
                                Text(
                                  '${_formatVnd(m.cost)}đ',
                                  style: t.caption,
                                ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ],
        ],
      ],
    );
  }
}
