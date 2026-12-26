import 'design_tokens.dart';

/// 12 loại điều kiện mở khóa chủ đề (Challenge & VIP) trong SmartCook.
enum UnlockConditionType {
  completedRecipes,
  exp,
  streakDays,
  quizScore,
  prerequisiteTheme,
  badges,
  savedRecipes,
  reviewedRecipes,
  completedChallenges,
  level,
  collectedIngredients,
  roadmapUnlockedCount,
}

/// Dữ liệu tiến độ người dùng dùng để xét mở khóa chủ đề và tính cấp độ.
class ThemeProgressionSnapshot {
  const ThemeProgressionSnapshot({
    required this.exp,
    required this.completedRecipesCount,
    required this.streakDays,
    required this.quizBestScore,
    required this.badgesCount,
    required this.savedRecipesCount,
    required this.reviewedRecipesCount,
    required this.completedChallengesCount,
    required this.collectedIngredientsCount,
    required this.unlockedThemeKeys,
  });

  final int exp;
  final int completedRecipesCount;
  final int streakDays;
  final int quizBestScore;
  final int badgesCount;
  final int savedRecipesCount;
  final int reviewedRecipesCount;
  final int completedChallengesCount;
  final int collectedIngredientsCount;
  final Set<String> unlockedThemeKeys;

  /// Cấp độ tính từ EXP (100 EXP mỗi cấp sau cấp 1, tối thiểu cấp 1).
  int get level => (exp ~/ 80) + 1;

  int get expIntoCurrentLevel => exp % 80;
  int get expNeededForNextLevel => 80;

  int get unlockedSpecialCount => unlockedThemeKeys
      .where((k) => SmartCookSeasonInfo.fromKey(k).requiresUnlock)
      .length;
}

class ThemeConditionProgress {
  const ThemeConditionProgress({
    required this.type,
    required this.title,
    required this.targetLabel,
    required this.currentValue,
    required this.targetValue,
    required this.satisfied,
  });

  final UnlockConditionType type;
  final String title;
  final String targetLabel;
  final int currentValue;
  final int targetValue;
  final bool satisfied;

  double get ratio => targetValue <= 0 ? (satisfied ? 1.0 : 0.0) : (currentValue / targetValue).clamp(0.0, 1.0);
}

class ThemeUnlockStatus {
  const ThemeUnlockStatus({
    required this.season,
    required this.unlocked,
    required this.canUnlockNow,
    required this.difficultyScaledUp,
    required this.conditions,
  });

  final SmartCookSeason season;
  final bool unlocked;
  final bool canUnlockNow;
  final bool difficultyScaledUp;
  final List<ThemeConditionProgress> conditions;

  int get satisfiedCount => conditions.where((c) => c.satisfied).length;

  double get overallProgress {
    if (unlocked) return 1.0;
    if (conditions.isEmpty) return 1.0;
    final sum = conditions.fold<double>(0.0, (a, b) => a + b.ratio);
    return (sum / conditions.length).clamp(0.0, 1.0);
  }
}

class KitchenQuizQuestion {
  const KitchenQuizQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
  });

  final String question;
  final List<String> options;
  final int correctIndex;
}

/// Bộ máy xét điều kiện mở khóa theo lộ trình tăng dần độ khó (12 điều kiện).
class ThemeUnlockEngine {
  ThemeUnlockEngine._();

  static const List<KitchenQuizQuestion> quizQuestions = [
    KitchenQuizQuestion(
      question: 'Thức ăn nấu chín còn dư (thịt kho, canh) nên bảo quản trong tủ lạnh tối đa bao lâu để an toàn?',
      options: ['1 – 2 ngày trong hộp kín', '7 ngày ngoài ngăn mát', '10 ngày không cần đậy'],
      correctIndex: 0,
    ),
    KitchenQuizQuestion(
      question: 'Để ước lượng nửa muỗng canh nước mắm bằng muỗng cà phê chuẩn, tương đương khoảng bao nhiêu?',
      options: ['1.5 muỗng cà phê (~7.5 ml)', '5 muỗng cà phê (~25 ml)', '4 muỗng canh'],
      correctIndex: 0,
    ),
    KitchenQuizQuestion(
      question: 'Nguyên tắc FEFO trong quản lý tủ lạnh thông minh có nghĩa là gì?',
      options: [
        'Ưu tiên dùng thực phẩm sắp hết hạn trước',
        'Để thực phẩm lâu ngày dưới đáy tủ',
        'Mua thật nhiều đồ mới đè lên đồ cũ',
      ],
      correctIndex: 0,
    ),
    KitchenQuizQuestion(
      question: 'Khi phát hiện bánh mì có đốm mốc trắng hoặc xanh trong tủ lạnh, bạn nên xử lý thế nào?',
      options: [
        'Bỏ cả phần mốc lẫn phần xung quanh, không nên ăn',
        'Cắt bỏ đúng 1mm bề mặt rồi ăn bình thường',
        'Rửa nước lạnh và nướng lại là ăn được',
      ],
      correctIndex: 0,
    ),
    KitchenQuizQuestion(
      question: 'Món nào dưới đây thuộc nhóm gia vị khử mùi tanh hiệu quả cho cá lóc hấp hay canh cá?',
      options: [
        'Gừng thái lát và hành lá',
        'Đường cát và sữa đặc',
        'Bơ đậu phộng và phô mai',
      ],
      correctIndex: 0,
    ),
  ];

  static String conditionTypeLabel(UnlockConditionType t) => switch (t) {
        UnlockConditionType.completedRecipes => 'Hoàn thành công thức',
        UnlockConditionType.exp => 'Tích lũy kinh nghiệm',
        UnlockConditionType.streakDays => 'Điểm danh liên tục',
        UnlockConditionType.quizScore => 'Vượt qua bài kiểm tra',
        UnlockConditionType.prerequisiteTheme => 'Hoàn thành chủ đề trước',
        UnlockConditionType.badges => 'Sưu tập huy hiệu',
        UnlockConditionType.savedRecipes => 'Lưu công thức',
        UnlockConditionType.reviewedRecipes => 'Đánh giá món ăn',
        UnlockConditionType.completedChallenges => 'Hoàn thành thử thách',
        UnlockConditionType.level => 'Đạt cấp độ',
        UnlockConditionType.collectedIngredients => 'Thu thập nguyên liệu',
        UnlockConditionType.roadmapUnlockedCount => 'Mở khóa theo lộ trình',
      };

  static int currentProgressForType(
    UnlockConditionType type,
    ThemeProgressionSnapshot s, {
    SmartCookSeason? prereq,
  }) =>
      switch (type) {
        UnlockConditionType.completedRecipes => s.completedRecipesCount,
        UnlockConditionType.exp => s.exp,
        UnlockConditionType.streakDays => s.streakDays,
        UnlockConditionType.quizScore => s.quizBestScore,
        UnlockConditionType.prerequisiteTheme =>
          (prereq != null && s.unlockedThemeKeys.contains(prereq.key)) ? 1 : 0,
        UnlockConditionType.badges => s.badgesCount,
        UnlockConditionType.savedRecipes => s.savedRecipesCount,
        UnlockConditionType.reviewedRecipes => s.reviewedRecipesCount,
        UnlockConditionType.completedChallenges => s.completedChallengesCount,
        UnlockConditionType.level => s.level,
        UnlockConditionType.collectedIngredients => s.collectedIngredientsCount,
        UnlockConditionType.roadmapUnlockedCount => s.unlockedSpecialCount,
      };

  static ThemeUnlockStatus evaluate(
    SmartCookSeason season,
    ThemeProgressionSnapshot snap,
  ) {
    if (!season.requiresUnlock) {
      return ThemeUnlockStatus(
        season: season,
        unlocked: true,
        canUnlockNow: false,
        difficultyScaledUp: false,
        conditions: const [],
      );
    }

    final alreadyUnlocked = snap.unlockedThemeKeys.contains(season.key);
    // Khi đã mở >= 2 chủ đề đặc biệt, độ khó các chủ đề chưa mở tiếp theo tăng nhẹ từ từ.
    final scaledTier = !alreadyUnlocked && snap.unlockedSpecialCount >= 2;
    final extraStep = snap.unlockedSpecialCount >= 3 ? 2 : (scaledTier ? 1 : 0);
    final expFactor = snap.unlockedSpecialCount >= 3 ? 1.25 : (scaledTier ? 1.15 : 1.0);

    final rawSpecs = _specsFor(season, extraStep: extraStep, expFactor: expFactor);
    final conditions = <ThemeConditionProgress>[];
    for (final spec in rawSpecs) {
      final current = currentProgressForType(spec.type, snap, prereq: spec.prereq);
      final sat = current >= spec.target;
      conditions.add(
        ThemeConditionProgress(
          type: spec.type,
          title: spec.title,
          targetLabel: spec.unitLabel,
          currentValue: current,
          targetValue: spec.target,
          satisfied: sat,
        ),
      );
    }

    final allMet = conditions.every((c) => c.satisfied);
    return ThemeUnlockStatus(
      season: season,
      unlocked: alreadyUnlocked,
      canUnlockNow: !alreadyUnlocked && allMet,
      difficultyScaledUp: scaledTier,
      conditions: conditions,
    );
  }

  static List<_CondSpec> _specsFor(
    SmartCookSeason season, {
    required int extraStep,
    required double expFactor,
  }) {
    int scaleExp(int base) => (((base * expFactor) / 10).round() * 10);

    return switch (season) {
      // Bậc 1 (dễ mở đầu tiên):
      SmartCookSeason.harvestSeason => [
          _CondSpec(UnlockConditionType.savedRecipes, 'Lưu công thức yêu thích', 1 + extraStep, '${1 + extraStep} món'),
          _CondSpec(UnlockConditionType.collectedIngredients, 'Thu thập nguyên liệu tủ lạnh', 2 + extraStep, '${2 + extraStep} món'),
          const _CondSpec(UnlockConditionType.streakDays, 'Điểm danh liên tục', 1, '1 ngày'),
        ],
      SmartCookSeason.countryItaly => [
          _CondSpec(UnlockConditionType.completedRecipes, 'Hoàn thành / đánh dấu món ăn', 1 + extraStep, '${1 + extraStep} món'),
          const _CondSpec(UnlockConditionType.reviewedRecipes, 'Đánh giá công thức', 1, '1 món'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(50), '${scaleExp(50)} EXP'),
        ],

      // Bậc 2 (tăng độ khó dần sau khi mở chủ đề đầu):
      SmartCookSeason.festivalTet => [
          const _CondSpec(
            UnlockConditionType.prerequisiteTheme,
            'Hoàn thành chủ đề trước (Mùa Gặt Vàng)',
            1,
            'Đã mở Mùa Gặt Vàng',
            prereq: SmartCookSeason.harvestSeason,
          ),
          const _CondSpec(UnlockConditionType.streakDays, 'Điểm danh liên tục', 2, '2 ngày'),
          const _CondSpec(UnlockConditionType.quizScore, 'Vượt bài kiểm tra kiến thức', 60, '≥ 60/100đ'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(120), '${scaleExp(120)} EXP'),
          const _CondSpec(UnlockConditionType.level, 'Đạt cấp độ bếp', 2, 'Cấp 2'),
        ],
      SmartCookSeason.countryFrance => [
          const _CondSpec(UnlockConditionType.badges, 'Sưu tập huy hiệu', 1, '1 huy hiệu'),
          const _CondSpec(UnlockConditionType.completedChallenges, 'Hoàn thành thử thách', 1, '1 thử thách'),
          _CondSpec(UnlockConditionType.savedRecipes, 'Lưu công thức yêu thích', 3 + extraStep, '${3 + extraStep} món'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(180), '${scaleExp(180)} EXP'),
        ],

      // Bậc 3 (VIP Nâng cao):
      SmartCookSeason.bts => [
          const _CondSpec(UnlockConditionType.roadmapUnlockedCount, 'Mở khóa theo lộ trình', 2, '2 chủ đề trước'),
          const _CondSpec(
            UnlockConditionType.prerequisiteTheme,
            'Hoàn thành chủ đề trước (Lễ Hội Lồng Đèn)',
            1,
            'Đã mở Lễ Hội Lồng Đèn',
            prereq: SmartCookSeason.festivalTet,
          ),
          const _CondSpec(UnlockConditionType.quizScore, 'Vượt bài kiểm tra kiến thức', 80, '≥ 80/100đ'),
          const _CondSpec(UnlockConditionType.streakDays, 'Điểm danh liên tục', 3, '3 ngày'),
          _CondSpec(UnlockConditionType.collectedIngredients, 'Thu thập nguyên liệu', 6 + extraStep, '${6 + extraStep} món'),
          const _CondSpec(UnlockConditionType.level, 'Đạt cấp độ bếp', 4, 'Cấp 4'),
        ],

      // Bậc 4 (VIP Đỉnh cao):
      SmartCookSeason.blackpink => [
          const _CondSpec(
            UnlockConditionType.prerequisiteTheme,
            'Hoàn thành chủ đề trước (BTS Purple Galaxy)',
            1,
            'Đã mở BTS Purple Galaxy',
            prereq: SmartCookSeason.bts,
          ),
          const _CondSpec(UnlockConditionType.roadmapUnlockedCount, 'Mở khóa theo lộ trình', 3, '3 chủ đề trước'),
          _CondSpec(UnlockConditionType.completedRecipes, 'Hoàn thành / đánh dấu món ăn', 4 + extraStep, '${4 + extraStep} món'),
          _CondSpec(UnlockConditionType.reviewedRecipes, 'Đánh giá món ăn', 2 + (extraStep > 0 ? 1 : 0), '${2 + (extraStep > 0 ? 1 : 0)} món'),
          _CondSpec(UnlockConditionType.savedRecipes, 'Lưu công thức yêu thích', 4 + extraStep, '${4 + extraStep} món'),
          const _CondSpec(UnlockConditionType.badges, 'Sưu tập huy hiệu', 2, '2 huy hiệu'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(320), '${scaleExp(320)} EXP'),
        ],

      // Bậc 1 VIP (Nhẹ nhàng để khởi động):
      SmartCookSeason.vipSpringBlossom ||
      SmartCookSeason.vipSummerParadise ||
      SmartCookSeason.vipGoldenHarvest => [
          _CondSpec(UnlockConditionType.savedRecipes, 'Lưu công thức yêu thích', 1 + extraStep, '${1 + extraStep} món'),
          const _CondSpec(UnlockConditionType.streakDays, 'Điểm danh liên tục', 1, '1 ngày'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(60), '${scaleExp(60)} EXP'),
        ],
      SmartCookSeason.vipLunarNewYear ||
      SmartCookSeason.vipJapanSakura ||
      SmartCookSeason.vipItalyAmalfi => [
          _CondSpec(UnlockConditionType.completedRecipes, 'Hoàn thành / đánh dấu món ăn', 1 + extraStep, '${1 + extraStep} món'),
          _CondSpec(UnlockConditionType.collectedIngredients, 'Thu thập nguyên liệu', 3 + extraStep, '${3 + extraStep} món'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(80), '${scaleExp(80)} EXP'),
        ],
      SmartCookSeason.bpPinkRoyale || SmartCookSeason.btsBorahaeDream => [
          const _CondSpec(UnlockConditionType.quizScore, 'Vượt bài kiểm tra kiến thức', 60, '≥ 60/100đ'),
          _CondSpec(UnlockConditionType.savedRecipes, 'Lưu công thức yêu thích', 2 + extraStep, '${2 + extraStep} món'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(100), '${scaleExp(100)} EXP'),
        ],

      // Bậc 2 VIP (Trung bình - Lễ hội, Bốn mùa, Quốc gia):
      SmartCookSeason.vipAutumnMaple ||
      SmartCookSeason.vipWinterAurora ||
      SmartCookSeason.vipSakuraRain ||
      SmartCookSeason.vipMidAutumn ||
      SmartCookSeason.vipLanternFest => [
          const _CondSpec(UnlockConditionType.streakDays, 'Điểm danh liên tục', 2, '2 ngày'),
          const _CondSpec(UnlockConditionType.quizScore, 'Vượt bài kiểm tra kiến thức', 60, '≥ 60/100đ'),
          _CondSpec(UnlockConditionType.completedRecipes, 'Hoàn thành món ăn', 2 + extraStep, '${2 + extraStep} món'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(150), '${scaleExp(150)} EXP'),
        ],
      SmartCookSeason.vipRioCarnival ||
      SmartCookSeason.vipSwissAlpine ||
      SmartCookSeason.vipTokyoMidnight ||
      SmartCookSeason.bpMidnight => [
          const _CondSpec(UnlockConditionType.badges, 'Sưu tập huy hiệu', 1, '1 huy hiệu'),
          const _CondSpec(UnlockConditionType.reviewedRecipes, 'Đánh giá món ăn', 2, '2 món'),
          const _CondSpec(UnlockConditionType.level, 'Đạt cấp độ bếp', 2, 'Cấp 2'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(180), '${scaleExp(180)} EXP'),
        ],

      // Bậc 3 VIP (Cao cấp - Quốc gia & Sân khấu):
      SmartCookSeason.vipDiwali ||
      SmartCookSeason.vipVietnamHeritage ||
      SmartCookSeason.vipEgyptDesert ||
      SmartCookSeason.vipMoroccoRoyal => [
          const _CondSpec(UnlockConditionType.completedChallenges, 'Hoàn thành thử thách', 1, '1 thử thách'),
          const _CondSpec(UnlockConditionType.quizScore, 'Vượt bài kiểm tra kiến thức', 80, '≥ 80/100đ'),
          _CondSpec(UnlockConditionType.collectedIngredients, 'Thu thập nguyên liệu', 5 + extraStep, '${5 + extraStep} món'),
          const _CondSpec(UnlockConditionType.level, 'Đạt cấp độ bếp', 3, 'Cấp 3'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(220), '${scaleExp(220)} EXP'),
        ],
      SmartCookSeason.btsRoyalStage || SmartCookSeason.btsEternalUniverse => [
          const _CondSpec(
            UnlockConditionType.prerequisiteTheme,
            'Hoàn thành chủ đề BTS Borahae Dream',
            1,
            'Đã mở Borahae Dream',
            prereq: SmartCookSeason.btsBorahaeDream,
          ),
          const _CondSpec(UnlockConditionType.roadmapUnlockedCount, 'Mở khóa theo lộ trình', 2, '2 chủ đề trước'),
          const _CondSpec(UnlockConditionType.streakDays, 'Điểm danh liên tục', 3, '3 ngày'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(260), '${scaleExp(260)} EXP'),
        ],
      SmartCookSeason.bpDiamondStage => [
          const _CondSpec(
            UnlockConditionType.prerequisiteTheme,
            'Hoàn thành chủ đề BLACKPINK Pink Royale',
            1,
            'Đã mở Pink Royale',
            prereq: SmartCookSeason.bpPinkRoyale,
          ),
          const _CondSpec(UnlockConditionType.badges, 'Sưu tập huy hiệu', 2, '2 huy hiệu'),
          const _CondSpec(UnlockConditionType.quizScore, 'Vượt bài kiểm tra kiến thức', 80, '≥ 80/100đ'),
          const _CondSpec(UnlockConditionType.level, 'Đạt cấp độ bếp', 4, 'Cấp 4'),
          _CondSpec(UnlockConditionType.exp, 'Tích lũy kinh nghiệm', scaleExp(300), '${scaleExp(300)} EXP'),
        ],

      _ => const [],
    };
  }
}

class _CondSpec {
  const _CondSpec(this.type, this.title, this.target, this.unitLabel, {this.prereq});
  final UnlockConditionType type;
  final String title;
  final int target;
  final String unitLabel;
  final SmartCookSeason? prereq;
}
