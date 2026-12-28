import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../services/image_capture.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import '../widgets/smartcook_media_cache.dart';

class _IngredientDraft {
  final nameCtrl = TextEditingController();
  final amountCtrl = TextEditingController(text: '1');
  final unitCtrl = TextEditingController(text: 'phần');

  void dispose() {
    nameCtrl.dispose();
    amountCtrl.dispose();
    unitCtrl.dispose();
  }
}

/// Bottom sheet đăng công thức nấu ăn mới (gắn với tài khoản đang đăng nhập).
class CreateRecipeSheet extends StatefulWidget {
  const CreateRecipeSheet({super.key, required this.state});
  final AppState state;

  @override
  State<CreateRecipeSheet> createState() => _CreateRecipeSheetState();
}

class _CreateRecipeSheetState extends State<CreateRecipeSheet> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _prepMinutesCtrl = TextEditingController(text: '10');
  final _cookMinutesCtrl = TextEditingController(text: '15');
  final _servingsCtrl = TextEditingController(text: '2');
  final _costCtrl = TextEditingController(text: '60000');
  final ImagePicker _picker = ImagePicker();

  final List<_IngredientDraft> _ingredients = [_IngredientDraft(), _IngredientDraft()];
  final List<TextEditingController> _stepCtrls = [
    TextEditingController(),
    TextEditingController(),
  ];

  String _category = 'Bữa tối';
  String _difficulty = 'Dễ';
  String _privacyKey = 'public';
  bool _unknownCost = false;
  XFile? _imageFile;
  Uint8List? _imageBytes;
  bool _submitting = false;
  String? _error;

  static const _categories = ['Bữa sáng', 'Bữa trưa', 'Bữa tối', 'Món chay'];
  static const _difficulties = ['Dễ', 'Trung bình', 'Khó'];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _prepMinutesCtrl.dispose();
    _cookMinutesCtrl.dispose();
    _servingsCtrl.dispose();
    _costCtrl.dispose();
    for (final ing in _ingredients) {
      ing.dispose();
    }
    for (final st in _stepCtrls) {
      st.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await pickSmartCookImage(context, _picker, source: source);
      if (file == null || !mounted) return;
      final bytes = await SmartCookMediaCache.cacheXFile(file);
      if (!mounted) return;
      setState(() {
        _imageFile = file;
        _imageBytes = bytes;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Không thể mở ảnh. Vui lòng thử chọn ảnh từ thư viện.');
    }
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Tên món ăn phải có ít nhất 2 ký tự.');
      return;
    }

    final parsedIngs = <RecipeIngredient>[];
    for (final d in _ingredients) {
      final n = d.nameCtrl.text.trim();
      if (n.isEmpty) continue;
      final amt = double.tryParse(d.amountCtrl.text.trim().replaceAll(',', '.')) ?? 1.0;
      final unit = d.unitCtrl.text.trim().isEmpty ? 'phần' : d.unitCtrl.text.trim();
      parsedIngs.add(RecipeIngredient(n, amt > 0 ? amt : 1.0, unit));
    }
    if (parsedIngs.isEmpty) {
      setState(() => _error = 'Vui lòng nhập ít nhất 1 nguyên liệu.');
      return;
    }

    final parsedSteps = _stepCtrls
        .map((s) => s.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parsedSteps.isEmpty) {
      setState(() => _error = 'Vui lòng nhập ít nhất 1 bước thực hiện.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final prepMin = int.tryParse(_prepMinutesCtrl.text.trim()) ?? 10;
      final cookMin = int.tryParse(_cookMinutesCtrl.text.trim()) ?? 15;
      final created = await widget.state.createUserRecipe(
        name: name,
        category: _category,
        minutes: (prepMin + cookMin).clamp(1, 600),
        prepMinutes: prepMin.clamp(0, 300),
        cookMinutes: cookMin.clamp(1, 600),
        difficulty: _difficulty,
        cost: _unknownCost ? 0 : (int.tryParse(_costCtrl.text.trim()) ?? 0),
        servings: int.tryParse(_servingsCtrl.text.trim()) ?? 2,
        description: _descCtrl.text.trim(),
        ingredients: parsedIngs,
        steps: parsedSteps,
        imageFile: _imageFile,
        privacy: _privacyKey,
      );
      if (!mounted) return;
      Navigator.pop(context, created);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    return SmartCookGlassSheetContainer(
      maxHeightFactor: 0.92,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Đăng công thức nấu ăn', style: t.h2),
              ),
              IconButton(
                onPressed: _submitting ? null : () => Navigator.pop(context),
                icon: const SmartCookSvgIcon('close', size: 20),
              ),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 14, bottom: 16),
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
                  const SizedBox(height: 12),
                ],
                SmartCookTextField(
                  controller: _nameCtrl,
                  label: 'Tên món ăn *',
                  hint: 'Ví dụ: Thịt kho trứng cút',
                  prefixIcon: 'recipe',
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _category,
                        decoration: const InputDecoration(labelText: 'Danh mục'),
                        items: _categories.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                        onChanged: (v) => setState(() => _category = v ?? _category),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _difficulty,
                        decoration: const InputDecoration(labelText: 'Độ khó'),
                        items: _difficulties.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                        onChanged: (v) => setState(() => _difficulty = v ?? _difficulty),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SmartCookTextField(
                        controller: _prepMinutesCtrl,
                        label: 'Chuẩn bị (phút)',
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SmartCookTextField(
                        controller: _cookMinutesCtrl,
                        label: 'Nấu (phút)',
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SmartCookTextField(
                        controller: _servingsCtrl,
                        label: 'Khẩu phần mặc định',
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SmartCookTextField(
                        controller: _costCtrl,
                        enabled: !_unknownCost,
                        label: _unknownCost ? 'Chưa rõ chi phí' : 'Chi phí dự kiến (đ)',
                        hint: 'Để trống nếu chưa rõ',
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      ),
                    ),
                  ],
                ),
                CheckboxListTile(
                  value: _unknownCost,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text('Chưa rõ chi phí ước lượng', style: t.bodySmall),
                  onChanged: (v) {
                    setState(() {
                      _unknownCost = v ?? false;
                      if (_unknownCost) _costCtrl.clear();
                    });
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _privacyKey,
                  decoration: const InputDecoration(labelText: 'Quyền hiển thị'),
                  items: const [
                    DropdownMenuItem(value: 'public', child: Text('Công khai (mọi người đều xem được)')),
                    DropdownMenuItem(value: 'private', child: Text('Chỉ mình tôi')),
                  ],
                  onChanged: (v) => setState(() => _privacyKey = v ?? _privacyKey),
                ),
                const SizedBox(height: 12),
                SmartCookTextField(
                  controller: _descCtrl,
                  label: 'Mô tả ngắn',
                  hint: 'Hương vị đặc trưng hoặc mẹo nhỏ cho món ăn...',
                  minLines: 2,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 14),
                Text('Ảnh món ăn (tùy chọn)', style: t.label),
                const SizedBox(height: 8),
                if (_imageBytes != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _imageBytes!,
                      height: 150,
                      width: double.infinity,
                      cacheHeight: 360,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Chọn từ thư viện'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: const Text('Chụp ảnh'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: Text('Nguyên liệu *', style: t.label)),
                    TextButton.icon(
                      onPressed: () => setState(() => _ingredients.add(_IngredientDraft())),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Thêm'),
                    ),
                  ],
                ),
                ...List.generate(_ingredients.length, (i) {
                  final ing = _ingredients[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: SmartCookTextField(
                            controller: ing.nameCtrl,
                            label: 'Tên nguyên liệu',
                            hint: 'vd: Thịt ba chỉ',
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: SmartCookTextField(
                            controller: ing.amountCtrl,
                            label: 'SL',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: SmartCookTextField(
                            controller: ing.unitCtrl,
                            label: 'Đơn vị',
                            hint: 'g',
                          ),
                        ),
                        if (_ingredients.length > 1)
                          IconButton(
                            onPressed: () => setState(() {
                              ing.dispose();
                              _ingredients.removeAt(i);
                            }),
                            icon: SmartCookSvgIcon('close', size: 16, color: c.textSecondary),
                          ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: Text('Các bước thực hiện *', style: t.label)),
                    TextButton.icon(
                      onPressed: () => setState(() => _stepCtrls.add(TextEditingController())),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Thêm bước'),
                    ),
                  ],
                ),
                ...List.generate(_stepCtrls.length, (i) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SmartCookTextField(
                            controller: _stepCtrls[i],
                            label: 'Bước ${i + 1}',
                            hint: 'Mô tả thao tác chế biến...',
                            minLines: 1,
                            maxLines: 3,
                            textCapitalization: TextCapitalization.sentences,
                          ),
                        ),
                        if (_stepCtrls.length > 1)
                          IconButton(
                            onPressed: () => setState(() {
                              _stepCtrls[i].dispose();
                              _stepCtrls.removeAt(i);
                            }),
                            icon: SmartCookSvgIcon('close', size: 16, color: c.textSecondary),
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          SmartCookButton(
            label: 'Đăng công thức',
            icon: 'check',
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}
