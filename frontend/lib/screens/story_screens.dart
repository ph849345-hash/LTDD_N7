import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../services/image_capture.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/sc_icon.dart';
import '../widgets/smartcook_media_cache.dart';

/// Bottom sheet tạo Tin (Story 24 giờ) giữ nguyên chất lượng ảnh gốc.
class StoryCreatorSheet extends StatefulWidget {
  const StoryCreatorSheet({super.key, required this.state});
  final AppState state;

  @override
  State<StoryCreatorSheet> createState() => _StoryCreatorSheetState();
}

class _StoryCreatorSheetState extends State<StoryCreatorSheet> {
  final TextEditingController _captionCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  XFile? _imageFile;
  Uint8List? _imageBytes;
  late String _privacy;
  String _selectedBgHex = '#2D6A4F';
  bool _submitting = false;
  String? _error;

  static const _bgOptions = [
    ('#2D6A4F', Color(0xFF2D6A4F)),
    ('#B13D66', Color(0xFFB13D66)),
    ('#20756D', Color(0xFF20756D)),
    ('#B3682D', Color(0xFFB3682D)),
    ('#4A90B8', Color(0xFF4A90B8)),
  ];

  @override
  void initState() {
    super.initState();
    _privacy = widget.state.preferredPostPrivacy;
  }

  @override
  void dispose() {
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      // Giữ ảnh gốc nguyên bản (không nén, không resize)
      final xfile = await pickSmartCookImage(context, _picker, source: source);
      if (xfile == null || !mounted) return;
      final bytes = await SmartCookMediaCache.cacheXFile(xfile);
      if (!mounted) return;
      setState(() {
        _imageFile = xfile;
        _imageBytes = bytes;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Không thể chọn ảnh: $e');
    }
  }

  Future<void> _submit() async {
    final text = _captionCtrl.text.trim();
    if (text.isEmpty && _imageFile == null) {
      setState(() => _error = 'Hãy chọn ảnh hoặc nhập nội dung cho Tin của bạn.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.state.addStory(
        content: text.isEmpty ? null : text,
        imageFile: _imageFile,
        backgroundColor: _selectedBgHex,
        privacy: _privacy,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final selectedColor = _bgOptions
        .firstWhere((e) => e.$1 == _selectedBgHex, orElse: () => _bgOptions.first)
        .$2;

    return AnimatedPadding(
      duration: context.scMotion.ms(140),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.90),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(color: c.divider, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('Thêm vào Tin (24 giờ)', style: t.h2),
                    const Spacer(),
                    IconButton(
                      onPressed: _submitting ? null : () => Navigator.pop(context, false),
                      icon: const SmartCookSvgIcon('close', size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Tin sẽ hiển thị trong 24 giờ và tự hết hạn sau đó.',
                  style: t.bodySmall,
                ),
                const SizedBox(height: 14),

                // Khung xem trước Story
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    height: 230,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [selectedColor, selectedColor.withValues(alpha: 0.78)],
                      ),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_imageBytes != null)
                          Image.memory(_imageBytes!, fit: BoxFit.cover),
                        if (_imageBytes != null)
                          Container(color: Colors.black.withValues(alpha: 0.25)),
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: TextField(
                              controller: _captionCtrl,
                              autocorrect: false,
                              maxLines: 5,
                              minLines: 1,
                              enableSuggestions: false,
                              textAlign: TextAlign.center,
                              textCapitalization: TextCapitalization.sentences,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Chia sẻ khoảnh khắc bếp núc...',
                                hintStyle: TextStyle(color: Colors.white70, fontSize: 16),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                              ),
                            ),
                          ),
                        ),
                        if (_imageFile != null)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: InkWell(
                              onTap: () => setState(() {
                                _imageFile = null;
                                _imageBytes = null;
                              }),
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: SmartCookSvgIcon('close', size: 16, color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Chọn ảnh gốc + màu nền
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _submitting ? null : () => _pickImage(ImageSource.gallery),
                      icon: SmartCookSvgIcon('image', size: 18, color: c.primary),
                      label: const Text('Thư viện'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _submitting ? null : () => _pickImage(ImageSource.camera),
                      icon: SmartCookSvgIcon('camera', size: 18, color: c.primary),
                      label: const Text('Chụp ảnh'),
                    ),
                    const Spacer(),
                    if (_imageFile == null)
                      Row(
                        children: _bgOptions.map((opt) {
                          final active = opt.$1 == _selectedBgHex;
                          return GestureDetector(
                            onTap: () => setState(() => _selectedBgHex = opt.$1),
                            child: Container(
                              width: 24,
                              height: 24,
                              margin: const EdgeInsets.only(left: 5),
                              decoration: BoxDecoration(
                                color: opt.$2,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: active ? c.textPrimary : Colors.white,
                                  width: active ? 2.5 : 1.2,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Quyền riêng tư cho Tin
                Text('Quyền riêng tư của Tin', style: t.label),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _PrivacyOptionPill(
                        label: 'Công khai',
                        icon: 'globe',
                        selected: _privacy == 'Công khai',
                        onTap: () => setState(() => _privacy = 'Công khai'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _PrivacyOptionPill(
                        label: 'Chỉ mình tôi',
                        icon: 'lock',
                        selected: _privacy == 'Chỉ mình tôi',
                        onTap: () => setState(() => _privacy = 'Chỉ mình tôi'),
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: t.caption.copyWith(color: c.error)),
                ],
                const SizedBox(height: 16),
                SmartCookButton(
                  label: 'Đăng vào Tin',
                  icon: 'send',
                  loading: _submitting,
                  onPressed: _submitting ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyOptionPill extends StatelessWidget {
  const _PrivacyOptionPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? c.primarySoft : c.surfaceSecondary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? c.primary : c.divider),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SmartCookSvgIcon(
              icon,
              size: 16,
              color: selected ? c.primaryDeep : c.textSecondary,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: t.label.copyWith(
                color: selected ? c.primaryDeep : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Màn hình xem Tin toàn màn hình giống Facebook/Instagram Stories.
class StoryViewerScreen extends StatefulWidget {
  const StoryViewerScreen({
    super.key,
    required this.state,
    required this.stories,
    this.initialIndex = 0,
    this.onAuthorTap,
  });

  final AppState state;
  final List<StoryItem> stories;
  final int initialIndex;
  final void Function(String authorId, String authorName)? onAuthorTap;

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen> {
  late final PageController _pageCtrl;
  late List<StoryItem> _items;
  late int _index;

  @override
  void initState() {
    super.initState();
    _items = List<StoryItem>.from(widget.stories);
    _index = widget.initialIndex.clamp(0, (_items.length - 1).clamp(0, 1 << 20));
    _pageCtrl = PageController(initialPage: _index);
    if (_items.isNotEmpty) {
      widget.state.markStoryViewed(_items[_index]);
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  Color _parseColor(String? hex) {
    if (hex == null || !hex.startsWith('#') || hex.length != 7) {
      return const Color(0xFF2D6A4F);
    }
    final val = int.tryParse(hex.substring(1), radix: 16);
    if (val == null) return const Color(0xFF2D6A4F);
    return Color(0xFF000000 | val);
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
    return '${diff.inHours} giờ trước';
  }

  Future<void> _deleteCurrent() async {
    final current = _items[_index];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa Tin này?'),
        content: const Text('Tin sẽ bị xóa khỏi trang cá nhân và cộng đồng ngay lập tức.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.state.deleteStory(current);
    if (!mounted) return;
    setState(() {
      _items.removeAt(_index);
      if (_index >= _items.length && _items.isNotEmpty) {
        _index = _items.length - 1;
      }
    });
    if (_items.isEmpty) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return const Scaffold(backgroundColor: Colors.black, body: SizedBox.shrink());
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageCtrl,
              itemCount: _items.length,
              onPageChanged: (idx) {
                setState(() => _index = idx);
                widget.state.markStoryViewed(_items[idx]);
              },
              itemBuilder: (_, idx) {
                final story = _items[idx];
                final bg = _parseColor(story.backgroundColor);
                return GestureDetector(
                  onTapUp: (details) {
                    final width = context.size?.width ?? MediaQuery.sizeOf(context).width;
                    if (details.localPosition.dx < width * 0.32 && _index > 0) {
                      _pageCtrl.previousPage(
                        duration: context.scMotion.ms(220),
                        curve: Curves.easeOut,
                      );
                    } else if (details.localPosition.dx > width * 0.68) {
                      if (_index < _items.length - 1) {
                        _pageCtrl.nextPage(
                          duration: context.scMotion.ms(220),
                          curve: Curves.easeOut,
                        );
                      } else {
                        Navigator.pop(context);
                      }
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [bg, bg.withValues(alpha: 0.72)],
                      ),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (story.imageUrl != null && story.imageUrl!.isNotEmpty)
                          SmartCookFoodImage(
                            imagePath: story.imageUrl!,
                            title: story.authorName,
                            borderRadius: 0,
                            fit: BoxFit.contain,
                          ),
                        if (story.content != null && story.content!.isNotEmpty)
                          Align(
                            alignment: story.imageUrl != null
                                ? Alignment.bottomCenter
                                : Alignment.center,
                            child: Container(
                              width: double.infinity,
                              margin: const EdgeInsets.fromLTRB(20, 20, 20, 44),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                              decoration: BoxDecoration(
                                color: story.imageUrl != null
                                    ? Colors.black.withValues(alpha: 0.56)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                story.content!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),

            // Thanh tiến trình & Thông tin tác giả
            Positioned(
              top: 10,
              left: 14,
              right: 14,
              child: Column(
                children: [
                  Row(
                    children: List.generate(_items.length, (i) {
                      return Expanded(
                        child: Container(
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i <= _index
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          final current = _items[_index];
                          if (widget.onAuthorTap != null) {
                            Navigator.pop(context);
                            widget.onAuthorTap!(current.authorId, current.authorName);
                          }
                        },
                        child: Row(
                          children: [
                            SmartCookAvatar(
                              name: _items[_index].authorName,
                              imagePath: _items[_index].authorAvatarUrl,
                              size: 38,
                              radius: 19,
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _items[_index].authorName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Row(
                                  children: [
                                    Text(
                                      _timeAgo(_items[_index].createdAt),
                                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                                    ),
                                    const Text('  •  ', style: TextStyle(color: Colors.white70, fontSize: 12)),
                                    SmartCookSvgIcon(
                                      _items[_index].isPrivate ? 'lock' : 'globe',
                                      size: 12,
                                      color: Colors.white70,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _items[_index].privacy,
                                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (_items[_index].isOwner ||
                          _items[_index].authorId == widget.state.currentUserId)
                        IconButton(
                          onPressed: _deleteCurrent,
                          icon: const SmartCookSvgIcon('trash', size: 19, color: Colors.white),
                        ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const SmartCookSvgIcon('close', size: 22, color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
