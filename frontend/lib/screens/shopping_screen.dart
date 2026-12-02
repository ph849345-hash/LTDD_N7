import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';

class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends State<ShoppingScreen> {
  String _filter = 'Tất cả';

  void _showAddItemDialog() {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController(text: '1');
    final unitCtrl = TextEditingController(text: 'kg');
    final priceCtrl = TextEditingController(text: '25000');

    SmartCookBottomSheet.show(
      context: context,
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Thêm món cần mua', style: t.h2),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const SmartCookSvgIcon('close', size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SmartCookTextField(controller: nameCtrl, label: 'Tên thực phẩm / nguyên liệu', hint: 'Ví dụ: Cà chua'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: SmartCookTextField(controller: amountCtrl, label: 'Số lượng', keyboardType: TextInputType.number),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SmartCookTextField(controller: unitCtrl, label: 'Đơn vị', hint: 'kg, bó, quả'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: SmartCookTextField(controller: priceCtrl, label: 'Dự kiến (đ)', keyboardType: TextInputType.number),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SmartCookButton(
                  label: 'Thêm vào danh sách',
                  icon: 'plus',
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    if (name.isNotEmpty) {
                      final amount = double.tryParse(amountCtrl.text) ?? 1.0;
                      final price = int.tryParse(priceCtrl.text) ?? 20000;
                      final unit = unitCtrl.text.trim().isEmpty ? 'món' : unitCtrl.text.trim();
                      Navigator.pop(ctx);
                      await widget.state.addShoppingItem(name, amount, unit, price);
                      if (mounted) {
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Đã thêm "$name" vào danh sách đi chợ.')),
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
  }

  Future<void> _handleTransferToFridge() async {
    final boughtCount = widget.state.shoppingItems.where((e) => e.bought).length;
    if (boughtCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn chưa đánh dấu món nào là "Đã mua".')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nhập vào tủ lạnh?'),
        content: Text('Chuyển $boughtCount món đã mua thành nguyên liệu trong Tủ lạnh thông minh?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Đồng ý'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await widget.state.transferBoughtToFridge();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã chuyển $boughtCount món vào tủ lạnh thành công!')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final allItems = widget.state.shoppingItems;
    final filteredItems = allItems.where((e) {
      if (_filter == 'Cần mua') return !e.bought;
      if (_filter == 'Đã mua') return e.bought;
      return true;
    }).toList();

    final total = widget.state.shoppingTotal;
    final bought = widget.state.boughtTotal;
    final sumAll = total + bought;
    final progress = sumAll > 0 ? (bought / sumAll).clamp(0.0, 1.0) : 0.0;

    return DecorativeScaffold(
      decorationOpacity: 0.75,
      appBar: AppBar(
        title: const Text('Danh sách đi chợ'),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        actions: [
          IconButton(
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
                    Text('Ngân sách đi chợ', style: t.label.copyWith(color: c.primaryDeep)),
                    const Spacer(),
                    ScTag('${allItems.where((e) => !e.bought).length} món cần mua'),
                  ],
                ),
                const SizedBox(height: 6),
                Text('$sumAll đ', style: t.display.copyWith(fontSize: 24, color: c.primaryDeep)),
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Đã chi thực tế: $bought đ', style: t.caption.copyWith(color: c.primary)),
                    Text('Dự kiến còn lại: $total đ', style: t.caption.copyWith(color: c.primaryDeep)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: ['Tất cả', 'Cần mua', 'Đã mua'].map((f) {
              final selected = _filter == f;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(f),
                  selected: selected,
                  onSelected: (_) => setState(() => _filter = f),
                  selectedColor: c.primary,
                  backgroundColor: c.surface,
                  side: BorderSide(color: selected ? c.primary : c.divider),
                  labelStyle: t.caption.copyWith(
                    color: selected ? c.buttonPrimaryFg : c.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          if (filteredItems.isEmpty)
            const SmartCookEmptyState(
              title: 'Không có món nào',
              description: 'Nhấn dấu (+) ở góc trên để thêm đồ cần mua vào danh sách.',
              icon: 'cart',
            )
          else
            ...filteredItems.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SmartCookCard(
                    onTap: () async {
                      await widget.state.toggleBought(item);
                      if (mounted) setState(() {});
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    borderRadius: SmartCookRadius.md,
                    child: Row(
                      children: [
                        AnimatedContainer(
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
                              ? Center(child: SmartCookSvgIcon('check', size: 14, color: c.buttonPrimaryFg))
                              : null,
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
                              Text(
                                item.name,
                                style: t.label.copyWith(
                                  color: item.bought ? c.textSecondary : c.textPrimary,
                                  decoration: item.bought ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text('${item.amount} ${item.unit}', style: t.caption),
                            ],
                          ),
                        ),
                        Text(
                          '${item.actualPrice ?? item.price} đ',
                          style: t.label.copyWith(
                            color: item.bought ? c.textSecondary : c.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
          const SizedBox(height: 18),
          SmartCookButton(
            label: 'Chuyển món đã mua vào Tủ Lạnh',
            icon: 'fridge',
            onPressed: _handleTransferToFridge,
          ),
          const SizedBox(height: 12),
          Text(
            'Sau khi đi chợ xong, nhấn nút trên để SmartCook cập nhật nguyên liệu vào tủ lạnh của bạn.',
            style: t.caption,
          ),
        ],
      ),
    );
  }
}
