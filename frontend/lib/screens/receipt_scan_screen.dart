import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import '../widgets/scan_overlay.dart';

String _formatVnd(int amount) {
  final s = amount.abs().toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    final posFromRight = s.length - i;
    buf.write(s[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) buf.write('.');
  }
  return '${amount < 0 ? '-' : ''}${buf.toString()} đ';
}

class _EditableReceiptLine {
  _EditableReceiptLine({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.priceVnd,
    required this.category,
    required this.shelfLifeDays,
    this.imageUrl,
    this.selected = true,
  });

  String name;
  double quantity;
  String unit;
  int priceVnd;
  String category;
  int shelfLifeDays;
  String? imageUrl;
  bool selected;

  Map<String, dynamic> toPayload() => {
        'name': name,
        'quantity': quantity,
        'unit': unit,
        'priceVnd': priceVnd,
        'category': category,
        'shelfLifeDays': shelfLifeDays,
        'selected': selected,
        if (imageUrl != null && imageUrl!.isNotEmpty) 'imageUrl': imageUrl,
      };
}

class ReceiptScanScreen extends StatefulWidget {
  const ReceiptScanScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ReceiptScanScreen> createState() => _ReceiptScanScreenState();
}

class _ReceiptScanScreenState extends State<ReceiptScanScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _storeCtrl = TextEditingController(text: 'Siêu thị / Chợ');

  bool _scanning = false;
  bool _saving = false;
  bool _loadingHistory = false;
  bool _importToFridge = true;
  bool _syncShoppingExpense = true;
  Uint8List? _scanningImageBytes;
  String? _statusMessage;
  String? _errorMessage;
  String _purchaseDate = DateTime.now().toIso8601String().substring(0, 10);
  final List<_EditableReceiptLine> _lines = [];
  List<Map<String, dynamic>> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _storeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    if (!widget.state.api.isConfigured || !widget.state.isLoggedIn) return;
    setState(() => _loadingHistory = true);
    try {
      final list = await widget.state.kitchenApi.getReceipts();
      if (mounted) {
        setState(() => _history = list);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  Future<void> _pickAndScan(ImageSource source) async {
    if (_scanning) return;
    final XFile? file = await _picker.pickImage(source: source, imageQuality: 88, maxWidth: 1600);
    if (file == null || !mounted) return;
    Uint8List? imgBytes;
    try {
      imgBytes = await file.readAsBytes();
    } catch (_) {}
    if (!mounted) return;

    setState(() {
      _scanning = true;
      _scanningImageBytes = imgBytes;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
        final res = await widget.state.kitchenApi.scanReceipt(file);
        final store = (res['storeName'] ?? 'Siêu thị / Chợ').toString();
        final pDate = (res['purchaseDate'] ?? _purchaseDate).toString();
        final rawItems = (res['items'] as List<dynamic>? ?? []);
        final parsed = <_EditableReceiptLine>[];
        for (final item in rawItems) {
          if (item is! Map) continue;
          parsed.add(
            _EditableReceiptLine(
              name: (item['name'] ?? '').toString(),
              quantity: (item['quantity'] as num?)?.toDouble() ?? 1.0,
              unit: (item['unit'] ?? 'phần').toString(),
              priceVnd: (item['priceVnd'] as num?)?.toInt() ?? 0,
              category: (item['category'] ?? 'Thực phẩm').toString(),
              shelfLifeDays: (item['shelfLifeDays'] as num?)?.toInt() ?? 5,
              imageUrl: item['imageUrl']?.toString(),
              selected: item['selected'] != false,
            ),
          );
        }
        if (!mounted) return;
        setState(() {
          _storeCtrl.text = store;
          if (pDate.isNotEmpty) _purchaseDate = pDate;
          _lines
            ..clear()
            ..addAll(parsed);
          _statusMessage = res['message']?.toString() ?? 'Đã đọc xong hóa đơn.';
        });
      } else {
        // Offline / Demo fallback mẫu giúp kiểm thử trực tiếp trên máy chưa đăng nhập API
        if (!mounted) return;
        setState(() {
          _storeCtrl.text = 'WinMart (Bản xem trước)';
          _lines
            ..clear()
            ..addAll([
              _EditableReceiptLine(
                name: 'Thịt ba chỉ heo',
                quantity: 500,
                unit: 'g',
                priceVnd: 75000,
                category: 'Thịt & Hải sản',
                shelfLifeDays: 3,
              ),
              _EditableReceiptLine(
                name: 'Cà chua bi',
                quantity: 1,
                unit: 'hộp',
                priceVnd: 24000,
                category: 'Rau củ',
                shelfLifeDays: 5,
              ),
              _EditableReceiptLine(
                name: 'Sữa tươi không đường',
                quantity: 1,
                unit: 'hộp',
                priceVnd: 34000,
                category: 'Sữa & Đồ uống',
                shelfLifeDays: 7,
              ),
            ]);
          _statusMessage = 'Chế độ ngoại tuyến: đã tạo mẫu mặt hàng từ hóa đơn để bạn chỉnh sửa và lưu.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _statusMessage = null;
      });
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _addManualLineDialog({_EditableReceiptLine? editing, int? index}) async {
    final result = await showDialog<_ManualLineDraft>(
      context: context,
      builder: (_) => _ManualReceiptLineDialog(editing: editing),
    );

    if (result != null && result.name.isNotEmpty && mounted) {
      setState(() {
        final next = _EditableReceiptLine(
          name: result.name,
          quantity: result.quantity,
          unit: result.unit,
          priceVnd: result.priceVnd,
          category: editing?.category ?? 'Thực phẩm',
          shelfLifeDays: result.shelfLifeDays,
          imageUrl: editing?.imageUrl,
          selected: true,
        );
        if (index != null) {
          _lines[index] = next;
        } else {
          _lines.add(next);
        }
      });
    }
  }

  int get _selectedTotalVnd => _lines
      .where((e) => e.selected)
      .fold<int>(0, (sum, e) => sum + e.priceVnd);

  Future<void> _confirmSave() async {
    final chosen = _lines.where((e) => e.selected && e.name.trim().isNotEmpty).toList();
    if (chosen.isEmpty || _saving) return;

    setState(() => _saving = true);
    try {
      String summaryMsg;
      if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
        final res = await widget.state.kitchenApi.confirmReceipt(
          storeName: _storeCtrl.text.trim().isEmpty ? 'Siêu thị / Chợ' : _storeCtrl.text.trim(),
          purchaseDate: _purchaseDate,
          totalAmountVnd: _selectedTotalVnd,
          items: chosen.map((e) => e.toPayload()).toList(),
          importToFridge: _importToFridge,
          syncToShoppingExpense: _syncShoppingExpense,
        );
        await widget.state.syncAllFromServer();
        await _loadHistory();
        summaryMsg = res['message']?.toString() ?? 'Đã lưu hóa đơn thành công!';
      } else {
        final now = DateTime.now();
        for (final line in chosen) {
          if (_importToFridge) {
            await widget.state.addFridgeItem(
              FridgeItem(
                id: 'rc-${now.microsecondsSinceEpoch}-${line.name.hashCode}',
                name: line.name,
                quantity: line.quantity,
                unit: line.unit,
                category: line.category,
                addedDate: now,
                expiry: now.add(Duration(days: line.shelfLifeDays)),
              ),
            );
          }
          if (_syncShoppingExpense) {
            await widget.state.addShoppingItem(
              line.name,
              line.quantity,
              line.unit,
              line.priceVnd,
              sourceNote: 'Hóa đơn: ${_storeCtrl.text.trim()}',
            );
          }
        }
        summaryMsg = 'Đã nhập ${chosen.length} món (${_formatVnd(_selectedTotalVnd)}) vào Tủ lạnh & Đi chợ!';
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(summaryMsg)));
      setState(() {
        _lines.clear();
        _statusMessage = summaryMsg;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final selectedCount = _lines.where((e) => e.selected).length;

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Quét hóa đơn siêu thị'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
        children: [
          LiquidGlassBox(
            level: LiquidGlassLevel.standard,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: SmartCookSvgIcon('scan', size: 22, color: c.primary),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('OCR Hóa đơn SmartCook AI', style: t.h3),
                          const SizedBox(height: 2),
                          Text(
                            'Tự tách tên thực phẩm, số lượng, giá tiền để nhập vào Tủ lạnh & đối soát Đi chợ.',
                            style: t.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: SmartCookButton(
                        label: _scanning ? 'Đang đọc...' : 'Chụp hóa đơn',
                        icon: 'camera',
                        height: 44,
                        loading: _scanning,
                        onPressed: _scanning ? null : () => _pickAndScan(ImageSource.camera),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SmartCookButton(
                        label: 'Chọn ảnh bill',
                        icon: 'image',
                        secondary: true,
                        height: 44,
                        onPressed: _scanning ? null : () => _pickAndScan(ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const ValueKey('receipt-add-manual-btn'),
                    onPressed: () => _addManualLineDialog(),
                    icon: SmartCookSvgIcon('plus', size: 16, color: c.primary),
                    label: Text(
                      'Thêm dòng món thủ công từ hóa đơn giấy',
                      style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_scanning) ...[
            const SizedBox(height: 14),
            SmartCookScanOverlay(
              key: const ValueKey('receipt-scan-overlay'),
              mode: SmartCookScanMode.receipt,
              imageBytes: _scanningImageBytes,
            ),
          ] else if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            SmartCookCard(
              backgroundColor: c.error.withValues(alpha: 0.12),
              borderColor: c.error.withValues(alpha: 0.45),
              padding: const EdgeInsets.all(12),
              child: Text(_errorMessage!, style: t.bodySmall.copyWith(color: c.error)),
            ),
          ] else if (_statusMessage != null) ...[
            const SizedBox(height: 12),
            SmartCookCard(
              backgroundColor: c.primarySoft,
              borderColor: c.primary.withValues(alpha: 0.35),
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  if (_scanningImageBytes != null && _scanningImageBytes!.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        _scanningImageBytes!,
                        width: 46,
                        height: 46,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(_statusMessage!, style: t.bodySmall.copyWith(color: c.primaryDeep)),
                  ),
                ],
              ),
            ),
          ],
          if (_lines.isNotEmpty) ...[
            const SizedBox(height: 16),
            SmartCookCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _storeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Cửa hàng / Siêu thị',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeTrackColor: c.primary,
                    value: _importToFridge,
                    onChanged: (v) => setState(() => _importToFridge = v),
                    title: Text('Nhập hàng loạt vào Tủ lạnh AI', style: t.label),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeTrackColor: c.primary,
                    value: _syncShoppingExpense,
                    onChanged: (v) => setState(() => _syncShoppingExpense = v),
                    title: Text('Đối soát chi tiêu thực tế sang Đi chợ', style: t.label),
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Đã chọn $selectedCount/${_lines.length} món', style: t.label),
                      Text(
                        _formatVnd(_selectedTotalVnd),
                        style: t.h3.copyWith(color: c.primary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (int i = 0; i < _lines.length; i++) ...[
              AnimatedScanResultTile(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SmartCookCard(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _lines[i].selected,
                          activeColor: c.primary,
                          onChanged: (v) => setState(() => _lines[i].selected = v == true),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_lines[i].name, style: t.label),
                              Text(
                                '${_lines[i].quantity} ${_lines[i].unit} • HSD ~${_lines[i].shelfLifeDays} ngày • ${_lines[i].category}',
                                style: t.caption,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          _formatVnd(_lines[i].priceVnd),
                          style: t.label.copyWith(color: c.primary),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _addManualLineDialog(editing: _lines[i], index: i),
                          icon: SmartCookSvgIcon('edit', size: 16, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            SmartCookButton(
              key: const ValueKey('receipt-confirm-btn'),
              label: _saving
                  ? 'Đang đồng bộ...'
                  : 'Lưu $selectedCount món (${_formatVnd(_selectedTotalVnd)})',
              icon: 'check',
              loading: _saving,
              onPressed: selectedCount == 0 || _saving ? null : _confirmSave,
            ),
          ],
          const SizedBox(height: 22),
          const SectionTitle('Lịch sử hóa đơn gần đây'),
          const SizedBox(height: 10),
          if (_loadingHistory)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          else if (_history.isEmpty)
            const SmartCookEmptyState(
              title: 'Chưa có hóa đơn nào được lưu',
              description: 'Chụp hóa đơn siêu thị hoặc thêm các món vừa mua để theo dõi giá và hạn sử dụng.',
              icon: 'receipt',
            )
          else
            ..._history.map(
              (h) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SmartCookCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      SmartCookSvgIcon('receipt', size: 20, color: c.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((h['storeName'] ?? 'Siêu thị').toString(), style: t.label),
                            Text(
                              '${h['purchaseDate'] ?? ''} • ${h['itemCount'] ?? 0} món',
                              style: t.caption,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _formatVnd((h['totalAmountVnd'] as num?)?.toInt() ?? 0),
                        style: t.label.copyWith(color: c.primary),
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

class _ManualLineDraft {
  const _ManualLineDraft({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.priceVnd,
    required this.shelfLifeDays,
  });

  final String name;
  final double quantity;
  final String unit;
  final int priceVnd;
  final int shelfLifeDays;
}

class _ManualReceiptLineDialog extends StatefulWidget {
  const _ManualReceiptLineDialog({this.editing});
  final _EditableReceiptLine? editing;

  @override
  State<_ManualReceiptLineDialog> createState() => _ManualReceiptLineDialogState();
}

class _ManualReceiptLineDialogState extends State<_ManualReceiptLineDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _daysCtrl;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _qtyCtrl = TextEditingController(text: e != null ? '${e.quantity}' : '1');
    _unitCtrl = TextEditingController(text: e?.unit ?? 'g');
    _priceCtrl = TextEditingController(text: e != null ? '${e.priceVnd}' : '25000');
    _daysCtrl = TextEditingController(text: e != null ? '${e.shelfLifeDays}' : '5');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _unitCtrl.dispose();
    _priceCtrl.dispose();
    _daysCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.editing == null ? 'Thêm dòng thực phẩm hóa đơn' : 'Sửa dòng thực phẩm'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Tên thực phẩm')),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Số lượng'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _unitCtrl,
                    decoration: const InputDecoration(labelText: 'Đơn vị'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Giá (VND)'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _daysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'HSD (ngày)'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
        ElevatedButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            final qty = double.tryParse(_qtyCtrl.text.replaceAll(',', '.').trim()) ?? 1.0;
            final unit = _unitCtrl.text.trim().isEmpty ? 'phần' : _unitCtrl.text.trim();
            final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;
            final days = (int.tryParse(_daysCtrl.text.trim()) ?? 5).clamp(1, 365);
            Navigator.pop(
              context,
              _ManualLineDraft(
                name: name,
                quantity: qty > 0 ? qty : 1,
                unit: unit,
                priceVnd: price < 0 ? 0 : price,
                shelfLifeDays: days,
              ),
            );
          },
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
