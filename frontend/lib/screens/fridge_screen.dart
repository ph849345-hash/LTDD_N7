import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../models/nutrition_models.dart';
import '../services/image_capture.dart';
import '../services/nutrition_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import '../widgets/scan_overlay.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/smartcook_media_cache.dart';
import 'health_profile_screen.dart';
import 'recipe_screen.dart';

class FridgeScreen extends StatefulWidget {
  const FridgeScreen({super.key, required this.state});
  final AppState state;

  @override
  State<FridgeScreen> createState() => _FridgeScreenState();
}

class _FridgeScreenState extends State<FridgeScreen>
    with AutomaticKeepAliveClientMixin {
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

  static const int _collapsedIngredientLimit = 4;

  final picker = ImagePicker();
  String selectedFilter = 'Tất cả';
  bool _ingredientsExpanded = false;
  bool _staplesExpanded = false;
  bool _prioritizeExpiring = true;
  bool _loadingSuggestions = false;
  bool _loadingLeftoverAi = false;
  List<FridgeRecipeSuggestion> _suggestions = [];
  List<LeftoverDishIdea> _leftoverIdeas = [];
  String? _lastFridgeSignature;
  int _uiSig = 0;
  bool _dismissedAutoCleanupBanner = false;

  @override
  bool get wantKeepAlive => true;

  int _computeUiSignature() {
    final s = widget.state;
    return Object.hash(
      s.fridgeItems.length,
      Object.hashAll(
        s.fridgeItems.map((e) => Object.hash(
              e.id,
              e.name,
              e.quantity,
              e.unit,
              e.category,
              e.expiry.millisecondsSinceEpoch,
              e.totalCalories,
              e.foodId,
            )),
      ),
      s.recipes.length,
      s.savedRecipes.length,
      Object.hashAll(s.pantryStaples.map((p) => Object.hash(p.id, p.inStock))),
      s.lastAutoRemovedExpiredNames.length,
      s.lastFridgeHealthContext?.length,
      s.hasFamilyPersonalization,
    );
  }

  @override
  void initState() {
    super.initState();
    widget.state.purgeExpiredFridgeItemsLocally();
    _uiSig = _computeUiSignature();
    widget.state.addListener(_onStateChanged);
    _refreshSuggestions();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkLostFridgeImage());
  }

  Future<void> _checkLostFridgeImage() async {
    final lost = await recoverLostPickedImage(picker);
    if (lost == null || !mounted) return;
    await _runFridgeAiScanOnFile(lost);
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
      _uiSig = _computeUiSignature();
      _refreshSuggestions();
    } else {
      final nextUiSig = _computeUiSignature();
      if (nextUiSig != _uiSig) {
        _uiSig = nextUiSig;
        setState(() {});
      }
    }
  }

  Future<void> _openAddStapleDialog() async {
    final nameCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: 'chai');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm gia vị nền'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartCookTextField(
              controller: nameCtrl,
              label: 'Tên gia vị / nguyên liệu nền',
              hint: 'VD: Tương ớt, Sa tế, Dầu hào...',
            ),
            const SizedBox(height: 10),
            SmartCookTextField(
              controller: unitCtrl,
              label: 'Đơn vị khi mua bổ sung',
              hint: 'VD: chai, lọ, gói',
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Thêm')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty && mounted) {
      await widget.state.addCustomPantryStaple(
        nameCtrl.text.trim(),
        unit: unitCtrl.text.trim().isEmpty ? 'chai' : unitCtrl.text.trim(),
      );
      setState(() => _staplesExpanded = true);
    }
    nameCtrl.dispose();
    unitCtrl.dispose();
  }

  Widget _buildPantryStaplesCard(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final staples = widget.state.pantryStaples;
    final inStockCount = staples.where((s) => s.inStock).length;

    return SmartCookCard(
      key: const ValueKey('pantry-staples-card'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: const ValueKey('pantry-staples-toggle-btn'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _staplesExpanded = !_staplesExpanded),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: SmartCookSvgIcon('ingredient', size: 18, color: c.primary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tủ gia vị nền luôn có sẵn', style: t.label.copyWith(fontSize: 14)),
                      Text(
                        '$inStockCount/${staples.length} gia vị sẵn có • Tự bỏ qua khỏi mục thiếu',
                        style: t.caption,
                      ),
                    ],
                  ),
                ),
                RotatedBox(
                  quarterTurns: _staplesExpanded ? 2 : 0,
                  child: SmartCookSvgIcon('chevron-down', size: 16, color: c.textSecondary),
                ),
              ],
            ),
          ),
          if (_staplesExpanded) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: staples.map((st) {
                return Container(
                  key: ValueKey('pantry-staple-chip-${st.name}'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: st.inStock
                        ? c.success.withValues(alpha: 0.12)
                        : c.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (st.inStock ? c.success : c.warning).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () => widget.state.togglePantryStaple(st),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SmartCookSvgIcon(
                              st.inStock ? 'check' : 'close',
                              size: 13,
                              color: st.inStock ? c.success : c.warning,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              st.name,
                              style: t.caption.copyWith(
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (st.inStock)
                        GestureDetector(
                          key: ValueKey('pantry-mark-out-${st.name}'),
                          onTap: () async {
                            final msg = await widget.state.markPantryStapleOut(st);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(msg)),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: c.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Vừa hết',
                              style: t.caption.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: c.primary,
                              ),
                            ),
                          ),
                        )
                      else
                        GestureDetector(
                          onTap: () => widget.state.togglePantryStaple(st, inStock: true),
                          child: Text(
                            'Đã mua lại',
                            style: t.caption.copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: c.success,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const ValueKey('pantry-add-custom-btn'),
                onPressed: _openAddStapleDialog,
                icon: SmartCookSvgIcon('plus', size: 15, color: c.primary),
                label: Text(
                  'Thêm gia vị nền',
                  style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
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
        editing.weightGrams = result.item.weightGrams;
        editing.cookingState = result.item.cookingState;
        editing.foodId = result.item.foodId;
        editing.caloriesPer100g = result.item.caloriesPer100g;
        editing.proteinPer100g = result.item.proteinPer100g;
        editing.carbPer100g = result.item.carbPer100g;
        editing.fatPer100g = result.item.fatPer100g;
        editing.fiberPer100g = result.item.fiberPer100g;
        editing.sugarPer100g = result.item.sugarPer100g;
        editing.sodiumMgPer100g = result.item.sodiumMgPer100g;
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
      final previousQty = item.quantity;
      item.quantity = double.parse((item.quantity - 1).toStringAsFixed(2));
      try {
        await widget.state.updateFridgeItem(item);
      } catch (e) {
        item.quantity = previousQty;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
          );
        }
      }
      return;
    }
    final remove = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'trash',
      title: 'Xóa nguyên liệu đã dùng hết?',
      content: Text('Số lượng "${item.name}" sẽ về 0. Bạn có muốn xóa khỏi tủ lạnh không?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text('Xóa', style: TextStyle(color: context.scColors.error)),
        ),
      ],
    );
    if (remove == true && mounted) {
      await widget.state.removeFridgeItem(item.id);
    }
  }

  Future<void> _increaseItem(FridgeItem item) async {
    final previousQty = item.quantity;
    item.quantity = double.parse((item.quantity + 1).toStringAsFixed(2));
    try {
      await widget.state.updateFridgeItem(item);
    } catch (e) {
      item.quantity = previousQty;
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
    final source = await SmartCookBottomSheet.show<ImageSource>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
            child: Text(
              'Mẹo quét chuẩn: mở sáng đèn tủ lạnh, chụp rõ từng ngăn hoặc mở túi để AI phân biệt đồ tươi, đồ sắp hỏng và đồ cần bỏ.',
              style: t.caption,
            ),
          ),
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
    );

    if (source == null || !mounted) return;
    final picked = await pickSmartCookImage(
      context,
      picker,
      source: source,
      imageQuality: 90,
      maxWidth: 1920,
    );
    if (picked == null || !mounted) return;
    await _runFridgeAiScanOnFile(picked);
  }

  Future<void> _runFridgeAiScanOnFile(XFile picked) async {
    final c = context.scColors;
    Uint8List? previewBytes;
    try {
      previewBytes = await picked.readAsBytes();
    } catch (_) {}
    if (!mounted) return;

    var overlayOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: c.isDark ? 0.72 : 0.54),
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        elevation: 0,
        child: SmartCookScanOverlay(
          key: const ValueKey('fridge-scan-overlay'),
          mode: SmartCookScanMode.fridge,
          imageBytes: previewBytes,
          compact: true,
        ),
      ),
    ).then((_) => overlayOpen = false);

    void closeOverlaySafely() {
      if (overlayOpen && mounted && Navigator.of(context).canPop()) {
        overlayOpen = false;
        Navigator.of(context).pop();
      }
    }

    try {
      final detectedItems = await widget.state.recognizeIngredients(picked);
      if (!mounted) return;
      closeOverlaySafely();
      if (detectedItems.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('AI không phát hiện nguyên liệu thực phẩm nào trong ảnh. Hãy thử bật đèn hoặc chụp gần hơn từng ngăn nhé!'),
          ),
        );
        return;
      }
      _showConfirmationSheet(detectedItems);
    } catch (e) {
      if (!mounted) return;
      closeOverlaySafely();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  Future<NutritionFoodItem?> _pickNutritionFood(BuildContext ctx, String initialQuery) async {
    final nutritionApi = NutritionApi(widget.state.api);
    final queryCtrl = TextEditingController(text: initialQuery);
    try {
      List<NutritionFoodItem> results = await nutritionApi.searchFoods(initialQuery, limit: 25);
      bool loading = false;
      if (!ctx.mounted) return null;

      return await SmartCookBottomSheet.show<NutritionFoodItem>(
        context: ctx,
        builder: (sCtx) {
          final c = sCtx.scColors;
          final t = sCtx.scText;
          return StatefulBuilder(
            builder: (sCtx, setPicker) => SmartCookGlassSheetContainer(
              maxHeightFactor: 0.72,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Chọn thực phẩm chuẩn dinh dưỡng (USDA)', style: t.h3),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SmartCookTextField(
                          controller: queryCtrl,
                          label: 'Tìm tên nguyên liệu / gia vị',
                          hint: 'VD: Thịt bò, Trứng gà, Cần ô, Nước mắm...',
                        ),
                      ),
                      const SizedBox(width: 8),
                      SmartCookButton(
                        label: 'Tìm',
                        expand: false,
                        height: 46,
                        onPressed: () async {
                          setPicker(() => loading = true);
                          try {
                            final found = await nutritionApi.searchFoods(queryCtrl.text.trim(), limit: 25);
                            setPicker(() {
                              results = found;
                              loading = false;
                            });
                          } catch (_) {
                            setPicker(() => loading = false);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: loading
                        ? const Center(child: CircularProgressIndicator())
                        : results.isEmpty
                            ? Center(
                                child: Text(
                                  'Không tìm thấy thực phẩm khớp trong kho chuẩn USDA.',
                                  style: t.bodySmall,
                                ),
                              )
                            : ListView.separated(
                                itemCount: results.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                itemBuilder: (_, idx) {
                                  final f = results[idx];
                                  return SmartCookCard(
                                    onTap: () => Navigator.pop(sCtx, f),
                                    padding: const EdgeInsets.all(12),
                                    backgroundColor: c.background,
                                    borderRadius: SmartCookRadius.md,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(f.nameVi, style: t.label),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${f.cookingStateLabel} • ${f.per100g.calories.round()} kcal/100g • Đ ${f.per100g.protein}g • C ${f.per100g.carb}g • B ${f.per100g.fat}g',
                                                style: t.caption.copyWith(color: c.textSecondary),
                                              ),
                                            ],
                                          ),
                                        ),
                                        SmartCookSvgIcon('chevron-right', size: 16, color: c.primary),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } finally {
      queryCtrl.dispose();
    }
  }

  void _showConfirmationSheet(List<FridgeItem> items) {
    final list = List<FridgeItem>.from(items)
      ..sort((a, b) {
        int rank(FridgeItem it) => it.isNearlySpoiled || it.isExpiringSoon ? 0 : (it.isSpoiled ? 2 : 1);
        return rank(a).compareTo(rank(b));
      });
    final selectedFlags = List<bool>.generate(list.length, (i) => !list[i].isSpoiled);
    // Đảm bảo dữ liệu offline Demo vẫn có thông tin USDA thực tế trên 100g
    for (final it in list) {
      if (!it.hasNutritionData && !widget.state.api.isConfigured) {
        final matched = LocalUsdaNutritionHelper.match(
          it.name,
          preferredState: it.category == 'Thức ăn thừa' ? 'chin' : 'song',
        );
        if (matched != null) {
          it.foodId = matched.id;
          it.matchedFoodName = matched.nameVi;
          it.cookingState = matched.cookingState;
          it.weightGrams ??= LocalUsdaNutritionHelper.estimateGrams(it.quantity, it.unit, matched);
          it.weightEstimated = true;
          it.caloriesPer100g = matched.per100g.calories;
          it.proteinPer100g = matched.per100g.protein;
          it.carbPer100g = matched.per100g.carb;
          it.fatPer100g = matched.per100g.fat;
          it.fiberPer100g = matched.per100g.fiber;
          it.sugarPer100g = matched.per100g.sugar;
          it.sodiumMgPer100g = matched.per100g.sodiumMg;
          it.dataSource = matched.dataSource;
        }
      }
    }

    SmartCookBottomSheet.show(
      context: context,
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final selectedItems = <FridgeItem>[
              for (int k = 0; k < list.length; k++)
                if (selectedFlags[k]) list[k],
            ];
            final totalSheetKcal = selectedItems.fold<double>(
              0,
              (sum, e) => sum + (e.totalCalories ?? 0),
            );
            final freshCount = list.where((e) => !e.isSpoiled && !e.isNearlySpoiled && !e.isExpiringSoon).length;
            final nearCount = list.where((e) => !e.isSpoiled && (e.isNearlySpoiled || e.isExpiringSoon)).length;
            final spoiledCount = list.where((e) => e.isSpoiled).length;
            return SmartCookGlassSheetContainer(
              maxHeightFactor: 0.86,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                            Text('Kết quả nhận diện & Dinh dưỡng AI', style: t.h2),
                            Text('Nhập khối lượng thực tế (g) để tính đúng calo trước khi lưu', style: t.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (freshCount > 0)
                        ScTag(
                          '$freshCount tươi ngon',
                          color: c.success.withValues(alpha: 0.14),
                          textColor: c.success,
                        ),
                      if (nearCount > 0)
                        ScTag(
                          '$nearCount sắp hỏng • nấu sớm',
                          color: c.warning.withValues(alpha: 0.16),
                          textColor: c.warning,
                        ),
                      if (spoiledCount > 0)
                        ScTag(
                          '$spoiledCount có dấu hiệu hỏng',
                          color: c.error.withValues(alpha: 0.14),
                          textColor: c.error,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(SmartCookRadius.sm),
                      border: Border.all(color: c.warning.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'Món nghi đã hỏng được bỏ chọn sẵn để bạn loại bỏ; món sắp hỏng cần ưu tiên dùng hôm nay. Hãy kiểm tra khối lượng (g) để tính đúng calo.',
                      style: t.caption.copyWith(color: c.textPrimary),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final item = list[i];
                        final qtyText = item.quantity == item.quantity.roundToDouble()
                            ? item.quantity.toInt().toString()
                            : item.quantity.toString();
                        final weightVal = item.weightGrams != null && item.weightGrams! > 0
                            ? (item.weightGrams == item.weightGrams!.roundToDouble()
                                ? item.weightGrams!.toInt().toString()
                                : item.weightGrams!.toStringAsFixed(1))
                            : '';
                        return SmartCookCard(
                          padding: const EdgeInsets.all(12),
                          backgroundColor: item.isSpoiled
                              ? c.error.withValues(alpha: 0.06)
                              : (item.isNearlySpoiled ? c.warning.withValues(alpha: 0.06) : c.background),
                          borderColor: item.isSpoiled
                              ? c.error.withValues(alpha: 0.45)
                              : (item.isNearlySpoiled ? c.warning.withValues(alpha: 0.45) : null),
                          borderRadius: SmartCookRadius.md,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Checkbox(
                                    value: selectedFlags[i],
                                    visualDensity: VisualDensity.compact,
                                    activeColor: item.isSpoiled ? c.error : c.primary,
                                    onChanged: (v) => setSheet(() => selectedFlags[i] = v ?? false),
                                  ),
                                  SmartCookFoodImage(
                                    imagePath: item.resolvedImageUrl,
                                    title: item.name,
                                    width: 44,
                                    height: 44,
                                    borderRadius: 12,
                                    compact: true,
                                    fallbackIcon: 'ingredient',
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: t.label.copyWith(fontSize: 14),
                                              ),
                                            ),
                                            ScTag(
                                              item.isSpoiled
                                                  ? 'Hỏng - bỏ'
                                                  : (item.isNearlySpoiled ? 'Sắp hỏng' : 'Tươi'),
                                              color: (item.isSpoiled
                                                      ? c.error
                                                      : (item.isNearlySpoiled ? c.warning : c.success))
                                                  .withValues(alpha: 0.16),
                                              textColor: item.isSpoiled
                                                  ? c.error
                                                  : (item.isNearlySpoiled ? c.warning : c.success),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.isSpoiled
                                              ? 'Không nên ăn • Nên loại bỏ khỏi tủ'
                                              : '$qtyText ${item.unit} • Hạn: ${item.expiry.day}/${item.expiry.month}',
                                          style: t.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Chỉnh sửa chi tiết',
                                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                                    padding: EdgeInsets.zero,
                                    icon: SmartCookSvgIcon('edit', size: 15, color: c.primary),
                                    onPressed: () async {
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
                                  ),
                                  IconButton(
                                    tooltip: 'Xóa',
                                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                                    padding: EdgeInsets.zero,
                                    icon: SmartCookSvgIcon('close', size: 16, color: c.error),
                                    onPressed: () => setSheet(() {
                                      list.removeAt(i);
                                      selectedFlags.removeAt(i);
                                    }),
                                  ),
                                ],
                              ),
                              if (item.freshnessNote != null && item.freshnessNote!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  item.isSpoiled
                                      ? 'Cảnh báo: ${item.freshnessNote}'
                                      : 'Tình trạng: ${item.freshnessNote}',
                                  style: t.caption.copyWith(
                                    color: item.isSpoiled
                                        ? c.error
                                        : (item.isNearlySpoiled ? c.warning : c.textSecondary),
                                    fontWeight: item.isSpoiled || item.isNearlySpoiled
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              if (item.hasNutritionData) ...[
                                Text(
                                  'Trên 100g (${item.dataSource ?? 'USDA'}): ${item.caloriesPer100g!.round()} kcal • Đạm ${item.proteinPer100g?.toStringAsFixed(1) ?? '0'}g • Carb ${item.carbPer100g?.toStringAsFixed(1) ?? '0'}g • Béo ${item.fatPer100g?.toStringAsFixed(1) ?? '0'}g',
                                  style: t.caption.copyWith(color: c.textSecondary),
                                ),
                              ] else ...[
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Chưa có dữ liệu dinh dưỡng chuẩn cho mục này.',
                                        style: t.caption.copyWith(color: c.warning),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () async {
                                        final pickedFood = await _pickNutritionFood(ctx, item.name);
                                        if (pickedFood != null) {
                                          setSheet(() {
                                            item.foodId = pickedFood.id;
                                            item.matchedFoodName = pickedFood.nameVi;
                                            item.cookingState = pickedFood.cookingState;
                                            item.caloriesPer100g = pickedFood.per100g.calories;
                                            item.proteinPer100g = pickedFood.per100g.protein;
                                            item.carbPer100g = pickedFood.per100g.carb;
                                            item.fatPer100g = pickedFood.per100g.fat;
                                            item.fiberPer100g = pickedFood.per100g.fiber;
                                            item.sugarPer100g = pickedFood.per100g.sugar;
                                            item.sodiumMgPer100g = pickedFood.per100g.sodiumMg;
                                            item.dataSource = pickedFood.dataSource;
                                            item.weightGrams ??= pickedFood.servingWeightGrams;
                                          });
                                        }
                                      },
                                      child: Text('Chọn USDA', style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700)),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 132,
                                    child: TextFormField(
                                      key: ValueKey('scan-weight-${item.id}-$i'),
                                      initialValue: weightVal,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      style: t.bodySmall.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        labelText: 'Khối lượng (g)',
                                        labelStyle: t.caption,
                                        suffixText: 'g',
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      onChanged: (raw) {
                                        final parsed = double.tryParse(raw.replaceAll(',', '.').trim());
                                        setSheet(() {
                                          item.weightGrams = (parsed != null && parsed > 0) ? parsed : null;
                                          item.weightEstimated = false;
                                        });
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: c.primarySoft,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Tổng năng lượng', style: t.caption.copyWith(fontSize: 10.5)),
                                          Text(
                                            item.totalCalories != null
                                                ? '${item.totalCalories!.round()} kcal'
                                                : (item.hasNutritionData ? 'Nhập gram để tính' : 'Chưa có dữ liệu'),
                                            style: t.label.copyWith(
                                              color: c.isDark ? c.primary : c.primaryDeep,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (totalSheetKcal > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Tổng calo dự kiến (${selectedItems.length} món đã chọn):', style: t.caption),
                          Text(
                            '${totalSheetKcal.round()} kcal',
                            style: t.label.copyWith(color: c.primary),
                          ),
                        ],
                      ),
                    ),
                  SmartCookButton(
                    label: selectedItems.isEmpty
                        ? 'Chọn ít nhất 1 món để lưu'
                        : 'Xác nhận & Lưu ${selectedItems.length} món vào Tủ lạnh',
                    icon: 'check',
                    onPressed: selectedItems.isEmpty
                        ? null
                        : () async {
                            Navigator.pop(ctx);
                            await widget.state.saveConfirmedIngredients(selectedItems);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Đã lưu ${selectedItems.length} món vào Tủ lạnh thông minh!')),
                              );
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
    super.build(context);
    final c = context.scColors;
    final t = context.scText;
    final allItems = widget.state.fridgeItems.where((i) => !i.isExpired).toList();
    final expiringItems = allItems.where((i) => i.isExpiringSoon).toList();
    final totalFridgeKcal = allItems.fold<double>(0, (sum, i) => sum + (i.totalCalories ?? 0));
    final autoRemovedNames = widget.state.lastAutoRemovedExpiredNames;
    final healthCtx = FridgeHealthContext.fromJson(widget.state.lastFridgeHealthContext);
    final filtered = allItems.where((item) {
      if (selectedFilter == 'Tất cả') return true;
      if (selectedFilter == 'Sắp hết hạn') return item.isExpiringSoon;
      return item.category == selectedFilter;
    }).toList();
    final canCollapseIngredients = filtered.length > _collapsedIngredientLimit;
    final showAllIngredients = !canCollapseIngredients || _ingredientsExpanded;
    final visibleIngredients = showAllIngredients
        ? filtered
        : filtered.take(_collapsedIngredientLimit).toList();
    final remainingIngredients = filtered.length - visibleIngredients.length;

    final filterChips = ['Tất cả', 'Sắp hết hạn', ..._allCategories];

    return SafeArea(
      bottom: false,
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
                  child: LiquidGlassBox(
                    level: LiquidGlassLevel.floating,
                    width: 42,
                    height: 42,
                    borderRadius: BorderRadius.circular(21),
                    onTap: () => _openIngredientForm(),
                    child: Center(
                      child: SmartCookSvgIcon('plus', color: c.primary, size: 20),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 3 Stat Badges (nguyên liệu hết hạn đã được tự động xóa)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  _StatBadge(label: 'Tổng số', value: '${allItems.length}', color: c.primary),
                  const SizedBox(width: 10),
                  _StatBadge(label: 'Sắp hết hạn', value: '${expiringItems.length}', color: c.warning),
                  const SizedBox(width: 10),
                  _StatBadge(
                    label: 'Tổng kcal',
                    value: totalFridgeKcal > 0 ? '${totalFridgeKcal.round()}' : '—',
                    color: c.accent,
                  ),
                ],
              ),
            ),
          ),

          if (autoRemovedNames.isNotEmpty && !_dismissedAutoCleanupBanner)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 2, 22, 8),
              sliver: SliverToBoxAdapter(
                child: SmartCookCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  borderRadius: SmartCookRadius.md,
                  backgroundColor: c.primarySoft,
                  borderColor: c.primary.withValues(alpha: 0.4),
                  child: Row(
                    children: [
                      SmartCookSvgIcon('check', size: 17, color: c.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Đã tự động xóa ${autoRemovedNames.length} nguyên liệu quá hạn: ${autoRemovedNames.take(3).join(", ")}${autoRemovedNames.length > 3 ? "..." : ""}',
                          style: t.caption.copyWith(color: c.textPrimary),
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _dismissedAutoCleanupBanner = true),
                        child: SmartCookSvgIcon('close', size: 15, color: c.textSecondary),
                      ),
                    ],
                  ),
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

          // AI Scan & Barcode Buttons
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 14),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: SmartCookButton(
                      label: 'Quét tủ lạnh AI',
                      icon: 'camera',
                      height: 48,
                      onPressed: _scanImage,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: SmartCookButton(
                      key: const ValueKey('fridge-barcode-btn'),
                      label: 'Mã vạch',
                      icon: 'barcode',
                      secondary: true,
                      height: 48,
                      onPressed: () => BarcodeScannerSheet.show(
                        context,
                        state: widget.state,
                        initialTarget: 'fridge',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Category Filters
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverToBoxAdapter(
              child: SmartCookHorizontalStrip(
                key: const ValueKey('fridge-category-filters'),
                height: 40,
                spacing: 8,
                selectedIndex: filterChips.indexOf(selectedFilter),
                itemCount: filterChips.length,
                itemBuilder: (_, i) {
                  final cat = filterChips[i];
                  final active = selectedFilter == cat;
                  return Center(
                    child: SmartCookGlassChip(
                      label: cat,
                      selected: active,
                      onTap: () => setState(() {
                        selectedFilter = cat;
                        _ingredientsExpanded = false;
                      }),
                    ),
                  );
                },
              ),
            ),
          ),

          // Tủ gia vị nền luôn có sẵn
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
            sliver: SliverToBoxAdapter(
              child: _buildPantryStaplesCard(context),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  const Expanded(child: SectionTitle('Danh sách nguyên liệu')),
                  if (canCollapseIngredients)
                    LiquidGlassBox(
                      key: const ValueKey('fridge-ingredients-header-toggle'),
                      level: LiquidGlassLevel.subtle,
                      useBackdropFilter: false,
                      onTap: () => setState(() => _ingredientsExpanded = !_ingredientsExpanded),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      borderRadius: BorderRadius.circular(999),
                      borderColor: c.primary.withValues(alpha: 0.35),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _ingredientsExpanded
                                ? 'Thu gọn'
                                : 'Hiện tất cả (${filtered.length})',
                            style: t.caption.copyWith(
                              fontWeight: FontWeight.w700,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          RotatedBox(
                            quarterTurns: _ingredientsExpanded ? 2 : 0,
                            child: SmartCookSvgIcon('chevron-down', size: 13, color: c.primary),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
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
          else ...[
            SliverPadding(
              padding: EdgeInsets.fromLTRB(22, 0, 22, canCollapseIngredients ? 10 : 16),
              sliver: SliverList.separated(
                itemCount: visibleIngredients.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final item = visibleIngredients[i];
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
            if (canCollapseIngredients)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
                sliver: SliverToBoxAdapter(
                  child: Center(
                    child: LiquidGlassBox(
                      key: const ValueKey('fridge-ingredients-toggle-btn'),
                      level: LiquidGlassLevel.subtle,
                      useBackdropFilter: false,
                      onTap: () => setState(() => _ingredientsExpanded = !_ingredientsExpanded),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      borderRadius: BorderRadius.circular(999),
                      borderColor: c.primary.withValues(alpha: 0.45),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RotatedBox(
                            quarterTurns: _ingredientsExpanded ? 2 : 0,
                            child: SmartCookSvgIcon('chevron-down', size: 15, color: c.primary),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _ingredientsExpanded
                                  ? 'Thu gọn bớt (${filtered.length} nguyên liệu)'
                                  : 'Hiện thêm $remainingIngredients nguyên liệu',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.label.copyWith(
                                color: c.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],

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
            else if (_suggestions.isNotEmpty) ...[
              // Thẻ kết nối Hồ sơ sức khỏe cho phần Gợi ý món từ tủ lạnh
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 6),
                sliver: SliverToBoxAdapter(
                  child: SmartCookCard(
                    onTap: () => Navigator.push(
                      context,
                      smartCookPageRoute(context, HealthProfileScreen(state: widget.state)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    borderRadius: SmartCookRadius.md,
                    backgroundColor: c.primarySoft,
                    borderColor: c.primary.withValues(alpha: 0.35),
                    child: Row(
                      children: [
                        SmartCookSvgIcon('heart-pulse', size: 18, color: c.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                healthCtx.hasHealthProfile
                                    ? 'Gợi ý theo Hồ sơ sức khỏe${healthCtx.bmi != null ? ' (BMI ${healthCtx.bmi!.toStringAsFixed(1)})' : ''}'
                                    : 'Kết nối Hồ sơ sức khỏe để lọc món sát nhu cầu hơn',
                                style: t.label.copyWith(fontSize: 12.5),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                healthCtx.safetyNote ??
                                    (healthCtx.excludedAllergyCount > 0
                                        ? 'Đã loại trừ ${healthCtx.excludedAllergyCount} món chứa dị ứng (${healthCtx.allergies.join(", ")}). Nhấn để chỉnh hồ sơ.'
                                        : 'Ưu tiên nguyên liệu trong tủ lạnh, kèm thông tin calo & dinh dưỡng tham khảo.'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t.caption.copyWith(color: c.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        SmartCookSvgIcon('chevron-right', size: 16, color: c.primary),
                      ],
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 96),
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
                            imagePath: s.imageUrl ?? SmartCookAssetResolver.recipeImage(s.recipeId, s.name, null),
                            title: s.name,
                            width: 64,
                            height: 64,
                            borderRadius: 12,
                            compact: true,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    ScTag(
                                      s.badge,
                                      color: hasExpiring ? c.warning.withValues(alpha: 0.18) : c.primarySoft,
                                      textColor: hasExpiring ? c.warning : (c.isDark ? c.primary : c.primaryDeep),
                                    ),
                                    if (s.healthFitBadge != null)
                                      ScTag(
                                        s.healthFitBadge!,
                                        color: c.accent.withValues(alpha: 0.16),
                                        textColor: c.accent,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.h3.copyWith(fontSize: 14)),
                                if (s.caloriesPerServing != null) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    '~${s.caloriesPerServing!.round()} kcal/khẩu phần • Đ ${s.proteinPerServing?.toStringAsFixed(0) ?? '0'}g • C ${s.carbPerServing?.toStringAsFixed(0) ?? '0'}g • B ${s.fatPerServing?.toStringAsFixed(0) ?? '0'}g',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.caption.copyWith(color: c.accent, fontWeight: FontWeight.w600),
                                  ),
                                ],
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
              ),
            ]
            else
              const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ] else
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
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
  late final TextEditingController _weightCtrl;
  late final TextEditingController _customUnitCtrl;
  late String _selectedUnit;
  late bool _isCustomUnit;
  late bool _userChangedUnit;
  late String _category;
  late String _cookingState;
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
    _weightCtrl = TextEditingController(
      text: (e?.weightGrams != null && e!.weightGrams! > 0)
          ? (e.weightGrams == e.weightGrams!.roundToDouble()
              ? e.weightGrams!.toInt().toString()
              : e.weightGrams!.toStringAsFixed(1))
          : '',
    );
    _category = (e != null && widget.categories.contains(e.category))
        ? e.category
        : widget.categories.first;
    _cookingState = e?.cookingState ?? (_category == 'Thức ăn thừa' ? 'chin' : 'song');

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
    _weightCtrl.dispose();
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

    return SmartCookGlassSheetContainer(
      maxHeightFactor: 0.90,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(isEdit ? 'Chỉnh sửa nguyên liệu' : 'Thêm nguyên liệu mới', style: t.h2),
              const SizedBox(height: 10),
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
                          constraints: const BoxConstraints(maxHeight: 320, minWidth: 220),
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
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: TextField(
                        controller: _weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: t.bodySmall.copyWith(color: c.textPrimary),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Khối lượng (g, VD: 200)',
                          hintStyle: t.caption,
                          suffixText: 'g',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      'Sống',
                      style: t.caption.copyWith(
                        color: _cookingState == 'song' ? c.buttonPrimaryFg : c.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    selected: _cookingState == 'song',
                    selectedColor: c.primary,
                    checkmarkColor: c.buttonPrimaryFg,
                    onSelected: (_) => setState(() => _cookingState = 'song'),
                  ),
                  const SizedBox(width: 4),
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      'Đã chín',
                      style: t.caption.copyWith(
                        color: _cookingState == 'chin' ? c.buttonPrimaryFg : c.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    selected: _cookingState == 'chin',
                    selectedColor: c.primary,
                    checkmarkColor: c.buttonPrimaryFg,
                    onSelected: (_) => setState(() => _cookingState = 'chin'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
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
                      final now = DateTime.now();
                      final today = DateTime(now.year, now.month, now.day);
                      final d = await showDatePicker(
                        context: context,
                        firstDate: today,
                        lastDate: today.add(const Duration(days: 730)),
                        initialDate: _expiryDate.isBefore(today) ? today : _expiryDate,
                      );
                      if (d != null && mounted) setState(() => _expiryDate = d);
                    },
                  ),
                ],
              ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SmartCookButton(
            label: isEdit ? 'Lưu thay đổi' : 'Lưu vào tủ lạnh',
            icon: 'check',
            onPressed: () {
              final cleanName = _nameCtrl.text.trim();
              if (cleanName.isEmpty) return;
              final parsedQty = double.tryParse(_qtyCtrl.text.replaceAll(',', '.')) ?? 1.0;
              final safeQty = parsedQty > 0 ? parsedQty : 1.0;
              final parsedWeight = double.tryParse(_weightCtrl.text.replaceAll(',', '.').trim());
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
                    foodId: widget.editing?.foodId,
                    weightGrams: (parsedWeight != null && parsedWeight > 0) ? parsedWeight : null,
                    cookingState: _cookingState,
                    caloriesPer100g: widget.editing?.caloriesPer100g,
                    proteinPer100g: widget.editing?.proteinPer100g,
                    carbPer100g: widget.editing?.carbPer100g,
                    fatPer100g: widget.editing?.fatPer100g,
                    fiberPer100g: widget.editing?.fiberPer100g,
                    sugarPer100g: widget.editing?.sugarPer100g,
                    sodiumMgPer100g: widget.editing?.sodiumMgPer100g,
                  ),
                  imageFile: _pickedImage,
                  clearImage: _clearCustomImage,
                ),
              );
            },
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
