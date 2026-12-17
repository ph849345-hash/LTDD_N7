import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class _SimDevicePreset {
  const _SimDevicePreset({
    required this.label,
    required this.size,
    required this.screenRadius,
    required this.topPadding,
    required this.bottomPadding,
    required this.dynamicIsland,
  });

  final String label;
  final Size size;
  final double screenRadius;
  final double topPadding;
  final double bottomPadding;
  final bool dynamicIsland;
}

const List<_SimDevicePreset> _simPresets = [
  _SimDevicePreset(
    label: 'Pixel 8',
    size: Size(412, 915),
    screenRadius: 34,
    topPadding: 32,
    bottomPadding: 20,
    dynamicIsland: false,
  ),
  _SimDevicePreset(
    label: 'iPhone 15',
    size: Size(393, 852),
    screenRadius: 42,
    topPadding: 44,
    bottomPadding: 24,
    dynamicIsland: true,
  ),
  _SimDevicePreset(
    label: '360×800',
    size: Size(360, 800),
    screenRadius: 26,
    topPadding: 28,
    bottomPadding: 16,
    dynamicIsland: false,
  ),
];

/// Bọc ứng dụng trong khung giả lập điện thoại nhẹ trên Web/Desktop (VS Code)
/// để hiển thị giống màn hình máy ảo Android/iOS mà không cần mở Android Studio.
class PhoneSimulatorShell extends StatefulWidget {
  const PhoneSimulatorShell({
    super.key,
    required this.child,
    this.apiConnected = false,
    this.forceEnable,
  });

  final Widget child;
  final bool apiConnected;
  final bool? forceEnable;

  static const bool _envPhonePreview = bool.fromEnvironment('PHONE_PREVIEW');

  @override
  State<PhoneSimulatorShell> createState() => _PhoneSimulatorShellState();
}

class _PhoneSimulatorShellState extends State<PhoneSimulatorShell> {
  final GlobalKey _appContentKey = GlobalKey();
  int _presetIndex = 0;
  bool _frameEnabled = true;

  bool _shouldUseSimulator(BoxConstraints constraints) {
    if (widget.forceEnable != null) {
      return widget.forceEnable!;
    }
    final isWideViewport = constraints.maxWidth >= 600 && constraints.maxHeight >= 520;
    return (kIsWeb || PhoneSimulatorShell._envPhonePreview) && isWideViewport;
  }

  @override
  Widget build(BuildContext context) {
    final outerMq = MediaQuery.of(context);
    final preset = _simPresets[_presetIndex];

    return LayoutBuilder(
      builder: (context, constraints) {
        final useSim = _shouldUseSimulator(constraints);
        final showFrame = useSim && _frameEnabled;

        final effectiveMq = showFrame
            ? outerMq.copyWith(
                size: preset.size,
                padding: EdgeInsets.only(
                  top: preset.topPadding,
                  bottom: preset.bottomPadding,
                ),
                viewPadding: EdgeInsets.only(
                  top: preset.topPadding,
                  bottom: preset.bottomPadding,
                ),
                viewInsets: EdgeInsets.zero,
              )
            : outerMq;

        // Giữ nguyên MediaQuery + GlobalKey xuyên suốt các chế độ để không bao giờ
        // huỷ InheritedElement còn dependent khi chuyển Toàn màn hình / đổi kích thước.
        final stableAppChild = MediaQuery(
          key: _appContentKey,
          data: effectiveMq,
          child: widget.child,
        );

        if (!useSim) {
          return stableAppChild;
        }

        if (!_frameEnabled) {
          return Stack(
            children: [
              Positioned.fill(child: stableAppChild),
              Positioned(
                right: 14,
                bottom: 14,
                child: SafeArea(
                  child: Material(
                    color: const Color(0xFF15201B),
                    elevation: 6,
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => setState(() => _frameEnabled = true),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        child: Text(
                          'Bật khung điện thoại',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final isDarkApp = Theme.of(context).brightness == Brightness.dark;
        final statusFg = isDarkApp ? Colors.white : const Color(0xFF16201B);
        final now = TimeOfDay.now();
        final clockLabel =
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

        return Material(
          color: const Color(0xFF0E1512),
          child: SafeArea(
            child: Column(
              children: [
                _SimulatorToolbar(
                  presets: _simPresets,
                  selectedIndex: _presetIndex,
                  apiConnected: widget.apiConnected,
                  onSelectPreset: (i) => setState(() => _presetIndex = i),
                  onToggleFullScreen: () => setState(() => _frameEnabled = false),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: _PhoneHardwareBezel(
                          radius: preset.screenRadius + 10,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(preset.screenRadius),
                            child: SizedBox(
                              width: preset.size.width,
                              height: preset.size.height,
                              child: Stack(
                                children: [
                                  Positioned.fill(child: stableAppChild),
                                  Positioned(
                                    top: 0,
                                    left: 0,
                                    right: 0,
                                    height: preset.topPadding,
                                    child: IgnorePointer(
                                      child: _StatusBarOverlay(
                                        clockLabel: clockLabel,
                                        foreground: statusFg,
                                        dynamicIsland: preset.dynamicIsland,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 6,
                                    child: IgnorePointer(
                                      child: Center(
                                        child: Container(
                                          width: 112,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            color: statusFg.withValues(alpha: 0.28),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SimulatorToolbar extends StatelessWidget {
  const _SimulatorToolbar({
    required this.presets,
    required this.selectedIndex,
    required this.apiConnected,
    required this.onSelectPreset,
    required this.onToggleFullScreen,
  });

  final List<_SimDevicePreset> presets;
  final int selectedIndex;
  final bool apiConnected;
  final ValueChanged<int> onSelectPreset;
  final VoidCallback onToggleFullScreen;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: apiConnected ? const Color(0xFF173D2D) : const Color(0xFF3A2D16),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: apiConnected ? const Color(0xFF2D7A58) : const Color(0xFF8C6626),
              ),
            ),
            child: Text(
              apiConnected ? 'SmartCook • API CONNECTED' : 'SmartCook • DEMO MODE',
              style: TextStyle(
                color: apiConnected ? const Color(0xFF8EE0B6) : const Color(0xFFF3C87B),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (var i = 0; i < presets.length; i++)
            ChoiceChip(
              label: Text(presets[i].label),
              selected: i == selectedIndex,
              onSelected: (_) => onSelectPreset(i),
              visualDensity: VisualDensity.compact,
              selectedColor: const Color(0xFF235C44),
              backgroundColor: const Color(0xFF1B2420),
              side: BorderSide(
                color: i == selectedIndex ? const Color(0xFF53B489) : const Color(0xFF2C3832),
              ),
              labelStyle: TextStyle(
                color: i == selectedIndex ? Colors.white : const Color(0xFFB5C2BC),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ActionChip(
            label: const Text('Toàn màn hình'),
            onPressed: onToggleFullScreen,
            visualDensity: VisualDensity.compact,
            backgroundColor: const Color(0xFF1B2420),
            side: const BorderSide(color: Color(0xFF2C3832)),
            labelStyle: const TextStyle(
              color: Color(0xFFB5C2BC),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneHardwareBezel extends StatelessWidget {
  const _PhoneHardwareBezel({required this.radius, required this.child});

  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2221),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: const Color(0xFF3E4744), width: 2.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 36,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _StatusBarOverlay extends StatelessWidget {
  const _StatusBarOverlay({
    required this.clockLabel,
    required this.foreground,
    required this.dynamicIsland,
  });

  final String clockLabel;
  final Color foreground;
  final bool dynamicIsland;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                clockLabel,
                style: TextStyle(
                  color: foreground,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '5G',
                    style: TextStyle(
                      color: foreground.withValues(alpha: 0.85),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 20,
                    height: 10,
                    padding: const EdgeInsets.all(1.5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: foreground.withValues(alpha: 0.8), width: 1.1),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: foreground,
                        borderRadius: BorderRadius.circular(1.2),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (dynamicIsland)
            Container(
              width: 96,
              height: 22,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(999),
              ),
            )
          else
            Container(
              width: 12,
              height: 12,
              decoration: const BoxDecoration(
                color: Color(0xFF121414),
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}
