import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/sc_icon.dart';

class FridgeScreen extends StatefulWidget {
  const FridgeScreen({super.key, required this.state});
  final AppState state;

  @override
  State<FridgeScreen> createState() => _FridgeScreenState();
}

class _FridgeScreenState extends State<FridgeScreen> {
  final picker = ImagePicker();
  String selectedFilter = 'Tất cả';

  Future<void> _addItem() async {
    final name = TextEditingController();
    final qty = TextEditingController(text: '1');
    final unit = TextEditingController(text: 'phần');
    String category = 'Rau củ';
    DateTime expiry = DateTime.now().add(const Duration(days: 5));

    final ok = await SmartCookBottomSheet.show<bool>(
      context: context,
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return StatefulBuilder(
          builder: (ctx, setSheet) => Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(color: c.divider, borderRadius: BorderRadius.circular(5)),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text('Thêm nguyên liệu mới', style: t.h2),
                  const SizedBox(height: 16),
                  SmartCookTextField(controller: name, label: 'Tên nguyên liệu', hint: 'Ví dụ: Ức gà, Cà chua'),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(child: SmartCookTextField(controller: qty, label: 'Số lượng', keyboardType: TextInputType.number)),
                      const SizedBox(width: 12),
                      Expanded(child: SmartCookTextField(controller: unit, label: 'Đơn vị', hint: 'g, quả, hộp, bó')),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text('Phân loại: ', style: t.label),
                      const SizedBox(width: 10),
                      DropdownButton<String>(
                        value: category,
                        underline: const SizedBox(),
                        dropdownColor: c.surface,
                        items: ['Rau củ', 'Thực phẩm', 'Sữa', 'Gia vị', 'Khác']
                            .map((e) => DropdownMenuItem(value: e, child: Text(e, style: t.bodyMedium)))
                            .toList(),
                        onChanged: (v) => setSheet(() => category = v ?? category),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: Text('Hạn sử dụng', style: t.label)),
                      TextButton.icon(
                        icon: SmartCookSvgIcon('calendar', size: 16, color: c.primary),
                        label: Text(
                          '${expiry.day}/${expiry.month}/${expiry.year}',
                          style: t.label.copyWith(color: c.primary),
                        ),
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 730)),
                            initialDate: expiry,
                          );
                          if (d != null) setSheet(() => expiry = d);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SmartCookButton(
                    label: 'Lưu vào tủ lạnh',
                    icon: 'check',
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (ok == true && name.text.trim().isNotEmpty) {
      final parsed = double.tryParse(qty.text.replaceAll(',', '.')) ?? 1;
      try {
        await widget.state.addFridgeItem(FridgeItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: name.text.trim(),
          quantity: parsed,
          unit: unit.text.trim().isEmpty ? 'phần' : unit.text.trim(),
          category: category,
          addedDate: DateTime.now(),
          expiry: expiry,
        ));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Đã lưu "${name.text.trim()}" vào tủ lạnh.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
          );
        }
      }
    }
    name.dispose();
    qty.dispose();
    unit.dispose();
  }

  Future<void> _scanImage() async {
    final c = context.scColors;
    final t = context.scText;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Wrap(
            children: [
              ListTile(
                leading: SmartCookSvgIcon('camera', color: c.primary),
                title: Text('Chụp ảnh tủ lạnh bằng Camera', style: t.label),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: SmartCookSvgIcon('image', color: c.primary),
                title: Text('Chọn ảnh từ thư viện', style: t.label),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;
    final picked = await picker.pickImage(source: source, imageQuality: 82, maxWidth: 1600);
    if (picked == null || !mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(strokeWidth: 2.5, color: c.primary),
            const SizedBox(width: 18),
            Expanded(
              child: Text('AI đang nhận diện nguyên liệu...', style: t.bodyMedium),
            ),
          ],
        ),
      ),
    );

    try {
      final detectedItems = await widget.state.recognizeIngredients(File(picked.path));
      if (!mounted) return;
      Navigator.pop(context);
      _showConfirmationSheet(detectedItems);
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  void _showConfirmationSheet(List<FridgeItem> items) {
    final list = List<FridgeItem>.from(items);
    SmartCookBottomSheet.show(
      context: context,
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return StatefulBuilder(
          builder: (ctx, setSheet) => Container(
            height: MediaQuery.sizeOf(ctx).height * 0.78,
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(color: c.divider, borderRadius: BorderRadius.circular(5)),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(13)),
                      child: Center(child: SmartCookSvgIcon('ai', color: c.primary, size: 20)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Kết quả nhận diện AI', style: t.h2),
                          Text('Kiểm tra và xác nhận trước khi lưu vào tủ lạnh', style: t.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => SmartCookCard(
                      padding: const EdgeInsets.all(12),
                      backgroundColor: c.background,
                      borderRadius: SmartCookRadius.md,
                      child: Row(
                        children: [
                          SmartCookFoodImage(
                            imagePath: list[i].resolvedImageUrl,
                            title: list[i].name,
                            width: 44,
                            height: 44,
                            borderRadius: 12,
                            compact: true,
                            fallbackIcon: 'ingredient',
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(list[i].name, style: t.label.copyWith(fontSize: 13.5)),
                                const SizedBox(height: 3),
                                Text(
                                  '${list[i].quantity} ${list[i].unit}  •  Hạn: ${list[i].expiry.day}/${list[i].expiry.month}',
                                  style: t.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: SmartCookSvgIcon('close', size: 16, color: c.error),
                            onPressed: () => setSheet(() => list.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SmartCookButton(
                  label: 'Xác nhận & Lưu ${list.length} nguyên liệu',
                  icon: 'check',
                  onPressed: list.isEmpty
                      ? null
                      : () async {
                          Navigator.pop(ctx);
                          await widget.state.saveConfirmedIngredients(list);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Đã lưu ${list.length} nguyên liệu vào tủ lạnh thành công!')),
                            );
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

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final allItems = widget.state.fridgeItems;
    final filtered = allItems.where((item) {
      if (selectedFilter == 'Tất cả') return true;
      if (selectedFilter == 'Sắp hết hạn') return item.isExpiringSoon || item.isExpired;
      return item.category == selectedFilter;
    }).toList();

    final categories = ['Tất cả', 'Sắp hết hạn', 'Rau củ', 'Thực phẩm', 'Sữa'];

    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 10),
            sliver: SliverToBoxAdapter(
              child: SmartCookHeader(
                title: 'Tủ lạnh AI',
                subtitle: 'Quản lý nguyên liệu và cảnh báo hạn sử dụng',
                trailing: InkWell(
                  onTap: _addItem,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Center(
                      child: SmartCookSvgIcon('plus', color: c.primary, size: 20),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 3 Stat Badges
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  _StatBadge(label: 'Tổng số', value: '${allItems.length}', color: c.primary),
                  const SizedBox(width: 10),
                  _StatBadge(label: 'Sắp hết hạn', value: '${widget.state.expiringCount}', color: c.warning),
                  const SizedBox(width: 10),
                  _StatBadge(label: 'Đã hết hạn', value: '${widget.state.expiredCount}', color: c.error),
                ],
              ),
            ),
          ),

          // AI Scan Button
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
            sliver: SliverToBoxAdapter(
              child: SmartCookButton(
                label: 'Chụp ảnh tủ lạnh nhận diện AI',
                icon: 'camera',
                onPressed: _scanImage,
              ),
            ),
          ),

          // Category Filters
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final cat = categories[i];
                    final active = selectedFilter == cat;
                    return InkWell(
                      onTap: () => setState(() => selectedFilter = cat),
                      borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                      child: AnimatedContainer(
                        duration: context.scMotion.ms(180),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: active ? c.primary : c.surface,
                          borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                          border: Border.all(color: active ? c.primary : c.divider),
                        ),
                        child: Center(
                          child: Text(
                            cat,
                            style: t.caption.copyWith(
                              color: active ? c.buttonPrimaryFg : c.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          const SliverPadding(
            padding: EdgeInsets.fromLTRB(22, 20, 22, 10),
            sliver: SliverToBoxAdapter(child: SectionTitle('Danh sách nguyên liệu')),
          ),

          if (filtered.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: 22),
              sliver: SliverToBoxAdapter(
                child: SmartCookEmptyState(
                  title: 'Không có nguyên liệu nào',
                  description: 'Tủ lạnh chưa có nguyên liệu trong mục này. Hãy thêm mới hoặc quét ảnh AI nhé!',
                  icon: 'fridge',
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 30),
              sliver: SliverList.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) => SmartCookIngredientCard(
                  item: filtered[i],
                  onDecrease: () {
                    if (filtered[i].quantity > 1) {
                      filtered[i].quantity -= 1;
                      widget.state.updateFridgeItem(filtered[i]);
                    }
                  },
                  onIncrease: () {
                    filtered[i].quantity += 1;
                    widget.state.updateFridgeItem(filtered[i]);
                  },
                  onDelete: () => widget.state.removeFridgeItem(filtered[i].id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return Expanded(
      child: SmartCookCard(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        borderRadius: SmartCookRadius.md,
        child: Column(
          children: [
            Text(value, style: t.h2.copyWith(color: color)),
            const SizedBox(height: 3),
            Text(label, style: t.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
