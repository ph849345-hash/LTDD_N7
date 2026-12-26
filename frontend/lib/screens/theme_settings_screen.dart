import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/theme_unlock_engine.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import '../widgets/smartcook_logo.dart';
import '../widgets/theme_artwork.dart';
import 'community_hub_sheets.dart';
import 'theme_sheets.dart';

/// Màn hình Thư viện Giao diện & Chủ đề SmartCook:
/// - 36 chủ đề (6 cơ bản, 3 Challenge, 27 VIP trong 5 bộ sưu tập)
/// - Bộ lọc Liquid Glass gọn đẹp (không thanh chip ngang dài)
/// - Công tắc độc lập cho Hiệu ứng chuyển động & Apple Liquid Glass
/// - Xem trước trực tiếp với mô phỏng thực tế & bảo vệ khóa khi chưa đạt mục tiêu
class ThemeSettingsScreen extends StatefulWidget {
  const ThemeSettingsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ThemeSettingsScreen> createState() => _ThemeSettingsScreenState();
}

class _ThemeSettingsScreenState extends State<ThemeSettingsScreen> {
  ThemeFilterCriteria _filter = const ThemeFilterCriteria();
  ThemeSortMode _sortMode = ThemeSortMode.defaultOrder;
  bool _showAllThemes = false;
  bool _showProgressDetails = false;

  @override
  void dispose() {
    if (widget.state.previewSeason != null) {
      final s = widget.state;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        s.setPreviewSeason(null);
      });
    }
    super.dispose();
  }

  List<SmartCookSeason> _filteredAndSortedSeasons() {
    final list = SmartCookSeason.values.where((season) {
      if (_filter.category != 'Tất cả') {
        if (_filter.category == 'Yêu thích') {
          if (!widget.state.favoriteSeasons.contains(season.key)) return false;
        } else if (season.categoryTag != _filter.category) {
          return false;
        }
      }
      if (_filter.collection != null && season.collection != _filter.collection) {
        return false;
      }
      if (_filter.styles.isNotEmpty &&
          season.styleTags.intersection(_filter.styles).isEmpty) {
        return false;
      }
      if (_filter.status != ThemeStatusFilter.all) {
        final unlocked = widget.state.isThemeUnlocked(season);
        final inUse = widget.state.seasonalTheme == season;
        if (_filter.status == ThemeStatusFilter.unlocked && !unlocked) return false;
        if (_filter.status == ThemeStatusFilter.locked && unlocked) return false;
        if (_filter.status == ThemeStatusFilter.inUse && !inUse) return false;
      }
      return true;
    }).toList();

    switch (_sortMode) {
      case ThemeSortMode.defaultOrder:
        break;
      case ThemeSortMode.vipFirst:
        list.sort((a, b) {
          final ra = a.isVipTier ? 0 : (a.isChallengeTier ? 1 : 2);
          final rb = b.isVipTier ? 0 : (b.isChallengeTier ? 1 : 2);
          return ra.compareTo(rb);
        });
      case ThemeSortMode.readyFirst:
        list.sort((a, b) {
          final sa = widget.state.themeStatus(a);
          final sb = widget.state.themeStatus(b);
          final scoreA = sa.canUnlockNow ? 2.0 : sa.overallProgress;
          final scoreB = sb.canUnlockNow ? 2.0 : sb.overallProgress;
          return scoreB.compareTo(scoreA);
        });
      case ThemeSortMode.nameAsc:
        list.sort((a, b) => a.displayName.compareTo(b.displayName));
    }
    return list;
  }

  List<SmartCookSeason> _compactVisibleThemes(
    List<SmartCookSeason> all,
    SmartCookSeason active,
    SmartCookSeason? previewing,
  ) {
    final picked = <SmartCookSeason>[];
    void addIfMatch(SmartCookSeason s) {
      if (all.contains(s) && !picked.contains(s) && picked.length < 6) {
        picked.add(s);
      }
    }

    if (previewing != null) addIfMatch(previewing);
    addIfMatch(active);
    addIfMatch(SmartCookSeason.classic);
    addIfMatch(SmartCookSeason.sakura);
    addIfMatch(SmartCookSeason.harvestSeason);
    addIfMatch(SmartCookSeason.bpDiamondStage);
    addIfMatch(SmartCookSeason.bts);
    addIfMatch(SmartCookSeason.vipLunarNewYear);
    for (final s in all) {
      if (picked.length >= 6) break;
      addIfMatch(s);
    }
    return picked;
  }

  void _quickToggleLightDark(BuildContext context) {
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    widget.state.setThemePreference(
      isCurrentlyDark ? SmartCookThemePreference.light : SmartCookThemePreference.dark,
    );
  }

  Future<void> _unlockAndApply(SmartCookSeason season) async {
    final okUnlock = await widget.state.unlockTheme(season);
    if (!mounted) return;
    if (!okUnlock) {
      _openPreviewSheet(season);
      return;
    }
    final applied = await widget.state.setSeasonalTheme(season);
    if (!mounted || !applied) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Chúc mừng! Đã mở khóa & áp dụng "${season.displayName}".')),
    );
  }

  Future<void> _openQuizDialog() async {
    final c = context.scColors;
    final score = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: c.isDark ? 0.64 : 0.46),
      builder: (_) => const KitchenQuizSheet(),
    );
    if (score == null || !mounted) return;
    final msg = await widget.state.submitKitchenQuizScore(score);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openFilterSheet() async {
    final c = context.scColors;
    final next = await showModalBottomSheet<ThemeFilterCriteria>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: c.isDark ? 0.64 : 0.46),
      builder: (_) => ThemeFilterSheet(initial: _filter),
    );
    if (next == null || !mounted) return;
    setState(() {
      _filter = next;
      _showAllThemes = false;
    });
  }

  void _openPreviewSheet(SmartCookSeason season) {
    final c = context.scColors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: c.isDark ? 0.64 : 0.46),
      builder: (_) => ThemePreviewAndUnlockSheet(
        state: widget.state,
        season: season,
        onOpenQuiz: _openQuizDialog,
        onUnlockAndApply: _unlockAndApply,
      ),
    );
  }

  void _showAllConditionsGuide() {
    final snap = widget.state.progressionSnapshot;
    final outerC = context.scColors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: outerC.isDark ? 0.64 : 0.46),
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return LiquidGlassBox(
          level: LiquidGlassLevel.modal,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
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
                  const SizedBox(height: 14),
                  Text('12 Điều Kiện Mở Khóa Chủ Đề', style: t.h2),
                  const SizedBox(height: 4),
                  Text(
                    'Mở khóa theo từng bước tự nhiên: điểm danh, làm bài kiểm tra, đánh dấu hoàn thành món hoặc lưu công thức yêu thích.',
                    style: t.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  ...UnlockConditionType.values.map((type) {
                    final cur = ThemeUnlockEngine.currentProgressForType(type, snap);
                    final label = ThemeUnlockEngine.conditionTypeLabel(type);
                    final valueText = type == UnlockConditionType.prerequisiteTheme
                        ? '${snap.unlockedSpecialCount} chủ đề đặc biệt'
                        : type == UnlockConditionType.quizScore
                            ? '$cur/100 điểm'
                            : '$cur';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_outline_rounded, size: 17, color: c.primary),
                          const SizedBox(width: 8),
                          Expanded(child: Text(label, style: t.bodyMedium)),
                          Text(valueText, style: t.label.copyWith(color: c.primary)),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  SmartCookButton(
                    label: 'Đóng',
                    secondary: true,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final c = context.scColors;
        final t = context.scText;
        final motion = context.scMotion;
        final currentPref = widget.state.themePreference;
        final activeSeason = widget.state.seasonalTheme;
        final previewing = widget.state.previewSeason;
        final filtered = _filteredAndSortedSeasons();
        final isDarkNow = Theme.of(context).brightness == Brightness.dark;
        final systemDisable = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        final snap = widget.state.progressionSnapshot;
        final canCollapseThemes = _filter.isDefault && filtered.length > 6;
        final visibleThemes = (canCollapseThemes && !_showAllThemes)
            ? _compactVisibleThemes(filtered, activeSeason, previewing)
            : filtered;
        final screenWidth = MediaQuery.sizeOf(context).width;
        final gridCols = screenWidth >= 900 ? 4 : (screenWidth >= 580 ? 3 : 2);
        final childAspect = screenWidth >= 900 ? 0.78 : (screenWidth >= 580 ? 0.74 : 0.70);

        return DecorativeScaffold(
          decorationOpacity: 1.0,
          appBar: AppBar(
            leading: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const SmartCookSvgIcon('back'),
            ),
            title: Row(
              children: [
                const SmartCookLogo(variant: SmartCookLogoVariant.mark, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Giao diện & Chủ đề',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.h2,
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: InkWell(
                  onTap: () => _quickToggleLightDark(context),
                  borderRadius: BorderRadius.circular(12),
                  child: LiquidGlassBox(
                    level: LiquidGlassLevel.floating,
                    width: 40,
                    height: 40,
                    borderRadius: BorderRadius.circular(20),
                    child: Center(
                      child: SmartCookSvgIcon(
                        isDarkNow ? 'sun' : 'moon',
                        size: 20,
                        color: c.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              if (previewing != null) _buildPreviewBanner(context, previewing),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
                  children: [
                    // Bảng điều khiển Liquid Glass: Sáng/Tối/Hệ thống + 3 cài đặt độc lập
                    LiquidGlassBox(
                      level: LiquidGlassLevel.standard,
                      padding: const EdgeInsets.all(14),
                      borderRadius: BorderRadius.circular(SmartCookRadius.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: c.surfaceSecondary.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: SmartCookThemePreference.values.map((pref) {
                                final selected = currentPref == pref;
                                return Expanded(
                                  child: GestureDetector(
                                    onTap: () => widget.state.setThemePreference(pref),
                                    child: AnimatedContainer(
                                      duration: motion.ms(200),
                                      curve: motion.curve(Curves.easeOutCubic),
                                      padding: const EdgeInsets.symmetric(vertical: 9),
                                      decoration: BoxDecoration(
                                        color: selected ? c.surface : Colors.transparent,
                                        borderRadius: BorderRadius.circular(11),
                                        boxShadow: selected
                                            ? [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: c.isDark ? 0.25 : 0.06),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ]
                                            : null,
                                      ),
                                      child: Center(
                                        child: Text(
                                          pref.label,
                                          style: t.label.copyWith(
                                            color: selected ? c.primary : c.textSecondary,
                                            fontWeight:
                                                selected ? FontWeight.w800 : FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Divider(height: 1, color: c.divider),
                          const SizedBox(height: 8),
                          // Công tắc 1: Hiệu ứng chuyển động chủ đề (độc lập)
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: c.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: SmartCookSvgIcon('spark', size: 17, color: c.primary),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Hiệu ứng chuyển động',
                                      style: t.h3.copyWith(fontSize: 13.8),
                                    ),
                                    Text(
                                      systemDisable
                                          ? 'Thiết bị đang bật chế độ giảm chuyển động'
                                          : 'Ánh sao, cánh hoa & sân khấu VIP (tắt nếu máy lag)',
                                      style: t.caption,
                                    ),
                                  ],
                                ),
                              ),
                              Switch.adaptive(
                                value: widget.state.motionEnabled,
                                activeTrackColor: c.primary,
                                activeThumbColor: c.buttonPrimaryFg,
                                onChanged: (val) => widget.state.setMotionEnabled(val),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Divider(height: 1, color: c.divider),
                          const SizedBox(height: 8),
                          // Công tắc 2: Liquid Glass Apple (độc lập)
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: c.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: SmartCookSvgIcon('palette', size: 17, color: c.primary),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Hiệu ứng Liquid Glass',
                                      style: t.h3.copyWith(fontSize: 13.8),
                                    ),
                                    Text(
                                      'Trải nghiệm giao diện kính lỏng với hiệu ứng trong suốt, chiều sâu và phản chiếu ánh sáng hiện đại.',
                                      style: t.caption,
                                    ),
                                  ],
                                ),
                              ),
                              Switch.adaptive(
                                value: widget.state.liquidGlassEnabled,
                                activeTrackColor: c.primary,
                                activeThumbColor: c.buttonPrimaryFg,
                                onChanged: (val) => widget.state.setLiquidGlassEnabled(val),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Divider(height: 1, color: c.divider),
                          const SizedBox(height: 8),
                          // Mục 3: Chế độ hiệu năng (Bình thường / Tiết kiệm)
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: c.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: SmartCookSvgIcon('shield', size: 17, color: c.primary),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Chế độ hiệu năng',
                                      style: t.h3.copyWith(fontSize: 13.8),
                                    ),
                                    Text(
                                      'Tắt blur nặng trên máy yếu, vẫn giữ màu kính',
                                      style: t.caption,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                                onTap: () => widget.state.setPerformanceMode(
                                  widget.state.performanceMode ==
                                          SmartCookPerformanceMode.normal
                                      ? SmartCookPerformanceMode.powerSaver
                                      : SmartCookPerformanceMode.normal,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: widget.state.performanceMode ==
                                            SmartCookPerformanceMode.powerSaver
                                        ? c.primary
                                        : c.surfaceSecondary,
                                    borderRadius:
                                        BorderRadius.circular(SmartCookRadius.pill),
                                    border: Border.all(
                                      color: widget.state.performanceMode ==
                                              SmartCookPerformanceMode.powerSaver
                                          ? c.primary
                                          : c.divider,
                                    ),
                                  ),
                                  child: Text(
                                    widget.state.performanceMode.label,
                                    style: t.caption.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: widget.state.performanceMode ==
                                              SmartCookPerformanceMode.powerSaver
                                          ? c.buttonPrimaryFg
                                          : c.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Card Hành trình mở khóa Challenge & VIP (có Hiện thêm ▼)
                    _buildProgressionDashboard(context, snap),
                    const SizedBox(height: 14),

                    // Thanh Bộ lọc & Sắp xếp gọn gàng (Liquid Glass Toolbar thay thanh chip dài)
                    _buildCompactFilterBar(context, filtered.length),
                    if (!_filter.isDefault) ...[
                      const SizedBox(height: 8),
                      _buildActiveFilterSummary(context),
                    ],
                    const SizedBox(height: 12),

                    if (visibleThemes.isEmpty)
                      SmartCookCard(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            SmartCookSvgIcon('filter', size: 28, color: c.textSecondary),
                            const SizedBox(height: 8),
                            Text('Không có chủ đề phù hợp bộ lọc.', style: t.h3),
                            const SizedBox(height: 6),
                            SmartCookButton(
                              label: 'Đặt lại bộ lọc',
                              secondary: true,
                              expand: false,
                              height: 36,
                              onPressed: () =>
                                  setState(() => _filter = const ThemeFilterCriteria()),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: gridCols,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: childAspect,
                        ),
                        itemCount: visibleThemes.length,
                        itemBuilder: (context, idx) {
                          final season = visibleThemes[idx];
                          final brightness = Theme.of(context).brightness;
                          final palette = SmartCookColors.forSeason(season, brightness);
                          final status = widget.state.themeStatus(season);
                          final isApplied = activeSeason == season && previewing == null;
                          final isPreviewing = previewing == season;
                          final isFav = widget.state.favoriteSeasons.contains(season.key);

                          return _ThemeStoreTile(
                            season: season,
                            palette: palette,
                            status: status,
                            isApplied: isApplied,
                            isPreviewing: isPreviewing,
                            isFavorite: isFav,
                            onToggleFavorite: () => widget.state.toggleFavoriteSeason(season),
                            onTap: () {
                              widget.state.setPreviewSeason(season);
                              _openPreviewSheet(season);
                            },
                          );
                        },
                      ),
                      if (canCollapseThemes) ...[
                        const SizedBox(height: 14),
                        Center(
                          child: OutlinedButton.icon(
                            onPressed: () => setState(() => _showAllThemes = !_showAllThemes),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.primary,
                              side: BorderSide(color: c.divider),
                              backgroundColor: c.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                            ),
                            icon: Icon(
                              _showAllThemes
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 20,
                            ),
                            label: Text(
                              _showAllThemes
                                  ? 'Thu gọn bớt chủ đề'
                                  : 'Hiện thêm (${filtered.length - visibleThemes.length} chủ đề)',
                              style: t.label.copyWith(color: c.primary),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCompactFilterBar(BuildContext context, int matchCount) {
    final c = context.scColors;
    final t = context.scText;
    final activeCount = _filter.activeFilterCount;
    return LiquidGlassBox(
      level: LiquidGlassLevel.subtle,
      borderRadius: BorderRadius.circular(SmartCookRadius.md),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    _filter.isDefault
                        ? 'Tất cả chủ đề ($matchCount)'
                        : '${_filter.category} ($matchCount)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.h3.copyWith(fontSize: 14),
                  ),
                ),
                if (activeCount > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '$activeCount',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: c.buttonPrimaryFg,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<ThemeSortMode>(
            tooltip: 'Sắp xếp',
            initialValue: _sortMode,
            onSelected: (mode) => setState(() => _sortMode = mode),
            itemBuilder: (_) => ThemeSortMode.values
                .map(
                  (m) => PopupMenuItem(
                    value: m,
                    child: Row(
                      children: [
                        if (_sortMode == m)
                          Icon(Icons.check_rounded, size: 16, color: c.primary)
                        else
                          const SizedBox(width: 16),
                        const SizedBox(width: 8),
                        Text(m.label),
                      ],
                    ),
                  ),
                )
                .toList(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: c.surfaceSecondary.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(SmartCookRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert_rounded, size: 16, color: c.textPrimary),
                  const SizedBox(width: 4),
                  Text(_sortMode.label, style: t.caption.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: _openFilterSheet,
            borderRadius: BorderRadius.circular(SmartCookRadius.pill),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: activeCount > 0 ? c.primary : c.primarySoft,
                borderRadius: BorderRadius.circular(SmartCookRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SmartCookSvgIcon(
                    'filter',
                    size: 14,
                    color: activeCount > 0 ? c.buttonPrimaryFg : c.primary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Bộ lọc',
                    style: t.caption.copyWith(
                      fontWeight: FontWeight.w800,
                      color: activeCount > 0 ? c.buttonPrimaryFg : c.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveFilterSummary(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final pills = <String>[
      if (_filter.category != 'Tất cả') _filter.category,
      if (_filter.collection != null) _filter.collection!.label,
      ..._filter.styles.map((s) => s.label),
      if (_filter.status != ThemeStatusFilter.all) _filter.status.label,
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...pills.map(
          (p) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: c.primarySoft,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(p, style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700)),
          ),
        ),
        GestureDetector(
          onTap: () => setState(() => _filter = const ThemeFilterCriteria()),
          child: Text(
            'Xóa lọc',
            style: t.caption.copyWith(
              color: c.error,
              fontWeight: FontWeight.w700,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewBanner(BuildContext context, SmartCookSeason previewing) {
    final c = context.scColors;
    final t = context.scText;
    final status = widget.state.themeStatus(previewing);
    return LiquidGlassBox(
      level: LiquidGlassLevel.floating,
      borderRadius: BorderRadius.zero,
      tintColor: c.primarySoft,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          SmartCookSvgIcon(
            status.unlocked ? 'palette' : (status.canUnlockNow ? 'spark' : 'lock'),
            size: 18,
            color: c.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status.unlocked
                      ? 'Đang xem trước: ${previewing.displayName}'
                      : (status.canUnlockNow
                          ? 'Đủ điều kiện mở khóa: ${previewing.displayName}!'
                          : 'Xem thử (${status.satisfiedCount}/${status.conditions.length} ĐK): ${previewing.displayName}'),
                  style: t.label.copyWith(color: c.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (!status.unlocked && !status.canUnlockNow)
                  Text(
                    'Chưa thể áp dụng • Nhấn Mục tiêu để mở khóa',
                    style: t.caption.copyWith(color: c.textSecondary),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => widget.state.setPreviewSeason(null),
            child: Text('Hủy', style: t.label.copyWith(color: c.textSecondary)),
          ),
          const SizedBox(width: 4),
          if (status.unlocked)
            SmartCookButton(
              label: 'Áp dụng',
              expand: false,
              height: 34,
              onPressed: () async {
                await widget.state.setSeasonalTheme(previewing);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Đã áp dụng chủ đề ${previewing.displayName}.')),
                );
              },
            )
          else if (status.canUnlockNow)
            SmartCookButton(
              label: 'Mở khóa',
              expand: false,
              height: 34,
              onPressed: () => _unlockAndApply(previewing),
            )
          else
            SmartCookButton(
              label: 'Mục tiêu',
              expand: false,
              height: 34,
              secondary: true,
              onPressed: () => _openPreviewSheet(previewing),
            ),
        ],
      ),
    );
  }

  Widget _buildProgressionDashboard(
    BuildContext context,
    ThemeProgressionSnapshot snap,
  ) {
    final c = context.scColors;
    final t = context.scText;
    final levelRatio =
        (snap.expIntoCurrentLevel / snap.expNeededForNextLevel).clamp(0.0, 1.0);
    return SmartCookCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      borderRadius: SmartCookRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'Cấp ${snap.level} • ${snap.exp} EXP',
                  style: t.label.copyWith(color: c.primary, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Chuỗi ${snap.streakDays} ngày • Mở ${snap.unlockedSpecialCount}/30',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              InkWell(
                onTap: () => setState(() => _showProgressDetails = !_showProgressDetails),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _showProgressDetails ? 'Thu gọn' : 'Hiện thêm',
                        style: t.caption.copyWith(
                          color: c.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        _showProgressDetails
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: c.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_showProgressDetails) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: levelRatio,
                minHeight: 6,
                backgroundColor: c.surfaceSecondary,
                color: c.primary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Tiến độ cấp độ kế tiếp', style: t.caption),
                InkWell(
                  onTap: _showAllConditionsGuide,
                  child: Text(
                    'Xem 12 điều kiện',
                    style: t.caption.copyWith(
                      color: c.primary,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
            if (snap.unlockedSpecialCount >= 2) ...[
              const SizedBox(height: 7),
              Text(
                'Lưu ý lộ trình: Đã mở ≥ 2 chủ đề đặc biệt, độ khó mở khóa các gói VIP tiếp theo tăng dần!',
                style: t.caption.copyWith(color: c.accent, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 10),
            SmartCookHorizontalStrip.children(
              spacing: 8,
              children: [
                ActionChip(
                  avatar: Icon(
                    widget.state.checkedInToday
                        ? Icons.check_circle_rounded
                        : Icons.today_rounded,
                    size: 16,
                    color: widget.state.checkedInToday ? c.success : c.primary,
                  ),
                  label: Text(
                    widget.state.checkedInToday ? 'Đã điểm danh' : 'Điểm danh (+40 EXP)',
                    style: t.caption.copyWith(fontWeight: FontWeight.w700),
                  ),
                  onPressed: () async {
                    final msg = await widget.state.checkInDaily();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                  },
                ),
                ActionChip(
                  avatar: Icon(Icons.quiz_rounded, size: 16, color: c.primary),
                  label: Text(
                    snap.quizBestScore > 0
                        ? 'Kiểm tra (${snap.quizBestScore}/100đ)'
                        : 'Bài kiểm tra kiến thức',
                    style: t.caption.copyWith(fontWeight: FontWeight.w700),
                  ),
                  onPressed: _openQuizDialog,
                ),
                ActionChip(
                  avatar: Icon(Icons.emoji_events_rounded, size: 16, color: c.accent),
                  label: Text(
                    'Thử thách & Huy hiệu (${snap.badgesCount})',
                    style: t.caption.copyWith(fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    smartCookPageRoute(
                      context,
                      ChallengesAndBadgesScreen(state: widget.state),
                    ),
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

class _TierPill extends StatelessWidget {
  const _TierPill({required this.season, required this.palette});
  final SmartCookSeason season;
  final SmartCookColors palette;

  @override
  Widget build(BuildContext context) {
    final isVip = season.isVipTier;
    final bg = isVip ? palette.primaryDeep : palette.primary;
    final fg = isVip ? Colors.white : palette.buttonPrimaryFg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        season.tierBadge,
        style: TextStyle(
          fontFamily: SmartCookTypography.fontFamily,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          color: fg,
        ),
      ),
    );
  }
}

class _ThemeStoreTile extends StatelessWidget {
  const _ThemeStoreTile({
    required this.season,
    required this.palette,
    required this.status,
    required this.isApplied,
    required this.isPreviewing,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
  });

  final SmartCookSeason season;
  final SmartCookColors palette;
  final ThemeUnlockStatus status;
  final bool isApplied;
  final bool isPreviewing;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final glassActive = context.scGlass.enabled;
    final previewGlass = palette.glassSpec(LiquidGlassLevel.floating);
    final locked = !status.unlocked;

    final outerChild = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SmartCookRadius.lg),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    children: [
                      SmartCookThemeArtwork(
                        season: season,
                        palette: palette,
                        enableMotion: isApplied || isPreviewing,
                      ),
                      // Mini card UI kính lỏng đồng bộ màu chủ đề
                      Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 9),
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                          decoration: BoxDecoration(
                            color: glassActive
                                ? previewGlass.baseTint.withValues(
                                    alpha: (previewGlass.glassOpacity + 0.16).clamp(0.45, 0.78),
                                  )
                                : palette.surface.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: glassActive
                                  ? previewGlass.borderTint
                                  : palette.divider.withValues(alpha: 0.75),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.10),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                season.collection == ThemeCollection.standard
                                    ? '120+ công thức'
                                    : season.collection.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: SmartCookTypography.fontFamily,
                                  fontSize: 9.2,
                                  fontWeight: FontWeight.w800,
                                  color: palette.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  _miniBar(palette.primary, 10),
                                  _miniBar(palette.primaryDeep, 10),
                                  _miniBar(palette.secondary, 8),
                                  _miniBar(palette.accent, 8),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (isApplied)
                        Positioned(
                          top: 7,
                          left: 7,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: c.primary,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SmartCookSvgIcon('check', size: 11, color: c.buttonPrimaryFg),
                                const SizedBox(width: 3),
                                Text(
                                  'Đang sử dụng',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: c.buttonPrimaryFg,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (season.requiresUnlock)
                        Positioned(
                          top: 7,
                          left: 7,
                          child: _TierPill(season: season, palette: palette),
                        ),
                      Positioned(
                        top: 7,
                        right: 7,
                        child: InkWell(
                          onTap: onToggleFavorite,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: glassActive
                                  ? c.glassSpec(LiquidGlassLevel.floating).baseTint.withValues(alpha: 0.70)
                                  : c.surface.withValues(alpha: 0.92),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: glassActive
                                    ? c.glassSpec(LiquidGlassLevel.floating).borderTint
                                    : c.divider.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Center(
                              child: SmartCookSvgIcon(
                                'heart',
                                size: 14,
                                selected: isFavorite,
                                color: c.textSecondary,
                                selectedColor: c.sakura,
                              ),
                              ),
                            ),
                          ),
                        ),
                        if (locked)
                          Positioned(
                            bottom: 7,
                            left: 7,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: (status.canUnlockNow ? palette.primary : Colors.black)
                                    .withValues(alpha: status.canUnlockNow ? 0.92 : 0.64),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    status.canUnlockNow
                                        ? Icons.lock_open_rounded
                                        : Icons.lock_rounded,
                                    size: 11,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    status.canUnlockNow
                                        ? 'Mở khóa!'
                                        : '${status.satisfiedCount}/${status.conditions.length}',
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        Positioned(
                          bottom: 7,
                          right: 7,
                          child: Row(
                            children: [
                              _dot(palette.primary, palette.surface),
                              _dot(palette.secondary, palette.surface),
                              _dot(palette.accent, palette.surface),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  season.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.h3.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  isApplied
                      ? 'Đang sử dụng'
                      : status.unlocked
                          ? 'Đã mở khóa • Xem & Áp dụng'
                          : (status.canUnlockNow
                              ? 'Đạt mục tiêu! Nhấn mở khóa'
                              : (isPreviewing ? 'Đang xem thử (Khóa)' : 'Xem thử trước khi mở')),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(
                    color: isApplied
                        ? c.primary
                        : (status.canUnlockNow
                            ? c.success
                            : (isPreviewing ? palette.primary : c.textSecondary)),
                    fontWeight: (isApplied || isPreviewing || status.canUnlockNow)
                        ? FontWeight.w700
                        : FontWeight.w600,
                  ),
                ),
                if (locked) ...[
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: status.overallProgress,
                      minHeight: 4,
                      backgroundColor: c.surfaceSecondary,
                      color: status.canUnlockNow ? c.success : palette.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );

    if (glassActive) {
      return LiquidGlassBox(
        level: (isApplied || isPreviewing) ? LiquidGlassLevel.floating : LiquidGlassLevel.standard,
        useBackdropFilter: false,
        borderRadius: BorderRadius.circular(SmartCookRadius.lg),
        borderColor: isApplied
            ? c.primary
            : (isPreviewing ? palette.primary : null),
        child: outerChild,
      );
    }

    return AnimatedContainer(
      duration: motion.ms(200),
      curve: motion.curve(Curves.easeOutCubic),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(SmartCookRadius.lg),
        border: Border.all(
          color: isApplied
              ? c.primary
              : (isPreviewing ? palette.primary : c.divider),
          width: (isApplied || isPreviewing) ? 2.2 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: (isApplied || isPreviewing ? palette.primary : Colors.black)
                .withValues(alpha: (isApplied || isPreviewing) ? 0.14 : 0.05),
            blurRadius: (isApplied || isPreviewing) ? 16 : 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: outerChild,
    );
  }

  Widget _miniBar(Color color, double height) {
    return Expanded(
      child: Container(
        height: height,
        margin: const EdgeInsets.only(right: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  Widget _dot(Color fill, Color border) {
    return Container(
      width: 10,
      height: 10,
      margin: const EdgeInsets.only(left: 2.5),
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 1.3),
      ),
    );
  }
}
