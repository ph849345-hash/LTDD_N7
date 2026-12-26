import '../models/app_models.dart';

/// Bộ phân loại dinh dưỡng, đối tượng phù hợp & kiểm tra dị ứng/không thích
/// đồng bộ 1-1 với `DietaryTagClassifier` ở Backend (so khớp nguyên cụm từ có ranh giới từ).
class DietaryMatcher {
  DietaryMatcher._();

  static const String dietVegetarian = 'chay';
  static const String dietLowOil = 'it_dau';
  static const String dietLowSugar = 'it_duong';
  static const String dietHighProtein = 'giau_dam';

  static const String audienceAdult = 'nguoi_lon';
  static const String audienceChildren = 'tre_em';
  static const String audienceElderly = 'nguoi_lon_tuoi';
  static const String audiencePregnant = 'phu_nu_mang_thai';

  static const List<String> allDietKeys = [
    dietVegetarian,
    dietLowOil,
    dietLowSugar,
    dietHighProtein,
  ];

  static const List<String> specialAudienceKeys = [
    audienceChildren,
    audienceElderly,
    audiencePregnant,
  ];

  static const List<String> allAudienceKeys = [
    audienceAdult,
    audienceChildren,
    audienceElderly,
    audiencePregnant,
  ];

  static const List<String> suggestedLikes = [
    'Thanh đạm',
    'Không cay',
    'Cay nhẹ',
    'Món nước',
    'Món hấp/luộc',
    'Món nướng',
    'Nấu nhanh dưới 20p',
    'Đậm vị gia đình',
  ];

  static const List<String> suggestedAllergies = [
    'Hải sản',
    'Tôm',
    'Cá',
    'Đậu phộng',
    'Sữa',
    'Trứng',
    'Nấm',
    'Đậu nành',
    'Gluten',
  ];

  static const List<String> suggestedDislikes = [
    'Hành lá',
    'Ngò rí',
    'Tỏi',
    'Ớt',
    'Mắm tôm',
    'Thịt mỡ',
  ];

  static String dietLabel(String key) {
    switch (normalizeDiet(key)) {
      case dietVegetarian:
        return 'Món chay';
      case dietLowOil:
        return 'Ít dầu';
      case dietLowSugar:
        return 'Ít đường';
      case dietHighProtein:
        return 'Giàu đạm';
      default:
        return key;
    }
  }

  static String audienceLabel(String key) {
    switch (normalizeAudience(key)) {
      case audienceChildren:
        return 'Trẻ em';
      case audienceElderly:
        return 'Người lớn tuổi';
      case audiencePregnant:
        return 'Phụ nữ mang thai';
      case audienceAdult:
        return 'Người lớn';
      default:
        return key;
    }
  }

  static const List<String> _meatOrSeafoodPhrases = [
    'thit', 'thit heo', 'thit lon', 'thit bo', 'thit ga', 'thit vit', 'ba chi',
    'suon', 'suon non', 'suon cot let', 'uc ga', 'dui ga', 'ga ta', 'ga chien',
    'ga nuong', 'ga hap', 'bo luc lac', 'pho bo', 'bun bo', 'bo xao',
    'ca hoi', 'ca loc', 'ca thu', 'ca ngu', 'ca dieu hong', 'ca basa', 'ca tra', 'ca nuc', 'ca ro phi',
    'ca kho', 'ca chien', 'ca tuoi', 'ca fillet',
    'chao ca', 'cha ca', 'tom', 'tom tuoi', 'muc', 'muc tuoi', 'cua', 'ngheu',
    'so huyet', 'so diep', 'hai san', 'xuc xich', 'pate', 'cha lua', 'cha com',
    'gio lua', 'nuoc mam', 'mam tom', 'mam nem', 'dau hao', 'ruoc', 'xuong ong', 'xuong heo', 'xuong bo',
  ];

  static const List<String> _highOilPhrases = [
    'chien ngap dau', 'chien gion', 'ga ran', 'khoai tay chien', 'quay gion',
    'banh xeo', 'mo heo', 'top mo', 'cha gio', 'nem ran', 'xao nhieu dau',
  ];

  static const List<String> _highSugarPhrases = [
    'che', 'che ba mau', 'tra sua', 'banh ngot', 'banh flan', 'kem tuoi', 'mut', 'siro',
    'sua dac', 'caramel', 'sot mat ong', 'chua ngot', 'nuoc mau',
  ];

  static const List<String> _highProteinPhrases = [
    'ca hoi', 'ca loc', 'ca thu', 'ca kho', 'uc ga', 'dui ga', 'thit bo', 'thit heo',
    'thit ga', 'suon', 'tom', 'muc', 'trung', 'trung ga', 'trung vit', 'dau hu',
    'dau phu', 'dau nanh', 'dau xanh', 'dau trang', 'hai san', 'bo luc lac', 'cha com', 'thit vien',
  ];

  static const List<String> _spicyOrStrongPhrases = [
    'sa te', 'ot hiem', 'ot tuoi', 'ot bot', 'ot do', 'chua cay', 'lau thai', 'tom yum',
    'mi cay', 'mam tom', 'pha lau', 'ruou', 'bia', 'cay nong', 'sot cay',
  ];

  static const List<String> _rawOrPregnancyCautionPhrases = [
    'ca song', 'goi ca', 'sushi', 'sashimi', 'bo tai', 'thit tai', 'mam tom', 'mam nem',
    'ruou', 'bia', 'pate', 'pha lau', 'long dao', 'trung long dao', 'ca ngu dai duong',
  ];

  static const List<String> _hardOrHeavyForElderly = [
    'chien ngap dau', 'ga ran', 'pha lau', 'sa te', 'mi cay', 'lau thai', 'mam tom', 'nuong than', 'ba chi',
  ];

  static const Map<String, List<String>> _allergenAliases = {
    'hai san': [
      'hai san', 'tom', 'tom tuoi', 'tom the', 'tom su', 'cua', 'cua bien', 'cua dong',
      'ghe', 'ghe tuoi', 'muc', 'muc tuoi', 'ngheu', 'so huyet', 'so diep', 'bach tuoc',
      'ca hoi', 'ca loc', 'ca thu', 'ca ngu', 'ca dieu hong', 'ca basa', 'ca tra', 'ca nuc', 'ca ro phi',
      'ca kho', 'ca chien', 'ca tuoi', 'cha ca', 'dau hao',
    ],
    'tom': ['tom', 'tom tuoi', 'tom the', 'tom su', 'tom hum', 'tom kho', 'tep', 'mam tom', 'cha tom', 'ruoc'],
    'cua': ['cua', 'cua bien', 'cua dong', 'ghe', 'ghe tuoi', 'thit cua', 'banh canh ghe', 'bun rieu cua'],
    'ca': [
      'ca hoi', 'ca loc', 'ca thu', 'ca ngu', 'ca dieu hong', 'ca basa', 'ca tra', 'ca nuc', 'ca ro phi',
      'ca thac lac', 'ca kho', 'ca chien',
      'ca tuoi', 'ca fillet', 'chao ca', 'cha ca', 'nuoc mam',
    ],
    'dau phong': ['dau phong', 'lac', 'bo dau phong'],
    'sua': ['sua', 'sua tuoi', 'sua dac', 'pho mai', 'bo lat', 'kem tuoi', 'whipping'],
    'trung': ['trung', 'trung ga', 'trung vit', 'trung cut'],
    'nam': ['nam', 'nam kim cham', 'nam huong', 'nam rom', 'nam dong co', 'nam mo'],
    'dau nanh': ['dau hu', 'dau phu', 'dau nanh', 'nuoc tuong', 'tuong den'],
    'gluten': ['banh mi', 'mi y', 'mi quang', 'bot mi', 'banh canh'],
    'hanh': ['hanh', 'hanh la', 'hanh tay', 'hanh tim'],
    'hanh la': ['hanh la', 'hanh'],
    'toi': ['toi', 'toi bam'],
    'ot': ['ot', 'ot tuoi', 'ot do', 'ot hiem', 'ot bot', 'ot bam', 'sa te'],
    'ngo': ['ngo', 'ngo ri', 'rau mui', 'rau thom'],
    'ngo ri': ['ngo ri', 'ngo', 'rau mui'],
    'mam tom': ['mam tom', 'bun dau mam tom', 'bun dau cha com'],
    'thit mo': ['ba chi', 'mo heo', 'top mo', 'thit mo'],
  };

  static const List<List<String>> _ingredientSynonymGroups = [
    ['can o', 'tan o', 'cai cuc'],
    ['dau hu', 'dau phu', 'dau khuon'],
    ['dau phong', 'lac'],
    ['thit heo', 'thit lon'],
    ['ngo ri', 'rau mui'],
    ['dua leo', 'dua chuot'],
    ['bap', 'ngo'],
    ['thom', 'dua', 'khom'],
  ];

  static bool matchesIngredientQuery(Recipe r, String rawQuery) {
    final normQ = normalize(rawQuery);
    if (normQ.isEmpty) return true;
    final variants = <String>{normQ};
    for (final group in _ingredientSynonymGroups) {
      if (group.any((g) => normQ.contains(g) || g.contains(normQ))) {
        variants.addAll(group);
      }
    }
    final normName = normalize(r.name);
    if (variants.any((v) => normName.contains(v))) return true;
    for (final ing in r.ingredients) {
      final normIng = normalize(ing.name);
      if (variants.any((v) => normIng.contains(v))) return true;
    }
    return false;
  }

  static const Map<String, String> _diacriticMap = {
    'à': 'a', 'á': 'a', 'ả': 'a', 'ã': 'a', 'ạ': 'a',
    'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ẳ': 'a', 'ẵ': 'a', 'ặ': 'a',
    'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ẩ': 'a', 'ẫ': 'a', 'ậ': 'a',
    'è': 'e', 'é': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ẹ': 'e',
    'ê': 'e', 'ề': 'e', 'ế': 'e', 'ể': 'e', 'ễ': 'e', 'ệ': 'e',
    'ì': 'i', 'í': 'i', 'ỉ': 'i', 'ĩ': 'i', 'ị': 'i',
    'ò': 'o', 'ó': 'o', 'ỏ': 'o', 'õ': 'o', 'ọ': 'o',
    'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ổ': 'o', 'ỗ': 'o', 'ộ': 'o',
    'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ở': 'o', 'ỡ': 'o', 'ợ': 'o',
    'ù': 'u', 'ú': 'u', 'ủ': 'u', 'ũ': 'u', 'ụ': 'u',
    'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ử': 'u', 'ữ': 'u', 'ự': 'u',
    'ỳ': 'y', 'ý': 'y', 'ỷ': 'y', 'ỹ': 'y', 'ỵ': 'y',
    'đ': 'd',
  };

  static List<String> effectiveDietaryTags(Recipe r) {
    if (r.dietaryTags.isNotEmpty) return r.dietaryTags;
    return computeDietaryTags(r);
  }

  static List<String> effectiveAudiences(Recipe r) {
    if (r.suitableFor.isNotEmpty) return r.suitableFor;
    return computeSuitableAudiences(r);
  }

  static List<String> computeDietaryTags(Recipe r) {
    final paddedText = _fullSearchablePaddedText(r);
    final cat = normalize(r.category);
    final paddedName = _padWords(r.name);
    final tags = <String>[];

    final isVeg = cat.contains('chay') ||
        _containsPhrase(paddedName, 'chay') ||
        !_containsAnyPhrase(paddedText, _meatOrSeafoodPhrases);
    if (isVeg) tags.add(dietVegetarian);

    final isLowOil = !_containsAnyPhrase(paddedText, _highOilPhrases) &&
        (_containsAnyPhrase(paddedName, const [
              'luoc', 'hap', 'canh', 'chao', 'sup', 'salad',
              'goi', 'pho', 'bun', 'hu tieu', 'banh cuon', 'tron',
            ]) ||
            !_containsAnyPhrase(paddedName, const ['chien', 'ran', 'xao']));
    if (isLowOil) tags.add(dietLowOil);

    final isLowSugar = !_containsAnyPhrase(paddedText, _highSugarPhrases);
    if (isLowSugar) tags.add(dietLowSugar);

    final isHighProtein = _containsAnyPhrase(paddedText, _highProteinPhrases);
    if (isHighProtein) tags.add(dietHighProtein);

    return tags;
  }

  static List<String> computeSuitableAudiences(Recipe r) {
    final paddedText = _fullSearchablePaddedText(r);
    final paddedName = _padWords(r.name);
    final audiences = <String>[audienceAdult];

    final hasSpicy = _containsAnyPhrase(paddedText, _spicyOrStrongPhrases);
    final hasHighOil = _containsAnyPhrase(paddedText, _highOilPhrases);

    if (!hasSpicy && !_containsPhrase(paddedName, 'cay') && !_containsPhrase(paddedName, 'lau')) {
      audiences.add(audienceChildren);
    }

    final elderlyFriendly = !hasSpicy &&
        !hasHighOil &&
        !_containsAnyPhrase(paddedText, _hardOrHeavyForElderly) &&
        _containsAnyPhrase(paddedName, const [
          'canh', 'chao', 'sup', 'hap', 'luoc', 'ca', 'dau', 'salad',
          'pho', 'bun', 'trung', 'rau', 'banh cuon', 'goi cuon', 'kho',
        ]);
    if (elderlyFriendly) {
      audiences.add(audienceElderly);
    }

    final pregnancySafe = !hasSpicy && !_containsAnyPhrase(paddedText, _rawOrPregnancyCautionPhrases);
    if (pregnancySafe) {
      audiences.add(audiencePregnant);
    }

    return audiences;
  }

  static List<String> findConflictingTerms(Recipe r, Iterable<String> excludedTerms) {
    final list = excludedTerms.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (list.isEmpty) return const [];
    final paddedText = _fullSearchablePaddedText(r);
    final hits = <String>[];
    final seen = <String>{};
    for (final term in list) {
      final norm = normalize(term);
      if (norm.isEmpty || !seen.add(norm)) continue;
      if (_matchesSingleExclusion(paddedText, term)) {
        hits.add(term);
      }
    }
    return hits;
  }

  static bool matchesFamilyProfile(
    Recipe r, {
    required Iterable<String> requiredAudiences,
    required Iterable<String> requiredDiets,
    required Iterable<String> excludedTerms,
  }) {
    if (findConflictingTerms(r, excludedTerms).isNotEmpty) return false;
    final audiences = effectiveAudiences(r);
    for (final req in requiredAudiences) {
      final norm = normalizeAudience(req);
      if (norm.isNotEmpty && norm != audienceAdult && !audiences.contains(norm)) {
        return false;
      }
    }
    final diets = effectiveDietaryTags(r);
    for (final req in requiredDiets) {
      final norm = normalizeDiet(req);
      if (norm.isNotEmpty && !diets.contains(norm)) {
        return false;
      }
    }
    return true;
  }

  static bool _matchesSingleExclusion(String paddedNormalizedText, String rawTerm) {
    final normTerm = normalize(rawTerm);
    if (normTerm.isEmpty) return false;
    final aliases = _allergenAliases[normTerm];
    if (aliases != null) {
      return _containsAnyPhrase(paddedNormalizedText, aliases);
    }
    return _containsPhrase(paddedNormalizedText, normTerm);
  }

  static String normalizeAudience(String raw) {
    final n = normalize(raw);
    if (n.isEmpty || n == 'tat ca') return '';
    if (n.contains('tre em') || n == 'tre_em' || n == 'be') return audienceChildren;
    if (n.contains('lon tuoi') || n == 'nguoi_lon_tuoi' || n.contains('nguoi gia')) return audienceElderly;
    if (n.contains('mang thai') || n == 'phu_nu_mang_thai' || n.contains('ba bau') || n.contains('me bau')) {
      return audiencePregnant;
    }
    if (n.contains('nguoi lon') || n == 'nguoi_lon') return audienceAdult;
    return n;
  }

  static String normalizeDiet(String raw) {
    final n = normalize(raw);
    if (n.isEmpty || n == 'tat ca') return '';
    if (n.contains('chay') || n == 'an_chay') return dietVegetarian;
    if (n.contains('it dau') || n == 'it_dau' || n.contains('it chat beo') || n == 'it_chat_beo') {
      return dietLowOil;
    }
    if (n.contains('it duong') || n == 'it_duong') return dietLowSugar;
    if (n.contains('giau dam') || n == 'giau_dam' || n.contains('protein')) return dietHighProtein;
    return n;
  }

  static String _fullSearchablePaddedText(Recipe r) {
    final sb = StringBuffer(' ');
    sb
      ..write(_wordTokens(r.name))
      ..write(' ')
      ..write(_wordTokens(r.category))
      ..write(' ')
      ..write(_wordTokens(_stripNegatedClauses(r.description)))
      ..write(' ');
    for (final ing in r.ingredients) {
      sb
        ..write(_wordTokens(ing.name))
        ..write(' ');
    }
    for (final step in r.steps) {
      sb
        ..write(_wordTokens(_stripNegatedClauses(step)))
        ..write(' ');
    }
    return sb.toString().replaceAll(RegExp(r'\s+'), ' ');
  }

  static String _stripNegatedClauses(String raw) {
    if (raw.trim().isEmpty) return '';
    return normalize(raw).replaceAll(
      RegExp(r'\bkhong\s+(can|dung|co|chua|bo|cho|them|su dung)\b[^,.;\-\n]*'),
      ' ',
    );
  }

  static String _padWords(String raw) => ' ${_wordTokens(raw)} ';

  static String _wordTokens(String raw) =>
      normalize(raw).replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  static bool _containsPhrase(String paddedHaystack, String phrase) {
    final clean = _wordTokens(phrase);
    if (clean.isEmpty) return false;
    return paddedHaystack.contains(' $clean ');
  }

  static bool _containsAnyPhrase(String paddedHaystack, List<String> phrases) {
    for (final p in phrases) {
      if (_containsPhrase(paddedHaystack, p)) return true;
    }
    return false;
  }

  static String normalize(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final lower = raw.toLowerCase().trim().replaceAll(RegExp(r'[\u0300-\u036f]'), '');
    final sb = StringBuffer();
    for (var i = 0; i < lower.length; i++) {
      final ch = lower[i];
      sb.write(_diacriticMap[ch] ?? ch);
    }
    return sb.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
