package vn.smartcook.community;

import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.util.*;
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
import vn.smartcook.profile.TheoDoiRepository;

@RestController
@RequestMapping("/api/community")
public class CommunityController {
    private static final Set<String> ALLOWED_EXTENSIONS = Set.of(
            "jpg", "jpeg", "png", "webp", "heic", "heif", "gif"
    );

    private final BaiVietRepository postRepo;
    private final BinhLuanRepository commentRepo;
    private final LuotThichRepository likeRepo;
    private final TaiKhoanRepository accountRepo;
    private final TheoDoiRepository followRepo;
    private final Path uploadDir;

    public CommunityController(
            BaiVietRepository postRepo,
            BinhLuanRepository commentRepo,
            LuotThichRepository likeRepo,
            TaiKhoanRepository accountRepo,
            TheoDoiRepository followRepo
    ) {
        this.postRepo = postRepo;
        this.commentRepo = commentRepo;
        this.likeRepo = likeRepo;
        this.accountRepo = accountRepo;
        this.followRepo = followRepo;
        this.uploadDir = Paths.get("uploads", "community").toAbsolutePath().normalize();
    }

    /**
     * Bảng tin công đồng hỗ trợ phân trang (?page=0&size=10), chỉ trả về bài viết Công khai.
     */
    @GetMapping("/posts")
    public Map<String, Object> listPosts(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size,
            HttpServletRequest request) {
        UUID viewerId = getAccountId(request);
        int safePage = Math.max(0, page);
        int safeSize = Math.max(1, Math.min(size, 30));

        if (safePage == 0 && postRepo.count() == 0) {
            initSamplePosts();
        }

        Page<BaiVietCongDong> pageResult = postRepo.findByPrivacyOrderByCreatedAtDesc(
                "public", PageRequest.of(safePage, safeSize));
        Set<UUID> followingIds = viewerId == null
                ? Collections.emptySet()
                : new HashSet<>(followRepo.findFollowingIds(viewerId));

        List<Map<String, Object>> dtos = pageResult.getContent().stream()
                .map(p -> toDto(p, viewerId, followingIds))
                .toList();

        Map<String, Object> resp = new HashMap<>();
        resp.put("posts", dtos);
        resp.put("page", safePage);
        resp.put("size", safeSize);
        resp.put("hasMore", pageResult.hasNext());
        resp.put("nextPage", pageResult.hasNext() ? safePage + 1 : null);
        resp.put("totalElements", pageResult.getTotalElements());
        return resp;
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
        List<Map<String, Object>> dtos = pageResult.getContent().stream()
                .map(p -> toDto(p, viewerId, followingIds))
                .toList();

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
        String privacy = normalizePrivacy(body.get("privacy") != null ? body.get("privacy").toString() : "public");
        Object rawUrls = body.get("imageUrls");

        List<String> imageUrls = new ArrayList<>();
        if (rawUrls instanceof List<?> list) {
            for (Object item : list) {
                if (item != null && !item.toString().isBlank()) {
                    imageUrls.add(item.toString().trim());
                }
            }
        }
        if (imageUrls.isEmpty() && imageUrl != null && !imageUrl.isBlank()) {
            imageUrls.add(imageUrl.trim());
        }

        String storedImages = joinImageUrlsWithinLimit(imageUrls, 500);

        BaiVietCongDong p = new BaiVietCongDong();
        p.setAuthor(author);
        p.setTitle(dishName != null && !dishName.isBlank() ? "Thành phẩm: " + dishName.trim() : "Bếp nhà hôm nay");
        p.setContent(text != null ? text.trim() : "");
        p.setDishName(dishName != null && !dishName.isBlank() ? dishName.trim() : null);
        p.setImageUrl(storedImages != null ? storedImages : "assets/images/food_hero.png");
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
        postRepo.delete(post);
        return Map.of("message", "Đã xóa bài viết.");
    }

    @PostMapping("/posts/{id}/like")
    @Transactional
    public Map<String, Object> likePost(@PathVariable UUID id, HttpServletRequest request) {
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

        boolean alreadyLiked = likeRepo.existsByIdPostIdAndIdAccountId(id, accountId);
        boolean nowLiked;
        if (alreadyLiked) {
            likeRepo.deleteByIdPostIdAndIdAccountId(id, accountId);
            post.setLikes(Math.max(0, post.getLikes() - 1));
            nowLiked = false;
        } else {
            likeRepo.save(new LuotThichBaiViet(id, accountId));
            post.setLikes(post.getLikes() + 1);
            nowLiked = true;
        }
        postRepo.save(post);
        return Map.of(
                "likes", post.getLikes(),
                "liked", nowLiked,
                "message", nowLiked ? "Đã thả tim bài viết." : "Đã bỏ thích bài viết."
        );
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

        List<BinhLuanBaiViet> comments = commentRepo.findByPostIdOrderByCreatedAtAsc(id);
        List<Map<String, Object>> dtos = comments.stream().map(c -> {
            Map<String, Object> m = new HashMap<>();
            m.put("id", c.getId().toString());
            m.put("authorId", c.getAuthor() != null ? c.getAuthor().getId().toString() : null);
            m.put("author", c.getAuthor() != null ? c.getAuthor().getFullName() : "Đầu bếp SmartCook");
            m.put("authorAvatarUrl", c.getAuthor() != null ? c.getAuthor().getAvatarUrl() : null);
            m.put("content", c.getContent());
            m.put("createdAt", c.getCreatedAt().toString());
            return m;
        }).toList();
        return Map.of("comments", dtos);
    }

    @PostMapping("/posts/{id}/comments")
    @Transactional
    public Map<String, Object> addComment(@PathVariable UUID id, @RequestBody Map<String, String> body, HttpServletRequest request) {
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

        String text = body.get("content");
        if (text == null || text.isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nội dung bình luận không được để trống.");
        }

        BinhLuanBaiViet comment = new BinhLuanBaiViet();
        comment.setPost(post);
        comment.setAuthor(author);
        comment.setContent(text.trim());
        comment = commentRepo.save(comment);

        Map<String, Object> res = new HashMap<>();
        res.put("id", comment.getId().toString());
        res.put("authorId", author.getId().toString());
        res.put("author", author.getFullName());
        res.put("authorAvatarUrl", author.getAvatarUrl());
        res.put("content", comment.getContent());
        res.put("createdAt", comment.getCreatedAt().toString());
        return Map.of("comment", res);
    }

    private List<BaiVietCongDong> initSamplePosts() {
        List<TaiKhoan> accounts = accountRepo.findAll();
        if (accounts.isEmpty()) return Collections.emptyList();
        TaiKhoan firstUser = accounts.get(0);

        List<BaiVietCongDong> samples = new ArrayList<>();
        BaiVietCongDong p1 = new BaiVietCongDong();
        p1.setAuthor(firstUser);
        p1.setTitle("Cá hồi sốt mật ong cực ngon");
        p1.setContent("Hôm nay mình vừa thử làm món Cá hồi sốt mật ong theo công thức của SmartCook. Sốt chua ngọt đậm đà, da cá giòn rụm, cả nhà ai cũng khen!");
        p1.setDishName("Cá hồi sốt mật ong");
        p1.setImageUrl("assets/images/food_hero.png");
        p1.setPrivacy("public");
        p1.setLikes(142);
        samples.add(p1);

        BaiVietCongDong p2 = new BaiVietCongDong();
        p2.setAuthor(firstUser);
        p2.setTitle("Bữa trưa nhanh gọn với bún gà");
        p2.setContent("Tận dụng thịt gà còn trong tủ lạnh làm ngay bát bún gà trộn thanh mát cho trưa hè. Nhanh gọn chỉ mất 15 phút mà đủ chất!");
        p2.setDishName("Bún gà trộn thanh mát");
        p2.setImageUrl("assets/images/food_hero.png");
        p2.setPrivacy("public");
        p2.setLikes(89);
        samples.add(p2);

        return postRepo.saveAll(samples);
    }

    private Map<String, Object> toDto(BaiVietCongDong p, UUID viewerId, Set<UUID> followingIds) {
        List<String> imageUrls = splitImageUrls(p.getImageUrl());
        String primaryImage = imageUrls.isEmpty() ? "assets/images/food_hero.png" : imageUrls.get(0);
        UUID authorId = p.getAuthor() != null ? p.getAuthor().getId() : null;
        boolean liked = viewerId != null && likeRepo.existsByIdPostIdAndIdAccountId(p.getId(), viewerId);
        boolean followingAuthor = authorId != null && followingIds.contains(authorId);
        boolean isOwner = viewerId != null && authorId != null && viewerId.equals(authorId);

        Map<String, Object> map = new HashMap<>();
        map.put("id", p.getId().toString());
        map.put("authorId", authorId != null ? authorId.toString() : null);
        map.put("author", p.getAuthor() != null ? p.getAuthor().getFullName() : "Đầu bếp SmartCook");
        map.put("authorAvatarUrl", p.getAuthor() != null ? p.getAuthor().getAvatarUrl() : null);
        map.put("title", p.getTitle());
        map.put("text", p.getContent());
        map.put("dishName", p.getDishName());
        map.put("imageUrl", primaryImage);
        map.put("imageUrls", imageUrls);
        map.put("privacy", "private".equals(p.getPrivacy()) ? "Chỉ mình tôi" : "Công khai");
        map.put("privacyKey", p.getPrivacy());
        map.put("likes", p.getLikes());
        map.put("liked", liked);
        map.put("followingAuthor", followingAuthor);
        map.put("isOwner", isOwner);
        map.put("comments", p.getComments() != null ? p.getComments().size() : 0);
        map.put("createdAt", p.getCreatedAt().toString());
        return map;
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
            String trimmed = part.trim();
            if (!trimmed.isEmpty()) list.add(trimmed);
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
        return "image/jpeg";
    }

    private UUID getAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }
}
