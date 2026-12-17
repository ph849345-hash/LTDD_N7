package vn.smartcook.community;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import org.springframework.http.MediaType;
import java.time.LocalDateTime;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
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
class CommunityControllerBookmarkTest {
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
    void authenticatedUserCanToggleAndListBookmarkedPosts() throws Exception {
        UUID uid = UUID.randomUUID();
        UUID otherUid = UUID.randomUUID();
        String token = "user-bookmark-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        TaiKhoan otherAuthor = new TaiKhoan();
        otherAuthor.setId(otherUid);
        otherAuthor.setFullName("Bếp Nhà Linh");

        UUID publicPostId = UUID.randomUUID();
        BaiVietCongDong publicPost = new BaiVietCongDong();
        publicPost.setId(publicPostId);
        publicPost.setAuthor(otherAuthor);
        publicPost.setDishName("Phở bò tái lăn");
        publicPost.setContent("Nước dùng hầm xương 8 tiếng cực ngọt.");
        publicPost.setPrivacy("public");
        publicPost.onCreate();

        UUID privatePostId = UUID.randomUUID();
        BaiVietCongDong hiddenPrivatePost = new BaiVietCongDong();
        hiddenPrivatePost.setId(privatePostId);
        hiddenPrivatePost.setAuthor(otherAuthor);
        hiddenPrivatePost.setContent("Bí mật riêng tư");
        hiddenPrivatePost.setPrivacy("private");
        hiddenPrivatePost.onCreate();

        when(postRepo.findById(publicPostId)).thenReturn(Optional.of(publicPost));
        when(bookmarkRepo.existsByIdPostIdAndIdAccountId(publicPostId, uid))
                .thenReturn(false)
                .thenReturn(true);

        mockMvc.perform(post("/api/community/posts/{id}/bookmark", publicPostId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.bookmarked").value(true));
        verify(bookmarkRepo).save(any(LuuBaiViet.class));

        when(bookmarkRepo.findByIdAccountIdOrderByCreatedAtDesc(uid)).thenReturn(List.of(
                new LuuBaiViet(publicPostId, uid),
                new LuuBaiViet(privatePostId, uid)
        ));
        when(postRepo.findAllById(anyList())).thenReturn(List.of(publicPost, hiddenPrivatePost));
        when(followRepo.findFollowingIds(uid)).thenReturn(Collections.emptyList());

        mockMvc.perform(get("/api/community/bookmarks")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.posts.length()").value(1))
                .andExpect(jsonPath("$.posts[0].dishName").value("Phở bò tái lăn"))
                .andExpect(jsonPath("$.posts[0].bookmarked").value(true));

        mockMvc.perform(get("/api/community/bookmarks"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void ownerAndVisitorCanReplyToCommentsAndReceiveReplyMetadata() throws Exception {
        UUID ownerId = UUID.randomUUID();
        UUID visitorId = UUID.randomUUID();
        String ownerTok = "owner-tok";
        String visitorTok = "visitor-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(ownerTok)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(ownerTok), ownerId, LocalDateTime.now().plusHours(2))));
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(visitorTok)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(visitorTok), visitorId, LocalDateTime.now().plusHours(2))));

        TaiKhoan owner = new TaiKhoan();
        owner.setId(ownerId);
        owner.setFullName("Nguyen Ngoc Yen");
        TaiKhoan visitor = new TaiKhoan();
        visitor.setId(visitorId);
        visitor.setFullName("Nguyen Thao Hien");
        when(accountRepo.findById(ownerId)).thenReturn(Optional.of(owner));
        when(accountRepo.findById(visitorId)).thenReturn(Optional.of(visitor));

        UUID postId = UUID.randomUUID();
        BaiVietCongDong post = new BaiVietCongDong();
        post.setId(postId);
        post.setAuthor(owner);
        post.setContent("Bún gà trộn thanh mát");
        post.setPrivacy("public");
        post.onCreate();
        when(postRepo.findById(postId)).thenReturn(Optional.of(post));

        UUID rootCommentId = UUID.randomUUID();
        BinhLuanBaiViet rootComment = new BinhLuanBaiViet();
        rootComment.setId(rootCommentId);
        rootComment.setPost(post);
        rootComment.setAuthor(visitor);
        rootComment.setContent("Nhìn ngon quá bạn ơi!");
        rootComment.onCreate();

        when(commentRepo.findById(rootCommentId)).thenReturn(Optional.of(rootComment));
        when(commentRepo.save(any(BinhLuanBaiViet.class))).thenAnswer(inv -> {
            BinhLuanBaiViet c = inv.getArgument(0);
            if (c.getId() == null) c.setId(UUID.randomUUID());
            c.onCreate();
            return c;
        });

        // Owner replies to visitor's comment
        mockMvc.perform(post("/api/community/posts/{id}/comments", postId)
                        .header("Authorization", "Bearer " + ownerTok)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"Cảm ơn bạn nhiều nha!\",\"parentId\":\"" + rootCommentId + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.comment.parentId").value(rootCommentId.toString()))
                .andExpect(jsonPath("$.comment.replyToAuthor").value("Nguyen Thao Hien"))
                .andExpect(jsonPath("$.comment.isPostAuthor").value(true));

        // Visitor can also reply normally to the same comment
        mockMvc.perform(post("/api/community/posts/{id}/comments", postId)
                        .header("Authorization", "Bearer " + visitorTok)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"Mình cũng vừa làm thử nè!\",\"parentId\":\"" + rootCommentId + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.comment.parentId").value(rootCommentId.toString()))
                .andExpect(jsonPath("$.comment.replyToAuthor").value("Nguyen Thao Hien"))
                .andExpect(jsonPath("$.comment.isPostAuthor").value(false));
    }

    @Test
    void userCanSetAndSwitchFacebookReactionsOnPost() throws Exception {
        UUID uid = UUID.randomUUID();
        String token = "react-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        TaiKhoan author = new TaiKhoan();
        author.setId(UUID.randomUUID());
        author.setFullName("Đầu bếp SmartCook");

        UUID postId = UUID.randomUUID();
        BaiVietCongDong post = new BaiVietCongDong();
        post.setId(postId);
        post.setAuthor(author);
        post.setContent("Món ngon cuối tuần");
        post.setPrivacy("public");
        post.setLikes(0);
        post.onCreate();
        when(postRepo.findById(postId)).thenReturn(Optional.of(post));

        LuotThichBaiViet hahaReaction = new LuotThichBaiViet(postId, uid, "haha");
        when(likeRepo.findByIdPostIdAndIdAccountId(postId, uid))
                .thenReturn(Optional.empty())
                .thenReturn(Optional.of(hahaReaction))
                .thenReturn(Optional.of(hahaReaction));
        when(likeRepo.findByIdPostId(postId))
                .thenReturn(List.of(hahaReaction));

        mockMvc.perform(post("/api/community/posts/{id}/like", postId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reaction\":\"haha\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(true))
                .andExpect(jsonPath("$.likes").value(1))
                .andExpect(jsonPath("$.myReaction").value("haha"));

        mockMvc.perform(post("/api/community/posts/{id}/like", postId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reaction\":\"wow\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(true))
                .andExpect(jsonPath("$.likes").value(1))
                .andExpect(jsonPath("$.myReaction").value("wow"));
    }
}
