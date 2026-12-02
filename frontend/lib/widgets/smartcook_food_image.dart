import 'dart:io';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'sc_icon.dart';

/// Hiển thị ảnh món ăn/nguyên liệu thật từ asset, file thiết bị hoặc URL.
/// Tuyệt đối không dùng emoji hay gán ảnh sai món khi chưa có ảnh thật:
/// nếu file ảnh chưa được bổ sung vào đúng thư mục, hiển thị khung chờ đồng bộ Theme ghi rõ tên món & đường dẫn.
class SmartCookFoodImage extends StatelessWidget {
  const SmartCookFoodImage({
    super.key,
    required this.imagePath,
    required this.title,
    this.width,
    this.height,
    this.borderRadius = SmartCookRadius.md,
    this.fit = BoxFit.cover,
    this.fallbackIcon = 'image',
    this.compact = false,
  });

  final String imagePath;
  final String title;
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxFit fit;
  final String fallbackIcon;
  final bool compact;

  bool get _isNetwork =>
      imagePath.startsWith('http://') || imagePath.startsWith('https://');

  bool get _isLocalFile =>
      !_isNetwork && !imagePath.startsWith('assets/') && imagePath.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    Widget fallbackBuilder(BuildContext ctx, Object error, StackTrace? stack) {
      final shortPath = imagePath.replaceFirst('assets/images/', '');
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              c.surfaceSecondary,
              c.primarySoft,
            ],
          ),
          border: Border.all(color: c.divider),
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        padding: EdgeInsets.all(compact ? 8 : 14),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: compact ? 32 : 42,
                height: compact ? 32 : 42,
                decoration: BoxDecoration(
                  color: c.surface.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: SmartCookSvgIcon(
                    fallbackIcon,
                    size: compact ? 16 : 20,
                    color: c.primary,
                  ),
                ),
              ),
              if (!compact) ...[
                const SizedBox(height: 8),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: t.label.copyWith(fontSize: 12, color: c.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  shortPath,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: t.caption.copyWith(fontSize: 10, color: c.textSecondary),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final img = _isNetwork
        ? Image.network(
            imagePath,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: fallbackBuilder,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                width: width,
                height: height,
                color: c.surfaceSecondary,
              );
            },
          )
        : (_isLocalFile
            ? Image.file(
                File(imagePath),
                width: width,
                height: height,
                fit: fit,
                errorBuilder: fallbackBuilder,
              )
            : Image.asset(
                imagePath,
                width: width,
                height: height,
                fit: fit,
                errorBuilder: fallbackBuilder,
              ));

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: img,
    );
  }
}
