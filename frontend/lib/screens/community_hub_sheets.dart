import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../services/engagement_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';

/// Hộp thoại chọn lý do & gửi báo cáo nội dung vi phạm.
Future<void> showReportContentDialog(
  BuildContext context, {
  required EngagementApi engagement,
  required String targetType,
  required String targetId,
}) async {
  const reasons = [
    'Nội dung sai sự thật về an toàn thực phẩm',
    'Quảng cáo / Spam không liên quan',
    'Ngôn từ thiếu chuẩn mực / Quấy rối',
    'Hình ảnh không phù hợp',
  ];
  String selected = reasons.first;
  final customCtrl = TextEditingController();

  final submitted = await SmartCookDialog.show<String>(
    context: context,
    icon: 'close',
    title: 'Báo cáo nội dung vi phạm',
    content: StatefulBuilder(
      builder: (ctx, setDlg) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RadioGroup<String>(
            groupValue: selected,
            onChanged: (v) {
              if (v != null) {
                setDlg(() => selected = v);
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: reasons
                  .map(
                    (r) => RadioListTile<String>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(r, style: ctx.scText.bodySmall),
                      value: r,
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 8),
          SmartCookTextField(
            controller: customCtrl,
            label: 'Ghi chú thêm (không bắt buộc)',
            maxLines: 2,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
      ElevatedButton(
        onPressed: () {
          final extra = customCtrl.text.trim();
          Navigator.pop(context, extra.isEmpty ? selected : '$selected: $extra');
        },
        child: const Text('Gửi báo cáo'),
      ),
    ],
  );
  customCtrl.dispose();
  if (submitted == null || !context.mounted) return;
  try {
    final msg = await engagement.reportContent(
      targetType: targetType,
      targetId: targetId,
      reason: submitted,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
    );
  }
}

/// Màn hình Thử thách nấu ăn & Huy hiệu đạt được (Chức năng 9.31 - 9.33).
class ChallengesAndBadgesScreen extends StatefulWidget {
  const ChallengesAndBadgesScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ChallengesAndBadgesScreen> createState() => _ChallengesAndBadgesScreenState();
}

class _ChallengesAndBadgesScreenState extends State<ChallengesAndBadgesScreen> {
  late final EngagementApi _api = EngagementApi(widget.state.api);
  List<CookingChallenge> _challenges = [];
  List<EarnedBadge> _badges = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([_api.listChallenges(), _api.listBadges()]);
      if (!mounted) return;
      final chList = results[0] as List<CookingChallenge>;
      final badgeList = results[1] as List<EarnedBadge>;
      await widget.state.syncEngagementProgress(
        badgesCount: badgeList.length,
        completedChallenges: chList.where((c) => c.completed).length,
      );
      if (!mounted) return;
      setState(() {
        _challenges = chList;
        _badges = badgeList;
      });
    } catch (_) {
      if (!mounted) return;
      _showHubLoadError(context, _load);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _join(CookingChallenge ch) async {
    final msg = await _api.joinChallenge(ch.id);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _logOne(CookingChallenge ch) async {
    final beforeDone = _challenges.where((e) => e.completed).length;
    final msg = await _api.logChallengeProgress(ch.id);
    await _load();
    final afterDone = _challenges.where((e) => e.completed).length;
    await widget.state.syncEngagementProgress(
      badgesCount: _badges.length,
      completedChallenges: afterDone,
      completedNewChallenge: afterDone > beforeDone,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return DecorativeScaffold(
      appBar: AppBar(
        title: const Text('Thử thách & Huy hiệu'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const SmartCookSvgIcon('back')),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
              children: [
                Text('Huy hiệu của tôi (${_badges.length})', style: t.h3),
                const SizedBox(height: 10),
                if (_badges.isEmpty)
                  SmartCookCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'Hoàn thành thử thách nấu ăn bên dưới để mở khóa huy hiệu đầu tiên của bạn!',
                      style: t.bodySmall,
                    ),
                  )
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _badges
                        .map(
                          (b) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: c.primarySoft,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: c.primary.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SmartCookSvgIcon('badge-check', size: 18, color: c.primary),
                                const SizedBox(width: 6),
                                Text(b.name, style: t.label.copyWith(color: c.primaryDeep)),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                const SizedBox(height: 22),
                Text('Thử thách cộng đồng', style: t.h3),
                const SizedBox(height: 10),
                ..._challenges.map((ch) {
                  final ratio = ch.targetCount > 0 ? (ch.progress / ch.targetCount).clamp(0.0, 1.0) : 0.0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SmartCookCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SmartCookSvgIcon('flame', size: 20, color: c.accent),
                              const SizedBox(width: 8),
                              Expanded(child: Text(ch.title, style: t.h3.copyWith(fontSize: 15.5))),
                              ScTag('${ch.participantsCount} tham gia'),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(ch.description, style: t.bodySmall),
                          const SizedBox(height: 8),
                          Text(
                            'Phần thưởng: Huy hiệu "${ch.badgeName}" • ${ch.progress}/${ch.targetCount} món',
                            style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 7,
                              backgroundColor: c.surfaceSecondary,
                              color: ch.completed ? c.success : c.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (!ch.joined)
                            SmartCookButton(
                              label: 'Tham gia thử thách',
                              icon: 'plus',
                              height: 40,
                              onPressed: () => _join(ch),
                            )
                          else if (!ch.completed)
                            SmartCookButton(
                              label: 'Ghi nhận đã nấu +1 món',
                              icon: 'check',
                              height: 40,
                              onPressed: () => _logOne(ch),
                            )
                          else
                            Row(
                              children: [
                                SmartCookSvgIcon('badge-check', size: 18, color: c.success),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Đã hoàn thành & nhận huy hiệu!',
                                    style: t.label.copyWith(color: c.success),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}

/// Màn hình Nhật ký bếp cá nhân (Chức năng 9.30).
class KitchenDiaryScreen extends StatefulWidget {
  const KitchenDiaryScreen({super.key, required this.state});
  final AppState state;

  @override
  State<KitchenDiaryScreen> createState() => _KitchenDiaryScreenState();
}

class _KitchenDiaryScreenState extends State<KitchenDiaryScreen> {
  late final EngagementApi _api = EngagementApi(widget.state.api);
  List<KitchenDiaryEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _api.listDiary();
      if (!mounted) return;
      setState(() => _entries = list);
    } catch (_) {
      if (!mounted) return;
      _showHubLoadError(context, _load);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAddDialog() async {
    final dishCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    int rating = 5;
    final ok = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'edit',
      title: 'Ghi nhật ký vào bếp',
      content: StatefulBuilder(
        builder: (ctx, setDlg) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartCookTextField(controller: dishCtrl, label: 'Tên món đã nấu *'),
            const SizedBox(height: 10),
            SmartCookTextField(controller: noteCtrl, label: 'Cảm nhận / Kinh nghiệm rút ra', maxLines: 3),
            const SizedBox(height: 10),
            Row(
              children: [
                Text('Đánh giá: ', style: ctx.scText.label),
                ...List.generate(
                  5,
                  (i) => IconButton(
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    padding: EdgeInsets.zero,
                    onPressed: () => setDlg(() => rating = i + 1),
                    icon: SmartCookSvgIcon(
                      'star',
                      size: 20,
                      color: (i + 1) <= rating ? ctx.scColors.accent : ctx.scColors.divider,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Lưu nhật ký')),
      ],
    );
    final dish = dishCtrl.text.trim();
    final note = noteCtrl.text.trim();
    dishCtrl.dispose();
    noteCtrl.dispose();
    if (ok == true && dish.length >= 2) {
      await _api.addDiaryEntry(dish, note, rating: rating);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return DecorativeScaffold(
      appBar: AppBar(
        title: const Text('Nhật ký bếp cá nhân'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const SmartCookSvgIcon('back')),
        actions: [
          IconButton(
            tooltip: 'Thêm ghi chép nấu ăn',
            onPressed: _openAddDialog,
            icon: const SmartCookSvgIcon('plus'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _entries.isEmpty
              ? SmartCookEmptyState(
                  title: 'Nhật ký bếp đang trống',
                  description: 'Ghi lại những món bạn đã nấu, cảm nhận hương vị và mẹo nhỏ cho lần sau.',
                  icon: 'recipe',
                  actionLabel: 'Ghi món đầu tiên',
                  onAction: _openAddDialog,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
                  itemCount: _entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final item = _entries[i];
                    return SmartCookCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: c.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(child: SmartCookSvgIcon('chef-hat', size: 20, color: c.primary)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.dishName, style: t.h3.copyWith(fontSize: 15)),
                                const SizedBox(height: 2),
                                Text('${item.cookedDate} • ${item.rating} sao', style: t.caption.copyWith(color: c.primary)),
                                if (item.note.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Text(item.note, style: t.bodySmall),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () async {
                              await _api.deleteDiaryEntry(item.id);
                              await _load();
                            },
                            icon: SmartCookSvgIcon('trash', size: 16, color: c.textSecondary),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

/// Màn hình Hoạt động Nấu cùng nhau & Album thành phẩm chung (Chức năng 9.37 - 9.39).
class CookTogetherScreen extends StatefulWidget {
  const CookTogetherScreen({super.key, required this.state});
  final AppState state;

  @override
  State<CookTogetherScreen> createState() => _CookTogetherScreenState();
}

class _CookTogetherScreenState extends State<CookTogetherScreen> {
  late final EngagementApi _api = EngagementApi(widget.state.api);
  List<CookTogetherEvent> _events = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _api.listCookTogether();
      if (!mounted) return;
      setState(() => _events = list);
    } catch (_) {
      if (!mounted) return;
      _showHubLoadError(context, _load);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createEvent() async {
    final titleCtrl = TextEditingController();
    final dishCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'community',
      title: 'Tạo hoạt động "Nấu cùng nhau"',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SmartCookTextField(controller: titleCtrl, label: 'Tiêu đề buổi nấu *'),
          const SizedBox(height: 10),
          SmartCookTextField(controller: dishCtrl, label: 'Món ăn nấu chung *'),
          const SizedBox(height: 10),
          SmartCookTextField(controller: descCtrl, label: 'Mô tả ngắn', maxLines: 2),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Tạo phòng')),
      ],
    );
    final t = titleCtrl.text.trim();
    final d = dishCtrl.text.trim();
    final desc = descCtrl.text.trim();
    titleCtrl.dispose();
    dishCtrl.dispose();
    descCtrl.dispose();
    if (ok == true && t.length >= 3 && d.length >= 2) {
      await _api.createCookTogether(t, d, desc);
      await _load();
    }
  }

  Future<void> _joinAndSubmit(CookTogetherEvent ev) async {
    final noteCtrl = TextEditingController();
    XFile? picked;
    final picker = ImagePicker();
    final ok = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'camera',
      title: 'Tham gia: ${ev.dishName}',
      content: StatefulBuilder(
        builder: (ctx, setDlg) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartCookTextField(controller: noteCtrl, label: 'Cảm nhận thành phẩm', maxLines: 2),
            const SizedBox(height: 10),
            SmartCookButton(
              label: picked == null ? 'Chọn ảnh thành phẩm' : 'Đã chọn 1 ảnh',
              icon: 'image',
              secondary: true,
              height: 40,
              onPressed: () async {
                final f = await picker.pickImage(source: ImageSource.gallery);
                if (f != null) setDlg(() => picked = f);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Gửi & Tham gia')),
      ],
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (ok == true) {
      final msg = await _api.joinCookTogether(ev.id, note: note, imageFile: picked);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return DecorativeScaffold(
      appBar: AppBar(
        title: const Text('Nấu cùng nhau'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const SmartCookSvgIcon('back')),
        actions: [
          IconButton(tooltip: 'Tạo hoạt động mới', onPressed: _createEvent, icon: const SmartCookSvgIcon('plus')),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
              itemCount: _events.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final ev = _events[i];
                return SmartCookCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(ev.title, style: t.h3.copyWith(fontSize: 15.5))),
                          ScTag('${ev.participantsCount} thành phẩm'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('Món chung: ${ev.dishName} • Chủ trì: ${ev.hostName}', style: t.caption.copyWith(color: c.primary)),
                      if (ev.description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(ev.description, style: t.bodySmall),
                      ],
                      if (ev.album.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text('Album thành phẩm (${ev.album.length})', style: t.label),
                        const SizedBox(height: 6),
                        ...ev.album.take(4).map(
                              (a) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    if (a.imageUrl != null && a.imageUrl!.isNotEmpty) ...[
                                      SmartCookFoodImage(
                                        imagePath: a.imageUrl!,
                                        title: ev.dishName,
                                        width: 44,
                                        height: 44,
                                        borderRadius: 8,
                                        compact: true,
                                      ),
                                      const SizedBox(width: 8),
                                    ] else ...[
                                      SmartCookAvatar(name: a.userName, size: 32, radius: 10),
                                      const SizedBox(width: 8),
                                    ],
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(a.userName, style: t.label.copyWith(fontSize: 12.5)),
                                          Text(a.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.caption),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ],
                      const SizedBox(height: 10),
                      SmartCookButton(
                        label: ev.joined ? 'Nộp ảnh thành phẩm vào Album' : 'Tham gia nấu cùng nhau',
                        icon: 'camera',
                        height: 40,
                        onPressed: () => _joinAndSubmit(ev),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

/// Màn hình Bộ sưu tập công thức công khai từ cộng đồng (Chức năng 9.36).
class PublicCollectionsScreen extends StatefulWidget {
  const PublicCollectionsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<PublicCollectionsScreen> createState() => _PublicCollectionsScreenState();
}

class _PublicCollectionsScreenState extends State<PublicCollectionsScreen> {
  late final EngagementApi _api = EngagementApi(widget.state.api);
  List<PublicCollectionInfo> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _api.listPublicCollections();
      if (!mounted) return;
      setState(() => _items = list);
    } catch (_) {
      if (!mounted) return;
      _showHubLoadError(context, _load);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'bookmark',
      title: 'Tạo bộ sưu tập công khai',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SmartCookTextField(controller: nameCtrl, label: 'Tên bộ sưu tập *'),
          const SizedBox(height: 10),
          SmartCookTextField(controller: descCtrl, label: 'Mô tả', maxLines: 2),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Tạo công khai')),
      ],
    );
    final name = nameCtrl.text.trim();
    final desc = descCtrl.text.trim();
    nameCtrl.dispose();
    descCtrl.dispose();
    if (ok == true && name.length >= 2) {
      await _api.createPublicCollection(name, desc);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã tạo bộ sưu tập công khai "$name".')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return DecorativeScaffold(
      appBar: AppBar(
        title: const Text('Bộ sưu tập công khai'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const SmartCookSvgIcon('back')),
        actions: [
          IconButton(tooltip: 'Tạo bộ sưu tập công khai', onPressed: _create, icon: const SmartCookSvgIcon('plus')),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
              itemCount: _items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final col = _items[i];
                return SmartCookCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SmartCookSvgIcon('globe', size: 16, color: c.primary),
                          const SizedBox(width: 6),
                          Expanded(child: Text(col.name, style: t.h3.copyWith(fontSize: 15))),
                          ScTag('${col.recipeIds.length} món'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('Chia sẻ bởi: ${col.authorName}', style: t.caption.copyWith(color: c.primary)),
                      if (col.description.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(col.description, style: t.bodySmall),
                      ],
                    ],
                  ),
                );
              },
            ),
    );
  }
}

/// Màn hình Quản lý người dùng đã chặn & Cài đặt thông báo (Mục 10 & 11).
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key, required this.state});
  final AppState state;

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late final EngagementApi _api = EngagementApi(widget.state.api);
  List<BlockedUserInfo> _users = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _api.listBlockedUsers();
      if (!mounted) return;
      setState(() => _users = list);
    } catch (_) {
      if (!mounted) return;
      _showHubLoadError(context, _load);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return DecorativeScaffold(
      appBar: AppBar(
        title: const Text('Người dùng đã chặn'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const SmartCookSvgIcon('back')),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _users.isEmpty
              ? const SmartCookEmptyState(
                  title: 'Danh sách chặn trống',
                  description: 'Bạn chưa chặn người dùng nào. Khi chặn, bài viết của họ sẽ bị ẩn khỏi bảng tin.',
                  icon: 'shield',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
                  itemCount: _users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final u = _users[i];
                    return SmartCookCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          SmartCookAvatar(name: u.fullName, imagePath: u.avatarUrl, size: 40, radius: 14),
                          const SizedBox(width: 12),
                          Expanded(child: Text(u.fullName, style: t.label)),
                          TextButton(
                            onPressed: () async {
                              await _api.unblockUser(u.userId);
                              await _load();
                            },
                            child: const Text('Bỏ chặn'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  late final EngagementApi _api = EngagementApi(widget.state.api);
  Map<String, bool> _settings = {};
  bool _loading = true;

  static const _labels = [
    ('reaction', 'Có người thả cảm xúc bài viết'),
    ('comment', 'Có người bình luận bài viết'),
    ('reply', 'Có người trả lời bình luận'),
    ('share', 'Có người chia sẻ bài viết'),
    ('follow', 'Có người theo dõi mới'),
    ('challenge', 'Có người tham gia thử thách'),
    ('expiry', 'Cảnh báo nguyên liệu sắp hết hạn'),
    ('meal_plan', 'Nhắc lịch thực đơn & nấu ăn'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await _api.getNotificationSettings();
      if (!mounted) return;
      setState(() => _settings = s);
    } catch (_) {
      if (!mounted) return;
      _showHubLoadError(context, _load);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle(String key, bool val) async {
    setState(() => _settings[key] = val);
    await _api.saveNotificationSettings({key: val});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return DecorativeScaffold(
      appBar: AppBar(
        title: const Text('Quản lý thông báo'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const SmartCookSvgIcon('back')),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
              children: [
                Text('Chọn loại thông báo bạn muốn nhận', style: t.bodySmall),
                const SizedBox(height: 12),
                SmartCookCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      children: _labels
                          .map(
                            (item) => SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(item.$2, style: t.label),
                              value: _settings[item.$1] ?? true,
                              activeThumbColor: c.primary,
                              onChanged: (v) => _toggle(item.$1, v),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Màn hình Quản lý bài viết cá nhân, bình luận cá nhân, bài đã ẩn & người đã chặn (Mục 11).
class PersonalSafetyModerationScreen extends StatefulWidget {
  const PersonalSafetyModerationScreen({super.key, required this.state});
  final AppState state;

  @override
  State<PersonalSafetyModerationScreen> createState() => _PersonalSafetyModerationScreenState();
}

class _PersonalSafetyModerationScreenState extends State<PersonalSafetyModerationScreen> {
  late final EngagementApi _api = EngagementApi(widget.state.api);
  List<MyCommentEntry> _comments = [];
  List<Map<String, dynamic>> _hiddenPosts = [];
  List<BlockedUserInfo> _blocked = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        _api.getMyComments(),
        _api.listHiddenPosts(),
        _api.listBlockedUsers(),
      ]);
      if (!mounted) return;
      setState(() {
        _comments = res[0] as List<MyCommentEntry>;
        _hiddenPosts = res[1] as List<Map<String, dynamic>>;
        _blocked = res[2] as List<BlockedUserInfo>;
      });
    } catch (_) {
      if (!mounted) return;
      _showHubLoadError(context, _load);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final myPosts = widget.state.posts.where((p) => p.isOwner).toList();

    return DefaultTabController(
      length: 3,
      child: DecorativeScaffold(
        appBar: AppBar(
          title: const Text('Bài viết, Bình luận & Chặn'),
          leading: IconButton(onPressed: () => Navigator.pop(context), icon: const SmartCookSvgIcon('back')),
        ),
        body: Column(
          children: [
            TabBar(
              labelColor: c.primary,
              unselectedLabelColor: c.textSecondary,
              tabs: [
                Tab(text: 'Bài viết (${myPosts.length})'),
                Tab(text: 'Bình luận (${_comments.length})'),
                Tab(text: 'Ẩn/Chặn (${_hiddenPosts.length + _blocked.length})'),
              ],
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        myPosts.isEmpty
                            ? const SmartCookEmptyState(
                                title: 'Bạn chưa đăng bài viết nào',
                                description: 'Các bài viết của bạn sẽ hiển thị ở đây để chỉnh quyền riêng tư hoặc xóa.',
                                icon: 'community',
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: myPosts.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final p = myPosts[i];
                                  return SmartCookCard(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            ScTag(p.privacy),
                                            const Spacer(),
                                            TextButton(
                                              onPressed: () async {
                                                await widget.state.updatePost(
                                                  p,
                                                  privacy: p.isPrivate ? 'Công khai' : 'Chỉ mình tôi',
                                                );
                                                if (mounted) setState(() {});
                                              },
                                              child: Text(p.isPrivate ? 'Công khai' : 'Ẩn riêng tư'),
                                            ),
                                            IconButton(
                                              onPressed: () async {
                                                await widget.state.deletePost(p);
                                                if (mounted) setState(() {});
                                              },
                                              icon: SmartCookSvgIcon('trash', size: 17, color: c.error),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(p.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                                      ],
                                    ),
                                  );
                                },
                              ),
                        _comments.isEmpty
                            ? const SmartCookEmptyState(
                                title: 'Chưa có bình luận cá nhân',
                                description: 'Các bình luận bạn đã gửi trên cộng đồng sẽ được liệt kê tại đây.',
                                icon: 'comment',
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: _comments.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final cm = _comments[i];
                                  return SmartCookCard(
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(cm.postTitle, style: t.caption.copyWith(color: c.primary)),
                                              const SizedBox(height: 4),
                                              Text(cm.content, style: t.bodySmall),
                                            ],
                                          ),
                                        ),
                                        if (cm.postId != null)
                                          IconButton(
                                            onPressed: () async {
                                              await _api.deleteComment(cm.postId!, cm.id);
                                              await _load();
                                            },
                                            icon: SmartCookSvgIcon('trash', size: 17, color: c.error),
                                          ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                        ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text('Người dùng đã chặn (${_blocked.length})', style: t.h3),
                            const SizedBox(height: 8),
                            if (_blocked.isEmpty)
                              Text('Chưa chặn người dùng nào.', style: t.bodySmall)
                            else
                              ..._blocked.map(
                                (u) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: SmartCookCard(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    child: Row(
                                      children: [
                                        Expanded(child: Text(u.fullName, style: t.label)),
                                        TextButton(
                                          onPressed: () async {
                                            await _api.unblockUser(u.userId);
                                            await _load();
                                          },
                                          child: const Text('Bỏ chặn'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 18),
                            Text('Bài viết đã ẩn (${_hiddenPosts.length})', style: t.h3),
                            const SizedBox(height: 8),
                            if (_hiddenPosts.isEmpty)
                              Text('Chưa ẩn bài viết nào.', style: t.bodySmall)
                            else
                              ..._hiddenPosts.map(
                                (h) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: SmartCookCard(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            h['text']?.toString() ?? h['title']?.toString() ?? 'Bài viết đã ẩn',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.bodySmall,
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: () async {
                                            await _api.unhidePost(h['postId'].toString());
                                            await _load();
                                          },
                                          child: const Text('Hiện lại'),
                                        ),
                                      ],
                                    ),
                                  ),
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
    );
  }
}

void _showHubLoadError(BuildContext context, VoidCallback onRetry) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Text('Không kết nối được máy chủ. Kiểm tra cáp USB và Backend rồi thử lại.'),
        action: SnackBarAction(label: 'Thử lại', onPressed: onRetry),
      ),
    );
}
