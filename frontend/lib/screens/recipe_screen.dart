import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/dietary_matcher.dart';
import '../models/app_models.dart';
import '../models/nutrition_models.dart';
import '../services/nutrition_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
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

  @override
  void initState() {
    super.initState();
    familyFit = widget.state.hasFamilyPersonalization &&
        (widget.state.dietaryPreferences.autoApplyFamilyFilter ||
            widget.state.allFamilyAllergies.isNotEmpty);
    widget.state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    search.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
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
    if (q.length < 2 || _loadingAiRecipes) return;
    setState(() => _loadingAiRecipes = true);
    try {
      final msg = await widget.state.aiSearchRecipes(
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
          SizedBox(
            height: 40,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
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
                    backgroundColor: c.surface,
                    side: BorderSide(color: favoritesOnly ? c.primary : c.divider),
                    labelStyle: t.caption.copyWith(
                      color: favoritesOnly ? c.buttonPrimaryFg : c.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ...categories.map((cat) {
                  final selected = category == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      onSelected: (_) => setState(() => category = cat),
                      selectedColor: c.primary,
                      backgroundColor: c.surface,
                      side: BorderSide(color: selected ? c.primary : c.divider),
                      labelStyle: t.caption.copyWith(
                        color: selected ? c.buttonPrimaryFg : c.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Hàng lọc 2: Độ khó + Nguyên liệu + Xóa lọc
          SizedBox(
            height: 36,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              children: [
                ...difficulties.map((diff) {
                  final selected = difficulty == diff;
                  final label = diff == 'Tất cả' ? 'Mọi độ khó' : 'Độ khó: $diff';
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) => setState(() => difficulty = diff),
                      selectedColor: c.primarySoft,
                      backgroundColor: c.surface,
                      side: BorderSide(
                        color: selected ? c.primary : c.divider,
                      ),
                      labelStyle: t.caption.copyWith(
                        color: selected ? c.primary : c.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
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
          ),
          const SizedBox(height: 8),
          // Hàng lọc 3: Nhu cầu gia đình, đối tượng (Trẻ em / Người lớn tuổi / Mang thai) & chế độ ăn (Chay / Ít dầu / Ít đường / Giàu đạm)
          SizedBox(
            height: 36,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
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
                    backgroundColor: c.surface,
                    side: BorderSide(color: familyFit ? c.primary : c.primary.withValues(alpha: 0.45)),
                    labelStyle: t.caption.copyWith(
                      color: familyFit ? c.buttonPrimaryFg : c.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ...DietaryMatcher.specialAudienceKeys.map((audKey) {
                  final selected = selectedAudience == audKey;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(DietaryMatcher.audienceLabel(audKey)),
                      selected: selected,
                      onSelected: (_) => setState(
                        () => selectedAudience = selected ? '' : audKey,
                      ),
                      selectedColor: c.teal,
                      backgroundColor: c.surface,
                      side: BorderSide(color: selected ? c.teal : c.divider),
                      labelStyle: t.caption.copyWith(
                        color: selected ? Colors.white : c.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }),
                ...DietaryMatcher.allDietKeys.map((dietKey) {
                  final selected = selectedDiet == dietKey;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(DietaryMatcher.dietLabel(dietKey)),
                      selected: selected,
                      onSelected: (_) => setState(
                        () => selectedDiet = selected ? '' : dietKey,
                      ),
                      selectedColor: c.primarySoft,
                      backgroundColor: c.surface,
                      side: BorderSide(color: selected ? c.primary : c.divider),
                      labelStyle: t.caption.copyWith(
                        color: selected ? c.primary : c.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }),
              ],
            ),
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

                if (results.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SmartCookEmptyState(
                            title: effectiveAiKeyword.isNotEmpty
                                ? 'Chưa có sẵn món "$effectiveAiKeyword" trong kho'
                                : 'Chưa có công thức khớp bộ lọc hiện tại',
                            description: canUseAi
                                ? 'Bấm nút bên dưới để AI Gemini tạo ngay 3 công thức phổ biến và lưu vào ứng dụng!'
                                : 'Thử điều chỉnh bộ lọc đối tượng, chế độ dinh dưỡng hoặc hồ sơ gia đình nhé.',
                            icon: 'search',
                            actionLabel: _hasActiveFilters && !canUseAi ? 'Xóa bộ lọc' : null,
                            onAction: _hasActiveFilters && !canUseAi ? _clearAllFilters : null,
                          ),
                          if (canUseAi) ...[
                            const SizedBox(height: 14),
                            SmartCookButton(
                              label: _loadingAiRecipes
                                  ? 'AI đang tìm công thức phổ biến...'
                                  : 'AI tạo thêm công thức "$effectiveAiKeyword"',
                              icon: 'ai',
                              onPressed: _loadingAiRecipes
                                  ? null
                                  : () => _runAiDiscoverRecipes(effectiveAiKeyword),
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

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 25),
                  itemCount: results.length + (canUseAi ? 1 : 0),
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    if (canUseAi && i == results.length) {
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
                                    'Muốn thêm nhiều món "$effectiveAiKeyword" phổ biến hơn?',
                                    style: t.label.copyWith(color: c.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'AI Gemini sẽ gợi ý thêm 3 công thức biến tấu phổ biến hiện nay và lưu thẳng vào kho món ăn.',
                              style: t.caption,
                            ),
                            const SizedBox(height: 10),
                            SmartCookButton(
                              label: _loadingAiRecipes
                                  ? 'AI đang tạo công thức...'
                                  : 'AI tìm thêm công thức "$effectiveAiKeyword"',
                              icon: 'spark',
                              height: 42,
                              onPressed: _loadingAiRecipes
                                  ? null
                                  : () => _runAiDiscoverRecipes(effectiveAiKeyword),
                            ),
                          ],
                        ),
                      );
                    }
                    final r = results[i];
                    return SmartCookRecipeCard(
                      recipe: r,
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
  bool _loadingReviews = false;
  bool _submittingReview = false;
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

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            title: Text('Điều chỉnh: ${ing.name}', style: t.h3),
            content: Column(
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
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
              TextButton(
                onPressed: () {
                  final parsed = double.tryParse(amtCtrl.text.replaceAll(',', '.').trim());
                  if (parsed != null && parsed > 0) {
                    _customAmounts[index] = parsed;
                    _customCookingStates[index] = selectedState;
                    Navigator.pop(ctx, true);
                  }
                },
                child: Text('Cập nhật', style: t.label.copyWith(color: c.primary)),
              ),
            ],
          ),
        );
      },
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
      final msg = await widget.state.submitRecipeReview(
        widget.recipe,
        rating: _selectedStars,
        comment: _reviewCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _reviews = widget.state.cachedReviewsFor(widget.recipe.id);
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

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final recipe = widget.recipe;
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
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          recipe.saved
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
                    selected: recipe.saved,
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
                        title: recipe.name,
                        borderRadius: 0,
                      ),
                    )
                  : SmartCookFoodImage(
                      imagePath: recipe.imageUrl,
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
                  children: [
                    ScTag(recipe.category),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SmartCookSvgIcon('star', size: 15, color: c.accent),
                          const SizedBox(width: 4),
                          Text(
                            recipe.rating.toStringAsFixed(1),
                            style: t.label.copyWith(fontSize: 12.5),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              recipe.reviewCount > 0
                                  ? '(${recipe.reviewCount} đánh giá)'
                                  : '(Chưa có đánh giá)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.caption,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(recipe.name, style: t.display.copyWith(fontSize: 25)),
                const SizedBox(height: 8),
                Text(recipe.description, style: t.bodySmall.copyWith(fontSize: 13.5)),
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
                        backgroundColor: c.surface,
                        side: BorderSide(
                          color: servings == familyMemberCount ? c.primary : c.primary.withValues(alpha: 0.45),
                        ),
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
                        backgroundColor: c.surface,
                        side: BorderSide(color: active ? c.primary : c.divider),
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
                  'Tích chọn nguyên liệu đã có sẵn hoặc nhấn biểu tượng bút để điều chỉnh định lượng & sống/chín:',
                  style: t.caption,
                ),
                const SizedBox(height: 10),
                ...List.generate(recipe.ingredients.length, (idx) {
                  final ing = recipe.ingredients[idx];
                  final isChecked = _checkedIngredients.contains(ing.name);
                  final effectiveAmount = _customAmounts[idx] ?? (ing.amount * servings / recipe.servings);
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
                              ing.name,
                              style: t.bodyMedium.copyWith(
                                color: isChecked ? c.textSecondary : c.textPrimary,
                                decoration: isChecked ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          Text(
                            '${_amount(effectiveAmount)} ${ing.unit}',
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
                    final added = await widget.state.addScaledMissingIngredientsToShopping(
                      recipe,
                      servings,
                      alreadyHaveNames: _checkedIngredients,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          added == 0
                              ? 'Các nguyên liệu còn lại đã có trong bếp/tủ lạnh hoặc trong danh sách đi chợ!'
                              : 'Đã thêm $added nguyên liệu cho "${recipe.name}" ($servings người) vào Đi chợ.',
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
                const SectionTitle('Hướng dẫn nấu từng bước'),
                const SizedBox(height: 12),
                ...List.generate(
                  recipe.steps.length,
                  (i) => Padding(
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
                            child: Text(recipe.steps[i], style: t.bodyMedium),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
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
                              'Chi phí dự kiến ($servings người): ${_formatVnd(scaledCost)}',
                              style: t.label.copyWith(color: c.textPrimary, fontSize: 13.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Khoảng ${_formatVnd(costPerPerson)}/người • Mặc định ${_formatVnd(recipe.cost)} cho ${recipe.servings} người • ${recipe.minutes} phút.',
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
                  label: 'Chụp ảnh & Khoe thành phẩm',
                  icon: 'camera',
                  secondary: true,
                  onPressed: () async {
                    final shared = await showModalBottomSheet<String>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      enableDrag: true,
                      backgroundColor: Colors.transparent,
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
                        hasMyReview ? 'Cập nhật đánh giá của bạn' : 'Đánh giá món ăn này',
                        style: t.label,
                      ),
                      const SizedBox(height: 8),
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
                      const SizedBox(height: 8),
                      SmartCookTextField(
                        controller: _reviewCtrl,
                        label: 'Nhận xét của bạn',
                        hint: 'Chia sẻ cảm nhận về hương vị, độ dễ làm hoặc mẹo nhỏ...',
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
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tạo bộ sưu tập mới'),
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
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tạo')),
        ],
      ),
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
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(SmartCookRadius.md),
          border: Border.all(color: c.divider),
        ),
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
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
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
      ),
    );
  }
}
