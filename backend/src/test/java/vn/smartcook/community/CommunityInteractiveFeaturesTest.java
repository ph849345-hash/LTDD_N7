package vn.smartcook.community;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import java.time.LocalDateTime;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import vn.smartcook.auth.AuthService;
import vn.smartcook.auth.PhienDangNhap;
import vn.smartcook.auth.PhienDangNhapRepository;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.config.CorsConfig;
import vn.smartcook.profile.TheoDoiRepository;

@WebMvcTest(CommunityController.class)
@Import(CorsConfig.class)
class CommunityInteractiveFeaturesTest {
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

    @Test
    void doubleTapSetOnlyIsIdempotentAndSwitchesFromLikeToLoveWithoutChangingTotal() throws Exception {
        UUID uid = UUID.randomUUID();
        UUID postId = UUID.randomUUID();
        String token = "reaction-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        TaiKhoan author = new TaiKhoan();
        author.setId(uid);
        author.setFullName("Nguyễn Minh Anh");

        BaiVietCongDong post = new BaiVietCongDong();
        post.setId(postId);
        post.setAuthor(author);
        post.setTitle("Bún chả Hà Nội");
        post.setContent("Thịt nướng than hoa thơm nức.");
        post.setPrivacy("public");
        post.setLikes(0);
        post.onCreate();

        when(postRepo.findById(postId)).thenReturn(Optional.of(post));

        // 1. Lần đầu nháy đúp (chưa thả) -> đặt 'love', tăng likes lên 1
        when(likeRepo.findByIdPostIdAndIdAccountId(postId, uid)).thenReturn(Optional.empty());
        when(likeRepo.findByIdPostId(postId)).thenReturn(List.of(new LuotThichBaiViet(postId, uid, "love")));

        mockMvc.perform(post("/api/community/posts/{id}/like", postId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reaction\":\"love\",\"setOnly\":true}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(true))
                .andExpect(jsonPath("$.myReaction").value("love"))
                .andExpect(jsonPath("$.likes").value(1));

        // 2. Nháy đúp thêm lần nữa khi đã là 'love' -> idempotent, KHÔNG gỡ tim hay giảm likes
        LuotThichBaiViet existingLove = new LuotThichBaiViet(postId, uid, "love");
        when(likeRepo.findByIdPostIdAndIdAccountId(postId, uid)).thenReturn(Optional.of(existingLove));

        mockMvc.perform(post("/api/community/posts/{id}/like", postId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reaction\":\"love\",\"setOnly\":true}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(true))
                .andExpect(jsonPath("$.myReaction").value("love"))
                .andExpect(jsonPath("$.likes").value(1));
        verify(likeRepo, never()).delete(any());

        // 3. Nếu đang thả 'like', nháy đúp -> đổi sang 'love', tổng likes giữ nguyên 1
        LuotThichBaiViet existingLike = new LuotThichBaiViet(postId, uid, "like");
        when(likeRepo.findByIdPostIdAndIdAccountId(postId, uid)).thenReturn(Optional.of(existingLike));
        mockMvc.perform(post("/api/community/posts/{id}/like", postId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reaction\":\"love\",\"setOnly\":true}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(true))
                .andExpect(jsonPath("$.myReaction").value("love"))
                .andExpect(jsonPath("$.likes").value(1));
    }

    @Test
    void commentsSupportImageOnlyAndTextWithImagesAndRejectInvalidPayloads() throws Exception {
        UUID uid = UUID.randomUUID();
        UUID postId = UUID.randomUUID();
        String token = "comment-img-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        TaiKhoan user = new TaiKhoan();
        user.setId(uid);
        user.setFullName("Trần Hoàng Nam");

        BaiVietCongDong post = new BaiVietCongDong();
        post.setId(postId);
        post.setAuthor(user);
        post.setTitle("Cá kho tộ");
        post.setContent("Nước màu chuẩn vị miền Tây.");
        post.setPrivacy("public");
        post.onCreate();

        when(accountRepo.findById(uid)).thenReturn(Optional.of(user));
        when(postRepo.findById(postId)).thenReturn(Optional.of(post));
        when(commentRepo.save(any(BinhLuanBaiViet.class))).thenAnswer(inv -> {
            BinhLuanBaiViet saved = inv.getArgument(0);
            if (saved.getId() == null) saved.setId(UUID.randomUUID());
            if (saved.getCreatedAt() == null) {
                ReflectionTestUtils.setField(saved, "createdAt", LocalDateTime.now());
            }
            return saved;
        });

        // 1. Chỉ gửi ảnh không kèm chữ
        mockMvc.perform(post("/api/community/posts/{id}/comments", postId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"\",\"imageUrls\":[\"/api/community/media/comment-1.jpg\"]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.comment.content").value(""))
                .andExpect(jsonPath("$.comment.imageUrl").value("/api/community/media/comment-1.jpg"))
                .andExpect(jsonPath("$.comment.imageUrls[0]").value("/api/community/media/comment-1.jpg"));

        // 2. Gửi chữ + nhiều ảnh
        mockMvc.perform(post("/api/community/posts/{id}/comments", postId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"Quá hấp dẫn luôn!\",\"imageUrls\":[\"/api/community/media/a.jpg\",\"/api/community/media/b.png\"]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.comment.content").value("Quá hấp dẫn luôn!"))
                .andExpect(jsonPath("$.comment.imageUrls.length()").value(2))
                .andExpect(jsonPath("$.comment.imageUrls[1]").value("/api/community/media/b.png"));

        // 3. Từ chối rỗng cả chữ lẫn ảnh
        mockMvc.perform(post("/api/community/posts/{id}/comments", postId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"   \"}"))
                .andExpect(status().isBadRequest());

        // 4. Từ chối Base64 data: URI để không phình database
        mockMvc.perform(post("/api/community/posts/{id}/comments", postId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"Thử Base64\",\"imageUrls\":[\"data:image/png;base64,iVBORw0KGgo=\"]}"))
                .andExpect(status().isBadRequest());

        // 5. Từ chối path traversal
        mockMvc.perform(post("/api/community/posts/{id}/comments", postId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"\",\"imageUrl\":\"../etc/passwd\"}"))
                .andExpect(status().isBadRequest());

        // 6. Kiểm tra GET comments trả đúng imageUrl & imageUrls sau khi tải lại
        BinhLuanBaiViet stored = new BinhLuanBaiViet();
        stored.setId(UUID.randomUUID());
        stored.setPost(post);
        stored.setAuthor(user);
        stored.setContent("Thành phẩm nhà mình");
        stored.setImageUrl("/api/community/media/a.jpg|/api/community/media/b.png");
        ReflectionTestUtils.setField(stored, "createdAt", LocalDateTime.now());
        when(commentRepo.findByPostIdOrderByCreatedAtAsc(postId)).thenReturn(List.of(stored));

        mockMvc.perform(get("/api/community/posts/{id}/comments", postId))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.comments[0].imageUrl").value("/api/community/media/a.jpg"))
                .andExpect(jsonPath("$.comments[0].imageUrls.length()").value(2));
    }
}
