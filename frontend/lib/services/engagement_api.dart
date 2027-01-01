import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../models/app_models.dart';
import 'api_service.dart';

/// Siêu dữ liệu bổ sung cho bài viết cộng đồng (loại bài, lượt chia sẻ, video, bình chọn).
class PostExtraMeta {
  PostExtraMeta({
    this.postType = 'post',
    this.shares = 0,
    this.videoUrl,
    this.voteCount = 0,
    this.voted = false,
  });

  String postType;
  int shares;
  String? videoUrl;
  int voteCount;
  bool voted;

  String get postTypeLabel => switch (postType) {
        'recipe' => 'Công thức',
        'menu' => 'Thực đơn',
        'question' => 'Hỏi đáp & Giải cứu',
        'video' => 'Video nấu ăn',
        _ => 'Kinh nghiệm & Thành phẩm',
      };
}

class CommentExtraMeta {
  CommentExtraMeta({
    this.pinned = false,
    this.myReaction,
    Map<String, int>? reactions,
  }) : reactions = Map<String, int>.from(reactions ?? const {});

  bool pinned;
  String? myReaction;
  Map<String, int> reactions;

  int get totalReactions => reactions.values.fold(0, (a, b) => a + b);
}

class CookingChallenge {
  CookingChallenge({
    required this.id,
    required this.title,
    required this.description,
    required this.targetCount,
    required this.badgeName,
    required this.badgeIcon,
    required this.startDate,
    required this.endDate,
    this.participantsCount = 0,
    this.joined = false,
    this.progress = 0,
    this.completed = false,
  });

  final String id;
  final String title;
  final String description;
  final int targetCount;
  final String badgeName;
  final String badgeIcon;
  final String startDate;
  final String endDate;
  int participantsCount;
  bool joined;
  int progress;
  bool completed;

  factory CookingChallenge.fromJson(Map<String, dynamic> j) => CookingChallenge(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        description: j['description']?.toString() ?? '',
        targetCount: (j['targetCount'] as num?)?.toInt() ?? 3,
        badgeName: j['badgeName']?.toString() ?? 'Đầu bếp SmartCook',
        badgeIcon: j['badgeIcon']?.toString() ?? 'badge-check',
        startDate: j['startDate']?.toString() ?? '',
        endDate: j['endDate']?.toString() ?? '',
        participantsCount: (j['participantsCount'] as num?)?.toInt() ?? 0,
        joined: j['joined'] == true,
        progress: (j['progress'] as num?)?.toInt() ?? 0,
        completed: j['completed'] == true,
      );
}

class EarnedBadge {
  EarnedBadge({required this.id, required this.name, required this.icon, required this.earnedAt});
  final String id;
  final String name;
  final String icon;
  final String earnedAt;

  factory EarnedBadge.fromJson(Map<String, dynamic> j) => EarnedBadge(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        icon: j['icon']?.toString() ?? 'badge-check',
        earnedAt: j['earnedAt']?.toString() ?? '',
      );
}

class KitchenDiaryEntry {
  KitchenDiaryEntry({
    required this.id,
    required this.dishName,
    this.note = '',
    this.imageUrl,
    this.rating = 5,
    required this.cookedDate,
  });

  final String id;
  final String dishName;
  final String note;
  final String? imageUrl;
  final int rating;
  final String cookedDate;

  factory KitchenDiaryEntry.fromJson(Map<String, dynamic> j) => KitchenDiaryEntry(
        id: j['id']?.toString() ?? '',
        dishName: j['dishName']?.toString() ?? '',
        note: j['note']?.toString() ?? '',
        imageUrl: j['imageUrl']?.toString(),
        rating: (j['rating'] as num?)?.toInt() ?? 5,
        cookedDate: j['cookedDate']?.toString() ?? '',
      );
}

class CookTogetherAlbumItem {
  CookTogetherAlbumItem({
    required this.userId,
    required this.userName,
    this.avatarUrl,
    this.imageUrl,
    this.note = '',
  });

  final String userId;
  final String userName;
  final String? avatarUrl;
  final String? imageUrl;
  final String note;

  factory CookTogetherAlbumItem.fromJson(Map<String, dynamic> j, {String? baseUrl}) {
    return CookTogetherAlbumItem(
      userId: j['userId']?.toString() ?? '',
      userName: j['userName']?.toString() ?? 'Thành viên SmartCook',
      avatarUrl: ApiService.resolveServerMediaUrl(j['avatarUrl']?.toString(), baseUrl: baseUrl),
      imageUrl: ApiService.resolveServerMediaUrl(j['imageUrl']?.toString(), baseUrl: baseUrl),
      note: j['note']?.toString() ?? '',
    );
  }
}

class CookTogetherEvent {
  CookTogetherEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.dishName,
    required this.startAt,
    required this.hostName,
    this.participantsCount = 0,
    this.joined = false,
    List<CookTogetherAlbumItem>? album,
  }) : album = List<CookTogetherAlbumItem>.from(album ?? const []);

  final String id;
  final String title;
  final String description;
  final String dishName;
  final String startAt;
  final String hostName;
  int participantsCount;
  bool joined;
  List<CookTogetherAlbumItem> album;

  factory CookTogetherEvent.fromJson(Map<String, dynamic> j, {String? baseUrl}) => CookTogetherEvent(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        description: j['description']?.toString() ?? '',
        dishName: j['dishName']?.toString() ?? '',
        startAt: j['startAt']?.toString() ?? '',
        hostName: j['hostName']?.toString() ?? 'SmartCook',
        participantsCount: (j['participantsCount'] as num?)?.toInt() ?? 0,
        joined: j['joined'] == true,
        album: (j['album'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map((a) => CookTogetherAlbumItem.fromJson(a, baseUrl: baseUrl))
            .toList(),
      );
}

class BlockedUserInfo {
  BlockedUserInfo({required this.userId, required this.fullName, this.avatarUrl, this.blockedAt = ''});
  final String userId;
  final String fullName;
  final String? avatarUrl;
  final String blockedAt;

  factory BlockedUserInfo.fromJson(Map<String, dynamic> j, {String? baseUrl}) => BlockedUserInfo(
        userId: j['userId']?.toString() ?? '',
        fullName: j['fullName']?.toString() ?? 'Người dùng SmartCook',
        avatarUrl: ApiService.resolveServerMediaUrl(j['avatarUrl']?.toString(), baseUrl: baseUrl),
        blockedAt: j['blockedAt']?.toString() ?? '',
      );
}

class MyCommentEntry {
  MyCommentEntry({
    required this.id,
    this.postId,
    required this.postTitle,
    required this.content,
    this.pinned = false,
    required this.createdAt,
  });

  final String id;
  final String? postId;
  final String postTitle;
  final String content;
  final bool pinned;
  final String createdAt;

  factory MyCommentEntry.fromJson(Map<String, dynamic> j) => MyCommentEntry(
        id: j['id']?.toString() ?? '',
        postId: j['postId']?.toString(),
        postTitle: j['postTitle']?.toString() ?? 'Bài viết cộng đồng',
        content: j['content']?.toString() ?? '',
        pinned: j['pinned'] == true,
        createdAt: j['createdAt']?.toString() ?? '',
      );
}

class PublicCollectionInfo {
  PublicCollectionInfo({
    required this.id,
    required this.name,
    required this.description,
    required this.authorName,
    required this.recipeIds,
  });

  final String id;
  final String name;
  final String description;
  final String authorName;
  final List<String> recipeIds;

  factory PublicCollectionInfo.fromJson(Map<String, dynamic> j) => PublicCollectionInfo(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Bộ sưu tập',
        description: j['description']?.toString() ?? '',
        authorName: j['authorName']?.toString() ?? 'Đầu bếp SmartCook',
        recipeIds: (j['recipeIds'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      );
}

/// Service độc lập cho tính năng Cộng đồng mở rộng (Mục 9), Thông báo (Mục 10) & Bảo mật (Mục 11).
/// Tự động dùng dữ liệu Demo mượt mà khi chạy offline (`!api.isConfigured`).
class EngagementApi {
  EngagementApi(this.api, {http.Client? client}) : _client = client ?? api.client;

  final ApiService api;
  final http.Client _client;

  // Bộ nhớ tạm chia sẻ giữa các màn hình & fallback chế độ Demo
  static final Map<String, PostExtraMeta> postMetaCache = {};
  static final Map<String, CommentExtraMeta> commentMetaCache = {};
  static final Map<String, Uint8List> localCommentImageBytes = {};
  static final Set<String> demoHiddenPostIds = {};
  static final List<BlockedUserInfo> demoBlockedUsers = [];
  static final List<KitchenDiaryEntry> demoDiary = [
    KitchenDiaryEntry(
      id: 'diary-1',
      dishName: 'Canh chua cá lóc',
      note: 'Nước dùng thanh chua vừa miệng, cà chua chín đỏ đẹp.',
      rating: 5,
      cookedDate: 'Hôm nay',
    ),
  ];
  static final List<CookingChallenge> demoChallenges = [
    CookingChallenge(
      id: 'ch-home-7',
      title: '7 ngày nấu cơm nhà',
      description: 'Nấu 7 bữa cơm nhà lành mạnh và lưu vào Nhật ký bếp để nhận huy hiệu.',
      targetCount: 7,
      badgeName: 'Đầu bếp gia đình',
      badgeIcon: 'chef-hat',
      startDate: 'Tuần này',
      endDate: 'Còn 20 ngày',
      participantsCount: 18,
    ),
    CookingChallenge(
      id: 'ch-green-3',
      title: 'Tuần lễ ăn rau xanh',
      description: 'Nấu 3 món canh hoặc món rau củ tốt cho sức khỏe cả nhà.',
      targetCount: 3,
      badgeName: 'Bếp xanh',
      badgeIcon: 'flame',
      startDate: 'Tuần này',
      endDate: 'Còn 12 ngày',
      participantsCount: 25,
    ),
  ];
  static final List<EarnedBadge> demoBadges = [];
  static final List<CookTogetherEvent> demoEvents = [
    CookTogetherEvent(
      id: 'ct-1',
      title: 'Cuối tuần nấu canh chua cùng nhau',
      description: 'Mọi người cùng nấu món canh chua và đăng ảnh thành phẩm vào album chung.',
      dishName: 'Canh chua cá',
      startAt: 'Chủ nhật 10:00',
      hostName: 'Cộng đồng SmartCook',
      participantsCount: 1,
      album: [
        CookTogetherAlbumItem(
          userId: 'host-1',
          userName: 'Bếp Nhà Lan',
          note: 'Vừa nấu xong nồi canh chua thơm lừng ngò gai!',
        ),
      ],
    ),
  ];
  static final Map<String, bool> demoNotifSettings = {
    'reaction': true,
    'comment': true,
    'reply': true,
    'share': true,
    'follow': true,
    'challenge': true,
    'expiry': true,
    'meal_plan': true,
  };

  Map<String, String> get _headers => {
        'Content-Type': 'application/json; charset=utf-8',
        if (api.accessToken != null) 'Authorization': 'Bearer ${api.accessToken}',
        if (api.baseUrl.toLowerCase().contains('ngrok'))
          'ngrok-skip-browser-warning': 'true',
      };

  static PostExtraMeta metaForPost(String postId) =>
      postMetaCache.putIfAbsent(postId, () => PostExtraMeta());

  static CommentExtraMeta metaForComment(String commentId) =>
      commentMetaCache.putIfAbsent(commentId, () => CommentExtraMeta());

  static void capturePostMetaFromJson(Map<String, dynamic> j) {
    final id = j['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final hasMeta = j.containsKey('postType') ||
        j.containsKey('shares') ||
        j.containsKey('videoUrl') ||
        j.containsKey('voteCount') ||
        j.containsKey('voted');
    if (hasMeta) {
      final prev = postMetaCache[id];
      final rawVideo = j['videoUrl']?.toString().trim();
      postMetaCache[id] = PostExtraMeta(
        postType: j.containsKey('postType')
            ? (j['postType']?.toString().trim().isNotEmpty == true
                ? j['postType']!.toString().trim()
                : 'post')
            : (prev?.postType ?? 'post'),
        shares: j.containsKey('shares')
            ? ((j['shares'] as num?)?.toInt() ?? 0)
            : (prev?.shares ?? 0),
        videoUrl: j.containsKey('videoUrl')
            ? ((rawVideo == null || rawVideo.isEmpty) ? null : rawVideo)
            : prev?.videoUrl,
        voteCount: j.containsKey('voteCount')
            ? ((j['voteCount'] as num?)?.toInt() ?? 0)
            : (prev?.voteCount ?? 0),
        voted: j.containsKey('voted') ? (j['voted'] == true) : (prev?.voted ?? false),
      );
    }
    final rawComments = j['commentsList'];
    if (rawComments is List) {
      for (final item in rawComments) {
        if (item is Map<String, dynamic>) {
          captureCommentMetaFromJson(item);
        }
      }
    }
  }

  static CommunityPost parsePost(Map<String, dynamic> j, {String? baseUrl}) {
    capturePostMetaFromJson(j);
    return CommunityPost.fromJson(j, baseUrl: baseUrl);
  }

  static void captureCommentMetaFromJson(Map<String, dynamic> j) {
    final id = j['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final raw = j['reactions'];
    final map = <String, int>{};
    if (raw is Map) {
      for (final e in raw.entries) {
        final v = (e.value is num) ? (e.value as num).toInt() : 0;
        if (v > 0) map[e.key.toString()] = v;
      }
    }
    final myRaw = j['myReaction']?.toString().trim();
    commentMetaCache[id] = CommentExtraMeta(
      pinned: j['pinned'] == true,
      myReaction: (myRaw == null || myRaw.isEmpty) ? null : myRaw,
      reactions: map,
    );
  }

  // ---------------- Bảng tin lọc, tìm kiếm, thịnh hành, đăng kèm loại/video ----------------

  Future<({List<CommunityPost> posts, bool hasMore, int page, String? nextCursor, String? headCursor})>
      fetchFilteredPostsPage({
    String postType = 'all',
    String sort = 'latest',
    String query = '',
    bool followingOnly = false,
    int page = 0,
    int size = 10,
    String? beforeCursor,
    List<CommunityPost> fallbackPosts = const [],
  }) async {
    if (!api.isConfigured) {
      var list = fallbackPosts
          .where((p) => !p.isPrivate && !demoHiddenPostIds.contains(p.id))
          .where((p) => !demoBlockedUsers.any((b) => b.userId == p.authorId))
          .toList();
      if (postType != 'all') {
        list = list.where((p) => metaForPost(p.id).postType == postType).toList();
      }
      if (followingOnly) {
        list = list.where((p) => p.followingAuthor).toList();
      }
      final q = query.trim().toLowerCase();
      if (q.isNotEmpty) {
        list = list
            .where((p) =>
                p.text.toLowerCase().contains(q) ||
                p.author.toLowerCase().contains(q) ||
                (p.dishName?.toLowerCase().contains(q) ?? false))
            .toList();
      }
      if (sort == 'trending') {
        list.sort((a, b) {
          final sb = b.likes * 2 + b.comments * 3 + metaForPost(b.id).voteCount * 2 + metaForPost(b.id).shares * 2;
          final sa = a.likes * 2 + a.comments * 3 + metaForPost(a.id).voteCount * 2 + metaForPost(a.id).shares * 2;
          return sb.compareTo(sa);
        });
      }
      return (posts: list, hasMore: false, page: 0, nextCursor: null, headCursor: null);
    }

    final uri = Uri.parse('${api.baseUrl}/api/community/posts').replace(queryParameters: {
      'page': '$page',
      'size': '$size',
      if (beforeCursor != null && beforeCursor.isNotEmpty) 'beforeCursor': beforeCursor,
      'postType': postType,
      'sort': sort,
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (followingOnly) 'followingOnly': 'true',
    });
    final res = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không tải được bảng tin.');
    final rawList = (body['posts'] as List<dynamic>? ?? []);
    final out = <CommunityPost>[];
    final seen = <String>{};
    for (final item in rawList) {
      if (item is Map<String, dynamic>) {
        capturePostMetaFromJson(item);
        final parsed = CommunityPost.fromJson(item, baseUrl: api.baseUrl);
        if (seen.add(parsed.id)) out.add(parsed);
      }
    }
    return (
      posts: out,
      hasMore: body['hasMore'] == true,
      page: (body['page'] as num?)?.toInt() ?? page,
      nextCursor: body['nextCursor']?.toString(),
      headCursor: body['headCursor']?.toString(),
    );
  }

  Future<List<CommunityPost>> fetchFilteredPosts({
    String postType = 'all',
    String sort = 'latest',
    String query = '',
    bool followingOnly = false,
    List<CommunityPost> fallbackPosts = const [],
  }) async {
    final res = await fetchFilteredPostsPage(
      postType: postType,
      sort: sort,
      query: query,
      followingOnly: followingOnly,
      size: 20,
      fallbackPosts: fallbackPosts,
    );
    return res.posts;
  }

  Future<CommunityPost?> createTypedPost({
    required String text,
    required String postType,
    String? dishName,
    String? privacy,
    String? videoUrl,
    List<XFile> imageFiles = const [],
  }) async {
    if (!api.isConfigured) {
      final id = 'demo-${DateTime.now().microsecondsSinceEpoch}';
      postMetaCache[id] = PostExtraMeta(postType: postType, videoUrl: videoUrl);
      return null;
    }
    List<String> uploadedUrls = const [];
    if (imageFiles.isNotEmpty) {
      uploadedUrls = await api.uploadCommunityImages(imageFiles);
    }
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/community/posts'),
          headers: _headers,
          body: jsonEncode({
            'text': text,
            'postType': postType,
            'privacy': privacy ?? 'Công khai',
            if (dishName != null && dishName.trim().isNotEmpty) 'dishName': dishName.trim(),
            if (videoUrl != null && videoUrl.trim().isNotEmpty) 'videoUrl': videoUrl.trim(),
            if (uploadedUrls.isNotEmpty) 'imageUrls': uploadedUrls,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể đăng bài viết.');
    final postJson = body['post'] as Map<String, dynamic>;
    capturePostMetaFromJson(postJson);
    return CommunityPost.fromJson(postJson, baseUrl: api.baseUrl);
  }

  Future<({int shares, String link})> sharePost(String postId) async {
    final meta = metaForPost(postId);
    if (!api.isConfigured) {
      meta.shares += 1;
      return (shares: meta.shares, link: 'https://smartcook.app/posts/$postId');
    }
    final res = await _client
        .post(Uri.parse('${api.baseUrl}/api/community/posts/$postId/share'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode < 400) {
      meta.shares = (body['shares'] as num?)?.toInt() ?? (meta.shares + 1);
      return (shares: meta.shares, link: body['shareLink']?.toString() ?? 'https://smartcook.app/posts/$postId');
    }
    return (shares: meta.shares, link: 'https://smartcook.app/posts/$postId');
  }

  Future<PostExtraMeta> toggleVote(String postId) async {
    final meta = metaForPost(postId);
    if (!api.isConfigured) {
      meta.voted = !meta.voted;
      meta.voteCount = (meta.voteCount + (meta.voted ? 1 : -1)).clamp(0, 999999);
      return meta;
    }
    final res = await _client
        .post(Uri.parse('${api.baseUrl}/api/community/posts/$postId/vote'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể bình chọn.');
    meta.voted = body['voted'] == true;
    meta.voteCount = (body['voteCount'] as num?)?.toInt() ?? meta.voteCount;
    return meta;
  }

  Future<void> hidePost(String postId) async {
    demoHiddenPostIds.add(postId);
    if (!api.isConfigured) return;
    await _client
        .post(Uri.parse('${api.baseUrl}/api/community/posts/$postId/hide'), headers: _headers)
        .timeout(const Duration(seconds: 10));
  }

  Future<void> unhidePost(String postId) async {
    demoHiddenPostIds.remove(postId);
    if (!api.isConfigured) return;
    await _client
        .delete(Uri.parse('${api.baseUrl}/api/community/posts/$postId/hide'), headers: _headers)
        .timeout(const Duration(seconds: 10));
  }

  // ---------------- Bình luận nâng cao (ghim, cảm xúc, xóa, quản lý cá nhân) ----------------

  Future<List<PostComment>> getCommentsWithMeta(String postId) async {
    final raw = await api.getPostComments(postId);
    final out = <PostComment>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        captureCommentMetaFromJson(item);
        out.add(PostComment.fromJson(item, baseUrl: api.baseUrl));
      }
    }
    return out;
  }

  Future<CommentExtraMeta> togglePinComment(String postId, String commentId) async {
    final meta = metaForComment(commentId);
    if (!api.isConfigured) {
      meta.pinned = !meta.pinned;
      return meta;
    }
    final res = await _client
        .patch(Uri.parse('${api.baseUrl}/api/community/posts/$postId/comments/$commentId/pin'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể ghim bình luận.');
    if (body['comment'] is Map<String, dynamic>) {
      captureCommentMetaFromJson(body['comment'] as Map<String, dynamic>);
    }
    return metaForComment(commentId);
  }

  Future<CommentExtraMeta> reactToComment(String postId, String commentId, String reaction) async {
    final meta = metaForComment(commentId);
    if (!api.isConfigured) {
      if (meta.myReaction == reaction) {
        meta.reactions[reaction] = ((meta.reactions[reaction] ?? 1) - 1).clamp(0, 999);
        if (meta.reactions[reaction] == 0) meta.reactions.remove(reaction);
        meta.myReaction = null;
      } else {
        if (meta.myReaction != null) {
          final prev = meta.myReaction!;
          meta.reactions[prev] = ((meta.reactions[prev] ?? 1) - 1).clamp(0, 999);
          if (meta.reactions[prev] == 0) meta.reactions.remove(prev);
        }
        meta.myReaction = reaction;
        meta.reactions[reaction] = (meta.reactions[reaction] ?? 0) + 1;
      }
      return meta;
    }
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/community/posts/$postId/comments/$commentId/react'),
          headers: _headers,
          body: jsonEncode({'reaction': reaction}),
        )
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể thả cảm xúc.');
    final myR = body['myReaction']?.toString().trim();
    meta.myReaction = (myR == null || myR.isEmpty) ? null : myR;
    meta.reactions.clear();
    if (body['reactions'] is Map) {
      for (final e in (body['reactions'] as Map).entries) {
        final v = (e.value is num) ? (e.value as num).toInt() : 0;
        if (v > 0) meta.reactions[e.key.toString()] = v;
      }
    }
    return meta;
  }

  Future<void> deleteComment(String postId, String commentId) async {
    if (!api.isConfigured) return;
    final res = await _client
        .delete(Uri.parse('${api.baseUrl}/api/community/posts/$postId/comments/$commentId'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    if (res.statusCode >= 400) {
      throw Exception(_decode(res)['message'] ?? 'Không thể xóa bình luận.');
    }
  }

  Future<List<MyCommentEntry>> getMyComments() async {
    if (!api.isConfigured) return [];
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/community/my-comments'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) return [];
    return (body['comments'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(MyCommentEntry.fromJson)
        .toList();
  }

  // ---------------- Thử thách & Huy hiệu ----------------

  Future<List<CookingChallenge>> listChallenges() async {
    if (!api.isConfigured) return demoChallenges;
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/engagement/challenges'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) return demoChallenges;
    return (body['challenges'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(CookingChallenge.fromJson)
        .toList();
  }

  Future<String> joinChallenge(String id) async {
    if (!api.isConfigured) {
      for (final ch in demoChallenges.where((e) => e.id == id)) {
        if (!ch.joined) {
          ch.joined = true;
          ch.participantsCount += 1;
        }
      }
      return 'Đã tham gia thử thách!';
    }
    final res = await _client
        .post(Uri.parse('${api.baseUrl}/api/engagement/challenges/$id/join'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể tham gia.');
    return body['message']?.toString() ?? 'Đã tham gia thử thách!';
  }

  Future<String> logChallengeProgress(String id) async {
    if (!api.isConfigured) {
      for (final ch in demoChallenges.where((e) => e.id == id)) {
        ch.joined = true;
        if (ch.progress < ch.targetCount) ch.progress += 1;
        if (ch.progress >= ch.targetCount && !ch.completed) {
          ch.completed = true;
          demoBadges.add(EarnedBadge(
            id: 'badge-$id',
            name: ch.badgeName,
            icon: ch.badgeIcon,
            earnedAt: 'Vừa nhận',
          ));
          return 'Chúc mừng! Bạn đã nhận huy hiệu "${ch.badgeName}"!';
        }
        return 'Đã ghi nhận ${ch.progress}/${ch.targetCount} món.';
      }
      return 'Đã cập nhật tiến độ.';
    }
    final res = await _client
        .post(Uri.parse('${api.baseUrl}/api/engagement/challenges/$id/progress'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể cập nhật tiến độ.');
    return body['message']?.toString() ?? 'Đã ghi nhận tiến độ!';
  }

  Future<List<EarnedBadge>> listBadges() async {
    if (!api.isConfigured) return demoBadges;
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/engagement/badges'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) return [];
    return (body['badges'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(EarnedBadge.fromJson)
        .toList();
  }

  // ---------------- Nhật ký bếp ----------------

  Future<List<KitchenDiaryEntry>> listDiary() async {
    if (!api.isConfigured) return List.of(demoDiary);
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/engagement/diary'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) return [];
    return (body['entries'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(KitchenDiaryEntry.fromJson)
        .toList();
  }

  Future<KitchenDiaryEntry> addDiaryEntry(String dishName, String note, {int rating = 5}) async {
    if (!api.isConfigured) {
      final entry = KitchenDiaryEntry(
        id: 'd-${DateTime.now().microsecondsSinceEpoch}',
        dishName: dishName,
        note: note,
        rating: rating,
        cookedDate: 'Hôm nay',
      );
      demoDiary.insert(0, entry);
      return entry;
    }
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/engagement/diary'),
          headers: _headers,
          body: jsonEncode({'dishName': dishName, 'note': note, 'rating': rating}),
        )
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể lưu nhật ký.');
    return KitchenDiaryEntry.fromJson(body['entry'] as Map<String, dynamic>);
  }

  Future<void> deleteDiaryEntry(String id) async {
    demoDiary.removeWhere((e) => e.id == id);
    if (!api.isConfigured) return;
    await _client
        .delete(Uri.parse('${api.baseUrl}/api/engagement/diary/$id'), headers: _headers)
        .timeout(const Duration(seconds: 10));
  }

  // ---------------- Nấu cùng nhau + Album thành phẩm ----------------

  Future<List<CookTogetherEvent>> listCookTogether() async {
    if (!api.isConfigured) return List.of(demoEvents);
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/engagement/cook-together'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) return [];
    return (body['events'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((e) => CookTogetherEvent.fromJson(e, baseUrl: api.baseUrl))
        .toList();
  }

  Future<void> createCookTogether(String title, String dishName, String description) async {
    if (!api.isConfigured) {
      demoEvents.insert(
        0,
        CookTogetherEvent(
          id: 'ct-${DateTime.now().microsecondsSinceEpoch}',
          title: title,
          description: description,
          dishName: dishName,
          startAt: 'Hôm nay',
          hostName: 'Bạn',
          participantsCount: 1,
          joined: true,
        ),
      );
      return;
    }
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/engagement/cook-together'),
          headers: _headers,
          body: jsonEncode({'title': title, 'dishName': dishName, 'description': description}),
        )
        .timeout(const Duration(seconds: 12));
    if (res.statusCode >= 400) throw Exception(_decode(res)['message'] ?? 'Không thể tạo phòng nấu cùng.');
  }

  Future<String> joinCookTogether(String id, {String note = '', XFile? imageFile}) async {
    String? uploadedUrl;
    if (api.isConfigured && imageFile != null) {
      final urls = await api.uploadCommunityImages([imageFile]);
      if (urls.isNotEmpty) uploadedUrl = urls.first;
    }
    if (!api.isConfigured) {
      for (final ev in demoEvents.where((e) => e.id == id)) {
        ev.joined = true;
        ev.participantsCount += 1;
        ev.album.insert(
          0,
          CookTogetherAlbumItem(
            userId: 'me',
            userName: 'Bạn',
            imageUrl: imageFile?.path,
            note: note.isEmpty ? 'Đã tham gia nấu cùng!' : note,
          ),
        );
      }
      return 'Đã tham gia nấu cùng nhau!';
    }
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/engagement/cook-together/$id/join'),
          headers: _headers,
          body: jsonEncode({
            if (note.isNotEmpty) 'note': note,
            if (uploadedUrl != null) 'imageUrl': uploadedUrl,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể tham gia.');
    return body['message']?.toString() ?? 'Đã tham gia!';
  }

  // ---------------- Bộ sưu tập công khai ----------------

  Future<List<PublicCollectionInfo>> listPublicCollections() async {
    if (!api.isConfigured) {
      return [
        PublicCollectionInfo(
          id: 'pub-col-1',
          name: 'Cơm nhà 30 phút cho người bận rộn',
          description: 'Tuyển chọn các món canh, kho, xào nhanh gọn đủ chất.',
          authorName: 'Cộng đồng SmartCook',
          recipeIds: const [],
        ),
      ];
    }
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/recipes/collections/public'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) return [];
    return (body['collections'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(PublicCollectionInfo.fromJson)
        .toList();
  }

  Future<void> createPublicCollection(String name, String description) async {
    if (!api.isConfigured) return;
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/recipes/collections'),
          headers: _headers,
          body: jsonEncode({'name': name, 'description': description, 'isPublic': true}),
        )
        .timeout(const Duration(seconds: 12));
    if (res.statusCode >= 400) throw Exception(_decode(res)['message'] ?? 'Không thể tạo bộ sưu tập.');
  }

  // ---------------- Báo cáo, Chặn, Bài viết ẩn, Thông báo & Cài đặt thông báo ----------------

  Future<String> reportContent({
    required String targetType,
    required String targetId,
    required String reason,
  }) async {
    if (!api.isConfigured) return 'Đã ghi nhận báo cáo vi phạm.';
    final res = await _client
        .post(
          Uri.parse('${api.baseUrl}/api/engagement/reports'),
          headers: _headers,
          body: jsonEncode({'targetType': targetType, 'targetId': targetId, 'reason': reason}),
        )
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể gửi báo cáo.');
    return body['message']?.toString() ?? 'Đã gửi báo cáo!';
  }

  Future<List<BlockedUserInfo>> listBlockedUsers() async {
    if (!api.isConfigured) return List.of(demoBlockedUsers);
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/engagement/blocks'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) return [];
    return (body['users'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((u) => BlockedUserInfo.fromJson(u, baseUrl: api.baseUrl))
        .toList();
  }

  Future<String> blockUser(String userId, {String fullName = 'Người dùng'}) async {
    if (!demoBlockedUsers.any((u) => u.userId == userId)) {
      demoBlockedUsers.add(BlockedUserInfo(userId: userId, fullName: fullName));
    }
    if (!api.isConfigured) return 'Đã chặn $fullName.';
    final res = await _client
        .post(Uri.parse('${api.baseUrl}/api/engagement/blocks/$userId'), headers: _headers)
        .timeout(const Duration(seconds: 10));
    final body = _decode(res);
    if (res.statusCode >= 400) throw Exception(body['message'] ?? 'Không thể chặn người dùng.');
    return body['message']?.toString() ?? 'Đã chặn người dùng.';
  }

  Future<void> unblockUser(String userId) async {
    demoBlockedUsers.removeWhere((u) => u.userId == userId);
    if (!api.isConfigured) return;
    await _client
        .delete(Uri.parse('${api.baseUrl}/api/engagement/blocks/$userId'), headers: _headers)
        .timeout(const Duration(seconds: 10));
  }

  Future<List<Map<String, dynamic>>> listHiddenPosts() async {
    if (!api.isConfigured) {
      return demoHiddenPostIds
          .map((id) => {'postId': id, 'title': 'Bài viết đã ẩn', 'text': 'ID: $id'})
          .toList();
    }
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/engagement/hidden-posts'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) return [];
    return (body['hiddenPosts'] as List<dynamic>? ?? []).whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, bool>> getNotificationSettings() async {
    if (!api.isConfigured) return Map<String, bool>.from(demoNotifSettings);
    final res = await _client
        .get(Uri.parse('${api.baseUrl}/api/notifications/settings'), headers: _headers)
        .timeout(const Duration(seconds: 12));
    final body = _decode(res);
    if (res.statusCode >= 400) return Map<String, bool>.from(demoNotifSettings);
    final out = Map<String, bool>.from(demoNotifSettings);
    final raw = body['settings'];
    if (raw is Map) {
      for (final e in raw.entries) {
        if (e.value is bool) out[e.key.toString()] = e.value as bool;
      }
    }
    return out;
  }

  Future<void> saveNotificationSettings(Map<String, bool> settings) async {
    demoNotifSettings.addAll(settings);
    if (!api.isConfigured) return;
    final res = await _client
        .put(
          Uri.parse('${api.baseUrl}/api/notifications/settings'),
          headers: _headers,
          body: jsonEncode({'settings': settings}),
        )
        .timeout(const Duration(seconds: 12));
    if (res.statusCode >= 400) throw Exception(_decode(res)['message'] ?? 'Không thể lưu cài đặt.');
  }

  Future<void> markAllNotificationsRead() async {
    if (!api.isConfigured) return;
    await _client
        .post(Uri.parse('${api.baseUrl}/api/notifications/read-all'), headers: _headers)
        .timeout(const Duration(seconds: 10));
  }

  Map<String, dynamic> _decode(http.Response response) {
    if (response.bodyBytes.isEmpty) return {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }
}
