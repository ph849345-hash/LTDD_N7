import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import 'local_file_image_stub.dart'
    if (dart.library.io) 'local_file_image_io.dart';
import 'sc_icon.dart';
import 'smartcook_media_cache.dart';

/// Hiển thị ảnh món ăn/nguyên liệu thật từ asset, bytes bộ nhớ, URL mạng hoặc file thiết bị.
/// Hỗ trợ đầy đủ 4 trạng thái: Đang tải, Tải thành công, Chưa có ảnh xác thực, và Lỗi mạng (chạm thử lại).
/// Tuyệt đối không gắn nhầm ảnh món khác hay hiển thị dòng "Lỗi ảnh" kỹ thuật thô.
class SmartCookFoodImage extends StatefulWidget {
  const SmartCookFoodImage({
    super.key,
    required this.imagePath,
    required this.title,
    this.thumbnailPath,
    this.imageType,
    this.verificationStatus,
    this.showAiBadge = true,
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
  final String? thumbnailPath;
  final String? imageType;
  final String? verificationStatus;
  final bool showAiBadge;
  final Uint8List? imageBytes;
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxFit fit;
  final String fallbackIcon;
  final bool compact;

  @override
  State<SmartCookFoodImage> createState() => _SmartCookFoodImageState();
}

class _SmartCookFoodImageState extends State<SmartCookFoodImage> {
  int _retryAttempt = 0;

  String get _effectivePath {
    final raw = (widget.compact &&
            widget.thumbnailPath != null &&
            widget.thumbnailPath!.trim().isNotEmpty)
        ? widget.thumbnailPath!.trim()
        : widget.imagePath.trim();
    return ApiService.resolveServerMediaUrl(raw) ?? raw;
  }

  bool get _isNetworkOrBrowserUrl =>
      _effectivePath.startsWith('http://') ||
      _effectivePath.startsWith('https://') ||
      _effectivePath.startsWith('blob:') ||
      _effectivePath.startsWith('data:');

  bool get _isAsset => _effectivePath.startsWith('assets/');

  bool get _isSvgIngredient => _effectivePath.startsWith('svg-ingredient:');

  bool get _isSvgDish => _effectivePath.startsWith('svg-dish:');

  bool get _isUnresolvedServerMedia => _effectivePath.startsWith('/api/');

  bool get _isRejectedOrBroken =>
      widget.verificationStatus == 'REJECTED' ||
      widget.verificationStatus == 'BROKEN' ||
      widget.verificationStatus == 'EXPIRED';

  void _retryNetworkImage(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) {
      PaintingBinding.instance.imageCache.evict(
        NetworkImage(url, headers: ApiService.mediaHeadersForUrl(url)),
      );
    }
    if (mounted) {
      setState(() => _retryAttempt++);
    }
  }

  Widget _buildSvgDishTile(SmartCookColors c, SmartCookTypography t, String key) {
    final label = _svgDishLabel(key);
    final h = widget.height ?? 999;
    final isSmall = widget.compact || ((widget.width ?? 999) <= 92) || (h <= 92);
    final double iconSize = isSmall ? (h <= 72 ? 24.0 : 32.0) : 54.0;
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.surfaceSecondary, c.primarySoft],
        ),
        border: Border.all(color: c.divider),
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
      padding: EdgeInsets.all(isSmall ? 4 : 12),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.string(
              '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">${_svgDishBody(key)}</svg>',
              width: iconSize,
              height: iconSize,
            ),
            if (!isSmall) ...[
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.caption.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: c.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Chưa có hình ảnh xác thực',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: t.caption.copyWith(
                  fontSize: 10.5,
                  color: c.textSecondary,
                ),
              ),
            ] else ...[
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: c.surface.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  'Chưa có ảnh',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(
                    fontSize: h <= 72 ? 8.0 : 9.2,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _svgDishLabel(String key) {
    switch (key) {
      case 'soup':
        return 'Món canh / súp';
      case 'porridge':
        return 'Món cháo';
      case 'noodle':
        return 'Món nước / sợi';
      case 'bread':
        return 'Bánh mì';
      case 'rice':
        return 'Món cơm';
      case 'salad':
        return 'Gỏi / Salad';
      case 'dessert':
        return 'Tráng miệng';
      case 'drink':
        return 'Thức uống';
      case 'plate':
        return 'Món mặn';
      default:
        return 'Món ăn';
    }
  }

  static String _svgDishBody(String key) {
    switch (key) {
      case 'soup':
      case 'porridge':
        final fill = key == 'porridge' ? '#FFF3E0' : '#FFCC80';
        return '<path d="M22 18c0-3 2-4 2-7M32 16c0-3 2-4 2-7M42 18c0-3 2-4 2-7" stroke="#53B489" stroke-width="2.6" stroke-linecap="round" fill="none"/>'
            '<path d="M10 30h44a22 20 0 0 1-44 0Z" fill="#2E7D5B"/>'
            '<ellipse cx="32" cy="30" rx="22" ry="6" fill="$fill"/>'
            '<circle cx="26" cy="30" r="2.2" fill="#43A047"/><circle cx="36" cy="29" r="2.4" fill="#EF5350"/>'
            '<rect x="23" y="49" width="18" height="4" rx="2" fill="#1F5A40"/>';
      case 'noodle':
        return '<path d="M18 14l28 10M24 10l24 12" stroke="#8D6E63" stroke-width="2.6" stroke-linecap="round"/>'
            '<path d="M10 31h44a22 20 0 0 1-44 0Z" fill="#2E7D5B"/>'
            '<ellipse cx="32" cy="31" rx="22" ry="6" fill="#FFE082"/>'
            '<path d="M20 31c4-4 8 4 12 0s8 4 12 0" stroke="#F57F17" stroke-width="2.2" fill="none" stroke-linecap="round"/>'
            '<rect x="23" y="50" width="18" height="4" rx="2" fill="#1F5A40"/>';
      case 'bread':
        return '<rect x="10" y="24" width="44" height="22" rx="11" fill="#D49A6A"/>'
            '<path d="M16 32h32" stroke="#66BB6A" stroke-width="4" stroke-linecap="round"/>'
            '<path d="M22 24l-3 6M32 24l-3 6M42 24l-3 6" stroke="#8D5524" stroke-width="2.4" stroke-linecap="round"/>';
      case 'rice':
        return '<path d="M16 32a16 14 0 0 1 32 0Z" fill="#FFFFFF"/>'
            '<path d="M10 32h44a22 19 0 0 1-44 0Z" fill="#2E7D5B"/>'
            '<circle cx="28" cy="25" r="1.4" fill="#A5D6A7"/><circle cx="35" cy="23" r="1.4" fill="#A5D6A7"/>'
            '<rect x="23" y="50" width="18" height="4" rx="2" fill="#1F5A40"/>';
      case 'salad':
        return '<circle cx="23" cy="28" r="9" fill="#66BB6A"/><circle cx="39" cy="27" r="9" fill="#43A047"/>'
            '<circle cx="31" cy="23" r="8" fill="#81C784"/>'
            '<circle cx="26" cy="29" r="3" fill="#EF5350"/><circle cx="37" cy="29" r="3" fill="#FFCA28"/>'
            '<path d="M11 33h42a21 17 0 0 1-42 0Z" fill="#2E7D5B"/>';
      case 'dessert':
        return '<path d="M18 22h28l-5 24a6 6 0 0 1-6 5h-6a6 6 0 0 1-6-5Z" fill="#FFE0B2"/>'
            '<path d="M20 32h24l-2 10H22Z" fill="#FFAB91"/>'
            '<circle cx="32" cy="18" r="5" fill="#EF5350"/>'
            '<path d="M32 13c2-3 5-3 7-1" stroke="#43A047" stroke-width="2.4" stroke-linecap="round" fill="none"/>';
      case 'drink':
        return '<path d="M36 10l4 10" stroke="#EF5350" stroke-width="3" stroke-linecap="round"/>'
            '<path d="M20 20h24l-3 32a3 3 0 0 1-3 3H26a3 3 0 0 1-3-3Z" fill="#FFD54F"/>'
            '<path d="M21 29h22l-1 10H22Z" fill="#FF8A65" opacity="0.85"/>'
            '<rect x="18" y="18" width="28" height="4" rx="2" fill="#FFFFFF"/>';
      case 'plate':
      default:
        return '<ellipse cx="32" cy="40" rx="22" ry="9" fill="#2E7D5B"/>'
            '<ellipse cx="32" cy="38" rx="17" ry="6.5" fill="#FFF8E1"/>'
            '<path d="M16 37a16 14 0 0 1 32 0Z" fill="#53B489"/>'
            '<circle cx="32" cy="21" r="3.2" fill="#2E7D5B"/>';
    }
  }

  Widget _buildSvgIngredientTile(SmartCookColors c) {
    final key = _effectivePath.substring('svg-ingredient:'.length);
    final svgBody = _svgIngredientBody(key);
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: c.surfaceSecondary,
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
      padding: EdgeInsets.all(widget.compact ? 6 : 10),
      child: Center(
        child: SvgPicture.string(
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">$svgBody</svg>',
          width: (widget.width ?? 44) * 0.78,
          height: (widget.height ?? 44) * 0.78,
        ),
      ),
    );
  }

  static String _svgIngredientBody(String key) {
    switch (key) {
      case 'apple':
        return '<path d="M24 14c-6-3-13 1-13 10 0 9 5.5 16 11 16 1.8 0 2-.8 2-.8s.2.8 2 .8c5.5 0 11-7 11-16 0-9-7-13-13-10Z" fill="#E53935"/>'
            '<path d="M24 14c0-4 2.5-7 5-8" stroke="#6D4C41" stroke-width="2.6" stroke-linecap="round" fill="none"/>'
            '<path d="M24 12c-3-4-8-4-9-1 3 2 6 3 9 1Z" fill="#66BB6A"/>';
      case 'orange':
        return '<circle cx="24" cy="26" r="14" fill="#FB8C00"/>'
            '<circle cx="19" cy="21" r="2.2" fill="#FFE0B2" opacity="0.7"/>'
            '<path d="M24 12c2-4 7-5 10-3-2 4-6 5-10 3Z" fill="#66BB6A"/>';
      case 'watermelon':
        return '<path d="M8 28a16 16 0 0 0 32 0Z" fill="#2E7D32"/>'
            '<path d="M11 28a13 13 0 0 0 26 0Z" fill="#EF5350"/>'
            '<circle cx="19" cy="32" r="1.4" fill="#263238"/><circle cx="24" cy="34" r="1.4" fill="#263238"/><circle cx="29" cy="32" r="1.4" fill="#263238"/>';
      case 'grape':
        return '<path d="M24 8v6" stroke="#6D4C41" stroke-width="2.6" stroke-linecap="round"/>'
            '<circle cx="19" cy="20" r="5" fill="#7E57C2"/><circle cx="29" cy="20" r="5" fill="#7E57C2"/>'
            '<circle cx="24" cy="24" r="5" fill="#9575CD"/><circle cx="18" cy="29" r="5" fill="#7E57C2"/>'
            '<circle cx="30" cy="29" r="5" fill="#7E57C2"/><circle cx="24" cy="35" r="5" fill="#673AB7"/>';
      case 'mango':
        return '<path d="M28 11c7 2 10 11 6 20-3.5 7.5-12 10-18 6-5-3.5-5-11 0-18 3.5-5 8-9 12-8Z" fill="#FFB300"/>'
            '<path d="M28 11c1-3 4-5 7-4" stroke="#6D4C41" stroke-width="2.4" stroke-linecap="round" fill="none"/>';
      case 'strawberry':
        return '<path d="M13 20c0-5 5-7 11-7s11 2 11 7c0 9-6 18-11 18s-11-9-11-18Z" fill="#E53935"/>'
            '<path d="M16 14l8 3 8-3-4-4-4 2-4-2-4 4Z" fill="#43A047"/>'
            '<circle cx="20" cy="23" r="1.1" fill="#FFF59D"/><circle cx="28" cy="23" r="1.1" fill="#FFF59D"/><circle cx="24" cy="29" r="1.1" fill="#FFF59D"/>';
      case 'bread':
        return '<rect x="10" y="18" width="28" height="18" rx="6" fill="#D4A373"/>'
            '<path d="M9 20c0-7 7-10 15-10s15 3 15 10" fill="#B07D4F"/>'
            '<rect x="14" y="21" width="20" height="12" rx="3" fill="#F5E6CA"/>';
      case 'cheese':
        return '<path d="M8 31L26 13l14 9v13H8Z" fill="#FFCA28"/>'
            '<circle cx="19" cy="28" r="2.6" fill="#F57F17"/><circle cx="30" cy="29" r="2" fill="#F57F17"/><circle cx="26" cy="22" r="1.8" fill="#F57F17"/>';
      case 'corn':
        return '<ellipse cx="24" cy="23" rx="8" ry="13" fill="#FDD835"/>'
            '<path d="M13 26c1 9 6 14 11 14-3-4-4-9-4-14Z" fill="#43A047"/>'
            '<path d="M35 26c-1 9-6 14-11 14 3-4 4-9 4-14Z" fill="#66BB6A"/>';
      case 'eggplant':
        return '<path d="M29 14c4 4 5 13 1 20-3.5 6-11 7-15 3-3-3-2-9 2-14 4-5 9-12 12-9Z" fill="#6A1B9A"/>'
            '<path d="M25 13l7 3-2-6-5 3Z" fill="#43A047"/>';
      case 'leafy_greens':
        return '<path d="M18 39c-1-10-4-17-9-21 7-1 13 4 15 12" fill="#43A047"/>'
            '<path d="M30 39c1-10 4-17 9-21-7-1-13 4-15 12" fill="#2E7D32"/>'
            '<path d="M24 39V11c-6 4-8 12-5 19" fill="#66BB6A"/>'
            '<path d="M24 11c6 4 8 12 5 19" fill="#4CAF50"/>'
            '<rect x="17" y="33" width="14" height="3.2" rx="1.6" fill="#D4A373"/>';
      case 'leftover_dish':
        return '<ellipse cx="24" cy="32" rx="17" ry="6.5" fill="#CFD8DC"/>'
            '<ellipse cx="24" cy="31" rx="13.5" ry="4.5" fill="#ECEFF1"/>'
            '<path d="M13 30c1-7 6-11 11-11s10 4 11 11Z" fill="#FF8A65"/>'
            '<circle cx="19" cy="26" r="2.2" fill="#FFD54F"/>'
            '<circle cx="27" cy="25" r="2.4" fill="#66BB6A"/>'
            '<path d="M19 15c0-2 1.5-3 1.5-5M24 14c0-2 1.5-3 1.5-5M29 15c0-2 1.5-3 1.5-5" stroke="#90A4AE" stroke-width="1.8" stroke-linecap="round" fill="none"/>';
      case 'drink':
        return '<rect x="17" y="14" width="14" height="24" rx="4" fill="#4FC3F7"/>'
            '<rect x="19" y="9" width="10" height="5" rx="1.5" fill="#0288D1"/>'
            '<rect x="17" y="21" width="14" height="7" fill="#E1F5FE" opacity="0.85"/>';
      case 'meat':
        return '<path d="M12 28c0-9 7-15 16-15 6 0 9 4 9 9 0 8-7 15-16 15-6 0-9-4-9-9Z" fill="#D84315"/>'
            '<ellipse cx="25" cy="25" rx="8" ry="5.5" fill="#FFAB91"/>'
            '<circle cx="23" cy="25" r="2.4" fill="#FFF3E0"/>';
      case 'spice':
        return '<rect x="16" y="16" width="16" height="22" rx="4" fill="#FFB74D"/>'
            '<rect x="18" y="10" width="12" height="6" rx="2" fill="#8D6E63"/>'
            '<rect x="18" y="22" width="12" height="8" rx="1.5" fill="#FFF8E1"/>';
      case 'fruit':
        return '<circle cx="20" cy="27" r="10" fill="#FF7043"/>'
            '<circle cx="30" cy="28" r="8" fill="#FFCA28"/>'
            '<path d="M22 15c2-4 6-5 9-3-2 3-5 4-9 3Z" fill="#66BB6A"/>';
      default:
        return '<path d="M10 24h28a14 14 0 0 1-28 0Z" fill="#53B489"/>'
            '<circle cx="19" cy="19" r="4" fill="#FFB300"/><circle cx="28" cy="18" r="4.5" fill="#EF5350"/>'
            '<path d="M16 38h16" stroke="#8EE0B6" stroke-width="2.5" stroke-linecap="round"/>';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final activePath = _effectivePath;

    Widget unverifiedDishPlaceholder() {
      if (widget.fallbackIcon == 'recipe') {
        final dishToken = SmartCookAssetResolver.dishPlaceholderSvg(widget.title);
        if (dishToken.startsWith('svg-dish:')) {
          return _buildSvgDishTile(
            c,
            t,
            dishToken.substring('svg-dish:'.length),
          );
        }
      }
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [c.surfaceSecondary, c.primarySoft],
          ),
          border: Border.all(color: c.divider),
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
        padding: EdgeInsets.all(widget.compact ? 6 : 14),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: widget.compact ? 28 : 42,
                height: widget.compact ? 28 : 42,
                decoration: BoxDecoration(
                  color: c.surface.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: SmartCookSvgIcon(
                    widget.fallbackIcon,
                    size: widget.compact ? 14 : 20,
                    color: c.primary,
                  ),
                ),
              ),
              if (!widget.compact) ...[
                const SizedBox(height: 8),
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: t.label.copyWith(fontSize: 12, color: c.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  'Chưa có hình ảnh xác thực',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: t.caption.copyWith(fontSize: 10.5, color: c.textSecondary),
                ),
              ] else ...[
                const SizedBox(height: 4),
                Text(
                  'Chưa có ảnh',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(
                    fontSize: 9.0,
                    fontWeight: FontWeight.w700,
                    color: c.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    Widget networkErrorBuilder(BuildContext ctx, Object error, StackTrace? stack) {
      if (!_isNetworkOrBrowserUrl) {
        return unverifiedDishPlaceholder();
      }
      return GestureDetector(
        onTap: () => _retryNetworkImage(activePath),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.surfaceSecondary, c.primarySoft],
            ),
            border: Border.all(color: c.divider),
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
          padding: EdgeInsets.all(widget.compact ? 6 : 14),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: widget.compact ? 28 : 40,
                  height: widget.compact ? 28 : 40,
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: 0.88),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      Icons.refresh_rounded,
                      size: widget.compact ? 16 : 20,
                      color: c.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.compact ? 'Thử lại' : 'Không tải được ảnh • Chạm thử lại',
                  maxLines: widget.compact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: t.caption.copyWith(
                    fontSize: widget.compact ? 9.0 : 11.0,
                    fontWeight: FontWeight.w700,
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final cachedBytes =
        widget.imageBytes ?? SmartCookMediaCache.getBytes(activePath);
    final int? decodeWidthHint;
    final int? decodeHeightHint;
    if (widget.width != null && widget.width!.isFinite && widget.width! > 0) {
      decodeWidthHint = (widget.width! * 2).round().clamp(120, 1080);
      decodeHeightHint = null;
    } else if (widget.height != null &&
        widget.height!.isFinite &&
        widget.height! > 0) {
      decodeWidthHint = null;
      decodeHeightHint = (widget.height! * 2.5).round().clamp(180, 1080);
    } else {
      final viewportW = MediaQuery.maybeOf(context)?.size.width ?? 420.0;
      decodeWidthHint = (viewportW * 2).round().clamp(320, 1080);
      decodeHeightHint = null;
    }

    Widget img;
    bool isRealRenderedPhoto = false;
    if (cachedBytes != null) {
      isRealRenderedPhoto = true;
      img = Image.memory(
        cachedBytes,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        cacheWidth: decodeWidthHint,
        cacheHeight: decodeHeightHint,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => unverifiedDishPlaceholder(),
      );
    } else if (_isRejectedOrBroken ||
        activePath.isEmpty ||
        _isUnresolvedServerMedia) {
      img = unverifiedDishPlaceholder();
    } else if (_isSvgIngredient) {
      img = _buildSvgIngredientTile(c);
    } else if (_isSvgDish) {
      img = _buildSvgDishTile(
        c,
        t,
        activePath.substring('svg-dish:'.length),
      );
    } else if (_isNetworkOrBrowserUrl) {
      isRealRenderedPhoto = true;
      img = Image.network(
        activePath,
        key: ValueKey('net-img-$activePath-$_retryAttempt'),
        headers: ApiService.mediaHeadersForUrl(activePath),
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        cacheWidth: decodeWidthHint,
        cacheHeight: decodeHeightHint,
        frameBuilder: (context, child, frame, wasSync) {
          if (wasSync) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0.25 : 1.0,
            duration: const Duration(milliseconds: 220),
            child: child,
          );
        },
        errorBuilder: networkErrorBuilder,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  c.surfaceSecondary,
                  c.primarySoft.withValues(alpha: 0.45),
                ],
              ),
            ),
            child: Center(
              child: SizedBox(
                width: widget.compact ? 18 : 26,
                height: widget.compact ? 18 : 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: c.primary.withValues(alpha: 0.55),
                ),
              ),
            ),
          );
        },
      );
    } else if (_isAsset) {
      isRealRenderedPhoto = true;
      img = Image.asset(
        activePath,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        cacheWidth: decodeWidthHint,
        cacheHeight: decodeHeightHint,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => unverifiedDishPlaceholder(),
      );
    } else {
      final cleanPath = activePath.startsWith('file://')
          ? activePath.substring(7)
          : activePath;
      final localWidget = buildPlatformLocalFileImage(
        path: cleanPath,
        width: widget.width,
        height: widget.height,
        cacheWidth: decodeWidthHint,
        cacheHeight: decodeHeightHint,
        fit: widget.fit,
        errorBuilder: (_, __, ___) => unverifiedDishPlaceholder(),
      );
      isRealRenderedPhoto = localWidget != null;
      img = localWidget ?? unverifiedDishPlaceholder();
    }

    final clipped = Semantics(
      label: widget.title,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: img,
      ),
    );

    if (widget.showAiBadge &&
        isRealRenderedPhoto &&
        widget.imageType == 'AI_GENERATED') {
      return Semantics(
        label: widget.title,
        image: true,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              img,
              Positioned(
                left: widget.compact ? 4 : 8,
                bottom: widget.compact ? 4 : 8,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.compact ? 5 : 8,
                    vertical: widget.compact ? 2 : 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        size: widget.compact ? 10 : 12,
                        color: Colors.amberAccent,
                      ),
                      if (!widget.compact) ...[
                        const SizedBox(width: 4),
                        const Text(
                          'Ảnh minh họa AI',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return clipped;
  }
}
