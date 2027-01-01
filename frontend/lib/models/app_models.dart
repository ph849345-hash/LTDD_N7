import '../services/api_service.dart';

/// Ánh xạ tên món ăn / nguyên liệu sang đường dẫn ảnh riêng biệt trong `assets/images/`.
class SmartCookAssetResolver {
  /// Giữ lại URL ảnh thật / ảnh đã xác minh; tuyệt đối không gắn nhầm ảnh món khác hay
  /// chia sẻ cùng một ảnh cho nhiều món không liên quan.
  static String recipeImage(String id, String name, String? rawUrl) {
    if (rawUrl != null) {
      final trimmed = rawUrl.trim();
      if (trimmed.isNotEmpty &&
          trimmed != 'assets/images/food_hero.png' &&
          trimmed != 'assets/images/banners/home_hero.png' &&
          !trimmed.endsWith('/assets/images/food_hero.png') &&
          !trimmed.endsWith('/assets/images/banners/home_hero.png')) {
        return trimmed;
      }
    }
    final n = name.toLowerCase();
    // Chỉ dùng các tài nguyên offline đã xác minh khớp 1-1 với món ăn thực tế:
    if (n.contains('cần ô') || n.contains('tần ô') || n.contains('cải cúc')) {
      if (n.contains('cá')) return 'assets/images/recipes/real_canh_can_o_ca.jpg';
      if (n.contains('chay') || n.contains('đậu hũ')) return 'assets/images/recipes/real_canh_can_o_chay.jpg';
      return 'assets/images/recipes/real_canh_can_o.jpg';
    }
    if (n.contains('bún đậu') && n.contains('chay')) {
      return 'assets/images/recipes/real_bun_dau_chay.jpg';
    }
    if (n.contains('bún đậu')) return 'assets/images/recipes/real_bun_dau.jpg';
    if (n.contains('bánh mì thịt')) return 'assets/images/recipes/banh_mi.jpg';
    if (n.contains('cá hồi sốt mật ong')) return 'assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg';
    if (n.contains('bún gà trộn')) return 'assets/images/recipes/real_bun_ga_tron.jpg';
    if (n.contains('bún bò huế') || n == 'bún bò') return 'assets/images/recipes/real_bun_bo.jpg';
    if (n.contains('cơm gà nướng chanh')) return 'assets/images/recipes/real_com_ga_nuong.jpg';
    if (n.contains('súp nấm')) return 'assets/images/recipes/real_sup_nam.jpg';
    if (n.contains('cải xanh xào')) return 'assets/images/recipes/real_cai_xanh_xao.jpg';
    if (n.contains('canh bí xanh nấu tôm')) return 'assets/images/recipes/real_canh_bi_xanh.jpg';
    return dishPlaceholderSvg(name);
  }

  /// Trả về token SVG minh họa theo nhóm món khi công thức chưa có ảnh thật (tuyệt đối không gắn nhầm ảnh món khác).
  static String dishPlaceholderSvg(String name) {
    final n = name.toLowerCase();
    if (n.contains('sinh tố') ||
        n.contains('trà ') ||
        n.startsWith('trà') ||
        n.contains('nước ép') ||
        n.contains('cà phê') ||
        n.contains('sữa hạt') ||
        n.contains('nước mát')) {
      return 'svg-dish:drink';
    }
    if (n.contains('chè') ||
        n.contains('bánh flan') ||
        n.contains('bánh chuối') ||
        n.contains('bánh ngọt') ||
        n.contains('pancake') ||
        n.contains('tráng miệng') ||
        n.contains('kem ')) {
      return 'svg-dish:dessert';
    }
    if (n.contains('cháo')) return 'svg-dish:porridge';
    if (n.contains('canh') || n.contains('súp') || n.contains('lẩu')) {
      return 'svg-dish:soup';
    }
    if (n.contains('phở') ||
        n.contains('bún') ||
        n.contains('hủ tiếu') ||
        n.contains('bánh canh') ||
        n.contains('miến') ||
        n.contains('mì ') ||
        n.startsWith('mì') ||
        n.contains('nui')) {
      return 'svg-dish:noodle';
    }
    if (n.contains('bánh mì') ||
        n.contains('sandwich') ||
        n.contains('burger') ||
        n.contains('toast')) {
      return 'svg-dish:bread';
    }
    if (n.contains('salad') || n.contains('gỏi') || n.contains('nộm')) {
      return 'svg-dish:salad';
    }
    if (n.contains('cơm') || n.contains('xôi')) return 'svg-dish:rice';
    if (n.contains('nướng') ||
        n.contains('chiên') ||
        n.contains('rán') ||
        n.contains('xào') ||
        n.contains('kho') ||
        n.contains('hấp') ||
        n.contains('luộc') ||
        n.contains('sốt') ||
        n.contains('rim')) {
      return 'svg-dish:plate';
    }
    return 'svg-dish:general';
  }

  static String ingredientImage(String name, String? rawUrl, {String? category}) {
    if (rawUrl != null && rawUrl.isNotEmpty) return rawUrl;
    final n = name.toLowerCase();
    final cat = (category ?? '').toLowerCase();

    // Ưu tiên nhận diện Thức ăn thừa / món đã nấu chín trước khi khớp nguyên liệu sống
    if (cat.contains('thức ăn thừa') ||
        cat.contains('đồ ăn thừa') ||
        n.contains('thức ăn thừa') ||
        n.contains('đồ ăn thừa') ||
        n.contains('cơm nguội') ||
        n.contains('thịt kho') ||
        n.contains('cá kho') ||
        n.contains('cá chiên') ||
        n.contains('canh ') ||
        n.contains(' xào') ||
        n.contains(' luộc') ||
        n.contains(' rim') ||
        n.contains(' nướng') ||
        n.contains(' hầm') ||
        n.contains('cháo ') ||
        n.contains('súp ') ||
        n.contains('hộp cơm') ||
        n.contains('còn dư')) {
      return 'svg-ingredient:leftover_dish';
    }

    if (n.contains('cà chua bi')) return 'assets/images/ingredients/ca_chua_bi.jpg';
    if (n.contains('cà chua')) return 'assets/images/ingredients/ca_chua.jpg';
    if (n.contains('chuối')) return 'assets/images/ingredients/chuoi.jpg';
    if (n.contains('trứng')) return 'assets/images/ingredients/trung_ga.jpg';
    if (n.contains('rau muống')) return 'assets/images/ingredients/rau_muong.jpg';
    if (n.contains('cần ô') ||
        n.contains('tần ô') ||
        n.contains('cải cúc') ||
        n.contains('cần tây') ||
        n.contains('mồng tơi') ||
        n.contains('rau ngót') ||
        n.contains('rau đay') ||
        n.contains('rau dền') ||
        n.contains('rau lang') ||
        n.contains('tía tô') ||
        n.contains('kinh giới') ||
        n.contains('diếp cá') ||
        n.contains('lá hẹ') ||
        n == 'hẹ') {
      return 'svg-ingredient:leafy_greens';
    }
    if (n.contains('rau thơm') || n.contains('rau mùi') || n.contains('ngò')) {
      return 'assets/images/ingredients/rau_thom.jpg';
    }
    if (n.contains('bông cải') || n.contains('súp lơ')) {
      return 'assets/images/ingredients/bong_cai_xanh.jpg';
    }
    if (n.contains('xà lách') || n.contains('rau diếp')) {
      return 'assets/images/ingredients/xa_lach.jpg';
    }
    if (n.contains('củ cải đỏ')) {
      return 'assets/images/ingredients/cu_cai_do.jpg';
    }
    if (n.contains('cải')) return 'assets/images/ingredients/rau_cai.jpg';
    if (n.contains('sữa')) return 'assets/images/ingredients/sua_tuoi.jpg';
    if (n.contains('thịt bò')) return 'assets/images/ingredients/thit_bo.jpg';
    if (n.contains('thịt heo') || n.contains('thịt lợn')) return 'assets/images/ingredients/thit_heo.jpg';
    if (n.contains('ức gà') || n.contains('đùi gà') || RegExp(r'(^|\s)gà(\s|$)').hasMatch(n)) {
      return 'assets/images/ingredients/thit_ga.jpg';
    }
    if (n.contains('cá hồi') || n.contains('cá fillet') || RegExp(r'(^|\s)cá(\s|$)').hasMatch(n)) {
      return 'assets/images/ingredients/ca_tuoi.jpg';
    }
    if (n.contains('tôm')) return 'assets/images/ingredients/tom_tuoi.jpg';
    if (n.contains('cà rốt')) return 'assets/images/ingredients/ca_rot.jpg';
    if (n.contains('khoai tây') || n.contains('khoai')) return 'assets/images/ingredients/khoai_tay.jpg';
    if (n.contains('hành tây') || n.contains('hành lá') || n.contains('hành')) return 'assets/images/ingredients/hanh.jpg';
    if (n.contains('tỏi') || n.contains('tỏi băm')) return 'assets/images/ingredients/toi.jpg';
    if (n.contains('gừng')) return 'assets/images/ingredients/gung.jpg';
    if (n.contains('nấm')) return 'assets/images/ingredients/nam.jpg';
    if (n.contains('bơ lạt') || n.contains('bơ động vật')) return 'assets/images/ingredients/bo_lat.jpg';
    if (n.contains('bơ sáp') ||
        n.contains('quả bơ') ||
        (n.contains('bơ') && (n.contains('trái') || cat.contains('trái cây')))) {
      return 'assets/images/ingredients/bo_sap.jpg';
    }
    if (n.contains('bơ')) return 'assets/images/ingredients/bo_lat.jpg';
    if (n.contains('bí đỏ') || n.contains('bí xanh') || n.contains('bí')) return 'assets/images/ingredients/bi_xanh.jpg';
    // Các nguyên liệu phổ biến có sẵn ảnh riêng
    if (n.contains('bún') || n.contains('bún tươi')) return 'assets/images/ingredients/bun.jpg';
    if (n.contains('dưa leo') || n.contains('dưa chuột')) return 'assets/images/ingredients/dua_leo.jpg';
    if (n.contains('đậu xanh')) return 'assets/images/ingredients/dau_xanh.jpg';
    if (n.contains('đậu phộng') || n.contains('lạc') || n.contains('đậu phộng rang')) return 'assets/images/ingredients/dau_phong.jpg';
    if (n.contains('rau thơm') || n.contains('rau mùi') || n.contains('ngò')) return 'assets/images/ingredients/rau_thom.jpg';
    if (n.contains('mật ong')) return 'assets/images/ingredients/mat_ong.jpg';
    if (n.contains('việt quất')) return 'assets/images/ingredients/viet_quat.jpg';
    if (n.contains('chanh dây') || n.contains('chanh leo')) return 'svg-ingredient:fruit';
    if (RegExp(r'(^|\s)(tắc|quất)(\s|$)').hasMatch(n)) {
      return 'svg-ingredient:orange';
    }
    if (n.contains('chanh') || n.contains('chanh vàng')) return 'assets/images/ingredients/chanh.jpg';
    if (n.contains('ớt chuông')) return 'assets/images/ingredients/ot_chuong.jpg';
    if (n.contains('ớt') || n.contains('ớt đỏ') || n.contains('ớt tươi')) return 'assets/images/ingredients/ot_do.jpg';
    if (n.contains('rau bina') || n.contains('rau xanh')) return 'assets/images/ingredients/rau_cai.jpg';
    if (n.contains('cơm') || n.contains('gạo')) return 'assets/images/ingredients/com_trang.jpg';
    if (n.contains('mì') || n.contains('phở') || n.contains('bánh phở')) return 'assets/images/ingredients/banh_pho.jpg';
    if (n.contains('đậu hũ') || n.contains('đậu phụ') || n.contains('đậu khuôn')) return 'assets/images/ingredients/dau_phu.jpg';
    if (n.contains('tiêu') || n.contains('hạt tiêu')) return 'assets/images/ingredients/tieu.jpg';
    if (n.contains('hạt khô') ||
        n.contains('hạt điều') ||
        n.contains('hạnh nhân') ||
        n.contains('óc chó') ||
        n.contains('hạt dẻ') ||
        n.contains('các loại hạt')) {
      return 'assets/images/ingredients/hat_kho.jpg';
    }
    if (n.contains('mứt') || n.contains('sốt đỏ')) return 'assets/images/ingredients/mut_sot_do.jpg';
    if (n.contains('xốt') || n.contains('nước sốt') || n.contains('sốt ') || n.contains('gia vị')) {
      return 'assets/images/ingredients/xot_gia_vi.jpg';
    }
    if (n.contains('dầu ăn') || n.contains('dầu olive') || n.contains('dầu')) return 'assets/images/ingredients/dau_an.jpg';
    if (n.contains('muối')) return 'assets/images/ingredients/tieu.jpg';
    if (n.contains('đường')) return 'assets/images/ingredients/tieu.jpg';
    if (n.contains('nước mắm') || n.contains('mắm')) return 'assets/images/ingredients/nuoc_mam.jpg';
    if (n.contains('tương') || n.contains('xì dầu') || n.contains('nước tương')) return 'assets/images/ingredients/nuoc_mam.jpg';
    if (n.contains('nước ép cam') || n.contains('nước cam')) return 'assets/images/ingredients/nuoc_cam.jpg';
    if (RegExp(r'(^|\s)cam(\s|$)').hasMatch(n) ||
        n.contains('cam sành') ||
        n.contains('cam vàng') ||
        n.contains('cam tươi')) {
      return 'assets/images/ingredients/cam.jpg';
    }
    // Vector riêng cho trái cây và nguyên liệu khác (không gán nhầm hình rau cải)
    if (n.contains('táo') || n.contains('lê')) return 'svg-ingredient:apple';
    if (n.contains('quýt') || n.contains('bưởi')) return 'svg-ingredient:orange';
    if (n.contains('dưa hấu')) return 'svg-ingredient:watermelon';
    if (RegExp(r'(^|\s)nho(\s|$)').hasMatch(n) ||
        n.contains('nho xanh') ||
        n.contains('nho đỏ') ||
        n.contains('nho đen') ||
        n.contains('nho tươi')) {
      return 'assets/images/ingredients/nho_xanh.jpg';
    }
    if (n.contains('xoài') || n.contains('đu đủ') || n.contains('dứa') || n.contains('thơm')) return 'svg-ingredient:mango';
    if (n.contains('dâu tây') || n.contains('dâu tằm') || n.contains('dâu')) return 'assets/images/ingredients/dau_tay.jpg';
    if (n.contains('cherry')) return 'svg-ingredient:strawberry';
    if (n.contains('bánh mì') || n.contains('bánh')) return 'svg-ingredient:bread';
    if (n.contains('phô mai') || n.contains('cheese')) return 'svg-ingredient:cheese';
    if (n.contains('bắp') || n.contains('ngô')) return 'svg-ingredient:corn';
    if (n.contains('cà tím')) return 'svg-ingredient:eggplant';
    if (n.contains('ổi') ||
        n.contains('thanh long') ||
        n.contains('mận') ||
        n.contains('đào') ||
        n.contains('sầu riêng') ||
        n.contains('mít') ||
        n.contains('chôm chôm') ||
        n.contains('măng cụt') ||
        n.contains('vải') ||
        n.contains('nhãn') ||
        n.contains('lựu') ||
        n.contains('kiwi') ||
        n.contains('vú sữa') ||
        n.contains('mãng cầu') ||
        n.contains('dừa') ||
        n.contains('dưa lưới') ||
        n.contains('hồng xiêm') ||
        n.contains('hồng giòn') ||
        n.contains('trái cây')) {
      return 'svg-ingredient:fruit';
    }
    if (n.startsWith('rau ') || cat.contains('rau củ')) {
      return 'svg-ingredient:leafy_greens';
    }
    if (cat.contains('trái cây')) return 'svg-ingredient:fruit';
    if (cat.contains('đồ uống') || cat.contains('sữa')) return 'svg-ingredient:drink';
    if (cat.contains('thịt') || cat.contains('hải sản')) return 'svg-ingredient:meat';
    if (cat.contains('gia vị')) return 'svg-ingredient:spice';
    return 'svg-ingredient:generic';
  }

  static String stepImage(int stepIndex, String stepText) {
    final s = stepText.toLowerCase();
    if (s.contains('sơ chế') || s.contains('rửa')) return 'assets/images/cooking_steps/so_che.jpg';
    if (s.contains('ướp')) return 'assets/images/cooking_steps/uop_nguyen_lieu.jpg';
    if (s.contains('cắt') || s.contains('thái')) return 'assets/images/cooking_steps/cat_thai.jpg';
    if (s.contains('xào')) return 'assets/images/cooking_steps/xao.jpg';
    if (s.contains('chiên') || s.contains('áp chảo')) return 'assets/images/cooking_steps/chien.jpg';
    if (s.contains('nấu') || s.contains('luộc') || s.contains('đun') || s.contains('rim')) {
      return 'assets/images/cooking_steps/nau.jpg';
    }
    if (s.contains('dọn') || s.contains('bày') || s.contains('thưởng thức') || s.contains('hoàn')) {
      return 'assets/images/cooking_steps/trinh_bay.jpg';
    }
    return 'assets/images/cooking_steps/buoc_${stepIndex + 1}.jpg';
  }

  static bool isPlaceholderPostImage(String? rawUrl) {
    if (rawUrl == null) return true;
    final trimmed = rawUrl.trim();
    return trimmed.isEmpty ||
        trimmed == 'assets/images/food_hero.png' ||
        trimmed == 'assets/images/banners/home_hero.png' ||
        trimmed.endsWith('/assets/images/food_hero.png') ||
        trimmed.endsWith('/assets/images/banners/home_hero.png') ||
        trimmed.startsWith('svg-dish:') ||
        trimmed.startsWith('svg-ingredient:');
  }

  static String communityImage(String id, String? dishName, String? rawUrl) {
    if (rawUrl != null &&
        rawUrl.isNotEmpty &&
        rawUrl != 'assets/images/food_hero.png' &&
        rawUrl != 'assets/images/banners/home_hero.png') {
      return rawUrl;
    }
    if (dishName != null && dishName.trim().isNotEmpty) {
      return recipeImage(id, dishName, null);
    }
    return 'assets/images/community/post_$id.jpg';
  }
}

class AiRecipeStep {
  const AiRecipeStep({
    required this.action,
    required this.instruction,
    this.ingredientsUsed = const [],
    this.minutes = 5,
    this.doneCue = '',
  });

  final String action;
  final String instruction;
  final List<String> ingredientsUsed;
  final int minutes;
  final String doneCue;

  factory AiRecipeStep.fromJson(Map<String, dynamic> json) => AiRecipeStep(
        action: json['action']?.toString() ?? '',
        instruction: json['instruction']?.toString() ?? '',
        ingredientsUsed: (json['ingredientsUsed'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        minutes: (json['minutes'] as num?)?.toInt() ?? 5,
        doneCue: json['doneCue']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'action': action,
        'instruction': instruction,
        'ingredientsUsed': ingredientsUsed,
        'minutes': minutes,
        'doneCue': doneCue,
      };
}

class AiNutritionEstimate {
  const AiNutritionEstimate({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.isEstimate = true,
    this.note = 'Ước lượng tham khảo theo công thức AI.',
  });

  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final bool isEstimate;
  final String note;

  factory AiNutritionEstimate.fromJson(Map<String, dynamic> json) =>
      AiNutritionEstimate(
        calories: (json['calories'] as num?)?.toInt() ?? 0,
        protein: (json['protein'] as num?)?.toDouble() ?? 0,
        carbs: (json['carbs'] as num?)?.toDouble() ?? 0,
        fat: (json['fat'] as num?)?.toDouble() ?? 0,
        isEstimate: json['isEstimate'] != false,
        note: json['note']?.toString() ??
            'Ước lượng tham khảo theo công thức AI.',
      );

  Map<String, dynamic> toJson() => {
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'isEstimate': isEstimate,
        'note': note,
      };
}

class Recipe {
  Recipe({
    required this.id,
    required this.name,
    required this.category,
    required this.minutes,
    this.prepMinutes,
    this.cookMinutes,
    required this.difficulty,
    required this.cost,
    required this.servings,
    required this.description,
    required this.ingredients,
    required this.steps,
    List<int>? stepDurations,
    this.saved = false,
    this.rating = 4.8,
    this.reviewCount = 0,
    this.cookedTestedCount = 0,
    this.accuracyRating,
    this.authorId,
    this.authorName,
    this.authorAvatarUrl,
    this.isOwner = false,
    this.privacy = 'Công khai',
    this.privacyKey = 'public',
    this.createdAt,
    List<String>? dietaryTags,
    List<String>? suitableFor,
    String? imageUrl,
    this.thumbnailUrl,
    this.imageType,
    this.verificationStatus,
    this.imageSource,
    this.licenseInformation,
    bool? isAiGeneratedImage,
    this.recipeSource = 'VERIFIED_LIBRARY',
    this.contentVerificationStatus = 'VERIFIED',
    this.isAiDraft = false,
    List<String>? tools,
    List<String>? tips,
    this.safetyNotes = '',
    this.regionVariantsNote = '',
    List<AiRecipeStep>? detailedSteps,
    this.nutritionEstimate,
    this.validationSummary = '',
  })  : stepDurations = List<int>.from(stepDurations ?? const []),
        dietaryTags = List<String>.from(dietaryTags ?? const []),
        suitableFor = List<String>.from(suitableFor ?? const []),
        tools = List<String>.from(tools ?? const []),
        tips = List<String>.from(tips ?? const []),
        detailedSteps = List<AiRecipeStep>.from(detailedSteps ?? const []),
        isAiGeneratedImage = isAiGeneratedImage ?? (imageType == 'AI_GENERATED'),
        imageUrl = SmartCookAssetResolver.recipeImage(id, name, imageUrl);

  final String id;
  final String name;
  final String category;
  final int minutes;
  final int? prepMinutes;
  final int? cookMinutes;
  final String difficulty;
  final int cost;
  final int servings;
  final String description;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;
  final List<int> stepDurations;
  bool saved;
  double rating;
  int reviewCount;
  int cookedTestedCount;
  double? accuracyRating;
  final String? authorId;
  final String? authorName;
  final String? authorAvatarUrl;
  final bool isOwner;
  final String privacy;
  final String privacyKey;
  final DateTime? createdAt;
  final List<String> dietaryTags;
  final List<String> suitableFor;
  final String imageUrl;
  final String? thumbnailUrl;
  final String? imageType;
  final String? verificationStatus;
  final String? imageSource;
  final String? licenseInformation;
  final bool isAiGeneratedImage;
  final String recipeSource;
  final String contentVerificationStatus;
  final bool isAiDraft;
  final List<String> tools;
  final List<String> tips;
  final String safetyNotes;
  final String regionVariantsNote;
  final List<AiRecipeStep> detailedSteps;
  final AiNutritionEstimate? nutritionEstimate;
  final String validationSummary;

  bool get isAiGeneratedContent =>
      isAiDraft ||
      recipeSource == 'AI_GENERATED' ||
      recipeSource == 'AI_PERSONAL' ||
      contentVerificationStatus == 'AI_UNVERIFIED';

  bool get isOfficialVerifiedRecipe =>
      contentVerificationStatus == 'VERIFIED' && !isAiGeneratedContent;

  String get contentVerificationBadgeLabel {
    if (isAiGeneratedContent || contentVerificationStatus == 'AI_UNVERIFIED') {
      return 'AI đề xuất – Cần kiểm tra';
    }
    if (recipeSource == 'USER_SHARED' ||
        contentVerificationStatus == 'PENDING_MODERATION') {
      return 'Công thức cộng đồng';
    }
    return 'Đã xác thực';
  }

  bool get hasVerifiedImage =>
      !SmartCookAssetResolver.isPlaceholderPostImage(imageUrl) &&
      verificationStatus != 'REJECTED' &&
      verificationStatus != 'BROKEN' &&
      verificationStatus != 'EXPIRED';

  String get displayThumbnailUrl {
    if (!hasVerifiedImage) return imageUrl;
    final t = thumbnailUrl?.trim() ?? '';
    return t.isNotEmpty ? t : imageUrl;
  }

  int get effectivePrepMinutes {
    if (prepMinutes != null && prepMinutes! >= 0) {
      return prepMinutes!.clamp(0, minutes > 1 ? minutes - 1 : 0);
    }
    if (minutes <= 10) return (minutes / 3).floor().clamp(1, minutes);
    if (minutes <= 20) return 5;
    if (minutes <= 35) return 10;
    return 15;
  }

  int get effectiveCookMinutes {
    if (cookMinutes != null && cookMinutes! > 0) return cookMinutes!;
    final diff = minutes - effectivePrepMinutes;
    return diff > 0 ? diff : 1;
  }

  bool get isPrivate => privacyKey == 'private' || privacy == 'Chỉ mình tôi';

  int costForServings(int targetServings) {
    if (servings <= 0) return cost;
    return ((cost.toDouble() / servings) * targetServings).round();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'minutes': minutes,
        if (prepMinutes != null) 'prepMinutes': prepMinutes,
        if (cookMinutes != null) 'cookMinutes': cookMinutes,
        'difficulty': difficulty,
        'cost': cost,
        'servings': servings,
        'description': description,
        'ingredients': [
          for (final i in ingredients)
            {
              'name': i.name,
              'amount': i.amount,
              'unit': i.unit,
              if (i.role.isNotEmpty) 'role': i.role,
            },
        ],
        'steps': steps,
        if (stepDurations.isNotEmpty) 'stepDurations': stepDurations,
        'dietaryTags': dietaryTags,
        'suitableFor': suitableFor,
        if (tools.isNotEmpty) 'tools': tools,
        if (tips.isNotEmpty) 'tips': tips,
        if (safetyNotes.isNotEmpty) 'safetyNotes': safetyNotes,
        if (regionVariantsNote.isNotEmpty) 'regionVariantsNote': regionVariantsNote,
        if (detailedSteps.isNotEmpty)
          'detailedSteps': detailedSteps.map((e) => e.toJson()).toList(),
        if (nutritionEstimate != null)
          'nutritionEstimate': nutritionEstimate!.toJson(),
        'recipeSource': recipeSource,
        'contentVerificationStatus': contentVerificationStatus,
        'isAiDraft': isAiDraft,
        'imageUrl': imageUrl,
        if (thumbnailUrl != null) 'thumbnailUrl': thumbnailUrl,
        if (imageType != null) 'imageType': imageType,
        if (verificationStatus != null) 'verificationStatus': verificationStatus,
        if (imageSource != null) 'imageSource': imageSource,
        if (licenseInformation != null) 'licenseInformation': licenseInformation,
        'isAiGeneratedImage': isAiGeneratedImage,
      };

  factory Recipe.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    String? resolveMedia(String? raw) =>
        ApiService.resolveServerMediaUrl(raw, baseUrl: baseUrl);

    final ingList = (json['ingredients'] as List<dynamic>? ?? []).map((i) {
      if (i is Map<String, dynamic>) {
        final amountNum = i['amount'];
        final amountVal = (amountNum is num) ? amountNum.toDouble() : 1.0;
        return RecipeIngredient(
          (i['name'] ?? '').toString(),
          amountVal,
          (i['unit'] ?? '').toString(),
          role: (i['role'] ?? '').toString(),
        );
      }
      return RecipeIngredient(i.toString(), 1, 'phần');
    }).toList();

    final stepList = (json['steps'] as List<dynamic>? ?? []).map((s) => s.toString()).toList();
    final stepDurationList = (json['stepDurations'] as List<dynamic>? ?? [])
        .map((d) => (d is num) ? d.toInt() : (int.tryParse(d?.toString() ?? '') ?? 0))
        .toList();
    final id = json['id']?.toString() ?? '';
    final name = json['name']?.toString() ?? 'Món ngon';
    final rawPrivacyKey = json['privacyKey']?.toString();
    final rawPrivacy = json['privacy']?.toString() ?? 'Công khai';
    final effectivePrivacyKey = rawPrivacyKey ??
        (rawPrivacy == 'Chỉ mình tôi' ? 'private' : 'public');

    return Recipe(
      id: id,
      name: name,
      category: json['category']?.toString() ?? 'Món chính',
      minutes: (json['minutes'] as num?)?.toInt() ?? 20,
      prepMinutes: (json['prepMinutes'] as num?)?.toInt(),
      cookMinutes: (json['cookMinutes'] as num?)?.toInt(),
      difficulty: json['difficulty']?.toString() ?? 'Dễ',
      cost: (json['cost'] as num?)?.toInt() ?? 50000,
      servings: (json['servings'] as num?)?.toInt() ?? 2,
      description: json['description']?.toString() ?? '',
      saved: json['saved'] == true,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.8,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      cookedTestedCount: (json['cookedTestedCount'] as num?)?.toInt() ?? 0,
      accuracyRating: (json['accuracyRating'] as num?)?.toDouble(),
      authorId: json['authorId']?.toString(),
      authorName: json['authorName']?.toString(),
      authorAvatarUrl: resolveMedia(json['authorAvatarUrl']?.toString()),
      isOwner: json['isOwner'] == true,
      privacyKey: effectivePrivacyKey,
      privacy: effectivePrivacyKey == 'private' ? 'Chỉ mình tôi' : 'Công khai',
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
      dietaryTags: (json['dietaryTags'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      suitableFor: (json['suitableFor'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      imageUrl: SmartCookAssetResolver.recipeImage(id, name, resolveMedia(json['imageUrl']?.toString())),
      thumbnailUrl: resolveMedia(json['thumbnailUrl']?.toString()),
      imageType: json['imageType']?.toString(),
      verificationStatus: json['verificationStatus']?.toString(),
      imageSource: json['imageSource']?.toString(),
      licenseInformation: json['licenseInformation']?.toString(),
      isAiGeneratedImage: json['isAiGeneratedImage'] == true || json['imageType']?.toString() == 'AI_GENERATED',
      recipeSource: json['recipeSource']?.toString() ?? 'VERIFIED_LIBRARY',
      contentVerificationStatus: json['contentVerificationStatus']?.toString() ?? 'VERIFIED',
      isAiDraft: json['isAiDraft'] == true,
      tools: (json['tools'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      tips: (json['tips'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      safetyNotes: json['safetyNotes']?.toString() ?? '',
      regionVariantsNote: json['regionVariantsNote']?.toString() ?? '',
      detailedSteps: (json['detailedSteps'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(AiRecipeStep.fromJson)
          .toList(),
      nutritionEstimate: json['nutritionEstimate'] is Map<String, dynamic>
          ? AiNutritionEstimate.fromJson(json['nutritionEstimate'] as Map<String, dynamic>)
          : null,
      validationSummary: json['validationSummary']?.toString() ?? '',
      ingredients: ingList,
      steps: stepList,
      stepDurations: stepDurationList,
    );
  }
}

class RecipeIngredient {
  RecipeIngredient(this.name, this.amount, this.unit, {this.role = ''});
  final String name;
  final double amount;
  final String unit;
  final String role;

  String get imageUrl => SmartCookAssetResolver.ingredientImage(name, null);

  double amountForServings(int targetServings, int baseServings) {
    if (baseServings <= 0) return amount;
    return (amount / baseServings) * targetServings;
  }
}

class RecipeReview {
  RecipeReview({
    required this.id,
    required this.recipeId,
    this.authorId,
    required this.authorName,
    this.authorAvatarUrl,
    required this.rating,
    required this.comment,
    this.cookedTested = false,
    this.accuracyRating,
    this.feasibilityNote,
    this.isOwner = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String recipeId;
  final String? authorId;
  final String authorName;
  final String? authorAvatarUrl;
  final int rating;
  final String comment;
  final bool cookedTested;
  final int? accuracyRating;
  final String? feasibilityNote;
  final bool isOwner;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory RecipeReview.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    String? resolveMedia(String? raw) =>
        ApiService.resolveServerMediaUrl(raw, baseUrl: baseUrl);

    return RecipeReview(
      id: json['id']?.toString() ?? '',
      recipeId: json['recipeId']?.toString() ?? '',
      authorId: json['authorId']?.toString(),
      authorName: json['authorName']?.toString() ?? 'Người dùng SmartCook',
      authorAvatarUrl: resolveMedia(json['authorAvatarUrl']?.toString()),
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      comment: json['comment']?.toString() ?? '',
      cookedTested: json['cookedTested'] == true,
      accuracyRating: (json['accuracyRating'] as num?)?.toInt(),
      feasibilityNote: json['feasibilityNote']?.toString(),
      isOwner: json['isOwner'] == true,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
      updatedAt: json['updatedAt'] != null ? DateTime.tryParse(json['updatedAt'].toString()) : null,
    );
  }
}

class RecipeCollection {
  RecipeCollection({
    required this.id,
    required this.name,
    this.description = '',
    List<String>? recipeIds,
    this.createdAt,
  }) : recipeIds = List<String>.from(recipeIds ?? const []);

  final String id;
  String name;
  String description;
  List<String> recipeIds;
  final DateTime? createdAt;

  bool containsRecipe(String recipeId) => recipeIds.contains(recipeId);

  factory RecipeCollection.fromJson(Map<String, dynamic> json) {
    final ids = (json['recipeIds'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    return RecipeCollection(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Bộ sưu tập',
      description: json['description']?.toString() ?? '',
      recipeIds: ids,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
    );
  }
}

class FridgeItem {
  FridgeItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.expiry,
    this.category = 'Khác',
    this.addedDate,
    this.imageUrl,
    this.foodId,
    this.matchedFoodName,
    this.weightGrams,
    this.cookingState = 'song',
    this.caloriesPer100g,
    this.proteinPer100g,
    this.carbPer100g,
    this.fatPer100g,
    this.fiberPer100g,
    this.sugarPer100g,
    this.sodiumMgPer100g,
    this.dataSource,
    this.nutritionNotice,
    this.weightEstimated = false,
    this.freshnessStatus = 'tuoi',
    this.freshnessNote,
  });

  final String id;
  String name;
  double quantity;
  String unit;
  DateTime expiry;
  String category;
  DateTime? addedDate;
  String? imageUrl;
  String? foodId;
  String? matchedFoodName;
  double? weightGrams;
  String cookingState;
  double? caloriesPer100g;
  double? proteinPer100g;
  double? carbPer100g;
  double? fatPer100g;
  double? fiberPer100g;
  double? sugarPer100g;
  double? sodiumMgPer100g;
  String? dataSource;
  String? nutritionNotice;
  bool weightEstimated;
  String freshnessStatus;
  String? freshnessNote;

  String get resolvedImageUrl =>
      SmartCookAssetResolver.ingredientImage(name, imageUrl, category: category);

  bool get hasNutritionData => caloriesPer100g != null;

  double? get totalCalories {
    if (caloriesPer100g == null || weightGrams == null || weightGrams! <= 0) return null;
    return ((caloriesPer100g! * weightGrams! / 100.0) * 10).round() / 10.0;
  }

  double? get totalProtein =>
      (proteinPer100g != null && weightGrams != null && weightGrams! > 0)
          ? ((proteinPer100g! * weightGrams! / 100.0) * 10).round() / 10.0
          : null;

  double? get totalCarb =>
      (carbPer100g != null && weightGrams != null && weightGrams! > 0)
          ? ((carbPer100g! * weightGrams! / 100.0) * 10).round() / 10.0
          : null;

  double? get totalFat =>
      (fatPer100g != null && weightGrams != null && weightGrams! > 0)
          ? ((fatPer100g! * weightGrams! / 100.0) * 10).round() / 10.0
          : null;

  String get cookingStateLabel =>
      cookingState == 'chin' ? 'Đã chế biến' : 'Nguyên liệu sống';

  int get daysLeft {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expDay = DateTime(expiry.year, expiry.month, expiry.day);
    return expDay.difference(today).inDays;
  }
  bool get isExpired => daysLeft < 0;
  bool get isExpiringSoon => daysLeft >= 0 && daysLeft <= 2;
  bool get isSpoiled => freshnessStatus == 'hong';
  bool get isNearlySpoiled => freshnessStatus == 'sap_hong';

  Map<String, dynamic> toApiPayload({String? resolvedImageUrlOverride}) {
    final img = resolvedImageUrlOverride ?? imageUrl;
    return {
      'name': name,
      'quantity': quantity,
      'unit': unit,
      'category': category,
      'purchasedDate': (addedDate ?? DateTime.now()).toIso8601String().substring(0, 10),
      'expiryDate': expiry.toIso8601String().substring(0, 10),
      if (img != null && img.isNotEmpty) 'imageUrl': img,
      if (foodId != null && foodId!.isNotEmpty) 'foodId': foodId,
      if (weightGrams != null && weightGrams! > 0) 'weightGrams': weightGrams,
      'cookingState': cookingState,
      if (caloriesPer100g != null) 'caloriesPer100g': caloriesPer100g,
      if (proteinPer100g != null) 'proteinPer100g': proteinPer100g,
      if (carbPer100g != null) 'carbPer100g': carbPer100g,
      if (fatPer100g != null) 'fatPer100g': fatPer100g,
      if (fiberPer100g != null) 'fiberPer100g': fiberPer100g,
      if (sugarPer100g != null) 'sugarPer100g': sugarPer100g,
      if (sodiumMgPer100g != null) 'sodiumMgPer100g': sodiumMgPer100g,
    };
  }

  factory FridgeItem.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    String? resolveMedia(String? raw) =>
        ApiService.resolveServerMediaUrl(raw, baseUrl: baseUrl);

    DateTime exp;
    try {
      exp = json['expiryDate'] != null ? DateTime.parse(json['expiryDate'].toString()) : DateTime.now().add(const Duration(days: 3));
    } catch (_) {
      exp = DateTime.now().add(const Duration(days: 3));
    }
    DateTime? purchased;
    try {
      final rawPurchased = json['purchasedDate'] ?? json['addedDate'];
      if (rawPurchased != null && rawPurchased.toString().isNotEmpty) {
        purchased = DateTime.parse(rawPurchased.toString());
      }
    } catch (_) {
      purchased = null;
    }
    final itemName = json['name']?.toString() ?? '';
    return FridgeItem(
      id: json['id']?.toString() ?? '',
      name: itemName,
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1.0,
      unit: json['unit']?.toString() ?? 'phần',
      expiry: exp,
      category: json['category']?.toString() ?? 'Thực phẩm',
      addedDate: purchased,
      imageUrl: resolveMedia(json['imageUrl']?.toString()),
      foodId: json['foodId']?.toString(),
      matchedFoodName: json['matchedFoodName']?.toString(),
      weightGrams: (json['weightGrams'] as num?)?.toDouble(),
      cookingState: json['cookingState']?.toString() ?? 'song',
      caloriesPer100g: (json['caloriesPer100g'] as num?)?.toDouble(),
      proteinPer100g: (json['proteinPer100g'] as num?)?.toDouble(),
      carbPer100g: (json['carbPer100g'] as num?)?.toDouble(),
      fatPer100g: (json['fatPer100g'] as num?)?.toDouble(),
      fiberPer100g: (json['fiberPer100g'] as num?)?.toDouble(),
      sugarPer100g: (json['sugarPer100g'] as num?)?.toDouble(),
      sodiumMgPer100g: (json['sodiumMgPer100g'] as num?)?.toDouble(),
      dataSource: json['dataSource']?.toString(),
      nutritionNotice: json['nutritionNotice']?.toString(),
      weightEstimated: json['weightEstimated'] == true,
      freshnessStatus: json['freshnessStatus']?.toString() ?? 'tuoi',
      freshnessNote: json['freshnessNote']?.toString(),
    );
  }
}

class FridgeRecipeSuggestion {
  FridgeRecipeSuggestion({
    required this.recipeId,
    required this.name,
    required this.category,
    required this.minutes,
    required this.difficulty,
    required this.cost,
    required this.servings,
    this.imageUrl,
    required this.matchedIngredients,
    required this.expiringMatchedIngredients,
    required this.missingIngredients,
    required this.matchRatio,
    required this.badge,
    this.caloriesPerServing,
    this.proteinPerServing,
    this.carbPerServing,
    this.fatPerServing,
    this.nutritionCoverage,
    this.healthFitBadge,
    this.healthReasons = const [],
    this.containsDislike = false,
  });

  final String recipeId;
  final String name;
  final String category;
  final int minutes;
  final String difficulty;
  final int cost;
  final int servings;
  final String? imageUrl;
  final List<String> matchedIngredients;
  final List<String> expiringMatchedIngredients;
  final List<String> missingIngredients;
  final double matchRatio;
  final String badge;
  final double? caloriesPerServing;
  final double? proteinPerServing;
  final double? carbPerServing;
  final double? fatPerServing;
  final String? nutritionCoverage;
  final String? healthFitBadge;
  final List<String> healthReasons;
  final bool containsDislike;

  factory FridgeRecipeSuggestion.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    List<String> strList(dynamic raw) =>
        (raw as List<dynamic>? ?? []).map((e) => e.toString()).toList();
    String? resolveMedia(String? raw) =>
        ApiService.resolveServerMediaUrl(raw, baseUrl: baseUrl);

    final id = json['recipeId']?.toString() ?? '';
    final name = json['name']?.toString() ?? '';
    return FridgeRecipeSuggestion(
      recipeId: id,
      name: name,
      category: json['category']?.toString() ?? 'Món chính',
      minutes: (json['minutes'] as num?)?.toInt() ?? 20,
      difficulty: json['difficulty']?.toString() ?? 'Dễ',
      cost: (json['cost'] as num?)?.toInt() ?? 50000,
      servings: (json['servings'] as num?)?.toInt() ?? 2,
      imageUrl: SmartCookAssetResolver.recipeImage(id, name, resolveMedia(json['imageUrl']?.toString())),
      matchedIngredients: strList(json['matchedIngredients']),
      expiringMatchedIngredients: strList(json['expiringMatchedIngredients']),
      missingIngredients: strList(json['missingIngredients']),
      matchRatio: (json['matchRatio'] as num?)?.toDouble() ?? 0.0,
      badge: json['badge']?.toString() ?? 'Tận dụng đồ còn dư',
      caloriesPerServing: (json['caloriesPerServing'] as num?)?.toDouble(),
      proteinPerServing: (json['proteinPerServing'] as num?)?.toDouble(),
      carbPerServing: (json['carbPerServing'] as num?)?.toDouble(),
      fatPerServing: (json['fatPerServing'] as num?)?.toDouble(),
      nutritionCoverage: json['nutritionCoverage']?.toString(),
      healthFitBadge: json['healthFitBadge']?.toString(),
      healthReasons: strList(json['healthReasons']),
      containsDislike: json['containsDislike'] == true,
    );
  }
}

class LeftoverDishIdea {
  LeftoverDishIdea({
    required this.name,
    required this.reason,
    required this.usedIngredients,
    required this.minutes,
    required this.quickSteps,
    this.source = 'Gemini AI',
  });

  final String name;
  final String reason;
  final List<String> usedIngredients;
  final int minutes;
  final String quickSteps;
  final String source;

  factory LeftoverDishIdea.fromJson(Map<String, dynamic> json) {
    return LeftoverDishIdea(
      name: json['name']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
      usedIngredients: (json['usedIngredients'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      minutes: (json['minutes'] as num?)?.toInt() ?? 15,
      quickSteps: json['quickSteps']?.toString() ?? '',
      source: json['source']?.toString() ?? 'Gemini AI',
    );
  }
}

class ShoppingItem {
  ShoppingItem({
    required this.id,
    required this.name,
    required this.amount,
    required this.unit,
    required this.price,
    this.actualPrice,
    this.bought = false,
    this.sourceNote,
    this.sourceType = 'manual',
    this.category,
  });

  final String id;
  String name;
  double amount;
  String unit;
  int price;
  int? actualPrice;
  bool bought;
  final String? sourceNote;
  final String sourceType;
  final String? category;

  String get imageUrl => SmartCookAssetResolver.ingredientImage(name, null);

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    final rawNote = json['sourceNote']?.toString().trim();
    final rawSourceType = json['sourceType']?.toString().trim();
    final rawCategory = json['category']?.toString().trim();
    return ShoppingItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 1.0,
      unit: json['unit']?.toString() ?? 'phần',
      price: (json['price'] as num?)?.toInt() ?? 0,
      actualPrice: (json['actualPrice'] as num?)?.toInt(),
      bought: json['bought'] == true,
      sourceNote: (rawNote == null || rawNote.isEmpty) ? null : rawNote,
      sourceType: (rawSourceType == null || rawSourceType.isEmpty) ? 'manual' : rawSourceType,
      category: (rawCategory == null || rawCategory.isEmpty) ? null : rawCategory,
    );
  }
}

class PostComment {
  PostComment({
    required this.id,
    this.authorId,
    required this.author,
    this.authorAvatarUrl,
    required this.content,
    required this.timeAgo,
    this.parentId,
    this.replyToAuthor,
    this.isPostAuthor = false,
    String? imageUrl,
    List<String>? imageUrls,
  })  : imageUrls = _normalizeCommentImages(imageUrl, imageUrls),
        imageUrl = _primaryCommentImage(imageUrl, imageUrls);

  static List<String> _normalizeCommentImages(String? single, List<String>? list) {
    final cleaned = <String>[
      if (list != null)
        for (final u in list)
          if (u.trim().isNotEmpty) u.trim(),
    ];
    if (cleaned.isEmpty && single != null && single.trim().isNotEmpty) {
      cleaned.add(single.trim());
    }
    return cleaned;
  }

  static String? _primaryCommentImage(String? single, List<String>? list) {
    final urls = _normalizeCommentImages(single, list);
    return urls.isNotEmpty ? urls.first : null;
  }

  final String id;
  final String? authorId;
  final String author;
  final String? authorAvatarUrl;
  final String content;
  final String timeAgo;
  final String? parentId;
  final String? replyToAuthor;
  final bool isPostAuthor;
  final String? imageUrl;
  final List<String> imageUrls;

  bool get hasImages => imageUrls.isNotEmpty;

  factory PostComment.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    final created = json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null;
    String formatted = json['timeAgo']?.toString() ?? 'Vừa xong';
    if (created != null) {
      final diff = DateTime.now().difference(created);
      if (diff.inMinutes < 1) {
        formatted = 'Vừa xong';
      } else if (diff.inHours < 1) {
        formatted = '${diff.inMinutes} phút trước';
      } else if (diff.inDays < 1) {
        formatted = '${diff.inHours} giờ trước';
      } else {
        formatted = '${created.day.toString().padLeft(2, '0')}/${created.month.toString().padLeft(2, '0')}';
      }
    }
    String resolveUrl(String raw) =>
        ApiService.resolveServerMediaUrl(raw, baseUrl: baseUrl) ?? raw.trim();

    final rawParent = json['parentId']?.toString();
    final rawReplyTo = json['replyToAuthor']?.toString();
    final rawAvatar = json['authorAvatarUrl']?.toString();
    final rawImgs = json['imageUrls'] as List<dynamic>? ?? const [];
    final parsedImgs = rawImgs
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .map(resolveUrl)
        .toList();
    final rawSingleImg = json['imageUrl']?.toString().trim();
    final resolvedSingleImg = (rawSingleImg != null && rawSingleImg.isNotEmpty)
        ? resolveUrl(rawSingleImg)
        : null;
    return PostComment(
      id: json['id']?.toString() ?? '',
      authorId: json['authorId']?.toString(),
      author: json['author']?.toString() ?? 'Đầu bếp SmartCook',
      authorAvatarUrl: (rawAvatar != null && rawAvatar.isNotEmpty) ? resolveUrl(rawAvatar) : null,
      content: json['content']?.toString() ?? '',
      timeAgo: formatted,
      parentId: (rawParent != null && rawParent.isNotEmpty) ? rawParent : null,
      replyToAuthor: (rawReplyTo != null && rawReplyTo.isNotEmpty) ? rawReplyTo : null,
      isPostAuthor: json['isPostAuthor'] == true,
      imageUrl: resolvedSingleImg,
      imageUrls: parsedImgs,
    );
  }
}

class CommunityPost {
  CommunityPost({
    required this.id,
    this.authorId,
    required this.author,
    this.authorUsername,
    this.authorAvatarUrl,
    this.authorRole = 'MEMBER',
    this.authorSpecialty,
    this.authorRoleBadge,
    this.authorIsDemo = false,
    this.isDemo = false,
    this.linkedRecipeId,
    this.title,
    required this.text,
    required this.likes,
    required this.comments,
    this.liked = false,
    this.myReaction,
    Map<String, int>? reactions,
    this.bookmarked = false,
    this.followingAuthor = false,
    this.isOwner = false,
    this.dishName,
    this.privacy = 'Công khai',
    this.privacyKey = 'public',
    this.createdAt,
    String? imageUrl,
    List<String>? imageUrls,
    List<PostComment>? commentsList,
  })  : imageUrl = _primaryImage(imageUrl, imageUrls),
        imageUrls = _normalizeImageUrls(imageUrl, imageUrls),
        commentsList = List<PostComment>.from(commentsList ?? const []),
        reactions = Map<String, int>.from(reactions ?? const {});

  static List<String> _normalizeImageUrls(String? single, List<String>? list) {
    final cleaned = <String>[
      if (list != null)
        for (final u in list)
          if (!SmartCookAssetResolver.isPlaceholderPostImage(u)) u.trim(),
    ];
    if (cleaned.isEmpty && !SmartCookAssetResolver.isPlaceholderPostImage(single)) {
      cleaned.add(single!.trim());
    }
    return cleaned;
  }

  static String _primaryImage(String? single, List<String>? list) {
    final urls = _normalizeImageUrls(single, list);
    return urls.isNotEmpty ? urls.first : '';
  }

  final String id;
  final String? authorId;
  final String author;
  final String? authorUsername;
  final String? authorAvatarUrl;
  final String authorRole;
  final String? authorSpecialty;
  final String? authorRoleBadge;
  final bool authorIsDemo;
  final bool isDemo;
  final String? linkedRecipeId;
  final String? title;
  final String text;
  int likes;
  int comments;
  bool liked;
  String? myReaction;
  Map<String, int> reactions;
  bool bookmarked;
  bool followingAuthor;
  final bool isOwner;
  final String? dishName;
  String privacy;
  String privacyKey;
  final DateTime? createdAt;
  final String imageUrl;
  final List<String> imageUrls;
  final List<PostComment> commentsList;

  bool get isPrivate => privacyKey == 'private' || privacy == 'Chỉ mình tôi';
  bool get hasImages => imageUrls.isNotEmpty;
  bool get isChefAuthor => authorRole.toUpperCase() == 'CHEF';

  factory CommunityPost.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    final rawComments = json['commentsList'] as List<dynamic>? ?? [];
    final id = json['id']?.toString() ?? '';
    final dishName = json['dishName']?.toString();

    String resolveUrl(String raw) =>
        ApiService.resolveServerMediaUrl(raw, baseUrl: baseUrl) ?? raw.trim();

    final rawUrlList = json['imageUrls'] as List<dynamic>? ?? [];
    final parsedUrls = rawUrlList
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => !SmartCookAssetResolver.isPlaceholderPostImage(e))
        .map(resolveUrl)
        .toList();

    final rawSingle = json['imageUrl']?.toString().trim();
    final resolvedSingle = !SmartCookAssetResolver.isPlaceholderPostImage(rawSingle)
        ? resolveUrl(rawSingle!)
        : null;
    final finalPrimary = parsedUrls.isNotEmpty ? parsedUrls.first : resolvedSingle;

    final rawAuthorAvatar = json['authorAvatarUrl']?.toString();
    final resolvedAvatar = ApiService.resolveServerMediaUrl(rawAuthorAvatar, baseUrl: baseUrl);

    final rawPrivacyKey = json['privacyKey']?.toString();
    final rawPrivacy = json['privacy']?.toString() ?? 'Công khai';
    final effectivePrivacyKey = rawPrivacyKey ??
        (rawPrivacy == 'Chỉ mình tôi' ? 'private' : 'public');

    DateTime? created;
    if (json['createdAt'] != null) {
      created = DateTime.tryParse(json['createdAt'].toString());
    }

    final parsedLiked = json['liked'] == true;
    final rawMyReaction = json['myReaction']?.toString().trim();
    final resolvedMyReaction = (rawMyReaction != null && rawMyReaction.isNotEmpty)
        ? rawMyReaction
        : (parsedLiked ? 'love' : null);
    final rawReactions = json['reactions'];
    final parsedReactions = <String, int>{};
    if (rawReactions is Map) {
      for (final entry in rawReactions.entries) {
        final count = (entry.value is num) ? (entry.value as num).toInt() : 0;
        if (count > 0) {
          parsedReactions[entry.key.toString()] = count;
        }
      }
    }

    return CommunityPost(
      id: id,
      authorId: json['authorId']?.toString(),
      author: json['author']?.toString() ?? 'Đầu bếp SmartCook',
      authorUsername: json['authorUsername']?.toString(),
      authorAvatarUrl: resolvedAvatar,
      authorRole: json['authorRole']?.toString() ?? 'MEMBER',
      authorSpecialty: json['authorSpecialty']?.toString(),
      authorRoleBadge: json['authorRoleBadge']?.toString(),
      authorIsDemo: json['authorIsDemo'] == true,
      isDemo: json['isDemo'] == true,
      linkedRecipeId: json['linkedRecipeId']?.toString(),
      title: json['title']?.toString(),
      text: json['text']?.toString() ?? '',
      likes: (json['likes'] as num?)?.toInt() ?? 0,
      comments: (json['comments'] as num?)?.toInt() ?? 0,
      liked: parsedLiked || resolvedMyReaction != null,
      myReaction: resolvedMyReaction,
      reactions: parsedReactions,
      bookmarked: json['bookmarked'] == true,
      followingAuthor: json['followingAuthor'] == true,
      isOwner: json['isOwner'] == true,
      dishName: dishName,
      privacy: effectivePrivacyKey == 'private' ? 'Chỉ mình tôi' : 'Công khai',
      privacyKey: effectivePrivacyKey,
      createdAt: created,
      imageUrl: finalPrimary,
      imageUrls: parsedUrls,
      commentsList: rawComments
          .map((c) => PostComment.fromJson(c as Map<String, dynamic>, baseUrl: baseUrl))
          .toList(),
    );
  }
}

/// Hồ sơ người dùng đầy đủ (dùng cho cả trang cá nhân của mình và người khác).
class UserProfile {
  UserProfile({
    required this.id,
    required this.fullName,
    this.username,
    this.avatarUrl,
    this.coverUrl,
    this.bio,
    this.communityRole = 'MEMBER',
    this.specialty,
    this.roleBadge,
    this.specialtyGroup,
    this.isDemo = false,
    this.postsCount = 0,
    this.recipesCount = 0,
    this.followersCount = 0,
    this.followingCount = 0,
    this.isOwner = false,
    this.isFollowing = false,
    this.isFollowedBy = false,
    this.isMutualFollow = false,
    this.email,
    this.phoneNumber,
    this.phoneVerified = false,
    this.birthday,
    this.birthdayVisibility = 'hidden',
    this.showZodiac = true,
    this.discoverable = true,
    this.lastRenamedAt,
    this.nextRenameAllowedAt,
    this.canRenameNow = true,
    this.publicBirthdayDisplay,
    this.zodiacKey,
    this.zodiacName,
    this.zodiacSymbol,
    this.zodiacDateRange,
    this.createdAt,
  });

  final String id;
  String fullName;
  String? username;
  String? avatarUrl;
  String? coverUrl;
  String? bio;
  String communityRole;
  String? specialty;
  String? roleBadge;
  String? specialtyGroup;
  bool isDemo;
  int postsCount;

  bool get isChef => communityRole.toUpperCase() == 'CHEF';
  int recipesCount;
  int followersCount;
  int followingCount;
  bool isOwner;
  bool isFollowing;
  bool isFollowedBy;
  bool isMutualFollow;
  String? email;
  String? phoneNumber;
  bool phoneVerified;
  DateTime? birthday;
  String birthdayVisibility; // hidden | day_month | full
  bool showZodiac;
  bool discoverable;
  DateTime? lastRenamedAt;
  DateTime? nextRenameAllowedAt;
  bool canRenameNow;
  String? publicBirthdayDisplay;
  String? zodiacKey;
  String? zodiacName;
  String? zodiacSymbol;
  String? zodiacDateRange;
  DateTime? createdAt;

  static String? _resolveMedia(String? raw, String? baseUrl) =>
      ApiService.resolveServerMediaUrl(raw, baseUrl: baseUrl);

  factory UserProfile.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    DateTime? parseDate(dynamic v) =>
        v == null ? null : DateTime.tryParse(v.toString());

    return UserProfile(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? 'Đầu bếp SmartCook',
      username: json['username']?.toString(),
      avatarUrl: _resolveMedia(json['avatarUrl']?.toString(), baseUrl),
      coverUrl: _resolveMedia(json['coverUrl']?.toString(), baseUrl),
      bio: json['bio']?.toString(),
      communityRole: json['communityRole']?.toString() ?? 'MEMBER',
      specialty: json['specialty']?.toString(),
      roleBadge: json['roleBadge']?.toString(),
      specialtyGroup: json['specialtyGroup']?.toString(),
      isDemo: json['isDemo'] == true,
      postsCount: (json['postsCount'] as num?)?.toInt() ?? 0,
      recipesCount: (json['recipesCount'] as num?)?.toInt() ?? 0,
      followersCount: (json['followersCount'] as num?)?.toInt() ?? 0,
      followingCount: (json['followingCount'] as num?)?.toInt() ?? 0,
      isOwner: json['isOwner'] == true,
      isFollowing: json['isFollowing'] == true,
      isFollowedBy: json['isFollowedBy'] == true,
      isMutualFollow: json['isMutualFollow'] == true,
      email: json['email']?.toString(),
      phoneNumber: json['phoneNumber']?.toString(),
      phoneVerified: json['phoneVerified'] == true,
      birthday: parseDate(json['birthday']),
      birthdayVisibility: json['birthdayVisibility']?.toString() ?? 'hidden',
      showZodiac: json['showZodiac'] != false,
      discoverable: json['discoverable'] != false,
      lastRenamedAt: parseDate(json['lastRenamedAt']),
      nextRenameAllowedAt: parseDate(json['nextRenameAllowedAt']),
      canRenameNow: json['canRenameNow'] != false,
      publicBirthdayDisplay: json['publicBirthdayDisplay']?.toString(),
      zodiacKey: json['zodiacKey']?.toString(),
      zodiacName: json['zodiacName']?.toString(),
      zodiacSymbol: json['zodiacSymbol']?.toString(),
      zodiacDateRange: json['zodiacDateRange']?.toString(),
      createdAt: parseDate(json['createdAt']),
    );
  }
}

/// Thẻ người dùng trong mục Khám phá mọi người / Gợi ý / Danh sách Theo dõi.
class SocialUserCard {
  SocialUserCard({
    required this.id,
    required this.fullName,
    this.username,
    this.avatarUrl,
    this.coverUrl,
    this.bio,
    this.communityRole = 'MEMBER',
    this.specialty,
    this.roleBadge,
    this.specialtyGroup,
    this.isDemo = false,
    this.postsCount = 0,
    this.recipesCount = 0,
    this.followersCount = 0,
    this.isFollowing = false,
    this.isFollowedBy = false,
    this.isMutualFollow = false,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String? username;
  final String? avatarUrl;
  final String? coverUrl;
  final String? bio;
  final String communityRole;
  final String? specialty;
  final String? roleBadge;
  final String? specialtyGroup;
  final bool isDemo;
  final int postsCount;
  final int recipesCount;
  int followersCount;
  bool isFollowing;
  bool isFollowedBy;
  bool isMutualFollow;
  final DateTime? createdAt;

  bool get isChef => communityRole.toUpperCase() == 'CHEF';

  factory SocialUserCard.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    final av = ApiService.resolveServerMediaUrl(json['avatarUrl']?.toString(), baseUrl: baseUrl);
    final cov = ApiService.resolveServerMediaUrl(json['coverUrl']?.toString(), baseUrl: baseUrl);
    return SocialUserCard(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? 'Đầu bếp SmartCook',
      username: json['username']?.toString(),
      avatarUrl: av,
      coverUrl: cov,
      bio: json['bio']?.toString(),
      communityRole: json['communityRole']?.toString() ?? 'MEMBER',
      specialty: json['specialty']?.toString(),
      roleBadge: json['roleBadge']?.toString(),
      specialtyGroup: json['specialtyGroup']?.toString(),
      isDemo: json['isDemo'] == true,
      postsCount: (json['postsCount'] as num?)?.toInt() ?? 0,
      recipesCount: (json['recipesCount'] as num?)?.toInt() ?? 0,
      followersCount: (json['followersCount'] as num?)?.toInt() ?? 0,
      isFollowing: json['isFollowing'] == true,
      isFollowedBy: json['isFollowedBy'] == true,
      isMutualFollow: json['isMutualFollow'] == true,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
    );
  }
}

/// Tin (Story) tách biệt hoàn toàn với Bài viết trang cá nhân, tự hết hạn sau 24 giờ.
class StoryItem {
  StoryItem({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorAvatarUrl,
    this.content,
    this.imageUrl,
    this.thumbnailUrl,
    this.backgroundColor,
    this.privacy = 'Công khai',
    this.privacyKey = 'public',
    required this.createdAt,
    required this.expiresAt,
    this.viewedByMe = false,
    this.isOwner = false,
    this.viewsCount,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorAvatarUrl;
  final String? content;
  final String? imageUrl;
  final String? thumbnailUrl;
  final String? backgroundColor;
  final String privacy;
  final String privacyKey;
  final DateTime createdAt;
  final DateTime expiresAt;
  bool viewedByMe;
  final bool isOwner;
  final int? viewsCount;

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isPrivate => privacyKey == 'private' || privacy == 'Chỉ mình tôi';

  factory StoryItem.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    String? resolveUrl(dynamic raw) =>
        ApiService.resolveServerMediaUrl(raw?.toString(), baseUrl: baseUrl);

    final created = DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now();
    final expires = DateTime.tryParse(json['expiresAt']?.toString() ?? '') ??
        created.add(const Duration(hours: 24));
    final privKey = json['privacyKey']?.toString() ??
        (json['privacy']?.toString() == 'Chỉ mình tôi' ? 'private' : 'public');

    return StoryItem(
      id: json['id']?.toString() ?? '',
      authorId: json['authorId']?.toString() ?? '',
      authorName: json['authorName']?.toString() ?? 'Đầu bếp SmartCook',
      authorAvatarUrl: resolveUrl(json['authorAvatarUrl']),
      content: json['content']?.toString(),
      imageUrl: resolveUrl(json['imageUrl']),
      thumbnailUrl: resolveUrl(json['thumbnailUrl']),
      backgroundColor: json['backgroundColor']?.toString(),
      privacy: privKey == 'private' ? 'Chỉ mình tôi' : 'Công khai',
      privacyKey: privKey,
      createdAt: created,
      expiresAt: expires,
      viewedByMe: json['viewedByMe'] == true,
      isOwner: json['isOwner'] == true,
      viewsCount: (json['viewsCount'] as num?)?.toInt(),
    );
  }
}

class AppNotification {
  AppNotification({
    required this.id,
    required this.title,
    required this.content,
    required this.type,
    this.read = false,
    this.createdAt,
  });

  final String id;
  final String title;
  final String content;
  final String type;
  bool read;
  final DateTime? createdAt;

  bool get isRead => read;
  String get message => content;

  String get timeAgo {
    final dt = createdAt;
    if (dt == null) return 'Hôm nay';
    final diff = DateTime.now().difference(dt);
    if (diff.isNegative || diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
    if (diff.inDays < 1) return '${diff.inHours} giờ trước';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}';
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      type: json['type']?.toString() ?? 'general',
      read: json['read'] == true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

/// Thiết lập sở thích ăn uống, chế độ dinh dưỡng và nguyên liệu dị ứng / không thích.
class DietaryPreferences {
  DietaryPreferences({
    List<String>? likes,
    List<String>? diets,
    List<String>? allergies,
    List<String>? dislikes,
    this.autoApplyFamilyFilter = true,
  })  : likes = List<String>.from(likes ?? const []),
        diets = List<String>.from(diets ?? const []),
        allergies = List<String>.from(allergies ?? const []),
        dislikes = List<String>.from(dislikes ?? const []);

  final List<String> likes;
  final List<String> diets;
  final List<String> allergies;
  final List<String> dislikes;
  final bool autoApplyFamilyFilter;

  factory DietaryPreferences.fromJson(Map<String, dynamic> json) {
    List<String> list(dynamic raw) {
      if (raw is List) {
        return raw.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
      }
      return [];
    }

    return DietaryPreferences(
      likes: list(json['likes']),
      diets: list(json['diets']),
      allergies: list(json['allergies']),
      dislikes: list(json['dislikes']),
      autoApplyFamilyFilter: json['autoApplyFamilyFilter'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'likes': likes,
        'diets': diets,
        'allergies': allergies,
        'dislikes': dislikes,
        'autoApplyFamilyFilter': autoApplyFamilyFilter,
      };
}

/// Hồ sơ dinh dưỡng của từng thành viên trong gia đình (Trẻ em, Người lớn tuổi, Phụ nữ mang thai...).
class FamilyMemberProfile {
  FamilyMemberProfile({
    required this.id,
    required this.name,
    this.groupType = 'nguoi_lon',
    this.groupLabel,
    this.age,
    List<String>? diets,
    List<String>? allergies,
    List<String>? dislikes,
    this.note = '',
  })  : diets = List<String>.from(diets ?? const []),
        allergies = List<String>.from(allergies ?? const []),
        dislikes = List<String>.from(dislikes ?? const []);

  final String id;
  final String name;
  final String groupType;
  final String? groupLabel;
  final int? age;
  final List<String> diets;
  final List<String> allergies;
  final List<String> dislikes;
  final String note;

  String get displayGroupLabel {
    if (groupLabel != null && groupLabel!.trim().isNotEmpty) return groupLabel!;
    switch (groupType) {
      case 'tre_em':
        return 'Trẻ em';
      case 'nguoi_lon_tuoi':
        return 'Người lớn tuổi';
      case 'phu_nu_mang_thai':
        return 'Phụ nữ mang thai';
      default:
        return 'Người lớn';
    }
  }

  factory FamilyMemberProfile.fromJson(Map<String, dynamic> json) {
    List<String> list(dynamic raw) {
      if (raw is List) {
        return raw.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
      }
      return [];
    }

    return FamilyMemberProfile(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Thành viên',
      groupType: json['groupType']?.toString() ?? 'nguoi_lon',
      groupLabel: json['groupLabel']?.toString(),
      age: (json['age'] as num?)?.toInt(),
      diets: list(json['diets']),
      allergies: list(json['allergies']),
      dislikes: list(json['dislikes']),
      note: json['note']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'groupType': groupType,
        'age': age,
        'diets': diets,
        'allergies': allergies,
        'dislikes': dislikes,
        'note': note,
      };
}

class PantryStaple {
  PantryStaple({
    required this.id,
    required this.name,
    this.category = 'Gia vị',
    this.inStock = true,
    this.unit = 'chai',
    this.defaultPriceVnd = 20000,
  });

  final String id;
  final String name;
  final String category;
  bool inStock;
  final String unit;
  final int defaultPriceVnd;

  factory PantryStaple.fromJson(Map<String, dynamic> json) => PantryStaple(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Gia vị',
        category: json['category']?.toString() ?? 'Gia vị',
        inStock: json['inStock'] != false,
        unit: json['unit']?.toString() ?? 'chai',
        defaultPriceVnd: (json['defaultPriceVnd'] as num?)?.toInt() ?? 20000,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'inStock': inStock,
        'unit': unit,
        'defaultPriceVnd': defaultPriceVnd,
      };

  static List<PantryStaple> defaultSeeded() => [
        PantryStaple(id: 'st-nuoc-mam', name: 'Nước mắm', unit: 'chai', defaultPriceVnd: 32000),
        PantryStaple(id: 'st-muoi', name: 'Muối', unit: 'gói', defaultPriceVnd: 8000),
        PantryStaple(id: 'st-duong', name: 'Đường', unit: 'gói', defaultPriceVnd: 26000),
        PantryStaple(id: 'st-tieu-xay', name: 'Tiêu xay', unit: 'lọ', defaultPriceVnd: 25000),
        PantryStaple(id: 'st-dau-an', name: 'Dầu ăn', unit: 'chai', defaultPriceVnd: 52000),
        PantryStaple(id: 'st-toi', name: 'Tỏi', unit: 'củ', defaultPriceVnd: 15000),
        PantryStaple(id: 'st-hanh-tim', name: 'Hành tím', unit: 'củ', defaultPriceVnd: 18000),
        PantryStaple(id: 'st-hat-nem', name: 'Hạt nêm', unit: 'gói', defaultPriceVnd: 34000),
        PantryStaple(id: 'st-nuoc-tuong', name: 'Nước tương', unit: 'chai', defaultPriceVnd: 28000),
        PantryStaple(id: 'st-giam', name: 'Giấm ăn', unit: 'chai', defaultPriceVnd: 16000),
        PantryStaple(id: 'st-ot', name: 'Ớt tươi', unit: 'lạng', defaultPriceVnd: 10000),
        PantryStaple(id: 'st-gung', name: 'Gừng', unit: 'nhánh', defaultPriceVnd: 12000),
      ];
}

class LearnedIngredientPrice {
  const LearnedIngredientPrice({
    required this.name,
    required this.normalizedName,
    required this.unit,
    required this.latestUnitPriceVnd,
    required this.avgUnitPriceVnd,
    required this.preferredStore,
    required this.sampleCount,
    required this.lastPurchasedDate,
  });

  final String name;
  final String normalizedName;
  final String unit;
  final int latestUnitPriceVnd;
  final int avgUnitPriceVnd;
  final String preferredStore;
  final int sampleCount;
  final String lastPurchasedDate;

  factory LearnedIngredientPrice.fromJson(Map<String, dynamic> json) => LearnedIngredientPrice(
        name: json['name']?.toString() ?? '',
        normalizedName: json['normalizedName']?.toString() ?? '',
        unit: json['unit']?.toString() ?? 'phần',
        latestUnitPriceVnd: (json['latestUnitPriceVnd'] as num?)?.toInt() ?? 0,
        avgUnitPriceVnd: (json['avgUnitPriceVnd'] as num?)?.toInt() ?? 0,
        preferredStore: json['preferredStore']?.toString() ?? 'Siêu thị / Chợ',
        sampleCount: (json['sampleCount'] as num?)?.toInt() ?? 1,
        lastPurchasedDate: json['lastPurchasedDate']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'normalizedName': normalizedName,
        'unit': unit,
        'latestUnitPriceVnd': latestUnitPriceVnd,
        'avgUnitPriceVnd': avgUnitPriceVnd,
        'preferredStore': preferredStore,
        'sampleCount': sampleCount,
        'lastPurchasedDate': lastPurchasedDate,
      };
}

class CookingTimerEntry {
  CookingTimerEntry({
    required this.id,
    this.recipe,
    required this.label,
    required this.totalSeconds,
    required this.remainingSeconds,
    this.isRunning = true,
    this.isMainStep = false,
    this.stepIndex,
  });

  final String id;
  final Recipe? recipe;
  final String label;
  int totalSeconds;
  int remainingSeconds;
  bool isRunning;
  final bool isMainStep;
  final int? stepIndex;

  String get formattedClock {
    final safe = remainingSeconds < 0 ? 0 : remainingSeconds;
    final mins = safe ~/ 60;
    final secs = safe % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}
