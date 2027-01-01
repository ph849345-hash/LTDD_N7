import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../screens/step_cooking_screen.dart';
import '../state/app_state.dart';
import 'liquid_glass.dart';
import 'sc_icon.dart';

/// Thanh Mini Timer nổi toàn app (trên thanh điều hướng) giúp theo dõi bộ đếm nấu ăn
/// kể cả khi người dùng chuyển sang Tủ lạnh, Thực đơn, Công thức hoặc Trợ lý AI.
class FloatingCookingTimerBar extends StatelessWidget {
  const FloatingCookingTimerBar({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: state.cookingTimersTick,
      builder: (context, _, __) {
        final timers = state.cookingTimers;
        if (timers.isEmpty) return const SizedBox.shrink();

        final primary = timers.firstWhere(
          (t) => t.isRunning,
          orElse: () => timers.first,
        );
        final extraCount = timers.length - 1;
        final c = context.scColors;
        final t = context.scText;
        final isDone = primary.remainingSeconds <= 0;

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: LiquidGlassBox(
            key: const ValueKey('floating-cooking-timer-bar'),
            level: LiquidGlassLevel.premium,
            useBackdropFilter: false,
            borderRadius: BorderRadius.circular(18),
            borderColor: (isDone ? c.success : c.primary).withValues(alpha: 0.45),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            onTap: primary.recipe == null
                ? null
                : () {
                    Navigator.push(
                      context,
                      smartCookPageRoute(
                        context,
                        StepCookingScreen(
                          recipe: primary.recipe!,
                          state: state,
                        ),
                      ),
                    );
                  },
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: (isDone ? c.success : c.primary).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: SmartCookSvgIcon(
                    isDone ? 'check' : 'timer',
                    size: 17,
                    color: isDone ? c.success : c.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        extraCount > 0
                            ? '${primary.label} (+$extraCount bộ đếm)'
                            : primary.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.label.copyWith(fontSize: 12.5),
                      ),
                      Text(
                        primary.recipe?.name ?? (isDone ? 'Đã xong giờ nấu!' : 'Đang đếm ngược...'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDone ? c.success : c.primaryDeep,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isDone ? 'XONG!' : primary.formattedClock,
                    style: t.caption.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: const ValueKey('floating-timer-toggle-btn'),
                  tooltip: primary.isRunning ? 'Tạm dừng' : 'Tiếp tục',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  onPressed: () => state.pauseOrResumeCookingTimer(primary.id),
                  icon: SmartCookSvgIcon(
                    primary.isRunning ? 'pause' : 'play',
                    size: 16,
                    color: c.primary,
                  ),
                ),
                IconButton(
                  key: const ValueKey('floating-timer-close-btn'),
                  tooltip: 'Đóng hẹn giờ',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                  padding: EdgeInsets.zero,
                  onPressed: () => state.removeCookingTimer(primary.id),
                  icon: SmartCookSvgIcon('close', size: 15, color: c.textSecondary),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
