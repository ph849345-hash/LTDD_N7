import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Hành vi cuộn toàn ứng dụng SmartCook: hỗ trợ vuốt chạm, kéo chuột, trackpad và bút stylus.
class SmartCookScrollBehavior extends MaterialScrollBehavior {
  const SmartCookScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.unknown,
      };
}

/// Hành vi cuộn ngang ẩn thanh scrollbar dày nhưng giữ nguyên toàn bộ thao tác vuốt / kéo / lăn chuột.
class SmartCookHorizontalScrollBehavior extends SmartCookScrollBehavior {
  const SmartCookHorizontalScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

/// Thanh danh mục / bộ lọc / tab cuộn ngang chuẩn cho cả mobile, tablet và desktop/web:
/// - Giữ vị trí cuộn ổn định khi rebuild (không tự nhảy về đầu).
/// - Hỗ trợ vuốt cảm ứng, kéo chuột, trackpad và cuộn ngang bằng bánh xe chuột.
/// - Tự căn giữa nhẹ nhàng mục đang chọn nếu mục đó nằm sát mép hoặc khuất một phần.
class SmartCookHorizontalStrip extends StatefulWidget {
  const SmartCookHorizontalStrip({
    super.key,
    required int itemCount,
    required this.itemBuilder,
    this.height,
    this.padding = EdgeInsets.zero,
    this.spacing = 8,
    this.selectedIndex,
    this.autoCenterSelected = true,
    this.controller,
    this.clipBehavior = Clip.hardEdge,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  })  : _children = null,
        _itemCount = itemCount;

  const SmartCookHorizontalStrip.children({
    super.key,
    required List<Widget> children,
    this.height,
    this.padding = EdgeInsets.zero,
    this.spacing = 8,
    this.selectedIndex,
    this.autoCenterSelected = true,
    this.controller,
    this.clipBehavior = Clip.hardEdge,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  })  : _children = children,
        _itemCount = null,
        itemBuilder = _unusedBuilder;

  static Widget _unusedBuilder(BuildContext _, int __) => const SizedBox.shrink();

  final int? _itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final List<Widget>? _children;
  int get itemCount => _children?.length ?? (_itemCount ?? 0);
  final double? height;
  final EdgeInsetsGeometry padding;
  final double spacing;
  final int? selectedIndex;
  final bool autoCenterSelected;
  final ScrollController? controller;
  final Clip clipBehavior;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  State<SmartCookHorizontalStrip> createState() => _SmartCookHorizontalStripState();
}

class _SmartCookHorizontalStripState extends State<SmartCookHorizontalStrip> {
  ScrollController? _ownedController;
  final Map<int, GlobalKey> _itemKeys = <int, GlobalKey>{};

  ScrollController get _ctrl => widget.controller ?? (_ownedController ??= ScrollController());

  @override
  void initState() {
    super.initState();
    // Chỉ căn giữa nhẹ khi người dùng đổi mục hoặc mục chọn ban đầu > 0 bị khuất mép
    if (widget.selectedIndex != null && widget.selectedIndex! > 0) {
      _scheduleEnsureVisible(widget.selectedIndex!);
    }
  }

  @override
  void didUpdateWidget(covariant SmartCookHorizontalStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      if (oldWidget.controller == null && widget.controller != null) {
        _ownedController?.dispose();
        _ownedController = null;
      }
    }
    if (widget.autoCenterSelected &&
        widget.selectedIndex != null &&
        widget.selectedIndex != oldWidget.selectedIndex) {
      _scheduleEnsureVisible(widget.selectedIndex!);
    }
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  GlobalKey _keyForIndex(int index) {
    return _itemKeys.putIfAbsent(index, () => GlobalKey());
  }

  Widget _buildIndexedItem(BuildContext context, int index) {
    final child = widget._children != null
        ? widget._children![index]
        : widget.itemBuilder(context, index);
    return KeyedSubtree(
      key: _keyForIndex(index),
      child: child,
    );
  }

  void _scheduleEnsureVisible(int index) {
    if (!widget.autoCenterSelected || index < 0 || index >= widget.itemCount) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_ctrl.hasClients || !_ctrl.position.hasContentDimensions) return;
      final itemCtx = _itemKeys[index]?.currentContext;
      if (itemCtx == null || !itemCtx.mounted) return;
      final itemRender = itemCtx.findRenderObject();
      final listRender = context.findRenderObject();
      if (itemRender is! RenderBox || listRender is! RenderBox) return;
      final itemTopLeft = itemRender.localToGlobal(Offset.zero, ancestor: listRender);
      final itemLeft = itemTopLeft.dx;
      final itemRight = itemLeft + itemRender.size.width;
      final listWidth = listRender.size.width;
      if (listWidth <= 0) return;
      // Chỉ cuộn nhẹ theo trục ngang nội bộ khi mục chọn bị khuất mép trái/phải,
      // không bao giờ chạm tới Scrollable dọc bên ngoài (như NestedScrollView).
      if (itemLeft < 0 || itemRight > listWidth) {
        final itemCenter = itemLeft + itemRender.size.width / 2;
        final delta = itemCenter - listWidth / 2;
        final target = (_ctrl.offset + delta)
            .clamp(_ctrl.position.minScrollExtent, _ctrl.position.maxScrollExtent);
        if ((target - _ctrl.offset).abs() > 1.0) {
          _ctrl.animateTo(
            target,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        }
      }
    });
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (!_ctrl.hasClients) return;
    final pos = _ctrl.position;
    if (!pos.hasContentDimensions || pos.maxScrollExtent <= 0) return;

    final rawDelta = event.scrollDelta.dx.abs() >= event.scrollDelta.dy.abs()
        ? event.scrollDelta.dx
        : event.scrollDelta.dy;
    if (rawDelta == 0) return;

    final nextOffset = (pos.pixels + rawDelta).clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if ((nextOffset - pos.pixels).abs() > 0.5) {
      GestureBinding.instance.pointerSignalResolver.register(event, (PointerSignalEvent _) {
        if (_ctrl.hasClients) {
          _ctrl.jumpTo(nextOffset);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const physics = AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics());

    final Widget scrollable;
    if (widget.height != null) {
      scrollable = SizedBox(
        height: widget.height,
        child: ListView.separated(
          controller: _ctrl,
          primary: false,
          scrollDirection: Axis.horizontal,
          dragStartBehavior: DragStartBehavior.down,
          physics: physics,
          padding: widget.padding,
          clipBehavior: widget.clipBehavior,
          itemCount: widget.itemCount,
          separatorBuilder: (_, __) => SizedBox(width: widget.spacing),
          itemBuilder: _buildIndexedItem,
        ),
      );
    } else {
      scrollable = SingleChildScrollView(
        controller: _ctrl,
        primary: false,
        scrollDirection: Axis.horizontal,
        dragStartBehavior: DragStartBehavior.down,
        physics: physics,
        padding: widget.padding,
        clipBehavior: widget.clipBehavior,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: widget.crossAxisAlignment,
          children: [
            for (int i = 0; i < widget.itemCount; i++) ...[
              if (i > 0) SizedBox(width: widget.spacing),
              _buildIndexedItem(context, i),
            ],
          ],
        ),
      );
    }

    return ScrollConfiguration(
      behavior: const SmartCookHorizontalScrollBehavior(),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerSignal: _handlePointerSignal,
        child: scrollable,
      ),
    );
  }
}
