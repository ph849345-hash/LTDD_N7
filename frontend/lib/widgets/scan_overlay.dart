import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'common.dart';
import 'liquid_glass.dart';
import 'sc_icon.dart';

enum SmartCookScanMode { receipt, fridge, barcode }

/// Khung hoạt ảnh quét tương tác (Laser Scanline + Viewfinder + OCR Highlight + 4-step Pipeline)
/// cho Quét hóa đơn, Quét tủ lạnh AI và Quét mã vạch, thay thế vòng xoay loading đơn điệu.
class SmartCookScanOverlay extends StatefulWidget {
  const SmartCookScanOverlay({
    super.key,
    required this.mode,
    this.imageBytes,
    this.barcodeHint,
    this.compact = false,
  });

  final SmartCookScanMode mode;
  final Uint8List? imageBytes;
  final String? barcodeHint;
  final bool compact;

  @override
  State<SmartCookScanOverlay> createState() => _SmartCookScanOverlayState();
}

class _SmartCookScanOverlayState extends State<SmartCookScanOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _stageTimer;
  int _stageIndex = 0;

  List<String> get _stages => switch (widget.mode) {
        SmartCookScanMode.receipt => const [
            'Chuẩn hóa ánh sáng & làm nét hóa đơn',
            'AI Vision đang quét từng dòng chữ & giá (OCR)',
            'Tách định lượng, đơn vị & phân loại thực phẩm',
            'Ước tính hạn sử dụng & đồng bộ Tủ lạnh',
          ],
        SmartCookScanMode.fridge => const [
            'Phân tích ánh sáng & các ngăn trong tủ lạnh',
            'Nhận diện thực phẩm tươi, sắp hỏng & cần bỏ',
            'Đối chiếu bảng dinh dưỡng chuẩn USDA',
            'Sắp xếp gợi ý ưu tiên nấu trước',
          ],
        SmartCookScanMode.barcode => const [
            'Canh chuẩn vùng mã vạch EAN-13 / UPC',
            'Giải mã chuỗi số & kiểm tra GS1 checksum',
            'Tra cứu danh mục SmartCook & OpenFoodFacts',
            'Nạp thông tin dinh dưỡng & hạn sử dụng',
          ],
      };

  String get _title => switch (widget.mode) {
        SmartCookScanMode.receipt => 'Đang phân tích hóa đơn bằng AI Vision',
        SmartCookScanMode.fridge => 'Đang quét nguyên liệu tủ lạnh AI',
        SmartCookScanMode.barcode => 'Đang quét & tra cứu mã vạch sản phẩm',
      };

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _stageTimer = Timer.periodic(const Duration(milliseconds: 950), (_) {
      if (!mounted) return;
      if (_stageIndex < _stages.length - 1) {
        setState(() => _stageIndex++);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = context.scMotion.enabled;
    if (motion && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!motion && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0.45;
    }
  }

  @override
  void dispose() {
    _stageTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final stages = _stages;
    final viewportHeight = widget.compact ? 176.0 : 230.0;

    return LiquidGlassBox(
      level: LiquidGlassLevel.modal,
      borderRadius: BorderRadius.circular(24),
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (_, __) {
                  final pulse = 0.72 + 0.28 * math.sin(_controller.value * math.pi * 2);
                  return Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: c.primary.withValues(alpha: 0.16 * pulse),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.primary.withValues(alpha: 0.45)),
                    ),
                    child: Center(
                      child: SmartCookSvgIcon(
                        widget.mode == SmartCookScanMode.barcode ? 'scan' : 'ai',
                        size: 19,
                        color: c.primary,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_title, style: t.label.copyWith(fontSize: 14)),
                    Text(
                      stages[_stageIndex],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              ScTag(
                '${_stageIndex + 1}/${stages.length}',
                color: c.primarySoft,
                textColor: c.primary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: viewportHeight,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.imageBytes != null && widget.imageBytes!.isNotEmpty)
                    Image.memory(
                      widget.imageBytes!,
                      fit: BoxFit.cover,
                      cacheWidth: 960,
                      gaplessPlayback: true,
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            c.primaryDeep.withValues(alpha: 0.85),
                            c.surfaceSecondary,
                          ],
                        ),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SmartCookSvgIcon(
                              widget.mode == SmartCookScanMode.receipt
                                  ? 'receipt'
                                  : (widget.mode == SmartCookScanMode.barcode ? 'scan' : 'camera'),
                              size: 42,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                            if (widget.barcodeHint != null && widget.barcodeHint!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                widget.barcodeHint!,
                                style: t.h3.copyWith(
                                  color: Colors.white,
                                  letterSpacing: 2.2,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  Container(
                    color: Colors.black.withValues(alpha: widget.imageBytes != null ? 0.24 : 0.14),
                  ),
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (_, __) {
                      return CustomPaint(
                        painter: _ScanLaserPainter(
                          progress: _controller.value,
                          accent: c.primary,
                          highlight: c.honey,
                          mode: widget.mode,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Column(
            children: List.generate(stages.length, (i) {
              final done = i < _stageIndex;
              final active = i == _stageIndex;
              return Padding(
                padding: EdgeInsets.only(bottom: i == stages.length - 1 ? 0 : 6),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done
                            ? c.success
                            : (active ? c.primary : c.surfaceSecondary),
                      ),
                      child: Center(
                        child: done
                            ? const Icon(Icons.check_rounded, size: 12, color: Colors.white)
                            : Container(
                                width: active ? 6 : 4,
                                height: active ? 6 : 4,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: active
                                      ? Colors.white
                                      : c.textSecondary.withValues(alpha: 0.7),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        stages[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(
                          color: active
                              ? c.textPrimary
                              : (done ? c.success : c.textSecondary.withValues(alpha: 0.78)),
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _ScanLaserPainter extends CustomPainter {
  _ScanLaserPainter({
    required this.progress,
    required this.accent,
    required this.highlight,
    required this.mode,
  });

  final double progress;
  final Color accent;
  final Color highlight;
  final SmartCookScanMode mode;

  @override
  void paint(Canvas canvas, Size size) {
    final pingPong = progress <= 0.5 ? progress * 2.0 : (1.0 - progress) * 2.0;
    final eased = Curves.easeInOutSine.transform(pingPong);
    final scanY = 18.0 + (size.height - 36.0) * eased;

    // 1. Subtly rendered OCR / detection bounding boxes pulsing near beam
    final boxPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final fillPaint = Paint()..style = PaintingStyle.fill;

    final rows = mode == SmartCookScanMode.barcode ? 1 : 4;
    for (int i = 0; i < rows; i++) {
      final rowY = mode == SmartCookScanMode.barcode
          ? size.height * 0.34
          : size.height * (0.18 + i * 0.18);
      final rowH = mode == SmartCookScanMode.barcode ? size.height * 0.32 : 20.0;
      final rowX = mode == SmartCookScanMode.barcode
          ? size.width * 0.16
          : size.width * (0.10 + (i % 2) * 0.05);
      final rowW = mode == SmartCookScanMode.barcode
          ? size.width * 0.68
          : size.width * (0.72 - (i % 2) * 0.12);
      final dist = (scanY - (rowY + rowH * 0.5)).abs();
      final proximity = (1.0 - (dist / 64.0)).clamp(0.0, 1.0);
      if (proximity > 0.08) {
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(rowX, rowY, rowW, rowH),
          const Radius.circular(6),
        );
        fillPaint.color = highlight.withValues(alpha: 0.16 * proximity);
        boxPaint.color = highlight.withValues(alpha: 0.78 * proximity);
        canvas.drawRRect(rect, fillPaint);
        canvas.drawRRect(rect, boxPaint);
      }
    }

    // 2. Trailing laser gradient beam
    final beamRect = Rect.fromLTWH(0, math.max(0, scanY - 38), size.width, 40);
    final beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accent.withValues(alpha: 0.0),
          accent.withValues(alpha: 0.28),
          highlight.withValues(alpha: 0.45),
        ],
      ).createShader(beamRect);
    canvas.drawRect(beamRect, beamPaint);

    // 3. Crisp glowing horizontal laser line
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..strokeWidth = 2.4
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
    canvas.drawLine(Offset(14, scanY), Offset(size.width - 14, scanY), linePaint);

    // 4. Corner viewfinder reticle brackets
    const inset = 12.0;
    const arm = 22.0;
    final bracketPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    void drawCorner(Offset origin, double dx, double dy) {
      final path = Path()
        ..moveTo(origin.dx + dx, origin.dy)
        ..lineTo(origin.dx, origin.dy)
        ..lineTo(origin.dx, origin.dy + dy);
      canvas.drawPath(path, bracketPaint);
    }

    drawCorner(const Offset(inset, inset), arm, arm);
    drawCorner(Offset(size.width - inset, inset), -arm, arm);
    drawCorner(Offset(inset, size.height - inset), arm, -arm);
    drawCorner(Offset(size.width - inset, size.height - inset), -arm, -arm);
  }

  @override
  bool shouldRepaint(covariant _ScanLaserPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.mode != mode;
}

/// Hiệu ứng xuất hiện mượt lần lượt cho từng dòng món sau khi quét xong.
class AnimatedScanResultTile extends StatelessWidget {
  const AnimatedScanResultTile({
    super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!context.scMotion.enabled) return child;
    final delayMs = (index * 55).clamp(0, 380);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (_, v, inner) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, (1.0 - v) * 14.0),
          child: inner,
        ),
      ),
      child: child,
    );
  }
}
