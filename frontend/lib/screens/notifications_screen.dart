import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../services/engagement_api.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/sc_icon.dart';
import 'community_hub_sheets.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _filter = 'Tất cả';

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final notices = widget.state.notifications;
    final filtered = notices.where((n) {
      if (_filter == 'Chưa đọc') return !n.isRead;
      return true;
    }).toList();

    return DecorativeScaffold(
      decorationOpacity: 0.65,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Thông báo'),
        actions: [
          IconButton(
            tooltip: 'Kiểm tra nhắc nhở tủ lạnh & thực đơn ngay',
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final created = await widget.state.syncSmartNotificationReminders();
              if (!mounted) return;
              setState(() {});
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    created > 0
                        ? 'Đã tạo và đẩy $created nhắc nhở mới về hạn sử dụng / thực đơn.'
                        : 'Đã kiểm tra xong, hiện chưa có nhắc nhở mới thêm.',
                  ),
                ),
              );
            },
            icon: const SmartCookSvgIcon('bell', size: 19),
          ),
          IconButton(
            tooltip: 'Cài đặt thông báo',
            onPressed: () => Navigator.push(
              context,
              smartCookPageRoute(context, NotificationSettingsScreen(state: widget.state)),
            ),
            icon: const SmartCookSvgIcon('settings', size: 20),
          ),
          TextButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await EngagementApi(widget.state.api).markAllNotificationsRead();
              for (final n in notices) {
                widget.state.markNotificationRead(n.id);
              }
              if (!mounted) return;
              setState(() {});
              messenger.showSnackBar(
                const SnackBar(content: Text('Đã đánh dấu tất cả thông báo là đã đọc.')),
              );
            },
            child: Text('Đọc tất cả', style: t.label.copyWith(color: c.primary)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
        children: [
          SmartCookHorizontalStrip.children(
            height: 40,
            spacing: 8,
            selectedIndex: _filter == 'Tất cả' ? 0 : 1,
            children: ['Tất cả', 'Chưa đọc'].map((f) {
              final selected = _filter == f;
              return Center(
                child: SmartCookGlassChip(
                  label: f,
                  selected: selected,
                  onTap: () => setState(() => _filter = f),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            const SmartCookEmptyState(
              title: 'Không có thông báo',
              description: 'Mọi nhắc nhở về tủ lạnh, thực đơn và cộng đồng sẽ xuất hiện tại đây.',
              icon: 'bell',
            )
          else
            ...filtered.map((n) {
              Color iconBg = c.primarySoft;
              Color iconColor = c.primary;
              String iconName = 'ai';
              switch (n.type) {
                case 'fridge':
                case 'expiry':
                  iconBg = c.warning.withValues(alpha: 0.16);
                  iconColor = c.warning;
                  iconName = 'fridge';
                case 'reaction':
                case 'community':
                  iconBg = c.error.withValues(alpha: 0.14);
                  iconColor = c.error;
                  iconName = 'heart';
                case 'comment':
                case 'reply':
                  iconBg = c.primarySoft;
                  iconColor = c.primary;
                  iconName = 'comment';
                case 'share':
                  iconBg = c.teal.withValues(alpha: 0.16);
                  iconColor = c.teal;
                  iconName = 'share';
                case 'follow':
                  iconBg = c.primarySoft;
                  iconColor = c.primaryDeep;
                  iconName = 'user';
                case 'challenge':
                  iconBg = c.accent.withValues(alpha: 0.18);
                  iconColor = c.accent;
                  iconName = 'flame';
                case 'meal_plan':
                  iconBg = c.secondary.withValues(alpha: 0.16);
                  iconColor = c.secondary;
                  iconName = 'calendar';
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SmartCookCard(
                  glassLevel: LiquidGlassLevel.notification,
                  onTap: () {
                    widget.state.markNotificationRead(n.id);
                    setState(() {});
                  },
                  backgroundColor: n.isRead
                      ? null
                      : Color.lerp(
                          c.surface,
                          c.primarySoft,
                          c.isDark ? 0.28 : 0.58,
                        ),
                  borderColor: n.isRead ? c.divider : c.primary.withValues(alpha: 0.42),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: iconBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: SmartCookSvgIcon(iconName, size: 19, color: iconColor),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(n.title, style: t.label),
                                ),
                                if (!n.isRead)
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(n.content, style: t.bodySmall.copyWith(color: c.textPrimary)),
                            const SizedBox(height: 6),
                            Text(n.timeAgo, style: t.caption),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
