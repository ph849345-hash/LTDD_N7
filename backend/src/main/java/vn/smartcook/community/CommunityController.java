package vn.smartcook.community;

import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.time.LocalDateTime;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.Resource;
import org.springframework.core.io.UrlResource;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.engagement.EngagementService;
import vn.smartcook.profile.TheoDoiRepository;

@RestController
@RequestMapping("/api/community")
public class CommunityController {
    private static final Set<String> ALLOWED_EXTENSIONS = Set.of(
            "jpg", "jpeg", "jfif", "png", "webp", "heic", "heif", "gif",
            "mp4", "mov", "webm", "m4v"
    );
    private static final Set<String> ALLOWED_POST_TYPES = Set.of(
            "post", "recipe", "menu", "question", "video"
    );
    private static final Set<String> ALLOWED_REACTIONS = Set.of(
            "like", "love", "care", "haha", "wow", "sad", "angry"
    );

    private final BaiVietRepository postRepo;
    private final BinhLuanRepository commentRepo;
    private final LuotThichRepository likeRepo;
    private final LuuBaiVietRepository bookmarkRepo;
    private final TaiKhoanRepository accountRepo;
    private final TheoDoiRepository followRepo;
    private EngagementService engagementService;
    private final Path uploadDir;

    @Autowired
    public CommunityController(
            BaiVietRepository postRepo,
            BinhLuanRepository commentRepo,
            LuotThichRepository likeRepo,
            LuuBaiVietRepository bookmarkRepo,
            TaiKhoanRepository accountRepo,
            TheoDoiRepository followRepo
    ) {
        this.postRepo = postRepo;
        this.commentRepo = commentRepo;
        this.likeRepo = likeRepo;
        this.bookmarkRepo = bookmarkRepo;
        this.accountRepo = accountRepo;
        this.followRepo = followRepo;
        this.uploadDir = Paths.get("uploads", "community").toAbsolutePath().normalize();
    }

    @Autowired(required = false)
    public void setEngagementService(EngagementService engagementService) {
        this.engagementService = engagementService;
    }

    /**
     * Bảng tin cộng đồng hỗ trợ cursor pagination (beforeCursor / afterCursor), phân trang theo ID ổn định,
     * lọc loại bài, tìm kiếm, thịnh hành, đang theo dõi, ẩn bài & chặn người dùng.
     */
    @GetMapping("/posts")
    public Map<String, Object> listPosts(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size,
            @RequestParam(required = false) String beforeCursor,
            @RequestParam(required = false) String afterCursor,
            @RequestParam(defaultValue = "all") String postType,
            @RequestParam(defaultValue = "latest") String sort,
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "false") boolean followingOnly,
            HttpServletRequest request) {
        UUID viewerId = getAccountId(request);
        int safePage = Math.max(0, page);
        int safeSize = Math.max(1, Math.min(size, 30));

        if (safePage == 0 && (beforeCursor == null || beforeCursor.isBlank())
                && (afterCursor == null || afterCursor.isBlank())
                && postRepo.count() == 0) {
            initSamplePosts();
        }

        String normType = postType == null ? "all" : postType.trim().toLowerCase(Locale.ROOT);
        String normSort = sort == null ? "latest" : sort.trim().toLowerCase(Locale.ROOT);
        String query = q == null ? "" : q.trim().toLowerCase(Locale.ROOT);
        boolean hasFilter = !"all".equals(normType) || "trending".equals(normSort) || !query.isEmpty() || followingOnly;

        Set<UUID> followingIds = viewerId == null
                ? Collections.emptySet()
                : new HashSet<>(followRepo.findFollowingIds(viewerId));
        Set<UUID> blockedIds = (engagementService != null && viewerId != null)
                ? engagementService.blockedWith(viewerId)
                : Collections.emptySet();
        Set<UUID> hiddenPostIds = (engagementService != null && viewerId != null)
                ? engagementService.hiddenPostIds(viewerId)
                : Collections.emptySet();

        CursorToken beforeTok = parseCursor(beforeCursor);
        CursorToken afterTok = parseCursor(afterCursor);

        // Fast-path DB cursor / keyset pagination cho bảng tin công khai mặc định
        if (!hasFilter && blockedIds.isEmpty() && hiddenPostIds.isEmpty()) {
            if (afterTok != null) {
                List<BaiVietCongDong> newerRaw = postRepo.findPublicAfterCursor(
                        "public", afterTok.createdAt(), afterTok.id(), PageRequest.of(0, safeSize + 1));
                List<BaiVietCongDong> dedupNew = deduplicatePosts(
                        newerRaw != null ? newerRaw : Collections.emptyList());
                boolean hasMoreNewer = dedupNew.size() > safeSize;
                List<BaiVietCongDong> sliced = hasMoreNewer ? dedupNew.subList(0, safeSize) : dedupNew;
                List<Map<String, Object>> dtos = toDtosBatch(sliced, viewerId, followingIds);
                Map<String, Object> resp = new HashMap<>();
                resp.put("posts", dtos);
                resp.put("page", 0);
                resp.put("size", safeSize);
                resp.put("hasMore", hasMoreNewer);
                resp.put("newCount", dtos.size());
                resp.put("headCursor", !sliced.isEmpty() ? encodeCursor(sliced.get(0)) : afterCursor);
                resp.put("nextCursor", null);
                return resp;
            }

            if (beforeTok != null) {
                List<BaiVietCongDong> olderRaw = postRepo.findPublicBeforeCursor(
                        "public", beforeTok.createdAt(), beforeTok.id(), PageRequest.of(0, safeSize + 1));
                List<BaiVietCongDong> dedupOld = deduplicatePosts(
                        olderRaw != null ? olderRaw : Collections.emptyList());
                boolean hasMore = dedupOld.size() > safeSize;
                List<BaiVietCongDong> sliced = hasMore ? dedupOld.subList(0, safeSize) : dedupOld;
                List<Map<String, Object>> dtos = toDtosBatch(sliced, viewerId, followingIds);
                Map<String, Object> resp = new HashMap<>();
                resp.put("posts", dtos);
                resp.put("page", safePage);
                resp.put("size", safeSize);
                resp.put("hasMore", hasMore);
                resp.put("nextPage", hasMore ? safePage + 1 : null);
                resp.put("nextCursor", (hasMore && !sliced.isEmpty()) ? encodeCursor(sliced.get(sliced.size() - 1)) : null);
                resp.put("headCursor", !sliced.isEmpty() ? encodeCursor(sliced.get(0)) : null);
                return resp;
            }

            Page<BaiVietCongDong> pageResult = postRepo.findByPrivacyOrderByCreatedAtDescIdDesc(
                    "public", PageRequest.of(safePage, safeSize));
            if (pageResult == null) {
                pageResult = postRepo.findByPrivacyOrderByCreatedAtDesc("public", PageRequest.of(safePage, safeSize));
            }
            List<BaiVietCongDong> pagePosts = deduplicatePosts(
                    pageResult != null ? pageResult.getContent() : Collections.emptyList());
            boolean hasNext = pageResult != null && pageResult.hasNext();
            long totalElements = pageResult != null ? pageResult.getTotalElements() : pagePosts.size();
            List<Map<String, Object>> dtos = toDtosBatch(pagePosts, viewerId, followingIds);
            Map<String, Object> resp = new HashMap<>();
            resp.put("posts", dtos);
            resp.put("page", safePage);
            resp.put("size", safeSize);
            resp.put("hasMore", hasNext);
            resp.put("nextPage", hasNext ? safePage + 1 : null);
            resp.put("headCursor", !pagePosts.isEmpty() ? encodeCursor(pagePosts.get(0)) : null);
            resp.put("nextCursor", (hasNext && !pagePosts.isEmpty())
                    ? encodeCursor(pagePosts.get(pagePosts.size() - 1))
                    : null);
            resp.put("totalElements", totalElements);
            return resp;
        }

        List<BaiVietCongDong> baseAll = postRepo.findAllByOrderByCreatedAtDescIdDesc();
        if (baseAll == null || baseAll.isEmpty()) {
            baseAll = postRepo.findAllByOrderByCreatedAtDesc();
        }
        List<BaiVietCongDong> allPublic = deduplicatePosts(baseAll).stream()
                .filter(p -> !"private".equals(p.getPrivacy()))
                .filter(p -> !hiddenPostIds.contains(p.getId()))
                .filter(p -> p.getAuthor() == null || !blockedIds.contains(p.getAuthor().getId()))
                .filter(p -> "all".equals(normType) || normType.equals(p.getPostType()))
                .filter(p -> !followingOnly || (p.getAuthor() != null && followingIds.contains(p.getAuthor().getId())))
                .filter(p -> query.isEmpty() || matchesSearch(p, query))
                .toList();

        List<BaiVietCongDong> ordered = new ArrayList<>(allPublic);
        if ("trending".equals(normSort) && !ordered.isEmpty()) {
            List<UUID> orderedIds = ordered.stream()
                    .map(BaiVietCongDong::getId)
                    .filter(Objects::nonNull)
                    .toList();
            Map<UUID, Integer> votesMap = engagementService != null
                    ? engagementService.voteCountsByPostIds(orderedIds)
                    : Collections.emptyMap();
            Map<UUID, Integer> scores = new HashMap<>(ordered.size() * 2);
            for (BaiVietCongDong p : ordered) {
                scores.put(p.getId(), trendingScoreWithVotes(p, votesMap.getOrDefault(p.getId(), 0)));
            }
            ordered.sort((a, b) -> Integer.compare(
                    scores.getOrDefault(b.getId(), 0),
                    scores.getOrDefault(a.getId(), 0)));
        }

        List<BaiVietCongDong> sliced;
        boolean hasMore;
        if (!"trending".equals(normSort) && afterTok != null) {
            int idx = indexOfCursor(ordered, afterTok);
            List<BaiVietCongDong> newer = idx >= 0
                    ? ordered.subList(0, idx)
                    : ordered.stream().filter(p -> p.getCreatedAt().isAfter(afterTok.createdAt())).toList();
            hasMore = newer.size() > safeSize;
            sliced = hasMore ? newer.subList(0, safeSize) : newer;
        } else if (!"trending".equals(normSort) && beforeTok != null) {
            int idx = indexOfCursor(ordered, beforeTok);
            int startIdx = idx >= 0 ? idx + 1 : findFirstOlderIndex(ordered, beforeTok.createdAt());
            int endIdx = Math.min(startIdx + safeSize, ordered.size());
            sliced = startIdx < ordered.size() ? ordered.subList(startIdx, endIdx) : Collections.emptyList();
            hasMore = endIdx < ordered.size();
        } else {
            int from = Math.min(safePage * safeSize, ordered.size());
            int to = Math.min(from + safeSize, ordered.size());
            sliced = ordered.subList(from, to);
            hasMore = to < ordered.size();
        }

        List<Map<String, Object>> dtos = toDtosBatch(sliced, viewerId, followingIds);

        Map<String, Object> resp = new HashMap<>();
        resp.put("posts", dtos);
        resp.put("page", safePage);
        resp.put("size", safeSize);
        resp.put("hasMore", hasMore);
        resp.put("nextPage", hasMore ? safePage + 1 : null);
        resp.put("headCursor", !sliced.isEmpty() ? encodeCursor(sliced.get(0)) : afterCursor);
        resp.put("nextCursor", (!"trending".equals(normSort) && hasMore && !sliced.isEmpty())
                ? encodeCursor(sliced.get(sliced.size() - 1))
                : null);
        resp.put("totalElements", ordered.size());
        return resp;
    }

    private record CursorToken(LocalDateTime createdAt, UUID id) { }

    private static CursorToken parseCursor(String raw) {
        if (raw == null || raw.isBlank()) return null;
        int sep = raw.lastIndexOf('|');
        if (sep <= 0 || sep >= raw.length() - 1) return null;
        try {
            LocalDateTime dt = LocalDateTime.parse(raw.substring(0, sep).trim());
            UUID id = UUID.fromString(raw.substring(sep + 1).trim());
            return new CursorToken(dt, id);
        } catch (Exception e) {
            return null;
        }
    }

    private static String encodeCursor(BaiVietCongDong p) {
        if (p == null || p.getCreatedAt() == null || p.getId() == null) return null;
        return p.getCreatedAt() + "|" + p.getId();
    }

    private static List<BaiVietCongDong> deduplicatePosts(List<BaiVietCongDong> source) {
        if (source == null || source.isEmpty()) return Collections.emptyList();
        Map<UUID, BaiVietCongDong> unique = new LinkedHashMap<>();
        for (BaiVietCongDong p : source) {
            if (p != null && p.getId() != null) {
                unique.putIfAbsent(p.getId(), p);
            }
        }
        return new ArrayList<>(unique.values());
    }

    private static int indexOfCursor(List<BaiVietCongDong> ordered, CursorToken tok) {
        for (int i = 0; i < ordered.size(); i++) {
            if (tok.id().equals(ordered.get(i).getId())) return i;
        }
        return -1;
    }

    private static int findFirstOlderIndex(List<BaiVietCongDong> ordered, LocalDateTime ts) {
        for (int i = 0; i < ordered.size(); i++) {
            if (ordered.get(i).getCreatedAt() != null && ordered.get(i).getCreatedAt().isBefore(ts)) {
                return i;
            }
        }
        return ordered.size();
    }

    @GetMapping("/posts/{id}")
    public Map<String, Object> getPost(@PathVariable UUID id, HttpServletRequest request) {
        UUID viewerId = getAccountId(request);
        BaiVietCongDong post = postRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết."));
        if (engagementService != null && viewerId != null && post.getAuthor() != null
                && engagementService.blockedWith(viewerId).contains(post.getAuthor().getId())) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết.");
        }
        if ("private".equals(post.getPrivacy())
                && (viewerId == null || post.getAuthor() == null || !post.getAuthor().getId().equals(viewerId))) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền xem bài viết riêng tư này.");
        }
        Set<UUID> followingIds = viewerId == null
                ? Collections.emptySet()
                : new HashSet<>(followRepo.findFollowingIds(viewerId));
        return Map.of("post", toDto(post, viewerId, followingIds));
    }

    /**
     * Lấy danh sách bài viết của một người dùng theo trang; chỉ chủ tài khoản mới xem được bài riêng tư.
     */
    @GetMapping("/users/{userId}/posts")
    public Map<String, Object> listUserPosts(
            @PathVariable UUID userId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size,
            @RequestParam(defaultValue = "all") String privacy,
            HttpServletRequest request) {
        UUID viewerId = getAccountId(request);
        boolean isOwner = viewerId != null && viewerId.equals(userId);
        String normFilter = privacy == null ? "all" : privacy.trim().toLowerCase(Locale.ROOT);

        if ("private".equals(normFilter) && !isOwner) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền xem bài viết riêng tư của người khác.");
        }

        int safePage = Math.max(0, page);
        int safeSize = Math.max(1, Math.min(size, 30));
        PageRequest pageable = PageRequest.of(safePage, safeSize);

        Page<BaiVietCongDong> pageResult;
        if (!isOwner || "public".equals(normFilter)) {
            pageResult = postRepo.findByAuthorIdAndPrivacyOrderByCreatedAtDesc(userId, "public", pageable);
        } else if ("private".equals(normFilter)) {
            pageResult = postRepo.findByAuthorIdAndPrivacyOrderByCreatedAtDesc(userId, "private", pageable);
        } else {
            pageResult = postRepo.findByAuthorIdOrderByCreatedAtDesc(userId, pageable);
        }

        Set<UUID> followingIds = viewerId == null
                ? Collections.emptySet()
                : new HashSet<>(followRepo.findFollowingIds(viewerId));
        List<Map<String, Object>> dtos = toDtosBatch(pageResult.getContent(), viewerId, followingIds);

        Map<String, Object> resp = new HashMap<>();
        resp.put("posts", dtos);
        resp.put("page", safePage);
        resp.put("size", safeSize);
        resp.put("hasMore", pageResult.hasNext());
        resp.put("nextPage", pageResult.hasNext() ? safePage + 1 : null);
        resp.put("totalElements", pageResult.getTotalElements());
        return resp;
    }

    @PostMapping(value = "/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public Map<String, Object> uploadMedia(
            @RequestParam("files") MultipartFile[] files,
            HttpServletRequest request) throws IOException {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập để tải ảnh lên.");
        }
        if (files == null || files.length == 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng chọn ít nhất một ảnh.");
        }

        Files.createDirectories(uploadDir);
        List<String> urls = new ArrayList<>();
        for (MultipartFile file : files) {
            if (file == null || file.isEmpty()) continue;
            String ext = resolveExtension(file.getOriginalFilename(), file.getContentType());
            if (!ALLOWED_EXTENSIONS.contains(ext)) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Định dạng ảnh không được hỗ trợ: " + ext);
            }
            String storedName = UUID.randomUUID() + "." + ext;
            Path target = uploadDir.resolve(storedName).normalize();
            if (!target.startsWith(uploadDir)) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Đường dẫn tệp không hợp lệ.");
            }
            // Lưu nguyên bản dữ liệu file gốc, tuyệt đối không nén hoặc thay đổi kích thước ảnh.
            try (var in = file.getInputStream()) {
                Files.copy(in, target, StandardCopyOption.REPLACE_EXISTING);
            }
            urls.add("/api/community/media/" + storedName);
        }

        if (urls.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Không có tệp ảnh hợp lệ để lưu.");
        }
        return Map.of("urls", urls);
    }

    @GetMapping("/media/{filename:.+}")
    public ResponseEntity<Resource> serveMedia(@PathVariable String filename) throws IOException {
        Path file = uploadDir.resolve(filename).normalize();
        if (!file.startsWith(uploadDir) || !Files.exists(file) || !Files.isRegularFile(file)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy ảnh.");
        }
        Resource resource = new UrlResource(file.toUri());
        String contentType = Files.probeContentType(file);
        if (contentType == null || contentType.isBlank()) {
            contentType = fallbackMimeType(filename);
        }
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(contentType))
                .header(HttpHeaders.CACHE_CONTROL, "public, max-age=86400")
                .body(resource);
    }

    @PostMapping("/posts")
    @Transactional
    public Map<String, Object> createPost(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập để đăng bài.");
        }
        TaiKhoan author = accountRepo.findById(accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tài khoản."));

        String text = (String) body.get("text");
        String dishName = (String) body.get("dishName");
        String imageUrl = (String) body.get("imageUrl");
        String videoUrl = body.get("videoUrl") != null
                ? vn.smartcook.common.MediaUrlNormalizer.toPortablePath(body.get("videoUrl").toString())
                : null;
        if (videoUrl != null && videoUrl.isBlank()) videoUrl = null;
        if (videoUrl != null && videoUrl.length() > 500) videoUrl = videoUrl.substring(0, 500);
        String rawType = body.get("postType") != null ? body.get("postType").toString().trim().toLowerCase(Locale.ROOT) : "post";
        String postType = ALLOWED_POST_TYPES.contains(rawType) ? rawType : "post";
        String privacy = normalizePrivacy(body.get("privacy") != null ? body.get("privacy").toString() : "public");
        Object rawUrls = body.get("imageUrls");

        List<String> imageUrls = new ArrayList<>();
        if (rawUrls instanceof List<?> list) {
            for (Object item : list) {
                if (item != null && !item.toString().isBlank()) {
                    String normalized = vn.smartcook.common.MediaUrlNormalizer.toPortablePath(item.toString());
                    if (normalized != null && !normalized.isBlank()) {
                        imageUrls.add(normalized);
                    }
                }
            }
        }
        if (imageUrls.isEmpty() && imageUrl != null && !imageUrl.isBlank()) {
            String normalized = vn.smartcook.common.MediaUrlNormalizer.toPortablePath(imageUrl);
            if (normalized != null && !normalized.isBlank()) {
                imageUrls.add(normalized);
            }
        }

        String storedImages = joinImageUrlsWithinLimit(imageUrls, 500);

        BaiVietCongDong p = new BaiVietCongDong();
        p.setAuthor(author);
        p.setPostType(postType);
        p.setVideoUrl(videoUrl);
        p.setTitle(resolvePostTitle(postType, dishName));
        p.setContent(text != null ? text.trim() : "");
        p.setDishName(dishName != null && !dishName.isBlank() ? dishName.trim() : null);
        p.setImageUrl(storedImages);
        p.setPrivacy(privacy);
        p.setLikes(0);

        p = postRepo.save(p);
        return Map.of("post", toDto(p, accountId, Collections.emptySet()));
    }

    @PatchMapping("/posts/{id}")
    @Transactional
    public Map<String, Object> updatePost(
            @PathVariable UUID id,
            @RequestBody Map<String, Object> body,
            HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        BaiVietCongDong post = postRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết."));
        if (post.getAuthor() == null || !post.getAuthor().getId().equals(accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn chỉ có thể chỉnh sửa bài viết của chính mình.");
        }
        if (body.containsKey("text") && body.get("text") != null) {
            post.setContent(body.get("text").toString().trim());
        }
        if (body.containsKey("privacy") && body.get("privacy") != null) {
            post.setPrivacy(normalizePrivacy(body.get("privacy").toString()));
        }
        if (body.containsKey("dishName")) {
            Object raw = body.get("dishName");
            post.setDishName(raw == null || raw.toString().isBlank() ? null : raw.toString().trim());
        }
        if (body.containsKey("postType") && body.get("postType") != null) {
            String pt = body.get("postType").toString().trim().toLowerCase(Locale.ROOT);
            if (ALLOWED_POST_TYPES.contains(pt)) post.setPostType(pt);
        }
        post = postRepo.save(post);
        return Map.of("post", toDto(post, accountId, Collections.emptySet()));
    }

    @DeleteMapping("/posts/{id}")
    @Transactional
    public Map<String, String> deletePost(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        BaiVietCongDong post = postRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết."));
        if (post.getAuthor() == null || !post.getAuthor().getId().equals(accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn chỉ có thể xóa bài viết của chính mình.");
        }
        if (engagementService != null) {
            engagementService.cleanupPost(id);
        }
        bookmarkRepo.deleteByIdPostId(id);
        postRepo.delete(post);
        return Map.of("message", "Đã xóa bài viết.");
    }

    @PostMapping("/posts/{id}/share")
    @Transactional
    public Map<String, Object> sharePost(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        BaiVietCongDong post = postRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết."));
        post.setShares(post.getShares() + 1);
        postRepo.save(post);
        if (engagementService != null && accountId != null && post.getAuthor() != null) {
            engagementService.notifyUser(
                    post.getAuthor().getId(),
                    accountId,
                    "share",
                    "Bài viết được chia sẻ",
                    engagementService.displayName(accountId) + " đã chia sẻ bài viết \"" + post.getTitle() + "\".",
                    post.getId()
            );
        }
        return Map.of(
                "shares", post.getShares(),
                "shareLink", "https://smartcook.app/posts/" + post.getId(),
                "message", "Đã chia sẻ bài viết!"
        );
    }

    @PostMapping("/posts/{id}/vote")
    @Transactional
    public Map<String, Object> votePost(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập để bình chọn.");
        }
        if (!postRepo.existsById(id)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết.");
        }
        boolean voted = engagementService != null && engagementService.toggleVote(accountId, id);
        int count = engagementService != null ? engagementService.voteCount(id) : (voted ? 1 : 0);
        return Map.of(
                "voted", voted,
                "voteCount", count,
                "message", voted ? "Đã bình chọn cho món ăn này!" : "Đã bỏ bình chọn."
        );
    }

    @PostMapping("/posts/{id}/hide")
    @Transactional
    public Map<String, Object> hidePost(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        if (!postRepo.existsById(id)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết.");
        }
        if (engagementService != null) engagementService.hidePost(accountId, id);
        return Map.of("hidden", true, "message", "Đã ẩn bài viết khỏi bảng tin của bạn.");
    }

    @DeleteMapping("/posts/{id}/hide")
    @Transactional
    public Map<String, Object> unhidePost(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        if (engagementService != null) engagementService.unhidePost(accountId, id);
        return Map.of("hidden", false, "message", "Đã hiển thị lại bài viết.");
    }

    /**
     * Lấy danh sách bài viết cộng đồng mà người dùng hiện tại đã đánh dấu lưu.
     */
    @GetMapping("/bookmarks")
    public Map<String, Object> listBookmarkedPosts(HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập để xem bài viết đã lưu.");
        }
        List<LuuBaiViet> bookmarks = bookmarkRepo.findByIdAccountIdOrderByCreatedAtDesc(accountId);
        if (bookmarks.isEmpty()) {
            return Map.of("posts", Collections.emptyList());
        }
        List<UUID> postIds = bookmarks.stream()
                .map(b -> b.getId().getPostId())
                .toList();
        Map<UUID, BaiVietCongDong> byId = new HashMap<>();
        for (BaiVietCongDong post : postRepo.findAllById(postIds)) {
            byId.put(post.getId(), post);
        }
        Set<UUID> followingIds = new HashSet<>(followRepo.findFollowingIds(accountId));
        List<BaiVietCongDong> visible = new ArrayList<>(postIds.size());
        for (UUID postId : postIds) {
            BaiVietCongDong post = byId.get(postId);
            if (post == null) continue;
            boolean canView = !"private".equals(post.getPrivacy())
                    || (post.getAuthor() != null && post.getAuthor().getId().equals(accountId));
            if (canView) visible.add(post);
        }
        return Map.of("posts", toDtosBatch(visible, accountId, followingIds));
    }

    @PostMapping("/posts/{id}/bookmark")
    @Transactional
    public Map<String, Object> toggleBookmark(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập để lưu bài viết.");
        }
        BaiVietCongDong post = postRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết."));
        if ("private".equals(post.getPrivacy())
                && (post.getAuthor() == null || !post.getAuthor().getId().equals(accountId))) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền lưu bài viết riêng tư này.");
        }

        boolean alreadySaved = bookmarkRepo.existsByIdPostIdAndIdAccountId(id, accountId);
        boolean nowBookmarked;
        if (alreadySaved) {
            bookmarkRepo.deleteByIdPostIdAndIdAccountId(id, accountId);
            nowBookmarked = false;
        } else {
            bookmarkRepo.save(new LuuBaiViet(id, accountId));
            nowBookmarked = true;
        }
        return Map.of(
                "bookmarked", nowBookmarked,
                "message", nowBookmarked ? "Đã lưu bài viết vào dữ liệu cá nhân." : "Đã bỏ lưu bài viết."
        );
    }

    @PostMapping("/posts/{id}/like")
    @Transactional
    public Map<String, Object> likePost(
            @PathVariable UUID id,
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        BaiVietCongDong post = postRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết."));
        if ("private".equals(post.getPrivacy())
                && (post.getAuthor() == null || !post.getAuthor().getId().equals(accountId))) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền truy cập bài viết này.");
        }

        String rawReaction = (body != null && body.get("reaction") != null)
                ? body.get("reaction").toString().trim()
                : null;
        String requestedReaction = (rawReaction != null && !rawReaction.isEmpty())
                ? normalizeReaction(rawReaction)
                : null;
        boolean setOnly = body != null && (Boolean.TRUE.equals(body.get("setOnly"))
                || "true".equalsIgnoreCase(String.valueOf(body.get("setOnly"))));

        Optional<LuotThichBaiViet> existingOpt = likeRepo.findByIdPostIdAndIdAccountId(id, accountId);
        String myReaction;
        boolean reactionChanged = true;
        if (existingOpt.isEmpty()) {
            String chosen = requestedReaction != null ? requestedReaction : "love";
            likeRepo.save(new LuotThichBaiViet(id, accountId, chosen));
            post.setLikes(post.getLikes() + 1);
            myReaction = chosen;
        } else {
            LuotThichBaiViet existing = existingOpt.get();
            String currentType = normalizeReaction(existing.getReactionType());
            if (setOnly && requestedReaction != null) {
                if (!requestedReaction.equals(currentType)) {
                    existing.setReactionType(requestedReaction);
                    likeRepo.save(existing);
                } else {
                    reactionChanged = false;
                }
                myReaction = requestedReaction;
            } else if (setOnly) {
                reactionChanged = false;
                myReaction = currentType;
            } else if (requestedReaction == null || requestedReaction.equals(currentType)) {
                likeRepo.delete(existing);
                post.setLikes(Math.max(0, post.getLikes() - 1));
                myReaction = null;
            } else {
                existing.setReactionType(requestedReaction);
                likeRepo.save(existing);
                myReaction = requestedReaction;
            }
        }
        postRepo.save(post);

        if (myReaction != null && reactionChanged && engagementService != null && post.getAuthor() != null) {
            engagementService.notifyUser(
                    post.getAuthor().getId(),
                    accountId,
                    "reaction",
                    "Có người thả cảm xúc",
                    engagementService.displayName(accountId) + " đã thả cảm xúc vào bài viết \"" + post.getTitle() + "\".",
                    post.getId()
            );
        }

        Map<String, Integer> reactionCounts = computeReactionCounts(id, post.getLikes());
        Map<String, Object> resp = new HashMap<>();
        resp.put("likes", post.getLikes());
        resp.put("liked", myReaction != null);
        resp.put("myReaction", myReaction);
        resp.put("reactions", reactionCounts);
        resp.put("message", myReaction != null ? "Đã thả cảm xúc bài viết." : "Đã bỏ cảm xúc bài viết.");
        return resp;
    }

    @GetMapping("/posts/{id}/comments")
    public Map<String, Object> getComments(@PathVariable UUID id, HttpServletRequest request) {
        UUID viewerId = getAccountId(request);
        BaiVietCongDong post = postRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết."));
        if ("private".equals(post.getPrivacy())
                && (viewerId == null || post.getAuthor() == null || !post.getAuthor().getId().equals(viewerId))) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền xem bài viết riêng tư này.");
        }

        UUID postAuthorId = post.getAuthor() != null ? post.getAuthor().getId() : null;
        List<BinhLuanBaiViet> comments = commentRepo.findByPostIdOrderByCreatedAtAsc(id);
        List<BinhLuanBaiViet> sorted = new ArrayList<>(comments);
        sorted.sort((a, b) -> Boolean.compare(b.isPinned(), a.isPinned()));
        List<Map<String, Object>> dtos = sorted.stream()
                .map(c -> commentToDto(c, postAuthorId, viewerId))
                .toList();
        return Map.of("comments", dtos);
    }

    @PostMapping("/posts/{id}/comments")
    @Transactional
    public Map<String, Object> addComment(@PathVariable UUID id, @RequestBody(required = false) Map<String, Object> body, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập để bình luận.");
        }
        TaiKhoan author = accountRepo.findById(accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tài khoản."));
        BaiVietCongDong post = postRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết."));
        if ("private".equals(post.getPrivacy())
                && (post.getAuthor() == null || !post.getAuthor().getId().equals(accountId))) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền bình luận vào bài viết riêng tư này.");
        }

        Map<String, Object> safeBody = body != null ? body : Collections.emptyMap();
        Object rawTextObj = safeBody.get("content");
        String text = rawTextObj != null ? rawTextObj.toString().trim() : "";
        List<String> commentImages = extractValidatedCommentImageUrls(safeBody);
        if (text.isEmpty() && commentImages.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nội dung hoặc hình ảnh bình luận không được để trống.");
        }

        UUID rootParentId = null;
        String replyToAuthor = null;
        UUID targetCommentAuthorId = null;
        Object rawParentObj = safeBody.get("parentId");
        String rawParentId = rawParentObj != null ? rawParentObj.toString() : null;
        if (rawParentId != null && !rawParentId.isBlank()) {
            UUID targetParentUuid;
            try {
                targetParentUuid = UUID.fromString(rawParentId.trim());
            } catch (IllegalArgumentException ex) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã bình luận cần trả lời không hợp lệ.");
            }
            BinhLuanBaiViet targetComment = commentRepo.findById(targetParentUuid)
                    .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bình luận cần trả lời."));
            if (targetComment.getPost() == null || !targetComment.getPost().getId().equals(id)) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Bình luận cần trả lời không thuộc bài viết này.");
            }
            rootParentId = targetComment.getParentId() != null ? targetComment.getParentId() : targetComment.getId();
            replyToAuthor = targetComment.getAuthor() != null ? targetComment.getAuthor().getFullName() : "Đầu bếp SmartCook";
            if (targetComment.getAuthor() != null) targetCommentAuthorId = targetComment.getAuthor().getId();
        }

        BinhLuanBaiViet comment = new BinhLuanBaiViet();
        comment.setPost(post);
        comment.setAuthor(author);
        comment.setContent(text);
        comment.setImageUrl(joinImageUrlsWithinLimit(commentImages, 1000));
        comment.setParentId(rootParentId);
        comment.setReplyToAuthor(replyToAuthor);
        comment = commentRepo.save(comment);

        if (engagementService != null) {
            String notifyPreview = !text.isEmpty()
                    ? "\"" + text + "\""
                    : "[đã gửi " + commentImages.size() + " hình ảnh]";
            if (targetCommentAuthorId != null) {
                engagementService.notifyUser(
                        targetCommentAuthorId,
                        accountId,
                        "reply",
                        "Có người trả lời bình luận",
                        author.getFullName() + " đã trả lời bạn: " + notifyPreview,
                        post.getId()
                );
            } else if (post.getAuthor() != null) {
                engagementService.notifyUser(
                        post.getAuthor().getId(),
                        accountId,
                        "comment",
                        "Bình luận mới trên bài viết",
                        author.getFullName() + " đã bình luận: " + notifyPreview,
                        post.getId()
                );
            }
        }

        UUID postAuthorId = post.getAuthor() != null ? post.getAuthor().getId() : null;
        return Map.of("comment", commentToDto(comment, postAuthorId, accountId));
    }

    @PatchMapping("/posts/{id}/comments/{commentId}/pin")
    @Transactional
    public Map<String, Object> togglePinComment(
            @PathVariable UUID id,
            @PathVariable UUID commentId,
            HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        BaiVietCongDong post = postRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài viết."));
        if (post.getAuthor() == null || !post.getAuthor().getId().equals(accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Chỉ chủ bài viết mới có thể ghim bình luận nổi bật.");
        }
        BinhLuanBaiViet comment = commentRepo.findById(commentId)
                .filter(c -> c.getPost() != null && c.getPost().getId().equals(id))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bình luận."));
        comment.setPinned(!comment.isPinned());
        comment = commentRepo.save(comment);
        return Map.of(
                "comment", commentToDto(comment, post.getAuthor().getId(), accountId),
                "message", comment.isPinned() ? "Đã ghim bình luận nổi bật." : "Đã bỏ ghim bình luận."
        );
    }

    @PostMapping("/posts/{id}/comments/{commentId}/react")
    @Transactional
    public Map<String, Object> reactComment(
            @PathVariable UUID id,
            @PathVariable UUID commentId,
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        BinhLuanBaiViet comment = commentRepo.findById(commentId)
                .filter(c -> c.getPost() != null && c.getPost().getId().equals(id))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bình luận."));
        String raw = body != null && body.get("reaction") != null ? body.get("reaction").toString().trim() : null;
        String chosen = (raw != null && !raw.isEmpty()) ? normalizeReaction(raw) : null;
        String myReaction = engagementService != null ? engagementService.reactToComment(accountId, commentId, chosen) : null;
        Map<String, Integer> counts = engagementService != null ? engagementService.commentReactionCounts(commentId) : Map.of();
        if (myReaction != null && engagementService != null && comment.getAuthor() != null) {
            engagementService.notifyUser(
                    comment.getAuthor().getId(),
                    accountId,
                    "reaction",
                    "Có người thích bình luận của bạn",
                    engagementService.displayName(accountId) + " đã thả cảm xúc vào bình luận của bạn.",
                    id
            );
        }
        return Map.of("myReaction", myReaction == null ? "" : myReaction, "reactions", counts);
    }

    @DeleteMapping("/posts/{id}/comments/{commentId}")
    @Transactional
    public Map<String, Object> deleteComment(
            @PathVariable UUID id,
            @PathVariable UUID commentId,
            HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        BinhLuanBaiViet comment = commentRepo.findById(commentId)
                .filter(c -> c.getPost() != null && c.getPost().getId().equals(id))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bình luận."));
        UUID postAuthorId = comment.getPost() != null && comment.getPost().getAuthor() != null
                ? comment.getPost().getAuthor().getId() : null;
        UUID commentAuthorId = comment.getAuthor() != null ? comment.getAuthor().getId() : null;
        if (!accountId.equals(commentAuthorId) && !accountId.equals(postAuthorId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền xóa bình luận này.");
        }
        commentRepo.delete(comment);
        return Map.of("deleted", true, "message", "Đã xóa bình luận.");
    }

    @GetMapping("/my-comments")
    public Map<String, Object> listMyComments(HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        List<BinhLuanBaiViet> myComments = commentRepo.findByAuthorIdOrderByCreatedAtDesc(accountId);
        List<Map<String, Object>> out = new ArrayList<>(myComments.size());
        for (BinhLuanBaiViet c : myComments) {
            BaiVietCongDong p = c.getPost();
            List<String> commentImages = splitImageUrls(c.getImageUrl());
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", c.getId().toString());
            m.put("postId", p != null ? p.getId().toString() : null);
            m.put("postTitle", p != null ? p.getTitle() : "Bài viết");
            m.put("content", c.getContent());
            m.put("imageUrl", commentImages.isEmpty() ? null : commentImages.get(0));
            m.put("imageUrls", commentImages);
            m.put("pinned", c.isPinned());
            m.put("createdAt", c.getCreatedAt().toString());
            out.add(m);
        }
        return Map.of("comments", out);
    }

    private Map<String, Object> commentToDto(BinhLuanBaiViet c, UUID postAuthorId, UUID viewerId) {
        UUID commentAuthorId = c.getAuthor() != null ? c.getAuthor().getId() : null;
        boolean isPostAuthor = postAuthorId != null && postAuthorId.equals(commentAuthorId);
        List<String> commentImages = splitImageUrls(c.getImageUrl());
        Map<String, Object> m = new HashMap<>();
        m.put("id", c.getId().toString());
        m.put("authorId", commentAuthorId != null ? commentAuthorId.toString() : null);
        m.put("author", c.getAuthor() != null ? c.getAuthor().getFullName() : "Đầu bếp SmartCook");
        m.put("authorAvatarUrl", c.getAuthor() != null
                ? vn.smartcook.common.MediaUrlNormalizer.toPortablePath(c.getAuthor().getAvatarUrl())
                : null);
        m.put("content", c.getContent());
        m.put("imageUrl", commentImages.isEmpty() ? null : commentImages.get(0));
        m.put("imageUrls", commentImages);
        m.put("parentId", c.getParentId() != null ? c.getParentId().toString() : null);
        m.put("replyToAuthor", c.getReplyToAuthor());
        m.put("isPostAuthor", isPostAuthor);
        m.put("isOwner", viewerId != null && viewerId.equals(commentAuthorId));
        m.put("pinned", c.isPinned());
        m.put("reactions", engagementService != null ? engagementService.commentReactionCounts(c.getId()) : Collections.emptyMap());
        m.put("myReaction", engagementService != null ? engagementService.myCommentReaction(viewerId, c.getId()) : null);
        m.put("createdAt", c.getCreatedAt().toString());
        return m;
    }

    private List<String> extractValidatedCommentImageUrls(Map<String, Object> body) {
        List<String> imageUrls = new ArrayList<>();
        Object rawUrls = body.get("imageUrls");
        if (rawUrls instanceof List<?> list) {
            for (Object item : list) {
                if (item != null && !item.toString().isBlank()) {
                    addValidatedCommentImageUrl(imageUrls, item.toString().trim());
                }
            }
        }
        Object singleRaw = body.get("imageUrl");
        if (imageUrls.isEmpty() && singleRaw != null && !singleRaw.toString().isBlank()) {
            addValidatedCommentImageUrl(imageUrls, singleRaw.toString().trim());
        }
        return imageUrls;
    }

    private void addValidatedCommentImageUrl(List<String> dest, String candidate) {
        String clean = vn.smartcook.common.MediaUrlNormalizer.toPortablePath(candidate);
        if (clean == null || clean.isBlank()) return;
        String lower = clean.toLowerCase(Locale.ROOT);
        if (lower.startsWith("data:") || clean.contains("..")) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Đường dẫn ảnh bình luận không hợp lệ. Vui lòng tải ảnh qua máy chủ trước.");
        }
        boolean allowed = lower.startsWith("/api/community/media/")
                || lower.startsWith("http://")
                || lower.startsWith("https://")
                || lower.startsWith("assets/");
        if (!allowed) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "URL ảnh bình luận không được hỗ trợ.");
        }
        if (!dest.contains(clean)) {
            dest.add(clean);
        }
    }

    private List<BaiVietCongDong> initSamplePosts() {
        List<TaiKhoan> accounts = accountRepo.findAll().stream()
                .filter(a -> a.isActive() && a.isDiscoverable())
                .toList();
        if (accounts.isEmpty()) return Collections.emptyList();
        TaiKhoan firstUser = accounts.get(0);

        List<BaiVietCongDong> samples = new ArrayList<>();
        BaiVietCongDong p1 = new BaiVietCongDong();
        p1.setAuthor(firstUser);
        p1.setTitle("Cá hồi sốt mật ong cực ngon");
        p1.setContent("Hôm nay mình vừa thử làm món Cá hồi sốt mật ong theo công thức của SmartCook. Sốt chua ngọt đậm đà, da cá giòn rụm, cả nhà ai cũng khen!");
        p1.setDishName("Cá hồi sốt mật ong");
        p1.setImageUrl("assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg");
        p1.setPrivacy("public");
        p1.setLikes(142);
        samples.add(p1);

        BaiVietCongDong p2 = new BaiVietCongDong();
        p2.setAuthor(firstUser);
        p2.setTitle("Bữa trưa nhanh gọn với bún gà");
        p2.setContent("Tận dụng thịt gà còn trong tủ lạnh làm ngay bát bún gà trộn thanh mát cho trưa hè. Nhanh gọn chỉ mất 15 phút mà đủ chất!");
        p2.setDishName("Bún gà trộn thanh mát");
        p2.setImageUrl("assets/images/recipes/real_bun_ga_tron.jpg");
        p2.setPrivacy("public");
        p2.setLikes(89);
        samples.add(p2);

        return postRepo.saveAll(samples);
    }

    private List<Map<String, Object>> toDtosBatch(
            List<BaiVietCongDong> posts,
            UUID viewerId,
            Set<UUID> followingIds
    ) {
        if (posts == null || posts.isEmpty()) return Collections.emptyList();
        if (posts.size() == 1) {
            return List.of(toDto(posts.get(0), viewerId, followingIds));
        }

        List<UUID> postIds = posts.stream().map(BaiVietCongDong::getId).filter(Objects::nonNull).toList();
        Map<UUID, List<LuotThichBaiViet>> likesByPost = new HashMap<>(postIds.size() * 2);
        List<LuotThichBaiViet> batchLikes = likeRepo.findByIdPostIdIn(postIds);
        if (batchLikes != null) {
            for (LuotThichBaiViet l : batchLikes) {
                if (l.getId() != null && l.getId().getPostId() != null) {
                    likesByPost.computeIfAbsent(l.getId().getPostId(), k -> new ArrayList<>()).add(l);
                }
            }
        }

        Set<UUID> bookmarkedPostIds = new HashSet<>();
        if (viewerId != null && !postIds.isEmpty()) {
            List<UUID> bIds = bookmarkRepo.findBookmarkedPostIds(viewerId, postIds);
            if (bIds != null) bookmarkedPostIds.addAll(bIds);
        }

        Map<UUID, Integer> voteCounts = (engagementService != null && !postIds.isEmpty())
                ? engagementService.voteCountsByPostIds(postIds)
                : Collections.emptyMap();
        Set<UUID> votedPostIds = (engagementService != null && viewerId != null && !postIds.isEmpty())
                ? engagementService.votedPostIds(viewerId, postIds)
                : Collections.emptySet();

        List<Map<String, Object>> out = new ArrayList<>(posts.size());
        for (BaiVietCongDong p : posts) {
            List<LuotThichBaiViet> allLikes = likesByPost.getOrDefault(p.getId(), Collections.emptyList());
            boolean bookmarked = bookmarkedPostIds.contains(p.getId());
            int voteCount = voteCounts.getOrDefault(p.getId(), 0);
            boolean voted = votedPostIds.contains(p.getId());
            out.add(buildPostDto(p, viewerId, followingIds, allLikes, bookmarked, voteCount, voted, false));
        }
        return out;
    }

    private Map<String, Object> toDto(BaiVietCongDong p, UUID viewerId, Set<UUID> followingIds) {
        List<LuotThichBaiViet> allLikes = likeRepo.findByIdPostId(p.getId());
        boolean bookmarked = viewerId != null && bookmarkRepo.existsByIdPostIdAndIdAccountId(p.getId(), viewerId);
        int voteCount = engagementService != null ? engagementService.voteCount(p.getId()) : 0;
        boolean voted = engagementService != null && engagementService.hasVoted(viewerId, p.getId());
        return buildPostDto(p, viewerId, followingIds, allLikes, bookmarked, voteCount, voted, true);
    }

    private Map<String, Object> buildPostDto(
            BaiVietCongDong p,
            UUID viewerId,
            Set<UUID> followingIds,
            List<LuotThichBaiViet> allLikes,
            boolean bookmarked,
            int voteCount,
            boolean voted,
            boolean allowFallbackExistsCheck
    ) {
        List<String> imageUrls = splitImageUrls(p.getImageUrl());
        String primaryImage = imageUrls.isEmpty() ? null : imageUrls.get(0);
        UUID authorId = p.getAuthor() != null ? p.getAuthor().getId() : null;
        String myReaction = null;
        if (viewerId != null) {
            for (LuotThichBaiViet like : allLikes) {
                if (like.getId() != null && viewerId.equals(like.getId().getAccountId())) {
                    myReaction = normalizeReaction(like.getReactionType());
                    break;
                }
            }
            if (allowFallbackExistsCheck && myReaction == null
                    && likeRepo.existsByIdPostIdAndIdAccountId(p.getId(), viewerId)) {
                myReaction = "love";
            }
        }
        boolean liked = myReaction != null;
        Map<String, Integer> reactionCounts = buildReactionMapFromList(allLikes, p.getLikes());
        boolean followingAuthor = authorId != null && followingIds.contains(authorId);
        boolean isOwner = viewerId != null && authorId != null && viewerId.equals(authorId);

        Map<String, Object> map = new HashMap<>();
        map.put("id", p.getId().toString());
        map.put("authorId", authorId != null ? authorId.toString() : null);
        map.put("author", p.getAuthor() != null ? p.getAuthor().getFullName() : "Đầu bếp SmartCook");
        map.put("authorUsername", p.getAuthor() != null ? p.getAuthor().getUsername() : null);
        map.put("authorAvatarUrl", p.getAuthor() != null
                ? vn.smartcook.common.MediaUrlNormalizer.toPortablePath(p.getAuthor().getAvatarUrl())
                : null);
        map.put("authorRole", p.getAuthor() != null ? p.getAuthor().getCommunityRole() : "MEMBER");
        map.put("authorSpecialty", p.getAuthor() != null ? p.getAuthor().getSpecialty() : null);
        map.put("authorRoleBadge", p.getAuthor() != null ? p.getAuthor().getRoleBadge() : null);
        map.put("authorIsDemo", p.getAuthor() != null && p.getAuthor().isDemo());
        map.put("isDemo", p.isDemo());
        map.put("linkedRecipeId", p.getLinkedRecipeId() != null ? p.getLinkedRecipeId().toString() : null);
        map.put("title", p.getTitle());
        map.put("text", p.getContent());
        map.put("dishName", p.getDishName());
        map.put("imageUrl", primaryImage);
        map.put("imageUrls", imageUrls);
        map.put("privacy", "private".equals(p.getPrivacy()) ? "Chỉ mình tôi" : "Công khai");
        map.put("privacyKey", p.getPrivacy());
        map.put("likes", p.getLikes());
        map.put("liked", liked);
        map.put("myReaction", myReaction);
        map.put("reactions", reactionCounts);
        map.put("bookmarked", bookmarked);
        map.put("followingAuthor", followingAuthor);
        map.put("isOwner", isOwner);
        map.put("postType", p.getPostType());
        map.put("shares", p.getShares());
        map.put("videoUrl", vn.smartcook.common.MediaUrlNormalizer.toPortablePath(p.getVideoUrl()));
        map.put("voteCount", voteCount);
        map.put("voted", voted);
        map.put("comments", p.getComments() != null ? p.getComments().size() : 0);
        map.put("createdAt", p.getCreatedAt().toString());
        return map;
    }

    private int trendingScoreWithVotes(BaiVietCongDong p, int votes) {
        int comments = p.getComments() != null ? p.getComments().size() : 0;
        return p.getLikes() * 2 + comments * 3 + p.getShares() * 2 + votes * 2;
    }

    private boolean matchesSearch(BaiVietCongDong p, String query) {
        String author = p.getAuthor() != null && p.getAuthor().getFullName() != null
                ? p.getAuthor().getFullName().toLowerCase(Locale.ROOT) : "";
        String title = p.getTitle() != null ? p.getTitle().toLowerCase(Locale.ROOT) : "";
        String text = p.getContent() != null ? p.getContent().toLowerCase(Locale.ROOT) : "";
        String dish = p.getDishName() != null ? p.getDishName().toLowerCase(Locale.ROOT) : "";
        return author.contains(query) || title.contains(query) || text.contains(query) || dish.contains(query);
    }

    private String resolvePostTitle(String postType, String dishName) {
        if (dishName != null && !dishName.isBlank()) {
            return switch (postType) {
                case "question" -> "Hỏi đáp: " + dishName.trim();
                case "recipe" -> "Công thức: " + dishName.trim();
                case "menu" -> "Thực đơn: " + dishName.trim();
                case "video" -> "Video: " + dishName.trim();
                default -> "Thành phẩm: " + dishName.trim();
            };
        }
        return switch (postType) {
            case "question" -> "Hỏi đáp & Giải cứu món ăn";
            case "recipe" -> "Chia sẻ công thức cá nhân";
            case "menu" -> "Thực đơn gia đình hôm nay";
            case "video" -> "Video vào bếp cùng SmartCook";
            default -> "Kinh nghiệm vào bếp";
        };
    }

    private Map<String, Integer> computeReactionCounts(UUID postId, int totalLikes) {
        return buildReactionMapFromList(likeRepo.findByIdPostId(postId), totalLikes);
    }

    private Map<String, Integer> buildReactionMapFromList(List<LuotThichBaiViet> likesList, int totalLikes) {
        Map<String, Integer> counts = new LinkedHashMap<>();
        int tracked = 0;
        for (LuotThichBaiViet item : likesList) {
            String key = normalizeReaction(item.getReactionType());
            counts.put(key, counts.getOrDefault(key, 0) + 1);
            tracked++;
        }
        int seedRemainder = Math.max(0, totalLikes - tracked);
        if (seedRemainder > 0) {
            counts.put("love", counts.getOrDefault("love", 0) + seedRemainder);
        }
        return counts;
    }

    private String normalizeReaction(String raw) {
        if (raw == null) return "love";
        String lower = raw.trim().toLowerCase(Locale.ROOT);
        if (ALLOWED_REACTIONS.contains(lower)) return lower;
        return switch (lower) {
            case "thích" -> "like";
            case "yêu thích", "tim" -> "love";
            case "thương thương" -> "care";
            case "buồn" -> "sad";
            case "phẫn nộ", "giận" -> "angry";
            default -> "love";
        };
    }

    private String normalizePrivacy(String raw) {
        String lower = raw == null ? "" : raw.trim().toLowerCase(Locale.ROOT);
        if ("private".equals(lower) || "chỉ mình tôi".equals(lower)) {
            return "private";
        }
        return "public";
    }

    private List<String> splitImageUrls(String raw) {
        if (raw == null || raw.isBlank()) return Collections.emptyList();
        List<String> list = new ArrayList<>();
        for (String part : raw.split("\\|")) {
            String trimmed = vn.smartcook.common.MediaUrlNormalizer.toPortablePath(part);
            if (trimmed != null && !trimmed.isEmpty()
                    && !"assets/images/food_hero.png".equals(trimmed)
                    && !"assets/images/banners/home_hero.png".equals(trimmed)) {
                list.add(trimmed);
            }
        }
        return list;
    }

    private String joinImageUrlsWithinLimit(List<String> urls, int maxLen) {
        if (urls == null || urls.isEmpty()) return null;
        StringBuilder sb = new StringBuilder();
        for (String u : urls) {
            if (u == null || u.isBlank()) continue;
            if (sb.isEmpty()) {
                if (u.length() <= maxLen) sb.append(u);
            } else if (sb.length() + 1 + u.length() <= maxLen) {
                sb.append('|').append(u);
            }
        }
        return sb.isEmpty() ? null : sb.toString();
    }

    private String resolveExtension(String originalFilename, String contentType) {
        if (originalFilename != null && originalFilename.contains(".")) {
            String ext = originalFilename.substring(originalFilename.lastIndexOf('.') + 1).toLowerCase(Locale.ROOT);
            if ("jfif".equals(ext)) return "jpg";
            if (!ext.isBlank()) return ext;
        }
        if (contentType != null) {
            return switch (contentType.toLowerCase(Locale.ROOT)) {
                case "image/png" -> "png";
                case "image/webp" -> "webp";
                case "image/gif" -> "gif";
                case "image/heic" -> "heic";
                case "image/heif" -> "heif";
                default -> "jpg";
            };
        }
        return "jpg";
    }

    private String fallbackMimeType(String filename) {
        String lower = filename.toLowerCase(Locale.ROOT);
        if (lower.endsWith(".png")) return "image/png";
        if (lower.endsWith(".webp")) return "image/webp";
        if (lower.endsWith(".gif")) return "image/gif";
        if (lower.endsWith(".heic")) return "image/heic";
        if (lower.endsWith(".heif")) return "image/heif";
        if (lower.endsWith(".mp4") || lower.endsWith(".m4v")) return "video/mp4";
        if (lower.endsWith(".mov")) return "video/quicktime";
        if (lower.endsWith(".webm")) return "video/webm";
        return "image/jpeg";
    }

    private UUID getAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }
}
