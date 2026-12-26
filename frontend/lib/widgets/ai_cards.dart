import 'dart:async';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../screens/food_diary_screen.dart';
import '../screens/fridge_screen.dart';
import '../screens/health_profile_screen.dart';
import '../screens/learning_hub_screen.dart';
import '../screens/planner_screen.dart';
import '../screens/recipe_screen.dart';
import '../screens/shopping_screen.dart';
import '../screens/step_cooking_screen.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'horizontal_bar.dart';
import 'liquid_glass.dart';
import 'recipe_visual_card.dart';
import 'sc_icon.dart';

/// Hiển thị câu trả lời AI có định dạng tiêu đề, gạch đầu dòng, tô đậm (**) và khối lưu ý,
/// không bao giờ để lộ ký tự `**` thô ra màn hình.
class FormattedAiMessage extends StatelessWidget {
  const FormattedAiMessage({super.key, required this.text});
  final String text;

  static final RegExp _boldSpanRegex = RegExp(r'\*\*([^*\n]+?)\*\*');

  static String _stripFormattingMarks(String s) =>
      s.replaceAll('**', '').replaceAll('__', '').replaceAll('`', '').replaceAll('*', '');

  static String _prepareLine(String line) {
    var s = line.replaceAll('\r', '').trimRight();
    s = s.replaceFirst(RegExp(r'^#{1,6}\s*'), '');
    s = s.replaceFirst(RegExp(r'^\s*(?:-|•|\*(?!\*))\s+'), '• ');
    return s;
  }

  static List<InlineSpan> _buildRichSpans(
    String input,
    TextStyle baseStyle,
    TextStyle boldStyle, {
    bool boldLeadBeforeColon = false,
  }) {
    if (input.contains('**')) {
      final spans = <InlineSpan>[];
      var cursor = 0;
      for (final m in _boldSpanRegex.allMatches(input)) {
        if (m.start > cursor) {
          final plain = _stripFormattingMarks(input.substring(cursor, m.start));
          if (plain.isNotEmpty) spans.add(TextSpan(text: plain, style: baseStyle));
        }
        final highlighted = _stripFormattingMarks(m.group(1) ?? '');
        if (highlighted.isNotEmpty) {
          spans.add(TextSpan(text: highlighted, style: boldStyle));
        }
        cursor = m.end;
      }
      if (cursor < input.length) {
        final tail = _stripFormattingMarks(input.substring(cursor));
        if (tail.isNotEmpty) spans.add(TextSpan(text: tail, style: baseStyle));
      }
      return spans.isEmpty
          ? [TextSpan(text: _stripFormattingMarks(input), style: baseStyle)]
          : spans;
    }

    final clean = _stripFormattingMarks(input);
    if (boldLeadBeforeColon) {
      final colonIdx = clean.indexOf(':');
      if (colonIdx > 1 && colonIdx <= 38) {
        return [
          TextSpan(text: clean.substring(0, colonIdx + 1), style: boldStyle),
          TextSpan(text: clean.substring(colonIdx + 1), style: baseStyle),
        ];
      }
    }
    return [TextSpan(text: clean, style: baseStyle)];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final rawLines = text.split('\n');
    final widgets = <Widget>[];
    final bodyStyle = t.bodyMedium.copyWith(color: c.textPrimary, height: 1.48);
    final boldBodyStyle = bodyStyle.copyWith(fontWeight: FontWeight.w700, color: c.textPrimary);

    for (final rawLine in rawLines) {
      final line = _prepareLine(rawLine);
      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 8));
        continue;
      }
      final trimmed = line.trim();
      final cleanNoStars = _stripFormattingMarks(trimmed);
      final isBullet = cleanNoStars.startsWith('• ');
      final numberedMatch = RegExp(r'^(\d+\.)\s+(.*)$').firstMatch(trimmed);
      final isHeading = !isBullet &&
          numberedMatch == null &&
          cleanNoStars.length <= 74 &&
          cleanNoStars.endsWith(':');

      final isCallout = !isHeading &&
          (cleanNoStars.startsWith('💡') ||
              cleanNoStars.startsWith('⏰') ||
              cleanNoStars.startsWith('⚠️') ||
              cleanNoStars.startsWith('💛') ||
              cleanNoStars.startsWith('Mẹo nhỏ:') ||
              cleanNoStars.startsWith('Lưu ý:'));

      if (isHeading) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 5),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 15,
                  margin: const EdgeInsets.only(right: 7),
                  decoration: BoxDecoration(
                    color: c.primary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Expanded(
                  child: Text(
                    cleanNoStars,
                    style: t.label.copyWith(
                      color: c.primary,
                      fontSize: 13.8,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else if (isCallout) {
        final isWarning = cleanNoStars.startsWith('⚠️');
        final accent = isWarning ? c.warning : c.primary;
        widgets.add(
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: c.isDark ? 0.16 : 0.09),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: accent.withValues(alpha: c.isDark ? 0.28 : 0.2),
                width: 0.8,
              ),
            ),
            child: Text.rich(
              TextSpan(
                children: _buildRichSpans(
                  trimmed,
                  bodyStyle,
                  boldBodyStyle.copyWith(
                    color: isWarning ? c.warning : (c.isDark ? c.primary : c.primaryDeep),
                  ),
                  boldLeadBeforeColon: true,
                ),
              ),
            ),
          ),
        );
      } else if (isBullet) {
        final contentPart = trimmed.replaceFirst(RegExp(r'^•\s*'), '');
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 5, left: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1, right: 7),
                  child: Text(
                    '•',
                    style: bodyStyle.copyWith(color: c.primary, fontWeight: FontWeight.w800),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: _buildRichSpans(
                        contentPart,
                        bodyStyle,
                        boldBodyStyle,
                        boldLeadBeforeColon: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else if (numberedMatch != null) {
        final numPrefix = '${numberedMatch.group(1)} ';
        final rest = numberedMatch.group(2) ?? '';
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: numPrefix,
                    style: boldBodyStyle.copyWith(color: c.primary),
                  ),
                  ..._buildRichSpans(rest, bodyStyle, boldBodyStyle, boldLeadBeforeColon: true),
                ],
              ),
            ),
          ),
        );
      } else {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text.rich(
              TextSpan(
                children: _buildRichSpans(
                  trimmed,
                  bodyStyle,
                  boldBodyStyle,
                  boldLeadBeforeColon: trimmed.contains(':') && trimmed.indexOf(':') <= 24,
                ),
              ),
            ),
          ),
        );
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: widgets);
  }
}

/// Khối thẻ kết quả chuẩn hóa hiển thị bên dưới tin nhắn AI (công thức, dinh dưỡng, học tập, quiz, BMI, đồng hồ).
class AiResponseCardsSection extends StatelessWidget {
  const AiResponseCardsSection({
    super.key,
    required this.state,
    this.cardType,
    this.cards = const [],
    this.timerSuggestion,
    this.deepLink,
    this.onSendQuickMessage,
  });

  final AppState state;
  final String? cardType;
  final List<Map<String, dynamic>> cards;
  final Map<String, dynamic>? timerSuggestion;
  final String? deepLink;
  final ValueChanged<String>? onSendQuickMessage;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];

    if (timerSuggestion != null) {
      final sec = (timerSuggestion!['seconds'] as num?)?.toInt() ?? 0;
      final label = timerSuggestion!['label']?.toString() ?? 'Hẹn giờ nấu ăn';
      if (sec > 0) {
        children.add(AiCookingTimerCard(initialSeconds: sec, label: label));
      }
    }

    if (cards.isNotEmpty) {
      switch (cardType) {
        case 'RecipeCard':
          children.add(_buildRecipeCards(context, cards));
          break;
        case 'DishImagesCard':
          children.add(_DishImagesGroupedCard(cards: cards, state: state, onAskQuick: onSendQuickMessage));
          break;
        case 'MealPlanPreview':
          if ((cards.first['slots'] as List<dynamic>?)?.isNotEmpty == true) {
            children.add(_MealPlanStructuredCard(plan: cards.first, state: state, onAskQuick: onSendQuickMessage));
          }
          break;
        case 'NutritionSummary':
          children.add(_NutritionSummaryCard(card: cards.first, state: state));
          break;
        case 'CookingStepCard':
          children.add(_CookingStepHelperCard(card: cards.first, state: state));
          break;
        case 'LearningQuizCard':
          children.add(_InlineQuizCard(questions: cards, state: state));
          break;
        case 'TopicUnlockCard':
        case 'LearningSuggestionCard':
          children.add(_LearningTopicsCard(topics: cards, state: state));
          break;
        case 'BMIResultCard':
          children.add(_BmiResultAiCard(card: cards.first, state: state));
          break;
        case 'ShoppingListPreview':
        case 'NutritionLogPreview':
        case 'CommunityPostPreview':
          // Các loại này đã có AiActionPreviewCard tương tác & xác nhận đi kèm.
          break;
      }
    }

    if (deepLink != null && deepLink!.isNotEmpty) {
      children.add(_buildDeepLinkButton(context, deepLink!));
    }

    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            children[i],
          ],
        ],
      ),
    );
  }

  Widget _buildDeepLinkButton(BuildContext context, String link) {
    String label = 'Mở màn hình liên quan';
    VoidCallback? action;
    if (link.contains('learning')) {
      label = 'Mở Lộ trình Học nấu ăn';
      action = () => Navigator.push(
            context,
            smartCookPageRoute(context, LearningHubScreen(state: state)),
          );
    } else if (link.contains('planner')) {
      label = 'Mở Thực đơn tuần';
      action = () => Navigator.push(
            context,
            smartCookPageRoute(context, PlannerScreen(state: state)),
          );
    } else if (link.contains('shopping')) {
      label = 'Mở Danh sách đi chợ';
      action = () => Navigator.push(
            context,
            smartCookPageRoute(context, ShoppingScreen(state: state)),
          );
    } else if (link.contains('diary') || link.contains('nutrition')) {
      label = 'Mở Nhật ký dinh dưỡng';
      action = () => Navigator.push(
            context,
            smartCookPageRoute(context, FoodDiaryScreen(state: state)),
          );
    }
    if (action == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: action,
        icon: const SmartCookSvgIcon('arrow', size: 15),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        ),
      ),
    );
  }

  Widget _buildRecipeCards(BuildContext context, List<Map<String, dynamic>> items) {
    String? resolveUrl(dynamic raw) {
      final s = raw?.toString().trim() ?? '';
      if (s.isEmpty) return null;
      if (s.startsWith('/api/') && state.api.isConfigured) {
        return '${state.api.baseUrl}$s';
      }
      return s;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: items.take(5).map((card) {
        final rId = card['recipeId']?.toString() ?? '';
        final name = card['dishName']?.toString() ?? card['name']?.toString() ?? 'Món ngon SmartCook';
        final aiGen = card['isAiGenerated'] == true || card['aiGenerated'] == true;
        final mins = (card['minutes'] as num?)?.toInt() ?? 20;
        final matchPct = (card['matchPercent'] as num?)?.toInt();
        final matchedIngs = (card['matchedIngredients'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList();
        final missing = (card['missingIngredients'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList();
        final cost = (card['cost'] as num?)?.toInt() ?? 0;
        final calories = card['caloriesPerServing'] as num?;

        Recipe? matchedCatalog;
        if (rId.isNotEmpty) {
          for (final r in state.recipes) {
            if (r.id == rId) {
              matchedCatalog = r;
              break;
            }
          }
        }
        matchedCatalog ??= state.recipes.cast<Recipe?>().firstWhere(
              (r) => r != null && r.name.toLowerCase().trim() == name.toLowerCase().trim(),
              orElse: () => null,
            );

        final effectiveRecipe = matchedCatalog ??
            Recipe(
              id: rId.isNotEmpty ? rId : 'ai-${name.hashCode}',
              name: name,
              category: card['category']?.toString() ?? 'Gợi ý AI',
              minutes: mins,
              difficulty: card['difficulty']?.toString() ?? 'Dễ',
              cost: cost,
              servings: (card['servings'] as num?)?.toInt() ?? state.familyServingCount,
              description: card['description']?.toString() ??
                  (aiGen ? 'Công thức do SmartCook AI đề xuất.' : ''),
              imageUrl: resolveUrl(card['imageUrl']),
              thumbnailUrl: resolveUrl(card['thumbnailUrl']),
              imageType: card['imageType']?.toString(),
              verificationStatus: card['verificationStatus']?.toString(),
              imageSource: card['imageSource']?.toString(),
              licenseInformation: card['licenseInformation']?.toString(),
              isAiGeneratedImage: card['isAiGeneratedImage'] == true,
              ingredients: (card['ingredients'] as List<dynamic>? ?? []).map((ing) {
                if (ing is Map) {
                  return RecipeIngredient(
                    (ing['name'] ?? '').toString(),
                    (ing['amount'] as num?)?.toDouble() ?? 1,
                    (ing['unit'] ?? 'phần').toString(),
                  );
                }
                return RecipeIngredient(ing.toString(), 1, 'phần');
              }).toList(),
              steps: (card['steps'] as List<dynamic>? ?? [])
                  .map((s) => s.toString())
                  .where((s) => s.isNotEmpty)
                  .toList(),
            );

        return RecipeVisualCard(
          state: state,
          recipe: effectiveRecipe,
          matchPercent: matchPct,
          matchedIngredients: matchedIngs,
          missingIngredients: missing,
          caloriesPerServing: calories,
          isAiRecipeIdea: aiGen,
        );
      }).toList(),
    );
  }
}

/// Thẻ Action Preview bắt buộc xác nhận trước khi AI ghi/sửa dữ liệu thật của người dùng.
class AiActionPreviewCard extends StatefulWidget {
  const AiActionPreviewCard({
    super.key,
    required this.state,
    required this.actionPreview,
    this.onActionUpdated,
    this.onNavigateTarget,
  });

  final AppState state;
  final Map<String, dynamic> actionPreview;
  final ValueChanged<Map<String, dynamic>>? onActionUpdated;
  final VoidCallback? onNavigateTarget;

  @override
  State<AiActionPreviewCard> createState() => _AiActionPreviewCardState();
}

class _AiActionPreviewCardState extends State<AiActionPreviewCard> {
  bool _submitting = false;
  late String _mealType;
  late List<Map<String, dynamic>> _nutritionItems;
  late List<bool> _checkedListItems;
  late int _slotDayOrder;
  late String _slotMealType;
  TextEditingController? _postTitleCtrl;
  TextEditingController? _postContentCtrl;
  TextEditingController? _postHashCtrl;
  TextEditingController? _tipContentCtrl;
  TextEditingController? _bmiHeightCtrl;
  TextEditingController? _bmiWeightCtrl;
  String _postPrivacy = 'public';
  String _bmiGoal = 'giu_dang';

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
  }

  @override
  void didUpdateWidget(covariant AiActionPreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actionPreview['id'] != widget.actionPreview['id']) {
      _syncFromWidget();
    }
  }

  void _syncFromWidget() {
    final p = _payload();
    _mealType = (p['mealType']?.toString() ?? 'trua').toLowerCase();
    final rawNut = p['items'] as List<dynamic>? ?? [];
    _nutritionItems = rawNut
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    _checkedListItems = List<bool>.filled(_nutritionItems.length, true);
    _slotDayOrder = ((p['dayOrder'] as num?)?.toInt() ?? 0).clamp(0, 6);
    _slotMealType = (p['mealType']?.toString() ?? 'toi').toLowerCase();

    final type = _actionType;
    if (type == 'CREATE_COMMUNITY_POST') {
      _postTitleCtrl?.dispose();
      _postContentCtrl?.dispose();
      _postHashCtrl?.dispose();
      _postTitleCtrl = TextEditingController(text: p['title']?.toString() ?? '');
      _postContentCtrl = TextEditingController(text: p['content']?.toString() ?? '');
      _postHashCtrl = TextEditingController(text: p['hashtags']?.toString() ?? '');
      _postPrivacy = p['privacy']?.toString() == 'private' ? 'private' : 'public';
    } else if (type == 'SAVE_COOKING_TIP') {
      _tipContentCtrl?.dispose();
      _tipContentCtrl = TextEditingController(text: p['tipContent']?.toString() ?? '');
    } else if (type == 'SAVE_BMI_PROFILE') {
      _bmiHeightCtrl?.dispose();
      _bmiWeightCtrl?.dispose();
      _bmiHeightCtrl = TextEditingController(text: (p['heightCm'] ?? 165).toString());
      _bmiWeightCtrl = TextEditingController(text: (p['weightKg'] ?? 58).toString());
      _bmiGoal = p['goalType']?.toString() ?? 'giu_dang';
    }
  }

  @override
  void dispose() {
    _postTitleCtrl?.dispose();
    _postContentCtrl?.dispose();
    _postHashCtrl?.dispose();
    _tipContentCtrl?.dispose();
    _bmiHeightCtrl?.dispose();
    _bmiWeightCtrl?.dispose();
    super.dispose();
  }

  String get _actionId => widget.actionPreview['id']?.toString() ?? '';
  String get _actionType => widget.actionPreview['actionType']?.toString() ?? '';
  String get _status => widget.actionPreview['status']?.toString() ?? 'PENDING_CONFIRMATION';

  Map<String, dynamic> _payload() {
    final raw = widget.actionPreview['payload'];
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{};
  }

  Map<String, dynamic>? _buildOverrides() {
    switch (_actionType) {
      case 'SAVE_NUTRITION_LOG':
        return {
          'mealType': _mealType,
          'items': _nutritionItems,
        };
      case 'CREATE_COMMUNITY_POST':
        return {
          'title': _postTitleCtrl?.text.trim() ?? '',
          'content': _postContentCtrl?.text.trim() ?? '',
          'hashtags': _postHashCtrl?.text.trim() ?? '',
          'privacy': _postPrivacy,
        };
      case 'SAVE_COOKING_TIP':
        return {'tipContent': _tipContentCtrl?.text.trim() ?? ''};
      case 'SAVE_BMI_PROFILE':
        return {
          'heightCm': double.tryParse(_bmiHeightCtrl?.text.trim() ?? '') ?? 165.0,
          'weightKg': double.tryParse(_bmiWeightCtrl?.text.trim() ?? '') ?? 58.0,
          'goalType': _bmiGoal,
        };
      case 'ADD_TO_MEAL_PLAN':
        return {
          'dayOrder': _slotDayOrder,
          'mealType': _slotMealType,
        };
      case 'ADD_SHOPPING_ITEMS':
      case 'ADD_FRIDGE_ITEMS':
        final selected = <Map<String, dynamic>>[];
        for (int i = 0; i < _nutritionItems.length; i++) {
          if (i < _checkedListItems.length && _checkedListItems[i]) {
            selected.add(_nutritionItems[i]);
          }
        }
        return {'items': selected};
      default:
        return null;
    }
  }

  Future<void> _confirm() async {
    if (_submitting || _actionId.isEmpty) return;
    setState(() => _submitting = true);
    try {
      final res = await widget.state.api.confirmAiAction(
        _actionId,
        overrides: _buildOverrides(),
      );
      final updated = res['action'] is Map
          ? Map<String, dynamic>.from(res['action'] as Map)
          : {...widget.actionPreview, 'status': 'CONFIRMED', 'result': res['result']};
      await widget.state.syncAfterAiActionConfirm(
        _actionType,
        res['result'] is Map ? Map<String, dynamic>.from(res['result'] as Map) : null,
      );
      widget.onActionUpdated?.call(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((res['message'] ?? 'Đã lưu thao tác thành công!').toString()),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _cancel() async {
    if (_submitting || _actionId.isEmpty) return;
    setState(() => _submitting = true);
    try {
      final res = await widget.state.api.cancelAiAction(_actionId);
      final updated = res['action'] is Map
          ? Map<String, dynamic>.from(res['action'] as Map)
          : {...widget.actionPreview, 'status': 'CANCELLED'};
      widget.onActionUpdated?.call(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final pending = _status == 'PENDING_CONFIRMATION';
    final confirmed = _status == 'CONFIRMED';

    return Container(
      margin: const EdgeInsets.only(top: 10),
      child: LiquidGlassBox(
        level: LiquidGlassLevel.premium,
        borderRadius: BorderRadius.circular(16),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SmartCookSvgIcon(
                  confirmed ? 'check' : 'spark',
                  size: 17,
                  color: confirmed ? c.success : c.primary,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    widget.actionPreview['title']?.toString() ?? 'Xem trước hành động AI',
                    style: t.label.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                ScTag(
                  confirmed
                      ? 'ĐÃ LƯU'
                      : (pending ? 'CHỜ XÁC NHẬN' : (_status == 'CANCELLED' ? 'ĐÃ HỦY' : _status)),
                  color: confirmed
                      ? c.success.withValues(alpha: 0.15)
                      : (pending ? c.primarySoft : c.surfaceSecondary),
                  textColor: confirmed ? c.success : c.primaryDeep,
                ),
              ],
            ),
            if ((widget.actionPreview['summary']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(widget.actionPreview['summary'].toString(), style: t.caption),
            ],
            const SizedBox(height: 8),
            _buildEditablePreviewBody(context, pending),
            const SizedBox(height: 10),
            if (pending)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting ? null : _cancel,
                      style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                      child: const Text('Hủy'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _confirm,
                      icon: _submitting
                          ? SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: c.buttonPrimaryFg),
                            )
                          : SmartCookSvgIcon('check', size: 15, color: c.buttonPrimaryFg),
                      label: Text(_submitting ? 'Đang lưu...' : _confirmLabel()),
                      style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                    ),
                  ),
                ],
              )
            else if (confirmed) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '✓ Dữ liệu đã được đồng bộ vào tài khoản SmartCook của bạn.',
                      style: t.caption.copyWith(color: c.success, fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onNavigateTarget ?? () => _defaultNavigate(context),
                    child: const Text('Xem ngay'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _confirmLabel() => switch (_actionType) {
        'SAVE_NUTRITION_LOG' => 'Lưu Nhật ký',
        'SAVE_MEAL_PLAN' || 'ADD_TO_MEAL_PLAN' => 'Lưu Thực đơn',
        'ADD_SHOPPING_ITEMS' => 'Thêm vào Đi chợ',
        'ADD_FRIDGE_ITEMS' => 'Lưu vào Tủ lạnh',
        'CREATE_COMMUNITY_POST' => 'Đăng bài',
        'SAVE_BMI_PROFILE' => 'Lưu Hồ sơ BMI',
        _ => 'Xác nhận lưu',
      };

  void _defaultNavigate(BuildContext context) {
    Widget? target;
    switch (_actionType) {
      case 'SAVE_NUTRITION_LOG':
        target = FoodDiaryScreen(state: widget.state);
        break;
      case 'SAVE_MEAL_PLAN':
      case 'ADD_TO_MEAL_PLAN':
        target = PlannerScreen(state: widget.state);
        break;
      case 'ADD_SHOPPING_ITEMS':
        target = ShoppingScreen(state: widget.state);
        break;
      case 'ADD_FRIDGE_ITEMS':
        target = FridgeScreen(state: widget.state);
        break;
      case 'SAVE_BMI_PROFILE':
        target = HealthProfileScreen(state: widget.state);
        break;
    }
    if (target != null) {
      Navigator.push(context, smartCookPageRoute(context, target));
    }
  }

  Widget _buildEditablePreviewBody(BuildContext context, bool editable) {
    final c = context.scColors;
    final t = context.scText;
    final p = _payload();

    switch (_actionType) {
      case 'SAVE_NUTRITION_LOG':
        final mealOptions = {'sang': 'Sáng', 'trua': 'Trưa', 'toi': 'Tối', 'phu': 'Phụ'};
        final totalKcal = _nutritionItems.fold<double>(
          0,
          (sum, it) => sum + ((it['calories'] as num?)?.toDouble() ?? 0),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: mealOptions.entries.map((e) {
                final sel = _mealType == e.key;
                return ChoiceChip(
                  label: Text(e.value, style: t.caption),
                  selected: sel,
                  visualDensity: VisualDensity.compact,
                  onSelected: editable ? (_) => setState(() => _mealType = e.key) : null,
                );
              }).toList(),
            ),
            const SizedBox(height: 6),
            for (int i = 0; i < _nutritionItems.length; i++) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 5),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: c.surfaceSecondary.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_nutritionItems[i]['dishName']?.toString() ?? 'Món ăn',
                              style: t.bodySmall.copyWith(fontWeight: FontWeight.w700)),
                          Text(
                            '${((_nutritionItems[i]['calories'] as num?)?.toDouble() ?? 0).round()} kcal • '
                            'Đạm ${((_nutritionItems[i]['protein'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)}g • '
                            '${_nutritionItems[i]['sourceLabel'] ?? 'Ước tính'}',
                            style: t.caption,
                          ),
                        ],
                      ),
                    ),
                    if (editable) ...[
                      IconButton(
                        tooltip: 'Giảm khẩu phần',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _adjustServing(i, -0.5),
                        icon: const SmartCookSvgIcon('minus', size: 15),
                      ),
                      Text(
                        '${((_nutritionItems[i]['servingMultiplier'] as num?)?.toDouble() ?? 1.0).toStringAsFixed(1)}x',
                        style: t.caption.copyWith(fontWeight: FontWeight.w700),
                      ),
                      IconButton(
                        tooltip: 'Tăng khẩu phần',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _adjustServing(i, 0.5),
                        icon: const SmartCookSvgIcon('plus', size: 15),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            Text(
              'Tổng ước tính: ${totalKcal.round()} kcal (Chưa cân gram chính xác, có thể chỉnh +/- khẩu phần)',
              style: t.caption.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w600),
            ),
          ],
        );

      case 'SAVE_MEAL_PLAN':
        final slots = (p['slots'] as List<dynamic>? ?? []).whereType<Map>().toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final s in slots.take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  children: [
                    ScTag(s['dayLabel']?.toString() ?? 'Ngày', color: c.primarySoft, textColor: c.primaryDeep),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${s['mealLabel'] ?? s['mealType']}: ${s['dishName']}',
                        style: t.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text('${s['estimatedCalories'] ?? 450} kcal', style: t.caption),
                  ],
                ),
              ),
            if (slots.length > 6)
              Text('...và ${slots.length - 6} bữa khác trong thực đơn', style: t.caption),
          ],
        );

      case 'ADD_TO_MEAL_PLAN':
        const dayLabels = ['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'CN'];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Món: ${p['dishName'] ?? ''}', style: t.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _slotDayOrder,
                    decoration: const InputDecoration(labelText: 'Ngày', isDense: true),
                    items: List.generate(
                      7,
                      (idx) => DropdownMenuItem(value: idx, child: Text(dayLabels[idx])),
                    ),
                    onChanged: editable ? (v) => setState(() => _slotDayOrder = v ?? 0) : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: {'sang', 'trua', 'toi'}.contains(_slotMealType) ? _slotMealType : 'toi',
                    decoration: const InputDecoration(labelText: 'Bữa', isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'sang', child: Text('Bữa sáng')),
                      DropdownMenuItem(value: 'trua', child: Text('Bữa trưa')),
                      DropdownMenuItem(value: 'toi', child: Text('Bữa tối')),
                    ],
                    onChanged: editable ? (v) => setState(() => _slotMealType = v ?? 'toi') : null,
                  ),
                ),
              ],
            ),
          ],
        );

      case 'ADD_SHOPPING_ITEMS':
      case 'ADD_FRIDGE_ITEMS':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = 0; i < _nutritionItems.length; i++)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: i < _checkedListItems.length ? _checkedListItems[i] : true,
                onChanged: editable
                    ? (v) => setState(() => _checkedListItems[i] = v ?? true)
                    : null,
                title: Text(
                  '${_nutritionItems[i]['name']} — ${_nutritionItems[i]['amount'] ?? _nutritionItems[i]['quantity'] ?? 1} ${_nutritionItems[i]['unit'] ?? 'phần'}',
                  style: t.bodySmall.copyWith(fontWeight: FontWeight.w600),
                ),
                subtitle: _nutritionItems[i]['category'] != null
                    ? Text(_nutritionItems[i]['category'].toString(), style: t.caption)
                    : null,
              ),
          ],
        );

      case 'CREATE_COMMUNITY_POST':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _postTitleCtrl,
              enabled: editable,
              decoration: const InputDecoration(labelText: 'Tiêu đề bài đăng', isDense: true),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _postContentCtrl,
              enabled: editable,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Nội dung chia sẻ', isDense: true),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _postHashCtrl,
              enabled: editable,
              decoration: const InputDecoration(labelText: 'Hashtag', isDense: true),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text('Quyền riêng tư: ', style: t.caption),
                ChoiceChip(
                  label: Text('Công khai', style: t.caption),
                  selected: _postPrivacy == 'public',
                  visualDensity: VisualDensity.compact,
                  onSelected: editable ? (_) => setState(() => _postPrivacy = 'public') : null,
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text('Chỉ mình tôi', style: t.caption),
                  selected: _postPrivacy == 'private',
                  visualDensity: VisualDensity.compact,
                  onSelected: editable ? (_) => setState(() => _postPrivacy = 'private') : null,
                ),
              ],
            ),
          ],
        );

      case 'SAVE_BMI_PROFILE':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _bmiHeightCtrl,
                    enabled: editable,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Chiều cao (cm)', isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _bmiWeightCtrl,
                    enabled: editable,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Cân nặng (kg)', isDense: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _bmiGoal,
              decoration: const InputDecoration(labelText: 'Mục tiêu', isDense: true),
              items: const [
                DropdownMenuItem(value: 'giam_can', child: Text('Giảm cân lành mạnh')),
                DropdownMenuItem(value: 'giu_dang', child: Text('Duy trì cân nặng')),
                DropdownMenuItem(value: 'tang_can', child: Text('Tăng cân hợp lý')),
                DropdownMenuItem(value: 'giam_mo', child: Text('Giảm mỡ, giữ cơ')),
              ],
              onChanged: editable ? (v) => setState(() => _bmiGoal = v ?? 'giu_dang') : null,
            ),
          ],
        );

      case 'SAVE_COOKING_TIP':
        return TextField(
          controller: _tipContentCtrl,
          enabled: editable,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Nội dung mẹo nấu ăn', isDense: true),
        );

      default:
        return const SizedBox.shrink();
    }
  }

  void _adjustServing(int index, double delta) {
    final item = _nutritionItems[index];
    final current = (item['servingMultiplier'] as num?)?.toDouble() ?? 1.0;
    final next = (current + delta).clamp(0.5, 6.0);
    final baseCal = (item['baseCalories'] as num?)?.toDouble() ??
        (((item['calories'] as num?)?.toDouble() ?? 0) / current);
    final basePro = (item['baseProtein'] as num?)?.toDouble() ??
        (((item['protein'] as num?)?.toDouble() ?? 0) / current);
    final baseCarb = (item['baseCarb'] as num?)?.toDouble() ??
        (((item['carb'] as num?)?.toDouble() ?? 0) / current);
    final baseFat = (item['baseFat'] as num?)?.toDouble() ??
        (((item['fat'] as num?)?.toDouble() ?? 0) / current);
    setState(() {
      item['servingMultiplier'] = next;
      item['calories'] = double.parse((baseCal * next).toStringAsFixed(1));
      item['protein'] = double.parse((basePro * next).toStringAsFixed(1));
      item['carb'] = double.parse((baseCarb * next).toStringAsFixed(1));
      item['fat'] = double.parse((baseFat * next).toStringAsFixed(1));
    });
  }
}

/// Đồng hồ đếm ngược trực tiếp trong khung chat / Cooking Mode do AI gợi ý.
class AiCookingTimerCard extends StatefulWidget {
  const AiCookingTimerCard({
    super.key,
    required this.initialSeconds,
    required this.label,
  });

  final int initialSeconds;
  final String label;

  @override
  State<AiCookingTimerCard> createState() => _AiCookingTimerCardState();
}

class _AiCookingTimerCardState extends State<AiCookingTimerCard> {
  late int _remaining;
  bool _running = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _remaining = widget.initialSeconds.clamp(5, 7200);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    if (_remaining <= 0) {
      _remaining = widget.initialSeconds;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remaining <= 1) {
        timer.cancel();
        setState(() {
          _remaining = 0;
          _running = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('⏰ Hết giờ: ${widget.label}!')),
        );
      } else {
        setState(() => _remaining--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final mins = (_remaining ~/ 60).toString().padLeft(2, '0');
    final secs = (_remaining % 60).toString().padLeft(2, '0');

    return LiquidGlassBox(
      level: LiquidGlassLevel.standard,
      borderRadius: BorderRadius.circular(14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          SmartCookSvgIcon('timer', size: 22, color: c.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.label, style: t.caption.copyWith(fontWeight: FontWeight.w700)),
                Text('$mins:$secs', style: t.h3.copyWith(color: c.primary)),
              ],
            ),
          ),
          IconButton(
            onPressed: _toggle,
            icon: SmartCookSvgIcon(_running ? 'pause' : 'play', size: 20, color: c.primary),
          ),
          IconButton(
            onPressed: () {
              _timer?.cancel();
              setState(() {
                _running = false;
                _remaining = widget.initialSeconds;
              });
            },
            icon: SmartCookSvgIcon('refresh', size: 18, color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _NutritionSummaryCard extends StatelessWidget {
  const _NutritionSummaryCard({required this.card, required this.state});
  final Map<String, dynamic> card;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final consumed = (card['consumedCalories'] as num?)?.toDouble() ?? 0;
    final goal = ((card['goalCalories'] as num?)?.toDouble() ?? 2000).clamp(1, 9000);
    final ratio = (consumed / goal).clamp(0.0, 1.0);

    return LiquidGlassBox(
      level: LiquidGlassLevel.standard,
      borderRadius: BorderRadius.circular(14),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmartCookSvgIcon('chart', size: 18, color: c.primary),
              const SizedBox(width: 6),
              Text(
                'Dinh dưỡng hôm nay: ${consumed.round()} / ${goal.round()} kcal',
                style: t.label.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: c.surfaceSecondary,
              color: consumed > goal ? c.warning : c.primary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ScTag('Đạm ${card['protein'] ?? 0}g / ${card['goalProtein'] ?? 0}g'),
              ScTag('Carb ${card['carb'] ?? 0}g / ${card['goalCarb'] ?? 0}g'),
              ScTag('Béo ${card['fat'] ?? 0}g / ${card['goalFat'] ?? 0}g'),
            ],
          ),
          if ((card['guidanceNote']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(card['guidanceNote'].toString(), style: t.caption),
          ],
        ],
      ),
    );
  }
}

class _CookingStepHelperCard extends StatelessWidget {
  const _CookingStepHelperCard({required this.card, required this.state});
  final Map<String, dynamic> card;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final dish = card['recipeName']?.toString() ?? 'Đang hướng dẫn nấu';
    final safety = card['foodSafetyWarning']?.toString() ?? '';
    final recipeId = card['recipeId']?.toString() ?? '';
    final minutes = (card['minutes'] as num?)?.toInt();
    final difficulty = card['difficulty']?.toString() ?? '';
    final resolvedRecipe = recipeId.isNotEmpty ? _resolveAiRecipe(state, {...card, 'dishName': dish}) : null;
    final resolvedImg = state.api.resolveMediaUrl(card['imageUrl']?.toString()) ?? resolvedRecipe?.imageUrl ?? '';

    return LiquidGlassBox(
      level: LiquidGlassLevel.standard,
      borderRadius: BorderRadius.circular(14),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (resolvedImg.isNotEmpty) ...[
                SmartCookFoodImage(
                  imagePath: resolvedImg,
                  title: dish,
                  imageType: card['imageType']?.toString() ?? resolvedRecipe?.imageType,
                  verificationStatus: card['verificationStatus']?.toString() ?? resolvedRecipe?.verificationStatus,
                  width: 52,
                  height: 52,
                  borderRadius: 10,
                  compact: true,
                ),
                const SizedBox(width: 10),
              ] else ...[
                SmartCookSvgIcon('flame', size: 17, color: c.primary),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(dish, style: t.label.copyWith(fontWeight: FontWeight.w700)),
                    if (minutes != null || difficulty.isNotEmpty)
                      Text(
                        [
                          if (minutes != null) '⏱️ $minutes phút',
                          if (difficulty.isNotEmpty) difficulty,
                        ].join(' • '),
                        style: t.caption,
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (safety.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(safety, style: t.caption.copyWith(color: c.warning)),
          ],
          if (resolvedRecipe != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    smartCookPageRoute(context, RecipeDetailScreen(state: state, recipe: resolvedRecipe)),
                  ),
                  icon: const SmartCookSvgIcon('recipe', size: 14),
                  label: const Text('Xem công thức'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    smartCookPageRoute(context, StepCookingScreen(recipe: resolvedRecipe, state: state)),
                  ),
                  icon: SmartCookSvgIcon('play', size: 13, color: c.buttonPrimaryFg),
                  label: const Text('Mở chế độ nấu'),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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

Recipe _resolveAiRecipe(AppState state, Map<String, dynamic> card) {
  final rId = card['recipeId']?.toString() ?? '';
  final name = card['dishName']?.toString() ?? card['name']?.toString() ?? 'Món ngon SmartCook';
  for (final r in state.recipes) {
    if (rId.isNotEmpty && r.id == rId) return r;
  }
  for (final r in state.recipes) {
    if (r.name.toLowerCase().trim() == name.toLowerCase().trim()) return r;
  }
  return Recipe(
    id: rId.isNotEmpty ? rId : 'ai-${name.hashCode}',
    name: name,
    category: card['mealLabel']?.toString() ?? card['category']?.toString() ?? 'Gợi ý AI',
    minutes: (card['minutes'] as num?)?.toInt() ?? 20,
    difficulty: card['difficulty']?.toString() ?? 'Dễ',
    cost: (card['cost'] as num?)?.toInt() ?? 0,
    servings: (card['servings'] as num?)?.toInt() ?? state.familyServingCount,
    description: card['description']?.toString() ?? '',
    imageUrl: state.api.resolveMediaUrl(card['imageUrl']?.toString()) ?? '',
    thumbnailUrl: state.api.resolveMediaUrl(card['thumbnailUrl']?.toString()) ?? '',
    imageType: card['imageType']?.toString(),
    verificationStatus: card['verificationStatus']?.toString(),
    imageSource: card['imageSource']?.toString(),
    licenseInformation: card['licenseInformation']?.toString(),
    isAiGeneratedImage: card['isAiGeneratedImage'] == true,
    ingredients: (card['ingredients'] as List<dynamic>? ?? [])
        .map((ing) => ing is Map
            ? RecipeIngredient(
                (ing['name'] ?? '').toString(),
                (ing['amount'] as num?)?.toDouble() ?? 1,
                (ing['unit'] ?? 'phần').toString(),
              )
            : RecipeIngredient(ing.toString(), 1, 'phần'))
        .toList(),
    steps: (card['steps'] as List<dynamic>? ?? [])
        .map((s) => s.toString())
        .where((s) => s.isNotEmpty)
        .toList(),
  );
}

class _DishImagesGroupedCard extends StatelessWidget {
  const _DishImagesGroupedCard({
    required this.cards,
    required this.state,
    this.onAskQuick,
  });

  final List<Map<String, dynamic>> cards;
  final AppState state;
  final void Function(String message)? onAskQuick;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final item in cards) {
      final ml = item['mealLabel']?.toString().trim();
      final key = (ml != null && ml.isNotEmpty) ? ml : 'Món ăn đề xuất';
      grouped.putIfAbsent(key, () => []).add(item);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: grouped.entries.map((entry) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  entry.key,
                  style: t.label.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w800),
                ),
              ),
              for (final card in entry.value)
                _AiDishPhotoItemCard(card: card, state: state, onAskQuick: onAskQuick),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _MealPlanStructuredCard extends StatefulWidget {
  const _MealPlanStructuredCard({
    required this.plan,
    required this.state,
    this.onAskQuick,
  });

  final Map<String, dynamic> plan;
  final AppState state;
  final void Function(String message)? onAskQuick;

  @override
  State<_MealPlanStructuredCard> createState() => _MealPlanStructuredCardState();
}

class _MealPlanStructuredCardState extends State<_MealPlanStructuredCard> {
  int _selectedDay = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final allSlots = (widget.plan['slots'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (allSlots.isEmpty) return const SizedBox.shrink();

    final dayEntries = <int, String>{};
    for (final s in allSlots) {
      final d = (s['dayOrder'] as num?)?.toInt() ?? 0;
      dayEntries.putIfAbsent(d, () => s['dayLabel']?.toString() ?? 'Ngày ${d + 1}');
    }
    final activeDaySlots = allSlots
        .where((s) => ((s['dayOrder'] as num?)?.toInt() ?? 0) == _selectedDay)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (dayEntries.length > 1) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SmartCookHorizontalStrip.children(
              spacing: 6,
              selectedIndex: dayEntries.keys.toList().indexOf(_selectedDay),
              children: dayEntries.entries.map((de) {
                final sel = de.key == _selectedDay;
                return ChoiceChip(
                  label: Text(de.value, style: t.caption.copyWith(fontWeight: FontWeight.w700)),
                  selected: sel,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _selectedDay = de.key),
                );
              }).toList(),
            ),
          ),
        ],
        for (final slot in activeDaySlots) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              slot['mealLabel']?.toString() ?? 'Bữa ăn',
              style: t.caption.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w800),
            ),
          ),
          _AiDishPhotoItemCard(card: slot, state: widget.state, onAskQuick: widget.onAskQuick),
        ],
      ],
    );
  }
}

class _AiDishPhotoItemCard extends StatelessWidget {
  const _AiDishPhotoItemCard({
    required this.card,
    required this.state,
    this.onAskQuick,
  });

  final Map<String, dynamic> card;
  final AppState state;
  final void Function(String message)? onAskQuick;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final recipe = _resolveAiRecipe(state, card);
    final dishName = card['dishName']?.toString() ?? card['name']?.toString() ?? recipe.name;
    final status = (card['verificationStatus']?.toString() ?? recipe.verificationStatus ?? 'UNVERIFIED').toUpperCase();
    final rawUrl = state.api.resolveMediaUrl(card['imageUrl']?.toString()) ?? '';
    final effectiveUrl = rawUrl.isNotEmpty
        ? rawUrl
        : (status == 'VERIFIED' ? (state.api.resolveMediaUrl(recipe.imageUrl) ?? '') : '');
    final hasVerifiedPhoto = status == 'VERIFIED' && effectiveUrl.isNotEmpty;
    final mins = (card['minutes'] as num?)?.toInt() ?? recipe.minutes;
    final kcal = (card['estimatedCalories'] as num?)?.toDouble();
    final pro = (card['proteinG'] as num?)?.toDouble();
    final carb = (card['carbG'] as num?)?.toDouble();
    final ingList = (card['ingredientsPreview'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    if (ingList.isEmpty && recipe.ingredients.isNotEmpty) {
      ingList.addAll(recipe.ingredients.take(4).map((i) => i.name));
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: LiquidGlassBox(
        level: LiquidGlassLevel.standard,
        borderRadius: BorderRadius.circular(16),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                smartCookPageRoute(context, RecipeDetailScreen(state: state, recipe: recipe)),
              ),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: hasVerifiedPhoto
                    ? SmartCookFoodImage(
                        imagePath: effectiveUrl,
                        thumbnailPath: state.api.resolveMediaUrl(card['thumbnailUrl']?.toString()),
                        imageType: card['imageType']?.toString() ?? recipe.imageType,
                        verificationStatus: status,
                        title: dishName,
                        width: double.infinity,
                        borderRadius: 12,
                        fallbackIcon: 'recipe',
                      )
                    : Semantics(
                        label: dishName,
                        image: true,
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [c.surfaceSecondary, c.primarySoft],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.divider),
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SmartCookSvgIcon('recipe', size: 24, color: c.primary),
                              const SizedBox(height: 6),
                              Text(
                                dishName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: t.label.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                card['imageMessage']?.toString() ?? 'Chưa có hình ảnh xác thực cho món ăn này',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: t.caption.copyWith(color: c.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Text(dishName, style: t.label.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ScTag('⏱️ $mins phút', color: c.surfaceSecondary, textColor: c.textPrimary),
                if (kcal != null && kcal > 0)
                  ScTag('🔥 ~${kcal.round()} kcal', color: c.primarySoft, textColor: c.primaryDeep),
                if (pro != null && pro > 0)
                  ScTag('Đạm ${pro.toStringAsFixed(0)}g • Carb ${(carb ?? 0).toStringAsFixed(0)}g',
                      color: c.surfaceSecondary, textColor: c.textSecondary),
              ],
            ),
            if (ingList.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                'Nguyên liệu chính: ${ingList.join(', ')}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: t.caption,
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      smartCookPageRoute(context, RecipeDetailScreen(state: state, recipe: recipe)),
                    ),
                    icon: const SmartCookSvgIcon('recipe', size: 14),
                    label: const Text('Xem công thức'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      if (recipe.steps.isNotEmpty) {
                        Navigator.push(
                          context,
                          smartCookPageRoute(context, StepCookingScreen(recipe: recipe, state: state)),
                        );
                      } else {
                        onAskQuick?.call('Hướng dẫn chi tiết cách nấu món $dishName');
                      }
                    },
                    icon: SmartCookSvgIcon('play', size: 13, color: c.buttonPrimaryFg),
                    label: const Text('Hướng dẫn nấu'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    ),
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

class _LearningTopicsCard extends StatelessWidget {
  const _LearningTopicsCard({required this.topics, required this.state});
  final List<Map<String, dynamic>> topics;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Column(
      children: topics.take(4).map((tp) {
        final unlocked = tp['unlocked'] == true;
        final access = tp['accessType']?.toString() ?? 'free';
        final cur = (tp['currentProgress'] as num?)?.toInt() ?? 0;
        final target = ((tp['targetProgress'] as num?)?.toInt() ?? 1).clamp(1, 9999);
        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          child: LiquidGlassBox(
            level: LiquidGlassLevel.standard,
            borderRadius: BorderRadius.circular(12),
            padding: const EdgeInsets.all(10),
            onTap: () => Navigator.push(
              context,
              smartCookPageRoute(context, LearningHubScreen(state: state)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SmartCookSvgIcon(
                      unlocked ? 'badge-check' : 'lock',
                      size: 16,
                      color: unlocked ? c.success : c.warning,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tp['title']?.toString() ?? 'Chủ đề nấu ăn',
                        style: t.bodySmall.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    ScTag(
                      access == 'vip' ? 'VIP' : (access == 'condition' ? 'THỬ THÁCH' : 'MIỄN PHÍ'),
                      color: access == 'vip' ? c.warning.withValues(alpha: 0.16) : c.primarySoft,
                      textColor: access == 'vip' ? c.warning : c.primaryDeep,
                    ),
                  ],
                ),
                if ((tp['unlockReason']?.toString() ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(tp['unlockReason'].toString(), style: t.caption),
                ],
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: (cur / target).clamp(0.0, 1.0),
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _InlineQuizCard extends StatefulWidget {
  const _InlineQuizCard({required this.questions, required this.state});
  final List<Map<String, dynamic>> questions;
  final AppState state;

  @override
  State<_InlineQuizCard> createState() => _InlineQuizCardState();
}

class _InlineQuizCardState extends State<_InlineQuizCard> {
  final Map<String, int> _answers = {};
  bool _submitting = false;
  String? _resultMsg;

  Future<void> _submit() async {
    if (_submitting || _answers.isEmpty) return;
    setState(() => _submitting = true);
    try {
      final msg = await widget.state.submitKitchenQuizScore(100, answers: _answers);
      if (mounted) setState(() => _resultMsg = msg);
    } catch (e) {
      if (mounted) {
        setState(() => _resultMsg = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return LiquidGlassBox(
      level: LiquidGlassLevel.standard,
      borderRadius: BorderRadius.circular(14),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('📝 Trắc nghiệm kiến thức nấu ăn', style: t.label.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final q in widget.questions) ...[
            Text(q['question']?.toString() ?? '', style: t.bodySmall.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            RadioGroup<int>(
              groupValue: _answers[q['id']?.toString() ?? ''],
              onChanged: (val) {
                if (_resultMsg == null && val != null) {
                  setState(() => _answers[q['id']?.toString() ?? ''] = val);
                }
              },
              child: Column(
                children: [
                  for (final entry in (q['options'] as List<dynamic>? ?? []).asMap().entries)
                    RadioListTile<int>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: entry.key,
                      title: Text(
                        entry.value.toString(),
                        style: t.caption.copyWith(
                          fontWeight: _answers[q['id']?.toString() ?? ''] == entry.key
                              ? FontWeight.w700
                              : FontWeight.normal,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (_resultMsg != null)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(_resultMsg!, style: t.bodySmall.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w600)),
            )
          else
            FilledButton(
              onPressed: (_answers.length == widget.questions.length && !_submitting)
                  ? _submit
                  : null,
              child: Text(_submitting ? 'Đang chấm điểm...' : 'Nộp bài kiểm tra'),
            ),
        ],
      ),
    );
  }
}

class _BmiResultAiCard extends StatelessWidget {
  const _BmiResultAiCard({required this.card, required this.state});
  final Map<String, dynamic> card;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final categoryText =
        (card['categoryLabel'] ?? card['category'] ?? '').toString().trim();
    final caloriesGoal = card['dailyCaloriesGoal'] ?? card['dailyCalories'];
    final disclaimer =
        (card['medicalDisclaimer'] ?? card['medicalWarning'] ?? '').toString().trim();
    final height = (card['heightCm'] as num?)?.toDouble();
    final weight = (card['weightKg'] as num?)?.toDouble();
    final minHealthy = (card['minHealthyWeightKg'] as num?)?.toDouble();
    final maxHealthy = (card['maxHealthyWeightKg'] as num?)?.toDouble();

    return LiquidGlassBox(
      level: LiquidGlassLevel.standard,
      borderRadius: BorderRadius.circular(14),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmartCookSvgIcon('scale', size: 18, color: c.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'BMI: ${card['bmi'] ?? '-'}${categoryText.isNotEmpty ? ' • $categoryText' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          if (height != null || weight != null) ...[
            const SizedBox(height: 5),
            Text(
              '${weight != null ? '${weight.toStringAsFixed(1)} kg' : ''}'
              '${weight != null && height != null ? ' • ' : ''}'
              '${height != null ? '${height.toStringAsFixed(0)} cm' : ''}',
              style: t.caption.copyWith(color: c.textSecondary, fontWeight: FontWeight.w600),
            ),
          ],
          if (minHealthy != null && maxHealthy != null) ...[
            const SizedBox(height: 4),
            Text(
              'Mức cân nặng tham khảo: ${minHealthy.toStringAsFixed(1)} – ${maxHealthy.toStringAsFixed(1)} kg',
              style: t.bodySmall,
            ),
          ],
          if (caloriesGoal != null) ...[
            const SizedBox(height: 4),
            Text('Mục tiêu tham khảo: $caloriesGoal kcal/ngày', style: t.bodySmall),
          ],
          if (disclaimer.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              '⚠️ $disclaimer',
              style: t.caption.copyWith(color: c.warning, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}
