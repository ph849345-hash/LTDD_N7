package vn.smartcook.profile;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.common.MediaUrlNormalizer;
import vn.smartcook.community.BaiVietRepository;
import vn.smartcook.engagement.EngagementService;
import vn.smartcook.recipe.CongThucRepository;

@Service
public class ProfileService {
    private static final DateTimeFormatter VN_DATE_TIME = DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");
    private static final Set<String> VALID_DOB_VISIBILITY = Set.of("hidden", "day_month", "full");

    private final TaiKhoanRepository accountRepo;
    private final TheoDoiRepository followRepo;
    private final BaiVietRepository postRepo;
    private final CongThucRepository recipeRepo;
    private EngagementService engagementService;

    @Autowired(required = false)
    public void setEngagementService(EngagementService engagementService) {
        this.engagementService = engagementService;
    }

    public ProfileService(
            TaiKhoanRepository accountRepo,
            TheoDoiRepository followRepo,
            BaiVietRepository postRepo
    ) {
        this(accountRepo, followRepo, postRepo, null);
    }

    @Autowired
    public ProfileService(
            TaiKhoanRepository accountRepo,
            TheoDoiRepository followRepo,
            BaiVietRepository postRepo,
            CongThucRepository recipeRepo
    ) {
        this.accountRepo = accountRepo;
        this.followRepo = followRepo;
        this.postRepo = postRepo;
        this.recipeRepo = recipeRepo;
    }

    public Map<String, Object> getMyProfile(UUID viewerId) {
        TaiKhoan me = requireAccount(viewerId);
        return toProfileDto(me, viewerId, true);
    }

    public Map<String, Object> getUserProfile(UUID targetUserId, UUID viewerId) {
        TaiKhoan target = accountRepo.findById(targetUserId)
                .filter(TaiKhoan::isActive)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy người dùng."));
        boolean isOwner = viewerId != null && viewerId.equals(targetUserId);
        return toProfileDto(target, viewerId, isOwner);
    }

    /**
     * Cập nhật thông tin hồ sơ (KHÔNG cho phép sửa thời điểm khóa đổi tên hoặc đổi tên qua endpoint này).
     * Đổi tên hiển thị bắt buộc đi qua renameDisplayName() để thực thi khóa 7 ngày.
     */
    @Transactional
    public Map<String, Object> updateProfile(UUID accountId, Map<String, Object> body) {
        TaiKhoan account = requireAccount(accountId);

        if (body.containsKey("username")) {
            Object rawUser = body.get("username");
            if (rawUser == null || rawUser.toString().isBlank()) {
                account.setUsername(null);
            } else {
                String clean = rawUser.toString().trim().toLowerCase(Locale.ROOT);
                if (!clean.matches("^[a-z0-9._]{3,30}$")) {
                    throw new ResponseStatusException(
                            HttpStatus.BAD_REQUEST,
                            "Tên tài khoản phải dài 3-30 ký tự, chỉ gồm chữ thường, số, dấu chấm hoặc gạch dưới.");
                }
                accountRepo.findByUsernameIgnoreCase(clean).ifPresent(existing -> {
                    if (!existing.getId().equals(accountId)) {
                        throw new ResponseStatusException(HttpStatus.CONFLICT, "Tên tài khoản này đã có người sử dụng.");
                    }
                });
                account.setUsername(clean);
            }
        }

        if (body.containsKey("bio")) {
            Object rawBio = body.get("bio");
            String bio = rawBio == null ? null : rawBio.toString().trim();
            if (bio != null && bio.length() > 500) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Giới thiệu tối đa 500 ký tự.");
            }
            account.setBio(bio == null || bio.isEmpty() ? null : bio);
        }

        if (body.containsKey("avatarUrl")) {
            Object raw = body.get("avatarUrl");
            String url = raw == null ? null : MediaUrlNormalizer.toPortablePath(raw.toString());
            if (url != null && url.length() > 500) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Đường dẫn ảnh đại diện quá dài.");
            }
            account.setAvatarUrl(url == null || url.isEmpty() ? null : url);
        }

        if (body.containsKey("coverUrl")) {
            Object raw = body.get("coverUrl");
            String url = raw == null ? null : MediaUrlNormalizer.toPortablePath(raw.toString());
            if (url != null && url.length() > 500) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Đường dẫn ảnh bìa quá dài.");
            }
            account.setCoverUrl(url == null || url.isEmpty() ? null : url);
        }

        if (body.containsKey("birthday")) {
            Object rawDob = body.get("birthday");
            if (rawDob == null || rawDob.toString().isBlank()) {
                account.setBirthday(null);
            } else {
                LocalDate parsed;
                try {
                    parsed = LocalDate.parse(rawDob.toString().trim());
                } catch (Exception e) {
                    throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Định dạng ngày sinh không hợp lệ (yyyy-MM-dd).");
                }
                LocalDate today = LocalDate.now();
                if (parsed.isAfter(today)) {
                    throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ngày sinh không được nằm trong tương lai.");
                }
                if (parsed.isBefore(LocalDate.of(1900, 1, 1))) {
                    throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ngày sinh không hợp lệ.");
                }
                account.setBirthday(parsed);
            }
        }

        if (body.containsKey("birthdayVisibility")) {
            String vis = String.valueOf(body.get("birthdayVisibility")).trim().toLowerCase(Locale.ROOT);
            if (!VALID_DOB_VISIBILITY.contains(vis)) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tùy chọn hiển thị ngày sinh không hợp lệ.");
            }
            account.setBirthdayVisibility(vis);
        }

        if (body.containsKey("showZodiac")) {
            account.setShowZodiac(Boolean.TRUE.equals(body.get("showZodiac")));
        }

        if (body.containsKey("discoverable")) {
            account.setDiscoverable(Boolean.TRUE.equals(body.get("discoverable")));
        }

        account = accountRepo.save(account);
        return toProfileDto(account, accountId, true);
    }

    /**
     * Đổi tên hiển thị với quy tắc khóa bắt buộc 7 ngày thực thi hoàn toàn theo đồng hồ máy chủ.
     */
    @Transactional
    public Map<String, Object> renameDisplayName(UUID accountId, String rawNewName) {
        TaiKhoan account = requireAccount(accountId);
        if (rawNewName == null || rawNewName.trim().length() < 2) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên hiển thị phải có ít nhất 2 ký tự.");
        }
        String newName = rawNewName.trim();
        if (newName.length() > 100) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên hiển thị tối đa 100 ký tự.");
        }
        if (newName.equals(account.getFullName())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên mới phải khác tên hiển thị hiện tại.");
        }

        LocalDateTime now = LocalDateTime.now();
        LocalDateTime allowedAt = account.getNextRenameAllowedAt();
        if (allowedAt != null && now.isBefore(allowedAt)) {
            throw new RenameCooldownException(
                    "Bạn chỉ có thể đổi tên hiển thị 7 ngày một lần. Thời điểm được phép đổi tên tiếp theo: "
                            + allowedAt.format(VN_DATE_TIME) + ".",
                    allowedAt
            );
        }

        LocalDateTime nextAllowed = now.plusDays(7);
        account.setFullName(newName);
        account.setLastRenamedAt(now);
        account.setNextRenameAllowedAt(nextAllowed);
        account = accountRepo.save(account);

        Map<String, Object> result = new HashMap<>(toProfileDto(account, accountId, true));
        result.put("message", "Đổi tên thành công! Bạn có thể đổi tên tiếp theo vào ngày "
                + nextAllowed.format(VN_DATE_TIME) + ".");
        return result;
    }

    @Transactional
    public Map<String, Object> followUser(UUID viewerId, UUID targetUserId) {
        if (viewerId.equals(targetUserId)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Bạn không thể tự theo dõi chính mình.");
        }
        TaiKhoan target = accountRepo.findById(targetUserId)
                .filter(TaiKhoan::isActive)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy người dùng."));

        boolean newlyFollowed = !followRepo.existsByIdFollowerIdAndIdFollowingId(viewerId, targetUserId);
        if (newlyFollowed) {
            followRepo.save(new TheoDoiNguoiDung(viewerId, targetUserId));
            if (engagementService != null) {
                String actorName = engagementService.displayName(viewerId);
                engagementService.notifyUser(
                        targetUserId,
                        viewerId,
                        "follow",
                        "Người theo dõi mới",
                        actorName + " đã bắt đầu theo dõi bếp của bạn.",
                        viewerId
                );
            }
        }

        boolean isFollowedBy = followRepo.existsByIdFollowerIdAndIdFollowingId(targetUserId, viewerId);
        return Map.of(
                "userId", target.getId().toString(),
                "isFollowing", true,
                "isFollowedBy", isFollowedBy,
                "isMutualFollow", isFollowedBy,
                "followersCount", followRepo.countByIdFollowingId(targetUserId),
                "followingCount", followRepo.countByIdFollowerId(targetUserId)
        );
    }

    @Transactional
    public Map<String, Object> unfollowUser(UUID viewerId, UUID targetUserId) {
        if (viewerId.equals(targetUserId)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thao tác không hợp lệ.");
        }
        followRepo.deleteByIdFollowerIdAndIdFollowingId(viewerId, targetUserId);
        boolean isFollowedBy = followRepo.existsByIdFollowerIdAndIdFollowingId(targetUserId, viewerId);
        return Map.of(
                "userId", targetUserId.toString(),
                "isFollowing", false,
                "isFollowedBy", isFollowedBy,
                "isMutualFollow", false,
                "followersCount", followRepo.countByIdFollowingId(targetUserId),
                "followingCount", followRepo.countByIdFollowerId(targetUserId)
        );
    }

    public Map<String, Object> getFollowStatus(UUID viewerId, UUID targetUserId) {
        boolean isFollowing = viewerId != null && followRepo.existsByIdFollowerIdAndIdFollowingId(viewerId, targetUserId);
        boolean isFollowedBy = viewerId != null && followRepo.existsByIdFollowerIdAndIdFollowingId(targetUserId, viewerId);
        return Map.of(
                "userId", targetUserId.toString(),
                "isFollowing", isFollowing,
                "isFollowedBy", isFollowedBy,
                "isMutualFollow", isFollowing && isFollowedBy,
                "followersCount", followRepo.countByIdFollowingId(targetUserId),
                "followingCount", followRepo.countByIdFollowerId(targetUserId)
        );
    }

    public List<Map<String, Object>> getNewestUsers(UUID viewerId, int limit) {
        return getNewestUsers(viewerId, limit, "all");
    }

    public List<Map<String, Object>> getNewestUsers(UUID viewerId, int limit, String roleFilter) {
        int safeLimit = Math.max(1, Math.min(limit, 50));
        List<TaiKhoan> list = accountRepo.findNewestDiscoverable(viewerId, PageRequest.of(0, 60));
        List<TaiKhoan> filtered = list.stream()
                .filter(u -> matchesRoleOrSpecialtyFilter(u, roleFilter))
                .limit(safeLimit)
                .toList();
        return toUserCardDtosBatch(filtered, viewerId);
    }

    public List<Map<String, Object>> getSuggestedUsers(UUID viewerId, int limit) {
        return getSuggestedUsers(viewerId, limit, "all");
    }

    public List<Map<String, Object>> getSuggestedUsers(UUID viewerId, int limit, String roleFilter) {
        int safeLimit = Math.max(1, Math.min(limit, 50));
        Set<UUID> alreadyFollowing = viewerId == null
                ? Collections.emptySet()
                : new HashSet<>(followRepo.findFollowingIds(viewerId));

        List<TaiKhoan> candidates = accountRepo.findNewestDiscoverable(viewerId, PageRequest.of(0, 60));
        List<TaiKhoan> picked = new ArrayList<>();
        for (TaiKhoan u : candidates) {
            if (viewerId != null && u.getId().equals(viewerId)) continue;
            if (alreadyFollowing.contains(u.getId())) continue;
            if (!matchesRoleOrSpecialtyFilter(u, roleFilter)) continue;
            picked.add(u);
            if (picked.size() >= safeLimit) break;
        }
        return toUserCardDtosBatch(picked, viewerId);
    }

    public List<Map<String, Object>> searchUsers(UUID viewerId, String query, int limit) {
        return searchUsers(viewerId, query, limit, "all");
    }

    public List<Map<String, Object>> searchUsers(UUID viewerId, String query, int limit, String roleFilter) {
        if (query == null || query.trim().isEmpty()) {
            return Collections.emptyList();
        }
        int safeLimit = Math.max(1, Math.min(limit, 50));
        List<TaiKhoan> list = accountRepo.searchDiscoverable(query.trim(), viewerId, PageRequest.of(0, 60));
        List<TaiKhoan> picked = list.stream()
                .filter(u -> matchesRoleOrSpecialtyFilter(u, roleFilter))
                .limit(safeLimit)
                .toList();
        return toUserCardDtosBatch(picked, viewerId);
    }

    private static boolean matchesRoleOrSpecialtyFilter(TaiKhoan u, String roleFilter) {
        String rf = roleFilter == null ? "all" : roleFilter.trim().toLowerCase(Locale.ROOT);
        if (rf.isEmpty() || "all".equals(rf) || "tat_ca".equals(rf)) return true;
        String role = u.getCommunityRole() != null ? u.getCommunityRole().toLowerCase(Locale.ROOT) : "member";
        String grp = u.getSpecialtyGroup() != null ? u.getSpecialtyGroup().toLowerCase(Locale.ROOT) : "";
        String spec = u.getSpecialty() != null ? u.getSpecialty().toLowerCase(Locale.ROOT) : "";
        return switch (rf) {
            case "chef", "dau_bep" -> "chef".equals(role);
            case "member", "home_cook", "yeu_nau_an" -> !"chef".equals(role);
            case "beginner", "nguoi_moi" -> "beginner".equals(role) || "beginner".equals(grp) || spec.contains("mới học");
            case "vegetarian", "mon_chay" -> "vegetarian".equals(grp) || spec.contains("chay");
            case "bakery", "lam_banh" -> "bakery".equals(grp) || spec.contains("bánh");
            case "family", "gia_dinh" -> "family".equals(grp) || spec.contains("gia đình") || spec.contains("cơm nhà");
            case "healthy" -> spec.contains("healthy") || spec.contains("lành mạnh");
            default -> true;
        };
    }

    public List<Map<String, Object>> getFollowers(UUID targetUserId, UUID viewerId) {
        List<UUID> ids = followRepo.findFollowerIds(targetUserId);
        return loadCardsInOrder(ids, viewerId);
    }

    public List<Map<String, Object>> getFollowing(UUID targetUserId, UUID viewerId) {
        List<UUID> ids = followRepo.findFollowingIdsOrdered(targetUserId);
        return loadCardsInOrder(ids, viewerId);
    }

    private List<Map<String, Object>> loadCardsInOrder(List<UUID> ids, UUID viewerId) {
        if (ids.isEmpty()) return Collections.emptyList();
        Map<UUID, TaiKhoan> byId = new HashMap<>();
        for (TaiKhoan tk : accountRepo.findAllById(ids)) {
            if (tk.isActive()) byId.put(tk.getId(), tk);
        }
        List<TaiKhoan> ordered = new ArrayList<>(ids.size());
        for (UUID id : ids) {
            TaiKhoan tk = byId.get(id);
            if (tk != null) ordered.add(tk);
        }
        return toUserCardDtosBatch(ordered, viewerId);
    }

    public List<Map<String, Object>> toUserCardDtosBatch(List<TaiKhoan> users, UUID viewerId) {
        if (users == null || users.isEmpty()) return Collections.emptyList();
        if (users.size() == 1) {
            return List.of(toUserCardDto(users.get(0), viewerId));
        }
        List<UUID> targetIds = users.stream().map(TaiKhoan::getId).filter(Objects::nonNull).toList();
        Set<UUID> viewerFollowing = new HashSet<>();
        Set<UUID> viewerFollowers = new HashSet<>();
        if (viewerId != null && !targetIds.isEmpty()) {
            List<UUID> fw = followRepo.findViewerFollowingAmong(viewerId, targetIds);
            if (fw != null) viewerFollowing.addAll(fw);
            List<UUID> mf = followRepo.findMutualFollowerIds(viewerId, targetIds);
            if (mf != null) viewerFollowers.addAll(mf);
        }
        Map<UUID, Long> followerCounts = toCountMap(followRepo.countFollowersGrouped(targetIds));
        Map<UUID, Long> postCounts = toCountMap(postRepo.countPublicPostsGrouped(targetIds));
        Map<UUID, Long> recipeCounts = recipeRepo != null
                ? toCountMap(recipeRepo.countPublicRecipesGrouped(targetIds))
                : Collections.emptyMap();

        List<Map<String, Object>> out = new ArrayList<>(users.size());
        for (TaiKhoan u : users) {
            boolean isFollowing = viewerId != null && !viewerId.equals(u.getId()) && viewerFollowing.contains(u.getId());
            boolean isFollowedBy = viewerId != null && !viewerId.equals(u.getId()) && viewerFollowers.contains(u.getId());
            long followersCount = followerCounts.getOrDefault(u.getId(), 0L);
            long postsCount = postCounts.getOrDefault(u.getId(), 0L);
            long recipesCount = recipeCounts.getOrDefault(u.getId(), 0L);
            out.add(buildUserCardMap(u, isFollowing, isFollowedBy, followersCount, postsCount, recipesCount));
        }
        return out;
    }

    private static Map<UUID, Long> toCountMap(List<Object[]> rows) {
        if (rows == null || rows.isEmpty()) return Collections.emptyMap();
        Map<UUID, Long> map = new HashMap<>(rows.size() * 2);
        for (Object[] row : rows) {
            if (row != null && row.length >= 2 && row[0] instanceof UUID id && row[1] instanceof Number cnt) {
                map.put(id, cnt.longValue());
            }
        }
        return map;
    }

    public Map<String, Object> toUserCardDto(TaiKhoan u, UUID viewerId) {
        boolean isFollowing = viewerId != null && !viewerId.equals(u.getId())
                && followRepo.existsByIdFollowerIdAndIdFollowingId(viewerId, u.getId());
        boolean isFollowedBy = viewerId != null && !viewerId.equals(u.getId())
                && followRepo.existsByIdFollowerIdAndIdFollowingId(u.getId(), viewerId);
        long followersCount = followRepo.countByIdFollowingId(u.getId());
        long postsCount = postRepo.countByAuthorIdAndPrivacy(u.getId(), "public");
        long recipesCount = recipeRepo != null ? recipeRepo.countByAuthorIdAndPrivacy(u.getId(), "public") : 0L;
        return buildUserCardMap(u, isFollowing, isFollowedBy, followersCount, postsCount, recipesCount);
    }

    private static Map<String, Object> buildUserCardMap(
            TaiKhoan u,
            boolean isFollowing,
            boolean isFollowedBy,
            long followersCount,
            long postsCount,
            long recipesCount
    ) {

        Map<String, Object> m = new HashMap<>();
        m.put("id", u.getId().toString());
        m.put("fullName", u.getFullName());
        m.put("username", u.getUsername());
        m.put("avatarUrl", MediaUrlNormalizer.toPortablePath(u.getAvatarUrl()));
        m.put("coverUrl", MediaUrlNormalizer.toPortablePath(u.getCoverUrl()));
        m.put("bio", u.getBio());
        m.put("communityRole", u.getCommunityRole() != null ? u.getCommunityRole() : "MEMBER");
        m.put("specialty", u.getSpecialty());
        m.put("roleBadge", u.getRoleBadge());
        m.put("specialtyGroup", u.getSpecialtyGroup());
        m.put("isDemo", u.isDemo());
        m.put("followersCount", followersCount);
        m.put("postsCount", postsCount);
        m.put("recipesCount", recipesCount);
        m.put("isFollowing", isFollowing);
        m.put("isFollowedBy", isFollowedBy);
        m.put("isMutualFollow", isFollowing && isFollowedBy);
        m.put("createdAt", u.getCreatedAt() != null ? u.getCreatedAt().toString() : null);
        return m;
    }

    public Map<String, Object> toProfileDto(TaiKhoan u, UUID viewerId, boolean isOwner) {
        long followersCount = followRepo.countByIdFollowingId(u.getId());
        long followingCount = followRepo.countByIdFollowerId(u.getId());
        long postsCount = isOwner
                ? postRepo.countByAuthorId(u.getId())
                : postRepo.countByAuthorIdAndPrivacy(u.getId(), "public");
        long recipesCount = recipeRepo == null
                ? 0L
                : (isOwner
                        ? recipeRepo.countByAuthorId(u.getId())
                        : recipeRepo.countByAuthorIdAndPrivacy(u.getId(), "public"));

        boolean isFollowing = viewerId != null && !isOwner
                && followRepo.existsByIdFollowerIdAndIdFollowingId(viewerId, u.getId());
        boolean isFollowedBy = viewerId != null && !isOwner
                && followRepo.existsByIdFollowerIdAndIdFollowingId(u.getId(), viewerId);

        Map<String, Object> m = new HashMap<>();
        m.put("id", u.getId().toString());
        m.put("fullName", u.getFullName());
        m.put("username", u.getUsername());
        m.put("avatarUrl", MediaUrlNormalizer.toPortablePath(u.getAvatarUrl()));
        m.put("coverUrl", MediaUrlNormalizer.toPortablePath(u.getCoverUrl()));
        m.put("bio", u.getBio());
        m.put("communityRole", u.getCommunityRole() != null ? u.getCommunityRole() : "MEMBER");
        m.put("specialty", u.getSpecialty());
        m.put("roleBadge", u.getRoleBadge());
        m.put("specialtyGroup", u.getSpecialtyGroup());
        m.put("isDemo", u.isDemo());
        m.put("postsCount", postsCount);
        m.put("recipesCount", recipesCount);
        m.put("followersCount", followersCount);
        m.put("followingCount", followingCount);
        m.put("isOwner", isOwner);
        m.put("isFollowing", isFollowing);
        m.put("isFollowedBy", isFollowedBy);
        m.put("isMutualFollow", isFollowing && isFollowedBy);
        m.put("createdAt", u.getCreatedAt() != null ? u.getCreatedAt().toString() : null);

        // Thông tin riêng tư chỉ trả về cho chủ tài khoản hoặc theo cấu hình công khai
        LocalDate dob = u.getBirthday();
        String vis = u.getBirthdayVisibility() == null ? "hidden" : u.getBirthdayVisibility();
        ZodiacUtil.ZodiacInfo zodiac = ZodiacUtil.resolve(dob);

        if (isOwner) {
            m.put("email", u.getEmail());
            m.put("phoneNumber", u.getPhoneNumber());
            m.put("phoneVerified", u.isPhoneVerified());
            m.put("birthday", dob != null ? dob.toString() : null);
            m.put("birthdayVisibility", vis);
            m.put("showZodiac", u.isShowZodiac());
            m.put("discoverable", u.isDiscoverable());
            m.put("lastRenamedAt", u.getLastRenamedAt() != null ? u.getLastRenamedAt().toString() : null);
            m.put("nextRenameAllowedAt", u.getNextRenameAllowedAt() != null ? u.getNextRenameAllowedAt().toString() : null);
            boolean canRename = u.getNextRenameAllowedAt() == null
                    || !LocalDateTime.now().isBefore(u.getNextRenameAllowedAt());
            m.put("canRenameNow", canRename);
        }

        // Ngày sinh hiển thị công khai (tuân thủ quyền riêng tư)
        String publicDobDisplay = null;
        if (dob != null) {
            if ("full".equals(vis)) {
                publicDobDisplay = String.format("%02d/%02d/%04d", dob.getDayOfMonth(), dob.getMonthValue(), dob.getYear());
            } else if ("day_month".equals(vis)) {
                publicDobDisplay = String.format("%02d/%02d", dob.getDayOfMonth(), dob.getMonthValue());
            }
        }
        m.put("publicBirthdayDisplay", publicDobDisplay);

        // Cung hoàng đạo (hiện cho owner hoặc nếu showZodiac=true)
        if (zodiac != null && (isOwner || u.isShowZodiac())) {
            m.put("zodiacKey", zodiac.key());
            m.put("zodiacName", zodiac.name());
            m.put("zodiacSymbol", zodiac.symbol());
            m.put("zodiacDateRange", zodiac.dateRange());
        } else {
            m.put("zodiacKey", null);
            m.put("zodiacName", null);
        }

        return m;
    }

    private TaiKhoan requireAccount(UUID id) {
        if (id == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        return accountRepo.findById(id)
                .filter(TaiKhoan::isActive)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tài khoản."));
    }
}
