package vn.smartcook;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import jakarta.servlet.FilterChain;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import vn.smartcook.auth.*;
import vn.smartcook.community.*;
import vn.smartcook.engagement.EngagementService;
import vn.smartcook.nutrition.*;
import vn.smartcook.nutrition.NutritionWorkflowDtos.IngredientLookupInput;
import vn.smartcook.profile.TheoDoiRepository;
import vn.smartcook.story.*;

class PerformanceOptimizationTest {

    private static ThucPhamDinhDuong sampleFood(String name, String norm, String state, double kcal) {
        ThucPhamDinhDuong f = new ThucPhamDinhDuong();
        f.setId(UUID.randomUUID());
        f.setNameVi(name);
        f.setNormalizedName(norm);
        f.setCookingState(state);
        f.setFoodGroup("Thịt cá");
        f.setDefaultUnit("g");
        f.setServingWeightGrams(BigDecimal.valueOf(100));
        f.setCaloriesPer100g(BigDecimal.valueOf(kcal));
        f.setProteinPer100g(BigDecimal.valueOf(20));
        f.setCarbPer100g(BigDecimal.ZERO);
        f.setFatPer100g(BigDecimal.valueOf(5));
        f.setFiberPer100g(BigDecimal.ZERO);
        f.setSugarPer100g(BigDecimal.ZERO);
        f.setSodiumMgPer100g(BigDecimal.valueOf(60));
        f.setSearchKeywords(norm);
        return f;
    }

    @Test
    void nutritionFoodServiceCachesCatalogAcrossRepeatedBatchEvaluations() {
        ThucPhamDinhDuongRepository repo = mock(ThucPhamDinhDuongRepository.class);
        List<ThucPhamDinhDuong> db = List.of(
                sampleFood("Thịt bò nạc", "thit bo", "song", 143),
                sampleFood("Ức gà tươi", "uc ga", "song", 120),
                sampleFood("Cà rốt", "ca rot", "song", 41)
        );
        when(repo.findAllByOrderByNameViAsc()).thenReturn(db);

        NutritionFoodService service = new NutritionFoodService(repo);
        List<IngredientLookupInput> batch = List.of(
                new IngredientLookupInput("Thịt bò", 150.0, "g", 150.0, "song", null),
                new IngredientLookupInput("Ức gà", 200.0, "g", 200.0, "song", null),
                new IngredientLookupInput("Cà rốt", 100.0, "g", 100.0, "song", null)
        );

        for (int round = 0; round < 10; round++) {
            var res = service.evaluateBatch(batch);
            assertEquals(3, res.size());
            assertTrue(res.get(0).hasNutritionData());
        }

        // Nhờ cache trong RAM, 30 lần đánh giá nguyên liệu chỉ truy vấn DB đúng 1 lần
        verify(repo, times(1)).findAllByOrderByNameViAsc();
        verify(repo, never()).findAll();
    }

    @Test
    void tokenAuthFilterCachesValidSessionAndEvictsImmediatelyOnLogout() throws Exception {
        PhienDangNhapRepository sessionRepo = mock(PhienDangNhapRepository.class);
        TaiKhoanRepository accountRepo = mock(TaiKhoanRepository.class);
        OtpService otpService = mock(OtpService.class);

        UUID accountId = UUID.randomUUID();
        String rawToken = "perf-test-token-123";
        String tokenHash = AuthService.sha256(rawToken);
        PhienDangNhap session = new PhienDangNhap(tokenHash, accountId, LocalDateTime.now().plusHours(2));
        TaiKhoan acc = new TaiKhoan();
        acc.setId(accountId);
        acc.setFullName("Nguyễn Văn Test");
        acc.setActive(true);

        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(tokenHash), any()))
                .thenReturn(Optional.of(session));
        when(sessionRepo.findById(tokenHash)).thenReturn(Optional.of(session));
        when(accountRepo.findById(accountId)).thenReturn(Optional.of(acc));

        TokenAuthFilter filter = new TokenAuthFilter(sessionRepo);
        filter.setAccountRepository(accountRepo);

        AuthService authService = new AuthService(accountRepo, sessionRepo, otpService);
        authService.setTokenAuthFilter(filter);

        FilterChain chain = mock(FilterChain.class);
        for (int i = 0; i < 5; i++) {
            MockHttpServletRequest req = new MockHttpServletRequest("GET", "/api/profile");
            req.addHeader("Authorization", "Bearer " + rawToken);
            MockHttpServletResponse res = new MockHttpServletResponse();
            filter.doFilter(req, res, chain);
            assertEquals(accountId, req.getAttribute("accountId"));
        }

        // 5 request liên tiếp chỉ tốn đúng 1 lần tra DB session + account
        verify(sessionRepo, times(1)).findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(tokenHash), any());
        verify(accountRepo, times(1)).findById(accountId);

        // Logout phải xóa cache ngay lập tức -> request kế tiếp bị 401 ngay
        authService.logout("Bearer " + rawToken);
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(tokenHash), any()))
                .thenReturn(Optional.empty());

        MockHttpServletRequest afterLogoutReq = new MockHttpServletRequest("GET", "/api/profile");
        afterLogoutReq.addHeader("Authorization", "Bearer " + rawToken);
        MockHttpServletResponse afterLogoutRes = new MockHttpServletResponse();
        filter.doFilter(afterLogoutReq, afterLogoutRes, chain);
        assertEquals(401, afterLogoutRes.getStatus());
    }

    @Test
    void communityAndStoryControllersUseBatchQueriesInsteadOfPerRowNPlusOne() {
        UUID viewerId = UUID.randomUUID();
        TaiKhoan author = new TaiKhoan();
        author.setId(UUID.randomUUID());
        author.setFullName("Đầu bếp Minh Anh");

        List<BaiVietCongDong> posts = new ArrayList<>();
        for (int i = 0; i < 5; i++) {
            BaiVietCongDong p = new BaiVietCongDong();
            p.setId(UUID.randomUUID());
            p.setAuthor(author);
            p.setContent("Món ngon số " + i);
            p.setPrivacy("public");
            p.setLikes(10 + i);
            p.setCreatedAt(LocalDateTime.now().minusMinutes(i));
            posts.add(p);
        }

        BaiVietRepository postRepo = mock(BaiVietRepository.class);
        BinhLuanRepository commentRepo = mock(BinhLuanRepository.class);
        LuotThichRepository likeRepo = mock(LuotThichRepository.class);
        LuuBaiVietRepository bookmarkRepo = mock(LuuBaiVietRepository.class);
        TaiKhoanRepository accountRepo = mock(TaiKhoanRepository.class);
        TheoDoiRepository followRepo = mock(TheoDoiRepository.class);
        EngagementService engagementService = mock(EngagementService.class);

        when(postRepo.count()).thenReturn(5L);
        when(postRepo.findAllByOrderByCreatedAtDescIdDesc()).thenReturn(posts);
        when(followRepo.findFollowingIds(viewerId)).thenReturn(List.of());
        when(engagementService.blockedWith(viewerId)).thenReturn(Set.of());
        when(engagementService.hiddenPostIds(viewerId)).thenReturn(Set.of());
        when(engagementService.voteCountsByPostIds(any())).thenReturn(Map.of());
        when(engagementService.votedPostIds(eq(viewerId), any())).thenReturn(Set.of());
        when(likeRepo.findByIdPostIdIn(any())).thenReturn(List.of());
        when(bookmarkRepo.findBookmarkedPostIds(eq(viewerId), any())).thenReturn(List.of());

        CommunityController cc = new CommunityController(postRepo, commentRepo, likeRepo, bookmarkRepo, accountRepo, followRepo);
        cc.setEngagementService(engagementService);

        MockHttpServletRequest req = new MockHttpServletRequest("GET", "/api/community/posts");
        req.setAttribute("accountId", viewerId);
        Map<String, Object> resp = cc.listPosts(0, 10, null, null, "all", "trending", "", false, req);

        @SuppressWarnings("unchecked")
        List<Map<String, Object>> dtoPosts = (List<Map<String, Object>>) resp.get("posts");
        assertEquals(5, dtoPosts.size());

        verify(likeRepo, times(1)).findByIdPostIdIn(any());
        verify(likeRepo, never()).findByIdPostId(any());
        verify(bookmarkRepo, times(1)).findBookmarkedPostIds(eq(viewerId), any());
        verify(engagementService, never()).voteCount(any());

        // Story batch check
        TinKhoanhKhacRepository storyRepo = mock(TinKhoanhKhacRepository.class);
        LuotXemTinRepository viewRepo = mock(LuotXemTinRepository.class);
        List<TinKhoanhKhac> stories = new ArrayList<>();
        for (int i = 0; i < 4; i++) {
            TinKhoanhKhac st = new TinKhoanhKhac();
            st.setId(UUID.randomUUID());
            st.setAuthor(author);
            st.setContent("Story " + i);
            st.setPrivacy("public");
            st.setCreatedAt(LocalDateTime.now().minusMinutes(i));
            st.setExpiresAt(LocalDateTime.now().plusHours(20));
            stories.add(st);
        }
        when(storyRepo.findActiveStoriesVisibleTo(any(), eq(viewerId))).thenReturn(stories);
        when(viewRepo.findViewedStoryIdsByViewer(eq(viewerId), any())).thenReturn(List.of(stories.get(0).getId()));

        StoryController sc = new StoryController(storyRepo, viewRepo, accountRepo);
        sc.listActiveStories(req);

        verify(viewRepo, times(1)).findViewedStoryIdsByViewer(eq(viewerId), any());
        verify(viewRepo, never()).existsByIdStoryIdAndIdViewerId(any(), any());
    }
}
