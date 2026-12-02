import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';
import '../widgets/smartcook_logo.dart';
import '../widgets/theme_artwork.dart';

/// Màn hình Giao diện & Kho chủ đề SmartCook.
/// Thiết kế Soft Layered & Colorful Minimalism lấy cảm hứng từ hình tham chiếu số 2:
/// - Bộ chọn Sáng / Tối / Hệ thống
/// - Công tắc bật/tắt Hiệu ứng chuyển động (đồng bộ toàn app)
/// - Bộ lọc Đề xuất / Yêu thích / Tối giản / Cao cấp
/// - Lưới thẻ preview minh họa nhiều lớp bằng CustomPainter + tim yêu thích
class ThemeSettingsScreen extends StatefulWidget {
  const ThemeSettingsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ThemeSettingsScreen> createState() => _ThemeSettingsScreenState();
}

class _ThemeSettingsScreenState extends State<ThemeSettingsScreen> {
  String _selectedCategory = 'Tất cả';

  static const _filters = ['Tất cả', 'Đề xuất', 'Yêu thích', 'Tối giản', 'Cao cấp'];

  @override
  void dispose() {
    if (widget.state.previewSeason != null) {
      widget.state.setPreviewSeason(null);
    }
    super.dispose();
  }

  List<SmartCookSeason> _filteredSeasons() {
    return SmartCookSeason.values.where((season) {
      if (_selectedCategory == 'Tất cả') return true;
      if (_selectedCategory == 'Yêu thích') {
        return widget.state.favoriteSeasons.contains(season.key);
      }
      return season.categoryTag == _selectedCategory;
    }).toList();
  }

  void _quickToggleLightDark(BuildContext context) {
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    widget.state.setThemePreference(
      isCurrentlyDark ? SmartCookThemePreference.light : SmartCookThemePreference.dark,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;
    final currentPref = widget.state.themePreference;
    final activeSeason = widget.state.seasonalTheme;
    final previewing = widget.state.previewSeason;
    final filtered = _filteredSeasons();
    final isDarkNow = Theme.of(context).brightness == Brightness.dark;
    final systemDisable = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return DecorativeScaffold(
      decorationOpacity: 1.0,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Row(
          children: [
            SmartCookLogo(variant: SmartCookLogoVariant.mark, size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Giao diện & Chủ đề',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.divider),
                ),
                child: Center(
                  child: SmartCookSvgIcon(
                    isDarkNow ? 'sun' : 'moon',
                    size: 18,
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
          if (previewing != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: c.primarySoft,
                border: Border(bottom: BorderSide(color: c.divider)),
              ),
              child: Row(
                children: [
                  SmartCookSvgIcon('palette', size: 18, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đang xem thử: ${previewing.displayName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.label.copyWith(color: c.isDark ? c.primary : c.primaryDeep),
                    ),
                  ),
                  TextButton(
                    onPressed: () => widget.state.setPreviewSeason(null),
                    child: Text('Hủy', style: t.label.copyWith(color: c.textSecondary)),
                  ),
                  const SizedBox(width: 4),
                  SmartCookButton(
                    label: 'Áp dụng',
                    expand: false,
                    height: 36,
                    onPressed: () {
                      widget.state.setSeasonalTheme(previewing);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Đã áp dụng chủ đề ${previewing.displayName}.')),
                      );
                    },
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
              children: [
                // Card điều khiển Sáng / Tối / Hệ thống + Công tắc Hiệu ứng chuyển động
                SmartCookCard(
                  padding: const EdgeInsets.all(14),
                  borderRadius: SmartCookRadius.lg,
                  elevated: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: c.surfaceSecondary,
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
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: selected ? c.surface : Colors.transparent,
                                    borderRadius: BorderRadius.circular(11),
                                    boxShadow: selected
                                        ? [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: c.isDark ? 0.25 : 0.06),
                                              blurRadius: 8,
                                              offset: const Offset(0, 2),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Text(
                                    pref.label,
                                    textAlign: TextAlign.center,
                                    style: t.label.copyWith(
                                      fontSize: 13,
                                      color: selected ? c.primary : c.textSecondary,
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Divider(height: 1, color: c.divider.withValues(alpha: 0.7)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: c.primarySoft,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Center(
                              child: SmartCookSvgIcon('spark', size: 18, color: c.primary),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Hiệu ứng chuyển động', style: t.h3.copyWith(fontSize: 14.5)),
                                const SizedBox(height: 2),
                                Text(
                                  systemDisable
                                      ? 'Thiết bị đang bật chế độ giảm chuyển động'
                                      : 'Bật hoặc tắt các hiệu ứng chuyển động trên ứng dụng',
                                  style: t.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Switch.adaptive(
                            value: widget.state.motionEnabled,
                            activeTrackColor: c.primary,
                            activeThumbColor: c.buttonPrimaryFg,
                            onChanged: (val) => widget.state.setMotionEnabled(val),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Filter chips: Tất cả / Đề xuất / Yêu thích / Tối giản / Cao cấp
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final label = _filters[i];
                      final selected = _selectedCategory == label;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedCategory = label),
                        child: AnimatedContainer(
                          duration: motion.ms(180),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: selected ? c.primary : c.surface,
                            borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                            border: Border.all(
                              color: selected ? c.primary : c.divider,
                            ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: c.primary.withValues(alpha: 0.18),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: Text(
                              label,
                              style: t.label.copyWith(
                                fontSize: 13,
                                color: selected ? c.buttonPrimaryFg : c.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 16),

                if (filtered.isEmpty)
                  SmartCookEmptyState(
                    title: 'Chưa có chủ đề yêu thích',
                    description: 'Hãy chạm vào biểu tượng trái tim trên thẻ chủ đề để lưu những giao diện bạn thích.',
                    icon: 'heart',
                    actionLabel: 'Xem tất cả chủ đề',
                    onAction: () => setState(() => _selectedCategory = 'Tất cả'),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, idx) {
                      final season = filtered[idx];
                      final brightness = Theme.of(context).brightness;
                      final palette = SmartCookColors.forSeason(season, brightness);
                      final isApplied = activeSeason == season && previewing == null;
                      final isPreviewing = previewing == season;
                      final isFav = widget.state.favoriteSeasons.contains(season.key);

                      return _ThemeStoreTile(
                        season: season,
                        palette: palette,
                        isApplied: isApplied,
                        isPreviewing: isPreviewing,
                        isFavorite: isFav,
                        onToggleFavorite: () => widget.state.toggleFavoriteSeason(season),
                        onTap: () {
                          if (isApplied) return;
                          if (isPreviewing) {
                            widget.state.setSeasonalTheme(season);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Đã áp dụng chủ đề ${season.displayName}.')),
                            );
                          } else {
                            widget.state.setPreviewSeason(season);
                          }
                        },
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeStoreTile extends StatelessWidget {
  const _ThemeStoreTile({
    required this.season,
    required this.palette,
    required this.isApplied,
    required this.isPreviewing,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
  });

  final SmartCookSeason season;
  final SmartCookColors palette;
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

    return AnimatedContainer(
      duration: motion.ms(200),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(SmartCookRadius.lg),
        border: Border.all(
          color: isApplied
              ? c.primary
              : (isPreviewing ? c.accent : c.divider),
          width: (isApplied || isPreviewing) ? 2.0 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.24 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(SmartCookRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Khung minh họa CustomPainter + Mini Card nhiều lớp (kiểu Hình 2)
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      children: [
                        SmartCookThemeArtwork(season: season, palette: palette),
                        // Mini card UI nổi chính giữa
                        Center(
                          child: Container(
                            width: double.infinity,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: palette.divider.withValues(alpha: 0.7)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: palette.isDark ? 0.28 : 0.08),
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
                                  '120+ công thức',
                                  style: TextStyle(
                                    fontFamily: SmartCookTypography.fontFamily,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    _miniBar(palette.primary, 10),
                                    _miniBar(palette.primary, 14),
                                    _miniBar(palette.accent, 11),
                                    _miniBar(palette.honey, 16),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Badge Đang dùng / Đang xem thử góc trên trái
                        if (isApplied || isPreviewing)
                          Positioned(
                            top: 7,
                            left: 7,
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: isApplied ? c.primary : c.accent,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: SmartCookSvgIcon(
                                  isApplied ? 'check' : 'eye',
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        // Nút tim yêu thích góc trên phải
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
                                color: c.surface.withValues(alpha: 0.92),
                                shape: BoxShape.circle,
                                border: Border.all(color: c.divider.withValues(alpha: 0.5)),
                              ),
                              child: Center(
                                child: SmartCookSvgIcon(
                                  'heart',
                                  selected: isFavorite,
                                  size: 14,
                                  color: c.textSecondary,
                                  selectedColor: c.sakura,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // 3 chấm màu đại diện ở góc dưới phải
                        Positioned(
                          bottom: 7,
                          right: 7,
                          child: Row(
                            children: [
                              _dot(palette.primary, palette.surface),
                              _dot(palette.accent, palette.surface),
                              _dot(palette.honey, palette.surface),
                            ],
                          ),
                        ),
                        // Pill màu nhỏ góc dưới trái
                        Positioned(
                          bottom: 7,
                          left: 7,
                          child: Container(
                            width: 30,
                            height: 9,
                            decoration: BoxDecoration(
                              color: palette.primary,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  season.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.h3.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  isApplied
                      ? 'Đang dùng'
                      : (isPreviewing ? 'Nhấn lại để áp dụng' : season.categoryTag),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(
                    color: isApplied
                        ? c.primary
                        : (isPreviewing ? c.accent : c.textSecondary),
                    fontWeight: (isApplied || isPreviewing) ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
      width: 11,
      height: 11,
      margin: const EdgeInsets.only(left: 3),
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 1.5),
      ),
    );
  }
}
