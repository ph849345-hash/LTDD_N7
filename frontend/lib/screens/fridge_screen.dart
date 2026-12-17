import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../services/image_capture.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/sc_icon.dart';
import '../widgets/smartcook_media_cache.dart';
import 'recipe_screen.dart';

class FridgeScreen extends StatefulWidget {
  const FridgeScreen({super.key, required this.state});
  final AppState state;

  @override
  State<FridgeScreen> createState() => _FridgeScreenState();
}

class _FridgeScreenState extends State<FridgeScreen> {
  static const List<String> _allCategories = [
    'Rau củ',
    'Trái cây',
    'Thức ăn thừa',
    'Thực phẩm',
    'Thịt & Hải sản',
    'Sữa & Đồ uống',
    'Gia vị',
    'Khác',
  ];

  final picker = ImagePicker();
  String selectedFilter = 'Tất cả';
  bool _prioritizeExpiring = true;
  bool _loadingSuggestions = false;
  bool _loadingLeftoverAi = false;
  List<FridgeRecipeSuggestion> _suggestions = [];
  List<LeftoverDishIdea> _leftoverIdeas = [];
  String? _lastFridgeSignature;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onStateChanged);
    _refreshSuggestions();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    final sig = widget.state.fridgeItems
        .map((e) => '${e.id}:${e.name}:${e.quantity}:${e.expiry.toIso8601String()}')
        .join('|');
    if (sig != _lastFridgeSignature) {
      _lastFridgeSignature = sig;
      _refreshSuggestions();
    } else {
      setState(() {});
    }
  }

  Future<void> _refreshSuggestions() async {
    if (widget.state.fridgeItems.isEmpty) {
      if (mounted) {
        setState(() {
          _suggestions = [];
          _loadingSuggestions = false;
        });
      }
      return;
    }
    if (mounted) setState(() => _loadingSuggestions = true);
    try {
      final list = await widget.state.fetchFridgeSuggestions(
        prioritizeExpiring: _prioritizeExpiring,
      );
      if (mounted) {
        setState(() {
          _suggestions = list;
          _loadingSuggestions = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingSuggestions = false);
    }
  }

  Future<void> _generateLeftoverIdeas() async {
    if (widget.state.fridgeItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hãy thêm hoặc quét nguyên liệu vào tủ lạnh trước nhé!')),
      );
      return;
    }
    setState(() => _loadingLeftoverAi = true);
    try {
      final ideas = await widget.state.fetchLeftoverIdeas();
      if (!mounted) return;
      setState(() {
        _leftoverIdeas = ideas;
        _loadingLeftoverAi = false;
      });
      if (ideas.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chưa tạo được gợi ý lúc này, vui lòng thử lại.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingLeftoverAi = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openIngredientForm({FridgeItem? editing}) async {
    final result = await SmartCookBottomSheet.show<_IngredientFormResult>(
      context: context,
      builder: (_) => _IngredientFormSheet(
        editing: editing,
        categories: _allCategories,
        picker: picker,
      ),
    );
    if (result == null || !mounted) return;

    try {
      if (editing == null) {
        await widget.state.addFridgeItem(result.item, imageFile: result.imageFile);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Đã lưu "${result.item.name}" vào tủ lạnh.')),
          );
        }
      } else {
        editing.name = result.item.name;
        editing.quantity = result.item.quantity;
        editing.unit = result.item.unit;
        editing.category = result.item.category;
        editing.addedDate = result.item.addedDate;
        editing.expiry = result.item.expiry;
        await widget.state.updateFridgeItem(
          editing,
          imageFile: result.imageFile,
          clearImage: result.clearImage,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Đã cập nhật "${editing.name}".')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _decreaseItem(FridgeItem item) async {
    if (item.quantity > 1) {
      item.quantity = double.parse((item.quantity - 1).toStringAsFixed(2));
      try {
        await widget.state.updateFridgeItem(item);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
          );
        }
      }
      return;
    }
    final remove = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa nguyên liệu đã dùng hết?'),
        content: Text('Số lượng "${item.name}" sẽ về 0. Bạn có muốn xóa khỏi tủ lạnh không?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Xóa', style: TextStyle(color: ctx.scColors.error)),
          ),
        ],
      ),
    );
    if (remove == true && mounted) {
      await widget.state.removeFridgeItem(item.id);
    }
  }

  Future<void> _increaseItem(FridgeItem item) async {
    item.quantity = double.parse((item.quantity + 1).toStringAsFixed(2));
    try {
      await widget.state.updateFridgeItem(item);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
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

    if (source == null || !mounted) return;
    final picked = await pickSmartCookImage(
      context,
      picker,
      source: source,
      imageQuality: 82,
      maxWidth: 1600,
    );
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
      final detectedItems = await widget.state.recognizeIngredients(picked);
      if (!mounted) return;
      Navigator.pop(context);
      if (detectedItems.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('AI không phát hiện nguyên liệu thực phẩm nào trong ảnh. Hãy thử chụp gần và rõ hơn!'),
          ),
        );
        return;
      }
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
            height: MediaQuery.sizeOf(ctx).height * 0.80,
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
                          Text('Chạm vào nguyên liệu để sửa trước khi lưu', style: t.bodySmall),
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
                    itemBuilder: (_, i) {
                      final item = list[i];
                      final qtyText = item.quantity == item.quantity.roundToDouble()
                          ? item.quantity.toInt().toString()
                          : item.quantity.toString();
                      return SmartCookCard(
                        onTap: () async {
                          final edited = await SmartCookBottomSheet.show<_IngredientFormResult>(
                            context: ctx,
                            builder: (_) => _IngredientFormSheet(
                              editing: item,
                              categories: _allCategories,
                              picker: picker,
                            ),
                          );
                          if (edited != null) {
                            if (edited.imageFile != null) {
                              await SmartCookMediaCache.cacheXFile(edited.imageFile!);
                              edited.item.imageUrl = edited.imageFile!.path;
                            } else if (edited.clearImage) {
                              edited.item.imageUrl = null;
                            }
                            setSheet(() => list[i] = edited.item);
                          }
                        },
                        padding: const EdgeInsets.all(12),
                        backgroundColor: c.background,
                        borderRadius: SmartCookRadius.md,
                        child: Row(
                          children: [
                            SmartCookFoodImage(
                              imagePath: item.resolvedImageUrl,
                              title: item.name,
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
                                  Text(item.name, style: t.label.copyWith(fontSize: 13.5)),
                                  const SizedBox(height: 3),
                                  Text(
                                    '$qtyText ${item.unit}  •  Hạn: ${item.expiry.day}/${item.expiry.month}',
                                    style: t.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Giảm số lượng',
                              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                              padding: EdgeInsets.zero,
                              icon: SmartCookSvgIcon('minus', size: 15, color: c.textSecondary),
                              onPressed: () {
                                if (item.quantity > 1) {
                                  setSheet(() => item.quantity -= 1);
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Tăng số lượng',
                              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                              padding: EdgeInsets.zero,
                              icon: SmartCookSvgIcon('plus', size: 15, color: c.primary),
                              onPressed: () => setSheet(() => item.quantity += 1),
                            ),
                            IconButton(
                              tooltip: 'Xóa',
                              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                              padding: EdgeInsets.zero,
                              icon: SmartCookSvgIcon('close', size: 16, color: c.error),
                              onPressed: () => setSheet(() => list.removeAt(i)),
                            ),
                          ],
                        ),
                      );
                    },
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

  void _openSuggestedRecipe(FridgeRecipeSuggestion s) {
    final recipe = widget.state.recipes.cast<Recipe?>().firstWhere(
          (r) => r != null && (r.id == s.recipeId || r.name == s.name),
          orElse: () => null,
        );
    if (recipe != null) {
      Navigator.push(
        context,
        smartCookPageRoute(context, RecipeDetailScreen(recipe: recipe, state: widget.state)),
      );
      return;
    }
    Navigator.push(
      context,
      smartCookPageRoute(context, RecipeScreen(state: widget.state)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final allItems = widget.state.fridgeItems;
    final expiringItems = allItems.where((i) => i.isExpiringSoon || i.isExpired).toList();
    final filtered = allItems.where((item) {
      if (selectedFilter == 'Tất cả') return true;
      if (selectedFilter == 'Sắp hết hạn') return item.isExpiringSoon || item.isExpired;
      return item.category == selectedFilter;
    }).toList();

    final filterChips = ['Tất cả', 'Sắp hết hạn', ..._allCategories];

    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 10),
            sliver: SliverToBoxAdapter(
              child: SmartCookHeader(
                title: 'Tủ lạnh AI',
                subtitle: 'Quản lý nguyên liệu, hạn sử dụng & gợi ý nấu ngay',
                trailing: Tooltip(
                  message: 'Thêm nguyên liệu thủ công',
                  child: InkWell(
                    onTap: () => _openIngredientForm(),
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

          // Cảnh báo nguyên liệu sắp hết hạn (Chức năng 8)
          if (expiringItems.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
              sliver: SliverToBoxAdapter(
                child: SmartCookCard(
                  padding: const EdgeInsets.all(12),
                  borderRadius: SmartCookRadius.md,
                  backgroundColor: c.warning.withValues(alpha: 0.12),
                  borderColor: c.warning.withValues(alpha: 0.45),
                  child: Row(
                    children: [
                      SmartCookSvgIcon('bell', size: 20, color: c.warning),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Cảnh báo hạn sử dụng (${expiringItems.length} nguyên liệu)',
                              style: t.label.copyWith(color: c.warning, fontSize: 13),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Ưu tiên dùng sớm: ${expiringItems.take(3).map((e) => e.name).join(", ")}${expiringItems.length > 3 ? "..." : ""}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.caption.copyWith(color: c.textPrimary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // AI Scan Button
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 14),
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
                  itemCount: filterChips.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final cat = filterChips[i];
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
            padding: EdgeInsets.fromLTRB(22, 18, 22, 10),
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
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
              sliver: SliverList.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final item = filtered[i];
                  return SmartCookIngredientCard(
                    key: ValueKey('fridge-item-${item.id}'),
                    item: item,
                    onDecrease: () => _decreaseItem(item),
                    onIncrease: () => _increaseItem(item),
                    onEdit: () => _openIngredientForm(editing: item),
                    onDelete: () => widget.state.removeFridgeItem(item.id),
                  );
                },
              ),
            ),

          // Khu vực Gợi ý món ăn từ Tủ lạnh (Chức năng 11, 12, 13)
          if (allItems.isNotEmpty) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 8),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionTitle('Gợi ý nấu từ tủ lạnh'),
                    const SizedBox(height: 8),
                    SmartCookCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      borderRadius: SmartCookRadius.md,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Ưu tiên nguyên liệu sắp hết hạn',
                              style: t.label.copyWith(fontSize: 13),
                            ),
                          ),
                          Switch.adaptive(
                            activeTrackColor: c.primary,
                            value: _prioritizeExpiring,
                            onChanged: (v) {
                              setState(() => _prioritizeExpiring = v);
                              _refreshSuggestions();
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SmartCookButton(
                      label: 'Gợi ý món tận dụng đồ còn dư (AI)',
                      icon: 'spark',
                      secondary: true,
                      loading: _loadingLeftoverAi,
                      onPressed: _loadingLeftoverAi ? null : _generateLeftoverIdeas,
                    ),
                  ],
                ),
              ),
            ),

            if (_leftoverIdeas.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 10),
                sliver: SliverList.separated(
                  itemCount: _leftoverIdeas.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final idea = _leftoverIdeas[i];
                    return SmartCookCard(
                      padding: const EdgeInsets.all(14),
                      borderRadius: SmartCookRadius.md,
                      borderColor: c.primary.withValues(alpha: 0.4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SmartCookSvgIcon('spark', size: 16, color: c.primary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(idea.name, style: t.h3.copyWith(fontSize: 14.5)),
                              ),
                              ScTag('${idea.minutes}p', color: c.primarySoft, textColor: c.primary),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(idea.reason, style: t.bodySmall),
                          if (idea.usedIngredients.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Tận dụng: ${idea.usedIngredients.join(", ")}',
                              style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w600),
                            ),
                          ],
                          if (idea.quickSteps.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(idea.quickSteps, style: t.caption),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),

            if (_loadingSuggestions)
              const SliverPadding(
                padding: EdgeInsets.all(20),
                sliver: SliverToBoxAdapter(child: Center(child: CircularProgressIndicator())),
              )
            else if (_suggestions.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 30),
                sliver: SliverList.separated(
                  itemCount: _suggestions.take(5).length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final s = _suggestions[i];
                    final hasExpiring = s.expiringMatchedIngredients.isNotEmpty;
                    return SmartCookCard(
                      onTap: () => _openSuggestedRecipe(s),
                      padding: const EdgeInsets.all(12),
                      borderRadius: SmartCookRadius.md,
                      child: Row(
                        children: [
                          SmartCookFoodImage(
                            imagePath: SmartCookAssetResolver.recipeImage(s.recipeId, s.name, s.imageUrl),
                            title: s.name,
                            width: 60,
                            height: 60,
                            borderRadius: 12,
                            compact: true,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ScTag(
                                  s.badge,
                                  color: hasExpiring ? c.warning.withValues(alpha: 0.18) : c.primarySoft,
                                  textColor: hasExpiring ? c.warning : (c.isDark ? c.primary : c.primaryDeep),
                                ),
                                const SizedBox(height: 5),
                                Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.h3.copyWith(fontSize: 14)),
                                const SizedBox(height: 3),
                                Text(
                                  'Có sẵn: ${s.matchedIngredients.join(", ")}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.caption.copyWith(color: c.primary),
                                ),
                                if (s.missingIngredients.isNotEmpty)
                                  Text(
                                    'Cần thêm: ${s.missingIngredients.take(3).join(", ")}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.caption,
                                  ),
                              ],
                            ),
                          ),
                          SmartCookSvgIcon('chevron-right', size: 18, color: c.textSecondary),
                        ],
                      ),
                    );
                  },
                ),
              )
            else
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ] else
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _IngredientFormResult {
  const _IngredientFormResult({
    required this.item,
    this.imageFile,
    this.clearImage = false,
  });

  final FridgeItem item;
  final XFile? imageFile;
  final bool clearImage;
}

class _UnitOption {
  const _UnitOption(this.value, this.hint);
  final String value;
  final String hint;
}

class _IngredientFormSheet extends StatefulWidget {
  const _IngredientFormSheet({
    this.editing,
    required this.categories,
    required this.picker,
  });

  final FridgeItem? editing;
  final List<String> categories;
  final ImagePicker picker;

  @override
  State<_IngredientFormSheet> createState() => _IngredientFormSheetState();
}

class _IngredientFormSheetState extends State<_IngredientFormSheet> {
  static const String _customUnitSentinel = '__custom__';

  static const List<_UnitOption> _unitOptions = [
    _UnitOption('bó', 'Rau lá (cần ô, rau muống...)'),
    _UnitOption('quả', 'Trứng, cà chua, bí...'),
    _UnitOption('trái', 'Trái cây (chuối, táo, cam...)'),
    _UnitOption('củ', 'Cà rốt, khoai, hành, tỏi...'),
    _UnitOption('nhánh', 'Rau thơm, hành lá, sả...'),
    _UnitOption('hộp', 'Sữa, đậu hũ, đồ hộp...'),
    _UnitOption('chai', 'Nước mắm, dầu ăn, nước...'),
    _UnitOption('lon', 'Nước ngọt, bia, đồ đóng lon'),
    _UnitOption('hũ', 'Gia vị, mật ong, chao, mắm...'),
    _UnitOption('gói', 'Mì, bột, gia vị, rau đóng gói'),
    _UnitOption('túi', 'Túi thực phẩm'),
    _UnitOption('vỉ', 'Trứng, sữa chua, thịt vỉ'),
    _UnitOption('g', 'Khối lượng nhỏ (gram)'),
    _UnitOption('kg', 'Khối lượng lớn (kilogram)'),
    _UnitOption('ml', 'Thể tích nhỏ'),
    _UnitOption('lít', 'Thể tích lớn'),
    _UnitOption('miếng', 'Thịt, cá, đậu hũ cắt miếng'),
    _UnitOption('lát', 'Thịt/bánh mì thái lát'),
    _UnitOption('khúc', 'Cá, sườn chặt khúc'),
    _UnitOption('con', 'Cá, tôm, gà nguyên con'),
    _UnitOption('đĩa', 'Thức ăn thừa / món đã nấu'),
    _UnitOption('tô', 'Canh, súp, bún còn dư'),
    _UnitOption('chén', 'Cơm nguội, đồ kho còn dư'),
    _UnitOption('phần', 'Suất ăn / phần đồ ăn'),
    _UnitOption('nồi', 'Nồi canh / món hầm'),
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _customUnitCtrl;
  late String _selectedUnit;
  late bool _isCustomUnit;
  late bool _userChangedUnit;
  late String _category;
  late DateTime _purchasedDate;
  late DateTime _expiryDate;

  XFile? _pickedImage;
  Uint8List? _pickedBytes;
  bool _clearCustomImage = false;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _qtyCtrl = TextEditingController(
      text: e == null
          ? '1'
          : (e.quantity == e.quantity.roundToDouble() ? e.quantity.toInt().toString() : e.quantity.toString()),
    );
    _category = (e != null && widget.categories.contains(e.category))
        ? e.category
        : widget.categories.first;

    final initialUnit = (e?.unit.trim().isNotEmpty ?? false)
        ? e!.unit.trim()
        : _defaultUnitForCategory(_category);
    final knownValues = _unitOptions.map((u) => u.value).toSet();
    if (knownValues.contains(initialUnit)) {
      _selectedUnit = initialUnit;
      _isCustomUnit = false;
      _customUnitCtrl = TextEditingController();
    } else {
      _selectedUnit = _customUnitSentinel;
      _isCustomUnit = true;
      _customUnitCtrl = TextEditingController(text: initialUnit);
    }
    _userChangedUnit = e != null;
    _purchasedDate = e?.addedDate ?? DateTime.now();
    _expiryDate = e?.expiry ?? DateTime.now().add(Duration(days: _category == 'Thức ăn thừa' ? 2 : 5));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _customUnitCtrl.dispose();
    super.dispose();
  }

  String _defaultUnitForCategory(String cat, {String name = ''}) {
    final n = name.toLowerCase();
    if (cat == 'Thức ăn thừa') return 'đĩa';
    if (cat == 'Trái cây') return 'trái';
    if (cat == 'Sữa & Đồ uống') return 'hộp';
    if (cat == 'Gia vị') return 'hũ';
    if (cat == 'Thịt & Hải sản') return 'g';
    if (cat == 'Rau củ') {
      if (n.contains('củ') || n.contains('khoai') || n.contains('cà rốt') || n.contains('hành tây') || n.contains('tỏi') || n.contains('gừng')) {
        return 'củ';
      }
      if (n.contains('cà chua') || n.contains('dưa leo') || n.contains('ớt') || n.contains('bí')) {
        return 'quả';
      }
      return 'bó';
    }
    return 'quả';
  }

  String _fmt(DateTime d) => '${d.day}/${d.month}/${d.year}';

  String get _effectiveUnit {
    if (_isCustomUnit) {
      final raw = _customUnitCtrl.text.trim();
      return raw.isEmpty ? 'phần' : raw;
    }
    return _selectedUnit;
  }

  String get _previewImagePath {
    if (_pickedImage != null) return _pickedImage!.path;
    final existingCustom = _clearCustomImage ? null : widget.editing?.imageUrl;
    final previewName = _nameCtrl.text.trim().isEmpty ? _category : _nameCtrl.text.trim();
    return SmartCookAssetResolver.ingredientImage(previewName, existingCustom, category: _category);
  }

  bool get _hasCustomPhoto =>
      _pickedImage != null || (!_clearCustomImage && (widget.editing?.imageUrl?.isNotEmpty ?? false));

  Future<void> _pickPhoto(ImageSource source) async {
    final file = await pickSmartCookImage(
      context,
      widget.picker,
      source: source,
      imageQuality: 80,
      maxWidth: 1024,
    );
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pickedImage = file;
      _pickedBytes = bytes;
      _clearCustomImage = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final isEdit = widget.editing != null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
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
              Text(isEdit ? 'Chỉnh sửa nguyên liệu' : 'Thêm nguyên liệu mới', style: t.h2),
              const SizedBox(height: 14),
              // Xem trước ảnh + tùy chọn chụp/chọn ảnh thật
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.background,
                  borderRadius: BorderRadius.circular(SmartCookRadius.md),
                  border: Border.all(color: c.divider),
                ),
                child: Row(
                  children: [
                    SmartCookFoodImage(
                      imagePath: _previewImagePath,
                      imageBytes: _pickedBytes,
                      title: _nameCtrl.text.trim().isEmpty ? 'Ảnh nguyên liệu' : _nameCtrl.text.trim(),
                      width: 58,
                      height: 58,
                      borderRadius: 14,
                      compact: true,
                      fallbackIcon: 'ingredient',
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _hasCustomPhoto ? 'Ảnh thực phẩm đã chọn' : 'Ảnh tự động theo tên & loại',
                            style: t.label.copyWith(fontSize: 13),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Bạn có thể giữ ảnh gợi ý tự động hoặc chụp/chọn ảnh thật.',
                            style: t.caption,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => _pickPhoto(ImageSource.camera),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: c.primarySoft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SmartCookSvgIcon('camera', size: 13, color: c.primary),
                                      const SizedBox(width: 5),
                                      Text('Chụp ảnh', style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700)),
                                    ],
                                  ),
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => _pickPhoto(ImageSource.gallery),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: c.surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: c.divider),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SmartCookSvgIcon('image', size: 13, color: c.textPrimary),
                                      const SizedBox(width: 5),
                                      Text('Thư viện', style: t.caption.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              ),
                              if (_hasCustomPhoto)
                                InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => setState(() {
                                    _pickedImage = null;
                                    _pickedBytes = null;
                                    _clearCustomImage = true;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: c.error.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text('Mặc định', style: t.caption.copyWith(color: c.error, fontWeight: FontWeight.w600)),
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
              const SizedBox(height: 14),
              SmartCookTextField(
                controller: _nameCtrl,
                label: 'Tên nguyên liệu / món thừa',
                hint: 'Ví dụ: Cần ô, Cà chua, Thịt kho còn dư',
                onChanged: (val) {
                  setState(() {
                    if (!_userChangedUnit && !isEdit) {
                      _selectedUnit = _defaultUnitForCategory(_category, name: val);
                      _isCustomUnit = false;
                    }
                  });
                },
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SmartCookTextField(
                      controller: _qtyCtrl,
                      label: 'Số lượng',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Đơn vị', style: t.label),
                        const SizedBox(height: 7),
                        PopupMenuButton<String>(
                          tooltip: 'Chọn đơn vị tính',
                          color: c.surface,
                          constraints: const BoxConstraints(maxHeight: 320, minWidth: 220),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: c.divider),
                          ),
                          onSelected: (val) {
                            setState(() {
                              _userChangedUnit = true;
                              if (val == _customUnitSentinel) {
                                _selectedUnit = _customUnitSentinel;
                                _isCustomUnit = true;
                              } else {
                                _selectedUnit = val;
                                _isCustomUnit = false;
                              }
                            });
                          },
                          itemBuilder: (_) => [
                            ..._unitOptions.map(
                              (opt) => PopupMenuItem<String>(
                                value: opt.value,
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 52,
                                      child: Text(
                                        opt.value,
                                        style: t.label.copyWith(
                                          color: (!_isCustomUnit && _selectedUnit == opt.value)
                                              ? c.primary
                                              : c.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        opt.hint,
                                        style: t.caption,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const PopupMenuDivider(),
                            PopupMenuItem<String>(
                              value: _customUnitSentinel,
                              child: Text(
                                'Khác (tự nhập)...',
                                style: t.label.copyWith(color: c.primary),
                              ),
                            ),
                          ],
                          child: Container(
                            height: 50,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: c.background,
                              borderRadius: BorderRadius.circular(SmartCookRadius.md),
                              border: Border.all(color: c.divider),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _isCustomUnit
                                        ? (_customUnitCtrl.text.trim().isEmpty ? 'Tự nhập...' : _customUnitCtrl.text.trim())
                                        : _selectedUnit,
                                    style: t.bodyMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                SmartCookSvgIcon('chevron-down', size: 16, color: c.textSecondary),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_isCustomUnit) ...[
                const SizedBox(height: 12),
                SmartCookTextField(
                  controller: _customUnitCtrl,
                  label: 'Nhập đơn vị khác',
                  hint: 'Ví dụ: khay, bịch, nải, nhánh...',
                  onChanged: (_) => setState(() {}),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('Phân loại: ', style: t.label),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: _category,
                      underline: const SizedBox(),
                      dropdownColor: c.surface,
                      items: widget.categories
                          .map((e) => DropdownMenuItem(value: e, child: Text(e, style: t.bodyMedium)))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _category = v;
                          if (!_userChangedUnit && !isEdit) {
                            _selectedUnit = _defaultUnitForCategory(_category, name: _nameCtrl.text);
                            _isCustomUnit = false;
                          }
                          if (!isEdit && _category == 'Thức ăn thừa') {
                            _expiryDate = DateTime.now().add(const Duration(days: 2));
                          }
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: Text('Ngày mua / cất tủ', style: t.label)),
                  TextButton.icon(
                    icon: SmartCookSvgIcon('calendar', size: 16, color: c.textSecondary),
                    label: Text(_fmt(_purchasedDate), style: t.label.copyWith(color: c.textPrimary)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        firstDate: DateTime.now().subtract(const Duration(days: 365)),
                        lastDate: DateTime.now().add(const Duration(days: 7)),
                        initialDate: _purchasedDate,
                      );
                      if (d != null && mounted) setState(() => _purchasedDate = d);
                    },
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(child: Text('Hạn sử dụng', style: t.label)),
                  TextButton.icon(
                    icon: SmartCookSvgIcon('calendar', size: 16, color: c.primary),
                    label: Text(_fmt(_expiryDate), style: t.label.copyWith(color: c.primary)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        firstDate: DateTime.now().subtract(const Duration(days: 30)),
                        lastDate: DateTime.now().add(const Duration(days: 730)),
                        initialDate: _expiryDate,
                      );
                      if (d != null && mounted) setState(() => _expiryDate = d);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SmartCookButton(
                label: isEdit ? 'Lưu thay đổi' : 'Lưu vào tủ lạnh',
                icon: 'check',
                onPressed: () {
                  final cleanName = _nameCtrl.text.trim();
                  if (cleanName.isEmpty) return;
                  final parsedQty = double.tryParse(_qtyCtrl.text.replaceAll(',', '.')) ?? 1.0;
                  final safeQty = parsedQty > 0 ? parsedQty : 1.0;
                  Navigator.pop(
                    context,
                    _IngredientFormResult(
                      item: FridgeItem(
                        id: widget.editing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
                        name: cleanName,
                        quantity: safeQty,
                        unit: _effectiveUnit,
                        category: _category,
                        addedDate: _purchasedDate,
                        expiry: _expiryDate,
                        imageUrl: _clearCustomImage ? null : widget.editing?.imageUrl,
                      ),
                      imageFile: _pickedImage,
                      clearImage: _clearCustomImage,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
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
