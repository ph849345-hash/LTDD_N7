import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'local_file_image_stub.dart'
    if (dart.library.io) 'local_file_image_io.dart';
import 'sc_icon.dart';
import 'smartcook_media_cache.dart';

/// Hiển thị ảnh món ăn/nguyên liệu thật từ asset, bytes bộ nhớ, URL mạng hoặc file thiết bị.
/// Tuyệt đối không dùng emoji hay gán ảnh sai món khi chưa có ảnh thật:
/// nếu file ảnh chưa được bổ sung vào đúng thư mục, hiển thị khung chờ đồng bộ Theme ghi rõ tên món & đường dẫn.
class SmartCookFoodImage extends StatelessWidget {
  const SmartCookFoodImage({
    super.key,
    required this.imagePath,
    required this.title,
    this.imageBytes,
    this.width,
    this.height,
    this.borderRadius = SmartCookRadius.md,
    this.fit = BoxFit.cover,
    this.fallbackIcon = 'image',
    this.compact = false,
  });

  final String imagePath;
  final String title;
  final Uint8List? imageBytes;
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxFit fit;
  final String fallbackIcon;
  final bool compact;

  bool get _isNetworkOrBrowserUrl =>
      imagePath.startsWith('http://') ||
      imagePath.startsWith('https://') ||
      imagePath.startsWith('blob:') ||
      imagePath.startsWith('data:');

  bool get _isAsset => imagePath.startsWith('assets/');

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

    final cachedBytes = imageBytes ?? SmartCookMediaCache.getBytes(imagePath);

    Widget img;
    if (cachedBytes != null) {
      img = Image.memory(
        cachedBytes,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: fallbackBuilder,
      );
    } else if (_isNetworkOrBrowserUrl) {
      img = Image.network(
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
      );
    } else if (_isAsset) {
      img = Image.asset(
        imagePath,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: fallbackBuilder,
      );
    } else if (imagePath.isNotEmpty) {
      final cleanPath =
          imagePath.startsWith('file://') ? imagePath.substring(7) : imagePath;
      img = buildPlatformLocalFileImage(
            path: cleanPath,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: fallbackBuilder,
          ) ??
          fallbackBuilder(context, UnsupportedError('Web local path'), null);
    } else {
      img = fallbackBuilder(context, StateError('Empty image path'), null);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: img,
    );
  }
}
