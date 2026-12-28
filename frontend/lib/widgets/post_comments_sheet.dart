import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../services/engagement_api.dart';
import '../services/image_capture.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'horizontal_bar.dart';
import 'liquid_glass.dart';
import 'reaction_bar.dart';
import 'sc_icon.dart';

/// Danh sách bình luận hỗ trợ gom nhóm trả lời (reply) dưới từng bình luận gốc.
/// Cả chủ sở hữu bài viết lẫn mọi người dùng khác đều có thể bấm "Trả lời".
class PostCommentsThread extends StatelessWidget {
  const PostCommentsThread({
    super.key,
    required this.post,
    required this.comments,
    required this.onReplyTap,
    this.onPinTap,
    this.onReactTap,
    this.onDeleteTap,
    this.currentUserId,
    this.shrinkWrap = false,
    this.physics,
    this.emptyText = 'Chưa có bình luận nào. Hãy là người đầu tiên!',
  });

  final CommunityPost post;
  final List<PostComment> comments;
  final ValueChanged<PostComment> onReplyTap;
  final ValueChanged<PostComment>? onPinTap;
  final void Function(PostComment comment, String reaction)? onReactTap;
  final ValueChanged<PostComment>? onDeleteTap;
  final String? currentUserId;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final String emptyText;

  bool _isOwnerComment(PostComment cm) {
    if (cm.isPostAuthor) return true;
    if (post.authorId != null && cm.authorId != null && post.authorId == cm.authorId) {
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.scText;
    if (comments.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(child: Text(emptyText, style: t.bodySmall)),
      );
    }

    final topLevel = <PostComment>[];
    final repliesByParent = <String, List<PostComment>>{};
    final knownIds = comments.map((e) => e.id).toSet();

    for (final cm in comments) {
      final pid = cm.parentId;
      if (pid != null && pid.isNotEmpty && knownIds.contains(pid)) {
        repliesByParent.putIfAbsent(pid, () => []).add(cm);
      } else {
        topLevel.add(cm);
      }
    }
    topLevel.sort((a, b) {
      final pb = EngagementApi.metaForComment(b.id).pinned ? 1 : 0;
      final pa = EngagementApi.metaForComment(a.id).pinned ? 1 : 0;
      return pb.compareTo(pa);
    });

    return ListView.separated(
      shrinkWrap: shrinkWrap,
      physics: physics,
      itemCount: topLevel.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final parent = topLevel[idx];
        final replies = repliesByParent[parent.id] ?? const <PostComment>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CommentBubble(
              comment: parent,
              isPostAuthor: _isOwnerComment(parent),
              isReply: false,
              canPin: post.isOwner && onPinTap != null,
              canDelete: onDeleteTap != null &&
                  (post.isOwner || (currentUserId != null && currentUserId == parent.authorId)),
              onReplyTap: () => onReplyTap(parent),
              onPinTap: onPinTap == null ? null : () => onPinTap!(parent),
              onReactTap: onReactTap == null ? null : (r) => onReactTap!(parent, r),
              onDeleteTap: onDeleteTap == null ? null : () => onDeleteTap!(parent),
            ),
            if (replies.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 18, top: 8),
                child: Container(
                  padding: const EdgeInsets.only(left: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: context.scColors.divider, width: 2),
                    ),
                  ),
                  child: Column(
                    children: [
                      for (int rIdx = 0; rIdx < replies.length; rIdx++) ...[
                        if (rIdx > 0) const SizedBox(height: 8),
                        _CommentBubble(
                          comment: replies[rIdx],
                          isPostAuthor: _isOwnerComment(replies[rIdx]),
                          isReply: true,
                          canPin: false,
                          canDelete: onDeleteTap != null &&
                              (post.isOwner || (currentUserId != null && currentUserId == replies[rIdx].authorId)),
                          onReplyTap: () => onReplyTap(replies[rIdx]),
                          onReactTap: onReactTap == null ? null : (r) => onReactTap!(replies[rIdx], r),
                          onDeleteTap: onDeleteTap == null ? null : () => onDeleteTap!(replies[rIdx]),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CommentBubble extends StatelessWidget {
  const _CommentBubble({
    required this.comment,
    required this.isPostAuthor,
    required this.isReply,
    required this.onReplyTap,
    this.canPin = false,
    this.canDelete = false,
    this.onPinTap,
    this.onReactTap,
    this.onDeleteTap,
  });

  final PostComment comment;
  final bool isPostAuthor;
  final bool isReply;
  final VoidCallback onReplyTap;
  final bool canPin;
  final bool canDelete;
  final VoidCallback? onPinTap;
  final ValueChanged<String>? onReactTap;
  final VoidCallback? onDeleteTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final meta = EngagementApi.metaForComment(comment.id);
    return SmartCookCard(
      padding: EdgeInsets.all(isReply ? 10 : 12),
      borderRadius: 14,
      backgroundColor: meta.pinned
          ? c.primarySoft.withValues(alpha: 0.35)
          : (isReply ? c.surfaceSecondary : c.background),
      borderColor: meta.pinned ? c.primary.withValues(alpha: 0.4) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmartCookAvatar(
                name: comment.author,
                imagePath: comment.authorAvatarUrl,
                size: isReply ? 24 : 28,
                radius: isReply ? 8 : 10,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      comment.author,
                      style: t.label.copyWith(color: c.primary, fontSize: 13),
                    ),
                    if (isPostAuthor)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Tác giả',
                          style: t.caption.copyWith(
                            color: c.primaryDeep,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (meta.pinned)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: c.accent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Đã ghim',
                          style: t.caption.copyWith(
                            color: c.accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Text(comment.timeAgo, style: t.caption),
            ],
          ),
          if (comment.content.trim().isNotEmpty ||
              (comment.replyToAuthor != null && comment.replyToAuthor!.isNotEmpty)) ...[
            const SizedBox(height: 6),
            if (comment.replyToAuthor != null && comment.replyToAuthor!.isNotEmpty)
              Text.rich(
                TextSpan(
                  style: t.bodyMedium,
                  children: [
                    TextSpan(
                      text: '@${comment.replyToAuthor} ',
                      style: t.bodyMedium.copyWith(
                        color: c.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(text: comment.content),
                  ],
                ),
              )
            else
              Text(comment.content, style: t.bodyMedium),
          ],
          if (comment.hasImages) ...[
            const SizedBox(height: 8),
            _CommentImageStrip(
              imageUrls: comment.imageUrls,
              authorName: comment.author,
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              InkWell(
                onTap: onReplyTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    'Trả lời',
                    style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (onReactTap != null)
                PopupMenuButton<String>(
                  tooltip: 'Thả cảm xúc bình luận',
                  onSelected: onReactTap,
                  itemBuilder: (_) => ReactionCatalog.all
                      .map(
                        (r) => PopupMenuItem<String>(
                          value: r.key,
                          child: Row(
                            children: [
                              ReactionIconWidget(r.key, size: 18),
                              const SizedBox(width: 8),
                              Text(r.label),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (meta.myReaction != null) ...[
                          ReactionIconWidget(meta.myReaction!, size: 14),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          meta.totalReactions > 0
                              ? 'Cảm xúc (${meta.totalReactions})'
                              : 'Thả cảm xúc',
                          style: t.caption.copyWith(
                            color: meta.myReaction != null ? c.primary : c.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (canPin && onPinTap != null)
                InkWell(
                  onTap: onPinTap,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      meta.pinned ? 'Bỏ ghim' : 'Ghim',
                      style: t.caption.copyWith(color: c.accent, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              if (canDelete && onDeleteTap != null)
                InkWell(
                  onTap: onDeleteTap,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      'Xóa',
                      style: t.caption.copyWith(color: c.error, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Banner hiển thị khi người dùng đang chọn trả lời một bình luận cụ thể.
class ReplyingToBanner extends StatelessWidget {
  const ReplyingToBanner({
    super.key,
    required this.authorName,
    required this.onCancel,
  });

  final String authorName;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: c.primarySoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Đang trả lời @$authorName',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.caption.copyWith(
                color: c.primaryDeep,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          GestureDetector(
            onTap: onCancel,
            child: SmartCookSvgIcon('close', size: 15, color: c.primaryDeep),
          ),
        ],
      ),
    );
  }
}

/// Mở bottom sheet Bình luận & Trả lời dùng chung cho Cộng đồng và Trang cá nhân.
Future<void> showPostCommentsBottomSheet({
  required BuildContext context,
  required AppState state,
  required CommunityPost post,
  VoidCallback? onChanged,
}) async {
  await SmartCookBottomSheet.show<void>(
    context: context,
    builder: (_) => _PostCommentsSheetContent(
      state: state,
      post: post,
      onChanged: onChanged,
    ),
  );
}

class _PostCommentsSheetContent extends StatefulWidget {
  const _PostCommentsSheetContent({
    required this.state,
    required this.post,
    this.onChanged,
  });

  final AppState state;
  final CommunityPost post;
  final VoidCallback? onChanged;

  @override
  State<_PostCommentsSheetContent> createState() => _PostCommentsSheetContentState();
}

class _PostCommentsSheetContentState extends State<_PostCommentsSheetContent> {
  final TextEditingController _commentCtrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late final EngagementApi _engagement = EngagementApi(widget.state.api);
  final List<XFile> _selectedImages = [];
  PostComment? _replyingTo;
  bool _loading = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (widget.state.api.isConfigured) {
      _loadComments();
    }
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    setState(() => _loading = true);
    try {
      final parsed = await _engagement.getCommentsWithMeta(widget.post.id);
      widget.post.commentsList
        ..clear()
        ..addAll(parsed);
      widget.post.comments = parsed.length;
      widget.onChanged?.call();
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final text = _commentCtrl.text.trim();
    if ((text.isEmpty && _selectedImages.isEmpty) || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.state.addComment(
        widget.post.id,
        text,
        parentId: _replyingTo?.id,
        targetPost: widget.post,
        imageFiles: List<XFile>.from(_selectedImages),
      );
      _commentCtrl.clear();
      _selectedImages.clear();
      _replyingTo = null;
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return SmartCookGlassSheetContainer(
      maxHeightFactor: 0.72,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            Row(
              children: [
                Text('Bình luận', style: t.h2),
                const SizedBox(width: 8),
                ScTag('${widget.post.comments}'),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const SmartCookSvgIcon('close', size: 18),
                ),
              ],
            ),
            ListenableBuilder(
              listenable: widget.state,
              builder: (_, __) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    ReactionSummaryRow(post: widget.post),
                    const Spacer(),
                    PostReactionControl(
                      post: widget.post,
                      compact: true,
                      onSelectReaction: (r) async {
                        await widget.state.reactToPost(
                          widget.post,
                          reaction: r,
                          requireAuth: true,
                        );
                        widget.onChanged?.call();
                        if (mounted) setState(() {});
                      },
                    ),
                  ],
                ),
              ),
            ),
            Divider(color: c.divider),
            Expanded(
              child: _loading && widget.post.commentsList.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : PostCommentsThread(
                      post: widget.post,
                      comments: widget.post.commentsList,
                      currentUserId: widget.state.currentUserId,
                      onReplyTap: (cm) {
                        setState(() => _replyingTo = cm);
                        _focusNode.requestFocus();
                      },
                      onPinTap: (cm) async {
                        await _engagement.togglePinComment(widget.post.id, cm.id);
                        if (mounted) setState(() {});
                        widget.onChanged?.call();
                      },
                      onReactTap: (cm, reaction) async {
                        await _engagement.reactToComment(widget.post.id, cm.id, reaction);
                        if (mounted) setState(() {});
                      },
                      onDeleteTap: (cm) async {
                        await _engagement.deleteComment(widget.post.id, cm.id);
                        widget.post.commentsList.removeWhere((e) => e.id == cm.id || e.parentId == cm.id);
                        widget.post.comments = widget.post.commentsList.length;
                        if (mounted) setState(() {});
                        widget.onChanged?.call();
                      },
                    ),
            ),
            const SizedBox(height: 10),
            CommentComposerBar(
              controller: _commentCtrl,
              focusNode: _focusNode,
              sending: _sending,
              selectedImages: _selectedImages,
              replyingTo: _replyingTo,
              onCancelReply: () => setState(() => _replyingTo = null),
              onAddImage: (file) => setState(() => _selectedImages.add(file)),
              onRemoveImage: (idx) => setState(() {
                if (idx >= 0 && idx < _selectedImages.length) {
                  _selectedImages.removeAt(idx);
                }
              }),
              onSubmit: _submit,
            ),
          ],
        ),
    );
  }
}

/// Khung soạn bình luận chuẩn Facebook: nút `[ + ]` đính kèm ảnh (Thư viện / Camera),
/// xem trước ảnh có thể xóa, hỗ trợ gửi chỉ ảnh hoặc chữ + ảnh.
class CommentComposerBar extends StatefulWidget {
  const CommentComposerBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.selectedImages,
    required this.onAddImage,
    required this.onRemoveImage,
    required this.onSubmit,
    this.replyingTo,
    this.onCancelReply,
    this.onPickImageSource,
  });

  @visibleForTesting
  static Future<XFile?> Function(BuildContext context, ImageSource source)? debugPickOverride;

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final List<XFile> selectedImages;
  final ValueChanged<XFile> onAddImage;
  final ValueChanged<int> onRemoveImage;
  final VoidCallback onSubmit;
  final PostComment? replyingTo;
  final VoidCallback? onCancelReply;
  final Future<XFile?> Function(ImageSource source)? onPickImageSource;

  @override
  State<CommentComposerBar> createState() => _CommentComposerBarState();
}

class _CommentComposerBarState extends State<CommentComposerBar> {
  static const int _maxImages = 4;
  static const int _maxFileBytes = 25 * 1024 * 1024;
  static const Set<String> _allowedExts = {
    'jpg',
    'jpeg',
    'jfif',
    'png',
    'webp',
    'heic',
    'heif',
    'gif',
  };

  final ImagePicker _picker = ImagePicker();
  final GlobalKey _attachKey = GlobalKey();
  OverlayEntry? _menuOverlay;

  @override
  void dispose() {
    _closeAttachMenu();
    super.dispose();
  }

  void _closeAttachMenu() {
    _menuOverlay?.remove();
    _menuOverlay = null;
  }

  void _toggleAttachMenu() {
    if (widget.sending) return;
    if (_menuOverlay != null) {
      _closeAttachMenu();
      return;
    }

    final box = _attachKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (box == null || !box.attached || overlay == null) return;

    final mq = MediaQuery.of(context);
    final screen = mq.size;
    final pad = mq.padding;
    final anchorPos = box.localToGlobal(Offset.zero);
    final anchorRect = anchorPos & box.size;

    const double menuWidth = 232.0;
    const double menuHeight = 104.0;
    final left = anchorRect.left
        .clamp(12.0, math.max<double>(12.0, screen.width - menuWidth - 12.0))
        .toDouble();
    final preferTop = anchorRect.top - menuHeight - 8.0;
    final double top = preferTop >= (pad.top + 8.0)
        ? preferTop
        : math
            .min<double>(anchorRect.bottom + 8.0, screen.height - pad.bottom - menuHeight - 12.0)
            .clamp(pad.top + 8.0, math.max<double>(pad.top + 8.0, screen.height - menuHeight - 12.0))
            .toDouble();

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeAttachMenu,
                onPanDown: (_) => _closeAttachMenu(),
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: menuWidth,
              child: Material(
                color: Colors.transparent,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: c.isDark ? 0.42 : 0.16),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: LiquidGlassBox(
                    key: const ValueKey('comment-attach-menu'),
                    level: LiquidGlassLevel.modal,
                    borderRadius: BorderRadius.circular(16),
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                    child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        key: const ValueKey('comment-pick-gallery'),
                        onTap: () => _pickFrom(ImageSource.gallery),
                        borderRadius: BorderRadius.circular(11),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          child: Row(
                            children: [
                              Icon(Icons.photo_library_rounded, size: 18, color: c.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Chọn ảnh từ thư viện',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.label.copyWith(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Divider(height: 1, color: c.divider.withValues(alpha: 0.6)),
                      InkWell(
                        key: const ValueKey('comment-pick-camera'),
                        onTap: () => _pickFrom(ImageSource.camera),
                        borderRadius: BorderRadius.circular(11),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          child: Row(
                            children: [
                              Icon(Icons.camera_alt_rounded, size: 18, color: c.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Chụp ảnh bằng camera',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.label.copyWith(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ),
              ),
            ),
          ],
        );
      },
    );

    overlay.insert(entry);
    _menuOverlay = entry;
  }

  Future<void> _pickFrom(ImageSource source) async {
    _closeAttachMenu();
    if (!mounted) return;
    if (widget.selectedImages.length >= _maxImages) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Mỗi bình luận đính kèm tối đa $_maxImages ảnh.')),
      );
      return;
    }

    try {
      final XFile? picked;
      if (widget.onPickImageSource != null) {
        picked = await widget.onPickImageSource!(source);
      } else if (CommentComposerBar.debugPickOverride != null) {
        picked = await CommentComposerBar.debugPickOverride!(context, source);
      } else {
        picked = await pickSmartCookImage(
          context,
          _picker,
          source: source,
          maxWidth: 1600,
          imageQuality: 88,
        );
      }
      if (picked == null || !mounted) return;

      final filename = picked.name.isNotEmpty ? picked.name : picked.path;
      final dotIdx = filename.lastIndexOf('.');
      if (dotIdx != -1) {
        final ext = filename.substring(dotIdx + 1).toLowerCase();
        if (ext.isNotEmpty && !_allowedExts.contains(ext)) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text('Định dạng ảnh .$ext chưa được hỗ trợ.')),
          );
          return;
        }
      }

      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Không đọc được dữ liệu hình ảnh vừa chọn.')),
        );
        return;
      }
      if (bytes.length > _maxFileBytes) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Ảnh bình luận vượt quá giới hạn 25MB.')),
        );
        return;
      }

      widget.onAddImage(picked);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Không thể chọn ảnh: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.replyingTo != null)
          ReplyingToBanner(
            authorName: widget.replyingTo!.author,
            onCancel: widget.onCancelReply ?? () {},
          ),
        if (widget.selectedImages.isNotEmpty) ...[
          SmartCookHorizontalStrip(
            key: const ValueKey('comment-selected-previews'),
            height: 76,
            spacing: 8,
            itemCount: widget.selectedImages.length,
            itemBuilder: (_, idx) => _CommentPendingThumb(
              key: ValueKey('comment-preview-item-$idx'),
              index: idx,
              file: widget.selectedImages[idx],
              enabled: !widget.sending,
              onRemove: () => widget.onRemoveImage(idx),
            ),
          ),
          if (widget.sending)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(strokeWidth: 2, color: c.primary),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Đang tải ảnh lên...',
                    style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            )
          else
            const SizedBox(height: 8),
        ],
        ListenableBuilder(
          listenable: widget.controller,
          builder: (_, __) {
            final hasContent =
                widget.controller.text.trim().isNotEmpty || widget.selectedImages.isNotEmpty;
            final canSubmit = !widget.sending && hasContent;

            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                InkWell(
                  key: const ValueKey('comment-attach-btn'),
                  onTap: widget.sending ? null : _toggleAttachMenu,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    key: _attachKey,
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.selectedImages.isNotEmpty ? c.primarySoft : c.surfaceSecondary,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: widget.selectedImages.isNotEmpty
                            ? c.primary.withValues(alpha: 0.45)
                            : c.divider,
                      ),
                    ),
                    child: Icon(
                      Icons.add_rounded,
                      size: 22,
                      color: widget.selectedImages.isNotEmpty ? c.primary : c.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const ValueKey('comment-input-field'),
                    controller: widget.controller,
                    focusNode: widget.focusNode,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.sentences,
                    style: t.bodyMedium,
                    decoration: InputDecoration(
                      hintText: widget.replyingTo != null
                          ? 'Viết phản hồi cho @${widget.replyingTo!.author}...'
                          : 'Viết bình luận...',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onSubmitted: (_) {
                      if (canSubmit) widget.onSubmit();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  key: const ValueKey('comment-submit-btn'),
                  onTap: widget.sending ? null : widget.onSubmit,
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: canSubmit ? c.primary : c.surfaceSecondary,
                      borderRadius: BorderRadius.circular(14),
                      border: canSubmit ? null : Border.all(color: c.divider),
                    ),
                    child: Center(
                      child: widget.sending
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.buttonPrimaryFg,
                              ),
                            )
                          : SmartCookSvgIcon(
                              'send',
                              color: canSubmit ? c.buttonPrimaryFg : c.textSecondary,
                              size: 18,
                            ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CommentPendingThumb extends StatefulWidget {
  const _CommentPendingThumb({
    super.key,
    required this.index,
    required this.file,
    required this.enabled,
    required this.onRemove,
  });

  final int index;
  final XFile file;
  final bool enabled;
  final VoidCallback onRemove;

  @override
  State<_CommentPendingThumb> createState() => _CommentPendingThumbState();
}

class _CommentPendingThumbState extends State<_CommentPendingThumb> {
  late Future<Uint8List> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _bytesFuture = widget.file.readAsBytes();
  }

  @override
  void didUpdateWidget(covariant _CommentPendingThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file != widget.file) {
      _bytesFuture = widget.file.readAsBytes();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    return SizedBox(
      width: 72,
      height: 72,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                color: c.surfaceSecondary,
                child: FutureBuilder<Uint8List>(
                  future: _bytesFuture,
                  builder: (_, snap) {
                    if (snap.hasData && snap.data!.isNotEmpty) {
                      return Image.memory(
                        snap.data!,
                        cacheWidth: 200,
                        cacheHeight: 200,
                        fit: BoxFit.cover,
                      );
                    }
                    return Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: c.primary),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          if (widget.enabled)
            Positioned(
              top: 3,
              right: 3,
              child: InkWell(
                key: ValueKey('comment-remove-img-${widget.index}'),
                onTap: widget.onRemove,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.70),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(Icons.close_rounded, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CommentImageStrip extends StatelessWidget {
  const _CommentImageStrip({
    required this.imageUrls,
    required this.authorName,
  });

  final List<String> imageUrls;
  final String authorName;

  @override
  Widget build(BuildContext context) {
    if (imageUrls.length == 1) {
      final img = imageUrls.first;
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 228),
        child: InkWell(
          onTap: () => showCommentImagesViewer(context, imageUrls, initialIndex: 0),
          borderRadius: BorderRadius.circular(12),
          child: SmartCookFoodImage(
            key: const ValueKey('comment-bubble-image-0'),
            imagePath: img,
            imageBytes: EngagementApi.localCommentImageBytes[img],
            title: 'Ảnh bình luận từ $authorName',
            width: 228,
            height: 148,
            borderRadius: 12,
            fit: BoxFit.cover,
          ),
        ),
      );
    }

    return SmartCookHorizontalStrip(
      height: 102,
      spacing: 8,
      itemCount: imageUrls.length,
      itemBuilder: (_, idx) {
        final img = imageUrls[idx];
        return InkWell(
          onTap: () => showCommentImagesViewer(context, imageUrls, initialIndex: idx),
          borderRadius: BorderRadius.circular(12),
          child: SmartCookFoodImage(
            key: ValueKey('comment-bubble-image-$idx'),
            imagePath: img,
            imageBytes: EngagementApi.localCommentImageBytes[img],
            title: 'Ảnh bình luận từ $authorName',
            width: 102,
            height: 102,
            borderRadius: 12,
            fit: BoxFit.cover,
          ),
        );
      },
    );
  }
}

/// Xem phóng to ảnh bình luận với thao tác vuốt chuyển ảnh và chụm tay phóng to/thu nhỏ.
void showCommentImagesViewer(
  BuildContext context,
  List<String> imageUrls, {
  int initialIndex = 0,
}) {
  if (imageUrls.isEmpty) return;
  showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (ctx) => _CommentImagesViewerDialog(
      imageUrls: imageUrls,
      initialIndex: initialIndex.clamp(0, imageUrls.length - 1),
    ),
  );
}

class _CommentImagesViewerDialog extends StatefulWidget {
  const _CommentImagesViewerDialog({
    required this.imageUrls,
    required this.initialIndex,
  });

  final List<String> imageUrls;
  final int initialIndex;

  @override
  State<_CommentImagesViewerDialog> createState() => _CommentImagesViewerDialogState();
}

class _CommentImagesViewerDialogState extends State<_CommentImagesViewerDialog> {
  late final PageController _pageCtrl = PageController(initialPage: widget.initialIndex);
  late int _current = widget.initialIndex;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageCtrl,
              itemCount: widget.imageUrls.length,
              onPageChanged: (i) => setState(() => _current = i),
              itemBuilder: (_, idx) {
                final img = widget.imageUrls[idx];
                return Center(
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: SmartCookFoodImage(
                      imagePath: img,
                      imageBytes: EngagementApi.localCommentImageBytes[img],
                      title: 'Ảnh bình luận',
                      borderRadius: 0,
                      fit: BoxFit.contain,
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  if (widget.imageUrls.length > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${_current + 1}/${widget.imageUrls.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    style: IconButton.styleFrom(backgroundColor: Colors.black54),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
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
