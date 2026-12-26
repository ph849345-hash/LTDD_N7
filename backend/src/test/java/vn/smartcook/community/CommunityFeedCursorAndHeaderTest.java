package vn.smartcook.community;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import java.time.LocalDateTime;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import vn.smartcook.auth.PhienDangNhapRepository;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.config.CorsConfig;
import vn.smartcook.profile.TheoDoiRepository;

@WebMvcTest(CommunityController.class)
@Import(CorsConfig.class)
class CommunityFeedCursorAndHeaderTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private BaiVietRepository postRepo;

    @MockitoBean
    private BinhLuanRepository commentRepo;

    @MockitoBean
    private LuotThichRepository likeRepo;

    @MockitoBean
    private LuuBaiVietRepository bookmarkRepo;

    @MockitoBean
    private TaiKhoanRepository accountRepo;

    @MockitoBean
    private TheoDoiRepository followRepo;

    @MockitoBean
    private PhienDangNhapRepository sessionRepo;

    private static BaiVietCongDong makePost(UUID id, TaiKhoan author, String title, LocalDateTime createdAt) {
        BaiVietCongDong p = new BaiVietCongDong();
        p.setId(id);
        p.setAuthor(author);
        p.setTitle(title);
        p.setContent("Nội dung " + title);
        p.setPrivacy("public");
        p.setCreatedAt(createdAt);
        p.setPostType("post");
        return p;
    }

    @Test
    void feedSupportsCursorPaginationTieBreakerAndPullToRefreshAfterCursor() throws Exception {
        TaiKhoan longNameAuthor = new TaiKhoan();
        longNameAuthor.setId(UUID.fromString("10000000-0000-4000-a000-000000000010"));
        longNameAuthor.setFullName("Nguyễn Đặng Thành Đạt");
        longNameAuthor.setSpecialty("Bữa ăn gia đình");
        longNameAuthor.setRoleBadge("Đầu bếp tại gia");
        longNameAuthor.setCommunityRole("CHEF");
        longNameAuthor.setDemo(true);

        LocalDateTime sameTime = LocalDateTime.of(2026, 12, 25, 20, 0, 0);
        UUID p1Id = UUID.fromString("00000000-0000-4000-8000-000000000003");
        UUID p2Id = UUID.fromString("00000000-0000-4000-8000-000000000002");
        UUID p3Id = UUID.fromString("00000000-0000-4000-8000-000000000001");
        UUID newTopId = UUID.fromString("00000000-0000-4000-8000-000000000099");

        BaiVietCongDong p1 = makePost(p1Id, longNameAuthor, "Bài 1", sameTime);
        BaiVietCongDong p2 = makePost(p2Id, longNameAuthor, "Bài 2", sameTime);
        BaiVietCongDong p3 = makePost(p3Id, longNameAuthor, "Bài 3", sameTime.minusMinutes(5));
        BaiVietCongDong newTop = makePost(newTopId, longNameAuthor, "Bài mới vừa đăng", sameTime.plusMinutes(2));

        when(postRepo.count()).thenReturn(3L);
        when(postRepo.findByPrivacyOrderByCreatedAtDescIdDesc(eq("public"), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(p1, p2), org.springframework.data.domain.PageRequest.of(0, 2), 3));
        when(postRepo.findPublicBeforeCursor(eq("public"), eq(sameTime), eq(p2Id), any(Pageable.class)))
                .thenReturn(List.of(p3));
        when(postRepo.findPublicAfterCursor(eq("public"), eq(sameTime), eq(p1Id), any(Pageable.class)))
                .thenReturn(List.of(newTop));

        // 1. Initial load returns headCursor, nextCursor and preserves full Vietnamese author name
        mockMvc.perform(get("/api/community/posts").param("page", "0").param("size", "2"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.posts.length()").value(2))
                .andExpect(jsonPath("$.posts[0].author").value("Nguyễn Đặng Thành Đạt"))
                .andExpect(jsonPath("$.hasMore").value(true))
                .andExpect(jsonPath("$.headCursor").value(sameTime + "|" + p1Id))
                .andExpect(jsonPath("$.nextCursor").value(sameTime + "|" + p2Id));

        // 2. Infinite Scroll with beforeCursor returns strictly older post without duplicating page 0
        mockMvc.perform(get("/api/community/posts")
                        .param("size", "2")
                        .param("beforeCursor", sameTime + "|" + p2Id))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.posts.length()").value(1))
                .andExpect(jsonPath("$.posts[0].id").value(p3Id.toString()))
                .andExpect(jsonPath("$.hasMore").value(false))
                .andExpect(jsonPath("$.nextCursor").doesNotExist());

        // 3. Pull-to-Refresh with afterCursor returns strictly newer posts
        mockMvc.perform(get("/api/community/posts")
                        .param("size", "10")
                        .param("afterCursor", sameTime + "|" + p1Id))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.posts.length()").value(1))
                .andExpect(jsonPath("$.posts[0].id").value(newTopId.toString()))
                .andExpect(jsonPath("$.newCount").value(1));

        // 4. Malformed cursor falls back safely without 500
        mockMvc.perform(get("/api/community/posts")
                        .param("page", "0")
                        .param("size", "2")
                        .param("beforeCursor", "bad-cursor-string"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.posts.length()").value(2));
    }
}
