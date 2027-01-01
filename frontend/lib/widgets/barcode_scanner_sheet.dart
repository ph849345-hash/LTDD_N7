import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../models/nutrition_models.dart';
import '../services/api_service.dart';
import '../services/image_capture.dart';
import '../services/kitchen_platform_service.dart';
import '../services/nutrition_api.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'liquid_glass.dart';
import 'post_media_viewer.dart';
import 'scan_overlay.dart';
import 'sc_icon.dart';

/// Dữ liệu chuẩn 18 sản phẩm Việt Nam đồng bộ với Flyway V37 để chạy offline 100%.
const Map<String, Map<String, dynamic>> kOfflineSeededBarcodes = {
  '8934673100124': {
    'barcode': '8934673100124',
    'name': 'Sữa tươi tiệt trùng ít đường Vinamilk 1L',
    'brand': 'Vinamilk',
    'category': 'Sữa & Đồ uống',
    'unit': 'hộp',
    'defaultQuantity': 1.0,
    'weightGrams': 1000.0,
    'shelfLifeDays': 14,
    'caloriesPer100g': 62.0,
    'proteinPer100g': 3.0,
    'carbPer100g': 5.2,
    'fatPer100g': 3.2,
    'fiberPer100g': 0.0,
    'sugarPer100g': 4.8,
    'sodiumMgPer100g': 45.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8935217400018': {
    'barcode': '8935217400018',
    'name': 'Sữa tươi TH true MILK nguyên chất 1L',
    'brand': 'TH true MILK',
    'category': 'Sữa & Đồ uống',
    'unit': 'hộp',
    'defaultQuantity': 1.0,
    'weightGrams': 1000.0,
    'shelfLifeDays': 14,
    'caloriesPer100g': 60.0,
    'proteinPer100g': 3.0,
    'carbPer100g': 4.7,
    'fatPer100g': 3.3,
    'fiberPer100g': 0.0,
    'sugarPer100g': 4.7,
    'sodiumMgPer100g': 42.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8934673501129': {
    'barcode': '8934673501129',
    'name': 'Sữa chua có đường Vinamilk (lốc 4 hộp)',
    'brand': 'Vinamilk',
    'category': 'Sữa & Đồ uống',
    'unit': 'lốc',
    'defaultQuantity': 1.0,
    'weightGrams': 400.0,
    'shelfLifeDays': 14,
    'caloriesPer100g': 98.0,
    'proteinPer100g': 3.5,
    'carbPer100g': 14.5,
    'fatPer100g': 2.8,
    'fiberPer100g': 0.0,
    'sugarPer100g': 12.0,
    'sodiumMgPer100g': 55.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8936036740118': {
    'barcode': '8936036740118',
    'name': 'Trứng gà tươi Ba Huân (hộp 10 quả)',
    'brand': 'Ba Huân',
    'category': 'Thực phẩm',
    'unit': 'hộp',
    'defaultQuantity': 10.0,
    'weightGrams': 550.0,
    'shelfLifeDays': 14,
    'caloriesPer100g': 143.0,
    'proteinPer100g': 12.6,
    'carbPer100g': 0.7,
    'fatPer100g': 9.5,
    'fiberPer100g': 0.0,
    'sugarPer100g': 0.4,
    'sodiumMgPer100g': 142.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8934563138165': {
    'barcode': '8934563138165',
    'name': 'Mì ăn liền Hảo Hảo Tôm Chua Cay',
    'brand': 'Acecook',
    'category': 'Thực phẩm',
    'unit': 'gói',
    'defaultQuantity': 1.0,
    'weightGrams': 75.0,
    'shelfLifeDays': 150,
    'caloriesPer100g': 453.0,
    'proteinPer100g': 9.2,
    'carbPer100g': 65.0,
    'fatPer100g': 17.5,
    'fiberPer100g': 2.2,
    'sugarPer100g': 3.5,
    'sodiumMgPer100g': 1980.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8935049500544': {
    'barcode': '8935049500544',
    'name': 'Nước mắm Nam Ngư 500ml',
    'brand': 'Masan',
    'category': 'Gia vị',
    'unit': 'chai',
    'defaultQuantity': 1.0,
    'weightGrams': 500.0,
    'shelfLifeDays': 365,
    'caloriesPer100g': 42.0,
    'proteinPer100g': 7.5,
    'carbPer100g': 2.8,
    'fatPer100g': 0.0,
    'fiberPer100g': 0.0,
    'sugarPer100g': 2.0,
    'sodiumMgPer100g': 7400.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8934988010012': {
    'barcode': '8934988010012',
    'name': 'Dầu ăn đậu nành Simply 1L',
    'brand': 'Simply',
    'category': 'Gia vị',
    'unit': 'chai',
    'defaultQuantity': 1.0,
    'weightGrams': 920.0,
    'shelfLifeDays': 365,
    'caloriesPer100g': 884.0,
    'proteinPer100g': 0.0,
    'carbPer100g': 0.0,
    'fatPer100g': 100.0,
    'fiberPer100g': 0.0,
    'sugarPer100g': 0.0,
    'sodiumMgPer100g': 0.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8935049510093': {
    'barcode': '8935049510093',
    'name': 'Tương ớt Chin-Su 250g',
    'brand': 'Chin-Su',
    'category': 'Gia vị',
    'unit': 'chai',
    'defaultQuantity': 1.0,
    'weightGrams': 250.0,
    'shelfLifeDays': 180,
    'caloriesPer100g': 95.0,
    'proteinPer100g': 1.1,
    'carbPer100g': 21.5,
    'fatPer100g': 0.3,
    'fiberPer100g': 1.4,
    'sugarPer100g': 16.0,
    'sodiumMgPer100g': 1420.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8936017360113': {
    'barcode': '8936017360113',
    'name': 'Đậu hũ non Ichiban 300g',
    'brand': 'Ichiban',
    'category': 'Thực phẩm',
    'unit': 'hộp',
    'defaultQuantity': 1.0,
    'weightGrams': 300.0,
    'shelfLifeDays': 10,
    'caloriesPer100g': 58.0,
    'proteinPer100g': 5.8,
    'carbPer100g': 1.6,
    'fatPer100g': 3.1,
    'fiberPer100g': 0.5,
    'sugarPer100g': 0.6,
    'sodiumMgPer100g': 12.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8934822101121': {
    'barcode': '8934822101121',
    'name': 'Phô mai Con Bò Cười (hộp 8 miếng)',
    'brand': 'Bel',
    'category': 'Sữa & Đồ uống',
    'unit': 'hộp',
    'defaultQuantity': 1.0,
    'weightGrams': 112.0,
    'shelfLifeDays': 90,
    'caloriesPer100g': 232.0,
    'proteinPer100g': 10.5,
    'carbPer100g': 4.0,
    'fatPer100g': 19.0,
    'fiberPer100g': 0.0,
    'sugarPer100g': 4.0,
    'sodiumMgPer100g': 790.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8934601001125': {
    'barcode': '8934601001125',
    'name': 'Cá nục sốt cà 3 Cô Gái 155g',
    'brand': '3 Cô Gái',
    'category': 'Thịt & Hải sản',
    'unit': 'hộp',
    'defaultQuantity': 1.0,
    'weightGrams': 155.0,
    'shelfLifeDays': 365,
    'caloriesPer100g': 128.0,
    'proteinPer100g': 14.5,
    'carbPer100g': 3.2,
    'fatPer100g': 6.2,
    'fiberPer100g': 0.6,
    'sugarPer100g': 2.1,
    'sodiumMgPer100g': 480.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8934673600150': {
    'barcode': '8934673600150',
    'name': 'Sữa đậu nành Fami nguyên chất 200ml',
    'brand': 'Vinasoy',
    'category': 'Sữa & Đồ uống',
    'unit': 'hộp',
    'defaultQuantity': 1.0,
    'weightGrams': 200.0,
    'shelfLifeDays': 120,
    'caloriesPer100g': 54.0,
    'proteinPer100g': 2.7,
    'carbPer100g': 7.2,
    'fatPer100g': 1.6,
    'fiberPer100g': 0.4,
    'sugarPer100g': 6.2,
    'sodiumMgPer100g': 28.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8934572100127': {
    'barcode': '8934572100127',
    'name': 'Xúc xích tiệt trùng Vissan gói 5 cây',
    'brand': 'Vissan',
    'category': 'Thịt & Hải sản',
    'unit': 'gói',
    'defaultQuantity': 1.0,
    'weightGrams': 200.0,
    'shelfLifeDays': 60,
    'caloriesPer100g': 235.0,
    'proteinPer100g': 12.0,
    'carbPer100g': 9.5,
    'fatPer100g': 16.5,
    'fiberPer100g': 0.0,
    'sugarPer100g': 1.8,
    'sodiumMgPer100g': 860.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8934614011128': {
    'barcode': '8934614011128',
    'name': 'Đường tinh luyện Biên Hòa 1kg',
    'brand': 'Biên Hòa',
    'category': 'Gia vị',
    'unit': 'gói',
    'defaultQuantity': 1.0,
    'weightGrams': 1000.0,
    'shelfLifeDays': 365,
    'caloriesPer100g': 387.0,
    'proteinPer100g': 0.0,
    'carbPer100g': 99.8,
    'fatPer100g': 0.0,
    'fiberPer100g': 0.0,
    'sugarPer100g': 99.8,
    'sodiumMgPer100g': 1.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8935024110123': {
    'barcode': '8935024110123',
    'name': 'Nước tương Maggi đậu nành 300ml',
    'brand': 'Maggi',
    'category': 'Gia vị',
    'unit': 'chai',
    'defaultQuantity': 1.0,
    'weightGrams': 300.0,
    'shelfLifeDays': 365,
    'caloriesPer100g': 65.0,
    'proteinPer100g': 6.4,
    'carbPer100g': 9.2,
    'fatPer100g': 0.1,
    'fiberPer100g': 0.0,
    'sugarPer100g': 4.8,
    'sodiumMgPer100g': 5200.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8936079120015': {
    'barcode': '8936079120015',
    'name': 'Gạo thơm ST25 túi 5kg',
    'brand': 'SmartCook Rice',
    'category': 'Thực phẩm',
    'unit': 'túi',
    'defaultQuantity': 1.0,
    'weightGrams': 5000.0,
    'shelfLifeDays': 180,
    'caloriesPer100g': 354.0,
    'proteinPer100g': 7.2,
    'carbPer100g': 78.5,
    'fatPer100g': 0.8,
    'fiberPer100g': 1.1,
    'sugarPer100g': 0.1,
    'sodiumMgPer100g': 5.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8934743001122': {
    'barcode': '8934743001122',
    'name': 'Bột canh Hải Châu gói 190g',
    'brand': 'Hải Châu',
    'category': 'Gia vị',
    'unit': 'gói',
    'defaultQuantity': 1.0,
    'weightGrams': 190.0,
    'shelfLifeDays': 365,
    'caloriesPer100g': 58.0,
    'proteinPer100g': 2.1,
    'carbPer100g': 12.4,
    'fatPer100g': 0.1,
    'fiberPer100g': 0.0,
    'sugarPer100g': 5.2,
    'sodiumMgPer100g': 26000.0,
    'source': 'SmartCook Offline Catalog',
  },
  '8934588012126': {
    'barcode': '8934588012126',
    'name': 'Yến mạch cán dẹt nguyên chất 500g',
    'brand': 'Quaker',
    'category': 'Thực phẩm',
    'unit': 'hộp',
    'defaultQuantity': 1.0,
    'weightGrams': 500.0,
    'shelfLifeDays': 180,
    'caloriesPer100g': 389.0,
    'proteinPer100g': 16.9,
    'carbPer100g': 66.3,
    'fatPer100g': 6.9,
    'fiberPer100g': 10.6,
    'sugarPer100g': 0.0,
    'sodiumMgPer100g': 2.0,
    'source': 'SmartCook Offline Catalog',
  },
};

/// Kiểm tra checksum chuẩn GS1 cho mã EAN-8, UPC-A (12 số), EAN-13, GTIN-14.
bool isValidGs1Barcode(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length != 8 && digits.length != 12 && digits.length != 13 && digits.length != 14) {
    return false;
  }
  int sum = 0;
  final bodyLen = digits.length - 1;
  for (int i = 0; i < bodyLen; i++) {
    final d = int.parse(digits[bodyLen - 1 - i]);
    sum += (i % 2 == 0) ? d * 3 : d;
  }
  final expected = (10 - (sum % 10)) % 10;
  return expected == int.parse(digits[bodyLen]);
}

/// Bottom sheet Quét mã vạch sản phẩm (Camera/Thư viện/Nhập tay EAN-13/UPC).
class BarcodeScannerSheet extends StatefulWidget {
  const BarcodeScannerSheet({
    super.key,
    required this.state,
    this.initialTarget = 'fridge',
    this.onAddedToDiary,
  });

  final AppState state;
  final String initialTarget;
  final VoidCallback? onAddedToDiary;

  static Future<void> show(
    BuildContext context, {
    required AppState state,
    String initialTarget = 'fridge',
    VoidCallback? onAddedToDiary,
  }) {
    return SmartCookBottomSheet.show<void>(
      context: context,
      builder: (_) => BarcodeScannerSheet(
        state: state,
        initialTarget: initialTarget,
        onAddedToDiary: onAddedToDiary,
      ),
    );
  }

  @override
  State<BarcodeScannerSheet> createState() => _BarcodeScannerSheetState();
}

class _BarcodeScannerSheetState extends State<BarcodeScannerSheet> {
  final _picker = ImagePicker();
  final _codeCtrl = TextEditingController();
  final _customNameCtrl = TextEditingController();
  final _customBrandCtrl = TextEditingController();
  final _customWeightCtrl = TextEditingController(text: '250');
  final _customCaloriesCtrl = TextEditingController(text: '120');
  final _customDaysCtrl = TextEditingController(text: '14');
  static const String _customCategoryDefault = 'Thực phẩm';
  static const List<String> _customCategories = [
    'Thực phẩm',
    'Sữa & Đồ uống',
    'Thịt & Hải sản',
    'Rau củ',
    'Gia vị',
  ];
  String _customCategory = _customCategoryDefault;
  String _customUnit = 'hộp';
  double? _customProteinPer100g;
  double? _customCarbPer100g;
  double? _customFatPer100g;

  bool _scanning = false;
  bool _savingAction = false;
  bool _inStoreWeightBarcode = false;
  Uint8List? _scanImageBytes;
  XFile? _scanImageFile;
  String? _lookupReferenceImageUrl;
  String? _statusMessage;
  String? _notFoundCode;
  Map<String, dynamic>? _product;
  bool _checksumValid = true;
  String _diaryMealType = _defaultMealForNow();
  double _servingGrams = 100.0;

  Map<String, dynamic> _normalizeProduct(Map<String, dynamic> raw) {
    final normalized = Map<String, dynamic>.from(raw);
    final rawName = (normalized['productName'] ?? normalized['name'] ?? '').toString().trim();
    if (rawName.isNotEmpty) {
      normalized['name'] = rawName;
      normalized['productName'] = rawName;
    }
    final rawSource = (normalized['dataSource'] ?? normalized['source'] ?? 'SmartCook').toString();
    normalized['source'] = rawSource;
    normalized['dataSource'] = rawSource;
    final resolvedImg = ApiService.resolveServerMediaUrl(
      normalized['imageUrl']?.toString(),
      baseUrl: widget.state.api.baseUrl,
    );
    if (resolvedImg != null && resolvedImg.isNotEmpty) {
      normalized['imageUrl'] = resolvedImg;
    }
    return normalized;
  }

  static String _defaultMealForNow() {
    final h = DateTime.now().hour;
    if (h < 10) return 'sang';
    if (h < 14) return 'trua';
    if (h < 21) return 'toi';
    return 'phu';
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _customNameCtrl.dispose();
    _customBrandCtrl.dispose();
    _customWeightCtrl.dispose();
    _customCaloriesCtrl.dispose();
    _customDaysCtrl.dispose();
    super.dispose();
  }

  Future<void> _lookupCode({
    String? explicitCode,
    bool preserveScanMedia = false,
  }) async {
    final clean = (explicitCode ?? _codeCtrl.text).replaceAll(RegExp(r'[^0-9]'), '').trim();
    if (clean.length < 8) {
      setState(() {
        _statusMessage = 'Nhập đủ 8–14 chữ số mã vạch EAN-13 / EAN-8 / UPC để tra cứu.';
      });
      return;
    }
    _codeCtrl.text = clean;
    setState(() {
      _scanning = true;
      _inStoreWeightBarcode = false;
      if (!preserveScanMedia) {
        _scanImageBytes = null;
        _scanImageFile = null;
      }
      _lookupReferenceImageUrl = null;
      _product = null;
      _notFoundCode = null;
      _statusMessage = null;
      _customProteinPer100g = null;
      _customCarbPer100g = null;
      _customFatPer100g = null;
      _checksumValid = isValidGs1Barcode(clean);
    });

    try {
      Map<String, dynamic>? found;
      String? previewRefImg;
      bool inStoreWeight = false;
      if (widget.state.api.isConfigured) {
        try {
          final res = await widget.state.kitchenApi.lookupBarcode(clean);
          _checksumValid = res['checksumValid'] != false && isValidGs1Barcode(clean);
          inStoreWeight = res['inStoreWeightBarcode'] == true;
          previewRefImg = ApiService.resolveServerMediaUrl(
            res['previewImageUrl']?.toString(),
            baseUrl: widget.state.api.baseUrl,
          );
          if (res['found'] == true && res['product'] is Map) {
            found = _normalizeProduct(Map<String, dynamic>.from(res['product'] as Map));
          } else {
            _statusMessage = res['message']?.toString();
          }
        } catch (_) {
          // Rơi xuống danh mục offline nếu mất mạng
        }
      }

      if (found == null && kOfflineSeededBarcodes.containsKey(clean)) {
        found = _normalizeProduct(kOfflineSeededBarcodes[clean]!);
      }

      if (!mounted) return;
      if (found != null) {
        final w = (found['weightGrams'] as num?)?.toDouble();
        setState(() {
          _product = found;
          _lookupReferenceImageUrl = previewRefImg;
          _servingGrams = (w != null && w > 0 && w <= 400) ? w : 100.0;
          _notFoundCode = null;
          _inStoreWeightBarcode = false;
        });
      } else {
        setState(() {
          _product = null;
          _lookupReferenceImageUrl = previewRefImg;
          _notFoundCode = clean;
          _inStoreWeightBarcode = inStoreWeight || (clean.length == 13 && clean.startsWith('2'));
          _statusMessage ??=
              'Chưa có mã vạch $clean trong thư viện hoặc OpenFoodFacts. Bạn có thể chụp mặt trước bao bì để AI điền nhanh hoặc tự lưu bên dưới.';
        });
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _scanLiveCamera() async {
    if (_scanning) return;
    try {
      final capture = await smartCookKitchenPlatform.scanLiveBarcodeCapture();
      if (!mounted) return;
      if (capture == null || capture.barcode.trim().isEmpty) {
        setState(() {
          _statusMessage = 'Quét trực tiếp khả dụng trên Android (hoặc bạn hãy chụp ảnh / nhập mã số bên dưới).';
        });
        return;
      }
      Uint8List? snapBytes = capture.imageBytes;
      XFile? snapFile;
      final imgPath = capture.imagePath?.trim() ?? '';
      if (imgPath.isNotEmpty) {
        snapFile = XFile(imgPath);
        if (snapBytes == null || snapBytes.isEmpty) {
          try {
            final readBytes = await snapFile.readAsBytes();
            if (readBytes.isNotEmpty) snapBytes = readBytes;
          } catch (_) {}
        }
      }
      if (!mounted) return;
      setState(() {
        _scanImageFile = snapFile;
        _scanImageBytes = snapBytes;
      });
      _codeCtrl.text = capture.barcode.trim();
      await _lookupCode(
        explicitCode: capture.barcode.trim(),
        preserveScanMedia: true,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.toString().replaceFirst('PlatformException(', '').replaceAll(')', '');
      });
    }
  }

  Future<void> _scanFromImage(
    ImageSource source, {
    String? hintBarcode,
  }) async {
    final picked = await pickSmartCookImage(
      context,
      _picker,
      source: source,
      imageQuality: 88,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;

    final cleanHint = (hintBarcode ?? '').replaceAll(RegExp(r'[^0-9]'), '').trim();
    Uint8List? bytes;
    try {
      bytes = await picked.readAsBytes();
    } catch (_) {}

    setState(() {
      _scanning = true;
      _scanImageBytes = bytes;
      _scanImageFile = picked;
      _lookupReferenceImageUrl = null;
      _product = null;
      _notFoundCode = cleanHint.isNotEmpty ? cleanHint : null;
      _statusMessage = null;
    });

    try {
      if (!widget.state.api.isConfigured) {
        if (!mounted) return;
        setState(() {
          _scanning = false;
          _notFoundCode = cleanHint.isNotEmpty ? cleanHint : _notFoundCode;
          _statusMessage = cleanHint.isNotEmpty
              ? 'Chế độ Offline: Đã đính kèm ảnh bao bì cho mã $cleanHint. Nhập tên bên dưới để lưu cùng ảnh này!'
              : 'Chế độ Offline: Đã ghi nhận ảnh bạn chọn. Hãy nhập 8–14 chữ số mã vạch bên dưới để tra cứu.';
        });
        return;
      }

      final res = await widget.state.kitchenApi.scanBarcodeImage(
        picked,
        hintBarcode: cleanHint.isEmpty ? null : cleanHint,
      );
      if (!mounted) return;
      final detectedRaw = res['barcode']?.toString().replaceAll(RegExp(r'[^0-9]'), '').trim() ?? '';
      final effectiveCode = detectedRaw.isNotEmpty ? detectedRaw : cleanHint;
      if (effectiveCode.isNotEmpty) {
        _codeCtrl.text = effectiveCode;
        _checksumValid = isValidGs1Barcode(effectiveCode);
      }
      final previewRefImg = ApiService.resolveServerMediaUrl(
        res['previewImageUrl']?.toString(),
        baseUrl: widget.state.api.baseUrl,
      );

      if (res['found'] == true && res['product'] is Map) {
        final p = _normalizeProduct(Map<String, dynamic>.from(res['product'] as Map));
        final w = (p['weightGrams'] as num?)?.toDouble();
        setState(() {
          _product = p;
          _lookupReferenceImageUrl = previewRefImg;
          _servingGrams = (w != null && w > 0 && w <= 400) ? w : 100.0;
          _notFoundCode = null;
          _inStoreWeightBarcode = false;
        });
      } else if (effectiveCode.isNotEmpty && kOfflineSeededBarcodes.containsKey(effectiveCode)) {
        final p = _normalizeProduct(kOfflineSeededBarcodes[effectiveCode]!);
        setState(() {
          _product = p;
          _lookupReferenceImageUrl = previewRefImg;
          _notFoundCode = null;
          _inStoreWeightBarcode = false;
        });
      } else {
        setState(() {
          _lookupReferenceImageUrl = previewRefImg;
          final hasSuggestion = res['visionSuggestion'] is Map;
          _notFoundCode = effectiveCode.isNotEmpty
              ? effectiveCode
              : (hasSuggestion ? 'CUSTOM' : null);
          _statusMessage = res['message']?.toString() ??
              'Chưa đọc rõ dãy số mã vạch trên ảnh. Bạn hãy gõ 8–14 số dưới vạch để tra ngay nhé.';
          if (res['visionSuggestion'] is Map) {
            final vs = res['visionSuggestion'] as Map;
            final vsName = vs['productName'] ?? vs['name'];
            if (vsName != null && vsName.toString().trim().isNotEmpty) {
              _customNameCtrl.text = vsName.toString().trim();
            }
            if (vs['brand'] != null) {
              _customBrandCtrl.text = vs['brand'].toString().trim();
            }
            final vsWeight = (vs['weightGrams'] as num?)?.toDouble();
            if (vsWeight != null && vsWeight > 0) {
              _customWeightCtrl.text = vsWeight.round().toString();
            }
            final vsKcal = (vs['caloriesPer100g'] as num?)?.toDouble();
            if (vsKcal != null && vsKcal > 0) {
              _customCaloriesCtrl.text = vsKcal.round().toString();
            }
            final vsDays = (vs['shelfLifeDays'] as num?)?.toInt();
            if (vsDays != null && vsDays > 0) {
              _customDaysCtrl.text = vsDays.toString();
            }
            final vsCat = vs['category']?.toString().trim() ?? '';
            if (_customCategories.contains(vsCat)) {
              _customCategory = vsCat;
            }
            final vsUnit = vs['unit']?.toString().trim() ?? '';
            if (vsUnit.isNotEmpty) {
              _customUnit = vsUnit;
            }
            _customProteinPer100g = (vs['proteinPer100g'] as num?)?.toDouble();
            _customCarbPer100g = (vs['carbPer100g'] as num?)?.toDouble();
            _customFatPer100g = (vs['fatPer100g'] as num?)?.toDouble();
            final vsImg = ApiService.resolveServerMediaUrl(
              vs['imageUrl']?.toString(),
              baseUrl: widget.state.api.baseUrl,
            );
            if ((_lookupReferenceImageUrl == null || _lookupReferenceImageUrl!.isEmpty) &&
                vsImg != null &&
                vsImg.isNotEmpty) {
              _lookupReferenceImageUrl = vsImg;
            }
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Không thể quét ảnh mã vạch: $e';
      });
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _addProductToFridge(Map<String, dynamic> p) async {
    if (_savingAction) return;
    setState(() => _savingAction = true);
    try {
      final shelfDays = (p['shelfLifeDays'] as num?)?.toInt() ?? 14;
      final resolvedName = (p['productName'] ?? p['name'] ?? '').toString().trim();
      final resolvedImg = p['imageUrl']?.toString().trim();
      final portableImg = (resolvedImg != null && resolvedImg.isNotEmpty)
          ? ApiService.toPortableMediaPath(resolvedImg)
          : null;
      final item = FridgeItem(
        id: 'bc-${DateTime.now().microsecondsSinceEpoch}',
        name: resolvedName.isNotEmpty ? resolvedName : 'Sản phẩm mã vạch',
        quantity: (p['defaultQuantity'] as num?)?.toDouble() ?? 1.0,
        unit: p['unit']?.toString() ?? 'hộp',
        expiry: DateTime.now().add(Duration(days: shelfDays.clamp(1, 730))),
        category: p['category']?.toString() ?? 'Thực phẩm',
        addedDate: DateTime.now(),
        imageUrl: portableImg,
        weightGrams: (p['weightGrams'] as num?)?.toDouble(),
        caloriesPer100g: (p['caloriesPer100g'] as num?)?.toDouble(),
        proteinPer100g: (p['proteinPer100g'] as num?)?.toDouble(),
        carbPer100g: (p['carbPer100g'] as num?)?.toDouble(),
        fatPer100g: (p['fatPer100g'] as num?)?.toDouble(),
        fiberPer100g: (p['fiberPer100g'] as num?)?.toDouble(),
        sugarPer100g: (p['sugarPer100g'] as num?)?.toDouble(),
        sodiumMgPer100g: (p['sodiumMgPer100g'] as num?)?.toDouble(),
        dataSource: (p['dataSource'] ?? p['source'])?.toString() ?? 'Barcode',
      );
      await widget.state.addFridgeItem(
        item,
        imageFile: (portableImg == null || portableImg.isEmpty) ? _scanImageFile : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã thêm "${item.name}" vào Tủ lạnh (HSD ~$shelfDays ngày)!',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể thêm vào Tủ lạnh: $e')),
      );
    } finally {
      if (mounted) setState(() => _savingAction = false);
    }
  }

  Future<void> _addProductToDiary(Map<String, dynamic> p) async {
    if (_savingAction) return;
    setState(() => _savingAction = true);
    try {
      final factor = (_servingGrams > 0 ? _servingGrams : 100.0) / 100.0;
      final per100 = MacroValues(
        calories: (p['caloriesPer100g'] as num?)?.toDouble() ?? 0,
        protein: (p['proteinPer100g'] as num?)?.toDouble() ?? 0,
        carb: (p['carbPer100g'] as num?)?.toDouble() ?? 0,
        fat: (p['fatPer100g'] as num?)?.toDouble() ?? 0,
        fiber: (p['fiberPer100g'] as num?)?.toDouble() ?? 0,
        sugar: (p['sugarPer100g'] as num?)?.toDouble() ?? 0,
        sodiumMg: (p['sodiumMgPer100g'] as num?)?.toDouble() ?? 0,
      );
      final resolvedName = (p['productName'] ?? p['name'] ?? '').toString().trim();
      final nutritionApi = NutritionApi(widget.state.api);
      await nutritionApi.addManualDiaryEntry(
        mealDate: DateTime.now(),
        mealType: _diaryMealType,
        dishName: resolvedName.isNotEmpty ? resolvedName : 'Sản phẩm mã vạch',
        servingMultiplier: 1.0,
        weightGrams: _servingGrams,
        nutrition: per100.scale(factor),
        note: 'Quét mã vạch ${p['barcode'] ?? _codeCtrl.text}',
      );
      widget.onAddedToDiary?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã ghi "${resolvedName.isNotEmpty ? resolvedName : 'Sản phẩm mã vạch'}" (${_servingGrams.round()}g) vào Nhật ký dinh dưỡng!',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể lưu vào Nhật ký: $e')),
      );
    } finally {
      if (mounted) setState(() => _savingAction = false);
    }
  }

  Future<Map<String, dynamic>?> _persistCustomProductPayload() async {
    final rawNotFound = _notFoundCode == 'CUSTOM' ? '' : (_notFoundCode ?? '');
    final code = (rawNotFound.isNotEmpty ? rawNotFound : _codeCtrl.text)
        .replaceAll(RegExp(r'[^0-9]'), '');
    final name = _customNameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _statusMessage = 'Nhập tên sản phẩm trước khi lưu nhé.');
      return null;
    }
    setState(() => _savingAction = true);
    try {
      String? customImageUrl = _lookupReferenceImageUrl != null
          ? ApiService.toPortableMediaPath(_lookupReferenceImageUrl!)
          : null;
      if ((customImageUrl == null || customImageUrl.isEmpty) &&
          _scanImageFile != null &&
          widget.state.api.isConfigured &&
          widget.state.isLoggedIn) {
        try {
          final uploaded = await widget.state.api.uploadCommunityImages([_scanImageFile!]);
          if (uploaded.isNotEmpty) {
            customImageUrl = ApiService.toPortableMediaPath(uploaded.first);
          }
        } catch (_) {}
      }

      final weight = double.tryParse(_customWeightCtrl.text.replaceAll(',', '.')) ?? 250.0;
      final kcal = double.tryParse(_customCaloriesCtrl.text.replaceAll(',', '.')) ?? 120.0;
      final days = int.tryParse(_customDaysCtrl.text.trim()) ?? 14;
      final payload = <String, dynamic>{
        'barcode': code.isNotEmpty ? code : 'CUSTOM-${DateTime.now().millisecondsSinceEpoch}',
        'productName': name,
        'name': name,
        'brand': _customBrandCtrl.text.trim(),
        'category': _customCategory,
        'unit': _customUnit,
        'defaultQuantity': 1.0,
        'weightGrams': weight,
        'shelfLifeDays': days.clamp(1, 730),
        'caloriesPer100g': kcal,
        if (_customProteinPer100g != null) 'proteinPer100g': _customProteinPer100g,
        if (_customCarbPer100g != null) 'carbPer100g': _customCarbPer100g,
        if (_customFatPer100g != null) 'fatPer100g': _customFatPer100g,
        if (customImageUrl != null && customImageUrl.isNotEmpty) 'imageUrl': customImageUrl,
        'source': 'Người dùng SmartCook',
      };
      Map<String, dynamic> savedProduct = payload;
      if (widget.state.api.isConfigured && widget.state.isLoggedIn && code.length >= 6) {
        try {
          final res = await widget.state.kitchenApi.saveCustomBarcode(payload);
          if (res['product'] is Map) {
            savedProduct = _normalizeProduct(Map<String, dynamic>.from(res['product'] as Map));
          }
        } catch (_) {}
      }
      return savedProduct;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi lưu sản phẩm: $e')),
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => _savingAction = false);
    }
  }

  Future<void> _saveCustomAndAdd({bool logDiary = false}) async {
    final savedProduct = await _persistCustomProductPayload();
    if (savedProduct == null || !mounted) return;
    if (logDiary) {
      final w = (savedProduct['weightGrams'] as num?)?.toDouble();
      if (w != null && w > 0 && w <= 500) {
        _servingGrams = w;
      }
      await _addProductToDiary(savedProduct);
    } else {
      await _addProductToFridge(savedProduct);
    }
  }

  Widget _buildMediaPreviewStrip({
    String? productImageUrl,
    required String title,
    String lookupBadge = 'Ảnh tra cứu',
  }) {
    final hasProductImg = productImageUrl != null && productImageUrl.trim().isNotEmpty;
    final hasScanImg = _scanImageBytes != null && _scanImageBytes!.isNotEmpty;
    if (!hasProductImg && !hasScanImg) return const SizedBox.shrink();

    final c = context.scColors;
    final t = context.scText;

    Widget buildTile({
      required Widget child,
      required String badge,
      required VoidCallback onTap,
      Key? key,
    }) {
      return GestureDetector(
        key: key,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: c.surfaceSecondary,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.divider),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              SizedBox(width: double.infinity, height: 112, child: child),
              Positioned(
                left: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge,
                    style: t.caption.copyWith(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(Icons.zoom_in_rounded, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          if (hasProductImg)
            Expanded(
              child: buildTile(
                key: const ValueKey('barcode-product-image'),
                badge: lookupBadge,
                onTap: () => showSmartCookImageViewer(
                  context,
                  imagePaths: [productImageUrl],
                  title: title,
                ),
                child: SmartCookFoodImage(
                  imagePath: productImageUrl,
                  title: title,
                  width: double.infinity,
                  height: 112,
                  borderRadius: 0,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          if (hasProductImg && hasScanImg) const SizedBox(width: 10),
          if (hasScanImg)
            Expanded(
              child: buildTile(
                key: const ValueKey('barcode-scanned-image'),
                badge: 'Ảnh bạn vừa quét',
                onTap: () => showSmartCookImageViewer(
                  context,
                  memoryImages: [_scanImageBytes!],
                  title: 'Ảnh mã vạch vừa quét',
                ),
                child: Image.memory(
                  _scanImageBytes!,
                  fit: BoxFit.cover,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final digitsOnly = _codeCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');

    return SmartCookGlassSheetContainer(
      maxHeightFactor: 0.90,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      child: ListView(
        shrinkWrap: true,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: SmartCookSvgIcon('barcode', size: 22, color: c.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Quét mã vạch sản phẩm', style: t.h3),
                    Text(
                      'EAN-13 • EAN-8 • UPC • Dinh dưỡng & HSD tự động',
                      style: t.caption,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: SmartCookSvgIcon('close', size: 18, color: c.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Nút Quét Live Camera (Android ML Kit) + Chụp ảnh / Chọn thư viện
          SmartCookButton(
            key: const ValueKey('barcode-live-scan-btn'),
            label: 'Quét mã vạch trực tiếp (Live Camera)',
            icon: 'barcode',
            height: 46,
            onPressed: _scanning ? null : _scanLiveCamera,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SmartCookButton(
                  key: const ValueKey('barcode-scan-camera-btn'),
                  label: 'Chụp ảnh nhãn',
                  icon: 'camera',
                  secondary: true,
                  height: 44,
                  onPressed: _scanning ? null : () => _scanFromImage(ImageSource.camera),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SmartCookButton(
                  key: const ValueKey('barcode-scan-gallery-btn'),
                  label: 'Chọn ảnh có sẵn',
                  icon: 'image',
                  secondary: true,
                  height: 44,
                  onPressed: _scanning ? null : () => _scanFromImage(ImageSource.gallery),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Ô nhập nhanh mã vạch 8-14 số
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: SmartCookTextField(
                  key: const ValueKey('barcode-code-input'),
                  controller: _codeCtrl,
                  label: 'Hoặc nhập mã số dưới vạch',
                  hint: 'VD: 8934673100124',
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _lookupCode(),
                ),
              ),
              const SizedBox(width: 8),
              SmartCookButton(
                key: const ValueKey('barcode-lookup-btn'),
                label: 'Tra cứu',
                expand: false,
                height: 48,
                onPressed: _scanning ? null : () => _lookupCode(),
              ),
            ],
          ),

          if (digitsOnly.length >= 8) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                ScTag(
                  isValidGs1Barcode(digitsOnly) ? 'Checksum GS1 hợp lệ ✓' : 'Checksum GS1 khác chuẩn',
                  color: isValidGs1Barcode(digitsOnly)
                      ? c.success.withValues(alpha: 0.14)
                      : c.warning.withValues(alpha: 0.16),
                  textColor: isValidGs1Barcode(digitsOnly) ? c.success : c.warning,
                ),
              ],
            ),
          ],

          // Hoạt ảnh quét Laser + Viewfinder khi đang phân tích
          if (_scanning) ...[
            const SizedBox(height: 14),
            SmartCookScanOverlay(
              key: const ValueKey('barcode-scan-overlay'),
              mode: SmartCookScanMode.barcode,
              imageBytes: _scanImageBytes,
              barcodeHint: _codeCtrl.text.trim(),
              compact: true,
            ),
          ],

          if (_statusMessage != null && !_scanning) ...[
            const SizedBox(height: 12),
            SmartCookCard(
              backgroundColor: c.warning.withValues(alpha: 0.12),
              borderColor: c.warning.withValues(alpha: 0.4),
              padding: const EdgeInsets.all(12),
              child: Text(_statusMessage!, style: t.bodySmall),
            ),
          ],

          // Kết quả tìm thấy
          if (_product != null && !_scanning) ...[
            const SizedBox(height: 14),
            AnimatedScanResultTile(
              index: 0,
              child: LiquidGlassBox(
                level: LiquidGlassLevel.floating,
                borderRadius: BorderRadius.circular(18),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildMediaPreviewStrip(
                      productImageUrl: _product!['imageUrl']?.toString(),
                      title: (_product!['productName'] ?? _product!['name'] ?? 'Sản phẩm mã vạch').toString(),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (_product!['productName'] ?? _product!['name'] ?? '').toString(),
                                style: t.h3.copyWith(fontSize: 16),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${(_product!['brand']?.toString().trim().isNotEmpty == true) ? _product!['brand'] : 'SmartCook'} • ${_product!['category'] ?? 'Thực phẩm'} • Mã ${_product!['barcode'] ?? _codeCtrl.text}',
                                style: t.caption,
                              ),
                            ],
                          ),
                        ),
                        ScTag(
                          _checksumValid ? 'GS1 ✓' : ((_product!['dataSource'] ?? _product!['source'])?.toString() ?? 'SmartCook'),
                          color: (_checksumValid ? c.success : c.primary).withValues(alpha: 0.15),
                          textColor: _checksumValid ? c.success : c.primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ScTag('${((_product!['weightGrams'] as num?)?.toDouble() ?? 100).round()} g / ${_product!['unit'] ?? 'hộp'}'),
                        ScTag('HSD ~${(_product!['shelfLifeDays'] as num?)?.toInt() ?? 14} ngày'),
                        if (_product!['caloriesPer100g'] != null)
                          ScTag('${(_product!['caloriesPer100g'] as num).round()} kcal/100g'),
                        if (_product!['proteinPer100g'] != null)
                          ScTag('Đạm ${_product!['proteinPer100g']}g'),
                        if (_product!['carbPer100g'] != null)
                          ScTag('Carb ${_product!['carbPer100g']}g'),
                        if (_product!['fatPer100g'] != null)
                          ScTag('Béo ${_product!['fatPer100g']}g'),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Khẩu phần & Bữa khi ghi vào Nhật ký
                    Text(
                      'Ghi vào Nhật ký (~${_servingGrams.round()}g • ${(((_product!['caloriesPer100g'] as num?)?.toDouble() ?? 0) * _servingGrams / 100).round()} kcal):',
                      style: t.caption.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final meal in const [
                          ('sang', 'Sáng'),
                          ('trua', 'Trưa'),
                          ('toi', 'Tối'),
                          ('phu', 'Phụ'),
                        ])
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(meal.$2, style: t.caption),
                            selected: _diaryMealType == meal.$1,
                            onSelected: (_) => setState(() => _diaryMealType = meal.$1),
                          ),
                        for (final g in const [100.0, 200.0, 300.0])
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text('${g.round()}g', style: t.caption),
                            selected: (_servingGrams - g).abs() < 1,
                            onSelected: (_) => setState(() => _servingGrams = g),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: SmartCookButton(
                            key: const ValueKey('barcode-add-fridge-btn'),
                            label: 'Thêm vào Tủ lạnh',
                            icon: 'fridge',
                            secondary: widget.initialTarget == 'diary',
                            height: 44,
                            onPressed: _savingAction ? null : () => _addProductToFridge(_product!),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SmartCookButton(
                            key: const ValueKey('barcode-add-diary-btn'),
                            label: 'Ghi Nhật ký',
                            icon: 'chart',
                            secondary: widget.initialTarget != 'diary',
                            height: 44,
                            onPressed: _savingAction ? null : () => _addProductToDiary(_product!),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Form thêm sản phẩm mới nếu mã vạch chưa có
          if (_notFoundCode != null && !_scanning) ...[
            const SizedBox(height: 14),
            LiquidGlassBox(
              level: LiquidGlassLevel.standard,
              borderRadius: BorderRadius.circular(18),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMediaPreviewStrip(
                    productImageUrl: _lookupReferenceImageUrl,
                    title: _notFoundCode == 'CUSTOM' ? 'Sản phẩm vừa quét' : 'Mã vạch $_notFoundCode',
                    lookupBadge: 'Ảnh tham khảo mã vạch',
                  ),
                  Container(
                    padding: const EdgeInsets.all(11),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: c.primarySoft.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.primary.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _inStoreWeightBarcode
                              ? 'Tem cân siêu thị — Chụp mặt trước / tem nhãn'
                              : 'Chưa có trên kho — Chụp mặt trước bao bì để AI điền tự động',
                          style: t.label.copyWith(color: c.primary, fontSize: 12.5),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'AI sẽ tự đọc tên sản phẩm, thương hiệu, khối lượng, calo và lấy chính ảnh bạn chụp làm ảnh sản phẩm.',
                          style: t.caption,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: SmartCookButton(
                                key: const ValueKey('barcode-fallback-camera-btn'),
                                label: 'Chụp bao bì',
                                icon: 'camera',
                                height: 38,
                                onPressed: _scanning
                                    ? null
                                    : () => _scanFromImage(
                                          ImageSource.camera,
                                          hintBarcode: _notFoundCode == 'CUSTOM' ? null : _notFoundCode,
                                        ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SmartCookButton(
                                key: const ValueKey('barcode-fallback-gallery-btn'),
                                label: 'Chọn ảnh',
                                icon: 'image',
                                secondary: true,
                                height: 38,
                                onPressed: _scanning
                                    ? null
                                    : () => _scanFromImage(
                                          ImageSource.gallery,
                                          hintBarcode: _notFoundCode == 'CUSTOM' ? null : _notFoundCode,
                                        ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _notFoundCode == 'CUSTOM'
                        ? 'Thông tin sản phẩm từ ảnh bao bì'
                        : 'Tự lưu mã $_notFoundCode vào kho chung',
                    style: t.label,
                  ),
                  const SizedBox(height: 10),
                  SmartCookTextField(
                    key: const ValueKey('barcode-custom-name'),
                    controller: _customNameCtrl,
                    label: 'Tên sản phẩm *',
                    hint: 'VD: Sữa hạt óc chó 180ml',
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: SmartCookTextField(
                          controller: _customBrandCtrl,
                          label: 'Thương hiệu',
                          hint: 'VD: TH / Vinamilk',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _customCategory,
                          decoration: const InputDecoration(labelText: 'Danh mục', isDense: true),
                          items: _customCategories
                              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _customCategory = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: SmartCookTextField(
                          controller: _customWeightCtrl,
                          label: 'Khối lượng (g)',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SmartCookTextField(
                          controller: _customCaloriesCtrl,
                          label: 'Kcal / 100g',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SmartCookTextField(
                          controller: _customDaysCtrl,
                          label: 'HSD (ngày)',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SmartCookButton(
                    key: const ValueKey('barcode-save-custom-btn'),
                    label: 'Lưu mã & Thêm vào Tủ lạnh',
                    icon: 'check',
                    secondary: widget.initialTarget == 'diary',
                    onPressed: _savingAction ? null : () => _saveCustomAndAdd(),
                  ),
                  const SizedBox(height: 8),
                  SmartCookButton(
                    key: const ValueKey('barcode-save-custom-diary-btn'),
                    label: 'Lưu & Ghi Nhật ký',
                    icon: 'chart',
                    secondary: widget.initialTarget != 'diary',
                    height: 42,
                    onPressed: _savingAction ? null : () => _saveCustomAndAdd(logDiary: true),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
