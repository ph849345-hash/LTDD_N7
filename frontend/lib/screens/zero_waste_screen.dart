import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';

String _formatWasteVnd(num amount) {
  final intVal = amount.round();
  final s = intVal.abs().toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    final posFromRight = s.length - i;
    buf.write(s[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) buf.write('.');
  }
  return '${intVal < 0 ? '-' : ''}${buf.toString()} đ';
}

class ZeroWasteScreen extends StatefulWidget {
  const ZeroWasteScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ZeroWasteScreen> createState() => _ZeroWasteScreenState();
}

class _ZeroWasteScreenState extends State<ZeroWasteScreen> {
  int _days = 30;
  bool _loading = false;
  Map<String, dynamic>? _summary;

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  Future<void> _loadSummary() async {
    if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
      setState(() => _loading = true);
      try {
        final data = await widget.state.kitchenApi.getZeroWasteSummary(days: _days);
        if (mounted) setState(() => _summary = data);
      } catch (_) {
        if (mounted) setState(() => _summary = _buildOfflineFallback());
      } finally {
        if (mounted) setState(() => _loading = false);
      }
    } else {
      setState(() => _summary = _buildOfflineFallback());
    }
  }

  Map<String, dynamic> _buildOfflineFallback() {
    final active = widget.state.fridgeItems.where((i) => !i.isExpired).toList();
    final expiring = active.where((i) => i.isExpiringSoon).length;
    final wasted = widget.state.lastAutoRemovedExpiredNames.length;
    final timely = active.length;
    final total = timely + wasted;
    final rate = total == 0 ? 100 : ((timely * 100) / total).round();
    return {
      'days': _days,
      'usedTimelyCount': timely,
      'rescuedExpiringCount': 0,
      'expiredWastedCount': wasted,
      'totalSavedItems': timely,
      'savedRatePercent': rate,
      'estimatedSavedVnd': timely * 18000,
      'estimatedWastedVnd': wasted * 18000,
      'expiringReadyCount': expiring,
      'potentialAtRiskVnd': expiring * 20000,
      'impactLevel': rate >= 90 ? 'Người giữ bếp tiết kiệm' : 'Đang xây thói quen Zero-Waste',
      'recentEntries': [
        for (final name in widget.state.lastAutoRemovedExpiredNames.take(5))
          {
            'ingredientName': name,
            'quantity': 1,
            'unit': 'phần',
            'status': 'expired_wasted',
            'estimatedValueVnd': 18000,
          },
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final data = _summary ?? _buildOfflineFallback();
    final rate = (data['savedRatePercent'] as num?)?.toInt() ?? 100;
    final savedVnd = (data['estimatedSavedVnd'] as num?)?.toInt() ?? 0;
    final wastedVnd = (data['estimatedWastedVnd'] as num?)?.toInt() ?? 0;
    final rescued = (data['rescuedExpiringCount'] as num?)?.toInt() ?? 0;
    final timely = (data['usedTimelyCount'] as num?)?.toInt() ?? 0;
    final wasted = (data['expiredWastedCount'] as num?)?.toInt() ?? 0;
    final expiringReady = (data['expiringReadyCount'] as num?)?.toInt() ?? 0;
    final entries = (data['recentEntries'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Chống lãng phí thực phẩm'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
        children: [
          SmartCookHorizontalStrip.children(
            height: 40,
            spacing: 8,
            selectedIndex: _days == 7 ? 0 : (_days == 30 ? 1 : 2),
            children: [
              for (final d in [7, 30, 90])
                Center(
                  child: SmartCookGlassChip(
                    label: '$d ngày',
                    selected: _days == d,
                    onTap: () {
                      if (_days != d) {
                        setState(() => _days = d);
                        _loadSummary();
                      }
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else ...[
            LiquidGlassBox(
              level: LiquidGlassLevel.standard,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: ScTag(
                          (data['impactLevel'] ?? 'Bếp Xanh Zero-Waste').toString(),
                          color: c.success.withValues(alpha: 0.16),
                          textColor: c.success,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('$rate%', style: t.h1.copyWith(color: c.success)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('Tỉ lệ dùng thực phẩm kịp hạn', style: t.label),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (rate / 100.0).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: c.divider,
                      color: c.success,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _WasteStatBox(
                          label: 'Tiết kiệm ước tính',
                          value: _formatWasteVnd(savedVnd),
                          color: c.success,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _WasteStatBox(
                          label: 'Thất thoát quá hạn',
                          value: _formatWasteVnd(wastedVnd),
                          color: wastedVnd > 0 ? c.error : c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _WasteStatBox(
                          label: 'Giải cứu cận hạn',
                          value: '$rescued lượt',
                          color: c.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _WasteStatBox(
                          label: 'Dùng đúng hạn',
                          value: '$timely lượt',
                          color: c.teal,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _WasteStatBox(
                          label: 'Quá hạn bỏ đi',
                          value: '$wasted món',
                          color: c.warning,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (expiringReady > 0) ...[
              const SizedBox(height: 14),
              SmartCookCard(
                backgroundColor: c.warning.withValues(alpha: 0.12),
                borderColor: c.warning.withValues(alpha: 0.45),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    SmartCookSvgIcon('bell', size: 20, color: c.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Có $expiringReady món sắp hết hạn (trị giá ~${_formatWasteVnd((data['potentialAtRiskVnd'] as num?)?.toInt() ?? 0)})',
                            style: t.label.copyWith(color: c.warning),
                          ),
                          const SizedBox(height: 2),
                          Text('Vào Tủ lạnh để nấu ưu tiên ngay và nhận +15 EXP chống lãng phí.', style: t.caption),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        widget.state.setTab(1);
                        Navigator.pop(context);
                      },
                      child: const Text('Mở Tủ lạnh'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            const SectionTitle('Nhật ký sử dụng & tiết kiệm gần đây'),
            const SizedBox(height: 10),
            if (entries.isEmpty)
              const SmartCookEmptyState(
                title: 'Chưa có biến động lãng phí nào',
                description: 'Khi bạn nấu ăn có trừ tủ lạnh hoặc dọn nguyên liệu quá hạn, thống kê chi tiết sẽ cập nhật tại đây.',
                icon: 'leaf',
              )
            else
              ...entries.map((row) {
                final status = row['status']?.toString() ?? 'used_timely';
                final isWasted = status == 'expired_wasted';
                final isRescued = status == 'rescued_expiring';
                final badgeColor = isWasted ? c.error : (isRescued ? c.primary : c.success);
                final badgeLabel = isWasted
                    ? 'Quá hạn'
                    : (isRescued ? 'Giải cứu cận hạn (+EXP)' : 'Dùng kịp hạn');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SmartCookCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text((row['ingredientName'] ?? '').toString(), style: t.label),
                              const SizedBox(height: 2),
                              Text(
                                '${row['quantity'] ?? 1} ${row['unit'] ?? 'phần'}',
                                style: t.caption,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            ScTag(
                              badgeLabel,
                              color: badgeColor.withValues(alpha: 0.14),
                              textColor: badgeColor,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _formatWasteVnd((row['estimatedValueVnd'] as num?)?.toInt() ?? 0),
                              style: t.caption.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }
}

class _WasteStatBox extends StatelessWidget {
  const _WasteStatBox({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: c.surfaceSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.label.copyWith(color: color, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.caption.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}
