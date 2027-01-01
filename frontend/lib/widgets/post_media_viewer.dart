import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'common.dart';
import 'double_tap_heart_image.dart';
import 'sc_icon.dart';

/// Mở trình xem ảnh gốc toàn màn hình, hỗ trợ phóng to/thu nhỏ và vuốt giữa nhiều ảnh.
Future<void> showSmartCookImageViewer(
  BuildContext context, {
  List<String> imagePaths = const [],
  List<Uint8List> memoryImages = const [],
  int initialIndex = 0,
  String? title,
}) {
  if (imagePaths.isEmpty && memoryImages.isEmpty) {
    return Future.value();
  }
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => SmartCookFullScreenImageViewer(
        imagePaths: imagePaths,
        memoryImages: memoryImages,
        initialIndex: initialIndex,
        title: title,
      ),
    ),
  );
}

/// Bố cục lưới ảnh kiểu Facebook cho 1, 2, 3, 4+ ảnh.
/// Chạm đơn vào ảnh sẽ mở xem ảnh; nháy đúp sẽ thả tim (khi được bật).
class SmartCookPostMediaGrid extends StatelessWidget {
  const SmartCookPostMediaGrid({
    super.key,
    required this.imagePaths,
    required this.onTapImage,
    this.editable = false,
    this.onRemoveImage,
    this.onAddMore,
    this.onDoubleTapHeart,
    this.fallbackTitle = 'Thành phẩm từ căn bếp',
  });

  final List<String> imagePaths;
  final void Function(int index) onTapImage;
  final bool editable;
  final void Function(int index)? onRemoveImage;
  final VoidCallback? onAddMore;
  final VoidCallback? onDoubleTapHeart;
  final String fallbackTitle;

  Widget _buildTile(int index, {double? height, Widget? overlay}) {
    final path = imagePaths[index];
    final imageWidget = Stack(
      fit: height == null ? StackFit.expand : StackFit.loose,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SmartCookFoodImage(
            imagePath: path,
            title: fallbackTitle,
            width: double.infinity,
            height: height ?? double.infinity,
            borderRadius: 8,
            fit: BoxFit.cover,
          ),
        ),
        if (overlay != null) overlay,
      ],
    );
    return Stack(
      fit: height == null ? StackFit.expand : StackFit.loose,
      children: [
        DoubleTapHeartImage(
          onTap: () => onTapImage(index),
          onDoubleTapHeart: onDoubleTapHeart ?? () {},
          enabled: !editable && onDoubleTapHeart != null,
          borderRadius: BorderRadius.circular(8),
          child: imageWidget,
        ),
        if (editable && onRemoveImage != null)
          Positioned(
            top: 8,
            right: 8,
            child: InkWell(
              onTap: () => onRemoveImage!(index),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: SmartCookSvgIcon('close', size: 15, color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (imagePaths.isEmpty) return const SizedBox.shrink();

    Widget grid;
    final count = imagePaths.length;

    if (count == 1) {
      grid = ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 340, minHeight: 180),
        child: Stack(
          children: [
            DoubleTapHeartImage(
              onTap: () => onTapImage(0),
              onDoubleTapHeart: onDoubleTapHeart ?? () {},
              enabled: !editable && onDoubleTapHeart != null,
              borderRadius: BorderRadius.circular(10),
              child: SmartCookFoodImage(
                imagePath: imagePaths[0],
                title: fallbackTitle,
                width: double.infinity,
                height: 240,
                borderRadius: 10,
                fit: BoxFit.cover,
              ),
            ),
            if (editable && onRemoveImage != null)
              Positioned(
                top: 8,
                right: 8,
                child: InkWell(
                  onTap: () => onRemoveImage!(0),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: SmartCookSvgIcon('close', size: 15, color: Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    } else if (count == 2) {
      grid = SizedBox(
        height: 200,
        child: Row(
          children: [
            Expanded(child: _buildTile(0)),
            const SizedBox(width: 4),
            Expanded(child: _buildTile(1)),
          ],
        ),
      );
    } else if (count == 3) {
      grid = SizedBox(
        height: 240,
        child: Row(
          children: [
            Expanded(flex: 3, child: _buildTile(0)),
            const SizedBox(width: 4),
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  Expanded(child: _buildTile(1)),
                  const SizedBox(height: 4),
                  Expanded(child: _buildTile(2)),
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      final extra = count - 4;
      grid = Column(
        children: [
          SizedBox(
            height: 135,
            child: Row(
              children: [
                Expanded(child: _buildTile(0)),
                const SizedBox(width: 4),
                Expanded(child: _buildTile(1)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 135,
            child: Row(
              children: [
                Expanded(child: _buildTile(2)),
                const SizedBox(width: 4),
                Expanded(
                  child: _buildTile(
                    3,
                    overlay: extra > 0
                        ? Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.52),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Text(
                                '+$extra',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (!editable || onAddMore == null) return grid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        grid,
        const SizedBox(height: 8),
        InkWell(
          onTap: onAddMore,
          borderRadius: BorderRadius.circular(8),
          child: Builder(builder: (context) {
            final c = context.scColors;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.surfaceSecondary.withValues(alpha: context.scGlass.enabled ? 0.65 : 1.0),
                borderRadius: BorderRadius.circular(8),
                border: context.scGlass.enabled ? Border.all(color: c.divider.withValues(alpha: 0.6)) : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SmartCookSvgIcon('plus', size: 16, color: c.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Thêm ảnh',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }
}

/// Trình xem ảnh gốc toàn màn hình, hỗ trợ phóng to/thu nhỏ và vuốt xem nhiều ảnh.
class SmartCookFullScreenImageViewer extends StatefulWidget {
  const SmartCookFullScreenImageViewer({
    super.key,
    this.imagePaths = const [],
    this.memoryImages = const [],
    this.initialIndex = 0,
    this.title,
  });

  final List<String> imagePaths;
  final List<Uint8List> memoryImages;
  final int initialIndex;
  final String? title;

  @override
  State<SmartCookFullScreenImageViewer> createState() =>
      _SmartCookFullScreenImageViewerState();
}

class _SmartCookFullScreenImageViewerState
    extends State<SmartCookFullScreenImageViewer> {
  late final PageController _pageController;
  late int _currentIndex;

  int get _itemCount => widget.memoryImages.isNotEmpty
      ? widget.memoryImages.length
      : widget.imagePaths.length;

  @override
  void initState() {
    super.initState();
    final maxIdx = (_itemCount - 1).clamp(0, 1000);
    _currentIndex = widget.initialIndex.clamp(0, maxIdx);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: _itemCount,
              onPageChanged: (idx) => setState(() => _currentIndex = idx),
              itemBuilder: (_, idx) {
                final child = widget.memoryImages.isNotEmpty
                    ? Image.memory(
                        widget.memoryImages[idx],
                        fit: BoxFit.contain,
                      )
                    : SmartCookFoodImage(
                        imagePath: widget.imagePaths[idx],
                        title: widget.title ?? 'Ảnh gốc SmartCook',
                        borderRadius: 0,
                        fit: BoxFit.contain,
                      );
                return Center(
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: child,
                  ),
                );
              },
            ),
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  if (widget.title != null)
                    Expanded(
                      child: Text(
                        widget.title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  if (_itemCount > 1)
                    Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '${_currentIndex + 1}/$_itemCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  InkWell(
                    key: const ValueKey('fullscreen-viewer-close-btn'),
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: SmartCookSvgIcon('close', size: 18, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
