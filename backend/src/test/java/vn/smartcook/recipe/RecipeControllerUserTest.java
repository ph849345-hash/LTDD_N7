package vn.smartcook.recipe;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import vn.smartcook.auth.PhienDangNhap;
import vn.smartcook.auth.PhienDangNhapRepository;
import vn.smartcook.auth.AuthService;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.config.CorsConfig;
import vn.smartcook.personalization.SoThichAnUongRepository;
import vn.smartcook.personalization.ThanhVienGiaDinhRepository;

@WebMvcTest(RecipeController.class)
@Import(CorsConfig.class)
class RecipeControllerUserTest {
    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @MockitoBean
    private CongThucRepository recipeRepo;

    @MockitoBean
    private YeuThichRepository favoriteRepo;

    @MockitoBean
    private TaiKhoanRepository accountRepo;

    @MockitoBean
    private DanhGiaCongThucRepository reviewRepo;

    @MockitoBean
    private BoSuuTapCongThucRepository collectionRepo;

    @MockitoBean
    private BoSuuTapMonAnRepository collectionItemRepo;

    @MockitoBean
    private GeminiVisionService geminiVisionService;

    @MockitoBean
    private RecipeImageService recipeImageService;

    @MockitoBean
    private SoThichAnUongRepository prefRepo;

    @MockitoBean
    private ThanhVienGiaDinhRepository memberRepo;

    @MockitoBean
    private PhienDangNhapRepository sessionRepo;

    @Test
    void authenticatedUserCanPublishRecipeAndViewOwnRecipes() throws Exception {
        UUID uid = UUID.randomUUID();
        String token = "user-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        TaiKhoan author = new TaiKhoan();
        author.setId(uid);
        author.setFullName("Nguyễn Thảo Hiền");
        author.setActive(true);
        when(accountRepo.findById(uid)).thenReturn(Optional.of(author));

        when(recipeRepo.save(any(CongThuc.class))).thenAnswer(inv -> {
            CongThuc c = inv.getArgument(0);
            if (c.getId() == null) c.setId(UUID.randomUUID());
            return c;
        });

        mockMvc.perform(post("/api/recipes")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "Canh chua cá lóc",
                                "category", "Bữa trưa",
                                "minutes", 30,
                                "difficulty", "Trung bình",
                                "cost", 75000,
                                "servings", 3,
                                "privacy", "public",
                                "ingredients", List.of(Map.of("name", "Cá lóc", "amount", 400, "unit", "g")),
                                "steps", List.of("Sơ chế cá", "Nấu canh với me")
                        ))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.recipe.name").value("Canh chua cá lóc"))
                .andExpect(jsonPath("$.recipe.authorId").value(uid.toString()))
                .andExpect(jsonPath("$.recipe.isOwner").value(true));
    }

    @Test
    void visitorCannotFetchAnotherUsersPrivateRecipes() throws Exception {
        UUID ownerId = UUID.randomUUID();
        UUID strangerId = UUID.randomUUID();
        String strangerTok = "stranger-tok";

        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(strangerTok)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(strangerTok), strangerId, LocalDateTime.now().plusHours(2))));

        mockMvc.perform(get("/api/recipes/user/" + ownerId + "?privacy=private")
                        .header("Authorization", "Bearer " + strangerTok))
                .andExpect(status().isForbidden());

        CongThuc pub = new CongThuc();
        pub.setId(UUID.randomUUID());
        pub.setName("Trứng chiên");
        pub.setCategory("Bữa sáng");
        pub.setDifficulty("Dễ");
        pub.setMinutes(10);
        pub.setCost(15000);
        pub.setServings(1);
        pub.setDescription("Nhanh gọn");
        pub.setPrivacy("public");
        NguyenLieuCongThuc nl = new NguyenLieuCongThuc();
        nl.setName("Trứng gà");
        nl.setAmount(BigDecimal.valueOf(2));
        nl.setUnit("quả");
        pub.setIngredients(List.of(nl));
        BuocNau b = new BuocNau();
        b.setStepNumber(1);
        b.setContent("Đánh trứng và chiên");
        pub.setSteps(List.of(b));

        when(recipeRepo.findByAuthorIdAndPrivacyOrderByCreatedAtDesc(ownerId, "public")).thenReturn(List.of(pub));

        mockMvc.perform(get("/api/recipes/user/" + ownerId)
                        .header("Authorization", "Bearer " + strangerTok))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.recipes[0].name").value("Trứng chiên"))
                .andExpect(jsonPath("$.total").value(1));
    }

    @Test
    void corsPreflightOptionsIsNotBlockedByTokenAuthFilter() throws Exception {
        mockMvc.perform(options("/api/recipes")
                        .header("Origin", "http://localhost:5500")
                        .header("Access-Control-Request-Method", "POST")
                        .header("Access-Control-Request-Headers", "authorization,content-type"))
                .andExpect(status().isOk())
                .andExpect(header().string("Access-Control-Allow-Origin", "http://localhost:5500"));
    }

    @Test
    void listRecipesSupportsCombinedFiltersByCategoryIngredientAndDifficulty() throws Exception {
        CongThuc r1 = new CongThuc();
        r1.setId(UUID.randomUUID());
        r1.setName("Cá hồi sốt mật ong");
        r1.setCategory("Bữa tối");
        r1.setDifficulty("Dễ");
        r1.setMinutes(25);
        r1.setPrepMinutes(8);
        r1.setCost(68000);
        r1.setServings(2);
        r1.setDescription("Ngon bổ");
        NguyenLieuCongThuc nl1 = new NguyenLieuCongThuc();
        nl1.setName("Cá hồi fillet");
        nl1.setAmount(BigDecimal.valueOf(300));
        nl1.setUnit("g");
        r1.setIngredients(List.of(nl1));

        CongThuc r2 = new CongThuc();
        r2.setId(UUID.randomUUID());
        r2.setName("Phở bò đặc biệt");
        r2.setCategory("Bữa sáng");
        r2.setDifficulty("Khó");
        r2.setMinutes(60);
        r2.setPrepMinutes(20);
        r2.setCost(95000);
        r2.setServings(4);
        r2.setDescription("Đậm đà");
        NguyenLieuCongThuc nl2 = new NguyenLieuCongThuc();
        nl2.setName("Thịt bò");
        nl2.setAmount(BigDecimal.valueOf(500));
        nl2.setUnit("g");
        r2.setIngredients(List.of(nl2));

        when(recipeRepo.findAll()).thenReturn(List.of(r1, r2));
        when(reviewRepo.findAll()).thenReturn(List.of());

        mockMvc.perform(get("/api/recipes")
                        .param("category", "Bữa tối")
                        .param("ingredient", "ca hoi")
                        .param("difficulty", "Dễ"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.recipes[0].name").value("Cá hồi sốt mật ong"))
                .andExpect(jsonPath("$.recipes[0].prepMinutes").value(8))
                .andExpect(jsonPath("$.recipes[0].cookMinutes").value(17));
    }

    @Test
    void authenticatedUserCanReviewRecipeAndManagePersonalCollections() throws Exception {
        UUID uid = UUID.randomUUID();
        UUID recipeId = UUID.randomUUID();
        UUID colId = UUID.randomUUID();
        String token = "review-col-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        TaiKhoan user = new TaiKhoan();
        user.setId(uid);
        user.setFullName("Nguyễn Thảo Hiền");
        user.setActive(true);
        when(accountRepo.findById(uid)).thenReturn(Optional.of(user));

        CongThuc recipe = new CongThuc();
        recipe.setId(recipeId);
        recipe.setName("Trứng chiên cà chua");
        recipe.setCategory("Bữa tối");
        recipe.setDifficulty("Dễ");
        recipe.setMinutes(15);
        recipe.setCost(25000);
        recipe.setServings(2);
        recipe.setDescription("Nhanh gọn");
        when(recipeRepo.findById(recipeId)).thenReturn(Optional.of(recipe));

        List<DanhGiaCongThuc> storedReviews = new ArrayList<>();
        when(reviewRepo.findByRecipeIdAndAccount_Id(recipeId, uid)).thenReturn(Optional.empty());
        when(reviewRepo.save(any(DanhGiaCongThuc.class))).thenAnswer(inv -> {
            DanhGiaCongThuc rv = inv.getArgument(0);
            if (rv.getId() == null) rv.setId(UUID.randomUUID());
            storedReviews.clear();
            storedReviews.add(rv);
            return rv;
        });
        when(reviewRepo.findByRecipeIdOrderByUpdatedAtDesc(recipeId)).thenAnswer(inv -> storedReviews);

        mockMvc.perform(post("/api/recipes/" + recipeId + "/reviews")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "rating", 5,
                                "comment", "Món rất ngon và dễ nấu!"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.rating").value(5.0))
                .andExpect(jsonPath("$.reviewCount").value(1))
                .andExpect(jsonPath("$.review.comment").value("Món rất ngon và dễ nấu!"));

        BoSuuTapCongThuc col = new BoSuuTapCongThuc();
        col.setId(colId);
        col.setAccountId(uid);
        col.setName("Món cuối tuần");
        when(collectionRepo.save(any(BoSuuTapCongThuc.class))).thenReturn(col);
        when(collectionRepo.findByIdAndAccountId(colId, uid)).thenReturn(Optional.of(col));
        when(collectionItemRepo.existsByCollectionIdAndRecipeId(colId, recipeId)).thenReturn(false);
        when(collectionItemRepo.findByCollectionIdOrderByCreatedAtDesc(colId))
                .thenReturn(List.of(new BoSuuTapMonAn(colId, recipeId)));

        mockMvc.perform(post("/api/recipes/collections")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("name", "Món cuối tuần"))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.collection.name").value("Món cuối tuần"));

        mockMvc.perform(post("/api/recipes/collections/" + colId + "/recipes/" + recipeId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.inCollection").value(true))
                .andExpect(jsonPath("$.recipeIds[0]").value(recipeId.toString()));
    }

    @Test
    void aiSearchRecipesGeneratesValidatedDraftsAndSavesOnlyViaPersonalAiSave() throws Exception {
        UUID uid = UUID.randomUUID();
        String token = "ai-search-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        TaiKhoan owner = new TaiKhoan();
        owner.setId(uid);
        owner.setFullName("Nguyễn Thảo Hiền");
        owner.setActive(true);
        when(accountRepo.findById(uid)).thenReturn(Optional.of(owner));

        // Chặn gọi khi chưa đăng nhập
        mockMvc.perform(post("/api/recipes/ai-search")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("query", "Bánh mì"))))
                .andExpect(status().isUnauthorized());

        when(recipeRepo.findAll()).thenReturn(List.of());
        when(geminiVisionService.generateRecipesWithStatus(eq("Bánh mì"), any(), any(), any(), any(), any(), any()))
                .thenReturn(new GeminiVisionService.AiRecipeGenerationResult(
                        true,
                        "NONE",
                        "",
                        "gemini-3.5-flash-lite",
                        List.of(new GeminiVisionService.GeneratedRecipe(
                                "Bánh mì phá lấu nước dừa",
                                "Bữa sáng",
                                15,
                                30,
                                "Trung bình",
                                65000,
                                2,
                                "Bánh mì chấm phá lấu thơm béo chuẩn vị Sài Gòn.",
                                "Vietnamese banh mi pha lau",
                                List.of(
                                        new GeminiVisionService.GeneratedRecipeIngredient("Bánh mì giòn", 2, "ổ"),
                                        new GeminiVisionService.GeneratedRecipeIngredient("Nước cốt dừa", 200, "ml")
                                ),
                                List.of(
                                        "Ướp nguyên liệu rồi đun cùng 200ml nước cốt dừa trên lửa nhỏ khoảng 25 phút cho đến khi sệt thơm.",
                                        "Nướng giòn 2 ổ bánh mì và dọn kèm nước chấm phá lấu nóng."
                                )
                        ))
                ));
        when(recipeRepo.save(any(CongThuc.class))).thenAnswer(inv -> {
            CongThuc c = inv.getArgument(0);
            if (c.getId() == null) c.setId(UUID.randomUUID());
            return c;
        });

        mockMvc.perform(post("/api/recipes/ai-search")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "query", "Bánh mì",
                                "category", "Bữa sáng",
                                "difficulty", "Tất cả"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.addedCount").value(0))
                .andExpect(jsonPath("$.generatedCount").value(1))
                .andExpect(jsonPath("$.savedToPublic").value(false))
                .andExpect(jsonPath("$.recipes[0].name").value("Bánh mì phá lấu nước dừa"))
                .andExpect(jsonPath("$.recipes[0].isAiDraft").value(true))
                .andExpect(jsonPath("$.recipes[0].contentVerificationStatus").value("AI_UNVERIFIED"))
                .andExpect(jsonPath("$.recipes[0].prepMinutes").value(15))
                .andExpect(jsonPath("$.recipes[0].cookMinutes").value(30));

        // Tuyệt đối chưa lưu vào DB khi mới tạo bản nháp
        verify(recipeRepo, never()).save(any(CongThuc.class));

        // Chỉ lưu vào kho cá nhân (privacy = private) khi người dùng bấm lưu bản nháp
        mockMvc.perform(post("/api/recipes/ai-save")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "Bánh mì phá lấu nước dừa",
                                "category", "Bữa sáng",
                                "prepMinutes", 15,
                                "cookMinutes", 30,
                                "difficulty", "Trung bình",
                                "servings", 2,
                                "ingredients", List.of(
                                        Map.of("name", "Bánh mì giòn", "amount", 2, "unit", "ổ"),
                                        Map.of("name", "Nước cốt dừa", "amount", 200, "unit", "ml")
                                ),
                                "steps", List.of(
                                        "Đun 200ml nước cốt dừa với gia vị khoảng 25 phút cho sệt thơm.",
                                        "Nướng nóng 2 ổ bánh mì và thưởng thức ngay."
                                )
                        ))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.recipe.privacyKey").value("private"))
                .andExpect(jsonPath("$.recipe.recipeSource").value("AI_PERSONAL"))
                .andExpect(jsonPath("$.recipe.contentVerificationStatus").value("AI_UNVERIFIED"));

        verify(recipeRepo, times(1)).save(any(CongThuc.class));
    }
}
