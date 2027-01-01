import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';
import 'liquid_glass.dart';
import 'sc_icon.dart';

/// Banner thông báo số thay đổi ngoại tuyến đang chờ đồng bộ lên SQL Server
/// cùng nút "Đồng bộ ngay" để người dùng chủ động đẩy dữ liệu khi có mạng.
class OfflineSyncBanner extends StatefulWidget {
  const OfflineSyncBanner({super.key, required this.state});
  final AppState state;

  @override
  State<OfflineSyncBanner> createState() => _OfflineSyncBannerState();
}

class _OfflineSyncBannerState extends State<OfflineSyncBanner> {
  bool _syncing = false;

  Future<void> _triggerSync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final applied = await widget.state.syncPendingOfflineOperations();
    if (!mounted) return;
    setState(() => _syncing = false);
    final remaining = widget.state.pendingOfflineOpsCount;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          remaining == 0
              ? 'Đã đồng bộ xong $applied thay đổi lên máy chủ!'
              : 'Đã đồng bộ $applied mục, còn $remaining thay đổi chờ kết nối máy chủ.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.state.pendingOfflineOpsCount;
    if (count <= 0) return const SizedBox.shrink();

    final c = context.scColors;
    final t = context.scText;
    final canSyncNow = widget.state.api.isConfigured && widget.state.isLoggedIn;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: LiquidGlassBox(
        key: const ValueKey('offline-sync-banner'),
        level: LiquidGlassLevel.subtle,
        useBackdropFilter: false,
        borderRadius: BorderRadius.circular(14),
        borderColor: c.warning.withValues(alpha: 0.45),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          children: [
            SmartCookSvgIcon('refresh', size: 15, color: c.warning),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Còn $count thay đổi ngoại tuyến chờ đồng bộ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.caption.copyWith(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (canSyncNow)
              TextButton(
                key: const ValueKey('offline-sync-now-btn'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                ),
                onPressed: _syncing ? null : _triggerSync,
                child: Text(
                  _syncing ? 'Đang đồng bộ...' : 'Đồng bộ ngay',
                  style: t.caption.copyWith(
                    color: c.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
