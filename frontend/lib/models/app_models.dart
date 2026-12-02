/// Ánh xạ tên món ăn / nguyên liệu sang đường dẫn ảnh riêng biệt trong `assets/images/`.
class SmartCookAssetResolver {
  static String recipeImage(String id, String name, String? rawUrl) {
    if (rawUrl != null &&
        rawUrl.isNotEmpty &&
        rawUrl != 'assets/images/food_hero.png' &&
        rawUrl != 'assets/images/banners/home_hero.png') {
      return rawUrl;
    }
    final n = name.toLowerCase();
    if (n.contains('cá hồi')) return 'assets/images/recipes/ca_hoi_sot_mat_ong.jpg';
    if (n.contains('bún gà')) return 'assets/images/recipes/bun_ga_tron.jpg';
    if (n.contains('canh bí')) return 'assets/images/recipes/canh_bi_nau_tom.jpg';
    if (n.contains('salad')) return 'assets/images/recipes/salad_bo_trung.jpg';
    if (n.contains('cơm chiên')) return 'assets/images/recipes/com_chien.jpg';
    if (n.contains('phở')) return 'assets/images/recipes/pho_bo.jpg';
    if (n.contains('bún bò')) return 'assets/images/recipes/bun_bo.jpg';
    if (n.contains('gà chiên')) return 'assets/images/recipes/ga_chien.jpg';
    if (n.contains('cá kho')) return 'assets/images/recipes/ca_kho.jpg';
    if (n.contains('mì ý')) return 'assets/images/recipes/mi_y.jpg';
    return 'assets/images/recipes/${_slug(name)}.jpg';
  }

  static String ingredientImage(String name, String? rawUrl) {
    if (rawUrl != null && rawUrl.isNotEmpty) return rawUrl;
    final n = name.toLowerCase();
    if (n.contains('cà chua')) return 'assets/images/ingredients/ca_chua.jpg';
    if (n.contains('trứng')) return 'assets/images/ingredients/trung_ga.jpg';
    if (n.contains('cải')) return 'assets/images/ingredients/rau_cai.jpg';
    if (n.contains('sữa')) return 'assets/images/ingredients/sua_tuoi.jpg';
    if (n.contains('thịt bò')) return 'assets/images/ingredients/thit_bo.jpg';
    if (n.contains('thịt heo') || n.contains('thịt lợn')) return 'assets/images/ingredients/thit_heo.jpg';
    if (n.contains('ức gà') || n.contains('đùi gà') || n.contains('gà')) return 'assets/images/ingredients/thit_ga.jpg';
    if (n.contains('cá hồi') || n.contains('cá fillet') || n.contains('cá')) return 'assets/images/ingredients/ca_tuoi.jpg';
    if (n.contains('tôm')) return 'assets/images/ingredients/tom_tuoi.jpg';
    if (n.contains('cà rốt')) return 'assets/images/ingredients/ca_rot.jpg';
    if (n.contains('khoai tây') || n.contains('khoai')) return 'assets/images/ingredients/khoai_tay.jpg';
    if (n.contains('hành tây') || n.contains('hành lá') || n.contains('hành')) return 'assets/images/ingredients/hanh.jpg';
    if (n.contains('tỏi') || n.contains('tỏi băm')) return 'assets/images/ingredients/toi.jpg';
    if (n.contains('gừng')) return 'assets/images/ingredients/gung.jpg';
    if (n.contains('nấm')) return 'assets/images/ingredients/nam.jpg';
    if (n.contains('bơ lạt') || n.contains('bơ động vật')) return 'assets/images/ingredients/bo_lat.jpg';
    if (n.contains('bơ') && n.contains('trái')) return 'assets/images/ingredients/bo_sap.jpg';
    if (n.contains('bơ')) return 'assets/images/ingredients/bo_lat.jpg';
    if (n.contains('bí đỏ') || n.contains('bí xanh') || n.contains('bí')) return 'assets/images/ingredients/bi_xanh.jpg';
    // Thêm các nguyên liệu phổ biến hay bị thiếu
    if (n.contains('bún') || n.contains('bún tươi')) return 'assets/images/ingredients/bun.jpg';
    if (n.contains('dưa leo') || n.contains('dưa chuột') || n.contains('dưa')) return 'assets/images/ingredients/dua_leo.jpg';
    if (n.contains('đậu phộng') || n.contains('lạc') || n.contains('đậu phộng rang')) return 'assets/images/ingredients/dau_phong.jpg';
    if (n.contains('rau thơm') || n.contains('rau mùi') || n.contains('ngò')) return 'assets/images/ingredients/rau_thom.jpg';
    if (n.contains('mật ong')) return 'assets/images/ingredients/mat_ong.jpg';
    if (n.contains('chanh') || n.contains('chanh vàng') || n.contains('chanh leo')) return 'assets/images/ingredients/chanh.jpg';
    if (n.contains('ớt') || n.contains('ớt đỏ') || n.contains('ớt tươi')) return 'assets/images/ingredients/ot_do.jpg';
    if (n.contains('rau bina') || n.contains('xà lách') || n.contains('rau xanh')) return 'assets/images/ingredients/rau_cai.jpg';
    if (n.contains('cơm') || n.contains('gạo')) return 'assets/images/ingredients/com_trang.jpg';
    if (n.contains('mì') || n.contains('phở') || n.contains('bánh phở')) return 'assets/images/ingredients/banh_pho.jpg';
    if (n.contains('đậu hũ') || n.contains('đậu phụ') || n.contains('đậu khuôn')) return 'assets/images/ingredients/dau_phu.jpg';
    if (n.contains('tiêu') || n.contains('hạt tiêu')) return 'assets/images/ingredients/tieu.jpg';
    if (n.contains('dầu ăn') || n.contains('dầu olive') || n.contains('dầu')) return 'assets/images/ingredients/dau_an.jpg';
    if (n.contains('muối')) return 'assets/images/ingredients/tieu.jpg';
    if (n.contains('đường')) return 'assets/images/ingredients/tieu.jpg';
    if (n.contains('nước mắm') || n.contains('mắm')) return 'assets/images/ingredients/nuoc_mam.jpg';
    if (n.contains('tương') || n.contains('xì dầu') || n.contains('nước tương')) return 'assets/images/ingredients/nuoc_mam.jpg';
    // Fallback: dùng ảnh rau cải cho nguyên liệu không xác định
    return 'assets/images/ingredients/rau_cai.jpg';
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

  static String _slug(String input) {
    const vietMap = {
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
    final sb = StringBuffer();
    for (final ch in input.toLowerCase().trim().split('')) {
      final mapped = vietMap[ch] ?? ch;
      if (RegExp(r'[a-z0-9]').hasMatch(mapped)) {
        sb.write(mapped);
      } else if (mapped == ' ' || mapped == '-' || mapped == '_') {
        sb.write('_');
      }
    }
    return sb.toString().replaceAll(RegExp(r'_+'), '_').replaceAll(RegExp(r'^_|_$'), '');
  }
}

class Recipe {
  Recipe({
    required this.id,
    required this.name,
    required this.category,
    required this.minutes,
    required this.difficulty,
    required this.cost,
    required this.servings,
    required this.description,
    required this.ingredients,
    required this.steps,
    this.saved = false,
    this.rating = 4.8,
    String? imageUrl,
  }) : imageUrl = SmartCookAssetResolver.recipeImage(id, name, imageUrl);

  final String id;
  final String name;
  final String category;
  final int minutes;
  final String difficulty;
  final int cost;
  final int servings;
  final String description;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;
  bool saved;
  final double rating;
  final String imageUrl;

  int costForServings(int targetServings) {
    if (servings <= 0) return cost;
    return ((cost.toDouble() / servings) * targetServings).round();
  }

  factory Recipe.fromJson(Map<String, dynamic> json) {
    final ingList = (json['ingredients'] as List<dynamic>? ?? []).map((i) {
      if (i is Map<String, dynamic>) {
        final amountNum = i['amount'];
        final amountVal = (amountNum is num) ? amountNum.toDouble() : 1.0;
        return RecipeIngredient(
          (i['name'] ?? '').toString(),
          amountVal,
          (i['unit'] ?? '').toString(),
        );
      }
      return RecipeIngredient(i.toString(), 1, 'phần');
    }).toList();

    final stepList = (json['steps'] as List<dynamic>? ?? []).map((s) => s.toString()).toList();
    final id = json['id']?.toString() ?? '';
    final name = json['name']?.toString() ?? 'Món ngon';

    return Recipe(
      id: id,
      name: name,
      category: json['category']?.toString() ?? 'Món chính',
      minutes: (json['minutes'] as num?)?.toInt() ?? 20,
      difficulty: json['difficulty']?.toString() ?? 'Dễ',
      cost: (json['cost'] as num?)?.toInt() ?? 50000,
      servings: (json['servings'] as num?)?.toInt() ?? 2,
      description: json['description']?.toString() ?? '',
      saved: json['saved'] == true,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.8,
      imageUrl: SmartCookAssetResolver.recipeImage(id, name, json['imageUrl']?.toString()),
      ingredients: ingList,
      steps: stepList,
    );
  }
}

class RecipeIngredient {
  RecipeIngredient(this.name, this.amount, this.unit);
  final String name;
  final double amount;
  final String unit;

  String get imageUrl => SmartCookAssetResolver.ingredientImage(name, null);

  double amountForServings(int targetServings, int baseServings) {
    if (baseServings <= 0) return amount;
    return (amount / baseServings) * targetServings;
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
  });

  final String id;
  String name;
  double quantity;
  String unit;
  DateTime expiry;
  String category;
  DateTime? addedDate;
  String? imageUrl;

  String get resolvedImageUrl => SmartCookAssetResolver.ingredientImage(name, imageUrl);

  int get daysLeft => expiry.difference(DateTime.now()).inDays;
  bool get isExpired => daysLeft < 0;
  bool get isExpiringSoon => daysLeft >= 0 && daysLeft <= 2;

  factory FridgeItem.fromJson(Map<String, dynamic> json) {
    DateTime exp;
    try {
      exp = json['expiryDate'] != null ? DateTime.parse(json['expiryDate'].toString()) : DateTime.now().add(const Duration(days: 3));
    } catch (_) {
      exp = DateTime.now().add(const Duration(days: 3));
    }
    final itemName = json['name']?.toString() ?? '';
    return FridgeItem(
      id: json['id']?.toString() ?? '',
      name: itemName,
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1.0,
      unit: json['unit']?.toString() ?? 'phần',
      expiry: exp,
      category: json['category']?.toString() ?? 'Thực phẩm',
      imageUrl: json['imageUrl']?.toString(),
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
  });

  final String id;
  final String name;
  final double amount;
  final String unit;
  int price;
  int? actualPrice;
  bool bought;

  String get imageUrl => SmartCookAssetResolver.ingredientImage(name, null);

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    return ShoppingItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 1.0,
      unit: json['unit']?.toString() ?? 'phần',
      price: (json['price'] as num?)?.toInt() ?? 0,
      actualPrice: (json['actualPrice'] as num?)?.toInt(),
      bought: json['bought'] == true,
    );
  }
}

class PostComment {
  PostComment({
    required this.id,
    required this.author,
    required this.content,
    required this.timeAgo,
  });

  final String id;
  final String author;
  final String content;
  final String timeAgo;

  factory PostComment.fromJson(Map<String, dynamic> json) {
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
    return PostComment(
      id: json['id']?.toString() ?? '',
      author: json['author']?.toString() ?? 'Đầu bếp SmartCook',
      content: json['content']?.toString() ?? '',
      timeAgo: formatted,
    );
  }
}

class CommunityPost {
  CommunityPost({
    required this.id,
    this.authorId,
    required this.author,
    this.authorAvatarUrl,
    required this.text,
    required this.likes,
    required this.comments,
    this.liked = false,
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
  })  : imageUrl = SmartCookAssetResolver.communityImage(id, dishName, imageUrl),
        imageUrls = (imageUrls != null && imageUrls.isNotEmpty)
            ? imageUrls
            : [SmartCookAssetResolver.communityImage(id, dishName, imageUrl)],
        commentsList = commentsList ?? const [];

  final String id;
  final String? authorId;
  final String author;
  final String? authorAvatarUrl;
  final String text;
  int likes;
  int comments;
  bool liked;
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

  factory CommunityPost.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    final rawComments = json['commentsList'] as List<dynamic>? ?? [];
    final id = json['id']?.toString() ?? '';
    final dishName = json['dishName']?.toString();

    String resolveUrl(String raw) {
      if (raw.startsWith('/api/') && baseUrl != null && baseUrl.isNotEmpty) {
        return '$baseUrl$raw';
      }
      return raw;
    }

    final rawUrlList = json['imageUrls'] as List<dynamic>? ?? [];
    final parsedUrls = rawUrlList
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .map(resolveUrl)
        .toList();

    final rawSingle = json['imageUrl']?.toString();
    final resolvedSingle = rawSingle != null ? resolveUrl(rawSingle) : null;
    final finalPrimary = parsedUrls.isNotEmpty
        ? parsedUrls.first
        : SmartCookAssetResolver.communityImage(id, dishName, resolvedSingle);

    final rawAuthorAvatar = json['authorAvatarUrl']?.toString();
    final resolvedAvatar = (rawAuthorAvatar != null && rawAuthorAvatar.isNotEmpty)
        ? resolveUrl(rawAuthorAvatar)
        : null;

    final rawPrivacyKey = json['privacyKey']?.toString();
    final rawPrivacy = json['privacy']?.toString() ?? 'Công khai';
    final effectivePrivacyKey = rawPrivacyKey ??
        (rawPrivacy == 'Chỉ mình tôi' ? 'private' : 'public');

    DateTime? created;
    if (json['createdAt'] != null) {
      created = DateTime.tryParse(json['createdAt'].toString());
    }

    return CommunityPost(
      id: id,
      authorId: json['authorId']?.toString(),
      author: json['author']?.toString() ?? 'Đầu bếp SmartCook',
      authorAvatarUrl: resolvedAvatar,
      text: json['text']?.toString() ?? '',
      likes: (json['likes'] as num?)?.toInt() ?? 0,
      comments: (json['comments'] as num?)?.toInt() ?? 0,
      liked: json['liked'] == true,
      bookmarked: json['bookmarked'] == true,
      followingAuthor: json['followingAuthor'] == true,
      isOwner: json['isOwner'] == true,
      dishName: dishName,
      privacy: effectivePrivacyKey == 'private' ? 'Chỉ mình tôi' : 'Công khai',
      privacyKey: effectivePrivacyKey,
      createdAt: created,
      imageUrl: finalPrimary,
      imageUrls: parsedUrls.isNotEmpty ? parsedUrls : [finalPrimary],
      commentsList: rawComments.map((c) => PostComment.fromJson(c as Map<String, dynamic>)).toList(),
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
    this.postsCount = 0,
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
  int postsCount;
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

  static String? _resolveMedia(String? raw, String? baseUrl) {
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('/api/') && baseUrl != null && baseUrl.isNotEmpty) {
      return '$baseUrl$raw';
    }
    return raw;
  }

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
      postsCount: (json['postsCount'] as num?)?.toInt() ?? 0,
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
    this.bio,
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
  final String? bio;
  int followersCount;
  bool isFollowing;
  bool isFollowedBy;
  bool isMutualFollow;
  final DateTime? createdAt;

  factory SocialUserCard.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    final rawAv = json['avatarUrl']?.toString();
    final av = (rawAv != null && rawAv.startsWith('/api/') && baseUrl != null && baseUrl.isNotEmpty)
        ? '$baseUrl$rawAv'
        : rawAv;
    return SocialUserCard(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? 'Đầu bếp SmartCook',
      username: json['username']?.toString(),
      avatarUrl: av,
      bio: json['bio']?.toString(),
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
    String? resolveUrl(dynamic raw) {
      if (raw == null) return null;
      final s = raw.toString().trim();
      if (s.isEmpty) return null;
      if (s.startsWith('/api/') && baseUrl != null && baseUrl.isNotEmpty) {
        return '$baseUrl$s';
      }
      return s;
    }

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
  });

  final String id;
  final String title;
  final String content;
  final String type;
  bool read;

  bool get isRead => read;
  String get message => content;
  String get timeAgo => 'Hôm nay';

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      type: json['type']?.toString() ?? 'general',
      read: json['read'] == true,
    );
  }
}
