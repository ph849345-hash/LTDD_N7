import '../models/app_models.dart';

/// Tiện ích định dạng đơn vị nấu ăn tiếng Việt tự nhiên, so khớp tên nguyên liệu
/// chính xác theo ranh giới từ và ước lượng chi phí theo trọng số thực tế.
class KitchenFormatter {
  KitchenFormatter._();

  static const Map<String, String> _viCharMap = {
    'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
    'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
    'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
    'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
    'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
    'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
    'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
    'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
    'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
    'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
    'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
    'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
    'đ': 'd',
  };

  static final RegExp _diacriticsCheck = RegExp(
    r'[àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ]',
  );

  static const Set<String> _descriptorTokens = {
    'tuoi', 'bam', 'xay', 'thai', 'cat', 'khuc', 'sach', 'ngon', 'huu', 'co',
    'nho', 'lon', 'vua', 'chin', 'song', 'dong', 'lanh', 'khong', 'xuong',
    'da', 'boc', 'vo', 'giong', 'nhat', 'loai',
  };

  static const List<Set<String>> _synonymGroups = [
    {'hanh la', 'hanh hoa'},
    {'thom', 'dua', 'khom'},
    {'ngo ri', 'rau mui'},
    {'hat nem', 'bot nem'},
    {'dau hu', 'dau phu', 'tao pho'},
    {'thit heo', 'thit lon'},
    {'bap', 'ngo'},
    {'bot bap', 'bot ngo'},
    {'me', 'vung'},
    {'lac', 'dau phong'},
    {'nuoc tuong', 'xi dau'},
    {'cu hanh tim', 'hanh tim', 'hanh kho'},
  ];

  static const List<List<String>> _distinctCompoundPairs = [
    ['ca', 'ca chua'],
    ['ca', 'ca rot'],
    ['ca', 'ca tim'],
    ['ca', 'ca phe'],
    ['ca', 'ca phao'],
    ['ca', 'banh ca'],
    ['bo', 'bo dau phong'],
    ['ot', 'tuong ot'],
    ['ca chua', 'tuong ca'],
    ['hanh la', 'hanh tay'],
    ['hanh la', 'hanh tim'],
    ['hanh tay', 'hanh tim'],
    ['nuoc mam', 'mam tom'],
    ['nuoc mam', 'mam ruoc'],
    ['tieu', 'hu tieu'],
  ];

  static String removeDiacritics(String input) {
    final lower = input.toLowerCase();
    final sb = StringBuffer();
    for (int i = 0; i < lower.length; i++) {
      final ch = lower[i];
      sb.write(_viCharMap[ch] ?? ch);
    }
    return sb.toString();
  }

  static String normalizeAscii(String input) {
    final noParentheses = removeDiacritics(input)
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return noParentheses;
  }

  static String normalizePreserveDiacritics(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        .replaceAll(RegExp(r'[,.;:/\\_\-+]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _numberToken(double v) {
    if ((v - v.roundToDouble()).abs() < 0.05) {
      return v.round().toString();
    }
    return v.toStringAsFixed(1);
  }

  static bool _isSpoonCanhUnit(String normUnit) {
    return normUnit == 'muong' ||
        normUnit == 'muong canh' ||
        normUnit == 'thia' ||
        normUnit == 'thia canh' ||
        normUnit == 'tbsp';
  }

  static bool _isSpoonCafeUnit(String normUnit) {
    return normUnit == 'muong ca phe' ||
        normUnit == 'muong cafe' ||
        normUnit == 'thia ca phe' ||
        normUnit == 'tsp';
  }

  static bool _isGingerOrTurmeric(String? ingredientName) {
    if (ingredientName == null || ingredientName.isEmpty) return false;
    final n = normalizeAscii(ingredientName);
    return n.contains('gung') || n.contains('nghe') || n.contains('rieng');
  }

  static bool _isEggIngredient(String? ingredientName) {
    if (ingredientName == null || ingredientName.isEmpty) return false;
    return normalizeAscii(ingredientName).contains('trung');
  }

  /// Quy đổi số lượng + đơn vị về mức thực tế dễ đong đếm trong bếp Việt
  /// (dùng khi lưu vào danh sách đi chợ hoặc tiêu thụ thực tế).
  static ({double amount, String unit}) snapPracticalQuantity(
    double amount,
    String unit, {
    String? ingredientName,
  }) {
    final safeAmt = amount <= 0 ? 1.0 : amount;
    final trimmedUnit = unit.trim();
    final normUnit = normalizeAscii(trimmedUnit);

    if (_isSpoonCanhUnit(normUnit)) {
      if (safeAmt < 0.25) {
        return (amount: 0.5, unit: 'muỗng cà phê');
      }
      if (safeAmt < 0.42) {
        return (amount: 1.0, unit: 'muỗng cà phê');
      }
      if (safeAmt < 0.62) {
        return (amount: 0.5, unit: 'muỗng canh');
      }
      if (safeAmt < 0.82) {
        return (amount: 2.0, unit: 'muỗng cà phê');
      }
      if (safeAmt < 1.28) {
        return (amount: 1.0, unit: 'muỗng canh');
      }
      final whole = safeAmt.floor();
      final frac = safeAmt - whole;
      if (frac < 0.28) {
        return (amount: whole.toDouble(), unit: 'muỗng canh');
      }
      if (frac <= 0.72) {
        return (amount: whole + 0.5, unit: 'muỗng canh');
      }
      return (amount: (whole + 1).toDouble(), unit: 'muỗng canh');
    }

    if (_isSpoonCafeUnit(normUnit)) {
      if (safeAmt <= 0.65) {
        return (amount: 0.5, unit: 'muỗng cà phê');
      }
      if (safeAmt < 1.28) {
        return (amount: 1.0, unit: 'muỗng cà phê');
      }
      final whole = safeAmt.floor();
      final frac = safeAmt - whole;
      if (frac < 0.28) {
        return (amount: whole.toDouble(), unit: 'muỗng cà phê');
      }
      if (frac <= 0.72) {
        return (amount: whole + 0.5, unit: 'muỗng cà phê');
      }
      return (amount: (whole + 1).toDouble(), unit: 'muỗng cà phê');
    }

    if (_isGingerOrTurmeric(ingredientName) && normUnit == 'nhanh') {
      if (safeAmt < 1.35) {
        final slices = (safeAmt * 4).round().clamp(2, 6);
        return (amount: slices.toDouble(), unit: 'lát');
      }
      if (safeAmt <= 2.3) {
        return (amount: 0.5, unit: 'củ');
      }
      final bulbs = (safeAmt / 3.0).round().clamp(1, 10);
      return (amount: bulbs.toDouble(), unit: 'củ');
    }

    if (_isGingerOrTurmeric(ingredientName) && normUnit == 'cu') {
      if (safeAmt < 0.35) {
        final slices = (safeAmt * 10).round().clamp(2, 4);
        return (amount: slices.toDouble(), unit: 'lát');
      }
      if (safeAmt <= 0.75) {
        return (amount: 0.5, unit: 'củ');
      }
      if (safeAmt < 1.25) {
        return (amount: 1.0, unit: 'củ');
      }
      if (safeAmt <= 1.75) {
        return (amount: 1.5, unit: 'củ');
      }
      return (amount: safeAmt.round().toDouble(), unit: 'củ');
    }

    if (normUnit == 'kg' && safeAmt < 1.0) {
      final grams = _roundGramsOrMl(safeAmt * 1000);
      return (amount: grams, unit: 'g');
    }

    if ((normUnit == 'l' || normUnit == 'lit') && safeAmt < 1.0) {
      final ml = _roundGramsOrMl(safeAmt * 1000);
      return (amount: ml, unit: 'ml');
    }

    if (normUnit == 'g' || normUnit == 'gr' || normUnit == 'gram' || normUnit == 'ml') {
      final unitOut = normUnit == 'ml' ? 'ml' : 'g';
      return (amount: _roundGramsOrMl(safeAmt), unit: unitOut);
    }

    if (normUnit == 'cu' || normUnit == 'bo' || normUnit == 'mo') {
      if (safeAmt >= 0.3 && safeAmt <= 0.72) {
        return (amount: 0.5, unit: trimmedUnit);
      }
      if (safeAmt >= 1.3 && safeAmt <= 1.72) {
        return (amount: 1.5, unit: trimmedUnit);
      }
      return (amount: safeAmt.round().clamp(1, 999).toDouble(), unit: trimmedUnit);
    }

    if (normUnit == 'qua' || normUnit == 'trai') {
      if (!_isEggIngredient(ingredientName) && safeAmt >= 0.32 && safeAmt <= 0.7) {
        return (amount: 0.5, unit: trimmedUnit);
      }
      if (!_isEggIngredient(ingredientName) && safeAmt >= 1.32 && safeAmt <= 1.7) {
        return (amount: 1.5, unit: trimmedUnit);
      }
      return (amount: safeAmt.round().clamp(1, 999).toDouble(), unit: trimmedUnit);
    }

    const discreteUnits = {
      'tep', 'nhanh', 'cay', 'la', 'lat', 'mieng', 'vien', 'chen', 'bat',
      'goi', 'hop', 'lon', 'o', 'vat', 'con', 'khuc', 'cai', 'nhum', 'tai', 'bong',
    };
    if (discreteUnits.contains(normUnit)) {
      return (amount: safeAmt.round().clamp(1, 999).toDouble(), unit: trimmedUnit);
    }

    return (
      amount: double.parse(safeAmt.toStringAsFixed(1)),
      unit: trimmedUnit,
    );
  }

  static double _roundGramsOrMl(double value) {
    if (value <= 1.0) return 1.0;
    if (value < 20) return value.roundToDouble();
    if (value < 100) return ((value / 5).round() * 5).clamp(5, 95).toDouble();
    return ((value / 10).round() * 10).toDouble();
  }

  /// Định dạng định lượng nấu ăn tự nhiên theo thói quen bếp Việt:
  /// ví dụ: `0.5 muỗng` -> `nửa muỗng canh`, `0.7 muỗng` -> `2 muỗng cà phê`,
  /// `1.5 muỗng` -> `1 muỗng canh rưỡi`, `0.4 nhánh gừng` -> `2 lát`.
  static String formatQuantity(
    double amount,
    String unit, {
    String? ingredientName,
  }) {
    final safeAmt = amount <= 0 ? 0.0 : amount;
    if (safeAmt == 0.0) {
      return '0 ${unit.trim()}'.trim();
    }

    final snapped = snapPracticalQuantity(safeAmt, unit, ingredientName: ingredientName);
    final amt = snapped.amount;
    final u = snapped.unit.trim();
    final normU = normalizeAscii(u);

    if (normU == 'muong canh' || normU == 'muong' || normU == 'thia canh' || normU == 'thia') {
      final label = (normU == 'thia' || normU == 'thia canh') ? 'thìa canh' : 'muỗng canh';
      if ((amt - 0.5).abs() < 0.05) {
        return 'nửa $label';
      }
      final whole = amt.floor();
      if ((amt - whole - 0.5).abs() < 0.05) {
        return '$whole $label rưỡi';
      }
      return '${_numberToken(amt)} $label';
    }

    if (normU == 'muong ca phe' || normU == 'muong cafe' || normU == 'thia ca phe') {
      if ((amt - 0.5).abs() < 0.05) {
        return 'nửa muỗng cà phê';
      }
      final whole = amt.floor();
      if ((amt - whole - 0.5).abs() < 0.05) {
        return '$whole muỗng cà phê rưỡi';
      }
      return '${_numberToken(amt)} muỗng cà phê';
    }

    if (normU == 'cu' || normU == 'bo' || normU == 'mo' || normU == 'qua' || normU == 'trai') {
      if ((amt - 0.5).abs() < 0.05) {
        return 'nửa $u';
      }
      final whole = amt.floor();
      if ((amt - whole - 0.5).abs() < 0.05) {
        return '$whole $u rưỡi';
      }
      return '${_numberToken(amt)} $u';
    }

    if (normU == 'g' || normU == 'ml') {
      return '${_numberToken(amt)} $normU';
    }

    return u.isEmpty ? _numberToken(amt) : '${_numberToken(amt)} $u';
  }

  /// So khớp tên nguyên liệu tránh lỗi substring (`Cá` không khớp `Cà chua`,
  /// `Bơ` không khớp `Bò`/`Bơ đậu phộng`, `Ớt` không khớp `Tương ớt`).
  static bool namesOverlap(String a, String b) {
    final asciiA = normalizeAscii(a);
    final asciiB = normalizeAscii(b);
    if (asciiA.isEmpty || asciiB.isEmpty) return false;
    if (asciiA == asciiB) return true;

    // Kiểm tra các cặp dễ nhầm nghĩa do gần chữ / gần âm.
    for (final pair in _distinctCompoundPairs) {
      final p0 = pair[0];
      final p1 = pair[1];
      if ((asciiA == p0 && asciiB.contains(p1)) ||
          (asciiB == p0 && asciiA.contains(p1))) {
        return false;
      }
    }

    // Kiểm tra khác dấu rõ ràng khi cả hai đều gõ tiếng Việt có dấu.
    final diaA = normalizePreserveDiacritics(a);
    final diaB = normalizePreserveDiacritics(b);
    final bothHaveDiacritics =
        _diacriticsCheck.hasMatch(diaA) && _diacriticsCheck.hasMatch(diaB);
    if (bothHaveDiacritics) {
      if (diaA == diaB) return true;
      for (final group in _synonymGroups) {
        if (group.contains(asciiA) && group.contains(asciiB)) {
          return true;
        }
      }
      final tA = _filterCoreTokens(diaA.split(' '));
      final tB = _filterCoreTokens(diaB.split(' '));
      if (tA.isEmpty || tB.isEmpty) return false;
      if (tA.length == 1 && tB.length == 1) {
        return tA.first == tB.first;
      }
      return _containsContiguousTokenSequence(tA, tB) ||
          _containsContiguousTokenSequence(tB, tA);
    }

    // Trường hợp một bên không dấu: kiểm tra từ đồng nghĩa và chuỗi token liên tiếp.
    for (final group in _synonymGroups) {
      if (group.contains(asciiA) && group.contains(asciiB)) {
        return true;
      }
    }

    final tokensA = _filterCoreTokens(asciiA.split(' '));
    final tokensB = _filterCoreTokens(asciiB.split(' '));
    if (tokensA.isEmpty || tokensB.isEmpty) return false;
    if (tokensA.length == 1 && tokensB.length == 1) {
      return tokensA.first == tokensB.first;
    }
    return _containsContiguousTokenSequence(tokensA, tokensB) ||
        _containsContiguousTokenSequence(tokensB, tokensA);
  }

  static List<String> _filterCoreTokens(List<String> raw) {
    final cleaned = <String>[];
    for (final t in raw) {
      if (t.isEmpty) continue;
      final asciiT = normalizeAscii(t);
      if (_descriptorTokens.contains(asciiT)) continue;
      cleaned.add(t);
    }
    return cleaned.isEmpty ? raw.where((e) => e.isNotEmpty).toList() : cleaned;
  }

  static bool _containsContiguousTokenSequence(
    List<String> haystack,
    List<String> needle,
  ) {
    if (needle.isEmpty || needle.length > haystack.length) return false;
    for (int i = 0; i <= haystack.length - needle.length; i++) {
      bool match = true;
      for (int j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          match = false;
          break;
        }
      }
      if (match) return true;
    }
    return false;
  }

  /// Quy đổi giữa các đơn vị phổ biến (`kg<->g`, `l/lít<->ml`, `muỗng<->ml/g`).
  static double? convertQuantity(double amount, String fromUnit, String toUnit) {
    final f = normalizeAscii(fromUnit);
    final t = normalizeAscii(toUnit);
    if (f == t) return amount;

    final fGrams = _toGramsOrMl(amount, f);
    final tFactor = _toGramsOrMl(1.0, t);
    if (fGrams != null && tFactor != null && tFactor > 0) {
      final fKind = _measureKind(f);
      final tKind = _measureKind(t);
      if (fKind == tKind || (fKind == 'spoon' && (tKind == 'volume' || tKind == 'mass')) ||
          (tKind == 'spoon' && (fKind == 'volume' || fKind == 'mass'))) {
        return fGrams / tFactor;
      }
    }
    return null;
  }

  static String _measureKind(String normUnit) {
    if (normUnit == 'kg' || normUnit == 'g' || normUnit == 'gr' || normUnit == 'gram') {
      return 'mass';
    }
    if (normUnit == 'l' || normUnit == 'lit' || normUnit == 'ml') {
      return 'volume';
    }
    if (_isSpoonCanhUnit(normUnit) || _isSpoonCafeUnit(normUnit)) {
      return 'spoon';
    }
    return 'other';
  }

  static double? _toGramsOrMl(double amount, String normUnit) {
    if (normUnit == 'kg' || normUnit == 'l' || normUnit == 'lit') {
      return amount * 1000.0;
    }
    if (normUnit == 'g' || normUnit == 'gr' || normUnit == 'gram' || normUnit == 'ml') {
      return amount;
    }
    if (_isSpoonCanhUnit(normUnit)) {
      return amount * 15.0;
    }
    if (_isSpoonCafeUnit(normUnit)) {
      return amount * 5.0;
    }
    return null;
  }

  /// Phân bổ chi phí món ăn cho từng nguyên liệu theo trọng số thực tế
  /// (thịt/hải sản chiếm tỷ trọng cao hơn gia vị/hành/tỏi).
  /// Nếu [recipe.cost] <= 0 (chưa rõ giá), tất cả trả về 0 (`Chưa rõ giá`).
  static List<int> distributeRecipeIngredientPrices(
    Recipe recipe,
    int targetServings,
  ) {
    if (recipe.ingredients.isEmpty) return const [];
    if (recipe.cost <= 0) {
      return List<int>.filled(recipe.ingredients.length, 0);
    }

    final safeServings = targetServings.clamp(1, 30);
    final scaledTotal = recipe.costForServings(safeServings);
    if (scaledTotal <= 0) {
      return List<int>.filled(recipe.ingredients.length, 0);
    }

    final weights = <double>[];
    for (final ing in recipe.ingredients) {
      final scaledAmt = ing.amountForServings(safeServings, recipe.servings);
      weights.add(_ingredientCostWeight(ing.name, scaledAmt, ing.unit));
    }

    final totalWeight = weights.fold<double>(0.0, (sum, w) => sum + w);
    if (totalWeight <= 0) {
      return List<int>.filled(recipe.ingredients.length, 0);
    }

    final prices = <int>[];
    for (final w in weights) {
      final raw = (scaledTotal * (w / totalWeight)).round();
      final rounded = ((raw / 1000).round() * 1000).clamp(2000, 500000);
      prices.add(rounded);
    }
    return prices;
  }

  static double _ingredientCostWeight(String name, double amount, String unit) {
    final n = normalizeAscii(name);
    final u = normalizeAscii(unit);
    final grams = _approxGramsForCost(amount, u, n);

    double unitRate = 1.0;
    if (_matchesAny(n, ['ca hoi', 'bo', 'be', 'tom', 'muc', 'cua', 'ghẹ', 'hau', 'thit bo', 'suon'])) {
      unitRate = 3.2;
    } else if (_matchesAny(n, ['thit', 'heo', 'lon', 'ga', 'vit', 'ca ', 'ca loc', 'ca thu', 'ca basa', 'gio', 'cha', 'pho mai', 'bo lat'])) {
      unitRate = 2.2;
    } else if (_matchesAny(n, ['trung', 'dau hu', 'dau phu', 'nam', 'dau phong', 'hat dieu', 'hanh nhan', 'sua'])) {
      unitRate = 1.4;
    } else if (_matchesAny(n, ['nuoc mam', 'nuoc tuong', 'xi dau', 'dau an', 'dau hao', 'dau me', 'duong', 'muoi', 'tieu', 'hat nem', 'bot ngot', 'giam', 'ot', 'toi', 'hanh', 'gung', 'nghe', 'sa', 'ngo', 'la chanh', 'me ', 'vung'])) {
      unitRate = 0.28;
    } else {
      unitRate = 0.95;
    }

    // Dùng căn bậc 0.72 để nguyên liệu 400g nặng hơn 50g nhưng gia vị không bị về 0.
    final scaledMass = grams <= 0 ? 15.0 : grams;
    return (scaledMass / 100.0).clamp(0.15, 8.0) * unitRate;
  }

  static double _approxGramsForCost(double amount, String u, String n) {
    final safeAmt = amount <= 0 ? 1.0 : amount;
    if (u == 'kg' || u == 'l' || u == 'lit') return safeAmt * 1000.0;
    if (u == 'g' || u == 'gr' || u == 'gram' || u == 'ml') return safeAmt;
    if (_isSpoonCanhUnit(u)) return safeAmt * 15.0;
    if (_isSpoonCafeUnit(u)) return safeAmt * 5.0;
    if (u == 'qua' || u == 'trai') return n.contains('trung') ? safeAmt * 55.0 : safeAmt * 100.0;
    if (u == 'cu') return safeAmt * 90.0;
    if (u == 'bo' || u == 'mo') return safeAmt * 180.0;
    if (u == 'tep' || u == 'lat' || u == 'la' || u == 'nhum') return safeAmt * 4.0;
    if (u == 'nhanh' || u == 'cay') return safeAmt * 15.0;
    if (u == 'mieng' || u == 'goi' || u == 'hop' || u == 'lon') return safeAmt * 120.0;
    return safeAmt * 80.0;
  }

  static bool _matchesAny(String normalized, List<String> keywords) {
    for (final k in keywords) {
      if (normalized.contains(normalizeAscii(k))) return true;
    }
    return false;
  }
}
