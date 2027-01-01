import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../core/dietary_matcher.dart';
import '../core/kitchen_formatter.dart';
import '../models/app_models.dart';
import '../models/nutrition_models.dart';
import '../services/nutrition_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import 'community_screen.dart';
import 'create_recipe_sheet.dart';
import 'family_personalization_screen.dart';
import 'shopping_screen.dart';
import 'step_cooking_screen.dart';

String _normalizeViet(String raw) {
  const map = {
    'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
    'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
    'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
    'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
    'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
    'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
    'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
    'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
    'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
    'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
    'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
    'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
    'đ': 'd',
  };
  final sb = StringBuffer();
  for (final ch in raw.toLowerCase().trim().split('')) {
    sb.write(map[ch] ?? ch);
  }
  return sb.toString().replaceAll(RegExp(r'\s+'), ' ');
}

String _formatVnd(int amount) {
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

class RecipeScreen extends StatefulWidget {
  const RecipeScreen({super.key, required this.state});
  final AppState state;

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  final search = TextEditingController();
  String category = 'Tất cả';
  String difficulty = 'Tất cả';
  String ingredientFilter = '';
  bool favoritesOnly = false;
  bool familyFit = false;
  String selectedAudience = '';
  String selectedDiet = '';
  bool _loadingAiRecipes = false;
  int _sig = 0;

  int _computeSignature() {
    final s = widget.state;
    return Object.hash(
      s.recipes.length,
      Object.hashAll(
        s.recipes.take(40).map((r) => Object.hash(r.id, r.imageUrl, r.verificationStatus)),
      ),
      s.savedRecipes.length,
      s.recipeCollections.length,
      s.fridgeItems.length,
      s.aiDraftRecipes.length,
      s.aiRecipeStage,
      s.aiRecipeStatusMessage,
      s.aiRecipeRetryable,
      s.hasFamilyPersonalization,
      s.allFamilyAllergies.length,
      s.allFamilyDiets.length,
    );
  }

  @override
  void initState() {
    super.initState();
    familyFit = widget.state.hasFamilyPersonalization &&
        (widget.state.dietaryPreferences.autoApplyFamilyFilter ||
            widget.state.allFamilyAllergies.isNotEmpty);
    _sig = _computeSignature();
    widget.state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    search.dispose();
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

  bool get _hasActiveFilters =>
      category != 'Tất cả' ||
      difficulty != 'Tất cả' ||
      ingredientFilter.trim().isNotEmpty ||
      favoritesOnly ||
      familyFit ||
      selectedAudience.isNotEmpty ||
      selectedDiet.isNotEmpty ||
      search.text.trim().isNotEmpty;

  void _clearAllFilters() {
    setState(() {
      search.clear();
      category = 'Tất cả';
      difficulty = 'Tất cả';
      ingredientFilter = '';
      favoritesOnly = false;
      familyFit = false;
      selectedAudience = '';
      selectedDiet = '';
    });
  }

  Future<void> _runAiDiscoverRecipes(String queryText) async {
    final q = queryText.trim().isNotEmpty ? queryText.trim() : ingredientFilter.trim();
    if (q.length < 2 || _loadingAiRecipes || widget.state.aiRecipeStage.isLoading) {
      return;
    }
    setState(() => _loadingAiRecipes = true);
    try {
      final msg = await widget.state.generateAiRecipeDrafts(
        query: q,
        category: category,
        difficulty: difficulty,
        ingredient: ingredientFilter.isNotEmpty ? ingredientFilter : null,
        audience: selectedAudience.isNotEmpty
            ? DietaryMatcher.audienceLabel(selectedAudience)
            : null,
      );
      if (!mounted) return;
      setState(() => _loadingAiRecipes = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingAiRecipes = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openEditDraftSheet(Recipe draft) async {
    final updated = await SmartCookBottomSheet.show<Recipe>(
      context: context,
      builder: (_) => _EditAiDraftSheet(draft: draft),
    );
    if (updated != null && mounted) {
      widget.state.updateLocalAiDraft(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã cập nhật bản nháp "${updated.name}".')),
      );
    }
  }

  Future<void> _openReportDialog(Recipe recipe) async {
    final reported = await SmartCookBottomSheet.show<String>(
      context: context,
      builder: (_) => _ReportRecipeSheet(state: widget.state, recipe: recipe),
    );
    if (reported != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(reported)));
    }
  }

  Widget _buildAiDiscoveryControlCard(
    BuildContext context, {
    required String keyword,
    required RecipeDiscoveryResult? discovery,
    required bool isEmptyResults,
  }) {
    final c = context.scColors;
    final t = context.scText;
    final stage = widget.state.aiRecipeStage;
    final aiBusy = _loadingAiRecipes || stage.isLoading;
    final statusMsg = widget.state.aiRecipeStatusMessage;

    final String headerMsg;
    if (isEmptyResults) {
      headerMsg = 'Món "$keyword" hiện chưa có công thức xác thực trong thư viện SmartCook.';
    } else if (discovery != null && !discovery.hasExactMatch) {
      headerMsg =
          'Không tìm thấy công thức chính xác cho "$keyword" — các món bên dưới chỉ mang tính tương tự.';
    } else {
      headerMsg = 'Muốn tham khảo thêm biến tấu cho "$keyword" từ SmartCook AI?';
    }

    return SmartCookCard(
      padding: const EdgeInsets.all(14),
      backgroundColor: c.primarySoft,
      borderColor: c.primary.withValues(alpha: 0.4),
      borderRadius: SmartCookRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmartCookSvgIcon('ai', size: 18, color: c.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  headerMsg,
                  style: t.label.copyWith(color: c.textPrimary, fontSize: 13.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Bạn có thể yêu cầu AI tạo bản nháp công thức để tham khảo, chỉnh sửa và chỉ lưu vào kho cá nhân nếu ưng ý.',
            style: t.caption,
          ),
          if (aiBusy) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.primary.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: c.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      statusMsg.isNotEmpty ? statusMsg : 'AI đang xử lý...',
                      style: t.caption.copyWith(
                        color: c.primaryDeep,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (stage.isError && statusMsg.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.error.withValues(alpha: c.isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.error.withValues(alpha: 0.35)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SmartCookSvgIcon('shield', size: 16, color: c.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      statusMsg,
                      style: t.caption.copyWith(color: c.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          SmartCookButton(
            label: aiBusy
                ? (statusMsg.isNotEmpty ? statusMsg : 'AI đang tạo công thức...')
                : (stage.isError && widget.state.aiRecipeRetryable
                    ? 'Thử lại tạo công thức bằng AI'
                    : 'Tạo công thức bằng AI'),
            icon: 'spark',
            height: 44,
            onPressed: aiBusy ? null : () => _runAiDiscoverRecipes(keyword),
          ),
        ],
      ),
    );
  }

  Widget _buildAiDraftsSection(BuildContext context, List<Recipe> drafts) {
    final c = context.scColors;
    final t = context.scText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SmartCookSvgIcon('spark', size: 16, color: c.warning),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Bản nháp AI đề xuất – Cần kiểm tra (${drafts.length})',
                style: t.label.copyWith(color: c.textPrimary, fontSize: 13.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Các công thức này chưa thuộc thư viện chính thức. Bạn có thể xem, sửa, lưu vào kho cá nhân hoặc báo cáo sai.',
          style: t.caption,
        ),
        const SizedBox(height: 8),
        ...drafts.map(
          (draft) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SmartCookRecipeCard(
                  recipe: draft,
                  isSaved: false,
                  heroTagPrefix: 'ai-draft',
                  allergyWarnings: widget.state.recipeAllergyConflicts(draft),
                  onTap: () => Navigator.push(
                    context,
                    smartCookPageRoute(
                      context,
                      RecipeDetailScreen(state: widget.state, recipe: draft),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final saved = await widget.state.saveAiDraftToPersonalLibrary(draft);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Đã lưu "${saved.name}" vào kho cá nhân của bạn.'),
                            ),
                          );
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                          );
                        }
                      },
                      icon: const SmartCookSvgIcon('bookmark', size: 14),
                      label: const Text('Lưu cá nhân'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openEditDraftSheet(draft),
                      icon: const SmartCookSvgIcon('edit', size: 14),
                      label: const Text('Chỉnh sửa'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openReportDialog(draft),
                      icon: const SmartCookSvgIcon('shield', size: 14),
                      label: const Text('Báo cáo sai'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 20),
      ],
    );
  }

  Future<void> _openIngredientFilterSheet() async {
    final fridgeNames = widget.state.fridgeItems
        .map((e) => e.name.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .take(8)
        .toList();

    final picked = await SmartCookBottomSheet.show<String>(
      context: context,
      builder: (_) => _IngredientFilterSheet(
        initialValue: ingredientFilter,
        fridgeNames: fridgeNames,
      ),
    );
    if (picked != null && mounted) {
      setState(() => ingredientFilter = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final extraCats = widget.state.recipes
        .map((r) => r.category.trim())
        .where((cat) => cat.isNotEmpty)
        .toSet();
    final categories = <String>{
      'Tất cả',
      'Bữa sáng',
      'Bữa trưa',
      'Bữa tối',
      'Món chay',
      ...extraCats,
    }.toList();
    const difficulties = ['Tất cả', 'Dễ', 'Trung bình', 'Khó'];

    return DecorativeScaffold(
      decorationOpacity: 0.75,
      appBar: AppBar(
        title: const Text('Khám phá công thức'),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        actions: [
          IconButton(
            tooltip: 'Hồ sơ gia đình & Sở thích',
            onPressed: () => Navigator.push(
              context,
              smartCookPageRoute(
                context,
                FamilyPersonalizationScreen(state: widget.state),
              ),
            ),
            icon: SmartCookSvgIcon(
              'community',
              size: 21,
              color: widget.state.hasFamilyPersonalization ? c.primary : null,
            ),
          ),
          IconButton(
            tooltip: 'Bộ sưu tập cá nhân',
            onPressed: () => Navigator.push(
              context,
              smartCookPageRoute(
                context,
                RecipeCollectionsScreen(state: widget.state),
              ),
            ),
            icon: const SmartCookSvgIcon('bookmark', size: 21),
          ),
          IconButton(
            tooltip: 'Đăng công thức mới',
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final created = await SmartCookBottomSheet.show<Recipe>(
                context: context,
                builder: (_) => CreateRecipeSheet(state: widget.state),
              );
              if (created != null && mounted) {
                setState(() {});
                messenger.showSnackBar(
                  const SnackBar(content: Text('Đã đăng công thức thành công!')),
                );
              }
            },
            icon: const SmartCookSvgIcon('add', size: 22),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: SmartCookSearchBar(
              controller: search,
              hint: 'Tìm món ăn theo tên hoặc nguyên liệu...',
              onFilterTap: _openIngredientFilterSheet,
            ),
          ),
          // Hàng lọc 1: Yêu thích + Loại món
          SmartCookHorizontalStrip.children(
            key: const ValueKey('recipe-category-filters'),
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            spacing: 8,
            selectedIndex: favoritesOnly ? 0 : (categories.indexOf(category) + 1),
            children: [
              FilterChip(
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SmartCookSvgIcon(
                      'heart',
                      size: 13,
                      selected: favoritesOnly,
                      color: favoritesOnly ? c.buttonPrimaryFg : c.error,
                      selectedColor: c.buttonPrimaryFg,
                    ),
                    const SizedBox(width: 5),
                    const Text('Yêu thích'),
                  ],
                ),
                selected: favoritesOnly,
                showCheckmark: false,
                onSelected: (v) => setState(() => favoritesOnly = v),
                selectedColor: c.primary,
                labelStyle: t.caption.copyWith(
                  color: favoritesOnly ? c.buttonPrimaryFg : c.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              ...categories.map((cat) {
                final selected = category == cat;
                return ChoiceChip(
                  label: Text(cat),
                  selected: selected,
                  onSelected: (_) => setState(() => category = cat),
                  selectedColor: c.primary,
                  labelStyle: t.caption.copyWith(
                    color: selected ? c.buttonPrimaryFg : c.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 8),
          // Hàng lọc 2: Độ khó + Nguyên liệu + Xóa lọc
          SmartCookHorizontalStrip.children(
            key: const ValueKey('recipe-difficulty-filters'),
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            spacing: 8,
            selectedIndex: difficulties.indexOf(difficulty),
            children: [
              ...difficulties.map((diff) {
                final selected = difficulty == diff;
                final label = diff == 'Tất cả' ? 'Mọi độ khó' : 'Độ khó: $diff';
                return ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) => setState(() => difficulty = diff),
                  selectedColor: c.primarySoft,
                  labelStyle: t.caption.copyWith(
                    color: selected ? c.primary : c.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }),
              ActionChip(
                avatar: SmartCookSvgIcon(
                  'filter',
                  size: 13,
                  color: ingredientFilter.isNotEmpty ? c.primary : c.textSecondary,
                ),
                label: Text(
                  ingredientFilter.isEmpty
                      ? 'Lọc nguyên liệu'
                      : 'NL: $ingredientFilter',
                  style: t.caption.copyWith(
                    color: ingredientFilter.isNotEmpty ? c.primary : c.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                backgroundColor:
                    ingredientFilter.isNotEmpty ? c.primarySoft : c.surface,
                side: BorderSide(
                  color: ingredientFilter.isNotEmpty ? c.primary : c.divider,
                ),
                onPressed: _openIngredientFilterSheet,
              ),
              if (_hasActiveFilters)
                ActionChip(
                  label: Text(
                    'Xóa lọc',
                    style: t.caption.copyWith(
                      color: c.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor: c.error.withValues(alpha: 0.10),
                  side: BorderSide(color: c.error.withValues(alpha: 0.35)),
                  onPressed: _clearAllFilters,
                ),
            ],
          ),
          const SizedBox(height: 8),
          // Hàng lọc 3: Nhu cầu gia đình, đối tượng (Trẻ em / Người lớn tuổi / Mang thai) & chế độ ăn (Chay / Ít dầu / Ít đường / Giàu đạm)
          SmartCookHorizontalStrip.children(
            key: const ValueKey('recipe-dietary-filters'),
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            spacing: 8,
            children: [
              FilterChip(
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SmartCookSvgIcon(
                      'community',
                      size: 13,
                      color: familyFit ? c.buttonPrimaryFg : c.primary,
                    ),
                    const SizedBox(width: 5),
                    const Text('Phù hợp gia đình'),
                  ],
                ),
                selected: familyFit,
                showCheckmark: false,
                onSelected: (v) => setState(() => familyFit = v),
                selectedColor: c.primary,
                labelStyle: t.caption.copyWith(
                  color: familyFit ? c.buttonPrimaryFg : c.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              ...DietaryMatcher.specialAudienceKeys.map((audKey) {
                final selected = selectedAudience == audKey;
                return ChoiceChip(
                  label: Text(DietaryMatcher.audienceLabel(audKey)),
                  selected: selected,
                  onSelected: (_) => setState(
                    () => selectedAudience = selected ? '' : audKey,
                  ),
                  selectedColor: c.teal,
                  labelStyle: t.caption.copyWith(
                    color: selected ? Colors.white : c.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }),
              ...DietaryMatcher.allDietKeys.map((dietKey) {
                final selected = selectedDiet == dietKey;
                return ChoiceChip(
                  label: Text(DietaryMatcher.dietLabel(dietKey)),
                  selected: selected,
                  onSelected: (_) => setState(
                    () => selectedDiet = selected ? '' : dietKey,
                  ),
                  selectedColor: c.primarySoft,
                  labelStyle: t.caption.copyWith(
                    color: selected ? c.primary : c.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }),
            ],
          ),
          if (familyFit)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Builder(
                builder: (_) {
                  final hiddenCount = widget.state.hasFamilyPersonalization
                      ? widget.state.recipes.where((r) => !widget.state.recipeFitsFamily(r)).length
                      : 0;
                  return SmartCookCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    backgroundColor: c.primarySoft,
                    borderColor: c.primary.withValues(alpha: 0.3),
                    borderRadius: SmartCookRadius.md,
                    child: Row(
                      children: [
                        SmartCookSvgIcon('shield', size: 15, color: c.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.state.hasFamilyPersonalization
                                ? 'Lọc gia đình: ${widget.state.familyMembers.length} thành viên'
                                    '${widget.state.allFamilyExcludedIngredients.isNotEmpty ? ' • Tránh: ${widget.state.allFamilyExcludedIngredients.take(4).join(", ")}' : ''}'
                                    '${hiddenCount > 0 ? ' (đã ẩn $hiddenCount món)' : ''}'
                                : 'Chưa thiết lập hồ sơ gia đình hoặc nguyên liệu dị ứng.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w600),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => Navigator.push(
                            context,
                            smartCookPageRoute(
                              context,
                              FamilyPersonalizationScreen(state: widget.state),
                            ),
                          ),
                          child: Text(
                            widget.state.hasFamilyPersonalization ? 'Sửa' : 'Thiết lập',
                            style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 10),
          Expanded(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: search,
              builder: (context, searchVal, _) {
                final normQ = _normalizeViet(searchVal.text);
                final normCat = _normalizeViet(category);
                final normDiff = _normalizeViet(difficulty);

                final results = widget.state.recipes.where((r) {
                  if (favoritesOnly && !r.saved) return false;
                  if (familyFit && !widget.state.recipeFitsFamily(r)) return false;
                  if (selectedAudience.isNotEmpty &&
                      !DietaryMatcher.effectiveAudiences(r).contains(selectedAudience)) {
                    return false;
                  }
                  if (selectedDiet.isNotEmpty &&
                      !DietaryMatcher.effectiveDietaryTags(r).contains(selectedDiet)) {
                    return false;
                  }
                  final matchCat =
                      category == 'Tất cả' || _normalizeViet(r.category) == normCat;
                  final normRecipeDiff = _normalizeViet(r.difficulty);
                  final matchDiff = difficulty == 'Tất cả' ||
                      normRecipeDiff == normDiff ||
                      (normDiff == 'de' && normRecipeDiff == 'rat de');
                  final matchQuery = normQ.isEmpty ||
                      _normalizeViet(r.name).contains(normQ) ||
                      _normalizeViet(r.description).contains(normQ) ||
                      DietaryMatcher.matchesIngredientQuery(r, searchVal.text);
                  final matchIng = ingredientFilter.trim().isEmpty ||
                      DietaryMatcher.matchesIngredientQuery(r, ingredientFilter);
                  return matchCat && matchDiff && matchQuery && matchIng;
                }).toList();

                final rawQuery = searchVal.text.trim();
                final effectiveAiKeyword = rawQuery.length >= 2 ? rawQuery : ingredientFilter.trim();
                final canUseAi = effectiveAiKeyword.length >= 2;
                final discovery = canUseAi
                    ? widget.state.discoverLocalLibrary(
                        effectiveAiKeyword,
                        category: category,
                        difficulty: difficulty,
                        ingredient: ingredientFilter,
                      )
                    : null;
                final activeDrafts = widget.state.aiDraftRecipes.where((d) {
                  if (rawQuery.length < 2) return true;
                  final dq = _normalizeViet(d.name);
                  final normKey = _normalizeViet(rawQuery);
                  return dq.contains(normKey) ||
                      _normalizeViet(widget.state.aiRecipeLastQuery) == normKey;
                }).toList();

                if (results.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (activeDrafts.isNotEmpty)
                            _buildAiDraftsSection(context, activeDrafts)
                          else
                            SmartCookEmptyState(
                              title: effectiveAiKeyword.isNotEmpty
                                  ? 'Món "$effectiveAiKeyword" chưa có trong kho xác thực'
                                  : 'Chưa có công thức khớp bộ lọc hiện tại',
                              description: canUseAi
                                  ? 'Bạn có thể yêu cầu AI tạo bản nháp công thức để tham khảo.'
                                  : 'Thử điều chỉnh bộ lọc đối tượng, chế độ dinh dưỡng hoặc hồ sơ gia đình nhé.',
                              icon: 'search',
                              actionLabel: _hasActiveFilters && !canUseAi ? 'Xóa bộ lọc' : null,
                              onAction: _hasActiveFilters && !canUseAi ? _clearAllFilters : null,
                            ),
                          if (canUseAi) ...[
                            const SizedBox(height: 14),
                            _buildAiDiscoveryControlCard(
                              context,
                              keyword: effectiveAiKeyword,
                              discovery: discovery,
                              isEmptyResults: true,
                            ),
                            if (_hasActiveFilters) ...[
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: _clearAllFilters,
                                child: const Text('Xóa bộ lọc'),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  );
                }

                final extraTop = activeDrafts.isNotEmpty ? 1 : 0;
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 25),
                  itemCount: extraTop + results.length + (canUseAi ? 1 : 0),
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    if (extraTop == 1 && i == 0) {
                      return _buildAiDraftsSection(context, activeDrafts);
                    }
                    final recipeIdx = i - extraTop;
                    if (canUseAi && recipeIdx == results.length) {
                      return _buildAiDiscoveryControlCard(
                        context,
                        keyword: effectiveAiKeyword,
                        discovery: discovery,
                        isEmptyResults: false,
                      );
                    }
                    final r = results[recipeIdx];
                    return SmartCookRecipeCard(
                      recipe: r,
                      isSaved: widget.state.isRecipeSaved(r),
                      heroTagPrefix: 'list-recipe',
                      allergyWarnings: widget.state.recipeAllergyConflicts(r),
                      onFavorite: () async {
                        try {
                          await widget.state.toggleSaved(r);
                          if (mounted) setState(() {});
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                          );
                        }
                      },
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(
                          context,
                          RecipeDetailScreen(
                            state: widget.state,
                            recipe: r,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class RecipeDetailScreen extends StatefulWidget {
  const RecipeDetailScreen({super.key, required this.state, required this.recipe});
  final AppState state;
  final Recipe recipe;

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  late int servings;
  final Set<String> _checkedIngredients = {};
  final Map<int, double> _customAmounts = {};
  final Map<int, String> _customCookingStates = {};
  RecipeNutritionSummary? _nutritionSummary;
  bool _loadingNutrition = false;
  bool _showNutritionBreakdown = false;
  final TextEditingController _reviewCtrl = TextEditingController();
  int _selectedStars = 5;
  bool _cookedTested = false;
  int _accuracyStars = 5;
  String _feasibilityNote = 'CHUAN_VI';
  bool _loadingReviews = false;
  bool _submittingReview = false;
  bool _aiDraftBusy = false;
  Recipe? _overrideRecipe;
  List<RecipeReview> _reviews = [];

  @override
  void initState() {
    super.initState();
    servings = widget.recipe.servings;
    _reviews = widget.state.cachedReviewsFor(widget.recipe.id);
    widget.state.addListener(_onStateChanged);
    _loadReviewsAndCollections();
    _recomputeNutrition();
  }

  List<Map<String, dynamic>> _buildIngredientsNutritionPayload() {
    final baseServings = widget.recipe.servings > 0 ? widget.recipe.servings : 1;
    final out = <Map<String, dynamic>>[];
    for (int i = 0; i < widget.recipe.ingredients.length; i++) {
      final ing = widget.recipe.ingredients[i];
      final scaledAmt = _customAmounts[i] ?? (ing.amount * servings / baseServings);
      final state = _customCookingStates[i];
      out.add({
        'name': ing.name,
        'quantity': double.parse(scaledAmt.toStringAsFixed(2)),
        'unit': ing.unit,
        if (state != null && state.isNotEmpty) 'cookingState': state,
      });
    }
    return out;
  }

  Future<void> _recomputeNutrition() async {
    if (!mounted) return;
    setState(() => _loadingNutrition = true);
    try {
      final api = NutritionApi(widget.state.api);
      final summary = await api.getRecipeNutrition(
        recipeId: widget.recipe.id,
        recipeName: widget.recipe.name,
        servings: servings,
        ingredientsPayload: _buildIngredientsNutritionPayload(),
      );
      if (!mounted) return;
      setState(() {
        _nutritionSummary = summary;
        _loadingNutrition = false;
      });
    } catch (_) {
      if (!mounted) return;
      // Fallback tính cục bộ từ USDA nếu mất mạng tạm thời
      final fallback = NutritionApi.calculateOfflineRecipeNutrition(
        recipeId: widget.recipe.id,
        recipeName: widget.recipe.name,
        servings: servings,
        ingredientsPayload: _buildIngredientsNutritionPayload(),
      );
      setState(() {
        _nutritionSummary = fallback;
        _loadingNutrition = false;
      });
    }
  }

  void _updateServings(int nextServings) {
    if (nextServings < 1 || nextServings == servings) return;
    setState(() {
      servings = nextServings;
      _customAmounts.clear();
    });
    _recomputeNutrition();
  }

  Future<void> _editIngredientQuantity(int index, RecipeIngredient ing) async {
    final baseServings = widget.recipe.servings > 0 ? widget.recipe.servings : 1;
    final currentAmt = _customAmounts[index] ?? (ing.amount * servings / baseServings);
    final amtCtrl = TextEditingController(text: _amount(currentAmt));
    String selectedState = _customCookingStates[index] ??
        (_nutritionSummary != null && index < _nutritionSummary!.ingredients.length
            ? _nutritionSummary!.ingredients[index].cookingState
            : 'song');

    final updated = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'edit',
      title: 'Điều chỉnh: ${ing.name}',
      content: StatefulBuilder(
        builder: (ctx, setDlg) {
          final c = ctx.scColors;
          final t = ctx.scText;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SmartCookTextField(
                controller: amtCtrl,
                label: 'Định lượng (${ing.unit})',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              Text('Trạng thái dữ liệu dinh dưỡng', style: t.label),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(
                      'Nguyên liệu sống',
                      style: t.caption.copyWith(
                        color: selectedState == 'song' ? c.buttonPrimaryFg : c.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    selected: selectedState == 'song',
                    selectedColor: c.primary,
                    checkmarkColor: c.buttonPrimaryFg,
                    onSelected: (_) => setDlg(() => selectedState = 'song'),
                  ),
                  ChoiceChip(
                    label: Text(
                      'Đã chế biến',
                      style: t.caption.copyWith(
                        color: selectedState == 'chin' ? c.buttonPrimaryFg : c.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    selected: selectedState == 'chin',
                    selectedColor: c.primary,
                    checkmarkColor: c.buttonPrimaryFg,
                    onSelected: (_) => setDlg(() => selectedState = 'chin'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        TextButton(
          onPressed: () {
            final parsed = double.tryParse(amtCtrl.text.replaceAll(',', '.').trim());
            if (parsed != null && parsed > 0) {
              _customAmounts[index] = parsed;
              _customCookingStates[index] = selectedState;
              Navigator.pop(context, true);
            }
          },
          child: Text('Cập nhật', style: context.scText.label.copyWith(color: context.scColors.primary)),
        ),
      ],
    );
    amtCtrl.dispose();
    if (updated == true && mounted) {
      setState(() {});
      _recomputeNutrition();
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _reviewCtrl.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadReviewsAndCollections() async {
    setState(() => _loadingReviews = true);
    try {
      final fetched = await widget.state.fetchRecipeReviews(widget.recipe);
      if (widget.state.api.isConfigured && widget.state.recipeCollections.isEmpty) {
        await widget.state.refreshRecipeCollections();
      }
      if (!mounted) return;
      setState(() {
        _reviews = fetched;
        _loadingReviews = false;
        final myReview = fetched.where((r) => r.isOwner).firstOrNull;
        if (myReview != null) {
          _selectedStars = myReview.rating;
          if (_reviewCtrl.text.isEmpty) {
            _reviewCtrl.text = myReview.comment;
          }
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loadingReviews = false);
    }
  }

  Future<void> _submitReview() async {
    setState(() => _submittingReview = true);
    try {
      var target = _latestRecipe();
      if (target.isAiDraft) {
        target = await widget.state.saveAiDraftToPersonalLibrary(target);
        _overrideRecipe = target;
      }
      final msg = await widget.state.submitRecipeReview(
        target,
        rating: _selectedStars,
        comment: _reviewCtrl.text,
        cookedTested: _cookedTested,
        accuracyRating: _cookedTested ? _accuracyStars : null,
        feasibilityNote: _cookedTested ? _feasibilityNote : null,
      );
      if (!mounted) return;
      setState(() {
        _reviews = widget.state.cachedReviewsFor(target.id);
        _submittingReview = false;
      });
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _submittingReview = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _deleteReview(RecipeReview review) async {
    try {
      final msg = await widget.state.deleteRecipeReview(widget.recipe, review.id);
      if (!mounted) return;
      setState(() {
        _reviews = widget.state.cachedReviewsFor(widget.recipe.id);
        _reviewCtrl.clear();
        _selectedStars = 5;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openSaveToCollectionSheet() async {
    if (widget.state.api.isConfigured && widget.state.recipeCollections.isEmpty) {
      await widget.state.refreshRecipeCollections();
    }
    if (!mounted) return;
    await SmartCookBottomSheet.show<void>(
      context: context,
      builder: (_) => _SaveToCollectionSheet(
        state: widget.state,
        recipe: widget.recipe,
      ),
    );
    if (mounted) setState(() {});
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'Vừa xong';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  bool _imageBusy = false;

  Recipe _latestRecipe() {
    if (_overrideRecipe != null) return _overrideRecipe!;
    for (final r in widget.state.recipes) {
      if (r.id == widget.recipe.id) return r;
    }
    for (final d in widget.state.aiDraftRecipes) {
      if (d.id == widget.recipe.id) return d;
    }
    return widget.recipe;
  }

  Future<void> _handleSaveDraftToPersonal(Recipe draft) async {
    setState(() => _aiDraftBusy = true);
    try {
      final saved = await widget.state.saveAiDraftToPersonalLibrary(draft);
      if (!mounted) return;
      setState(() {
        _overrideRecipe = saved;
        _aiDraftBusy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã lưu "${saved.name}" vào kho cá nhân của bạn!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _aiDraftBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _handleAiAdjustDraft(Recipe draft) async {
    final instCtrl = TextEditingController();
    final picked = await SmartCookDialog.show<String>(
      context: context,
      icon: 'ai',
      title: 'Yêu cầu AI điều chỉnh công thức',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SmartCookTextField(
            controller: instCtrl,
            label: 'Yêu cầu điều chỉnh',
            hint: 'Ví dụ: bớt ngọt 30%, giảm dầu chiên, đổi cho 4 người...',
            maxLines: 2,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['Bớt ngọt hơn', 'Giảm dầu ăn', 'Cho 4 người ăn', 'Thay nguyên liệu dễ tìm']
                .map(
                  (preset) => ActionChip(
                    label: Text(preset),
                    onPressed: () => instCtrl.text = preset,
                  ),
                )
                .toList(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
        TextButton(
          onPressed: () => Navigator.pop(context, instCtrl.text.trim()),
          child: const Text('Áp dụng điều chỉnh'),
        ),
      ],
    );
    instCtrl.dispose();
    if (picked == null || picked.trim().isEmpty || !mounted) return;

    setState(() => _aiDraftBusy = true);
    try {
      final adjusted = await widget.state.adjustAiRecipeDraft(draft, picked);
      if (!mounted) return;
      setState(() {
        _overrideRecipe = adjusted;
        servings = adjusted.servings;
        _aiDraftBusy = false;
      });
      _recomputeNutrition();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã điều chỉnh bản nháp theo yêu cầu "$picked".')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _aiDraftBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _handleEditDraft(Recipe draft) async {
    final updated = await SmartCookBottomSheet.show<Recipe>(
      context: context,
      builder: (_) => _EditAiDraftSheet(draft: draft),
    );
    if (updated != null && mounted) {
      widget.state.updateLocalAiDraft(updated);
      setState(() {
        _overrideRecipe = updated;
        servings = updated.servings;
      });
      _recomputeNutrition();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật bản nháp công thức.')),
      );
    }
  }

  Future<void> _handleReportRecipe(Recipe recipe) async {
    final msg = await SmartCookBottomSheet.show<String>(
      context: context,
      builder: (_) => _ReportRecipeSheet(state: widget.state, recipe: recipe),
    );
    if (msg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _handleOwnerImageUpload(Recipe recipe) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1600);
    if (picked == null || !mounted) return;
    setState(() => _imageBusy = true);
    try {
      final msg = await widget.state.uploadAndVerifyAuthorRecipeImage(recipe.id, picked);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _imageBusy = false);
    }
  }

  Future<void> _handleCurateImage(Recipe recipe, {bool forceRefresh = false}) async {
    setState(() => _imageBusy = true);
    try {
      final msg = await widget.state.curateAndVerifyRecipeImage(
        recipe.id,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _imageBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final recipe = _latestRecipe();
    final inAnyCollection = widget.state.isRecipeInAnyCollection(recipe.id);
    final scaledCost = recipe.costForServings(servings);
    final costPerPerson = servings > 0 ? (scaledCost / servings).round() : scaledCost;
    final hasMyReview = _reviews.any((r) => r.isOwner);
    final allergyHits = widget.state.recipeAllergyConflicts(recipe);
    final dislikeHits = widget.state.recipeDislikeConflicts(recipe);
    final dietaryTags = DietaryMatcher.effectiveDietaryTags(recipe);
    final specialAudiences = DietaryMatcher.effectiveAudiences(recipe)
        .where((a) => a != DietaryMatcher.audienceAdult)
        .toList();
    final familyMemberCount = widget.state.familyMembers.length;

    return DecorativeScaffold(
      decorationOpacity: 0.55,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 270,
            leading: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: c.surface.withValues(alpha: 0.92),
                  shape: BoxShape.circle,
                ),
                child: SmartCookSvgIcon('back', size: 18, color: c.textPrimary),
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Lưu vào bộ sưu tập cá nhân',
                onPressed: _openSaveToCollectionSheet,
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: 0.92),
                    shape: BoxShape.circle,
                  ),
                  child: SmartCookSvgIcon(
                    'bookmark',
                    selected: inAnyCollection,
                    color: c.textPrimary,
                    selectedColor: c.primary,
                    size: 18,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Lưu món ăn yêu thích',
                onPressed: () async {
                  try {
                    await widget.state.toggleSaved(recipe);
                    if (!context.mounted) return;
                    final savedNow = widget.state.isRecipeSaved(recipe);
                    setState(() {});
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            savedNow
                                ? 'Đã thêm "${recipe.name}" vào món yêu thích.'
                                : 'Đã bỏ "${recipe.name}" khỏi món yêu thích.',
                          ),
                        ),
                      );
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                    );
                  }
                },
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: 0.92),
                    shape: BoxShape.circle,
                  ),
                  child: SmartCookSvgIcon(
                    'heart',
                    selected: widget.state.isRecipeSaved(recipe),
                    color: c.primary,
                    selectedColor: c.error,
                    size: 18,
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: context.scMotion.enabled
                  ? Hero(
                      tag: 'recipe-${recipe.id}',
                      child: SmartCookFoodImage(
                        imagePath: recipe.imageUrl,
                        imageType: recipe.imageType,
                        verificationStatus: recipe.verificationStatus,
                        title: recipe.name,
                        borderRadius: 0,
                      ),
                    )
                  : SmartCookFoodImage(
                      imagePath: recipe.imageUrl,
                      imageType: recipe.imageType,
                      verificationStatus: recipe.verificationStatus,
                      title: recipe.name,
                      borderRadius: 0,
                    ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 36),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ScTag(recipe.category),
                          ScTag(
                            recipe.contentVerificationBadgeLabel,
                            color: recipe.isAiGeneratedContent
                                ? c.warning.withValues(alpha: c.isDark ? 0.22 : 0.14)
                                : (recipe.isOfficialVerifiedRecipe
                                    ? c.primarySoft
                                    : c.teal.withValues(alpha: 0.14)),
                            textColor: recipe.isAiGeneratedContent
                                ? c.warning
                                : (recipe.isOfficialVerifiedRecipe ? c.primary : c.teal),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SmartCookSvgIcon('star', size: 15, color: c.accent),
                        const SizedBox(width: 4),
                        Text(
                          recipe.rating.toStringAsFixed(1),
                          style: t.label.copyWith(fontSize: 12.5),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          recipe.reviewCount > 0 ? '(${recipe.reviewCount})' : '(Chưa có)',
                          style: t.caption,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(recipe.name, style: t.display.copyWith(fontSize: 25)),
                const SizedBox(height: 8),
                Text(recipe.description, style: t.bodySmall.copyWith(fontSize: 13.5)),
                if (recipe.regionVariantsNote.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Biến thể vùng miền: ${recipe.regionVariantsNote}',
                    style: t.caption.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w600),
                  ),
                ],
                if (recipe.isAiGeneratedContent) ...[
                  const SizedBox(height: 12),
                  SmartCookCard(
                    backgroundColor: c.warning.withValues(alpha: c.isDark ? 0.16 : 0.08),
                    borderColor: c.warning.withValues(alpha: 0.4),
                    padding: const EdgeInsets.all(12),
                    borderRadius: SmartCookRadius.md,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SmartCookSvgIcon('ai', size: 16, color: c.warning),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                recipe.isAiDraft
                                    ? 'Bản nháp AI đề xuất – Cần kiểm tra trước khi lưu'
                                    : 'Công thức AI cá nhân – Luôn kiểm tra định lượng & gia vị',
                                style: t.label.copyWith(color: c.textPrimary, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        if (recipe.validationSummary.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(recipe.validationSummary, style: t.caption),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (recipe.isAiDraft)
                              FilledButton.icon(
                                onPressed: _aiDraftBusy ? null : () => _handleSaveDraftToPersonal(recipe),
                                icon: const SmartCookSvgIcon('bookmark', size: 15, color: Colors.white),
                                label: Text(_aiDraftBusy ? 'Đang xử lý...' : 'Lưu vào kho cá nhân'),
                              ),
                            OutlinedButton.icon(
                              onPressed: _aiDraftBusy ? null : () => _handleEditDraft(recipe),
                              icon: const SmartCookSvgIcon('edit', size: 15),
                              label: const Text('Chỉnh sửa bản nháp'),
                            ),
                            if (recipe.isAiDraft)
                              OutlinedButton.icon(
                                onPressed: _aiDraftBusy ? null : () => _handleAiAdjustDraft(recipe),
                                icon: const SmartCookSvgIcon('spark', size: 15),
                                label: const Text('Yêu cầu AI điều chỉnh'),
                              ),
                            OutlinedButton.icon(
                              onPressed: () => _handleReportRecipe(recipe),
                              icon: const SmartCookSvgIcon('shield', size: 15),
                              label: const Text('Báo cáo công thức sai'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                if (recipe.isAiGeneratedImage ||
                    (recipe.licenseInformation != null && recipe.licenseInformation!.isNotEmpty) ||
                    recipe.isOwner ||
                    (!recipe.hasVerifiedImage && widget.state.api.isConfigured && widget.state.isLoggedIn)) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (recipe.isAiGeneratedImage)
                        ScTag(
                          'Ảnh minh họa được tạo bằng AI',
                          color: c.warning.withValues(alpha: 0.14),
                          textColor: c.warning,
                        )
                      else if (recipe.licenseInformation != null && recipe.licenseInformation!.isNotEmpty)
                        ScTag(
                          recipe.licenseInformation!,
                          color: c.surfaceSecondary,
                          textColor: c.textSecondary,
                        ),
                      if (recipe.isOwner && widget.state.api.isConfigured && widget.state.isLoggedIn)
                        OutlinedButton.icon(
                          onPressed: _imageBusy ? null : () => _handleOwnerImageUpload(recipe),
                          icon: const SmartCookSvgIcon('camera', size: 15),
                          label: Text(_imageBusy ? 'Đang kiểm duyệt...' : 'Đổi ảnh & Xác minh AI'),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          ),
                        ),
                      if (!recipe.hasVerifiedImage && widget.state.api.isConfigured && widget.state.isLoggedIn)
                        OutlinedButton.icon(
                          onPressed: _imageBusy ? null : () => _handleCurateImage(recipe),
                          icon: const SmartCookSvgIcon('spark', size: 15),
                          label: Text(_imageBusy ? 'Đang tìm ảnh...' : 'Tìm & Xác minh ảnh món'),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          ),
                        ),
                    ],
                  ),
                ],
                if (dietaryTags.isNotEmpty || specialAudiences.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ...dietaryTags.map(
                        (tag) => ScTag(
                          DietaryMatcher.dietLabel(tag),
                          color: c.primarySoft,
                          textColor: c.primary,
                        ),
                      ),
                      ...specialAudiences.map(
                        (aud) => ScTag(
                          'Phù hợp: ${DietaryMatcher.audienceLabel(aud)}',
                          color: c.teal.withValues(alpha: c.isDark ? 0.22 : 0.14),
                          textColor: c.teal,
                        ),
                      ),
                    ],
                  ),
                ],
                if (allergyHits.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SmartCookCard(
                    backgroundColor: c.error.withValues(alpha: c.isDark ? 0.18 : 0.10),
                    borderColor: c.error.withValues(alpha: 0.45),
                    padding: const EdgeInsets.all(12),
                    borderRadius: SmartCookRadius.md,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SmartCookSvgIcon('shield', size: 18, color: c.error),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cảnh báo dị ứng gia đình!',
                                style: t.label.copyWith(color: c.error, fontSize: 13),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Công thức có chứa thành phần cần tránh: ${allergyHits.join(', ')}.',
                                style: t.caption.copyWith(color: c.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (dislikeHits.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SmartCookCard(
                    backgroundColor: c.warning.withValues(alpha: c.isDark ? 0.16 : 0.10),
                    borderColor: c.warning.withValues(alpha: 0.4),
                    padding: const EdgeInsets.all(12),
                    borderRadius: SmartCookRadius.md,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SmartCookSvgIcon('close', size: 16, color: c.warning),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Lưu ý: Món này có nguyên liệu gia đình không thích (${dislikeHits.join(', ')}).',
                            style: t.caption.copyWith(color: c.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                // Chức năng 7, 8, 9: Thời gian chuẩn bị & nấu, Độ khó, Khẩu phần mặc định
                Row(
                  children: [
                    _Metric(
                      icon: 'clock',
                      value: '${recipe.effectivePrepMinutes} phút',
                      label: 'Chuẩn bị',
                    ),
                    _Metric(
                      icon: 'flame',
                      value: '${recipe.effectiveCookMinutes} phút',
                      label: 'Thời gian nấu',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _Metric(
                      icon: 'spark',
                      value: recipe.difficulty,
                      label: 'Độ khó',
                    ),
                    _Metric(
                      icon: 'serving',
                      value: '${recipe.servings} người',
                      label: 'Khẩu phần mặc định',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Nút nhanh Lưu bộ sưu tập cá nhân
                OutlinedButton.icon(
                  onPressed: _openSaveToCollectionSheet,
                  icon: SmartCookSvgIcon(
                    'bookmark',
                    size: 16,
                    selected: inAnyCollection,
                    color: c.primary,
                    selectedColor: c.primary,
                  ),
                  label: Text(
                    inAnyCollection
                        ? 'Đã lưu trong bộ sưu tập cá nhân • Quản lý'
                        : 'Lưu vào bộ sưu tập cá nhân',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.primary,
                    side: BorderSide(color: c.primary.withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(SmartCookRadius.md),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionTitle('Nguyên liệu & định lượng'),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 8,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Mặc định: ${recipe.servings} người',
                                style: t.caption,
                              ),
                              if (servings != recipe.servings || _customAmounts.isNotEmpty)
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      servings = recipe.servings;
                                      _customAmounts.clear();
                                      _customCookingStates.clear();
                                    });
                                    _recomputeNutrition();
                                  },
                                  child: Text(
                                    'Đặt lại',
                                    style: t.caption.copyWith(
                                      color: c.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: servings > 1 ? () => _updateServings(servings - 1) : null,
                            icon: SmartCookSvgIcon('minus', size: 15, color: c.primary),
                          ),
                          Text(
                            '$servings người',
                            style: t.label.copyWith(color: c.isDark ? c.primary : c.primaryDeep),
                          ),
                          IconButton(
                            onPressed: () => _updateServings(servings + 1),
                            icon: SmartCookSvgIcon('plus', size: 15, color: c.primary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (familyMemberCount > 0)
                      ChoiceChip(
                        label: Text('Gia đình ($familyMemberCount người)'),
                        selected: servings == familyMemberCount,
                        onSelected: (_) => _updateServings(familyMemberCount),
                        selectedColor: c.primary,
                        checkmarkColor: c.buttonPrimaryFg,
                        labelStyle: t.caption.copyWith(
                          color: servings == familyMemberCount ? c.buttonPrimaryFg : c.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ...[1, 2, 4, 6].map((preset) {
                      final active = servings == preset;
                      return ChoiceChip(
                        label: Text('$preset người'),
                        selected: active,
                        onSelected: (_) => _updateServings(preset),
                        selectedColor: c.primarySoft,
                        checkmarkColor: c.primary,
                        labelStyle: t.caption.copyWith(
                          color: active ? c.primary : c.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    }),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Tích chọn nguyên liệu đã có sẵn trong bếp (hoặc bấm biểu tượng bút để chỉnh định lượng & sống/chín):',
                  style: t.caption,
                ),
                const SizedBox(height: 10),
                ...List.generate(recipe.ingredients.length, (idx) {
                  final ing = recipe.ingredients[idx];
                  final isChecked = _checkedIngredients.contains(ing.name);
                  final effectiveAmount = _customAmounts[idx] ?? (ing.amount * servings / recipe.servings);
                  final qtyText = KitchenFormatter.formatQuantity(
                    effectiveAmount,
                    ing.unit,
                    ingredientName: ing.name,
                  );
                  return InkWell(
                    onTap: () {
                      setState(() {
                        if (isChecked) {
                          _checkedIngredients.remove(ing.name);
                        } else {
                          _checkedIngredients.add(ing.name);
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: context.scMotion.ms(180),
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: isChecked ? c.primary : c.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isChecked ? c.primary : c.divider,
                                width: 1.5,
                              ),
                            ),
                            child: isChecked
                                ? Center(child: SmartCookSvgIcon('check', size: 13, color: c.buttonPrimaryFg))
                                : null,
                          ),
                          const SizedBox(width: 10),
                          SmartCookFoodImage(
                            imagePath: ing.imageUrl,
                            title: ing.name,
                            width: 34,
                            height: 34,
                            borderRadius: 9,
                            compact: true,
                            fallbackIcon: 'ingredient',
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isChecked ? '${ing.name} (Đã có sẵn)' : ing.name,
                              style: t.bodyMedium.copyWith(
                                color: isChecked ? c.textSecondary : c.textPrimary,
                                decoration: isChecked ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          Text(
                            qtyText,
                            style: t.label.copyWith(
                              color: isChecked ? c.textSecondary : c.primary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _editIngredientQuantity(idx, ing),
                            child: Padding(
                              padding: const EdgeInsets.all(5),
                              child: SmartCookSvgIcon('edit', size: 14, color: c.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                // Thẻ Thông tin dinh dưỡng món ăn (tự động tính theo nguyên liệu, khẩu phần & sống/chín)
                SmartCookCard(
                  padding: const EdgeInsets.all(14),
                  borderRadius: SmartCookRadius.lg,
                  borderColor: c.primary.withValues(alpha: 0.35),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SmartCookSvgIcon('heart-pulse', size: 18, color: c.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text('Thông tin dinh dưỡng món ăn', style: t.label.copyWith(fontSize: 14)),
                          ),
                          if (_loadingNutrition)
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: c.primary),
                            )
                          else if (_nutritionSummary != null)
                            ScTag(
                              '${_nutritionSummary!.matchedIngredientCount}/${_nutritionSummary!.totalIngredientCount} NL USDA',
                              color: c.primarySoft,
                              textColor: c.isDark ? c.primary : c.primaryDeep,
                            ),
                        ],
                      ),
                      if (_nutritionSummary != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: c.primarySoft,
                                  borderRadius: BorderRadius.circular(SmartCookRadius.md),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Mỗi khẩu phần (1 người)', style: t.caption),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${_nutritionSummary!.perServing.calories.round()} kcal',
                                      style: t.h2.copyWith(color: c.isDark ? c.primary : c.primaryDeep),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: c.surfaceSecondary,
                                  borderRadius: BorderRadius.circular(SmartCookRadius.md),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Tổng cả món ($servings người)', style: t.caption),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${_nutritionSummary!.total.calories.round()} kcal',
                                      style: t.h2.copyWith(color: c.textPrimary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ScTag('Protein: ${_nutritionSummary!.perServing.protein}g/phần', color: c.surfaceSecondary, textColor: c.textPrimary),
                            ScTag('Carb: ${_nutritionSummary!.perServing.carb}g/phần', color: c.surfaceSecondary, textColor: c.textPrimary),
                            ScTag('Béo: ${_nutritionSummary!.perServing.fat}g/phần', color: c.surfaceSecondary, textColor: c.textPrimary),
                            ScTag('Xơ: ${_nutritionSummary!.perServing.fiber}g', color: c.surfaceSecondary, textColor: c.textSecondary),
                            ScTag('Đường: ${_nutritionSummary!.perServing.sugar}g', color: c.surfaceSecondary, textColor: c.textSecondary),
                            ScTag('Natri: ${_nutritionSummary!.perServing.sodiumMg.round()}mg', color: c.surfaceSecondary, textColor: c.textSecondary),
                          ],
                        ),
                        if (_nutritionSummary!.missingIngredients.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Chưa có dữ liệu chuẩn cho: ${_nutritionSummary!.missingIngredients.join(", ")} (không tính ước đoán giả).',
                            style: t.caption.copyWith(color: c.warning),
                          ),
                        ],
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () => setState(() => _showNutritionBreakdown = !_showNutritionBreakdown),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    _showNutritionBreakdown
                                        ? 'Ẩn chi tiết từng nguyên liệu'
                                        : 'Xem chi tiết nguyên liệu (Sống / Chín)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                SmartCookSvgIcon(
                                  _showNutritionBreakdown ? 'chevron-up' : 'chevron-down',
                                  size: 14,
                                  color: c.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showNutritionBreakdown) ...[
                          const SizedBox(height: 6),
                          ...List.generate(_nutritionSummary!.ingredients.length, (i) {
                            final b = _nutritionSummary!.ingredients[i];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${b.ingredientName} (${b.weightGrams.round()}g)',
                                      style: t.caption.copyWith(color: c.textPrimary),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _customCookingStates[i] = b.cookingState == 'chin' ? 'song' : 'chin';
                                      });
                                      _recomputeNutrition();
                                    },
                                    child: ScTag(
                                      b.cookingState == 'chin' ? 'Chín' : 'Sống',
                                      color: c.primarySoft,
                                      textColor: c.isDark ? c.primary : c.primaryDeep,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    b.hasNutritionData && b.total != null
                                        ? '${b.total!.calories.round()} kcal'
                                        : 'Chưa có DL',
                                    style: t.caption.copyWith(
                                      color: b.hasNutritionData ? c.primary : c.warning,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final selection = await SmartCookBottomSheet.show<({Set<String> names, bool unknownPrices})>(
                      context: context,
                      builder: (_) => _MissingIngredientsShoppingSheet(
                        recipe: recipe,
                        servings: servings,
                        checkedAtHome: _checkedIngredients,
                        customAmounts: _customAmounts,
                        fridgeItems: widget.state.fridgeItems,
                        shoppingItems: widget.state.shoppingItems,
                        availableStapleNames: widget.state.availableStapleNames,
                        formatVnd: _formatVnd,
                      ),
                    );
                    if (selection == null || selection.names.isEmpty || !context.mounted) return;
                    final added = await widget.state.addScaledMissingIngredientsToShopping(
                      recipe,
                      servings,
                      onlyBuyNames: selection.names,
                      customAmounts: _customAmounts,
                      unknownPrices: selection.unknownPrices,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Đã thêm $added nguyên liệu cho "${recipe.name}" ($servings người) vào Đi chợ.',
                        ),
                        action: SnackBarAction(
                          label: 'Xem đi chợ',
                          textColor: Colors.white,
                          onPressed: () => Navigator.push(
                            context,
                            smartCookPageRoute(
                              context,
                              ShoppingScreen(state: widget.state),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  icon: SmartCookSvgIcon('cart', size: 16, color: c.primary),
                  label: Text('Thêm nguyên liệu thiếu ($servings người) vào Đi chợ'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.primary,
                    side: BorderSide(color: c.primary.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(SmartCookRadius.md),
                    ),
                  ),
                ),
                Divider(height: 28, color: c.divider),
                if (recipe.tools.isNotEmpty) ...[
                  const SectionTitle('Dụng cụ cần chuẩn bị'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: recipe.tools.map((tool) => ScTag(tool)).toList(),
                  ),
                  const SizedBox(height: 18),
                ],
                const SectionTitle('Hướng dẫn nấu từng bước'),
                const SizedBox(height: 12),
                ...List.generate(
                  recipe.detailedSteps.isNotEmpty
                      ? recipe.detailedSteps.length
                      : recipe.steps.length,
                  (i) {
                    final hasDetailed = i < recipe.detailedSteps.length;
                    final ds = hasDetailed ? recipe.detailedSteps[i] : null;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: SmartCookCard(
                        padding: const EdgeInsets.all(14),
                        borderRadius: SmartCookRadius.md,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: c.primarySoft,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  '${i + 1}',
                                  style: t.label.copyWith(color: c.primaryDeep),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (ds != null && ds.action.isNotEmpty) ...[
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            ds.action,
                                            style: t.label.copyWith(fontSize: 13.5, color: c.primaryDeep),
                                          ),
                                        ),
                                        ScTag('${ds.minutes} phút'),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(ds.instruction, style: t.bodyMedium),
                                    if (ds.ingredientsUsed.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        'Nguyên liệu: ${ds.ingredientsUsed.join(", ")}',
                                        style: t.caption,
                                      ),
                                    ],
                                    if (ds.doneCue.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Dấu hiệu đạt: ${ds.doneCue}',
                                        style: t.caption.copyWith(
                                          color: c.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ] else
                                    Text(recipe.steps[i], style: t.bodyMedium),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (recipe.tips.isNotEmpty || recipe.safetyNotes.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  SmartCookCard(
                    backgroundColor: c.surfaceSecondary,
                    padding: const EdgeInsets.all(14),
                    borderRadius: SmartCookRadius.md,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (recipe.tips.isNotEmpty) ...[
                          Text('Mẹo chế biến', style: t.label.copyWith(fontSize: 13)),
                          const SizedBox(height: 4),
                          ...recipe.tips.map(
                            (tip) => Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text('• $tip', style: t.caption),
                            ),
                          ),
                        ],
                        if (recipe.safetyNotes.isNotEmpty) ...[
                          if (recipe.tips.isNotEmpty) const SizedBox(height: 8),
                          Text('Lưu ý an toàn & dị ứng', style: t.label.copyWith(fontSize: 13, color: c.warning)),
                          const SizedBox(height: 3),
                          Text(recipe.safetyNotes, style: t.caption),
                        ],
                      ],
                    ),
                  ),
                ],
                if (recipe.nutritionEstimate != null && recipe.nutritionEstimate!.calories > 0) ...[
                  const SizedBox(height: 10),
                  SmartCookCard(
                    padding: const EdgeInsets.all(12),
                    borderRadius: SmartCookRadius.md,
                    child: Row(
                      children: [
                        SmartCookSvgIcon('spark', size: 17, color: c.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Ước lượng AI (1 phần): ~${recipe.nutritionEstimate!.calories} kcal • '
                            'Đạm ${recipe.nutritionEstimate!.protein.toStringAsFixed(1)}g • '
                            'Tinh bột ${recipe.nutritionEstimate!.carbs.toStringAsFixed(1)}g • '
                            'Chất béo ${recipe.nutritionEstimate!.fat.toStringAsFixed(1)}g (${recipe.nutritionEstimate!.note})',
                            style: t.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                // Chức năng 8: Chi phí dự kiến theo khẩu phần
                SmartCookCard(
                  backgroundColor: c.accent.withValues(alpha: 0.12),
                  borderColor: c.accent.withValues(alpha: 0.35),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      SmartCookSvgIcon('spark', size: 20, color: c.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              recipe.cost <= 0
                                  ? 'Chi phí dự kiến ($servings người): Chưa ước lượng'
                                  : 'Chi phí dự kiến ($servings người): ${_formatVnd(scaledCost)}',
                              style: t.label.copyWith(color: c.textPrimary, fontSize: 13.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              recipe.cost <= 0
                                  ? 'Bạn có thể tự thêm giá thực tế ở mục Đi chợ sau khi mua • ${recipe.minutes} phút.'
                                  : 'Khoảng ${_formatVnd(costPerPerson)}/người (ước lượng tham khảo, có thể sửa giá thực tế ở mục Đi chợ) • ${recipe.minutes} phút.',
                              style: t.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SmartCookButton(
                  label: 'Bắt đầu nấu (Bộ đếm thời gian)',
                  icon: 'cooking-pot',
                  onPressed: () => Navigator.push(
                    context,
                    smartCookPageRoute(
                      context,
                      StepCookingScreen(
                        recipe: recipe,
                        state: widget.state,
                        servings: servings,
                        customIngredientsPayload: _buildIngredientsNutritionPayload(),
                        initialNutrition: _nutritionSummary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SmartCookButton(
                  label: 'Đánh dấu đã hoàn thành món (+50 EXP)',
                  icon: 'check',
                  secondary: true,
                  onPressed: () async {
                    final msg = await widget.state.markRecipeCompletedManually(recipe);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(msg)),
                    );
                  },
                ),
                const SizedBox(height: 10),
                SmartCookButton(
                  label: 'Chụp ảnh & Khoe thành phẩm',
                  icon: 'camera',
                  secondary: true,
                  onPressed: () async {
                    final shared = await SmartCookBottomSheet.show<String>(
                      context: context,
                      builder: (_) => CreateCommunityPostSheet(
                        state: widget.state,
                        preselectedDish: recipe.name,
                        initialText:
                            'Mình vừa nấu xong món ${recipe.name} cùng SmartCook! Thành phẩm nóng hổi thơm ngon lắm nha.',
                      ),
                    );
                    if (shared != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            shared == 'story'
                                ? 'Đã chia sẻ thành phẩm "${recipe.name}" lên Tin (24h)!'
                                : 'Đã đăng thành phẩm "${recipe.name}" lên Cộng đồng!',
                          ),
                        ),
                      );
                    }
                  },
                ),
                Divider(height: 36, color: c.divider),
                // Chức năng 11: Đánh giá và nhận xét món ăn
                Row(
                  children: [
                    const Expanded(child: SectionTitle('Đánh giá & nhận xét')),
                    SmartCookSvgIcon('star', size: 16, color: c.accent),
                    const SizedBox(width: 4),
                    Text(
                      '${recipe.rating.toStringAsFixed(1)} (${recipe.reviewCount})',
                      style: t.label.copyWith(color: c.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SmartCookCard(
                  padding: const EdgeInsets.all(14),
                  borderRadius: SmartCookRadius.md,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasMyReview
                            ? 'Cập nhật đánh giá của bạn'
                            : (recipe.isAiGeneratedContent
                                ? 'Đánh giá công thức AI sau khi nấu thử'
                                : 'Đánh giá món ăn này'),
                        style: t.label,
                      ),
                      const SizedBox(height: 4),
                      CheckboxListTile(
                        value: _cookedTested,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(
                          'Tôi đã nấu thử món này theo công thức (+EXP)',
                          style: t.bodySmall.copyWith(fontWeight: FontWeight.w600),
                        ),
                        onChanged: (v) => setState(() => _cookedTested = v ?? false),
                      ),
                      const SizedBox(height: 4),
                      Text('Đánh giá tổng thể (hương vị & trải nghiệm):', style: t.caption),
                      const SizedBox(height: 4),
                      Row(
                        children: List.generate(5, (idx) {
                          final starNum = idx + 1;
                          final active = starNum <= _selectedStars;
                          return IconButton(
                            tooltip: '$starNum sao',
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                            onPressed: () => setState(() => _selectedStars = starNum),
                            icon: SmartCookSvgIcon(
                              'star',
                              size: 24,
                              selected: active,
                              color: active ? c.accent : c.divider,
                              selectedColor: c.accent,
                            ),
                          );
                        }),
                      ),
                      if (_cookedTested) ...[
                        const SizedBox(height: 6),
                        Text('Độ chuẩn công thức & định lượng:', style: t.caption),
                        const SizedBox(height: 4),
                        Row(
                          children: List.generate(5, (idx) {
                            final accNum = idx + 1;
                            final active = accNum <= _accuracyStars;
                            return IconButton(
                              tooltip: 'Độ chuẩn $accNum/5',
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                              onPressed: () => setState(() => _accuracyStars = accNum),
                              icon: SmartCookSvgIcon(
                                'star',
                                size: 20,
                                selected: active,
                                color: active ? c.primary : c.divider,
                                selectedColor: c.primary,
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: const [
                            ('CHUAN_VI', 'Chuẩn vị'),
                            ('HOI_NGOT', 'Hơi ngọt'),
                            ('HOI_MAN', 'Hơi mặn'),
                            ('CAN_CHINH_DINH_LUONG', 'Cần chỉnh định lượng'),
                          ].map((pair) {
                            final sel = _feasibilityNote == pair.$1;
                            return ChoiceChip(
                              label: Text(pair.$2),
                              selected: sel,
                              onSelected: (_) => setState(() => _feasibilityNote = pair.$1),
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 8),
                      SmartCookTextField(
                        controller: _reviewCtrl,
                        label: 'Nhận xét của bạn',
                        hint: 'Chia sẻ cảm nhận về hương vị, độ chính xác định lượng hoặc mẹo nhỏ...',
                        maxLines: 3,
                      ),
                      const SizedBox(height: 10),
                      SmartCookButton(
                        label: _submittingReview
                            ? 'Đang gửi...'
                            : (hasMyReview ? 'Cập nhật đánh giá' : 'Gửi đánh giá'),
                        icon: 'check',
                        height: 42,
                        onPressed: _submittingReview ? null : _submitReview,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (_loadingReviews)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2.2)),
                  )
                else if (_reviews.isEmpty)
                  Text(
                    'Chưa có nhận xét nào. Hãy là người đầu tiên đánh giá món ăn này nhé!',
                    style: t.bodySmall,
                  )
                else
                  ..._reviews.map(
                    (rv) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SmartCookCard(
                        padding: const EdgeInsets.all(12),
                        borderRadius: SmartCookRadius.md,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                SmartCookAvatar(
                                  name: rv.authorName,
                                  imagePath: rv.authorAvatarUrl,
                                  size: 34,
                                  radius: 12,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(rv.authorName, style: t.label.copyWith(fontSize: 13)),
                                      Row(
                                        children: [
                                          ...List.generate(
                                            5,
                                            (sIdx) => Padding(
                                              padding: const EdgeInsets.only(right: 2),
                                              child: SmartCookSvgIcon(
                                                'star',
                                                size: 12,
                                                color: sIdx < rv.rating ? c.accent : c.divider,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(_formatDate(rv.updatedAt ?? rv.createdAt), style: t.caption),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (rv.isOwner)
                                  IconButton(
                                    tooltip: 'Xóa đánh giá',
                                    icon: SmartCookSvgIcon('trash', size: 16, color: c.error),
                                    onPressed: () => _deleteReview(rv),
                                  ),
                              ],
                            ),
                            if (rv.cookedTested) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  ScTag(
                                    'Đã nấu thử',
                                    color: c.primarySoft,
                                    textColor: c.primaryDeep,
                                  ),
                                  if (rv.accuracyRating != null)
                                    ScTag('Độ chuẩn: ${rv.accuracyRating}/5'),
                                  if (rv.feasibilityNote != null && rv.feasibilityNote!.isNotEmpty)
                                    ScTag(switch (rv.feasibilityNote!) {
                                      'CHUAN_VI' => 'Chuẩn vị',
                                      'HOI_NGOT' => 'Hơi ngọt',
                                      'HOI_MAN' => 'Hơi mặn',
                                      'CAN_CHINH_DINH_LUONG' => 'Cần chỉnh định lượng',
                                      _ => rv.feasibilityNote!,
                                    }),
                                ],
                              ),
                            ],
                            if (rv.comment.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(rv.comment, style: t.bodyMedium),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  String _amount(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(1);
}

class _SaveToCollectionSheet extends StatefulWidget {
  const _SaveToCollectionSheet({
    required this.state,
    required this.recipe,
  });

  final AppState state;
  final Recipe recipe;

  @override
  State<_SaveToCollectionSheet> createState() => _SaveToCollectionSheetState();
}

class _SaveToCollectionSheetState extends State<_SaveToCollectionSheet> {
  final TextEditingController _newNameCtrl = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _newNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _createAndAdd() async {
    final name = _newNameCtrl.text.trim();
    if (name.length < 2) return;
    setState(() => _creating = true);
    try {
      final col = await widget.state.createRecipeCollection(name: name);
      await widget.state.toggleRecipeInCollection(col.id, widget.recipe.id);
      _newNameCtrl.clear();
      if (mounted) {
        setState(() => _creating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã tạo bộ sưu tập "$name" và lưu món vào!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _creating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final collections = widget.state.recipeCollections;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.78),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: c.divider,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Lưu vào bộ sưu tập cá nhân', style: t.h2),
            const SizedBox(height: 4),
            Text(
              'Chọn bộ sưu tập để lưu "${widget.recipe.name}" hoặc tạo bộ sưu tập mới.',
              style: t.bodySmall,
            ),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: collections.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final col = collections[i];
                  final checked = col.containsRecipe(widget.recipe.id);
                  return SmartCookCard(
                    onTap: () async {
                      try {
                        await widget.state.toggleRecipeInCollection(col.id, widget.recipe.id);
                        if (mounted) setState(() {});
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                        );
                      }
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    backgroundColor: checked ? c.primarySoft : c.background,
                    borderColor: checked ? c.primary : c.divider,
                    borderRadius: SmartCookRadius.md,
                    child: Row(
                      children: [
                        SmartCookSvgIcon(
                          'bookmark',
                          size: 18,
                          selected: checked,
                          color: c.textSecondary,
                          selectedColor: c.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(col.name, style: t.label),
                              Text('${col.recipeIds.length} công thức', style: t.caption),
                            ],
                          ),
                        ),
                        Checkbox(
                          value: checked,
                          activeColor: c.primary,
                          onChanged: (_) async {
                            try {
                              await widget.state.toggleRecipeInCollection(col.id, widget.recipe.id);
                              if (mounted) setState(() {});
                            } catch (_) {}
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: SmartCookTextField(
                    controller: _newNameCtrl,
                    label: 'Tạo bộ sưu tập mới',
                    hint: 'Ví dụ: Món cuối tuần',
                  ),
                ),
                const SizedBox(width: 8),
                SmartCookButton(
                  label: _creating ? '...' : 'Tạo',
                  expand: false,
                  height: 48,
                  onPressed: _creating ? null : _createAndAdd,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Màn hình Bộ sưu tập công thức cá nhân (Chức năng 12).
class RecipeCollectionsScreen extends StatefulWidget {
  const RecipeCollectionsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<RecipeCollectionsScreen> createState() => _RecipeCollectionsScreenState();
}

class _RecipeCollectionsScreenState extends State<RecipeCollectionsScreen> {
  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.state.api.isConfigured) {
        widget.state.refreshRecipeCollections();
      }
    });
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _openCreateCollectionDialog() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final created = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'bookmark',
      title: 'Tạo bộ sưu tập mới',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SmartCookTextField(
            controller: nameCtrl,
            label: 'Tên bộ sưu tập *',
            hint: 'Ví dụ: Bữa sáng nhanh, Thực đơn giảm cân',
          ),
          const SizedBox(height: 10),
          SmartCookTextField(
            controller: descCtrl,
            label: 'Mô tả ngắn',
            hint: 'Ghi chú tùy chọn...',
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Tạo')),
      ],
    );
    if (created == true && nameCtrl.text.trim().length >= 2 && mounted) {
      try {
        await widget.state.createRecipeCollection(
          name: nameCtrl.text.trim(),
          description: descCtrl.text.trim(),
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
          );
        }
      }
    }
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final collections = widget.state.recipeCollections;

    return DecorativeScaffold(
      decorationOpacity: 0.72,
      appBar: AppBar(
        title: const Text('Bộ sưu tập cá nhân'),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        actions: [
          IconButton(
            tooltip: 'Tạo bộ sưu tập mới',
            onPressed: _openCreateCollectionDialog,
            icon: const SmartCookSvgIcon('add', size: 22),
          ),
        ],
      ),
      body: collections.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: SmartCookEmptyState(
                  title: 'Chưa có bộ sưu tập nào',
                  description: 'Tạo bộ sưu tập để lưu các công thức bạn muốn nấu lại.',
                  icon: 'bookmark',
                  actionLabel: 'Tạo bộ sưu tập',
                  onAction: _openCreateCollectionDialog,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              itemCount: collections.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final col = collections[i];
                final colRecipes = widget.state.recipesInCollection(col);
                return SmartCookCard(
                  onTap: () => Navigator.push(
                    context,
                    smartCookPageRoute(
                      context,
                      _CollectionDetailScreen(state: widget.state, collection: col),
                    ),
                  ),
                  padding: const EdgeInsets.all(14),
                  borderRadius: SmartCookRadius.lg,
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: colRecipes.isNotEmpty
                            ? SmartCookFoodImage(
                                imagePath: colRecipes.first.imageUrl,
                                title: col.name,
                                width: 54,
                                height: 54,
                                borderRadius: 14,
                                compact: true,
                              )
                            : Center(
                                child: SmartCookSvgIcon('bookmark', size: 22, color: c.primary),
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(col.name, style: t.h3.copyWith(fontSize: 15)),
                            const SizedBox(height: 3),
                            Text(
                              '${colRecipes.length} công thức${col.description.isNotEmpty ? ' • ${col.description}' : ''}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.caption,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Xóa bộ sưu tập',
                        icon: SmartCookSvgIcon('trash', size: 17, color: c.error),
                        onPressed: () async {
                          try {
                            await widget.state.deleteRecipeCollection(col.id);
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _CollectionDetailScreen extends StatefulWidget {
  const _CollectionDetailScreen({
    required this.state,
    required this.collection,
  });

  final AppState state;
  final RecipeCollection collection;

  @override
  State<_CollectionDetailScreen> createState() => _CollectionDetailScreenState();
}

class _CollectionDetailScreenState extends State<_CollectionDetailScreen> {
  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final colRecipes = widget.state.recipesInCollection(widget.collection);

    return DecorativeScaffold(
      decorationOpacity: 0.72,
      appBar: AppBar(
        title: Text(widget.collection.name),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
      ),
      body: colRecipes.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(22),
                child: SmartCookEmptyState(
                  title: 'Bộ sưu tập đang trống',
                  description: 'Mở bất kỳ công thức nào và bấm biểu tượng Lưu để thêm vào đây.',
                  icon: 'bookmark',
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              itemCount: colRecipes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final r = colRecipes[i];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SmartCookRecipeCard(
                      recipe: r,
                      isSaved: widget.state.isRecipeSaved(r),
                      heroTagPrefix: 'col-${widget.collection.id}',
                      onFavorite: () async {
                        await widget.state.toggleSaved(r);
                      },
                      onTap: () => Navigator.push(
                        context,
                        smartCookPageRoute(
                          context,
                          RecipeDetailScreen(state: widget.state, recipe: r),
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        await widget.state.toggleRecipeInCollection(widget.collection.id, r.id);
                      },
                      icon: SmartCookSvgIcon('close', size: 13, color: c.error),
                      label: Text(
                        'Gỡ khỏi bộ sưu tập',
                        style: context.scText.caption.copyWith(color: c.error),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.value, required this.label});
  final String icon, value, label;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: SmartCookCard(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          borderRadius: SmartCookRadius.md,
          child: Column(
            children: [
              SmartCookSvgIcon(icon, size: 17, color: c.primary),
              const SizedBox(height: 6),
              Text(value, style: t.label.copyWith(fontSize: 12.5)),
              const SizedBox(height: 2),
              Text(label, style: t.caption.copyWith(fontSize: 10.5), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class _IngredientFilterSheet extends StatefulWidget {
  const _IngredientFilterSheet({
    required this.initialValue,
    required this.fridgeNames,
  });

  final String initialValue;
  final List<String> fridgeNames;

  @override
  State<_IngredientFilterSheet> createState() => _IngredientFilterSheetState();
}

class _IngredientFilterSheetState extends State<_IngredientFilterSheet> {
  late final TextEditingController _ctrl;

  static const _commonIngredients = [
    'Cần ô',
    'Trứng',
    'Thịt gà',
    'Thịt heo',
    'Thịt bò',
    'Cá hồi',
    'Tôm',
    'Cà chua',
    'Đậu hũ',
  ];

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return SmartCookGlassSheetContainer(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Lọc món theo nguyên liệu', style: t.h2),
              const SizedBox(height: 6),
              Text(
                'Nhập tên nguyên liệu hoặc chọn nhanh từ tủ lạnh của bạn.',
                style: t.bodySmall,
              ),
              const SizedBox(height: 14),
              SmartCookTextField(
                controller: _ctrl,
                label: 'Tên nguyên liệu',
                hint: 'Ví dụ: Cần ô, Cá hồi, Trứng gà, Cà chua...',
                prefixIcon: 'search',
              ),
              if (widget.fridgeNames.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('Đang có trong tủ lạnh', style: t.label.copyWith(fontSize: 12.5)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: widget.fridgeNames
                      .map(
                        (name) => ActionChip(
                          label: Text(name, style: t.caption.copyWith(color: c.primary)),
                          backgroundColor: c.primarySoft,
                          side: BorderSide(color: c.primary.withValues(alpha: 0.35)),
                          onPressed: () => Navigator.pop(context, name),
                        ),
                      )
                      .toList(),
                ),
              ],
              const SizedBox(height: 14),
              Text('Nguyên liệu phổ biến', style: t.label.copyWith(fontSize: 12.5)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _commonIngredients
                    .map(
                      (name) => ActionChip(
                        label: Text(name, style: t.caption),
                        backgroundColor: c.background,
                        side: BorderSide(color: c.divider),
                        onPressed: () => Navigator.pop(context, name),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, ''),
                      child: const Text('Bỏ lọc'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SmartCookButton(
                      label: 'Áp dụng',
                      height: 44,
                      onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
    );
  }
}

class _MissingIngredientsShoppingSheet extends StatefulWidget {
  const _MissingIngredientsShoppingSheet({
    required this.recipe,
    required this.servings,
    required this.checkedAtHome,
    required this.customAmounts,
    required this.fridgeItems,
    required this.shoppingItems,
    this.availableStapleNames = const {},
    required this.formatVnd,
  });

  final Recipe recipe;
  final int servings;
  final Set<String> checkedAtHome;
  final Map<int, double> customAmounts;
  final List<FridgeItem> fridgeItems;
  final List<ShoppingItem> shoppingItems;
  final Set<String> availableStapleNames;
  final String Function(int) formatVnd;

  @override
  State<_MissingIngredientsShoppingSheet> createState() =>
      _MissingIngredientsShoppingSheetState();
}

class _MissingIngredientsShoppingSheetState
    extends State<_MissingIngredientsShoppingSheet> {
  late final List<bool> _selected;
  late final List<bool> _inFridge;
  late final List<bool> _inStaple;
  late final List<bool> _inShopping;
  late final List<bool> _markedHave;
  late final List<int> _estimatedPrices;
  late bool _unknownPrices;

  @override
  void initState() {
    super.initState();
    final note = 'Món: ${widget.recipe.name} (${widget.servings} người)';
    _unknownPrices = widget.recipe.cost <= 0;
    _estimatedPrices = KitchenFormatter.distributeRecipeIngredientPrices(
      widget.recipe,
      widget.servings,
    );

    _inFridge = [];
    _inStaple = [];
    _inShopping = [];
    _markedHave = [];
    _selected = [];

    for (final ing in widget.recipe.ingredients) {
      final hasFridge = widget.fridgeItems.any(
        (f) => !f.isExpired && KitchenFormatter.namesOverlap(f.name, ing.name),
      );
      final hasStaple = !hasFridge &&
          widget.availableStapleNames.any((s) => KitchenFormatter.namesOverlap(s, ing.name));
      final hasShop = widget.shoppingItems.any(
        (s) =>
            !s.bought &&
            KitchenFormatter.namesOverlap(s.name, ing.name) &&
            (s.sourceNote ?? '') == note,
      );
      final markedHome = widget.checkedAtHome.contains(ing.name);
      _inFridge.add(hasFridge);
      _inStaple.add(hasStaple);
      _inShopping.add(hasShop);
      _markedHave.add(markedHome);
      _selected.add(!hasFridge && !hasShop && !markedHome);
    }
  }

  void _selectAllMissingOnly() {
    setState(() {
      for (int i = 0; i < _selected.length; i++) {
        _selected[i] = !_inFridge[i] && !_inShopping[i] && !_markedHave[i];
      }
    });
  }

  void _toggleAll(bool value) {
    setState(() {
      for (int i = 0; i < _selected.length; i++) {
        _selected[i] = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final selectedCount = _selected.where((e) => e).length;
    final markedHomeCount = _markedHave.where((e) => e).length;
    final totalEst = _unknownPrices
        ? 0
        : List.generate(widget.recipe.ingredients.length, (i) => _selected[i] ? _estimatedPrices[i] : 0)
            .fold<int>(0, (a, b) => a + b);

    return SmartCookGlassSheetContainer(
      maxHeightFactor: 0.88,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Chọn nguyên liệu đưa vào Đi chợ (${widget.servings} người)',
                  style: t.h3.copyWith(fontSize: 16),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const SmartCookSvgIcon('close', size: 18),
              ),
            ],
          ),
          Text(
            markedHomeCount > 0
                ? 'Bạn đã đánh dấu $markedHomeCount món có sẵn ở bếp; hãy kiểm tra lại và tích đúng các món cần mua:'
                : 'Tích chọn chính xác những nguyên liệu bạn cần mua (món có trong tủ lạnh đã tạm bỏ chọn):',
            style: t.caption,
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                ActionChip(
                  label: Text('Chọn tất cả (${widget.recipe.ingredients.length})', style: t.caption),
                  onPressed: () => _toggleAll(true),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 8),
                ActionChip(
                  label: Text('Chỉ món còn thiếu', style: t.caption),
                  onPressed: _selectAllMissingOnly,
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 8),
                if (_inStaple.any((e) => e)) ...[
                  ActionChip(
                    label: Text('Bỏ gia vị nền', style: t.caption),
                    onPressed: () {
                      setState(() {
                        for (int i = 0; i < _selected.length; i++) {
                          if (_inStaple[i]) _selected[i] = false;
                        }
                      });
                    },
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 8),
                ],
                ActionChip(
                  label: Text('Bỏ chọn hết', style: t.caption),
                  onPressed: () => _toggleAll(false),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: widget.recipe.ingredients.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (ctx, i) {
                final ing = widget.recipe.ingredients[i];
                final rawAmt = widget.customAmounts[i] ??
                    ing.amountForServings(widget.servings, widget.recipe.servings);
                final qtyText = KitchenFormatter.formatQuantity(
                  rawAmt,
                  ing.unit,
                  ingredientName: ing.name,
                );
                final price = _unknownPrices || i >= _estimatedPrices.length
                    ? 0
                    : _estimatedPrices[i];

                String? statusBadge;
                Color? badgeColor;
                if (_inShopping[i]) {
                  statusBadge = 'Đã trong Đi chợ';
                  badgeColor = c.accent;
                } else if (_inFridge[i]) {
                  statusBadge = 'Có trong tủ lạnh';
                  badgeColor = c.success;
                } else if (_inStaple[i]) {
                  statusBadge = 'Gia vị nền sẵn có';
                  badgeColor = c.success;
                } else if (_markedHave[i]) {
                  statusBadge = 'Đã tích có sẵn';
                  badgeColor = c.primary;
                }

                return InkWell(
                  onTap: () => setState(() => _selected[i] = !_selected[i]),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    decoration: BoxDecoration(
                      color: _selected[i]
                          ? c.primarySoft.withValues(alpha: 0.55)
                          : c.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _selected[i] ? c.primary.withValues(alpha: 0.4) : c.divider,
                      ),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _selected[i],
                          onChanged: (v) => setState(() => _selected[i] = v ?? false),
                          activeColor: c.primary,
                          visualDensity: VisualDensity.compact,
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(ing.name, style: t.label.copyWith(fontSize: 13.5)),
                              const SizedBox(height: 2),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(qtyText, style: t.caption.copyWith(color: c.primary)),
                                  if (statusBadge != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: badgeColor!.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        statusBadge,
                                        style: t.caption.copyWith(
                                          color: badgeColor,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          price <= 0 ? 'Chưa rõ giá' : '~${widget.formatVnd(price)}',
                          style: t.caption.copyWith(
                            color: price <= 0 ? c.textSecondary : c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            value: _unknownPrices,
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              'Chưa rõ giá từng món (ghi nhận "Chưa rõ giá", cập nhật sau)',
              style: t.bodySmall,
            ),
            onChanged: (v) => setState(() => _unknownPrices = v ?? false),
          ),
          if (!_unknownPrices && totalEst > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Ước tính tham khảo cho $selectedCount món: ~${widget.formatVnd(totalEst)} (có thể sửa giá thực tế khi mua).',
                style: t.caption,
              ),
            ),
          SmartCookButton(
            label: selectedCount == 0
                ? 'Hãy chọn ít nhất 1 nguyên liệu'
                : 'Thêm $selectedCount món vào Đi chợ',
            icon: 'cart',
            onPressed: selectedCount == 0
                ? null
                : () {
                    final names = <String>{};
                    for (int i = 0; i < widget.recipe.ingredients.length; i++) {
                      if (_selected[i]) names.add(widget.recipe.ingredients[i].name);
                    }
                    Navigator.pop(
                      context,
                      (names: names, unknownPrices: _unknownPrices),
                    );
                  },
          ),
        ],
      ),
    );
  }
}

class _EditAiDraftSheet extends StatefulWidget {
  const _EditAiDraftSheet({required this.draft});
  final Recipe draft;

  @override
  State<_EditAiDraftSheet> createState() => _EditAiDraftSheetState();
}

class _EditAiDraftSheetState extends State<_EditAiDraftSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _servingsCtrl;
  late final TextEditingController _prepCtrl;
  late final TextEditingController _cookCtrl;
  late final TextEditingController _ingsCtrl;
  late final TextEditingController _stepsCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.draft.name);
    _servingsCtrl = TextEditingController(text: widget.draft.servings.toString());
    _prepCtrl = TextEditingController(text: widget.draft.effectivePrepMinutes.toString());
    _cookCtrl = TextEditingController(text: widget.draft.effectiveCookMinutes.toString());
    _ingsCtrl = TextEditingController(
      text: widget.draft.ingredients
          .map((e) => '${e.name} | ${e.amount == e.amount.roundToDouble() ? e.amount.toInt() : e.amount} | ${e.unit}')
          .join('\n'),
    );
    _stepsCtrl = TextEditingController(text: widget.draft.steps.join('\n'));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _servingsCtrl.dispose();
    _prepCtrl.dispose();
    _cookCtrl.dispose();
    _ingsCtrl.dispose();
    _stepsCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Tên món ăn phải ít nhất 2 ký tự.');
      return;
    }
    final ings = <RecipeIngredient>[];
    for (final line in _ingsCtrl.text.split('\n')) {
      final t = line.trim();
      if (t.isEmpty) continue;
      final parts = t.split('|').map((e) => e.trim()).toList();
      final iName = parts[0];
      if (iName.isEmpty) continue;
      final amt = parts.length > 1
          ? (double.tryParse(parts[1].replaceAll(',', '.')) ?? 0.0)
          : 1.0;
      final unit = parts.length > 2 && parts[2].isNotEmpty ? parts[2] : 'phần';
      if (amt <= 0) {
        setState(() => _error = 'Định lượng của "$iName" phải lớn hơn 0.');
        return;
      }
      ings.add(RecipeIngredient(iName, amt, unit));
    }
    final steps = _stepsCtrl.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (ings.length < 2 || steps.length < 2) {
      setState(() => _error = 'Cần ít nhất 2 nguyên liệu và 2 bước chế biến.');
      return;
    }
    final prep = (int.tryParse(_prepCtrl.text.trim()) ?? 10).clamp(0, 300);
    final cook = (int.tryParse(_cookCtrl.text.trim()) ?? 15).clamp(1, 480);
    final serv = (int.tryParse(_servingsCtrl.text.trim()) ?? 2).clamp(1, 20);

    final updated = Recipe(
      id: widget.draft.id,
      name: name,
      category: widget.draft.category,
      minutes: prep + cook,
      prepMinutes: prep,
      cookMinutes: cook,
      difficulty: widget.draft.difficulty,
      cost: widget.draft.cost,
      servings: serv,
      description: widget.draft.description,
      ingredients: ings,
      steps: steps,
      recipeSource: widget.draft.recipeSource,
      contentVerificationStatus: widget.draft.contentVerificationStatus,
      isAiDraft: widget.draft.isAiDraft,
      isOwner: true,
      privacyKey: widget.draft.privacyKey,
      privacy: widget.draft.privacy,
      tools: widget.draft.tools,
      tips: widget.draft.tips,
      safetyNotes: widget.draft.safetyNotes,
      regionVariantsNote: widget.draft.regionVariantsNote,
      nutritionEstimate: widget.draft.nutritionEstimate,
      validationSummary: 'Đã được chỉnh sửa thủ công bởi bạn.',
    );
    Navigator.pop(context, updated);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return SmartCookGlassSheetContainer(
      maxHeightFactor: 0.90,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text('Chỉnh sửa bản nháp công thức', style: t.h2)),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const SmartCookSvgIcon('close', size: 20),
              ),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 12, bottom: 14),
              children: [
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_error!, style: t.bodySmall.copyWith(color: c.error)),
                  ),
                  const SizedBox(height: 10),
                ],
                SmartCookTextField(controller: _nameCtrl, label: 'Tên món ăn'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SmartCookTextField(
                        controller: _servingsCtrl,
                        label: 'Khẩu phần',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SmartCookTextField(
                        controller: _prepCtrl,
                        label: 'Chuẩn bị (p)',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SmartCookTextField(
                        controller: _cookCtrl,
                        label: 'Nấu (p)',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SmartCookTextField(
                  controller: _ingsCtrl,
                  label: 'Nguyên liệu (mỗi dòng: Tên | Số lượng | Đơn vị)',
                  maxLines: 6,
                ),
                const SizedBox(height: 10),
                SmartCookTextField(
                  controller: _stepsCtrl,
                  label: 'Các bước thực hiện (mỗi dòng 1 bước)',
                  maxLines: 6,
                ),
              ],
            ),
          ),
          SmartCookButton(label: 'Cập nhật bản nháp', icon: 'check', onPressed: _save),
        ],
      ),
    );
  }
}

class _ReportRecipeSheet extends StatefulWidget {
  const _ReportRecipeSheet({required this.state, required this.recipe});
  final AppState state;
  final Recipe recipe;

  @override
  State<_ReportRecipeSheet> createState() => _ReportRecipeSheetState();
}

class _ReportRecipeSheetState extends State<_ReportRecipeSheet> {
  final TextEditingController _detailCtrl = TextEditingController();
  String _reason = 'Sai định lượng nguyên liệu';
  bool _submitting = false;

  static const _reasons = [
    'Sai định lượng nguyên liệu',
    'Thiếu nguyên liệu thiết yếu',
    'Nhầm sang món ăn khác',
    'Bước nấu thiếu logic / khó làm',
    'Nguy cơ dị ứng hoặc an toàn thực phẩm',
  ];

  @override
  void dispose() {
    _detailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final msg = await widget.state.reportRecipeIssue(
        recipe: widget.recipe,
        reason: _reason,
        details: _detailCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context, msg);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return SmartCookGlassSheetContainer(
      maxHeightFactor: 0.78,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Báo cáo công thức chưa chính xác', style: t.h2)),
              IconButton(
                onPressed: _submitting ? null : () => Navigator.pop(context),
                icon: const SmartCookSvgIcon('close', size: 20),
              ),
            ],
          ),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Text('Món: ${widget.recipe.name}', style: t.label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _reasons
                .map(
                  (r) => ChoiceChip(
                    label: Text(r),
                    selected: _reason == r,
                    onSelected: (_) => setState(() => _reason = r),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          SmartCookTextField(
            controller: _detailCtrl,
            label: 'Chi tiết cần sửa (không bắt buộc)',
            hint: 'Ví dụ: thiếu 350ml dầu ăn khi chiên ngập dầu...',
            maxLines: 3,
          ),
          const SizedBox(height: 14),
          SmartCookButton(
            label: _submitting ? 'Đang gửi báo cáo...' : 'Gửi báo cáo cho SmartCook',
            icon: 'shield',
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}
