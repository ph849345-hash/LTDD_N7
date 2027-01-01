package vn.smartcook.story;

import jakarta.servlet.http.HttpServletRequest;
import java.time.LocalDateTime;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.common.MediaUrlNormalizer;

@RestController
@RequestMapping("/api/stories")
public class StoryController {
    private final TinKhoanhKhacRepository storyRepo;
    private final LuotXemTinRepository viewRepo;
    private final TaiKhoanRepository accountRepo;

    public StoryController(
            TinKhoanhKhacRepository storyRepo,
            LuotXemTinRepository viewRepo,
            TaiKhoanRepository accountRepo
    ) {
        this.storyRepo = storyRepo;
        this.viewRepo = viewRepo;
        this.accountRepo = accountRepo;
    }

    @GetMapping
    public Map<String, Object> listActiveStories(HttpServletRequest request) {
        UUID viewerId = getOptionalAccountId(request);
        List<TinKhoanhKhac> stories = storyRepo.findActiveStoriesVisibleTo(LocalDateTime.now(), viewerId);
        return Map.of("stories", toDtosBatch(stories, viewerId));
    }

    @GetMapping("/user/{userId}")
    public Map<String, Object> listUserActiveStories(
            @PathVariable UUID userId,
            HttpServletRequest request) {
        UUID viewerId = getOptionalAccountId(request);
        List<TinKhoanhKhac> stories = storyRepo.findActiveByAuthorVisibleTo(LocalDateTime.now(), userId, viewerId);
        return Map.of("stories", toDtosBatch(stories, viewerId));
    }

    @PostMapping
    @Transactional
    public Map<String, Object> createStory(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        TaiKhoan author = accountRepo.findById(accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tài khoản."));

        String content = body.get("content") != null ? body.get("content").toString().trim() : null;
        String imageUrl = body.get("imageUrl") != null ? MediaUrlNormalizer.toPortablePath(body.get("imageUrl").toString()) : null;
        String thumbnailUrl = body.get("thumbnailUrl") != null ? MediaUrlNormalizer.toPortablePath(body.get("thumbnailUrl").toString()) : null;
        String backgroundColor = body.get("backgroundColor") != null ? body.get("backgroundColor").toString().trim() : null;

        if ((content == null || content.isEmpty()) && (imageUrl == null || imageUrl.isEmpty())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tin cần có hình ảnh hoặc nội dung chia sẻ.");
        }

        String privacy = normalizePrivacy(body.get("privacy") != null ? body.get("privacy").toString() : "public");
        LocalDateTime now = LocalDateTime.now();

        TinKhoanhKhac story = new TinKhoanhKhac();
        story.setAuthor(author);
        story.setContent(content != null && !content.isEmpty() ? content : null);
        story.setImageUrl(imageUrl != null && !imageUrl.isEmpty() ? imageUrl : null);
        story.setThumbnailUrl(thumbnailUrl != null && !thumbnailUrl.isEmpty() ? thumbnailUrl : null);
        story.setBackgroundColor(backgroundColor != null && !backgroundColor.isEmpty() ? backgroundColor : null);
        story.setPrivacy(privacy);
        story.setCreatedAt(now);
        story.setExpiresAt(now.plusHours(24));

        story = storyRepo.save(story);
        return Map.of("story", toDto(story, accountId));
    }

    @PostMapping("/{id}/view")
    @Transactional
    public Map<String, Object> markViewed(
            @PathVariable UUID id,
            HttpServletRequest request) {
        UUID viewerId = requireAccountId(request);
        TinKhoanhKhac story = storyRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tin."));
        if (story.getExpiresAt().isBefore(LocalDateTime.now())) {
            throw new ResponseStatusException(HttpStatus.GONE, "Tin này đã hết hạn sau 24 giờ.");
        }
        boolean isOwner = story.getAuthor().getId().equals(viewerId);
        if ("private".equals(story.getPrivacy()) && !isOwner) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền xem tin riêng tư này.");
        }
        if (!viewRepo.existsByIdStoryIdAndIdViewerId(id, viewerId)) {
            viewRepo.save(new LuotXemTin(id, viewerId));
        }
        return Map.of("viewed", true, "viewsCount", viewRepo.countByIdStoryId(id));
    }

    @DeleteMapping("/{id}")
    @Transactional
    public Map<String, String> deleteStory(
            @PathVariable UUID id,
            HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        TinKhoanhKhac story = storyRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tin."));
        if (!story.getAuthor().getId().equals(accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn chỉ có thể xóa tin của chính mình.");
        }
        storyRepo.delete(story);
        return Map.of("message", "Đã xóa tin.");
    }

    private List<Map<String, Object>> toDtosBatch(List<TinKhoanhKhac> stories, UUID viewerId) {
        if (stories == null || stories.isEmpty()) return List.of();
        List<UUID> storyIds = stories.stream().map(TinKhoanhKhac::getId).filter(Objects::nonNull).toList();
        Set<UUID> viewedIds = new HashSet<>();
        Map<UUID, Long> viewCounts = new HashMap<>();
        if (viewerId != null && !storyIds.isEmpty()) {
            List<UUID> batchViewed = viewRepo.findViewedStoryIdsByViewer(viewerId, storyIds);
            if (batchViewed != null) viewedIds.addAll(batchViewed);
            List<UUID> ownedIds = stories.stream()
                    .filter(s -> s.getAuthor() != null && viewerId.equals(s.getAuthor().getId()))
                    .map(TinKhoanhKhac::getId)
                    .filter(Objects::nonNull)
                    .toList();
            if (!ownedIds.isEmpty()) {
                List<Object[]> grouped = viewRepo.countViewsGroupedByStoryIds(ownedIds);
                if (grouped != null) {
                    for (Object[] row : grouped) {
                        if (row != null && row.length >= 2 && row[0] instanceof UUID sid && row[1] instanceof Number cnt) {
                            viewCounts.put(sid, cnt.longValue());
                        }
                    }
                }
            }
        }
        return stories.stream().map(s -> {
            boolean isOwner = viewerId != null && s.getAuthor().getId().equals(viewerId);
            boolean viewedByMe = viewedIds.contains(s.getId());
            long count = viewCounts.getOrDefault(s.getId(), 0L);
            return buildStoryDto(s, isOwner, viewedByMe, count);
        }).toList();
    }

    private Map<String, Object> toDto(TinKhoanhKhac s, UUID viewerId) {
        boolean isOwner = viewerId != null && s.getAuthor().getId().equals(viewerId);
        boolean viewedByMe = viewerId != null && viewRepo.existsByIdStoryIdAndIdViewerId(s.getId(), viewerId);
        long viewsCount = isOwner ? viewRepo.countByIdStoryId(s.getId()) : 0L;
        return buildStoryDto(s, isOwner, viewedByMe, viewsCount);
    }

    private Map<String, Object> buildStoryDto(TinKhoanhKhac s, boolean isOwner, boolean viewedByMe, long viewsCount) {
        Map<String, Object> m = new HashMap<>();
        m.put("id", s.getId().toString());
        m.put("authorId", s.getAuthor().getId().toString());
        m.put("authorName", s.getAuthor().getFullName());
        m.put("authorAvatarUrl", MediaUrlNormalizer.toPortablePath(s.getAuthor().getAvatarUrl()));
        m.put("content", s.getContent());
        m.put("imageUrl", MediaUrlNormalizer.toPortablePath(s.getImageUrl()));
        m.put("thumbnailUrl", MediaUrlNormalizer.toPortablePath(s.getThumbnailUrl()));
        m.put("backgroundColor", s.getBackgroundColor());
        m.put("privacy", "private".equals(s.getPrivacy()) ? "Chỉ mình tôi" : "Công khai");
        m.put("privacyKey", s.getPrivacy());
        m.put("createdAt", s.getCreatedAt().toString());
        m.put("expiresAt", s.getExpiresAt().toString());
        m.put("viewedByMe", viewedByMe);
        m.put("isOwner", isOwner);
        if (isOwner) {
            m.put("viewsCount", viewsCount);
        }
        return m;
    }

    private String normalizePrivacy(String raw) {
        String lower = raw == null ? "" : raw.trim().toLowerCase(Locale.ROOT);
        if ("private".equals(lower) || "chỉ mình tôi".equals(lower)) {
            return "private";
        }
        return "public";
    }

    private UUID getOptionalAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }

    private UUID requireAccountId(HttpServletRequest request) {
        UUID id = getOptionalAccountId(request);
        if (id == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        return id;
    }
}
