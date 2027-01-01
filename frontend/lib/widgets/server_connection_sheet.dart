import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'liquid_glass.dart';
import 'sc_icon.dart';

/// Hộp thoại cấu hình địa chỉ máy chủ Backend (ngrok / Wi-Fi LAN / USB 127.0.0.1)
/// ngay trong ứng dụng khi đang chạy, không cần build lại APK.
class ServerConnectionSheet extends StatefulWidget {
  const ServerConnectionSheet({super.key, required this.state});
  final AppState state;

  static Future<bool?> show(BuildContext context, {required AppState state}) {
    return SmartCookBottomSheet.show<bool>(
      context: context,
      builder: (_) => ServerConnectionSheet(state: state),
    );
  }

  @override
  State<ServerConnectionSheet> createState() => _ServerConnectionSheetState();
}

class _ServerConnectionSheetState extends State<ServerConnectionSheet> {
  late final TextEditingController _urlCtrl;
  bool _checking = false;
  bool? _lastOk;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.state.serverUrl);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _connectAndSave([String? overrideUrl]) async {
    if (_checking) return;
    if (overrideUrl != null) {
      _urlCtrl.text = overrideUrl;
    }
    final raw = _urlCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _lastOk = false;
        _statusMsg = 'Nhập URL ngrok (VD: https://ten-cua-ban.ngrok-free.app) hoặc IP máy tính.';
      });
      return;
    }

    setState(() {
      _checking = true;
      _statusMsg = null;
      _lastOk = null;
    });

    final res = await widget.state.configureServerUrl(raw);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _lastOk = res.ok;
      _statusMsg = res.message;
      if (res.ok && res.url.isNotEmpty) {
        _urlCtrl.text = res.url;
      }
    });

    if (res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.state.isLoggedIn
                ? 'Đã kết nối ${res.url} và đồng bộ dữ liệu!'
                : 'Đã kết nối máy chủ ${res.url}! Hãy đăng nhập tài khoản để đồng bộ.',
          ),
        ),
      );
    }
  }

  Future<void> _switchToDemo() async {
    if (_checking) return;
    setState(() => _checking = true);
    await widget.state.configureServerUrl('', verifyHealth: false);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _urlCtrl.clear();
      _lastOk = true;
      _statusMsg = 'Đã chuyển về Chế độ Demo / Ngoại tuyến.';
    });
    Navigator.pop(context, false);
  }

  String _labelRecentUrl(String url) {
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? url;
    if (host.toLowerCase().contains('ngrok')) return 'ngrok • $host';
    if (host == '127.0.0.1' || host == 'localhost') return 'USB • $host';
    if (host == '10.0.2.2') return 'Máy ảo • $host';
    if (host.startsWith('10.')) return 'ZeroTier • $host';
    if (host.startsWith('192.168.') || host.startsWith('172.')) return 'LAN • $host';
    return host;
  }

  Future<void> _syncNow() async {
    if (_checking) return;
    setState(() => _checking = true);
    final ok = await widget.state.syncNowWithServer();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _lastOk = ok;
      _statusMsg = ok
          ? 'Đã đồng bộ xong dữ liệu với máy chủ!'
          : 'Đồng bộ chưa thành công. Hãy kiểm tra lại link ngrok / Wi-Fi và Backend cổng 8081.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final isApi = widget.state.api.isConfigured;
    final normalizedPreview = _urlCtrl.text.trim().isEmpty
        ? ''
        : ApiService.normalizeServerUrl(_urlCtrl.text);

    return SmartCookGlassSheetContainer(
      maxHeightFactor: 0.88,
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        22 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ListView(
        shrinkWrap: true,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: (isApi ? c.success : c.warning).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: SmartCookSvgIcon(
                  'globe',
                  size: 21,
                  color: isApi ? c.success : c.warning,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Máy chủ SmartCook (ngrok / LAN)', style: t.h3),
                    Text(
                      isApi
                          ? 'Đang nối: ${widget.state.serverUrl}'
                          : 'Đang ở Demo Mode (ngoại tuyến)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(
                        color: isApi ? c.success : c.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: SmartCookSvgIcon('close', size: 18, color: c.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),

          LiquidGlassBox(
            level: LiquidGlassLevel.standard,
            borderRadius: BorderRadius.circular(14),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hướng dẫn kết nối không dây qua ngrok (dùng 4G/Wi-Fi trường đều được):',
                  style: t.label.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 4),
                Text(
                  '1. Trên laptop chạy: start-smartcook.bat ngrok\n'
                  '2. Copy đường dẫn https://...ngrok-free... hiện trên màn hình\n'
                  '3. Dán vào ô bên dưới rồi bấm Kết nối (không cần cài thêm VPN hay cắm dây).',
                  style: t.caption.copyWith(height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          SmartCookTextField(
            key: const ValueKey('server-url-input'),
            controller: _urlCtrl,
            label: 'Link ngrok hoặc IP Backend',
            hint: 'VD: https://xxxx.ngrok-free.app hoặc 192.168.1.135',
            keyboardType: TextInputType.url,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _connectAndSave(),
          ),
          if (normalizedPreview.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              'Địa chỉ chuẩn hóa: $normalizedPreview',
              style: t.caption.copyWith(color: c.primary),
            ),
          ],
          const SizedBox(height: 10),

          if (widget.state.recentServerUrls.isNotEmpty) ...[
            Text('Kết nối gần đây (chạm để chuyển nhanh):', style: t.caption),
            const SizedBox(height: 6),
            Wrap(
              key: const ValueKey('server-recent-hosts-wrap'),
              spacing: 8,
              runSpacing: 6,
              children: widget.state.recentServerUrls.map((url) {
                final isCurrent = url == widget.state.serverUrl;
                return InputChip(
                  visualDensity: VisualDensity.compact,
                  selected: isCurrent,
                  selectedColor: c.primarySoft,
                  label: Text(
                    _labelRecentUrl(url),
                    style: t.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isCurrent ? c.primaryDeep : c.textPrimary,
                    ),
                  ),
                  onPressed: _checking ? null : () => _connectAndSave(url),
                  onDeleted: _checking ? null : () => widget.state.removeRecentServerUrl(url),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
          ],

          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final preset in const [
                ('USB (127.0.0.1)', '127.0.0.1:8081'),
                ('Máy ảo (10.0.2.2)', '10.0.2.2:8081'),
              ])
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(preset.$1, style: t.caption),
                  onPressed: _checking
                      ? null
                      : () => setState(() => _urlCtrl.text = 'http://${preset.$2}'),
                ),
            ],
          ),

          if (_statusMsg != null) ...[
            const SizedBox(height: 12),
            SmartCookCard(
              key: const ValueKey('server-status-feedback'),
              backgroundColor: (_lastOk == true ? c.success : c.error)
                  .withValues(alpha: 0.12),
              borderColor: (_lastOk == true ? c.success : c.error)
                  .withValues(alpha: 0.42),
              padding: const EdgeInsets.all(12),
              child: Text(
                _statusMsg!,
                style: t.bodySmall.copyWith(
                  color: _lastOk == true ? c.success : c.error,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),

          SmartCookButton(
            key: const ValueKey('server-connect-save-btn'),
            label: _checking ? 'Đang kiểm tra /api/health...' : 'Kiểm tra & Lưu kết nối',
            icon: 'check',
            loading: _checking,
            onPressed: _checking ? null : _connectAndSave,
          ),

          if (isApi && widget.state.isLoggedIn) ...[
            const SizedBox(height: 8),
            SmartCookButton(
              key: const ValueKey('server-sync-now-btn'),
              label: 'Đồng bộ dữ liệu ngay',
              icon: 'refresh',
              secondary: true,
              onPressed: _checking ? null : _syncNow,
            ),
          ],

          if (isApi) ...[
            const SizedBox(height: 8),
            SmartCookButton(
              key: const ValueKey('server-reset-demo-btn'),
              label: 'Chuyển về Chế độ Demo (ngoại tuyến)',
              icon: 'close',
              secondary: true,
              onPressed: _checking ? null : _switchToDemo,
            ),
          ],
        ],
      ),
    );
  }
}
