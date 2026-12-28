import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/dietary_matcher.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import 'family_group_screen.dart';

/// Màn hình Cá nhân hóa & Hồ sơ gia đình (Mục 3: Chức năng 4, 5, 6, 7, 8, 9, 10, 11).
class FamilyPersonalizationScreen extends StatefulWidget {
  const FamilyPersonalizationScreen({
    super.key,
    required this.state,
    this.initialTabIndex = 0,
  });

  final AppState state;
  final int initialTabIndex;

  @override
  State<FamilyPersonalizationScreen> createState() => _FamilyPersonalizationScreenState();
}

class _FamilyPersonalizationScreenState extends State<FamilyPersonalizationScreen> {
  late Set<String> _likes;
  late Set<String> _diets;
  late Set<String> _allergies;
  late Set<String> _dislikes;
  late bool _autoApplyFamilyFilter;
  bool _savingPrefs = false;

  final _customLikeCtrl = TextEditingController();
  final _customAllergyCtrl = TextEditingController();
  final _customDislikeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _syncPrefsFromState();
    widget.state.addListener(_onStateChange);
    if (widget.state.api.isConfigured) {
      widget.state.refreshPersonalization().then((_) {
        if (mounted) {
          setState(_syncPrefsFromState);
        }
      });
    }
  }

  void _syncPrefsFromState() {
    final p = widget.state.dietaryPreferences;
    _likes = Set<String>.from(p.likes);
    _diets = Set<String>.from(p.diets);
    _allergies = Set<String>.from(p.allergies);
    _dislikes = Set<String>.from(p.dislikes);
    _autoApplyFamilyFilter = p.autoApplyFamilyFilter;
  }

  void _onStateChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChange);
    _customLikeCtrl.dispose();
    _customAllergyCtrl.dispose();
    _customDislikeCtrl.dispose();
    super.dispose();
  }

  void _addCustomTag(TextEditingController ctrl, Set<String> targetSet) {
    final text = ctrl.text.trim();
    if (text.isEmpty) return;
    final norm = DietaryMatcher.normalize(text);
    final exists = targetSet.any((e) => DietaryMatcher.normalize(e) == norm);
    if (!exists) {
      setState(() => targetSet.add(text));
    }
    ctrl.clear();
  }

  void _toggleTag(Set<String> targetSet, String value) {
    final norm = DietaryMatcher.normalize(value);
    final existing = targetSet.where((e) => DietaryMatcher.normalize(e) == norm).toList();
    setState(() {
      if (existing.isNotEmpty) {
        targetSet.removeAll(existing);
      } else {
        targetSet.add(value);
      }
    });
  }

  bool _hasTag(Set<String> targetSet, String value) {
    final norm = DietaryMatcher.normalize(value);
    return targetSet.any((e) => DietaryMatcher.normalize(e) == norm);
  }

  Future<void> _savePreferences() async {
    if (_savingPrefs) return;
    setState(() => _savingPrefs = true);
    try {
      final msg = await widget.state.saveDietaryPreferences(
        likes: _likes.toList(),
        diets: _diets.toList(),
        allergies: _allergies.toList(),
        dislikes: _dislikes.toList(),
        autoApplyFamilyFilter: _autoApplyFamilyFilter,
      );
      if (!mounted) return;
      setState(() => _savingPrefs = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingPrefs = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openMemberEditor({FamilyMemberProfile? editing}) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await SmartCookBottomSheet.show<String>(
      context: context,
      builder: (_) => _FamilyMemberEditorSheet(
        state: widget.state,
        editing: editing,
      ),
    );
    if (message != null && mounted) {
      setState(() {});
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _confirmDeleteMember(FamilyMemberProfile member) async {
    final c = context.scColors;
    final confirmed = await SmartCookDialog.show<bool>(
      context: context,
      icon: 'trash',
      title: 'Xóa hồ sơ thành viên?',
      content: Text('Bạn có chắc muốn xóa hồ sơ của "${member.name}" khỏi gia đình?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text('Xóa', style: TextStyle(color: c.error)),
        ),
      ],
    );
    if (confirmed != true || !mounted) return;
    try {
      final msg = await widget.state.deleteFamilyMember(member.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final initialTab = widget.initialTabIndex.clamp(0, 1);

    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: DecorativeScaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const SmartCookSvgIcon('back'),
          ),
          title: const Text('Cá nhân hóa & Gia đình'),
          bottom: TabBar(
            labelColor: c.primary,
            unselectedLabelColor: c.textSecondary,
            indicatorColor: c.primary,
            labelStyle: t.label.copyWith(fontSize: 13.5),
            tabs: [
              const Tab(text: 'Sở thích & Dị ứng'),
              Tab(text: 'Thành viên (${widget.state.familyMembers.length})'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildPreferencesTab(context),
            _buildMembersTab(context),
          ],
        ),
      ),
    );
  }

  Widget _buildPreferencesTab(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    final allLikeOptions = <String>{...DietaryMatcher.suggestedLikes, ..._likes}.toList();
    final allAllergyOptions = <String>{...DietaryMatcher.suggestedAllergies, ..._allergies}.toList();
    final allDislikeOptions = <String>{...DietaryMatcher.suggestedDislikes, ..._dislikes}.toList();

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        SmartCookCard(
          key: const ValueKey('family-pref-open-shared-group'),
          onTap: () => Navigator.push(
            context,
            smartCookPageRoute(context, FamilyGroupScreen(state: widget.state)),
          ),
          backgroundColor: c.primarySoft,
          borderColor: c.primary.withValues(alpha: 0.35),
          padding: const EdgeInsets.all(14),
          borderRadius: SmartCookRadius.lg,
          child: Row(
            children: [
              SmartCookSvgIcon('community', size: 22, color: c.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nhóm Gia đình dùng chung nhiều máy', style: t.label.copyWith(color: c.primaryDeep)),
                    const SizedBox(height: 2),
                    Text(
                      'Mời thành viên bằng mã 6 ký tự để dùng chung Tủ lạnh & Đi chợ thời gian thực.',
                      style: t.caption.copyWith(color: c.primaryDeep),
                    ),
                  ],
                ),
              ),
              SmartCookSvgIcon('chevron', size: 16, color: c.primary),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // 1. Sở thích ăn uống
        SmartCookCard(
          padding: const EdgeInsets.all(16),
          borderRadius: SmartCookRadius.lg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SmartCookSvgIcon('heart', size: 18, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Sở thích ăn uống', style: t.h3)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Chọn khẩu vị và phong cách món ăn gia đình bạn yêu thích.',
                style: t.caption,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: allLikeOptions.map((item) {
                  final selected = _hasTag(_likes, item);
                  return FilterChip(
                    label: Text(item),
                    selected: selected,
                    onSelected: (_) => _toggleTag(_likes, item),
                    selectedColor: c.primary,
                    backgroundColor: c.background,
                    checkmarkColor: c.buttonPrimaryFg,
                    side: BorderSide(color: selected ? c.primary : c.divider),
                    labelStyle: t.caption.copyWith(
                      color: selected ? c.buttonPrimaryFg : c.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              _InlineTagAdder(
                controller: _customLikeCtrl,
                hint: 'Thêm sở thích khác (VD: Ít mặn, Món kho...)',
                onAdd: () => _addCustomTag(_customLikeCtrl, _likes),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Chế độ dinh dưỡng ưu tiên (Chức năng 10)
        SmartCookCard(
          padding: const EdgeInsets.all(16),
          borderRadius: SmartCookRadius.lg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SmartCookSvgIcon('spark', size: 18, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Chế độ dinh dưỡng ưu tiên', style: t.h3)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Tự động ưu tiên món chay, ít dầu, ít đường hoặc giàu đạm khi lọc theo gia đình.',
                style: t.caption,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: DietaryMatcher.allDietKeys.map((key) {
                  final selected = _diets.contains(key);
                  return FilterChip(
                    label: Text(DietaryMatcher.dietLabel(key)),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        if (selected) {
                          _diets.remove(key);
                        } else {
                          _diets.add(key);
                        }
                      });
                    },
                    selectedColor: c.primary,
                    backgroundColor: c.background,
                    checkmarkColor: c.buttonPrimaryFg,
                    side: BorderSide(color: selected ? c.primary : c.divider),
                    labelStyle: t.caption.copyWith(
                      color: selected ? c.buttonPrimaryFg : c.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Nguyên liệu dị ứng (Chức năng 11)
        SmartCookCard(
          padding: const EdgeInsets.all(16),
          borderRadius: SmartCookRadius.lg,
          borderColor: _allergies.isNotEmpty ? c.error.withValues(alpha: 0.45) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SmartCookSvgIcon('shield', size: 18, color: c.error),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Nguyên liệu dị ứng', style: t.h3)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Ứng dụng sẽ cảnh báo đỏ trong chi tiết món và tự động loại bỏ khi lọc theo nhu cầu gia đình.',
                style: t.caption,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: allAllergyOptions.map((item) {
                  final selected = _hasTag(_allergies, item);
                  return FilterChip(
                    label: Text(item),
                    selected: selected,
                    onSelected: (_) => _toggleTag(_allergies, item),
                    selectedColor: c.error,
                    backgroundColor: c.background,
                    checkmarkColor: Colors.white,
                    side: BorderSide(color: selected ? c.error : c.divider),
                    labelStyle: t.caption.copyWith(
                      color: selected ? Colors.white : c.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              _InlineTagAdder(
                controller: _customAllergyCtrl,
                hint: 'Thêm nguyên liệu dị ứng (VD: Mè, Bơ đậu phộng...)',
                onAdd: () => _addCustomTag(_customAllergyCtrl, _allergies),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. Nguyên liệu không thích (Chức năng 11)
        SmartCookCard(
          padding: const EdgeInsets.all(16),
          borderRadius: SmartCookRadius.lg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SmartCookSvgIcon('close', size: 17, color: c.warning),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Nguyên liệu không thích', style: t.h3)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Tránh gợi ý các món có nguyên liệu gia đình không muốn ăn.',
                style: t.caption,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: allDislikeOptions.map((item) {
                  final selected = _hasTag(_dislikes, item);
                  return FilterChip(
                    label: Text(item),
                    selected: selected,
                    onSelected: (_) => _toggleTag(_dislikes, item),
                    selectedColor: c.warning,
                    backgroundColor: c.background,
                    checkmarkColor: Colors.white,
                    side: BorderSide(color: selected ? c.warning : c.divider),
                    labelStyle: t.caption.copyWith(
                      color: selected ? Colors.white : c.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              _InlineTagAdder(
                controller: _customDislikeCtrl,
                hint: 'Thêm nguyên liệu không thích (VD: Khổ qua, Cần tây...)',
                onAdd: () => _addCustomTag(_customDislikeCtrl, _dislikes),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 5. Tự động áp dụng lọc gia đình
        SmartCookCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          borderRadius: SmartCookRadius.lg,
          child: Material(
            color: Colors.transparent,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _autoApplyFamilyFilter,
              activeThumbColor: c.primary,
              title: Text('Tự động lọc theo nhu cầu gia đình', style: t.label),
              subtitle: Text(
                'Tự bật bộ lọc "Phù hợp gia đình" khi mở màn hình Khám phá công thức.',
                style: t.caption,
              ),
              onChanged: (v) => setState(() => _autoApplyFamilyFilter = v),
            ),
          ),
        ),
        const SizedBox(height: 18),

        SmartCookButton(
          label: _savingPrefs ? 'Đang lưu thiết lập...' : 'Lưu thiết lập ăn uống',
          icon: 'check',
          onPressed: _savingPrefs ? null : _savePreferences,
        ),
      ],
    );
  }

  Widget _buildMembersTab(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final members = widget.state.familyMembers;
    final specialAudiences = widget.state.allFamilySpecialAudiences;
    final combinedAllergies = widget.state.allFamilyAllergies;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        SmartCookCard(
          backgroundColor: c.primarySoft,
          borderColor: c.primary.withValues(alpha: 0.3),
          padding: const EdgeInsets.all(16),
          borderRadius: SmartCookRadius.lg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SmartCookSvgIcon('community', size: 20, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      members.isEmpty
                          ? 'Hồ sơ gia đình (chưa có thành viên)'
                          : 'Gia đình bạn có ${members.length} thành viên',
                      style: t.h3.copyWith(color: c.primaryDeep),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                members.isEmpty
                    ? 'Thêm từng thành viên (Trẻ em, Người lớn tuổi, Phụ nữ mang thai...) để ứng dụng tự điều chỉnh khẩu phần và lọc món an toàn cho cả nhà.'
                    : 'Số khẩu phần mặc định sẽ tự gợi ý theo ${members.length} thành viên và tự lọc món phù hợp cho tất cả mọi người.',
                style: t.caption.copyWith(color: c.primaryDeep),
              ),
              if (specialAudiences.isNotEmpty || combinedAllergies.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ...specialAudiences.map(
                      (a) => ScTag(
                        DietaryMatcher.audienceLabel(a),
                        color: c.surface,
                        textColor: c.primary,
                      ),
                    ),
                    ...combinedAllergies.map(
                      (a) => ScTag(
                        'Tránh: $a',
                        color: c.error.withValues(alpha: 0.15),
                        textColor: c.error,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        SmartCookButton(
          label: 'Thêm hồ sơ thành viên',
          icon: 'add',
          onPressed: () => _openMemberEditor(),
        ),
        const SizedBox(height: 16),
        if (members.isEmpty)
          const SmartCookEmptyState(
            title: 'Chưa có hồ sơ thành viên nào',
            description:
                'Ví dụ: Bé Bông (Trẻ em, 5 tuổi), Ông nội (Người lớn tuổi, ít dầu), Mẹ bầu (Phụ nữ mang thai)...',
            icon: 'community',
          )
        else
          ...members.map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SmartCookCard(
                padding: const EdgeInsets.all(14),
                borderRadius: SmartCookRadius.lg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _groupColor(m.groupType, c).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Center(
                            child: Text(
                              m.name.trim().isEmpty ? '?' : m.name.trim()[0].toUpperCase(),
                              style: t.h3.copyWith(color: _groupColor(m.groupType, c)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.name, style: t.h3.copyWith(fontSize: 15)),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  ScTag(
                                    m.displayGroupLabel,
                                    color: _groupColor(m.groupType, c).withValues(alpha: 0.14),
                                    textColor: _groupColor(m.groupType, c),
                                  ),
                                  if (m.age != null)
                                    Text('${m.age} tuổi', style: t.caption),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Chỉnh sửa',
                          onPressed: () => _openMemberEditor(editing: m),
                          icon: SmartCookSvgIcon('edit', size: 18, color: c.primary),
                        ),
                        IconButton(
                          tooltip: 'Xóa thành viên',
                          onPressed: () => _confirmDeleteMember(m),
                          icon: SmartCookSvgIcon('trash', size: 18, color: c.error),
                        ),
                      ],
                    ),
                    if (m.diets.isNotEmpty || m.allergies.isNotEmpty || m.dislikes.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ...m.diets.map(
                            (d) => ScTag(
                              DietaryMatcher.dietLabel(d),
                              color: c.primarySoft,
                              textColor: c.primary,
                            ),
                          ),
                          ...m.allergies.map(
                            (a) => ScTag(
                              'Dị ứng: $a',
                              color: c.error.withValues(alpha: 0.14),
                              textColor: c.error,
                            ),
                          ),
                          ...m.dislikes.map(
                            (d) => ScTag(
                              'Không thích: $d',
                              color: c.warning.withValues(alpha: 0.16),
                              textColor: c.warning,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (m.note.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Ghi chú: ${m.note}',
                        style: t.caption.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Color _groupColor(String groupType, SmartCookColors c) {
    switch (DietaryMatcher.normalizeAudience(groupType)) {
      case DietaryMatcher.audienceChildren:
        return c.teal;
      case DietaryMatcher.audienceElderly:
        return c.honey;
      case DietaryMatcher.audiencePregnant:
        return c.peach;
      default:
        return c.primary;
    }
  }
}

class _InlineTagAdder extends StatelessWidget {
  const _InlineTagAdder({
    required this.controller,
    required this.hint,
    required this.onAdd,
  });

  final TextEditingController controller;
  final String hint;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onAdd(),
            style: t.bodySmall.copyWith(color: c.textPrimary),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: t.caption,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              filled: true,
              fillColor: c.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: c.divider),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: c.divider),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: onAdd,
          style: OutlinedButton.styleFrom(
            foregroundColor: c.primary,
            side: BorderSide(color: c.primary.withValues(alpha: 0.45)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Thêm'),
        ),
      ],
    );
  }
}

class _FamilyMemberEditorSheet extends StatefulWidget {
  const _FamilyMemberEditorSheet({
    required this.state,
    this.editing,
  });

  final AppState state;
  final FamilyMemberProfile? editing;

  @override
  State<_FamilyMemberEditorSheet> createState() => _FamilyMemberEditorSheetState();
}

class _FamilyMemberEditorSheetState extends State<_FamilyMemberEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _noteCtrl;
  final _customAllergyCtrl = TextEditingController();
  final _customDislikeCtrl = TextEditingController();

  late String _groupType;
  late Set<String> _diets;
  late Set<String> _allergies;
  late Set<String> _dislikes;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _ageCtrl = TextEditingController(text: e?.age?.toString() ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _groupType = e?.groupType ?? DietaryMatcher.audienceAdult;
    _diets = Set<String>.from(e?.diets ?? const []);
    _allergies = Set<String>.from(e?.allergies ?? const []);
    _dislikes = Set<String>.from(e?.dislikes ?? const []);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _noteCtrl.dispose();
    _customAllergyCtrl.dispose();
    _customDislikeCtrl.dispose();
    super.dispose();
  }

  void _toggle(Set<String> set, String item) {
    final norm = DietaryMatcher.normalize(item);
    final hits = set.where((e) => DietaryMatcher.normalize(e) == norm).toList();
    setState(() {
      if (hits.isNotEmpty) {
        set.removeAll(hits);
      } else {
        set.add(item);
      }
    });
  }

  bool _contains(Set<String> set, String item) {
    final norm = DietaryMatcher.normalize(item);
    return set.any((e) => DietaryMatcher.normalize(e) == norm);
  }

  void _addCustom(TextEditingController ctrl, Set<String> set) {
    final v = ctrl.text.trim();
    if (v.isEmpty) return;
    if (!_contains(set, v)) {
      setState(() => set.add(v));
    }
    ctrl.clear();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Vui lòng nhập tên thành viên.');
      return;
    }
    final parsedAge = _ageCtrl.text.trim().isEmpty
        ? null
        : int.tryParse(_ageCtrl.text.trim());
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final msg = widget.editing == null
          ? await widget.state.addFamilyMember(
              name: name,
              groupType: _groupType,
              age: parsedAge,
              diets: _diets.toList(),
              allergies: _allergies.toList(),
              dislikes: _dislikes.toList(),
              note: _noteCtrl.text.trim(),
            )
          : await widget.state.updateFamilyMember(
              widget.editing!.id,
              name: name,
              groupType: _groupType,
              age: parsedAge,
              diets: _diets.toList(),
              allergies: _allergies.toList(),
              dislikes: _dislikes.toList(),
              note: _noteCtrl.text.trim(),
            );
      if (!mounted) return;
      Navigator.pop(context, msg);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final allergyChoices = <String>{...DietaryMatcher.suggestedAllergies, ..._allergies}.toList();
    final dislikeChoices = <String>{...DietaryMatcher.suggestedDislikes, ..._dislikes}.toList();

    return SmartCookGlassSheetContainer(
      maxHeightFactor: 0.88,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.editing == null ? 'Thêm hồ sơ thành viên' : 'Chỉnh sửa thành viên',
              style: t.h2,
            ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: SmartCookTextField(
                      controller: _nameCtrl,
                      label: 'Tên thành viên *',
                      hint: 'VD: Bé Bông, Ông nội, Mẹ bầu...',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 1,
                    child: SmartCookTextField(
                      controller: _ageCtrl,
                      label: 'Tuổi',
                      hint: 'VD: 6',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text('Nhóm đối tượng dinh dưỡng', style: t.label.copyWith(fontSize: 13)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: DietaryMatcher.allAudienceKeys.map((key) {
                  final selected = _groupType == key;
                  return ChoiceChip(
                    label: Text(DietaryMatcher.audienceLabel(key)),
                    selected: selected,
                    onSelected: (_) => setState(() => _groupType = key),
                    selectedColor: c.primary,
                    backgroundColor: c.background,
                    side: BorderSide(color: selected ? c.primary : c.divider),
                    labelStyle: t.caption.copyWith(
                      color: selected ? c.buttonPrimaryFg : c.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text('Chế độ ăn riêng (nếu có)', style: t.label.copyWith(fontSize: 13)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: DietaryMatcher.allDietKeys.map((key) {
                  final selected = _diets.contains(key);
                  return FilterChip(
                    label: Text(DietaryMatcher.dietLabel(key)),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        if (selected) {
                          _diets.remove(key);
                        } else {
                          _diets.add(key);
                        }
                      });
                    },
                    selectedColor: c.primarySoft,
                    backgroundColor: c.background,
                    side: BorderSide(color: selected ? c.primary : c.divider),
                    labelStyle: t.caption.copyWith(
                      color: selected ? c.primary : c.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text('Dị ứng riêng', style: t.label.copyWith(fontSize: 13)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: allergyChoices.map((item) {
                  final selected = _contains(_allergies, item);
                  return FilterChip(
                    label: Text(item),
                    selected: selected,
                    onSelected: (_) => _toggle(_allergies, item),
                    selectedColor: c.error,
                    backgroundColor: c.background,
                    checkmarkColor: Colors.white,
                    side: BorderSide(color: selected ? c.error : c.divider),
                    labelStyle: t.caption.copyWith(
                      color: selected ? Colors.white : c.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              _InlineTagAdder(
                controller: _customAllergyCtrl,
                hint: 'Thêm nguyên liệu dị ứng khác...',
                onAdd: () => _addCustom(_customAllergyCtrl, _allergies),
              ),
              const SizedBox(height: 14),
              Text('Không thích ăn', style: t.label.copyWith(fontSize: 13)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: dislikeChoices.map((item) {
                  final selected = _contains(_dislikes, item);
                  return FilterChip(
                    label: Text(item),
                    selected: selected,
                    onSelected: (_) => _toggle(_dislikes, item),
                    selectedColor: c.warning,
                    backgroundColor: c.background,
                    checkmarkColor: Colors.white,
                    side: BorderSide(color: selected ? c.warning : c.divider),
                    labelStyle: t.caption.copyWith(
                      color: selected ? Colors.white : c.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              _InlineTagAdder(
                controller: _customDislikeCtrl,
                hint: 'Thêm nguyên liệu không thích...',
                onAdd: () => _addCustom(_customDislikeCtrl, _dislikes),
              ),
              const SizedBox(height: 14),
              SmartCookTextField(
                controller: _noteCtrl,
                label: 'Ghi chú dinh dưỡng (không bắt buộc)',
                hint: 'VD: Ăn nhạt, món mềm dễ nhai, bổ sung canxi...',
                maxLines: 2,
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: t.caption.copyWith(color: c.error)),
              ],
              const SizedBox(height: 18),
              SmartCookButton(
                label: _saving
                    ? 'Đang lưu...'
                    : (widget.editing == null ? 'Lưu hồ sơ thành viên' : 'Cập nhật hồ sơ'),
                icon: 'check',
                onPressed: _saving ? null : _submit,
              ),
            ],
          ),
        ),
    );
  }
}
