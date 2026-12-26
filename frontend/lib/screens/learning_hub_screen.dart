import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import 'recipe_screen.dart';
import 'theme_settings_screen.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';

/// Màn hình Lộ trình Học Nấu Ăn, Điểm danh Chuỗi Ngày, Trắc nghiệm & Điều kiện Mở Khóa.
class LearningHubScreen extends StatefulWidget {
  const LearningHubScreen({super.key, required this.state});
  final AppState state;

  @override
  State<LearningHubScreen> createState() => _LearningHubScreenState();
}

class _LearningHubScreenState extends State<LearningHubScreen> {
  static const int _initialVisibleTopicCount = 2;

  bool _loading = false;
  bool _actionBusy = false;
  bool _showAllTopics = false;
  final Map<String, bool> _expandedTopics = {};
  final Map<String, bool> _expandedDescriptions = {};

  static const List<Map<String, dynamic>> _offlineTopics = [
    {
      'code': 'co_ban_an_toan_bep',
      'title': 'Cơ bản & An toàn nhà bếp',
      'description': 'Làm quen dao thớt, kiểm soát lửa vừa, vệ sinh và nhiệt độ an toàn thực phẩm.',
      'accessType': 'free',
      'unlocked': true,
      'unlockReason': 'Chủ đề miễn phí cho mọi người mới bắt đầu.',
      'currentProgress': 1,
      'targetProgress': 1,
      'lessons': [
        {
          'id': 'offline-l1',
          'title': 'Kỹ năng cầm dao an toàn & sơ chế rau củ',
          'summary': 'Phân loại thớt sống/chín, kỹ thuật thái giữ đầu ngón tay.',
          'durationMinutes': 8,
          'rewardExp': 35,
          'completed': false,
        },
        {
          'id': 'offline-l2',
          'title': 'Kiểm soát nhiệt bếp & nhiệt độ thịt an toàn',
          'summary': 'Mức lửa xào, rim, luộc và ngưỡng chín an toàn gia cầm (74°C).',
          'durationMinutes': 10,
          'rewardExp': 40,
          'completed': false,
        },
      ],
    },
    {
      'code': 'ninh_ham_va_kho',
      'title': 'Kỹ thuật Kho – Rim – Canh thanh',
      'description': 'Cân bằng nước màu, nêm nước mắm đúng lúc và xử lý canh mặn/khét.',
      'accessType': 'condition',
      'unlocked': false,
      'unlockReason': 'Hoàn thành 2 công thức hoặc đạt 80 EXP để mở khóa.',
      'currentProgress': 0,
      'targetProgress': 80,
      'lessons': [
        {
          'id': 'offline-l3',
          'title': 'Bí quyết thắng nước màu caramen không đắng',
          'summary': 'Quan sát bọt đường, hạ lửa và hãm nhiệt bằng nước ấm.',
          'durationMinutes': 9,
          'rewardExp': 45,
          'completed': false,
        },
      ],
    },
    {
      'code': 'lam_banh_co_ban',
      'title': 'Làm bánh & Tráng miệng tại nhà',
      'description': 'Đong bột chuẩn tỷ lệ, đánh trứng bông và kiểm tra độ chín bánh.',
      'accessType': 'condition',
      'unlocked': false,
      'unlockReason': 'Điểm danh 3 ngày liên tục hoặc đạt ≥ 60 điểm bài kiểm tra bếp.',
      'currentProgress': 0,
      'targetProgress': 60,
      'lessons': [
        {
          'id': 'offline-l4',
          'title': 'Nền tảng tỷ lệ bột – đường – trứng',
          'summary': 'Xử lý bánh không nở, cháy viền nhưng sống ruột.',
          'durationMinutes': 12,
          'rewardExp': 50,
          'completed': false,
        },
      ],
    },
    {
      'code': 'am_thuc_chuyen_sau_vip',
      'title': 'Ẩm thực Á – Âu chuyên sâu (VIP)',
      'description': 'Kỹ thuật áp chảo cá hồi giòn da, sốt bơ chanh và set menu tiệc gia đình.',
      'accessType': 'vip',
      'unlocked': false,
      'unlockReason': 'Dành cho tài khoản gói VIP SmartCook.',
      'currentProgress': 0,
      'targetProgress': 1,
      'lessons': [],
    },
  ];

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onStateChanged);
    _refresh();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    if (!widget.state.api.isConfigured || !widget.state.isLoggedIn) return;
    setState(() => _loading = true);
    await widget.state.refreshLearningOverview();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _checkIn() async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    final msg = await widget.state.checkInDaily();
    if (mounted) {
      setState(() => _actionBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _completeLesson(String lessonId) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      final res = await widget.state.completeLearningLesson(lessonId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text((res['message'] ?? 'Đã hoàn thành bài học!').toString())),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _openQuizDialog() async {
    List<Map<String, dynamic>> questions = [
      {
        'id': 'q1',
        'question': 'Khi nấu canh lỡ tay cho hơi mặn, cách cứu nhanh ít làm hỏng vị nhất là?',
        'options': [
          'Thêm vài lát khoai tây sống hoặc đậu hũ trắng đun 5 phút',
          'Đổ toàn bộ bỏ đi ngay',
          'Thêm nhiều đường cát cho át vị mặn',
        ],
        'correctIndex': 0,
      },
      {
        'id': 'q2',
        'question': 'Nhiệt độ lõi thịt gà tối thiểu để đảm bảo an toàn thực phẩm là bao nhiêu?',
        'options': ['50°C', '74°C', '38°C'],
        'correctIndex': 1,
      },
    ];
    bool isServerQuiz = false;
    if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
      try {
        final fetched = await widget.state.api.getLearningQuiz();
        if (fetched.isNotEmpty) {
          questions = fetched.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
          isServerQuiz = true;
        }
      } catch (_) {}
    }
    if (!mounted) return;

    await SmartCookBottomSheet.show<void>(
      context: context,
      builder: (ctx) => _LearningQuizSheet(
        state: widget.state,
        questions: questions,
        isServerQuiz: isServerQuiz,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final s = widget.state;
    final remoteTopics = (s.learningOverview?['topics'] as List<dynamic>?)
        ?.whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final topics = (remoteTopics != null && remoteTopics.isNotEmpty)
        ? remoteTopics
        : _offlineTopics.map((tp) {
            final clone = Map<String, dynamic>.from(tp);
            if (clone['code'] == 'ninh_ham_va_kho') {
              final ok = s.completedRecipesCount >= 2 || s.userExp >= 80;
              clone['unlocked'] = ok;
              clone['currentProgress'] = s.userExp;
            } else if (clone['code'] == 'lam_banh_co_ban') {
              final ok = s.streakDays >= 3 || s.quizBestScore >= 60;
              clone['unlocked'] = ok;
              clone['currentProgress'] = s.quizBestScore;
            } else if (clone['code'] == 'am_thuc_chuyen_sau_vip') {
              clone['unlocked'] = s.isVip;
            }
            return clone;
          }).toList();

    final visibleTopics = (_showAllTopics || topics.length <= _initialVisibleTopicCount)
        ? topics
        : topics.take(_initialVisibleTopicCount).toList();
    final anyVisibleTopicExpanded = visibleTopics.asMap().entries.any((e) {
      final key = _topicKey(e.value);
      return _expandedTopics[key] ?? (e.key == 0);
    });

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: Text('Học nấu ăn & Tiến trình', style: t.h3),
        actions: [
          IconButton(
            tooltip: 'Giao diện & Chủ đề mở khóa',
            onPressed: () => Navigator.push(
              context,
              smartCookPageRoute(context, ThemeSettingsScreen(state: s)),
            ),
            icon: SmartCookSvgIcon('palette', color: c.primary),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildMemberHeroCard(context, s),
                    const SizedBox(height: 18),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else ...[
                      Row(
                        children: [
                          SmartCookSvgIcon('leaf', size: 17, color: c.primary),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'LỘ TRÌNH CHỦ ĐỀ HỌC NẤU ĂN',
                              style: t.caption.copyWith(
                                letterSpacing: 0.7,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                          InkWell(
                            key: const Key('learning_header_toggle'),
                            borderRadius: BorderRadius.circular(999),
                            onTap: () {
                              setState(() {
                                if (anyVisibleTopicExpanded) {
                                  for (final tp in visibleTopics) {
                                    _expandedTopics[_topicKey(tp)] = false;
                                  }
                                } else {
                                  for (int i = 0; i < visibleTopics.length; i++) {
                                    _expandedTopics[_topicKey(visibleTopics[i])] = true;
                                  }
                                }
                              });
                            },
                            child: LiquidGlassBox(
                              level: LiquidGlassLevel.subtle,
                              useBackdropFilter: false,
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                              borderRadius: BorderRadius.circular(999),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      anyVisibleTopicExpanded ? 'Thu gọn' : 'Mở rộng',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.caption.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  RotatedBox(
                                    quarterTurns: anyVisibleTopicExpanded ? 2 : 0,
                                    child: SmartCookSvgIcon('chevron-down', size: 13, color: c.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      for (int idx = 0; idx < visibleTopics.length; idx++)
                        _buildTopicCard(context, visibleTopics[idx], idx),
                      if (topics.length > _initialVisibleTopicCount)
                        Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 8),
                          child: Center(
                            child: LiquidGlassBox(
                              key: const Key('learning_show_more_topics'),
                              level: LiquidGlassLevel.subtle,
                              useBackdropFilter: false,
                              onTap: () => setState(() => _showAllTopics = !_showAllTopics),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              borderRadius: BorderRadius.circular(999),
                              borderColor: c.primary.withValues(alpha: 0.45),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  RotatedBox(
                                    quarterTurns: _showAllTopics ? 2 : 0,
                                    child: SmartCookSvgIcon('chevron-down', size: 15, color: c.primary),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      _showAllTopics
                                          ? 'Thu gọn danh sách chủ đề'
                                          : 'Xem thêm chủ đề (${topics.length - _initialVisibleTopicCount})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.label.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _topicKey(Map<String, dynamic> topic) {
    final code = topic['code']?.toString().trim();
    if (code != null && code.isNotEmpty) return code;
    final id = topic['id']?.toString().trim();
    if (id != null && id.isNotEmpty) return id;
    return topic['title']?.toString() ?? 'topic';
  }

  ({int level, int expIntoLevel, int levelSpan, int remaining}) _resolveLevelMetrics(AppState s) {
    final remoteProg = s.learningOverview?['progression'];
    if (remoteProg is Map && remoteProg['level'] is num) {
      // Backend TienTrinhNguoiDung: 100 EXP mỗi cấp sau cấp 1
      final lvl = (remoteProg['level'] as num).toInt().clamp(1, 999);
      const span = 100;
      final base = (lvl - 1) * span;
      final into = (s.userExp - base).clamp(0, span);
      final rem = (span - into).clamp(0, span);
      return (level: lvl, expIntoLevel: into, levelSpan: span, remaining: rem);
    }
    // Chế độ cục bộ sử dụng đúng ngưỡng trong ThemeProgressionSnapshot
    final snap = s.progressionSnapshot;
    final span = snap.expNeededForNextLevel;
    final into = snap.expIntoCurrentLevel.clamp(0, span);
    final rem = (span - into).clamp(0, span);
    return (level: snap.level, expIntoLevel: into, levelSpan: span, remaining: rem);
  }

  Widget _buildMemberHeroCard(BuildContext context, AppState s) {
    final c = context.scColors;
    final t = context.scText;
    final lvl = _resolveLevelMetrics(s);
    final progressRatio = lvl.levelSpan > 0
        ? (lvl.expIntoLevel / lvl.levelSpan).clamp(0.0, 1.0)
        : 0.0;

    final cardGradient = c.isDark
        ? [
            Color.lerp(c.surface, c.primary, 0.28)!,
            Color.lerp(c.surfaceSecondary, c.primaryDeep, 0.34)!,
            Color.lerp(c.surface, const Color(0xFF854D0E), 0.16)!,
          ]
        : [
            Color.lerp(const Color(0xFFCFF3E1), c.primarySoft, 0.45)!,
            Color.lerp(const Color(0xFFA7E8C9), c.primary, 0.14)!,
            const Color(0xFFFFF6D6),
          ];

    final heroInk = c.isDark ? Colors.white : const Color(0xFF132A1F);
    final heroSubInk = c.isDark ? Colors.white.withValues(alpha: 0.85) : const Color(0xFF214E38);

    return Container(
      key: const Key('learning_member_hero_card'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: cardGradient,
          stops: const [0.0, 0.56, 1.0],
        ),
        border: Border.all(
          color: c.isDark
              ? c.primary.withValues(alpha: 0.38)
              : Colors.white.withValues(alpha: 0.85),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: c.primary.withValues(alpha: c.isDark ? 0.25 : 0.16),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.24 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Điểm nhấn ánh sáng tinh tế góc phải trên (không làm chói chữ)
            Positioned(
              right: -24,
              top: -28,
              child: IgnorePointer(
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFFFDE68A).withValues(alpha: c.isDark ? 0.16 : 0.55),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 76,
              top: 22,
              child: IgnorePointer(
                child: Opacity(
                  opacity: c.isDark ? 0.20 : 0.32,
                  child: SmartCookSvgIcon(
                    'chef-hat',
                    size: 46,
                    color: c.isDark ? Colors.white : const Color(0xFF8C6239),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFFFDE047), Color(0xFFF59E0B)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: SmartCookSvgIcon('crown', size: 24, color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Thành viên • Cấp ${lvl.level}',
                              style: t.caption.copyWith(
                                color: heroSubInk,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${s.userExp} EXP • Chuỗi ${s.streakDays} ngày',
                              style: t.h2.copyWith(
                                color: heroInk,
                                fontSize: 18.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildTierBadge(context, s.isVip),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                    decoration: BoxDecoration(
                      color: c.isDark
                          ? c.surface.withValues(alpha: 0.72)
                          : Colors.white.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: c.isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.white.withValues(alpha: 0.92),
                      ),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final statItems = [
                          _MemberStatData(
                            icon: 'star',
                            iconBg: const Color(0xFFDCFCE7),
                            iconColor: c.primary,
                            label: 'Món đã nấu:',
                            value: '${s.completedRecipesCount}',
                          ),
                          _MemberStatData(
                            icon: 'trophy',
                            iconBg: const Color(0xFFFEF3C7),
                            iconColor: const Color(0xFFD97706),
                            label: 'Điểm Quiz cao nhất:',
                            value: '${s.quizBestScore}/100',
                          ),
                          _MemberStatData(
                            icon: 'chef-hat',
                            iconBg: const Color(0xFFD1FAE5),
                            iconColor: const Color(0xFF047857),
                            label: 'Chủ đề đã mở:',
                            value: '${s.unlockedThemeKeys.length}',
                          ),
                        ];

                        if (constraints.maxWidth < 290) {
                          return Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            children: statItems
                                .map((item) => _MemberStatTile(data: item, compact: true))
                                .toList(),
                          );
                        }

                        return IntrinsicHeight(
                          child: Row(
                            children: [
                              for (int i = 0; i < statItems.length; i++) ...[
                                Expanded(child: _MemberStatTile(data: statItems[i])),
                                if (i < statItems.length - 1)
                                  Container(
                                    width: 1,
                                    margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                    color: c.divider,
                                  ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const SmartCookSvgIcon('star', size: 17, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            height: 8,
                            color: c.isDark
                                ? Colors.white.withValues(alpha: 0.16)
                                : Colors.white.withValues(alpha: 0.72),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: progressRatio <= 0 ? 0.04 : progressRatio,
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    gradient: LinearGradient(
                                      colors: [
                                        c.primary,
                                        const Color(0xFF34D399),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Cấp ${lvl.level} (${lvl.expIntoLevel}/${lvl.levelSpan} EXP) • Cần thêm ${lvl.remaining} EXP từ điểm danh, bài học hoặc Quiz để lên Cấp ${lvl.level + 1}.',
                                ),
                                duration: const Duration(seconds: 3),
                              ),
                            );
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  'Còn ${lvl.remaining} EXP để lên cấp tiếp theo',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.caption.copyWith(
                                    color: heroSubInk,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              SmartCookSvgIcon('chevron', size: 12, color: heroSubInk),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final checkInBtn = OutlinedButton.icon(
                        onPressed: _actionBusy ? null : _checkIn,
                        icon: SmartCookSvgIcon(
                          'check',
                          size: 17,
                          color: s.checkedInToday ? c.success : c.primary,
                        ),
                        label: Text(
                          s.checkedInToday ? 'Đã điểm danh hôm nay' : 'Điểm danh (+40 EXP)',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.isDark ? Colors.white : const Color(0xFF1E3A2F),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          backgroundColor: c.isDark
                              ? c.surface.withValues(alpha: 0.78)
                              : Colors.white.withValues(alpha: 0.90),
                          side: BorderSide(
                            color: s.checkedInToday
                                ? c.success.withValues(alpha: 0.55)
                                : c.primary.withValues(alpha: 0.35),
                          ),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        ),
                      );

                      final quizBtn = FilledButton.icon(
                        onPressed: _openQuizDialog,
                        icon: SmartCookSvgIcon('lightbulb', size: 17, color: c.buttonPrimaryFg),
                        label: const Text(
                          'Làm Quiz bếp',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          backgroundColor: c.isDark ? c.primary : c.primaryDeep,
                          foregroundColor: c.buttonPrimaryFg,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          elevation: 2,
                        ),
                      );

                      if (constraints.maxWidth < 290) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            checkInBtn,
                            const SizedBox(height: 8),
                            quizBtn,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: checkInBtn),
                          const SizedBox(width: 10),
                          Expanded(child: quizBtn),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTierBadge(BuildContext context, bool isVip) {
    final c = context.scColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isVip
              ? const [Color(0xFFFBBF24), Color(0xFFD97706)]
              : [c.primary, c.primaryDeep],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: isVip ? 0.65 : 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: (isVip ? const Color(0xFFD97706) : c.primaryDeep).withValues(alpha: 0.28),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SmartCookSvgIcon(
            isVip ? 'crown' : 'badge-check',
            size: 14,
            color: Colors.white,
          ),
          const SizedBox(width: 5),
          Text(
            isVip ? 'VIP' : 'THÀNH VIÊN',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  String _topicIconKey(Map<String, dynamic> topic) {
    final code = (topic['code']?.toString() ?? '').toLowerCase();
    if (code.contains('vip') || code.contains('au')) return 'crown';
    if (code.contains('dinh_duong') || code.contains('healthy')) return 'heart-pulse';
    if (code.contains('banh')) return 'flame';
    if (code.contains('co_ban') || code.contains('so_che')) return 'chef-hat';
    return 'cooking-pot';
  }

  Widget _buildTopicCard(BuildContext context, Map<String, dynamic> topic, int index) {
    final c = context.scColors;
    final t = context.scText;
    final unlocked = topic['unlocked'] == true;
    final accessType = topic['accessType']?.toString() ?? 'free';
    final lessons = (topic['lessons'] as List<dynamic>? ?? []).whereType<Map>().toList();
    final key = _topicKey(topic);
    final isExpanded = _expandedTopics[key] ?? (index == 0);
    final completedCount = lessons.where((l) => l['completed'] == true).length;
    final titleText = topic['title']?.toString() ?? 'Chủ đề nấu ăn';
    final descText = topic['description']?.toString() ?? '';
    final curProg = (topic['currentProgress'] as num?)?.toInt() ?? 0;
    final targetProg = (topic['targetProgress'] as num?)?.toInt() ?? 1;

    final badgeBg = accessType == 'vip'
        ? (c.isDark ? c.warning.withValues(alpha: 0.20) : const Color(0xFFFEF3C7))
        : (accessType == 'condition' && !unlocked
            ? (c.isDark ? c.warning.withValues(alpha: 0.16) : const Color(0xFFFFF7ED))
            : c.primarySoft);
    final badgeFg = accessType == 'vip' || (accessType == 'condition' && !unlocked)
        ? (c.isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309))
        : c.primaryDeep;
    final badgeLabel = accessType == 'vip'
        ? 'VIP'
        : (accessType == 'condition' ? 'CÓ ĐIỀU KIỆN' : 'MIỄN PHÍ');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: LiquidGlassBox(
        level: LiquidGlassLevel.standard,
        borderRadius: BorderRadius.circular(20),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              key: Key('topic_toggle_$key'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _expandedTopics[key] = !isExpanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final tight = constraints.maxWidth < 250;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: unlocked
                                ? c.primarySoft
                                : (c.isDark ? c.warning.withValues(alpha: 0.18) : const Color(0xFFFEF3C7)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: SmartCookSvgIcon(
                              unlocked ? _topicIconKey(topic) : 'lock',
                              size: 19,
                              color: unlocked
                                  ? c.primary
                                  : (c.isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  titleText,
                                  style: t.label.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (tight) ...[
                                const SizedBox(height: 4),
                                ScTag(badgeLabel, color: badgeBg, textColor: badgeFg),
                              ],
                            ],
                          ),
                        ),
                        if (!tight) ...[
                          const SizedBox(width: 8),
                          ScTag(badgeLabel, color: badgeBg, textColor: badgeFg),
                        ],
                        const SizedBox(width: 6),
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: RotatedBox(
                            quarterTurns: isExpanded ? 2 : 0,
                            child: SmartCookSvgIcon('chevron-down', size: 16, color: c.textSecondary),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            if (descText.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              _ExpandableDescriptionText(
                text: descText,
                style: t.bodySmall.copyWith(height: 1.4),
                expanded: _expandedDescriptions['topic:$key'] ?? false,
                toggleKey: Key('desc_toggle_topic_$key'),
                onToggle: () => setState(() {
                  _expandedDescriptions['topic:$key'] = !(_expandedDescriptions['topic:$key'] ?? false);
                }),
              ),
            ],
            if (!unlocked && (topic['unlockReason']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: c.isDark ? c.warning.withValues(alpha: 0.14) : const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: c.warning.withValues(alpha: c.isDark ? 0.35 : 0.32),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SmartCookSvgIcon(
                          'lock',
                          size: 14,
                          color: c.isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Điều kiện mở: ${topic['unlockReason']}',
                            style: t.caption.copyWith(
                              color: c.isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (targetProg > 1) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: (curProg / targetProg).clamp(0.0, 1.0),
                                minHeight: 5,
                                backgroundColor: c.warning.withValues(alpha: 0.18),
                                color: c.warning,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$curProg/$targetProg',
                            style: t.caption.copyWith(
                              fontWeight: FontWeight.w700,
                              color: c.isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (lessons.isNotEmpty) ...[
              const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _expandedTopics[key] = !isExpanded),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: c.surfaceSecondary.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SmartCookSvgIcon('recipe', size: 14, color: c.primary),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${lessons.length} bài học • Hoàn thành $completedCount/${lessons.length}',
                              style: t.caption.copyWith(fontWeight: FontWeight.w700, color: c.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isExpanded ? 'Thu gọn bài học' : 'Xem bài học',
                            style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: 4),
                          RotatedBox(
                            quarterTurns: isExpanded ? 2 : 0,
                            child: SmartCookSvgIcon('chevron-down', size: 13, color: c.primary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (isExpanded && lessons.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (int i = 0; i < lessons.length; i++)
                _buildLessonCard(
                  context,
                  lessons[i],
                  topicUnlocked: unlocked,
                  isLast: i == lessons.length - 1,
                ),
            ] else if (isExpanded && lessons.isEmpty) ...[
              const SizedBox(height: 8),
              Text(
                unlocked
                    ? 'Chủ đề thực hành nâng cao qua công thức trong thư viện SmartCook.'
                    : 'Hoàn thành điều kiện mở khóa hoặc kích hoạt gói VIP để truy cập toàn bộ chuyên đề.',
                style: t.caption,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLessonCard(
    BuildContext context,
    Map<dynamic, dynamic> rawL, {
    required bool topicUnlocked,
    required bool isLast,
  }) {
    final c = context.scColors;
    final t = context.scText;
    final lessonId = rawL['id']?.toString() ?? '';
    final lessonTitle = rawL['title']?.toString() ?? 'Bài học nấu ăn';
    final lessonSummary = rawL['summary']?.toString() ?? '';
    final rewardExp = (rawL['rewardExp'] as num?)?.toInt() ?? 35;
    final durationMins = (rawL['durationMinutes'] as num?)?.toInt();
    final completed = rawL['completed'] == true;

    final linkedId = rawL['linkedRecipeId']?.toString();
    final linkedName = rawL['linkedRecipeName']?.toString();
    final rawOwnImg = rawL['imageUrl']?.toString();
    final rawOwnThumb = rawL['thumbnailUrl']?.toString();
    final rawOwnStatus = rawL['verificationStatus']?.toString();
    final rawOwnType = rawL['imageType']?.toString();
    final rawLinkedImg = rawL['linkedRecipeImageUrl']?.toString();
    final rawLinkedThumb = rawL['linkedRecipeThumbnailUrl']?.toString();
    String? resolveLinked(String? u) {
      if (u == null || u.trim().isEmpty) return null;
      final trimmed = u.trim();
      if (trimmed.startsWith('/api/') && widget.state.api.isConfigured) {
        return '${widget.state.api.baseUrl}$trimmed';
      }
      return trimmed;
    }

    Recipe? matchedLinked;
    if (linkedId != null && linkedId.isNotEmpty) {
      for (final r in widget.state.recipes) {
        if (r.id == linkedId) {
          matchedLinked = r;
          break;
        }
      }
    }
    final effectiveStatus =
        rawOwnStatus ?? rawL['linkedRecipeVerificationStatus']?.toString() ?? matchedLinked?.verificationStatus;
    final effectiveImageType =
        rawOwnType ?? rawL['linkedRecipeImageType']?.toString() ?? matchedLinked?.imageType;
    final isSafeVerifiedImg =
        effectiveStatus != 'BROKEN' && effectiveStatus != 'REJECTED' && effectiveStatus != 'EXPIRED';
    final effectiveThumb = isSafeVerifiedImg
        ? (resolveLinked(rawOwnThumb ?? rawOwnImg ?? rawLinkedThumb ?? rawLinkedImg) ??
            matchedLinked?.displayThumbnailUrl)
        : null;
    final effectiveImg = isSafeVerifiedImg
        ? (resolveLinked(rawOwnImg ?? rawLinkedImg) ?? matchedLinked?.imageUrl)
        : null;

    final Widget statusControl;
    if (completed) {
      statusControl = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: c.isDark ? c.success.withValues(alpha: 0.18) : const Color(0xFFE6F6EE),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: c.success.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Hoàn thành',
              style: t.caption.copyWith(
                color: c.success,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 4),
            SmartCookSvgIcon('check', size: 13, color: c.success),
          ],
        ),
      );
    } else if (topicUnlocked) {
      statusControl = OutlinedButton(
        onPressed: _actionBusy ? null : () => _completeLesson(lessonId),
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          side: BorderSide(color: c.primary.withValues(alpha: 0.45)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        ),
        child: Text(
          'Hoàn thành',
          style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
        ),
      );
    } else {
      statusControl = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: c.surfaceSecondary,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartCookSvgIcon('lock', size: 12, color: c.textSecondary),
            const SizedBox(width: 4),
            Text('Đang khóa', style: t.caption.copyWith(fontSize: 11)),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final compactLesson = constraints.maxWidth < 250;
        const double thumbSize = 64.0;
        const double thumbRadius = 14.0;
        final Widget thumbWidget = (effectiveImg != null && effectiveImg.isNotEmpty)
            ? SmartCookFoodImage(
                imagePath: effectiveImg,
                thumbnailPath: effectiveThumb,
                imageType: effectiveImageType,
                verificationStatus: effectiveStatus,
                title: linkedName ?? lessonTitle,
                width: thumbSize,
                height: thumbSize,
                borderRadius: thumbRadius,
                fit: BoxFit.cover,
                compact: true,
              )
            : Tooltip(
                message: 'Chưa có hình ảnh xác thực',
                child: Container(
                  width: thumbSize,
                  height: thumbSize,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: completed
                          ? [
                              c.success.withValues(alpha: c.isDark ? 0.24 : 0.16),
                              c.surfaceSecondary,
                            ]
                          : [
                              topicUnlocked ? c.primarySoft : c.surfaceSecondary,
                              c.surfaceSecondary,
                            ],
                    ),
                    borderRadius: BorderRadius.circular(thumbRadius),
                    border: Border.all(
                      color: completed ? c.success.withValues(alpha: 0.35) : c.divider,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SmartCookSvgIcon(
                        completed ? 'check' : 'recipe',
                        size: 20,
                        color: completed ? c.success : (topicUnlocked ? c.primary : c.textSecondary),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Chưa có ảnh',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );

        return LiquidGlassBox(
          level: LiquidGlassLevel.subtle,
          useBackdropFilter: false,
          margin: EdgeInsets.only(bottom: isLast ? 0 : 8),
          padding: const EdgeInsets.all(11),
          borderRadius: BorderRadius.circular(16),
          tintColor: completed
              ? (c.isDark ? c.success.withValues(alpha: 0.20) : const Color(0xFFECFBF3))
              : null,
          borderColor: completed ? c.success.withValues(alpha: 0.36) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  thumbWidget,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        lessonTitle,
                        style: t.bodySmall.copyWith(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                  ),
                  if (!compactLesson) ...[
                    const SizedBox(width: 8),
                    statusControl,
                  ],
                ],
              ),
              Padding(
                padding: EdgeInsets.only(
                  top: 6,
                  left: compactLesson ? 0 : 76,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (lessonSummary.trim().isNotEmpty) ...[
                      _ExpandableDescriptionText(
                        text: lessonSummary,
                        style: t.caption.copyWith(height: 1.38),
                        expanded: _expandedDescriptions['lesson:$lessonId'] ?? false,
                        toggleKey: Key('desc_toggle_lesson_$lessonId'),
                        onToggle: () => setState(() {
                          _expandedDescriptions['lesson:$lessonId'] =
                              !(_expandedDescriptions['lesson:$lessonId'] ?? false);
                        }),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ScTag(
                          '+$rewardExp EXP',
                          color: c.primarySoft,
                          textColor: c.primaryDeep,
                        ),
                        if (durationMins != null && durationMins > 0)
                          Text(
                            '⏱️ $durationMins phút',
                            style: t.caption.copyWith(fontSize: 11),
                          ),
                        if (compactLesson) statusControl,
                      ],
                    ),
                    if (matchedLinked != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: OutlinedButton(
                          onPressed: () => Navigator.push(
                            context,
                            smartCookPageRoute(
                              context,
                              RecipeDetailScreen(state: widget.state, recipe: matchedLinked!),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SmartCookSvgIcon('recipe', size: 13),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Món thực hành: ${matchedLinked.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MemberStatData {
  const _MemberStatData({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final String icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
}

class _MemberStatTile extends StatelessWidget {
  const _MemberStatTile({required this.data, this.compact = false});
  final _MemberStatData data;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Row(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: c.isDark ? data.iconColor.withValues(alpha: 0.20) : data.iconBg,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: SmartCookSvgIcon(data.icon, size: 15, color: data.iconColor),
          ),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                data.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: t.caption.copyWith(fontSize: 10.5, height: 1.2),
              ),
              const SizedBox(height: 1),
              Text(
                data.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.label.copyWith(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Hiển thị mô tả rút gọn tối đa 2 dòng khi vượt quá độ dài và cho phép mở rộng/thu gọn tại chỗ.
class _ExpandableDescriptionText extends StatelessWidget {
  const _ExpandableDescriptionText({
    required this.text,
    required this.style,
    required this.expanded,
    required this.onToggle,
    this.toggleKey,
  });

  final String text;
  final TextStyle style;
  final bool expanded;
  final VoidCallback onToggle;
  final Key? toggleKey;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : 320.0;
        final tp = TextPainter(
          text: TextSpan(text: text, style: style),
          maxLines: 2,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: maxWidth);
        final exceedsTwoLines = tp.didExceedMaxLines;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text,
              maxLines: expanded ? null : 2,
              overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
              style: style,
            ),
            if (exceedsTwoLines || expanded)
              InkWell(
                key: toggleKey,
                onTap: onToggle,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          expanded ? 'Thu gọn' : 'Xem thêm',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.caption.copyWith(
                            color: c.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      RotatedBox(
                        quarterTurns: expanded ? 2 : 0,
                        child: SmartCookSvgIcon('chevron-down', size: 12, color: c.primary),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LearningQuizSheet extends StatefulWidget {
  const _LearningQuizSheet({
    required this.state,
    required this.questions,
    required this.isServerQuiz,
  });

  final AppState state;
  final List<Map<String, dynamic>> questions;
  final bool isServerQuiz;

  @override
  State<_LearningQuizSheet> createState() => _LearningQuizSheetState();
}

class _LearningQuizSheetState extends State<_LearningQuizSheet> {
  final Map<String, int> _selected = {};
  bool _submitting = false;
  String? _feedback;

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      String msg;
      if (widget.isServerQuiz) {
        msg = await widget.state.submitKitchenQuizScore(100, answers: _selected);
      } else {
        int correct = 0;
        for (final q in widget.questions) {
          final qId = q['id']?.toString() ?? '';
          if (_selected[qId] == q['correctIndex']) correct++;
        }
        final score = ((correct / widget.questions.length) * 100).round();
        msg = await widget.state.submitKitchenQuizScore(score);
      }
      if (mounted) setState(() => _feedback = msg);
    } catch (e) {
      if (mounted) setState(() => _feedback = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return LiquidGlassBox(
      level: LiquidGlassLevel.modal,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bài kiểm tra kiến thức nhà bếp', style: t.h3),
            const SizedBox(height: 12),
            for (final q in widget.questions) ...[
              Text(q['question']?.toString() ?? '', style: t.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
              RadioGroup<int>(
                groupValue: _selected[q['id']?.toString() ?? ''],
                onChanged: (v) {
                  if (_feedback == null && v != null) {
                    setState(() => _selected[q['id']?.toString() ?? ''] = v);
                  }
                },
                child: Column(
                  children: [
                    for (final opt in (q['options'] as List<dynamic>? ?? []).asMap().entries)
                      RadioListTile<int>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: opt.key,
                        title: Text(opt.value.toString(), style: t.bodySmall),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_feedback != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(_feedback!, style: t.bodyMedium.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w700)),
              )
            else
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: (_selected.length == widget.questions.length && !_submitting) ? _submit : null,
                  child: Text(_submitting ? 'Đang chấm điểm...' : 'Nộp bài kiểm tra'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
