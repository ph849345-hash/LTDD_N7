import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../core/app_theme.dart';
import '../models/nutrition_models.dart';
import '../services/nutrition_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';
import 'food_diary_screen.dart';

/// Màn hình 1: Hồ sơ sức khỏe cá nhân (tuổi, giới tính, chiều cao, cân nặng, mức vận động,
/// mục tiêu, chế độ ăn uống, dị ứng, nguyên liệu không thích) kèm lối vào Kết quả BMI & Biểu đồ cân nặng.
class HealthProfileScreen extends StatefulWidget {
  const HealthProfileScreen({
    super.key,
    required this.state,
    this.nutritionApi,
  });

  final AppState state;
  final NutritionApi? nutritionApi;

  @override
  State<HealthProfileScreen> createState() => _HealthProfileScreenState();
}

class _HealthProfileScreenState extends State<HealthProfileScreen> {
  late final NutritionApi _nutritionApi;

  final _ageCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _targetWeightCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _allergyCtrl = TextEditingController();
  final _dislikeCtrl = TextEditingController();

  String _gender = 'nu';
  String _activityLevel = 'it_van_dong';
  String _weightGoal = 'duy_tri';
  final Set<String> _dietModes = {'can_bang'};
  final List<String> _allergies = [];
  final List<String> _dislikes = [];
  bool _pregnantOrMedical = false;

  HealthOverviewData? _overview;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _nutritionApi = widget.nutritionApi ?? NutritionApi(widget.state.api);
    _loadData();
  }

  @override
  void dispose() {
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _targetWeightCtrl.dispose();
    _noteCtrl.dispose();
    _allergyCtrl.dispose();
    _dislikeCtrl.dispose();
    super.dispose();
  }

  int? get _parsedAge => int.tryParse(_ageCtrl.text.trim());

  bool get _isChildOrSpecial =>
      (_parsedAge != null && _parsedAge! < 18) || _pregnantOrMedical;

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await _nutritionApi.getHealthOverview();
      if (!mounted) return;
      _applyOverview(data);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _applyOverview(HealthOverviewData data) {
    _overview = data;
    final p = data.profile;
    if (p != null) {
      _ageCtrl.text = '${p.age}';
      _heightCtrl.text = _formatNum(p.heightCm);
      _weightCtrl.text = _formatNum(p.weightKg);
      _targetWeightCtrl.text = p.targetWeightKg != null ? _formatNum(p.targetWeightKg!) : '';
      _noteCtrl.text = p.healthNote ?? '';
      _gender = p.gender;
      _activityLevel = p.activityLevel;
      _weightGoal = p.weightGoal;
      _pregnantOrMedical = p.pregnantOrMedicalCondition;
      _dietModes
        ..clear()
        ..addAll(p.dietModes.isEmpty ? const ['can_bang'] : p.dietModes);
      _allergies
        ..clear()
        ..addAll(p.allergies);
      _dislikes
        ..clear()
        ..addAll(p.dislikes);
    } else {
      final def = data.suggestedDefaults;
      if (def.age != null && _ageCtrl.text.trim().isEmpty) {
        _ageCtrl.text = '${def.age}';
      }
      _dietModes
        ..clear()
        ..addAll(def.dietModes.isEmpty ? const ['can_bang'] : def.dietModes);
      _allergies
        ..clear()
        ..addAll(def.allergies);
      _dislikes
        ..clear()
        ..addAll(def.dislikes);
    }
    setState(() {
      _loading = false;
      _formError = null;
    });
  }

  static double? _parseDecimal(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  static String _formatNum(double v) {
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(1);
  }

  void _toggleTag(List<String> target, String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    final lower = trimmed.toLowerCase();
    final idx = target.indexWhere((e) => e.toLowerCase() == lower);
    setState(() {
      if (idx >= 0) {
        target.removeAt(idx);
      } else {
        target.add(trimmed);
      }
    });
  }

  void _addCustomTag(TextEditingController ctrl, List<String> target) {
    final parts = ctrl.text.split(RegExp(r'[,;\n]'));
    bool changed = false;
    for (final raw in parts) {
      final t = raw.trim();
      if (t.isEmpty) continue;
      if (!target.any((e) => e.toLowerCase() == t.toLowerCase())) {
        target.add(t);
        changed = true;
      }
    }
    ctrl.clear();
    if (changed) setState(() {});
  }

  String? _validateInputs() {
    final age = int.tryParse(_ageCtrl.text.trim());
    if (age == null || age <= 0 || age > 120) {
      return 'Tuổi phải là số nguyên từ 1 đến 120.';
    }
    final height = _parseDecimal(_heightCtrl.text);
    if (height == null || !height.isFinite || height <= 0) {
      return 'Chiều cao phải lớn hơn 0 cm.';
    }
    if (height < 30 || height > 260) {
      return 'Chiều cao hợp lệ nằm trong khoảng 30 – 260 cm.';
    }
    final weight = _parseDecimal(_weightCtrl.text);
    if (weight == null || !weight.isFinite || weight <= 0) {
      return 'Cân nặng phải lớn hơn 0 kg.';
    }
    if (weight < 2 || weight > 400) {
      return 'Cân nặng hợp lệ nằm trong khoảng 2 – 400 kg.';
    }
    if (_targetWeightCtrl.text.trim().isNotEmpty) {
      final tw = _parseDecimal(_targetWeightCtrl.text);
      if (tw == null || !tw.isFinite || tw <= 0) {
        return 'Cân nặng mục tiêu phải lớn hơn 0 kg.';
      }
      if (tw < 2 || tw > 400) {
        return 'Cân nặng mục tiêu hợp lệ nằm trong khoảng 2 – 400 kg.';
      }
    }
    if ((age < 18 || _pregnantOrMedical) && _weightGoal == 'giam_can') {
      return 'Không áp dụng mục tiêu giảm cân tự động cho trẻ dưới 18 tuổi, phụ nữ mang thai hoặc người có bệnh lý đặc biệt.';
    }
    return null;
  }

  Future<void> _saveProfile({bool openBmiAfter = false}) async {
    final err = _validateInputs();
    if (err != null) {
      setState(() => _formError = err);
      return;
    }

    final age = int.parse(_ageCtrl.text.trim());
    final height = _parseDecimal(_heightCtrl.text)!;
    final weight = _parseDecimal(_weightCtrl.text)!;
    final targetWeight = _parseDecimal(_targetWeightCtrl.text);

    setState(() {
      _saving = true;
      _formError = null;
    });

    try {
      final updated = await _nutritionApi.saveHealthProfile(
        age: age,
        gender: _gender,
        heightCm: height,
        weightKg: weight,
        activityLevel: _activityLevel,
        weightGoal: _weightGoal,
        targetWeightKg: targetWeight,
        dietModes: _dietModes.toList(),
        allergies: List<String>.from(_allergies),
        dislikes: List<String>.from(_dislikes),
        pregnantOrMedicalCondition: _pregnantOrMedical,
        healthNote: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      );
      if (!mounted) return;
      _applyOverview(updated);
      setState(() => _saving = false);

      // Đồng bộ lại sở thích & dị ứng ở AppState để bộ lọc công thức/thực đơn cập nhật ngay
      try {
        await widget.state.refreshPersonalization();
      } catch (_) {}

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(updated.message ?? 'Đã lưu hồ sơ sức khỏe và tính BMI.')),
      );

      if (openBmiAfter) {
        await _openBmiScreen();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _openBmiScreen() async {
    final ov = _overview;
    if (ov == null || !ov.configured || ov.bmi == null) return;
    final refreshed = await Navigator.push<HealthOverviewData>(
      context,
      smartCookPageRoute(
        context,
        BmiResultScreen(
          state: widget.state,
          nutritionApi: _nutritionApi,
          initialOverview: ov,
        ),
      ),
    );
    if (refreshed != null && mounted) {
      _applyOverview(refreshed);
    } else if (mounted) {
      await _loadData();
    }
  }

  Future<void> _quickAddWeight() async {
    final res = await showAddWeightSheet(
      context: context,
      nutritionApi: _nutritionApi,
      initialWeightKg: _overview?.profile?.weightKg,
    );
    if (res != null && mounted) {
      _applyOverview(res);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message ?? 'Đã cập nhật cân nặng mới.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final overview = _overview;
    final bmi = overview?.bmi;

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Hồ sơ sức khỏe'),
        actions: [
          IconButton(
            tooltip: 'Nhật ký dinh dưỡng',
            onPressed: () => Navigator.push(
              context,
              smartCookPageRoute(
                context,
                FoodDiaryScreen(state: widget.state, nutritionApi: _nutritionApi),
              ),
            ),
            icon: SmartCookSvgIcon('calendar', size: 20, color: c.primary),
          ),
          if (overview != null && overview.configured && bmi != null)
            IconButton(
              tooltip: 'Kết quả BMI & Biểu đồ cân nặng',
              onPressed: _openBmiScreen,
              icon: SmartCookSvgIcon('chart', size: 22, color: c.primary),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null && overview == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: SmartCookEmptyState(
                      title: 'Không tải được hồ sơ sức khỏe',
                      description: _loadError!,
                      icon: 'heart-pulse',
                      actionLabel: 'Thử lại',
                      onAction: _loadData,
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: c.primary,
                  onRefresh: _loadData,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
                    children: [
                      if (overview != null && overview.configured && bmi != null) ...[
                        _BmiOverviewBannerCard(
                          overview: overview,
                          onOpenBmiDetail: _openBmiScreen,
                          onLogWeight: _quickAddWeight,
                        ),
                        const SizedBox(height: 18),
                      ] else ...[
                        SmartCookCard(
                          padding: const EdgeInsets.all(16),
                          borderRadius: SmartCookRadius.lg,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: c.primarySoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: SmartCookSvgIcon('heart-pulse', size: 22, color: c.primary),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Thiết lập hồ sơ sức khỏe', style: t.h3),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Nhập chỉ số cơ thể, mức vận động, chế độ ăn và dị ứng để tính BMI, theo dõi cân nặng và cá nhân hóa món ăn trong SmartCook.',
                                      style: t.bodySmall.copyWith(color: c.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      const SectionTitle('1. Thông tin cơ thể'),
                      const SizedBox(height: 10),
                      SmartCookCard(
                        padding: const EdgeInsets.all(16),
                        borderRadius: SmartCookRadius.lg,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: SmartCookTextField(
                                    controller: _ageCtrl,
                                    label: 'Tuổi',
                                    hint: 'VD: 22',
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {
                                      if (_isChildOrSpecial && _weightGoal == 'giam_can') {
                                        _weightGoal = 'lanh_manh';
                                      }
                                    }),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: SmartCookTextField(
                                    controller: _heightCtrl,
                                    label: 'Chiều cao (cm)',
                                    hint: 'VD: 165',
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: SmartCookTextField(
                                    controller: _weightCtrl,
                                    label: 'Cân nặng (kg)',
                                    hint: 'VD: 56.5',
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: SmartCookTextField(
                                    controller: _targetWeightCtrl,
                                    label: 'Mục tiêu (kg, tùy chọn)',
                                    hint: 'VD: 54',
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text('Giới tính', style: t.label),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: kHealthGenders.map((g) {
                                final selected = _gender == g.key;
                                return ChoiceChip(
                                  label: Text(
                                    g.label,
                                    style: t.caption.copyWith(
                                      color: selected ? c.buttonPrimaryFg : c.textPrimary,
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: c.primary,
                                  checkmarkColor: c.buttonPrimaryFg,
                                  backgroundColor: c.isDark ? c.surfaceSecondary : c.surface,
                                  side: BorderSide(
                                    color: selected
                                        ? c.primary
                                        : (c.isDark ? c.primary.withValues(alpha: 0.42) : c.divider),
                                  ),
                                  onSelected: (_) => setState(() => _gender = g.key),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 12),
                            InkWell(
                              borderRadius: BorderRadius.circular(SmartCookRadius.sm),
                              onTap: () => setState(() {
                                _pregnantOrMedical = !_pregnantOrMedical;
                                if (_pregnantOrMedical && _weightGoal == 'giam_can') {
                                  _weightGoal = 'lanh_manh';
                                }
                              }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Đang mang thai hoặc có bệnh lý đặc biệt', style: t.label),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Hệ thống sẽ không đề xuất mục tiêu giảm cân hay chế độ ăn điều trị tự động.',
                                            style: t.caption.copyWith(color: c.textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Switch.adaptive(
                                      value: _pregnantOrMedical,
                                      activeTrackColor: c.primary,
                                      onChanged: (v) => setState(() {
                                        _pregnantOrMedical = v;
                                        if (v && _weightGoal == 'giam_can') {
                                          _weightGoal = 'lanh_manh';
                                        }
                                      }),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_isChildOrSpecial) ...[
                              const SizedBox(height: 6),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: c.warning.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(SmartCookRadius.sm),
                                  border: Border.all(color: c.warning.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  (_parsedAge != null && _parsedAge! < 18)
                                      ? 'Lưu ý an toàn: Không áp dụng phân loại BMI người trưởng thành và không đặt mục tiêu giảm cân tự động cho trẻ dưới 18 tuổi.'
                                      : 'Lưu ý an toàn: Với phụ nữ mang thai hoặc người có bệnh lý đặc biệt, không áp dụng mục tiêu giảm cân tự động — vui lòng tham khảo bác sĩ.',
                                  style: t.caption.copyWith(color: c.textPrimary),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),
                      const SectionTitle('2. Mức độ vận động'),
                      const SizedBox(height: 10),
                      SmartCookCard(
                        padding: const EdgeInsets.all(12),
                        borderRadius: SmartCookRadius.lg,
                        child: Column(
                          children: kActivityLevels.map((item) {
                            final selected = _activityLevel == item.key;
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(SmartCookRadius.md),
                                onTap: () => setState(() => _activityLevel = item.key),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: selected ? c.primarySoft : c.surfaceSecondary,
                                    borderRadius: BorderRadius.circular(SmartCookRadius.md),
                                    border: Border.all(
                                      color: selected ? c.primary : c.divider,
                                      width: selected ? 1.4 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.label,
                                              style: t.label.copyWith(
                                                color: selected ? (c.isDark ? c.primary : c.primaryDeep) : c.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              item.subtitle,
                                              style: t.caption.copyWith(color: c.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (selected)
                                        SmartCookSvgIcon('check', size: 18, color: c.primary),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                      const SizedBox(height: 18),
                      const SectionTitle('3. Mục tiêu & Chế độ ăn uống'),
                      const SizedBox(height: 10),
                      SmartCookCard(
                        padding: const EdgeInsets.all(16),
                        borderRadius: SmartCookRadius.lg,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Mục tiêu cân nặng', style: t.label),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: kWeightGoals.map((g) {
                                final blocked = _isChildOrSpecial && g.key == 'giam_can';
                                final selected = _weightGoal == g.key;
                                return ChoiceChip(
                                  label: Text(
                                    g.label,
                                    style: t.caption.copyWith(
                                      color: blocked
                                          ? c.textSecondary.withValues(alpha: 0.5)
                                          : (selected ? c.buttonPrimaryFg : c.textPrimary),
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: c.primary,
                                  checkmarkColor: c.buttonPrimaryFg,
                                  backgroundColor: c.isDark ? c.surfaceSecondary : c.surface,
                                  side: BorderSide(
                                    color: blocked
                                        ? c.divider.withValues(alpha: 0.45)
                                        : (selected
                                            ? c.primary
                                            : (c.isDark ? c.primary.withValues(alpha: 0.42) : c.divider)),
                                  ),
                                  onSelected: blocked
                                      ? null
                                      : (_) => setState(() => _weightGoal = g.key),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),
                            Text('Chế độ ăn uống (chọn một hoặc nhiều)', style: t.label),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: kHealthDietModes.map((d) {
                                final selected = _dietModes.contains(d.key);
                                return FilterChip(
                                  label: Text(
                                    d.label,
                                    style: t.caption.copyWith(
                                      color: selected ? c.buttonPrimaryFg : c.textPrimary,
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: c.primary,
                                  checkmarkColor: c.buttonPrimaryFg,
                                  backgroundColor: c.isDark ? c.surfaceSecondary : c.surface,
                                  side: BorderSide(
                                    color: selected
                                        ? c.primary
                                        : (c.isDark ? c.primary.withValues(alpha: 0.42) : c.divider),
                                  ),
                                  onSelected: (on) {
                                    setState(() {
                                      if (on) {
                                        _dietModes.add(d.key);
                                      } else {
                                        _dietModes.remove(d.key);
                                        if (_dietModes.isEmpty) _dietModes.add('can_bang');
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),
                      const SectionTitle('4. Dị ứng & Nguyên liệu không thích'),
                      const SizedBox(height: 10),
                      SmartCookCard(
                        padding: const EdgeInsets.all(16),
                        borderRadius: SmartCookRadius.lg,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Nguyên liệu dị ứng (tự đồng bộ bộ lọc món ăn)', style: t.label),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: kQuickAllergySuggestions.map((item) {
                                final selected = _allergies.any((e) => e.toLowerCase() == item.toLowerCase());
                                return FilterChip(
                                  label: Text(
                                    item,
                                    style: t.caption.copyWith(
                                      color: selected ? c.buttonPrimaryFg : c.textPrimary,
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: c.primary,
                                  checkmarkColor: c.buttonPrimaryFg,
                                  backgroundColor: c.isDark ? c.surfaceSecondary : c.surface,
                                  side: BorderSide(
                                    color: selected
                                        ? c.primary
                                        : (c.isDark ? c.primary.withValues(alpha: 0.42) : c.divider),
                                  ),
                                  onSelected: (_) => _toggleTag(_allergies, item),
                                );
                              }).toList(),
                            ),
                            if (_allergies.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: _allergies
                                    .map((a) => InputChip(
                                          label: Text(
                                            a,
                                            style: t.caption.copyWith(
                                              color: c.isDark ? c.primary : c.primaryDeep,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          backgroundColor: c.primarySoft,
                                          deleteIconColor: c.isDark ? c.primary : c.primaryDeep,
                                          side: BorderSide(color: c.primary.withValues(alpha: 0.45)),
                                          onDeleted: () => _toggleTag(_allergies, a),
                                        ))
                                    .toList(),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: SmartCookTextField(
                                    controller: _allergyCtrl,
                                    label: 'Thêm dị ứng khác',
                                    hint: 'VD: Mè, Cá thu...',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SmartCookButton(
                                  label: 'Thêm',
                                  secondary: true,
                                  expand: false,
                                  height: 46,
                                  onPressed: () => _addCustomTag(_allergyCtrl, _allergies),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text('Nguyên liệu không thích', style: t.label),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: kQuickDislikeSuggestions.map((item) {
                                final selected = _dislikes.any((e) => e.toLowerCase() == item.toLowerCase());
                                return FilterChip(
                                  label: Text(
                                    item,
                                    style: t.caption.copyWith(
                                      color: selected ? c.buttonPrimaryFg : c.textPrimary,
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: c.primary,
                                  checkmarkColor: c.buttonPrimaryFg,
                                  backgroundColor: c.isDark ? c.surfaceSecondary : c.surface,
                                  side: BorderSide(
                                    color: selected
                                        ? c.primary
                                        : (c.isDark ? c.primary.withValues(alpha: 0.42) : c.divider),
                                  ),
                                  onSelected: (_) => _toggleTag(_dislikes, item),
                                );
                              }).toList(),
                            ),
                            if (_dislikes.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: _dislikes
                                    .map((d) => InputChip(
                                          label: Text(
                                            d,
                                            style: t.caption.copyWith(
                                              color: c.isDark ? c.primary : c.primaryDeep,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          backgroundColor: c.primarySoft,
                                          deleteIconColor: c.isDark ? c.primary : c.primaryDeep,
                                          side: BorderSide(color: c.primary.withValues(alpha: 0.45)),
                                          onDeleted: () => _toggleTag(_dislikes, d),
                                        ))
                                    .toList(),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: SmartCookTextField(
                                    controller: _dislikeCtrl,
                                    label: 'Thêm nguyên liệu không thích',
                                    hint: 'VD: Mướp đắng, Cần tây...',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SmartCookButton(
                                  label: 'Thêm',
                                  secondary: true,
                                  expand: false,
                                  height: 46,
                                  onPressed: () => _addCustomTag(_dislikeCtrl, _dislikes),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            SmartCookTextField(
                              controller: _noteCtrl,
                              label: 'Ghi chú sức khỏe (tùy chọn)',
                              hint: 'VD: Ưu tiên bữa tối nhẹ trước 19h',
                              minLines: 2,
                              maxLines: 3,
                            ),
                          ],
                        ),
                      ),

                      if (_formError != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: c.error.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(SmartCookRadius.md),
                            border: Border.all(color: c.error.withValues(alpha: 0.45)),
                          ),
                          child: Text(
                            _formError!,
                            style: t.bodySmall.copyWith(color: c.error, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],

                      const SizedBox(height: 18),
                      SmartCookButton(
                        label: 'Lưu hồ sơ & Xem kết quả BMI',
                        icon: 'heart-pulse',
                        loading: _saving,
                        onPressed: _saving ? null : () => _saveProfile(openBmiAfter: true),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        BmiEvaluation.defaultDisclaimer,
                        textAlign: TextAlign.center,
                        style: t.caption.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _BmiOverviewBannerCard extends StatelessWidget {
  const _BmiOverviewBannerCard({
    required this.overview,
    required this.onOpenBmiDetail,
    required this.onLogWeight,
  });

  final HealthOverviewData overview;
  final VoidCallback onOpenBmiDetail;
  final VoidCallback onLogWeight;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final bmi = overview.bmi!;
    final p = overview.profile!;
    final statusColor = bmiStatusColor(c, bmi.categoryCode);

    return SmartCookCard(
      padding: const EdgeInsets.all(16),
      borderRadius: SmartCookRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Chỉ số BMI hiện tại', style: t.caption.copyWith(color: c.textSecondary)),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          bmi.bmi.toStringAsFixed(1),
                          style: t.h1.copyWith(fontSize: 32, color: statusColor),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${p.weightKg.toStringAsFixed(1)} kg • ${p.heightCm.toStringAsFixed(0)} cm',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall.copyWith(color: c.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor.withValues(alpha: 0.45)),
                ),
                child: Text(
                  bmi.adultClassificationApplicable ? bmi.categoryLabel : 'Dưới 18 tuổi',
                  style: t.caption.copyWith(color: statusColor, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (bmi.adultClassificationApplicable)
            BmiGaugeBar(bmi: bmi.bmi)
          else
            Text(
              bmi.categoryLabel,
              style: t.bodySmall.copyWith(color: c.warning, fontWeight: FontWeight.w600),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SmartCookButton(
                  label: 'Kết quả BMI & Biểu đồ',
                  icon: 'chart',
                  height: 42,
                  onPressed: onOpenBmiDetail,
                ),
              ),
              const SizedBox(width: 10),
              SmartCookButton(
                label: 'Cân nặng',
                icon: 'scale',
                secondary: true,
                expand: false,
                height: 42,
                onPressed: onLogWeight,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Màn hình 2: Kết quả BMI chi tiết, Thanh biểu thị mức BMI, Biểu đồ & Lịch sử thay đổi cân nặng.
class BmiResultScreen extends StatefulWidget {
  const BmiResultScreen({
    super.key,
    required this.state,
    required this.nutritionApi,
    required this.initialOverview,
  });

  final AppState state;
  final NutritionApi nutritionApi;
  final HealthOverviewData initialOverview;

  @override
  State<BmiResultScreen> createState() => _BmiResultScreenState();
}

class _BmiResultScreenState extends State<BmiResultScreen> {
  late HealthOverviewData _overview;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _overview = widget.initialOverview;
  }

  Future<void> _refresh() async {
    try {
      final latest = await widget.nutritionApi.getHealthOverview();
      if (!mounted) return;
      setState(() => _overview = latest);
    } catch (_) {}
  }

  Future<void> _addWeight() async {
    final res = await showAddWeightSheet(
      context: context,
      nutritionApi: widget.nutritionApi,
      initialWeightKg: _overview.profile?.weightKg,
    );
    if (res != null && mounted) {
      setState(() => _overview = res);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message ?? 'Đã ghi nhận cân nặng mới.')),
      );
    }
  }

  Future<void> _deleteEntry(WeightHistoryEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa mốc cân nặng?'),
        content: Text(
          'Xóa bản ghi ${entry.weightKg.toStringAsFixed(1)} kg ngày ${DateFormat('dd/MM/yyyy').format(entry.recordedDate)}?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Xóa', style: TextStyle(color: ctx.scColors.error)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final res = await widget.nutritionApi.deleteWeightEntry(entry.id);
      if (!mounted) return;
      setState(() {
        _overview = res;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message ?? 'Đã xóa mốc cân nặng.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final bmi = _overview.bmi;
    final profile = _overview.profile;
    final history = _overview.weightHistory;
    final summary = _overview.weightSummary;
    final statusColor = bmi == null ? c.primary : bmiStatusColor(c, bmi.categoryCode);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _overview);
      },
      child: DecorativeScaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: () => Navigator.pop(context, _overview),
            icon: const SmartCookSvgIcon('back'),
          ),
          title: const Text('Kết quả BMI & Cân nặng'),
        ),
        body: RefreshIndicator(
          color: c.primary,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
            children: [
              if (bmi != null && profile != null) ...[
                SmartCookCard(
                  padding: const EdgeInsets.all(18),
                  borderRadius: SmartCookRadius.lg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Center(
                              child: SmartCookSvgIcon('heart-pulse', size: 22, color: statusColor),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Chỉ số khối cơ thể (BMI)', style: t.h3),
                                Text(bmi.standardName, style: t.caption.copyWith(color: c.textSecondary)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            bmi.bmi.toStringAsFixed(1),
                            style: t.h1.copyWith(fontSize: 44, height: 1.0, color: statusColor),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    bmi.categoryLabel,
                                    style: t.caption.copyWith(
                                      color: statusColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${profile.age} tuổi • ${profile.heightCm.toStringAsFixed(0)} cm • ${profile.weightKg.toStringAsFixed(1)} kg',
                                  style: t.bodySmall.copyWith(color: c.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (bmi.adultClassificationApplicable) ...[
                        BmiGaugeBar(bmi: bmi.bmi, showLegend: true),
                        if (bmi.minHealthyWeightKg != null && bmi.maxHealthyWeightKg != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: c.surfaceSecondary,
                              borderRadius: BorderRadius.circular(SmartCookRadius.sm),
                            ),
                            child: Text(
                              'Khoảng cân nặng tham khảo cho chiều cao ${profile.heightCm.toStringAsFixed(0)} cm: '
                              '${bmi.minHealthyWeightKg!.toStringAsFixed(1)} – ${bmi.maxHealthyWeightKg!.toStringAsFixed(1)} kg.',
                              style: t.bodySmall.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ] else ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: c.warning.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(SmartCookRadius.md),
                            border: Border.all(color: c.warning.withValues(alpha: 0.45)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Không áp dụng ngưỡng BMI người trưởng thành',
                                style: t.label.copyWith(color: c.textPrimary),
                              ),
                              const SizedBox(height: 4),
                              Text(bmi.guidance, style: t.bodySmall),
                            ],
                          ),
                        ),
                      ],
                      if (bmi.adultClassificationApplicable) ...[
                        const SizedBox(height: 12),
                        Text(bmi.guidance, style: t.bodySmall.copyWith(color: c.textSecondary)),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        bmi.medicalDisclaimer,
                        style: t.caption.copyWith(color: c.textSecondary, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],

              Row(
                children: [
                  const Expanded(child: SectionTitle('Biểu đồ cân nặng')),
                  SmartCookButton(
                    label: 'Cập nhật cân nặng',
                    icon: 'add',
                    expand: false,
                    height: 38,
                    onPressed: _busy ? null : _addWeight,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SmartCookCard(
                padding: const EdgeInsets.all(16),
                borderRadius: SmartCookRadius.lg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (summary.totalEntries > 0) ...[
                      Row(
                        children: [
                          _MiniMetric(
                            label: 'Bắt đầu',
                            value: '${summary.startWeightKg?.toStringAsFixed(1) ?? '-'} kg',
                          ),
                          _MiniMetric(
                            label: 'Hiện tại',
                            value: '${summary.latestWeightKg?.toStringAsFixed(1) ?? '-'} kg',
                          ),
                          _MiniMetric(
                            label: 'Thay đổi',
                            value: summary.totalChangeKg == null
                                ? '-'
                                : '${summary.totalChangeKg! > 0 ? '+' : ''}${summary.totalChangeKg!.toStringAsFixed(1)} kg',
                            highlight: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                    WeightHistoryChart(
                      entries: history,
                      targetWeightKg: profile?.targetWeightKg,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              SectionTitle('Lịch sử thay đổi cân nặng (${history.length})'),
              const SizedBox(height: 10),
              if (history.isEmpty)
                SmartCookEmptyState(
                  title: 'Chưa có lịch sử cân nặng',
                  description: 'Nhấn "Cập nhật cân nặng" để bắt đầu theo dõi biểu đồ theo thời gian.',
                  icon: 'scale',
                  actionLabel: 'Ghi nhận cân nặng đầu tiên',
                  onAction: _addWeight,
                )
              else
                ...history.reversed.map((entry) {
                  final delta = entry.deltaFromPreviousKg;
                  final deltaText = delta == null
                      ? 'Mốc đầu'
                      : '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)} kg';
                  final deltaColor = delta == null
                      ? c.textSecondary
                      : (delta == 0 ? c.textSecondary : (delta < 0 ? c.success : c.warning));

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SmartCookCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      borderRadius: SmartCookRadius.md,
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: c.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: SmartCookSvgIcon('scale', size: 20, color: c.primary),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '${entry.weightKg.toStringAsFixed(1)} kg',
                                      style: t.h3.copyWith(fontSize: 16),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: deltaColor.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        deltaText,
                                        style: t.caption.copyWith(
                                          color: deltaColor,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${DateFormat('dd/MM/yyyy').format(entry.recordedDate)}'
                                  '${entry.bmi != null ? ' • BMI ${entry.bmi!.toStringAsFixed(1)}' : ''}',
                                  style: t.caption.copyWith(color: c.textSecondary),
                                ),
                                if (entry.note != null && entry.note!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    entry.note!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.caption.copyWith(color: c.textSecondary),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Xóa mốc cân nặng',
                            onPressed: _busy ? null : () => _deleteEntry(entry),
                            icon: SmartCookSvgIcon('trash', size: 18, color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.caption.copyWith(color: c.textSecondary)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.label.copyWith(
              fontSize: 15,
              color: highlight ? c.primary : c.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

Color bmiStatusColor(SmartCookColors c, String code) {
  switch (code) {
    case 'underweight':
      return const Color(0xFF2B7DE9);
    case 'normal':
      return c.success;
    case 'overweight':
      return c.warning;
    case 'obese':
      return c.error;
    case 'child_not_applicable':
      return c.warning;
    default:
      return c.primary;
  }
}

/// Thanh biểu thị 4 ngưỡng BMI chuẩn WHO cho người trưởng thành (<18.5 | 18.5-24.9 | 25-29.9 | >=30).
class BmiGaugeBar extends StatelessWidget {
  const BmiGaugeBar({
    super.key,
    required this.bmi,
    this.showLegend = false,
  });

  final double bmi;
  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    // Map khoảng BMI 14..38 sang tỷ lệ 0.0..1.0 trên thanh chia 4 đoạn
    final clamped = bmi.clamp(14.0, 38.0);
    final fraction = (clamped - 14.0) / 24.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (ctx, box) {
            final width = box.maxWidth;
            final indicatorX = (width * fraction).clamp(8.0, math.max(8.0, width - 8.0));
            return Column(
              children: [
                SizedBox(
                  height: 14,
                  width: width,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: indicatorX - 6,
                        top: 0,
                        child: CustomPaint(
                          size: const Size(12, 10),
                          painter: _TrianglePointerPainter(c.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    height: 12,
                    child: Row(
                      children: [
                        // 14..18.5 (4.5 / 24)
                        Expanded(flex: 45, child: Container(color: const Color(0xFF2B7DE9))),
                        // 18.5..25.0 (6.5 / 24)
                        Expanded(flex: 65, child: Container(color: c.success)),
                        // 25.0..30.0 (5.0 / 24)
                        Expanded(flex: 50, child: Container(color: c.warning)),
                        // 30.0..38.0 (8.0 / 24)
                        Expanded(flex: 80, child: Container(color: c.error)),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('14', style: t.caption.copyWith(fontSize: 10, color: c.textSecondary)),
            Text('18.5', style: t.caption.copyWith(fontSize: 10, color: c.textSecondary)),
            Text('25.0', style: t.caption.copyWith(fontSize: 10, color: c.textSecondary)),
            Text('30.0', style: t.caption.copyWith(fontSize: 10, color: c.textSecondary)),
            Text('38+', style: t.caption.copyWith(fontSize: 10, color: c.textSecondary)),
          ],
        ),
        if (showLegend) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              const _LegendDot(color: Color(0xFF2B7DE9), label: 'Thiếu cân (<18.5)'),
              _LegendDot(color: c.success, label: 'Bình thường (18.5–24.9)'),
              _LegendDot(color: c.warning, label: 'Thừa cân (25–29.9)'),
              _LegendDot(color: c.error, label: 'Béo phì (≥30)'),
            ],
          ),
        ],
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    final c = context.scColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: t.caption.copyWith(fontSize: 11, color: c.textSecondary)),
      ],
    );
  }
}

class _TrianglePointerPainter extends CustomPainter {
  _TrianglePointerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TrianglePointerPainter oldDelegate) => oldDelegate.color != color;
}

/// Biểu đồ đường thể hiện xu hướng cân nặng theo thời gian (CustomPainter nhẹ, đồng bộ Theme).
class WeightHistoryChart extends StatelessWidget {
  const WeightHistoryChart({
    super.key,
    required this.entries,
    this.targetWeightKg,
  });

  final List<WeightHistoryEntry> entries;
  final double? targetWeightKg;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    if (entries.isEmpty) {
      return SizedBox(
        height: 150,
        child: Center(
          child: Text(
            'Chưa có dữ liệu biểu đồ. Hãy ghi nhận mốc cân nặng đầu tiên.',
            textAlign: TextAlign.center,
            style: t.bodySmall.copyWith(color: c.textSecondary),
          ),
        ),
      );
    }

    // Hiển thị tối đa 14 mốc gần nhất cho dễ đọc trên màn hình điện thoại
    final visible = entries.length > 14 ? entries.sublist(entries.length - 14) : entries;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 190,
          width: double.infinity,
          child: CustomPaint(
            painter: _WeightChartPainter(
              entries: visible,
              targetWeightKg: targetWeightKg,
              lineColor: c.primary,
              fillColor: c.primary.withValues(alpha: 0.14),
              gridColor: c.divider,
              labelColor: c.textSecondary,
              surfaceColor: c.surface,
              targetColor: c.accent,
            ),
          ),
        ),
        if (targetWeightKg != null) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Container(width: 14, height: 2, color: c.accent),
              const SizedBox(width: 6),
              Text(
                'Đường mục tiêu: ${targetWeightKg!.toStringAsFixed(1)} kg',
                style: t.caption.copyWith(color: c.textSecondary),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _WeightChartPainter extends CustomPainter {
  _WeightChartPainter({
    required this.entries,
    required this.targetWeightKg,
    required this.lineColor,
    required this.fillColor,
    required this.gridColor,
    required this.labelColor,
    required this.surfaceColor,
    required this.targetColor,
  });

  final List<WeightHistoryEntry> entries;
  final double? targetWeightKg;
  final Color lineColor;
  final Color fillColor;
  final Color gridColor;
  final Color labelColor;
  final Color surfaceColor;
  final Color targetColor;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 42.0;
    const rightPad = 14.0;
    const topPad = 16.0;
    const bottomPad = 28.0;

    final chartW = math.max(1.0, size.width - leftPad - rightPad);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);

    double minW = entries.map((e) => e.weightKg).reduce(math.min);
    double maxW = entries.map((e) => e.weightKg).reduce(math.max);
    if (targetWeightKg != null) {
      minW = math.min(minW, targetWeightKg!);
      maxW = math.max(maxW, targetWeightKg!);
    }
    if ((maxW - minW).abs() < 1.0) {
      minW -= 1.5;
      maxW += 1.5;
    } else {
      final pad = (maxW - minW) * 0.18;
      minW = math.max(0.0, minW - pad);
      maxW += pad;
    }
    final range = math.max(0.5, maxW - minW);

    double yFor(double w) => topPad + chartH - ((w - minW) / range) * chartH;
    double xFor(int idx) => entries.length == 1
        ? leftPad + chartW / 2
        : leftPad + (idx / (entries.length - 1)) * chartW;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    // 3 đường lưới ngang + nhãn kg trục Y
    for (int i = 0; i <= 2; i++) {
      final frac = i / 2.0;
      final val = minW + range * (1 - frac);
      final y = topPad + chartH * frac;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - rightPad, y), gridPaint);
      _drawText(
        canvas,
        val.toStringAsFixed(1),
        Offset(2, y - 6),
        labelColor,
        10,
      );
    }

    // Đường mục tiêu nét đứt (nếu có)
    if (targetWeightKg != null) {
      final ty = yFor(targetWeightKg!);
      final targetPaint = Paint()
        ..color = targetColor
        ..strokeWidth = 1.4;
      double x = leftPad;
      while (x < size.width - rightPad) {
        final end = math.min(x + 6, size.width - rightPad);
        canvas.drawLine(Offset(x, ty), Offset(end, ty), targetPaint);
        x += 10;
      }
    }

    final points = <Offset>[];
    for (int i = 0; i < entries.length; i++) {
      points.add(Offset(xFor(i), yFor(entries[i].weightKg)));
    }

    if (points.length >= 2) {
      final fillPath = Path()..moveTo(points.first.dx, topPad + chartH);
      for (final p in points) {
        fillPath.lineTo(p.dx, p.dy);
      }
      fillPath
        ..lineTo(points.last.dx, topPad + chartH)
        ..close();
      canvas.drawPath(fillPath, Paint()..color = fillColor);

      final linePath = Path()..moveTo(points.first.dx, points.first.dy);
      for (int i = 1; i < points.length; i++) {
        linePath.lineTo(points[i].dx, points[i].dy);
      }
      canvas.drawPath(
        linePath,
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Chấm tròn & nhãn ngày trên trục X
    final dotFill = Paint()..color = surfaceColor;
    final dotStroke = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;

    final labelStep = math.max(1, (entries.length / 4).ceil());
    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      canvas.drawCircle(p, 4.5, dotFill);
      canvas.drawCircle(p, 4.5, dotStroke);

      final showLabel = i == 0 || i == points.length - 1 || i % labelStep == 0;
      if (showLabel) {
        final dText = DateFormat('dd/MM').format(entries[i].recordedDate);
        final dx = (p.dx - 14).clamp(leftPad - 4, size.width - rightPad - 28);
        _drawText(canvas, dText, Offset(dx, topPad + chartH + 8), labelColor, 10);
      }
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset, Color color, double fontSize) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: FontWeight.w500),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _WeightChartPainter oldDelegate) =>
      oldDelegate.entries != entries ||
      oldDelegate.targetWeightKg != targetWeightKg ||
      oldDelegate.lineColor != lineColor;
}

/// Hộp thoại/BottomSheet ghi nhận mốc cân nặng mới (kiểm tra > 0 và ngày <= hôm nay).
Future<HealthOverviewData?> showAddWeightSheet({
  required BuildContext context,
  required NutritionApi nutritionApi,
  double? initialWeightKg,
}) {
  return showModalBottomSheet<HealthOverviewData>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddWeightSheet(
      nutritionApi: nutritionApi,
      initialWeightKg: initialWeightKg,
    ),
  );
}

class _AddWeightSheet extends StatefulWidget {
  const _AddWeightSheet({
    required this.nutritionApi,
    this.initialWeightKg,
  });

  final NutritionApi nutritionApi;
  final double? initialWeightKg;

  @override
  State<_AddWeightSheet> createState() => _AddWeightSheetState();
}

class _AddWeightSheetState extends State<_AddWeightSheet> {
  late final TextEditingController _weightCtrl;
  final _noteCtrl = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(
      text: widget.initialWeightKg != null ? widget.initialWeightKg!.toStringAsFixed(1) : '',
    );
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit() async {
    final parsed = double.tryParse(_weightCtrl.text.trim().replaceAll(',', '.'));
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      setState(() => _error = 'Cân nặng phải lớn hơn 0 kg.');
      return;
    }
    if (parsed < 2 || parsed > 400) {
      setState(() => _error = 'Cân nặng hợp lệ nằm trong khoảng 2 – 400 kg.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final res = await widget.nutritionApi.addWeightEntry(
        weightKg: parsed,
        recordedDate: _selectedDate,
        note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context, res);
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
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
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
            Text('Cập nhật cân nặng', style: t.h2),
            const SizedBox(height: 4),
            Text(
              'Ghi nhận mốc cân nặng để vẽ biểu đồ tiến trình và tự động cập nhật BMI.',
              style: t.bodySmall.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 16),
            SmartCookTextField(
              controller: _weightCtrl,
              label: 'Cân nặng (kg)',
              hint: 'VD: 55.8',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(SmartCookRadius.md),
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: c.surfaceSecondary,
                  borderRadius: BorderRadius.circular(SmartCookRadius.md),
                  border: Border.all(color: c.divider),
                ),
                child: Row(
                  children: [
                    SmartCookSvgIcon('calendar', size: 18, color: c.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Ngày ghi nhận: ${DateFormat('dd/MM/yyyy').format(_selectedDate)}',
                        style: t.bodyMedium,
                      ),
                    ),
                    Text('Đổi ngày', style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SmartCookTextField(
              controller: _noteCtrl,
              label: 'Ghi chú (tùy chọn)',
              hint: 'VD: Cân buổi sáng trước khi ăn',
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: t.bodySmall.copyWith(color: c.error, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 16),
            SmartCookButton(
              label: 'Lưu mốc cân nặng',
              icon: 'check',
              loading: _saving,
              onPressed: _saving ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
