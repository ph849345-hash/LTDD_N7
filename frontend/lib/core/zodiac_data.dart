import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'app_theme.dart';

/// Dữ liệu 12 cung hoàng đạo phục vụ giải trí & khám phá bản thân trong SmartCook.
class ZodiacSignInfo {
  const ZodiacSignInfo({
    required this.key,
    required this.name,
    required this.symbol,
    required this.dateRange,
    required this.element,
    required this.tagline,
    required this.description,
    required this.strengths,
    required this.improvements,
    required this.highlights,
    required this.kitchenPersonality,
  });

  final String key;
  final String name;
  final String symbol;
  final String dateRange;
  final String element;
  final String tagline;
  final String description;
  final List<String> strengths;
  final List<String> improvements;
  final List<String> highlights;
  final String kitchenPersonality;
}

class ZodiacCatalog {
  const ZodiacCatalog._();

  static const String disclaimerText =
      'Nội dung cung hoàng đạo chỉ mang tính chất giải trí và khám phá bản thân, không phải kết luận khoa học hay đánh giá tâm lý chính xác.';

  static const List<ZodiacSignInfo> all = [
    ZodiacSignInfo(
      key: 'aries',
      name: 'Bạch Dương',
      symbol: '♈',
      dateRange: '21/03 – 19/04',
      element: 'Lửa',
      tagline: 'Nhiệt huyết, tiên phong & bùng nổ năng lượng',
      description:
          'Bạch Dương luôn tràn đầy sức sống, thích thử nghiệm những điều mới mẻ và không ngại bắt đầu trước tiên. Trong cuộc sống cũng như căn bếp, bạn hành động nhanh nhạy và truyền cảm hứng cho mọi người xung quanh.',
      strengths: ['Quyết đoán, dám nghĩ dám làm', 'Nhiệt tình, truyền năng lượng tích cực', 'Thẳng thắn và chân thành'],
      improvements: ['Đôi khi hơi vội vàng khi nêm nếm hoặc ra quyết định', 'Cần thêm kiên nhẫn ở các bước cầu kỳ'],
      highlights: ['Yêu thích món ăn đậm vị, chế biến nhanh gọn', 'Sẵn sàng thử công thức mới ngay khi vừa thấy'],
      kitchenPersonality: 'Đầu bếp tốc độ với các món áp chảo, xào lửa lớn và gia vị nồng ấm.',
    ),
    ZodiacSignInfo(
      key: 'taurus',
      name: 'Kim Ngưu',
      symbol: '♉',
      dateRange: '20/04 – 20/05',
      element: 'Đất',
      tagline: 'Điềm tĩnh, tinh tế & trân trọng hương vị',
      description:
          'Kim Ngưu có gu thẩm mỹ tinh tế và cực kỳ đề cao sự chỉn chu. Bạn thích sự ổn định, ấm áp và luôn biết cách chăm chút để từng chi tiết nhỏ trở nên trọn vẹn và đáng tin cậy.',
      strengths: ['Kiên nhẫn, bền bỉ và đáng tin cậy', 'Gu thưởng thức ẩm thực và thẩm mỹ tinh tế', 'Biết quan tâm chăm sóc gia đình'],
      improvements: ['Đôi lúc hơi bảo thủ với công thức quen thuộc', 'Khó thay đổi thói quen cũ'],
      highlights: ['Chú trọng nguyên liệu tươi ngon và bày biện đẹp mắt', 'Thích các món hầm, nướng chậm chuẩn vị'],
      kitchenPersonality: 'Người giữ lửa căn bếp, kiên nhẫn với từng nồi nước dùng thanh ngọt.',
    ),
    ZodiacSignInfo(
      key: 'gemini',
      name: 'Song Tử',
      symbol: '♊',
      dateRange: '21/05 – 20/06',
      element: 'Khí',
      tagline: 'Linh hoạt, sáng tạo & giàu tò mò',
      description:
          'Song Tử nhanh trí, giao tiếp duyên dáng và luôn muốn khám phá nhiều góc nhìn mới. Bạn thích chia sẻ câu chuyện, biến tấu công thức theo cảm hứng và kết nối mọi người lại với nhau.',
      strengths: ['Sáng tạo và thích nghi cực nhanh', 'Giao tiếp khéo léo, kết nối cộng đồng tốt', 'Ham học hỏi kiến thức mới'],
      improvements: ['Dễ phân tâm khi nấu nhiều món cùng lúc', 'Đôi khi hay bỏ dở quy trình giữa chừng'],
      highlights: ['Rất thích chụp ảnh chia sẻ thành phẩm lên cộng đồng', 'Thích kết hợp ẩm thực nhiều vùng miền'],
      kitchenPersonality: 'Bậc thầy biến tấu, chỉ từ vài nguyên liệu sẵn có vẫn tạo ra món mới thú vị.',
    ),
    ZodiacSignInfo(
      key: 'cancer',
      name: 'Cự Giải',
      symbol: '♋',
      dateRange: '21/06 – 22/07',
      element: 'Nước',
      tagline: 'Ấm áp, chu đáo & giàu cảm xúc',
      description:
          'Cự Giải hướng về gia đình và những kỷ niệm thân thương. Bạn giàu lòng trắc ẩn, tinh tế nhận ra cảm xúc của người khác và thường thể hiện tình cảm qua sự chăm sóc tận tâm.',
      strengths: ['Ấm áp, chu đáo và giàu tình cảm', 'Trực giác nhạy bén, biết lắng nghe', 'Gắn bó sâu sắc với người thân'],
      improvements: ['Dễ suy nghĩ nhiều hoặc nhạy cảm trước lời góp ý', 'Có xu hướng ôm đồm việc cho mình'],
      highlights: ['Rất hợp với những bữa cơm nhà ấm cúng', 'Luôn nhớ sở thích ăn uống của người thân'],
      kitchenPersonality: 'Người nấu ăn bằng cả trái tim với các món canh, kho đậm hương vị gia đình.',
    ),
    ZodiacSignInfo(
      key: 'leo',
      name: 'Sư Tử',
      symbol: '♌',
      dateRange: '23/07 – 22/08',
      element: 'Lửa',
      tagline: 'Tỏa sáng, hào phóng & đầy tự tin',
      description:
          'Sư Tử mang khí chất rạng rỡ, hào phóng và luôn muốn mang lại niềm vui lớn cho mọi người. Bạn thích làm tốt nhất có thể và luôn tự hào về những thành quả mình tạo ra.',
      strengths: ['Tự tin, rộng lượng và giàu nhiệt huyết', 'Khả năng dẫn dắt và lan tỏa cảm hứng', 'Hết mình vì bạn bè, người thân'],
      improvements: ['Đôi khi kỳ vọng quá cao vào sự hoàn hảo', 'Dễ chạnh lòng nếu nỗ lực chưa được ghi nhận'],
      highlights: ['Yêu thích những bữa tiệc sum vầy và món ăn nổi bật', 'Trình bày món ăn cực kỳ bắt mắt'],
      kitchenPersonality: 'Ngôi sao của những buổi tụ họp cuối tuần với thực đơn ấn tượng.',
    ),
    ZodiacSignInfo(
      key: 'virgo',
      name: 'Xử Nữ',
      symbol: '♍',
      dateRange: '23/08 – 22/09',
      element: 'Đất',
      tagline: 'Tỉ mỉ, ngăn nắp & cân bằng dinh dưỡng',
      description:
          'Xử Nữ cẩn thận, có tư duy hệ thống và yêu thích sự gọn gàng. Bạn chú ý từng gram gia vị, thời gian chuẩn xác và luôn quan tâm đến sức khỏe lẫn sự cân bằng trong cuộc sống.',
      strengths: ['Tỉ mỉ, logic và tổ chức cực tốt', 'Quan tâm đến sức khỏe và chất lượng nguyên liệu', 'Chân thành, sẵn lòng giúp đỡ'],
      improvements: ['Dễ tự gây áp lực với những lỗi nhỏ', 'Đôi lúc suy nghĩ quá kỹ trước khi bắt đầu'],
      highlights: ['Tủ lạnh luôn được sắp xếp gọn gàng theo hạn sử dụng', 'Tính toán khẩu phần và chi phí chuẩn xác'],
      kitchenPersonality: 'Chuyên gia dinh dưỡng tại gia với nguyên liệu sạch và công thức chuẩn chỉnh.',
    ),
    ZodiacSignInfo(
      key: 'libra',
      name: 'Thiên Bình',
      symbol: '♎',
      dateRange: '23/09 – 22/10',
      element: 'Khí',
      tagline: 'Hài hòa, duyên dáng & yêu cái đẹp',
      description:
          'Thiên Bình yêu sự cân bằng, tinh tế và luôn hướng đến cái đẹp trong từng khoảnh khắc. Bạn dễ tạo thiện cảm, biết lắng nghe nhiều phía và thích không khí nhẹ nhàng, dễ chịu.',
      strengths: ['Thẩm mỹ cao, biết phối hợp hài hòa', 'Hòa nhã, công bằng và tinh tế trong ứng xử', 'Tạo cảm giác dễ chịu cho mọi người'],
      improvements: ['Đôi khi đắn đo quá lâu khi chọn thực đơn hôm nay', 'Ngại từ chối người khác'],
      highlights: ['Rất chú trọng cách phối màu món ăn và bàn tiệc', 'Thích khám phá quán đẹp và công thức thanh nhã'],
      kitchenPersonality: 'Nghệ sĩ bày biện món ăn với sắc màu dịu mắt và hương vị cân bằng.',
    ),
    ZodiacSignInfo(
      key: 'scorpio',
      name: 'Bọ Cạp',
      symbol: '♏',
      dateRange: '23/10 – 21/11',
      element: 'Nước',
      tagline: 'Sâu sắc, tập trung & đầy bí ẩn',
      description:
          'Bọ Cạp có chiều sâu nội tâm, sự tập trung đáng nể và ý chí mạnh mẽ. Một khi đã yêu thích điều gì, bạn sẽ tìm hiểu đến tận cùng để đạt được độ tinh thông thực sự.',
      strengths: ['Tập trung cao độ và kiên định', 'Chân thành, sâu sắc và bảo vệ người thân', 'Quan sát sắc sảo'],
      improvements: ['Đôi khi giữ kín suy nghĩ trong lòng', 'Có thể hơi khắt khe với bản thân'],
      highlights: ['Có những bí quyết nêm nếm riêng ít người biết', 'Yêu thích hương vị đậm đà, có chiều sâu'],
      kitchenPersonality: 'Người giữ công thức bí truyền, tạo điểm nhấn bất ngờ trong từng món ăn.',
    ),
    ZodiacSignInfo(
      key: 'sagittarius',
      name: 'Nhân Mã',
      symbol: '♐',
      dateRange: '22/11 – 21/12',
      element: 'Lửa',
      tagline: 'Phóng khoáng, lạc quan & mê khám phá',
      description:
          'Nhân Mã yêu tự do, luôn giữ tinh thần lạc quan và thích bước ra khỏi vùng an toàn. Với bạn, mỗi bữa ăn là một chuyến phiêu lưu khám phá văn hóa và hương vị mới.',
      strengths: ['Lạc quan, vui vẻ và truyền cảm hứng', 'Cởi mở với văn hóa và trải nghiệm mới', 'Thẳng thắn, hào sảng'],
      improvements: ['Đôi khi thiếu kiên nhẫn với khâu chuẩn bị dài', 'Ít khi bám sát từng dòng công thức cố định'],
      highlights: ['Đam mê món ăn đường phố và ẩm thực thế giới', 'Luôn mang tiếng cười đến bàn ăn'],
      kitchenPersonality: 'Nhà thám hiểm ẩm thực, thích thử gia vị lạ và công thức đa quốc gia.',
    ),
    ZodiacSignInfo(
      key: 'capricorn',
      name: 'Ma Kết',
      symbol: '♑',
      dateRange: '22/12 – 19/01',
      element: 'Đất',
      tagline: 'Bản lĩnh, kỷ luật & vững vàng',
      description:
          'Ma Kết thực tế, có trách nhiệm và luôn lập kế hoạch rõ ràng cho tương lai. Bạn điềm đạm, làm việc bền bỉ và tạo cảm giác an tâm cho bất kỳ ai đồng hành cùng mình.',
      strengths: ['Kỷ luật, có kế hoạch và đáng tin cậy', 'Quản lý thời gian và ngân sách rất tốt', 'Kiên trì theo đuổi mục tiêu'],
      improvements: ['Đôi lúc quá nghiêm túc, quên dành thời gian thư giãn', 'Ít khi chia sẻ cảm xúc ra ngoài'],
      highlights: ['Lập thực đơn cả tuần tối ưu chi phí hiệu quả', 'Ưa thích sự tinh gọn, chất lượng bền vững'],
      kitchenPersonality: 'Nhà hoạch định thực đơn thông minh, vừa tiết kiệm vừa đủ chất mỗi ngày.',
    ),
    ZodiacSignInfo(
      key: 'aquarius',
      name: 'Bảo Bình',
      symbol: '♒',
      dateRange: '20/01 – 18/02',
      element: 'Khí',
      tagline: 'Độc đáo, cấp tiến & giàu ý tưởng mới',
      description:
          'Bảo Bình suy nghĩ độc lập, yêu thích sự đổi mới và luôn tìm ra những cách tiếp cận khác biệt. Bạn cởi mở, thân thiện và có tầm nhìn hướng về cộng đồng.',
      strengths: ['Tư duy sáng tạo, độc đáo không rập khuôn', 'Cởi mở, tôn trọng sự khác biệt', 'Thích ứng dụng công nghệ và mẹo thông minh'],
      improvements: ['Đôi khi hơi bay bổng trong ý tưởng', 'Khó đoán trong thói quen sinh hoạt'],
      highlights: ['Thích trải nghiệm tính năng AI gợi ý món mới', 'Sẵn sàng kết hợp các nguyên liệu bất ngờ'],
      kitchenPersonality: 'Nhà sáng tạo công thức tương lai, thích kết hợp khoa học và cảm hứng.',
    ),
    ZodiacSignInfo(
      key: 'pisces',
      name: 'Song Ngư',
      symbol: '♓',
      dateRange: '19/02 – 20/03',
      element: 'Nước',
      tagline: 'Dịu dàng, mơ mộng & giàu cảm hứng nghệ thuật',
      description:
          'Song Ngư nhạy cảm, nhân hậu và sở hữu trí tưởng tượng phong phú. Bạn tìm thấy vẻ đẹp trong những điều bình dị và luôn mang lại cảm giác nhẹ nhàng, chữa lành cho người khác.',
      strengths: ['Giàu lòng trắc ẩn, tinh tế và dễ đồng cảm', 'Trí tưởng tượng phong phú, gu nghệ thuật nhẹ nhàng', 'Linh hoạt, hòa hợp'],
      improvements: ['Đôi khi dễ bị phân tâm bởi cảm xúc', 'Cần thực tế hơn khi ước lượng thời gian'],
      highlights: ['Thích đồ uống thanh nhẹ, món tráng miệng và bánh ngọt', 'Chú trọng cảm xúc ấm áp của bữa ăn'],
      kitchenPersonality: 'Tâm hồn dịu dàng bên gian bếp nhỏ, yêu thích món ngon mang cảm giác chữa lành.',
    ),
  ];

  static ZodiacSignInfo? fromBirthday(DateTime? birthday) {
    if (birthday == null) return null;
    final m = birthday.month;
    final d = birthday.day;
    if ((m == 3 && d >= 21) || (m == 4 && d <= 19)) return byKey('aries');
    if ((m == 4 && d >= 20) || (m == 5 && d <= 20)) return byKey('taurus');
    if ((m == 5 && d >= 21) || (m == 6 && d <= 20)) return byKey('gemini');
    if ((m == 6 && d >= 21) || (m == 7 && d <= 22)) return byKey('cancer');
    if ((m == 7 && d >= 23) || (m == 8 && d <= 22)) return byKey('leo');
    if ((m == 8 && d >= 23) || (m == 9 && d <= 22)) return byKey('virgo');
    if ((m == 9 && d >= 23) || (m == 10 && d <= 22)) return byKey('libra');
    if ((m == 10 && d >= 23) || (m == 11 && d <= 21)) return byKey('scorpio');
    if ((m == 11 && d >= 22) || (m == 12 && d <= 21)) return byKey('sagittarius');
    if ((m == 12 && d >= 22) || (m == 1 && d <= 19)) return byKey('capricorn');
    if ((m == 1 && d >= 20) || (m == 2 && d <= 18)) return byKey('aquarius');
    return byKey('pisces');
  }

  static ZodiacSignInfo? byKey(String? key) {
    if (key == null || key.isEmpty) return null;
    for (final z in all) {
      if (z.key == key) return z;
    }
    return null;
  }
}

/// Minh họa vector nghệ thuật riêng cho từng cung hoàng đạo theo bảng màu chủ đề hiện tại.
class ZodiacIllustration extends StatelessWidget {
  const ZodiacIllustration({
    super.key,
    required this.zodiac,
    this.size = 112,
  });

  final ZodiacSignInfo zodiac;
  final double size;

  Color _elementAccent(SmartCookColors c) => switch (zodiac.element) {
        'Lửa' => c.peach,
        'Đất' => c.olive,
        'Khí' => c.teal,
        _ => c.sakura,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final accent = _elementAccent(c);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _ZodiacOrbitPainter(
              primary: c.primary,
              accent: accent,
              honey: c.honey,
              seed: zodiac.key.hashCode,
            ),
          ),
          Container(
            width: size * 0.56,
            height: size * 0.56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.surface.withValues(alpha: 0.94),
              border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.5),
            ),
            child: Center(
              child: Text(
                zodiac.symbol,
                style: TextStyle(
                  fontSize: size * 0.27,
                  color: c.primaryDeep,
                  height: 1.0,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZodiacOrbitPainter extends CustomPainter {
  _ZodiacOrbitPainter({
    required this.primary,
    required this.accent,
    required this.honey,
    required this.seed,
  });

  final Color primary;
  final Color accent;
  final Color honey;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;

    canvas.drawCircle(center, r * 0.92, Paint()..color = accent.withValues(alpha: 0.14));
    canvas.drawCircle(
      center,
      r * 0.78,
      Paint()
        ..color = primary.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Chòm sao điểm nhấn theo seed từng cung
    const starCount = 5;
    final points = <Offset>[];
    for (int i = 0; i < starCount; i++) {
      final angle = ((seed % 360) + i * (360 / starCount)) * math.pi / 180;
      final dist = r * (0.72 + ((i + seed) % 3) * 0.08);
      points.add(Offset(center.dx + math.cos(angle) * dist, center.dy + math.sin(angle) * dist));
    }
    final linePaint = Paint()
      ..color = honey.withValues(alpha: 0.45)
      ..strokeWidth = 1.2;
    for (int i = 0; i < points.length - 1; i++) {
      canvas.drawLine(points[i], points[i + 1], linePaint);
    }
    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], i.isEven ? 3.2 : 2.3, Paint()..color = i.isEven ? honey : accent);
    }
  }

  @override
  bool shouldRepaint(covariant _ZodiacOrbitPainter old) =>
      old.primary != primary || old.accent != accent || old.seed != seed;
}
