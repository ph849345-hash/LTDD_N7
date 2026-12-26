package vn.smartcook.community;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.data.domain.Pageable;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.profile.ProfileService;
import vn.smartcook.profile.TheoDoiNguoiDung;
import vn.smartcook.profile.TheoDoiRepository;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.YeuThichCongThuc;
import vn.smartcook.recipe.YeuThichRepository;

class CommunityDemoPersonasTest {

    private final Map<UUID, TaiKhoan> accounts = new LinkedHashMap<>();
    private final List<TheoDoiNguoiDung> follows = new ArrayList<>();
    private final Map<UUID, BaiVietCongDong> posts = new LinkedHashMap<>();
    private final Map<UUID, BinhLuanBaiViet> comments = new LinkedHashMap<>();
    private final List<LuotThichBaiViet> likes = new ArrayList<>();
    private final Map<UUID, CongThuc> recipes = new LinkedHashMap<>();
    private final List<YeuThichCongThuc> favorites = new ArrayList<>();

    private TaiKhoanRepository accountRepo;
    private TheoDoiRepository followRepo;
    private BaiVietRepository postRepo;
    private BinhLuanRepository commentRepo;
    private LuotThichRepository likeRepo;
    private CongThucRepository recipeRepo;
    private YeuThichRepository favoriteRepo;

    private CommunitySeedService seedService;
    private ProfileService profileService;

    private UUID realUserId;
    private UUID hiddenQaUserId;

    @BeforeEach
    void setUp() {
        accountRepo = mock(TaiKhoanRepository.class);
        followRepo = mock(TheoDoiRepository.class);
        postRepo = mock(BaiVietRepository.class);
        commentRepo = mock(BinhLuanRepository.class);
        likeRepo = mock(LuotThichRepository.class);
        recipeRepo = mock(CongThucRepository.class);
        favoriteRepo = mock(YeuThichRepository.class);

        // Pre-seed real user that MUST remain untouched
        realUserId = UUID.fromString("732f4c61-0f8f-47e1-b9cd-145a16fa9207");
        TaiKhoan realUser = new TaiKhoan();
        realUser.setId(realUserId);
        realUser.setFullName("Nguyễn Hoàng Phúc");
        realUser.setUsername("hoangphuc");
        realUser.setEmail("phuc@smartcook.vn");
        realUser.setBirthday(LocalDate.of(1997, 5, 20));
        realUser.setBirthdayVisibility("hidden");
        realUser.setDiscoverable(true);
        realUser.setActive(true);
        realUser.setDemo(false);
        realUser.setCreatedAt(LocalDateTime.now().minusDays(2));
        accounts.put(realUserId, realUser);

        // Pre-seed QA account already deactivated/hidden by V31 migration
        hiddenQaUserId = UUID.randomUUID();
        TaiKhoan hiddenQa = new TaiKhoan();
        hiddenQa.setId(hiddenQaUserId);
        hiddenQa.setFullName("QA SmartCook Tester");
        hiddenQa.setUsername("qa_tester");
        hiddenQa.setDiscoverable(false);
        hiddenQa.setActive(false);
        hiddenQa.setDemo(false);
        hiddenQa.setCreatedAt(LocalDateTime.now().minusDays(1));
        accounts.put(hiddenQaUserId, hiddenQa);

        // Pre-seed representative verified library recipes
        addVerifiedRecipe("Cá kho tộ", "assets/images/recipes/ca_kho_to.jpg");
        addVerifiedRecipe("Phở bò", "assets/images/recipes/pho_bo.jpg");
        addVerifiedRecipe("Canh cần ô cá thác lác", "assets/images/recipes/real_canh_can_o.jpg");
        addVerifiedRecipe("Cá hồi sốt mật ong", "assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg");
        addVerifiedRecipe("Salad bơ trứng lòng đào", "assets/images/recipes/salad_bo_trung.jpg");
        addVerifiedRecipe("Bún gà trộn thanh mát", "assets/images/recipes/real_bun_ga_tron.jpg");
        addVerifiedRecipe("Đậu hũ sốt cà chua", "assets/images/recipes/dau_phu_sot_ca.jpg");
        addVerifiedRecipe("Bánh flan truyền thống", "assets/images/recipes/banh_flan.jpg");

        wireRepositoryBehaviors();

        seedService = new CommunitySeedService(
                accountRepo, followRepo, postRepo, commentRepo, likeRepo, recipeRepo, favoriteRepo);
        profileService = new ProfileService(accountRepo, followRepo, postRepo, recipeRepo);
    }

    private void addVerifiedRecipe(String name, String imageUrl) {
        CongThuc r = new CongThuc();
        r.setId(UUID.randomUUID());
        r.setName(name);
        r.setCategory("Món chính");
        r.setMinutes(25);
        r.setDifficulty("Dễ");
        r.setCost(45000);
        r.setServings(2);
        r.setDescription("Công thức chuẩn " + name);
        r.setImageUrl(imageUrl);
        r.setVerificationStatus("VERIFIED");
        r.setPrivacy("public");
        recipes.put(r.getId(), r);
    }

    private void wireRepositoryBehaviors() {
        when(accountRepo.findById(any())).thenAnswer(inv -> Optional.ofNullable(accounts.get(inv.<UUID>getArgument(0))));
        when(accountRepo.existsById(any())).thenAnswer(inv -> accounts.containsKey(inv.<UUID>getArgument(0)));
        when(accountRepo.findAll()).thenAnswer(inv -> new ArrayList<>(accounts.values()));
        when(accountRepo.findAllById(any())).thenAnswer(inv -> {
            List<TaiKhoan> res = new ArrayList<>();
            for (UUID id : inv.<Iterable<UUID>>getArgument(0)) {
                if (accounts.containsKey(id)) res.add(accounts.get(id));
            }
            return res;
        });
        when(accountRepo.existsByUsernameIgnoreCase(anyString())).thenAnswer(inv -> {
            String un = inv.getArgument(0);
            return accounts.values().stream()
                    .anyMatch(a -> a.getUsername() != null && a.getUsername().equalsIgnoreCase(un));
        });
        when(accountRepo.findByUsernameIgnoreCase(anyString())).thenAnswer(inv -> {
            String un = inv.getArgument(0);
            return accounts.values().stream()
                    .filter(a -> a.getUsername() != null && a.getUsername().equalsIgnoreCase(un))
                    .findFirst();
        });
        when(accountRepo.save(any())).thenAnswer(inv -> {
            TaiKhoan tk = inv.getArgument(0);
            if (tk.getId() == null) tk.setId(UUID.randomUUID());
            accounts.put(tk.getId(), tk);
            return tk;
        });
        when(accountRepo.findNewestDiscoverable(any(), any(Pageable.class))).thenAnswer(inv -> {
            UUID excludeId = inv.getArgument(0);
            Pageable pageable = inv.getArgument(1);
            return accounts.values().stream()
                    .filter(a -> a.isActive() && a.isDiscoverable())
                    .filter(a -> excludeId == null || !a.getId().equals(excludeId))
                    .sorted((a, b) -> b.getCreatedAt().compareTo(a.getCreatedAt()))
                    .limit(pageable.getPageSize())
                    .toList();
        });
        when(accountRepo.searchDiscoverable(anyString(), any(), any(Pageable.class))).thenAnswer(inv -> {
            String q = inv.<String>getArgument(0).toLowerCase(Locale.ROOT);
            UUID excludeId = inv.getArgument(1);
            Pageable pageable = inv.getArgument(2);
            return accounts.values().stream()
                    .filter(a -> a.isActive() && a.isDiscoverable())
                    .filter(a -> excludeId == null || !a.getId().equals(excludeId))
                    .filter(a -> containsIgnoreCase(a.getFullName(), q)
                            || containsIgnoreCase(a.getUsername(), q)
                            || containsIgnoreCase(a.getBio(), q)
                            || containsIgnoreCase(a.getSpecialty(), q)
                            || containsIgnoreCase(a.getRoleBadge(), q))
                    .sorted((a, b) -> b.getCreatedAt().compareTo(a.getCreatedAt()))
                    .limit(pageable.getPageSize())
                    .toList();
        });

        when(followRepo.existsByIdFollowerIdAndIdFollowingId(any(), any())).thenAnswer(inv -> {
            UUID f = inv.getArgument(0);
            UUID g = inv.getArgument(1);
            return follows.stream().anyMatch(x -> f.equals(x.getId().getFollowerId()) && g.equals(x.getId().getFollowingId()));
        });
        when(followRepo.save(any())).thenAnswer(inv -> {
            TheoDoiNguoiDung td = inv.getArgument(0);
            boolean exists = follows.stream().anyMatch(x ->
                    Objects.equals(x.getId().getFollowerId(), td.getId().getFollowerId())
                            && Objects.equals(x.getId().getFollowingId(), td.getId().getFollowingId()));
            if (!exists) follows.add(td);
            return td;
        });
        doAnswer(inv -> {
            UUID f = inv.getArgument(0);
            UUID g = inv.getArgument(1);
            follows.removeIf(x -> f.equals(x.getId().getFollowerId()) && g.equals(x.getId().getFollowingId()));
            return null;
        }).when(followRepo).deleteByIdFollowerIdAndIdFollowingId(any(), any());
        when(followRepo.countByIdFollowingId(any())).thenAnswer(inv -> {
            UUID uid = inv.getArgument(0);
            return follows.stream().filter(x -> uid.equals(x.getId().getFollowingId())).count();
        });
        when(followRepo.countByIdFollowerId(any())).thenAnswer(inv -> {
            UUID uid = inv.getArgument(0);
            return follows.stream().filter(x -> uid.equals(x.getId().getFollowerId())).count();
        });
        when(followRepo.findFollowingIds(any())).thenAnswer(inv -> {
            UUID uid = inv.getArgument(0);
            return follows.stream()
                    .filter(x -> uid.equals(x.getId().getFollowerId()))
                    .map(x -> x.getId().getFollowingId())
                    .toList();
        });
        when(followRepo.findFollowerIds(any())).thenAnswer(inv -> {
            UUID uid = inv.getArgument(0);
            return follows.stream()
                    .filter(x -> uid.equals(x.getId().getFollowingId()))
                    .map(x -> x.getId().getFollowerId())
                    .toList();
        });
        when(followRepo.findFollowingIdsOrdered(any())).thenAnswer(inv -> {
            UUID uid = inv.getArgument(0);
            return follows.stream()
                    .filter(x -> uid.equals(x.getId().getFollowerId()))
                    .map(x -> x.getId().getFollowingId())
                    .toList();
        });

        when(postRepo.findById(any())).thenAnswer(inv -> Optional.ofNullable(posts.get(inv.<UUID>getArgument(0))));
        when(postRepo.save(any())).thenAnswer(inv -> {
            BaiVietCongDong p = inv.getArgument(0);
            if (p.getId() == null) p.setId(UUID.randomUUID());
            if (p.getCreatedAt() == null) p.setCreatedAt(LocalDateTime.now());
            posts.put(p.getId(), p);
            return p;
        });
        when(postRepo.countByAuthorId(any())).thenAnswer(inv -> {
            UUID uid = inv.getArgument(0);
            return posts.values().stream()
                    .filter(p -> p.getAuthor() != null && uid.equals(p.getAuthor().getId()))
                    .count();
        });
        when(postRepo.countByAuthorIdAndPrivacy(any(), anyString())).thenAnswer(inv -> {
            UUID uid = inv.getArgument(0);
            String priv = inv.getArgument(1);
            return posts.values().stream()
                    .filter(p -> p.getAuthor() != null && uid.equals(p.getAuthor().getId()) && priv.equals(p.getPrivacy()))
                    .count();
        });

        when(commentRepo.existsById(any())).thenAnswer(inv -> comments.containsKey(inv.<UUID>getArgument(0)));
        when(commentRepo.save(any())).thenAnswer(inv -> {
            BinhLuanBaiViet c = inv.getArgument(0);
            if (c.getId() == null) c.setId(UUID.randomUUID());
            comments.put(c.getId(), c);
            return c;
        });

        when(likeRepo.existsByIdPostIdAndIdAccountId(any(), any())).thenAnswer(inv -> {
            UUID pid = inv.getArgument(0);
            UUID aid = inv.getArgument(1);
            return likes.stream().anyMatch(l -> pid.equals(l.getId().getPostId()) && aid.equals(l.getId().getAccountId()));
        });
        when(likeRepo.save(any())).thenAnswer(inv -> {
            LuotThichBaiViet l = inv.getArgument(0);
            likes.add(l);
            return l;
        });

        when(recipeRepo.findAll()).thenAnswer(inv -> new ArrayList<>(recipes.values()));
        when(recipeRepo.save(any())).thenAnswer(inv -> {
            CongThuc r = inv.getArgument(0);
            recipes.put(r.getId(), r);
            return r;
        });
        when(recipeRepo.countByAuthorId(any())).thenAnswer(inv -> {
            UUID uid = inv.getArgument(0);
            return recipes.values().stream()
                    .filter(r -> r.getAuthor() != null && uid.equals(r.getAuthor().getId()))
                    .count();
        });
        when(recipeRepo.countByAuthorIdAndPrivacy(any(), anyString())).thenAnswer(inv -> {
            UUID uid = inv.getArgument(0);
            String priv = inv.getArgument(1);
            return recipes.values().stream()
                    .filter(r -> r.getAuthor() != null && uid.equals(r.getAuthor().getId()) && priv.equals(r.getPrivacy()))
                    .count();
        });

        when(favoriteRepo.existsByAccountIdAndRecipeId(any(), any())).thenAnswer(inv -> {
            UUID aid = inv.getArgument(0);
            UUID rid = inv.getArgument(1);
            return favorites.stream().anyMatch(f -> aid.equals(f.getAccountId()) && rid.equals(f.getRecipeId()));
        });
        when(favoriteRepo.save(any())).thenAnswer(inv -> {
            YeuThichCongThuc f = inv.getArgument(0);
            favorites.add(f);
            return f;
        });
    }

    private static boolean containsIgnoreCase(String s, String q) {
        return s != null && s.toLowerCase(Locale.ROOT).contains(q);
    }

    @Test
    void seederCreatesTenDistinctDemoPersonasIdempotentlyWithoutTouchingRealOrQaAccounts() {
        seedService.seedCommunityIfNeeded();
        // Run a second time to verify strict idempotency
        seedService.seedCommunityIfNeeded();

        List<TaiKhoan> demoAccounts = accounts.values().stream().filter(TaiKhoan::isDemo).toList();
        assertEquals(10, demoAccounts.size(), "Phải có đúng 10 tài khoản mẫu");

        long chefs = demoAccounts.stream().filter(a -> "CHEF".equalsIgnoreCase(a.getCommunityRole())).count();
        long members = demoAccounts.stream().filter(a -> !"CHEF".equalsIgnoreCase(a.getCommunityRole())).count();
        assertEquals(5, chefs, "Phải có đúng 5 đầu bếp chuyên môn");
        assertEquals(5, members, "Phải có đúng 5 thành viên yêu nấu ăn");

        // Unique avatar URLs & usernames & no QA placeholders
        Set<String> avatars = new HashSet<>();
        Set<String> usernames = new HashSet<>();
        for (TaiKhoan tk : demoAccounts) {
            assertNotNull(tk.getAvatarUrl());
            assertTrue(tk.getAvatarUrl().startsWith("assets/images/avatars/"), "Avatar phải là ảnh riêng: " + tk.getAvatarUrl());
            assertTrue(avatars.add(tk.getAvatarUrl()), "Mỗi tài khoản phải có avatar riêng không trùng lặp");
            assertNotNull(tk.getUsername());
            assertTrue(usernames.add(tk.getUsername().toLowerCase(Locale.ROOT)), "Username phải duy nhất");
            assertFalse(tk.getFullName().contains("QA"), "Không được dùng tên QA kỹ thuật");
            assertNotNull(tk.getSpecialty());
            assertNotNull(tk.getRoleBadge());
            assertNotNull(tk.getCoverUrl());
            assertTrue(tk.getBio() != null && !tk.getBio().isBlank());
        }

        // Exact 26 seeded posts, zero duplicate comments/likes
        assertEquals(26, posts.size());
        assertEquals(9, comments.size());
        Set<String> postTitles = new HashSet<>();
        for (BaiVietCongDong p : posts.values()) {
            assertTrue(p.isDemo());
            assertTrue(postTitles.add(p.getTitle()), "Tiêu đề bài viết không được trùng lặp");
        }

        // Verified recipe authors are linked
        long linkedRecipes = recipes.values().stream().filter(r -> r.getAuthor() != null).count();
        assertTrue(linkedRecipes >= 7, "Các công thức chuẩn phải được gắn với đầu bếp tương ứng");

        // Real user Nguyễn Hoàng Phúc must stay intact and non-demo
        TaiKhoan preservedReal = accounts.get(realUserId);
        assertNotNull(preservedReal);
        assertFalse(preservedReal.isDemo());
        assertTrue(preservedReal.isActive());
        assertEquals("Nguyễn Hoàng Phúc", preservedReal.getFullName());
    }

    @Test
    void followerCountsReflectRealDatabaseEdgesAndFilterSearchWorksCorrectly() {
        seedService.seedCommunityIfNeeded();

        // Check real follower counts computed from followRepo (Members: 3-4, Chefs: 5-7)
        List<UUID> chefIds = List.of(
                CommunitySeedService.CHEF_MINH_ANH,
                CommunitySeedService.CHEF_HOANG_NAM,
                CommunitySeedService.CHEF_THU_HA,
                CommunitySeedService.CHEF_QUOC_BAO,
                CommunitySeedService.CHEF_NGOC_LINH
        );
        for (UUID chefId : chefIds) {
            Map<String, Object> dto = profileService.getUserProfile(chefId, realUserId);
            long count = ((Number) dto.get("followersCount")).longValue();
            assertTrue(count >= 5 && count <= 7, "Chef phải có 5-7 người theo dõi thật, hiện tại: " + count);
            assertEquals("CHEF", dto.get("communityRole"));
            assertEquals(true, dto.get("isDemo"));
            assertFalse(dto.containsKey("email"), "Không lộ email khi người khác xem");
        }

        List<UUID> memberIds = List.of(
                CommunitySeedService.MEMBER_KHANH_VY,
                CommunitySeedService.MEMBER_DUC_MINH,
                CommunitySeedService.MEMBER_THAO_NHI,
                CommunitySeedService.MEMBER_GIA_HAN,
                CommunitySeedService.MEMBER_THANH_DAT
        );
        for (UUID memberId : memberIds) {
            Map<String, Object> dto = profileService.getUserProfile(memberId, realUserId);
            long count = ((Number) dto.get("followersCount")).longValue();
            assertTrue(count >= 3 && count <= 4, "Thành viên thường phải có 3-4 người theo dõi thật, hiện tại: " + count);
        }

        // Discovery MUST exclude QA inactive accounts
        List<Map<String, Object>> allNew = profileService.getNewestUsers(realUserId, 30, "all");
        assertTrue(allNew.stream().noneMatch(u -> hiddenQaUserId.toString().equals(u.get("id"))));
        assertTrue(allNew.stream().noneMatch(u -> String.valueOf(u.get("fullName")).contains("QA SmartCook")));

        // Filter chips work accurately
        List<Map<String, Object>> onlyChefs = profileService.getNewestUsers(realUserId, 30, "chef");
        assertEquals(5, onlyChefs.size());

        List<Map<String, Object>> onlyVeg = profileService.getNewestUsers(realUserId, 30, "vegetarian");
        assertEquals(1, onlyVeg.size());
        assertEquals("Võ Ngọc Linh", onlyVeg.get(0).get("fullName"));

        List<Map<String, Object>> onlyBeginner = profileService.getNewestUsers(realUserId, 30, "beginner");
        assertEquals(1, onlyBeginner.size());
        assertEquals("Phạm Thảo Nhi", onlyBeginner.get(0).get("fullName"));

        List<Map<String, Object>> searchBakery = profileService.searchUsers(realUserId, "bánh", 25, "bakery");
        assertEquals(2, searchBakery.size());

        // Real follow / unfollow updates counts dynamically
        long before = ((Number) profileService.getUserProfile(CommunitySeedService.CHEF_MINH_ANH, realUserId)
                .get("followersCount")).longValue();
        Map<String, Object> followRes = profileService.followUser(realUserId, CommunitySeedService.CHEF_MINH_ANH);
        assertEquals(before + 1, ((Number) followRes.get("followersCount")).longValue());
        assertEquals(true, followRes.get("isFollowing"));

        Map<String, Object> unfollowRes = profileService.unfollowUser(realUserId, CommunitySeedService.CHEF_MINH_ANH);
        assertEquals(before, ((Number) unfollowRes.get("followersCount")).longValue());
        assertEquals(false, unfollowRes.get("isFollowing"));
    }
}
