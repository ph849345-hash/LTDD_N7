import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../services/engagement_api.dart';
import '../state/app_state.dart';
import 'common.dart';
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
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.state.addComment(
        widget.post.id,
        text,
        parentId: _replyingTo?.id,
        targetPost: widget.post,
      );
      _commentCtrl.clear();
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
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.68,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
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
                        await widget.state.reactToPost(widget.post, reaction: r);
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
            if (_replyingTo != null)
              ReplyingToBanner(
                authorName: _replyingTo!.author,
                onCancel: () => setState(() => _replyingTo = null),
              ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentCtrl,
                    focusNode: _focusNode,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.sentences,
                    style: t.bodyMedium,
                    decoration: InputDecoration(
                      hintText: _replyingTo != null
                          ? 'Viết phản hồi cho @${_replyingTo!.author}...'
                          : 'Viết bình luận...',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _sending ? null : _submit,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Center(
                      child: _sending
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.buttonPrimaryFg,
                              ),
                            )
                          : SmartCookSvgIcon('send', color: c.buttonPrimaryFg, size: 18),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
