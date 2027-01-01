import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/kitchen_formatter.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import '../widgets/kitchen_share_sheet.dart';

String _formatShoppingVnd(int amount) {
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

String _formatPriceOrUnknown(ShoppingItem item) {
  if (item.actualPrice != null) return _formatShoppingVnd(item.actualPrice!);
  if (item.price <= 0) return 'Chưa rõ giá';
  return _formatShoppingVnd(item.price);
}

class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingSubstitute {
  const _ShoppingSubstitute(this.name, this.discountPercent, this.factor);
  final String name;
  final int discountPercent;
  final double factor;
}

const Map<String, List<_ShoppingSubstitute>> _cheaperSubstitutesMap = {
  'thịt bò': [
    _ShoppingSubstitute('Thịt heo nạc', 35, 0.65),
    _ShoppingSubstitute('Ức gà tươi', 35, 0.65),
  ],
  'cá hồi': [
    _ShoppingSubstitute('Cá basa fillet', 50, 0.50),
    _ShoppingSubstitute('Cá thu', 50, 0.50),
  ],
  'tôm': [
    _ShoppingSubstitute('Trứng gà', 45, 0.55),
    _ShoppingSubstitute('Đậu hũ non', 45, 0.55),
  ],
  'kem tươi': [
    _ShoppingSubstitute('Sữa tươi không đường', 40, 0.60),
  ],
  'kem béo': [
    _ShoppingSubstitute('Sữa tươi không đường', 40, 0.60),
  ],
  'bơ lạt': [
    _ShoppingSubstitute('Dầu thực vật', 50, 0.50),
  ],
  'nấm đùi gà': [
    _ShoppingSubstitute('Nấm rơm', 30, 0.70),
  ],
  'mì ý': [
    _ShoppingSubstitute('Bún tươi', 40, 0.60),
  ],
  'thịt gà': [
    _ShoppingSubstitute('Đậu hũ trắng', 45, 0.55),
    _ShoppingSubstitute('Trứng gà tươi', 35, 0.65),
  ],
  'sườn': [
    _ShoppingSubstitute('Thịt heo nạc vai', 30, 0.70),
  ],
  'phô mai': [
    _ShoppingSubstitute('Đậu hũ non', 50, 0.50),
  ],
  'sữa tươi': [
    _ShoppingSubstitute('Sữa đậu nành không đường', 30, 0.70),
  ],
};

class _ShoppingScreenState extends State<ShoppingScreen> {
  String _filter = 'Tất cả';
  final Set<String> _expandedGroups = {};
  int _sig = 0;

  int _computeSignature() {
    final s = widget.state;
    return Object.hash(
      s.shoppingItems.length,
      Object.hashAll(
        s.shoppingItems.map((i) => Object.hash(
              i.id,
              i.name,
              i.bought,
              i.price,
              i.actualPrice,
              i.amount,
              i.unit,
              i.sourceNote,
            )),
      ),
      s.fridgeItems.length,
      s.pendingOfflineOpsCount,
      s.learnedPrices.length,
      Object.hashAll(
        s.learnedPrices.map(
          (lp) => Object.hash(lp.normalizedName, lp.latestUnitPriceVnd, lp.sampleCount),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _sig = _computeSignature();
    widget.state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    final next = _computeSignature();
    if (next != _sig) {
      _sig = next;
      setState(() {});
    }
  }

  Future<void> _showAddItemDialog() async {
    final addedName = await SmartCookBottomSheet.show<String>(
      context: context,
      builder: (_) => _AddShoppingItemSheet(state: widget.state),
    );
    if (addedName != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã thêm "$addedName" vào danh sách đi chợ.')),
      );
    }
  }

  Future<void> _showCleanupDialog() async {
    final c = context.scColors;
    final allCount = widget.state.shoppingItems.length;
    final boughtCount = widget.state.shoppingItems.where((e) => e.bought).length;
    if (allCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Danh sách đi chợ đang trống.')),
      );
      return;
    }

    final choice = await SmartCookDialog.show<String>(
      context: context,
      icon: 'trash',
      title: 'Dọn danh sách đi chợ',
      content: Text(
        'Hiện có $allCount nguyên liệu ($boughtCount đã mua). Bạn muốn xóa mục nào?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        if (boughtCount > 0)
          TextButton(
            onPressed: () => Navigator.pop(context, 'bought'),
            child: Text('Xóa $boughtCount món đã mua'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context, 'all'),
          child: Text('Xóa tất cả ($allCount)', style: TextStyle(color: c.error)),
        ),
      ],
    );

    if (choice == null || !mounted) return;
    try {
      await widget.state.clearShoppingItems(boughtOnly: choice == 'bought');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            choice == 'bought'
                ? 'Đã xóa các món đã mua khỏi danh sách đi chợ.'
                : 'Đã dọn sạch toàn bộ danh sách đi chợ!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _confirmDeleteGroup(String groupTitle, List<ShoppingItem> items) async {
    final confirmed = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'trash',
      title: 'Xóa nhóm "$groupTitle"?',
      content: Text(
        'Xóa toàn bộ ${items.length} nguyên liệu thuộc nhóm "$groupTitle" khỏi danh sách đi chợ?',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text('Xóa ${items.length} món', style: TextStyle(color: context.scColors.error)),
        ),
      ],
    );
    if (confirmed != true || !mounted) return;
    await widget.state.removeShoppingGroup(items);
    _expandedGroups.remove(groupTitle);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã xóa ${items.length} nguyên liệu trong nhóm "$groupTitle".')),
    );
  }

  Future<void> _handleTransferToFridge() async {
    final boughtCount = widget.state.shoppingItems.where((e) => e.bought).length;
    if (boughtCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn chưa tích chọn món nào là "Đã mua".')),
      );
      return;
    }

    final confirmed = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'fridge',
      title: 'Nhập vào tủ lạnh?',
      content: Text('Chuyển $boughtCount món đã mua thành nguyên liệu trong Tủ lạnh thông minh?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Đồng ý'),
        ),
      ],
    );

    if (confirmed == true && mounted) {
      await widget.state.transferBoughtToFridge();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã chuyển $boughtCount món vào tủ lạnh thành công!')),
        );
      }
    }
  }

  List<_ShoppingSubstitute> _substitutesFor(String itemName) {
    final lower = itemName.toLowerCase();
    for (final entry in _cheaperSubstitutesMap.entries) {
      if (lower.contains(entry.key)) {
        return entry.value;
      }
    }
    return const [
      _ShoppingSubstitute('Đậu hũ trắng', 40, 0.60),
      _ShoppingSubstitute('Trứng gà tươi', 35, 0.65),
    ];
  }

  Future<void> _showActualPriceDialog(ShoppingItem item) async {
    final initialVal = item.actualPrice ?? (item.price > 0 ? item.price : null);
    final ctrl = TextEditingController(
      text: initialVal != null ? initialVal.toString() : '',
    );
    final result = await SmartCookDialog.show<int?>(
      context: context,
      icon: 'shopping',
      title: 'Nhập giá thực tế',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${item.name} • Dự kiến: ${item.price <= 0 ? 'Chưa rõ giá' : _formatShoppingVnd(item.price)}',
            style: context.scText.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Giá thực tế (VNĐ)',
              hintText: 'Ví dụ: 55000',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        if (item.actualPrice != null)
          TextButton(
            onPressed: () => Navigator.pop(context, -1),
            child: const Text('Xóa giá thực tế'),
          ),
        ElevatedButton(
          onPressed: () {
            final parsed = int.tryParse(ctrl.text.replaceAll(RegExp(r'[^0-9]'), ''));
            if (parsed == null) {
              Navigator.pop(context);
            } else {
              Navigator.pop(context, parsed);
            }
          },
          child: const Text('Lưu'),
        ),
      ],
    );
    ctrl.dispose();
    if (result == null || !mounted) return;
    await widget.state.updateShoppingItemPrice(item, result < 0 ? null : result);
  }

  Future<void> _showSubstituteSheet(ShoppingItem item) async {
    final subs = _substitutesFor(item.name);
    await SmartCookBottomSheet.show<void>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Thay thế rẻ hơn cho ${item.name}', style: t.h3),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const SmartCookSvgIcon('close', size: 18),
                  ),
                ],
              ),
              Text(
                item.price <= 0
                    ? 'Giá hiện tại: Chưa rõ giá (tiết kiệm ước lượng theo %)'
                    : 'Giá hiện tại: ${_formatShoppingVnd(item.price)}',
                style: t.caption,
              ),
              const SizedBox(height: 12),
              ...subs.map((sub) {
                final int lowerPrice = item.price <= 0
                    ? 0
                    : (((item.price * sub.factor) / 1000).round() * 1000)
                        .clamp(1000, item.price < 1000 ? 1000 : item.price);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SmartCookCard(
                    onTap: () async {
                      Navigator.pop(ctx);
                      await widget.state.replaceShoppingItemWithSubstitute(
                        item,
                        sub.name,
                        lowerPrice,
                      );
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Đã thay bằng ${sub.name} (${_formatShoppingVnd(lowerPrice)}).',
                            ),
                          ),
                        );
                      }
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(sub.name, style: t.label),
                              const SizedBox(height: 2),
                              Text(
                                'Tiết kiệm khoảng ${sub.discountPercent}%',
                                style: t.caption.copyWith(color: c.success, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          _formatShoppingVnd(lowerPrice),
                          style: t.label.copyWith(color: c.primary),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
        );
      },
    );
  }

  Future<void> _handleDeductFridge() async {
    final removed = await widget.state.deductFridgeMatchesFromShopping();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã trừ $removed nguyên liệu có sẵn trong tủ lạnh.'),
      ),
    );
  }

  /// Nhóm các nguyên liệu theo món ăn / nguồn (Món mới thêm luôn ở đầu).
  Map<String, List<ShoppingItem>> _groupBySource(List<ShoppingItem> items) {
    final groups = <String, List<ShoppingItem>>{};
    for (final item in items) {
      final key = (item.sourceNote != null && item.sourceNote!.trim().isNotEmpty)
          ? item.sourceNote!.trim()
          : 'Nguyên liệu chung / Tự thêm';
      groups.putIfAbsent(key, () => []).add(item);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final allItems = widget.state.shoppingItems;
    final unboughtCount = allItems.where((e) => !e.bought).length;
    final boughtCount = allItems.length - unboughtCount;
    final filteredItems = allItems.where((e) {
      if (_filter == 'Cần mua') return !e.bought;
      if (_filter == 'Đã mua') return e.bought;
      return true;
    }).toList();

    final remainingCost = widget.state.shoppingTotal;
    final boughtCost = widget.state.boughtTotal;
    final unknownPriceCount =
        allItems.where((e) => e.price <= 0 && e.actualPrice == null).length;
    final effectiveTotal = allItems.fold<int>(0, (sum, item) => sum + (item.actualPrice ?? item.price));
    final progress = (remainingCost + boughtCost) > 0
        ? (boughtCost / (remainingCost + boughtCost)).clamp(0.0, 1.0)
        : 0.0;
    final weeklyBudget = widget.state.weeklyBudget;
    final overBudget = weeklyBudget > 0 && effectiveTotal > weeklyBudget;
    final budgetPct = weeklyBudget > 0 ? ((effectiveTotal / weeklyBudget) * 100).round() : 0;
    final budgetRatio = weeklyBudget > 0 ? (effectiveTotal / weeklyBudget).clamp(0.0, 1.0) : 0.0;
    final pricedItems = allItems.where((e) => e.actualPrice != null).toList();
    final comparedEstimated = pricedItems.fold<int>(0, (s, e) => s + e.price);
    final comparedActual = pricedItems.fold<int>(0, (s, e) => s + (e.actualPrice ?? e.price));
    final comparedDiff = comparedActual - comparedEstimated;
    final grouped = _groupBySource(filteredItems);

    return DecorativeScaffold(
      decorationOpacity: 0.75,
      appBar: AppBar(
        title: const Text('Danh sách đi chợ'),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        actions: [
          if (allItems.isNotEmpty)
            IconButton(
              key: const ValueKey('shopping-share-btn'),
              tooltip: 'Chia sẻ & Xuất ảnh đi chợ',
              onPressed: () => KitchenShareSheet.showShopping(
                context,
                items: allItems,
              ),
              icon: SmartCookSvgIcon('share', size: 19, color: c.primary),
            ),
          if (allItems.isNotEmpty)
            IconButton(
              tooltip: 'Dọn danh sách đi chợ',
              onPressed: _showCleanupDialog,
              icon: SmartCookSvgIcon('trash', size: 19, color: c.error),
            ),
          IconButton(
            tooltip: 'Thêm nguyên liệu cần mua',
            onPressed: _showAddItemDialog,
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: SmartCookSvgIcon('plus', size: 18, color: c.primary),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(21, 8, 21, 30),
        children: [
          SmartCookCard(
            backgroundColor: c.primarySoft,
            borderColor: c.primary.withValues(alpha: 0.25),
            padding: const EdgeInsets.all(17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tổng chi phí dự tính đi chợ',
                        style: t.label.copyWith(color: c.primaryDeep),
                      ),
                    ),
                    ScTag('Còn thiếu $unboughtCount món cần mua'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  allItems.isNotEmpty && effectiveTotal == 0 && unknownPriceCount == allItems.length
                      ? 'Chưa rõ giá'
                      : _formatShoppingVnd(effectiveTotal),
                  style: t.display.copyWith(fontSize: 24, color: c.primaryDeep),
                ),
                const SizedBox(height: 4),
                Text(
                  allItems.isEmpty
                      ? 'Chưa có nguyên liệu nào. Bạn có thể thêm từ công thức món ăn hoặc nhấn nút (+).'
                      : unknownPriceCount > 0
                          ? 'Còn $unknownPriceCount món chưa rõ giá • Tổng hiện tại tính theo giá đã biết/thực tế (bấm bút để cập nhật).'
                          : 'Tổng ${allItems.length} món (tự cập nhật theo giá thực tế bạn nhập; giá ước lượng chỉ để tham khảo).',
                  style: t.caption.copyWith(color: c.primaryDeep.withValues(alpha: 0.85)),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    color: c.primary,
                    backgroundColor: c.surface,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Đã mua ($boughtCount): ${_formatShoppingVnd(boughtCost)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Còn mua: ${_formatShoppingVnd(remainingCost)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: t.caption.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Budget progress & alert
          if (weeklyBudget > 0)
            overBudget
                ? SmartCookCard(
                    backgroundColor: c.error.withValues(alpha: 0.12),
                    borderColor: c.error.withValues(alpha: 0.5),
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        SmartCookSvgIcon('flame', size: 18, color: c.error),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Vượt ngân sách ${_formatShoppingVnd(effectiveTotal - weeklyBudget)}! (Ngân sách tuần: ${_formatShoppingVnd(weeklyBudget)})',
                            style: t.label.copyWith(color: c.error, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  )
                : SmartCookCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '$budgetPct% ngân sách tuần',
                                style: t.label.copyWith(color: c.primary),
                              ),
                            ),
                            Text(
                              '${_formatShoppingVnd(effectiveTotal)} / ${_formatShoppingVnd(weeklyBudget)}',
                              style: t.caption,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: LinearProgressIndicator(
                            value: budgetRatio,
                            minHeight: 7,
                            color: c.primary,
                            backgroundColor: c.surfaceSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
          if (weeklyBudget > 0) const SizedBox(height: 12),
          // Actual vs Estimated comparison card
          SmartCookCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('So sánh chi phí dự kiến & thực tế', style: t.label),
                const SizedBox(height: 8),
                if (pricedItems.isEmpty)
                  Text(
                    'Chưa có món nào nhập giá thực tế. Nhấn vào giá của món hàng để nhập giá thực tế.',
                    style: t.caption,
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Dự kiến (${pricedItems.length} món): ${_formatShoppingVnd(comparedEstimated)}',
                          style: t.caption,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Thực tế: ${_formatShoppingVnd(comparedActual)}',
                          textAlign: TextAlign.right,
                          style: t.caption.copyWith(fontWeight: FontWeight.w700, color: c.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    comparedDiff <= 0
                        ? 'Tiết kiệm: ${_formatShoppingVnd(-comparedDiff)} so với dự kiến'
                        : 'Vượt dự kiến: +${_formatShoppingVnd(comparedDiff)}',
                    style: t.label.copyWith(
                      color: comparedDiff <= 0 ? c.success : c.error,
                      fontSize: 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          SmartCookHorizontalStrip.children(
            height: 40,
            spacing: 8,
            selectedIndex: ['Tất cả', 'Cần mua', 'Đã mua'].indexOf(_filter),
            children: ['Tất cả', 'Cần mua', 'Đã mua'].map((f) {
              final selected = _filter == f;
              return Center(
                child: SmartCookGlassChip(
                  label: f,
                  selected: selected,
                  onTap: () => setState(() => _filter = f),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: SmartCookSvgIcon('fridge', size: 15, color: c.primary),
              label: Text(
                'Trừ nguyên liệu đã có trong tủ',
                style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
              ),
              backgroundColor: c.primarySoft,
              side: BorderSide(color: c.primary.withValues(alpha: 0.35)),
              onPressed: _handleDeductFridge,
            ),
          ),
          if (widget.state.pendingOfflineOpsCount > 0) ...[
            const SizedBox(height: 10),
            SmartCookCard(
              key: const ValueKey('shopping-offline-sync-banner'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              borderRadius: SmartCookRadius.md,
              backgroundColor: c.warning.withValues(alpha: 0.12),
              borderColor: c.warning.withValues(alpha: 0.45),
              child: Row(
                children: [
                  SmartCookSvgIcon('spark', size: 17, color: c.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đang lưu ngoại tuyến ${widget.state.pendingOfflineOpsCount} thay đổi — sẽ tự đồng bộ khi có mạng.',
                      style: t.caption.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final synced = await widget.state.syncPendingOfflineOperations();
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            synced > 0
                                ? 'Đã đồng bộ $synced thay đổi ngoại tuyến lên máy chủ.'
                                : 'Chưa kết nối được máy chủ, dữ liệu vẫn đang được giữ an toàn ngoại tuyến.',
                          ),
                        ),
                      );
                    },
                    child: Text('Đồng bộ', style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (filteredItems.isEmpty)
            const SmartCookEmptyState(
              title: 'Danh sách đang trống',
              description:
                  'Bấm "Thêm nguyên liệu thiếu vào Đi chợ" trong chi tiết món ăn hoặc nhấn dấu (+) ở góc trên để thêm đồ cần mua.',
              icon: 'cart',
            )
          else
            ...grouped.entries.expand((entry) {
              final groupTitle = entry.key;
              final groupItems = entry.value;
              final groupSubtotal = groupItems.fold<int>(
                0,
                (sum, item) => sum + (item.actualPrice ?? item.price),
              );
              const int collapsedLimit = 5;
              final isLongGroup = groupItems.length > collapsedLimit;
              final isExpanded = _expandedGroups.contains(groupTitle);
              final visibleItems = (isLongGroup && !isExpanded)
                  ? groupItems.take(collapsedLimit).toList()
                  : groupItems;
              return [
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
                  child: Row(
                    children: [
                      SmartCookSvgIcon(
                        groupTitle.startsWith('Món:') ? 'cooking-pot' : 'cart',
                        size: 15,
                        color: c.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          groupTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.label.copyWith(color: c.textPrimary, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${groupItems.length} món • ${_formatShoppingVnd(groupSubtotal)}',
                        style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w600),
                      ),
                      if (isLongGroup) ...[
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: () => _confirmDeleteGroup(groupTitle, groupItems),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            child: Text(
                              'Xóa nhóm',
                              style: t.caption.copyWith(
                                color: c.error,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ...visibleItems.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SmartCookCard(
                      onTap: () async {
                        await widget.state.toggleBought(item);
                      },
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        borderRadius: SmartCookRadius.md,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: AnimatedContainer(
                                duration: context.scMotion.ms(160),
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: item.bought ? c.primary : c.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: item.bought ? c.primary : c.divider,
                                    width: 1.5,
                                  ),
                                ),
                                child: item.bought
                                    ? Center(
                                        child: SmartCookSvgIcon(
                                          'check',
                                          size: 14,
                                          color: c.buttonPrimaryFg,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            SmartCookFoodImage(
                              imagePath: item.imageUrl,
                              title: item.name,
                              width: 38,
                              height: 38,
                              borderRadius: 10,
                              compact: true,
                              fallbackIcon: 'ingredient',
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.name,
                                          style: t.label.copyWith(
                                            color: item.bought ? c.textSecondary : c.textPrimary,
                                            decoration: item.bought ? TextDecoration.lineThrough : null,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      InkWell(
                                        onTap: () => _showActualPriceDialog(item),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              if (item.actualPrice != null) ...[
                                                Text(
                                                  item.price <= 0
                                                      ? 'Dự kiến: Chưa rõ giá'
                                                      : 'Dự kiến: ${_formatShoppingVnd(item.price)}',
                                                  style: t.caption.copyWith(
                                                    fontSize: 10.5,
                                                    decoration: item.price <= 0
                                                        ? null
                                                        : TextDecoration.lineThrough,
                                                  ),
                                                ),
                                                Text(
                                                  'Thực tế: ${_formatShoppingVnd(item.actualPrice!)}',
                                                  style: t.label.copyWith(
                                                    color: (item.price <= 0 || item.actualPrice! <= item.price)
                                                        ? c.success
                                                        : c.error,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                              ] else
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      _formatPriceOrUnknown(item),
                                                      style: t.label.copyWith(
                                                        color: item.price <= 0
                                                            ? c.warning
                                                            : (item.bought ? c.textSecondary : c.primary),
                                                        fontSize: 13,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    SmartCookSvgIcon('edit', size: 12, color: c.textSecondary),
                                                  ],
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (item.actualPrice == null)
                                    Builder(
                                      builder: (_) {
                                        final lp = widget.state.findLearnedPrice(item.name);
                                        if (lp == null) return const SizedBox.shrink();
                                        final storeText = lp.preferredStore.isNotEmpty
                                            ? ' • ${lp.preferredStore}'
                                            : '';
                                        return Padding(
                                          padding: const EdgeInsets.only(top: 3),
                                          child: Text(
                                            'Giá quen mua: ~${_formatShoppingVnd(lp.avgUnitPriceVnd)}/${lp.unit}$storeText',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.caption.copyWith(
                                              fontSize: 10.5,
                                              color: c.accent,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          KitchenFormatter.formatQuantity(
                                            item.amount,
                                            item.unit,
                                            ingredientName: item.name,
                                          ),
                                          style: t.caption,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Nhập giá thực tế',
                                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                        padding: EdgeInsets.zero,
                                        onPressed: () => _showActualPriceDialog(item),
                                        icon: SmartCookSvgIcon('edit', size: 14, color: c.primary),
                                      ),
                                      IconButton(
                                        tooltip: 'Thay thế rẻ hơn',
                                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                        padding: EdgeInsets.zero,
                                        onPressed: () => _showSubstituteSheet(item),
                                        icon: SmartCookSvgIcon('refresh', size: 14, color: c.accent),
                                      ),
                                      IconButton(
                                        tooltip: 'Xóa món này',
                                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                        padding: EdgeInsets.zero,
                                        onPressed: () => widget.state.removeShoppingItem(item.id),
                                        icon: SmartCookSvgIcon('trash', size: 14, color: c.textSecondary),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ),
                  ),
                ),
                if (isLongGroup)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.primary,
                        side: BorderSide(color: c.primary.withValues(alpha: 0.45)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          if (isExpanded) {
                            _expandedGroups.remove(groupTitle);
                          } else {
                            _expandedGroups.add(groupTitle);
                          }
                        });
                      },
                      icon: Icon(
                        isExpanded ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                      ),
                      label: Text(
                        isExpanded
                            ? 'Thu gọn bớt ($groupTitle)'
                            : 'Xem thêm ${groupItems.length - collapsedLimit} món nữa',
                        style: t.caption.copyWith(
                          color: c.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
              ];
            }),
          const SizedBox(height: 14),
          SmartCookButton(
            label: 'Chuyển món đã mua vào Tủ Lạnh',
            icon: 'fridge',
            onPressed: _handleTransferToFridge,
          ),
          const SizedBox(height: 10),
          Text(
            'Mẹo: Tích vào ô vuông bên trái khi bạn đã mua xong, rồi bấm nút trên để tự động thêm vào Tủ lạnh thông minh.',
            style: t.caption,
          ),
        ],
      ),
    );
  }
}

class _AddShoppingItemSheet extends StatefulWidget {
  const _AddShoppingItemSheet({required this.state});
  final AppState state;

  @override
  State<_AddShoppingItemSheet> createState() => _AddShoppingItemSheetState();
}

class _AddShoppingItemSheetState extends State<_AddShoppingItemSheet> {
  final _nameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController(text: '1');
  final _unitCtrl = TextEditingController(text: 'bó');
  final _priceCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _unknownPrice = false;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _unitCtrl.dispose();
    _priceCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() => _saving = true);
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '.')) ?? 1.0;
    final parsedPrice = int.tryParse(_priceCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final price = _unknownPrice ? 0 : parsedPrice;
    final unit = _unitCtrl.text.trim().isEmpty ? 'phần' : _unitCtrl.text.trim();
    final note = _noteCtrl.text.trim().isEmpty ? 'Tự thêm' : _noteCtrl.text.trim();
    await widget.state.addShoppingItem(name, amount, unit, price, sourceNote: note);
    if (!mounted) return;
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return SmartCookGlassSheetContainer(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
              Row(
                children: [
                  Text('Thêm món cần mua', style: t.h2),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const SmartCookSvgIcon('close', size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SmartCookTextField(
                controller: _nameCtrl,
                label: 'Tên thực phẩm / nguyên liệu',
                hint: 'Ví dụ: Cà chua, Rau cần ô...',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: SmartCookTextField(
                      controller: _amountCtrl,
                      label: 'Số lượng',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SmartCookTextField(
                      controller: _unitCtrl,
                      label: 'Đơn vị',
                      hint: 'bó, quả, g',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: SmartCookTextField(
                      controller: _priceCtrl,
                      enabled: !_unknownPrice,
                      label: _unknownPrice ? 'Chưa rõ giá' : 'Giá dự kiến (đ)',
                      hint: 'Để trống nếu chưa rõ',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              CheckboxListTile(
                value: _unknownPrice,
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text('Chưa rõ giá (nhập giá thực tế sau khi mua)', style: t.bodySmall),
                onChanged: (v) {
                  setState(() {
                    _unknownPrice = v ?? false;
                    if (_unknownPrice) _priceCtrl.clear();
                  });
                },
              ),
              const SizedBox(height: 6),
              SmartCookTextField(
                controller: _noteCtrl,
                label: 'Mua cho món ăn (không bắt buộc)',
                hint: 'Ví dụ: Món: Canh cần ô cá thác lác',
              ),
              const SizedBox(height: 18),
              SmartCookButton(
                label: _saving ? 'Đang lưu...' : 'Thêm vào danh sách',
                icon: 'plus',
                onPressed: _saving ? null : _submit,
              ),
            ],
          ),
        ),
    );
  }
}
