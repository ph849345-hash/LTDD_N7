import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/theme_unlock_engine.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import '../widgets/theme_artwork.dart';
import 'community_hub_sheets.dart';

enum ThemeSortMode {
  defaultOrder,
  vipFirst,
  readyFirst,
  nameAsc,
}

extension ThemeSortModeInfo on ThemeSortMode {
  String get label => switch (this) {
        ThemeSortMode.defaultOrder => 'Mặc định',
        ThemeSortMode.vipFirst => 'Chủ đề VIP',
        ThemeSortMode.readyFirst => 'Sắp mở khóa',
        ThemeSortMode.nameAsc => 'Tên A–Z',
      };
}

enum ThemeStatusFilter {
  all,
  unlocked,
  locked,
  inUse,
}

extension ThemeStatusFilterInfo on ThemeStatusFilter {
  String get label => switch (this) {
        ThemeStatusFilter.all => 'Tất cả',
        ThemeStatusFilter.unlocked => 'Đã mở khóa',
        ThemeStatusFilter.locked => 'Chưa mở khóa',
        ThemeStatusFilter.inUse => 'Đang sử dụng',
      };
}

@immutable
class ThemeFilterCriteria {
  const ThemeFilterCriteria({
    this.category = 'Tất cả',
    this.collection,
    this.styles = const {},
    this.status = ThemeStatusFilter.all,
  });

  final String category; // Tất cả, Đề xuất, Thử thách, VIP, Yêu thích
  final ThemeCollection? collection;
  final Set<ThemeStyleTag> styles;
  final ThemeStatusFilter status;

  bool get isDefault =>
      category == 'Tất cả' &&
      collection == null &&
      styles.isEmpty &&
      status == ThemeStatusFilter.all;

  int get activeFilterCount {
    int count = 0;
    if (category != 'Tất cả') count++;
    if (collection != null) count++;
    count += styles.length;
    if (status != ThemeStatusFilter.all) count++;
    return count;
  }

  ThemeFilterCriteria copyWith({
    String? category,
    ThemeCollection? collection,
    bool clearCollection = false,
    Set<ThemeStyleTag>? styles,
    ThemeStatusFilter? status,
  }) {
    return ThemeFilterCriteria(
      category: category ?? this.category,
      collection: clearCollection ? null : (collection ?? this.collection),
      styles: styles ?? this.styles,
      status: status ?? this.status,
    );
  }
}

/// Bottom Sheet Bộ lọc đa tiêu chí giao diện Apple Liquid Glass.
class ThemeFilterSheet extends StatefulWidget {
  const ThemeFilterSheet({
    super.key,
    required this.initial,
  });

  final ThemeFilterCriteria initial;

  @override
  State<ThemeFilterSheet> createState() => _ThemeFilterSheetState();
}

class _ThemeFilterSheetState extends State<ThemeFilterSheet> {
  late ThemeFilterCriteria _draft;

  static const _categories = ['Tất cả', 'Đề xuất', 'Thử thách', 'VIP', 'Yêu thích'];

  @override
  void initState() {
    super.initState();
    _draft = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final maxH = MediaQuery.of(context).size.height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: LiquidGlassBox(
        level: LiquidGlassLevel.modal,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  SmartCookSvgIcon('filter', size: 19, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Bộ lọc Thư viện Chủ đề', style: t.h2)),
                  if (!_draft.isDefault)
                    TextButton(
                      onPressed: () => setState(() => _draft = const ThemeFilterCriteria()),
                      child: Text('Đặt lại', style: t.caption.copyWith(color: c.primary)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Phân loại', style: t.h3.copyWith(fontSize: 14)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _categories.map((cat) {
                          final sel = _draft.category == cat;
                          return ChoiceChip(
                            label: Text(cat),
                            selected: sel,
                            onSelected: (_) => setState(() => _draft = _draft.copyWith(category: cat)),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Text('Bộ sưu tập VIP', style: t.h3.copyWith(fontSize: 14)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: ThemeCollection.values.map((col) {
                          final sel = _draft.collection == col;
                          return ChoiceChip(
                            label: Text(col.label),
                            selected: sel,
                            onSelected: (v) => setState(
                              () => _draft = _draft.copyWith(
                                collection: v ? col : null,
                                clearCollection: !v,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Text('Phong cách (chọn nhiều)', style: t.h3.copyWith(fontSize: 14)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: ThemeStyleTag.values.map((tag) {
                          final sel = _draft.styles.contains(tag);
                          return FilterChip(
                            label: Text(tag.label),
                            selected: sel,
                            onSelected: (v) {
                              final next = Set<ThemeStyleTag>.from(_draft.styles);
                              if (v) {
                                next.add(tag);
                              } else {
                                next.remove(tag);
                              }
                              setState(() => _draft = _draft.copyWith(styles: next));
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Text('Trạng thái mở khóa', style: t.h3.copyWith(fontSize: 14)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: ThemeStatusFilter.values.map((st) {
                          final sel = _draft.status == st;
                          return ChoiceChip(
                            label: Text(st.label),
                            selected: sel,
                            onSelected: (_) => setState(() => _draft = _draft.copyWith(status: st)),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SmartCookButton(
                      label: 'Đặt lại',
                      secondary: true,
                      onPressed: () => Navigator.pop(context, const ThemeFilterCriteria()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SmartCookButton(
                      label: 'Áp dụng',
                      icon: 'check',
                      onPressed: () => Navigator.pop(context, _draft),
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

/// Modal Xem trước thực tế giao diện chủ đề (Mini App Mockup + Liquid Glass + Toggles + Mở khóa).
class ThemePreviewAndUnlockSheet extends StatefulWidget {
  const ThemePreviewAndUnlockSheet({
    super.key,
    required this.state,
    required this.season,
    required this.onOpenQuiz,
    required this.onUnlockAndApply,
  });

  final AppState state;
  final SmartCookSeason season;
  final VoidCallback onOpenQuiz;
  final Future<void> Function(SmartCookSeason) onUnlockAndApply;

  @override
  State<ThemePreviewAndUnlockSheet> createState() =>
      _ThemePreviewAndUnlockSheetState();
}

class _ThemePreviewAndUnlockSheetState extends State<ThemePreviewAndUnlockSheet> {
  bool _showBlockedGuide = false;

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.89;
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final c = context.scColors;
        final t = context.scText;
        final season = widget.season;
        final status = widget.state.themeStatus(season);
        final brightness = Theme.of(context).brightness;
        final previewColors = SmartCookColors.forSeason(season, brightness);
        final previewTheme = AppTheme.build(season, brightness);

        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: LiquidGlassBox(
            level: LiquidGlassLevel.modal,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
            child: SafeArea(
              top: false,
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
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: season.isVipTier
                                        ? previewColors.primaryDeep
                                        : previewColors.primary,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    season.tierBadge,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Text(
                                  season.collection.label,
                                  style: t.caption.copyWith(fontWeight: FontWeight.w700),
                                ),
                                if (status.difficultyScaledUp)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: c.warning.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      'Độ khó tăng tiến',
                                      style: t.caption.copyWith(
                                        color: c.warning,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(season.displayName, style: t.h2),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Đóng xem thử',
                        onPressed: () => Navigator.pop(context),
                        icon: const SmartCookSvgIcon('close', size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Mini App Mockup mô phỏng thực tế SmartCook / Finora trong chủ đề này
                          Theme(
                            data: previewTheme,
                            child: _MiniLiveAppPreview(
                              season: season,
                              colors: previewColors,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Bật/tắt Animation & Liquid Glass trực tiếp ngay tại Preview
                          SmartCookCard(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            borderRadius: SmartCookRadius.md,
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Hiệu ứng chuyển động chủ đề',
                                        style: t.label.copyWith(fontSize: 13),
                                      ),
                                    ),
                                    Switch.adaptive(
                                      value: widget.state.motionEnabled,
                                      activeTrackColor: c.primary,
                                      activeThumbColor: c.buttonPrimaryFg,
                                      onChanged: (v) => widget.state.setMotionEnabled(v),
                                    ),
                                  ],
                                ),
                                Divider(height: 1, color: c.divider),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Liquid Glass (Kính lỏng)',
                                        style: t.label.copyWith(fontSize: 13),
                                      ),
                                    ),
                                    Switch.adaptive(
                                      value: widget.state.liquidGlassEnabled,
                                      activeTrackColor: c.primary,
                                      activeThumbColor: c.buttonPrimaryFg,
                                      onChanged: (v) => widget.state.setLiquidGlassEnabled(v),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          if (_showBlockedGuide && !status.unlocked && !status.canUnlockNow) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: c.warning.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: c.warning.withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.lock_clock_rounded, color: c.warning, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Chưa thể áp dụng! Bạn cần hoàn thành ${status.conditions.length - status.satisfiedCount} mục tiêu còn lại bên dưới để mở khóa.',
                                      style: t.caption.copyWith(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          if (status.conditions.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              status.unlocked
                                  ? 'Trạng thái: Đã mở khóa'
                                  : 'Đang khóa (${status.satisfiedCount}/${status.conditions.length}) • Hoàn thành để mở:',
                              style: t.h3.copyWith(fontSize: 14),
                            ),
                            const SizedBox(height: 8),
                            ...status.conditions.map(
                              (cond) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          cond.satisfied
                                              ? Icons.check_circle_rounded
                                              : Icons.radio_button_unchecked_rounded,
                                          size: 16,
                                          color: cond.satisfied ? c.success : c.textSecondary,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(child: Text(cond.title, style: t.bodySmall)),
                                        Text(
                                          cond.type == UnlockConditionType.prerequisiteTheme
                                              ? (cond.satisfied ? 'Đạt' : cond.targetLabel)
                                              : '${cond.currentValue}/${cond.targetValue}',
                                          style: t.caption.copyWith(
                                            color: cond.satisfied ? c.success : c.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: cond.ratio,
                                        minHeight: 5,
                                        backgroundColor: c.surfaceSecondary,
                                        color: cond.satisfied ? c.success : c.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (!widget.state.checkedInToday)
                                  ActionChip(
                                    avatar: const Icon(Icons.today_rounded, size: 15),
                                    label: const Text('Điểm danh (+40 EXP)'),
                                    onPressed: () async {
                                      final msg = await widget.state.checkInDaily();
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(content: Text(msg)));
                                    },
                                  ),
                                ActionChip(
                                  avatar: const Icon(Icons.quiz_rounded, size: 15),
                                  label: const Text('Làm bài kiểm tra'),
                                  onPressed: () {
                                    Navigator.pop(context);
                                    widget.onOpenQuiz();
                                  },
                                ),
                                ActionChip(
                                  avatar: const Icon(Icons.emoji_events_rounded, size: 15),
                                  label: const Text('Thử thách & Huy hiệu'),
                                  onPressed: () {
                                    Navigator.pop(context);
                                    Navigator.push(
                                      context,
                                      smartCookPageRoute(
                                        context,
                                        ChallengesAndBadgesScreen(state: widget.state),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SmartCookButton(
                          label: 'Tiếp tục xem thử',
                          secondary: true,
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SmartCookButton(
                          label: status.unlocked
                              ? 'Áp dụng ngay'
                              : (status.canUnlockNow ? 'Mở khóa & Áp dụng' : 'Chưa thể áp dụng'),
                          icon: status.unlocked || status.canUnlockNow ? 'check' : 'lock',
                          onPressed: () async {
                            if (status.unlocked) {
                              Navigator.pop(context);
                              await widget.state.setSeasonalTheme(season);
                            } else if (status.canUnlockNow) {
                              Navigator.pop(context);
                              await widget.onUnlockAndApply(season);
                            } else {
                              setState(() => _showBlockedGuide = true);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Chủ đề đang khóa! Vui lòng hoàn thành mục tiêu bên dưới để mở khóa.',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Khung mô phỏng thu nhỏ hiển thị trực tiếp màu nền, thẻ Liquid Glass, biểu đồ & số liệu.
class _MiniLiveAppPreview extends StatelessWidget {
  const _MiniLiveAppPreview({
    required this.season,
    required this.colors,
  });

  final SmartCookSeason season;
  final SmartCookColors colors;

  @override
  Widget build(BuildContext context) {
    final t = SmartCookTypography(colors);
    const barHeights = [0.42, 0.70, 0.54, 0.88, 0.62, 0.95, 0.75];

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.divider, width: 1.4),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: SmartCookThemeArtwork(
              season: season,
              palette: colors,
              enableMotion: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Theme(
              data: Theme.of(context).copyWith(extensions: [colors]),
              child: Builder(
                builder: (previewCtx) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Mini Liquid Glass Header + Chi tiêu / Dinh dưỡng
                    LiquidGlassBox(
                      level: LiquidGlassLevel.standard,
                      borderRadius: BorderRadius.circular(14),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Chi tiêu thực đơn tuần',
                                  style: t.caption.copyWith(fontSize: 10.5),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '485.000 đ',
                                  style: t.h2.copyWith(
                                    fontSize: 17,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: colors.success.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '-12% tiết kiệm',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: colors.success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Biểu đồ thanh nhỏ + nút mẫu kiểm tra tương phản
                    LiquidGlassBox(
                      level: LiquidGlassLevel.standard,
                      borderRadius: BorderRadius.circular(14),
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: List.generate(barHeights.length, (i) {
                                  final barColor = i == 5
                                      ? colors.primary
                                      : (i.isEven ? colors.secondary : colors.accent);
                                  return Expanded(
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(horizontal: 2),
                                      height: 40 * barHeights[i],
                                      decoration: BoxDecoration(
                                        color: barColor,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: colors.buttonPrimaryBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Xem chi tiết',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: colors.buttonPrimaryFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Thanh điều hướng mini Liquid Glass
                    Center(
                      child: LiquidGlassBox(
                        level: LiquidGlassLevel.floating,
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.explore_outlined, size: 14, color: colors.navUnselectedFg),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: colors.navSelectedBg,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'Thực đơn',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: colors.navSelectedFg,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Icon(Icons.person_outline, size: 14, color: colors.navUnselectedFg),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bài kiểm tra 5 câu kiến thức bếp SmartCook.
class KitchenQuizSheet extends StatefulWidget {
  const KitchenQuizSheet({super.key});

  @override
  State<KitchenQuizSheet> createState() => _KitchenQuizSheetState();
}

class _KitchenQuizSheetState extends State<KitchenQuizSheet> {
  final Map<int, int> _answers = {};

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    const questions = ThemeUnlockEngine.quizQuestions;
    final answeredAll = _answers.length == questions.length;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Bài kiểm tra kiến thức SmartCook', style: t.h2),
              const SizedBox(height: 4),
              Text(
                'Trả lời đúng ≥ 3/5 câu (≥ 60/100 điểm) để nhận +80 EXP và mở khóa chủ đề lễ hội & VIP.',
                style: t.bodySmall,
              ),
              const SizedBox(height: 14),
              for (int qi = 0; qi < questions.length; qi++) ...[
                Text(
                  'Câu ${qi + 1}: ${questions[qi].question}',
                  style: t.label.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 6),
                RadioGroup<int>(
                  groupValue: _answers[qi],
                  onChanged: (v) {
                    if (v != null) setState(() => _answers[qi] = v);
                  },
                  child: Column(
                    children: [
                      for (int oi = 0; oi < questions[qi].options.length; oi++)
                        RadioListTile<int>(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: oi,
                          title: Text(questions[qi].options[oi], style: t.bodySmall),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: SmartCookButton(
                      label: 'Đóng',
                      secondary: true,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SmartCookButton(
                      label: 'Nộp bài (${_answers.length}/${questions.length})',
                      icon: 'check',
                      onPressed: answeredAll
                          ? () {
                              int correct = 0;
                              for (int i = 0; i < questions.length; i++) {
                                if (_answers[i] == questions[i].correctIndex) {
                                  correct++;
                                }
                              }
                              final score = ((correct / questions.length) * 100).round();
                              Navigator.pop(context, score);
                            }
                          : null,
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
