import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/zodiac_data.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/sc_icon.dart';

/// Trang Khám phá tính cách theo 12 Cung Hoàng Đạo.
class ZodiacExplorerScreen extends StatefulWidget {
  const ZodiacExplorerScreen({
    super.key,
    this.initialZodiacKey,
    this.ownerName,
  });

  final String? initialZodiacKey;
  final String? ownerName;

  @override
  State<ZodiacExplorerScreen> createState() => _ZodiacExplorerScreenState();
}

class _ZodiacExplorerScreenState extends State<ZodiacExplorerScreen> {
  late ZodiacSignInfo _selected;

  @override
  void initState() {
    super.initState();
    _selected = ZodiacCatalog.byKey(widget.initialZodiacKey) ?? ZodiacCatalog.all.first;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final motion = context.scMotion;

    return DecorativeScaffold(
      decorationOpacity: 0.85,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: Text(
          widget.ownerName != null
              ? 'Cung hoàng đạo • ${widget.ownerName}'
              : 'Khám phá cung hoàng đạo',
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // Thanh chọn nhanh 12 cung
          SmartCookHorizontalStrip(
            key: const ValueKey('zodiac-selector-chips'),
            height: 44,
            spacing: 8,
            selectedIndex: ZodiacCatalog.all.indexWhere((z) => z.key == _selected.key),
            itemCount: ZodiacCatalog.all.length,
            itemBuilder: (_, idx) {
                final z = ZodiacCatalog.all[idx];
                final active = z.key == _selected.key;
                return InkWell(
                  onTap: () => setState(() => _selected = z),
                  borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                  child: AnimatedContainer(
                    duration: motion.ms(180),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: active ? c.primary : c.surface,
                      borderRadius: BorderRadius.circular(SmartCookRadius.pill),
                      border: Border.all(color: active ? c.primary : c.divider),
                    ),
                    child: Row(
                      children: [
                        Text(
                          z.symbol,
                          style: TextStyle(
                            fontSize: 15,
                            color: active ? c.buttonPrimaryFg : c.primary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          z.name,
                          style: t.caption.copyWith(
                            color: active ? c.buttonPrimaryFg : c.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
          ),
          const SizedBox(height: 18),

          // Hero Card cung hoàng đạo
          SmartCookCard(
            padding: const EdgeInsets.all(20),
            borderRadius: SmartCookRadius.xl,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                c.surface,
                c.primarySoft.withValues(alpha: 0.72),
              ],
            ),
            child: Column(
              children: [
                ZodiacIllustration(zodiac: _selected, size: 120),
                const SizedBox(height: 14),
                Text('${_selected.symbol}  ${_selected.name}', style: t.h1),
                const SizedBox(height: 4),
                Text(
                  '${_selected.dateRange}  •  Nguyên tố ${_selected.element}',
                  style: t.label.copyWith(color: c.primary),
                ),
                const SizedBox(height: 8),
                Text(
                  _selected.tagline,
                  textAlign: TextAlign.center,
                  style: t.bodyLarge.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Text(
                  _selected.description,
                  textAlign: TextAlign.center,
                  style: t.bodyMedium.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Phong cách căn bếp SmartCook
          SmartCookCard(
            padding: const EdgeInsets.all(16),
            backgroundColor: c.primarySoft,
            borderColor: c.primary.withValues(alpha: 0.25),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Center(
                    child: SmartCookSvgIcon('chef-hat', size: 20, color: c.primary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Phong cách vào bếp', style: t.label.copyWith(color: c.primaryDeep)),
                      const SizedBox(height: 4),
                      Text(_selected.kitchenPersonality, style: t.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          _BulletSectionCard(
            title: 'Điểm mạnh nổi bật',
            icon: 'star',
            accent: c.success,
            items: _selected.strengths,
          ),
          const SizedBox(height: 12),
          _BulletSectionCard(
            title: 'Điểm cần cải thiện',
            icon: 'lightbulb',
            accent: c.warning,
            items: _selected.improvements,
          ),
          const SizedBox(height: 12),
          _BulletSectionCard(
            title: 'Đặc điểm nổi bật',
            icon: 'ai',
            accent: c.primary,
            items: _selected.highlights,
          ),
          const SizedBox(height: 16),

          // Ghi chú giải trí
          SmartCookCard(
            padding: const EdgeInsets.all(14),
            backgroundColor: c.surfaceSecondary,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SmartCookSvgIcon('shield', size: 17, color: c.textSecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ZodiacCatalog.disclaimerText,
                    style: t.bodySmall.copyWith(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletSectionCard extends StatelessWidget {
  const _BulletSectionCard({
    required this.title,
    required this.icon,
    required this.accent,
    required this.items,
  });

  final String title;
  final String icon;
  final Color accent;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    return SmartCookCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmartCookSvgIcon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Text(title, style: t.h3),
            ],
          ),
          const SizedBox(height: 10),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 7, right: 10),
                    decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                  ),
                  Expanded(child: Text(item, style: t.bodyMedium)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
