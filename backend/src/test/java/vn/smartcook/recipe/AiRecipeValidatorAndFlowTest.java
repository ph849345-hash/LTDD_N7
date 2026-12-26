package vn.smartcook.recipe;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.net.SocketTimeoutException;
import java.time.LocalDateTime;
import java.util.*;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import vn.smartcook.auth.AuthService;
import vn.smartcook.auth.PhienDangNhap;
import vn.smartcook.auth.PhienDangNhapRepository;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.common.AiProperties;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.common.GeminiVisionService.GeneratedNutritionEstimate;
import vn.smartcook.common.GeminiVisionService.GeneratedRecipe;
import vn.smartcook.common.GeminiVisionService.GeneratedRecipeIngredient;
import vn.smartcook.common.GeminiVisionService.GeneratedRecipeStep;
import vn.smartcook.common.GeminiVisionService.HttpResult;
import vn.smartcook.config.CorsConfig;
import vn.smartcook.personalization.DietaryTagClassifier;
import vn.smartcook.personalization.SoThichAnUongRepository;
import vn.smartcook.personalization.ThanhVienGiaDinhRepository;

@WebMvcTest(RecipeController.class)
@Import(CorsConfig.class)
class AiRecipeValidatorAndFlowTest {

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
    private BaoCaoCongThucRepository reportRepo;
    @MockitoBean
    private PhienDangNhapRepository sessionRepo;

    @Test
    void validatorRejectsMissingOilAndWaterUnusedIngredientsWrongDishAndAllergens() {
        // 1. Sai món (Bánh bò khi tìm Bánh tai yến)
        GeneratedRecipe wrongDish = new GeneratedRecipe(
                "Bánh bò thốt nốt", "Bữa sáng", 15, 20, "Dễ", 40000, 3,
                "Bánh bò hấp rễ tre.", "",
                List.of(
                        new GeneratedRecipeIngredient("Bột gạo", 200, "g"),
                        new GeneratedRecipeIngredient("Đường thốt nốt", 120, "g")
                ),
                List.of(
                        "Trộn đều 200g bột gạo với 120g đường thốt nốt và ủ bột.",
                        "Đem hấp chín bánh trong 20 phút tới khi bánh nở rễ tre."
                )
        );
        var resWrong = AiRecipeValidator.validate(wrongDish, "Bánh tai yến", null, List.of());
        assertFalse(resWrong.valid());
        assertFalse(resWrong.dishMatched());

        // 2. Thiếu "Nước ấm" & "Dầu ăn" trong nguyên liệu dù bước nấu có dùng + nguyên liệu thừa "Mè rang"
        GeneratedRecipe brokenTaiYen = new GeneratedRecipe(
                "Bánh tai yến truyền thống", "Bữa sáng", 15, 20, "Dễ", 35000, 4,
                "Bánh tai yến giòn rìa dẻo giữa.", "",
                List.of(
                        new GeneratedRecipeIngredient("Bột gạo tẻ", 200, "g"),
                        new GeneratedRecipeIngredient("Bột năng", 50, "g"),
                        new GeneratedRecipeIngredient("Đường cát", 120, "g"),
                        new GeneratedRecipeIngredient("Mè rang thơm", 15, "g")
                ),
                List.of(
                        "Hòa tan 200g bột gạo tẻ, 50g bột năng, 120g đường cát với 220ml nước ấm cho mịn.",
                        "Đun nóng chảo dầu ăn rồi chiên ngập dầu từng muôi bột ở lửa vừa đến khi bánh phồng rìa vàng giòn."
                )
        );
        var resBroken = AiRecipeValidator.validate(brokenTaiYen, "Bánh tai yến", null, List.of());
        assertFalse(resBroken.valid());
        String summary = resBroken.summaryText();
        assertTrue(summary.contains("Mè rang thơm") || summary.contains("nước ấm") || summary.contains("dầu ăn"),
                "Phải báo thiếu nguyên liệu hoặc nguyên liệu thừa: " + summary);

        // 3. Hợp lệ đầy đủ
        GeneratedRecipe validTaiYen = new GeneratedRecipe(
                "Bánh tai yến truyền thống", "Bữa sáng", 15, 20, "Dễ", 45000, 4,
                "Bánh tai yến miền Tây giòn rìa, mềm dẻo chính giữa.", "",
                List.of(
                        new GeneratedRecipeIngredient("Bột gạo tẻ", 200, "g", "nguyên liệu chính"),
                        new GeneratedRecipeIngredient("Bột năng", 50, "g", "tạo độ dẻo"),
                        new GeneratedRecipeIngredient("Đường cát trắng", 130, "g", "tạo vị ngọt"),
                        new GeneratedRecipeIngredient("Nước cốt dừa", 150, "ml", "tạo béo"),
                        new GeneratedRecipeIngredient("Nước ấm", 180, "ml", "chất lỏng pha bột"),
                        new GeneratedRecipeIngredient("Dầu ăn", 350, "ml", "chiên ngập dầu")
                ),
                List.of(
                        "Khuấy tan 200g bột gạo tẻ, 50g bột năng và 130g đường cát trắng với 180ml nước ấm và 150ml nước cốt dừa rồi ủ 30 phút.",
                        "Làm nóng 350ml dầu ăn trong chảo sâu lòng và chiên từng muôi bột tới khi rìa bánh xòe vàng giòn."
                ),
                List.of("Chảo sâu lòng", "Tô trộn", "Vợt vớt"),
                List.of(
                        new GeneratedRecipeStep("Pha & ủ bột", "Khuấy đều bột với nước ấm và nước cốt dừa", List.of("Bột gạo tẻ", "Nước ấm", "Nước cốt dừa"), 10, "Bột sánh mịn không vón"),
                        new GeneratedRecipeStep("Chiên bánh", "Đổ bột vào tâm chảo dầu ăn nóng chiên vàng rìa", List.of("Dầu ăn"), 15, "Rìa bánh vàng giòn, tâm nổi chóp")
                ),
                List.of("Giữ lửa vừa để tâm bánh chín dẻo mà rìa không cháy."),
                "Chú ý dầu nóng dễ bắn khi đổ bột ẩm.",
                new GeneratedNutritionEstimate(260, 3.0, 44.0, 8.5, true, "Ước lượng"),
                "Biến thể miền Tây đặc trưng với nước cốt dừa béo nhẹ."
        );
        var resValid = AiRecipeValidator.validate(validTaiYen, "bánh tai yến", null, List.of());
        assertTrue(resValid.valid(), () -> "Bánh tai yến hợp lệ phải PASS, nhưng bị lỗi: " + resValid.summaryText());
        assertTrue(resValid.dishMatched());

        // 4. Dị ứng Đậu phộng bị chặn
        GeneratedRecipe peanutSalad = new GeneratedRecipe(
                "Bánh tai yến đậu phộng", "Bữa sáng", 15, 20, "Dễ", 45000, 2,
                "Có rắc đậu phộng rang.", "",
                List.of(
                        new GeneratedRecipeIngredient("Bột gạo tẻ", 200, "g"),
                        new GeneratedRecipeIngredient("Đậu phộng rang", 30, "g"),
                        new GeneratedRecipeIngredient("Dầu ăn", 200, "ml")
                ),
                List.of(
                        "Trộn 200g bột gạo tẻ rồi chiên với 200ml dầu ăn tới vàng giòn.",
                        "Rắc 30g đậu phộng rang lên bề mặt bánh trước khi dùng."
                )
        );
        var resAllergy = AiRecipeValidator.validate(peanutSalad, "bánh tai yến", null, List.of("Đậu phộng"));
        assertFalse(resAllergy.valid());
    }

    @Test
    void dietaryTagClassifierDoesNotMislabelDeepFriedSugaryCakeAsHealthyLowOilLowSugar() {
        CongThuc banhTaiYen = new CongThuc();
        banhTaiYen.setName("Bánh tai yến truyền thống");
        banhTaiYen.setCategory("Bữa sáng");
        banhTaiYen.setDescription("Bánh ngọt chiên ngập dầu giòn rìa thơm mùi vani.");
        NguyenLieuCongThuc nl1 = new NguyenLieuCongThuc();
        nl1.setName("Bột gạo tẻ"); nl1.setAmount(BigDecimal.valueOf(200)); nl1.setUnit("g");
        NguyenLieuCongThuc nl2 = new NguyenLieuCongThuc();
        nl2.setName("Đường cát"); nl2.setAmount(BigDecimal.valueOf(150)); nl2.setUnit("g");
        NguyenLieuCongThuc nl3 = new NguyenLieuCongThuc();
        nl3.setName("Dầu ăn"); nl3.setAmount(BigDecimal.valueOf(350)); nl3.setUnit("ml");
        banhTaiYen.setIngredients(List.of(nl1, nl2, nl3));

        List<String> tags = DietaryTagClassifier.computeDietaryTags(banhTaiYen);
        assertFalse(tags.contains(DietaryTagClassifier.DIET_LOW_OIL), "Món chiên ngập dầu không được gắn ít dầu: " + tags);
        assertFalse(tags.contains(DietaryTagClassifier.DIET_LOW_SUGAR), "Món có 150g đường không được gắn ít đường: " + tags);
        assertFalse(tags.contains(DietaryTagClassifier.DIET_HIGH_PROTEIN), "Bánh bột gạo đường không được gắn giàu đạm: " + tags);
    }

    @Test
    void geminiVisionServiceHandlesQuotaTimeoutInvalidJsonAndBoundedValidationRetry() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");
        props.setModel("gemini-3.5-flash-lite");

        // 1. Timeout propagation
        GeminiVisionService timeoutSvc = new GeminiVisionService(props, new ObjectMapper(), (u, h, b) -> {
            throw new SocketTimeoutException("read timed out");
        });
        var timeoutRes = timeoutSvc.generateRecipesWithStatus("bánh tai yến", null, null, null, List.of(), List.of(), List.of());
        assertFalse(timeoutRes.success());
        assertEquals("TIMEOUT", timeoutRes.errorCode());

        // 2. 429 Quota propagation
        GeminiVisionService quotaSvc = new GeminiVisionService(props, new ObjectMapper(), (u, h, b) ->
                new HttpResult(429, "{\"error\":\"quota exceeded\"}"));
        var quotaRes = quotaSvc.generateRecipesWithStatus("bánh tai yến", null, null, null, List.of(), List.of(), List.of());
        assertFalse(quotaRes.success());
        assertEquals("QUOTA_EXCEEDED", quotaRes.errorCode());

        // 3. Invalid JSON stops after bounded retry with INVALID_JSON (never fake recipe!)
        AtomicInteger calls = new AtomicInteger();
        GeminiVisionService badJsonSvc = new GeminiVisionService(props, new ObjectMapper(), (u, h, b) -> {
            calls.incrementAndGet();
            return new HttpResult(200, "{\"outputs\":[{\"type\":\"text\",\"text\":\"NOT JSON AT ALL{\"}]}");
        });
        var badRes = badJsonSvc.generateRecipesWithStatus("bánh tai yến", null, null, null, List.of(), List.of(), List.of());
        assertFalse(badRes.success());
        assertEquals("INVALID_JSON", badRes.errorCode());
        assertTrue(badRes.recipes().isEmpty());
        assertTrue(calls.get() <= 4, "Phải giới hạn số lần retry, không lặp vô hạn");
    }

    @Test
    void discoverSearchFirstAndPostCookAiReviewAndReportEndpointsWork() throws Exception {
        UUID uid = UUID.randomUUID();
        UUID existingRecipeId = UUID.randomUUID();
        String token = "user-flow-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        TaiKhoan user = new TaiKhoan();
        user.setId(uid);
        user.setFullName("Đầu Bếp Kiểm Thử");
        user.setActive(true);
        when(accountRepo.findById(uid)).thenReturn(Optional.of(user));

        CongThuc banhMi = new CongThuc();
        banhMi.setId(existingRecipeId);
        banhMi.setName("Bánh mì thịt nướng rau củ");
        banhMi.setCategory("Bữa sáng");
        banhMi.setMinutes(20);
        banhMi.setDifficulty("Dễ");
        banhMi.setServings(2);
        banhMi.setDescription("Bánh mì giòn rụm kèm thịt nướng.");

        when(recipeRepo.findAll()).thenReturn(List.of(banhMi));

        // 1. Discover "bánh tai yến": không được coi "bánh mì" là khớp chính xác!
        mockMvc.perform(get("/api/recipes/discover").param("query", "bánh tai yến"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.matchType").value("SIMILAR"))
                .andExpect(jsonPath("$.exactMatches").isEmpty())
                .andExpect(jsonPath("$.similarMatches[0].name").value("Bánh mì thịt nướng rau củ"))
                .andExpect(jsonPath("$.canGenerateWithAi").value(true));

        // 2. Discover "bánh mì thịt nướng": khớp EXACT trong kho
        mockMvc.perform(get("/api/recipes/discover").param("query", "bánh mì thịt nướng"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.matchType").value("EXACT"))
                .andExpect(jsonPath("$.exactMatches[0].name").value("Bánh mì thịt nướng rau củ"));

        // 3. Report inaccurate AI draft without recipeId
        when(reportRepo.save(any(BaoCaoCongThuc.class))).thenAnswer(inv -> {
            BaoCaoCongThuc bc = inv.getArgument(0);
            bc.setId(UUID.randomUUID());
            return bc;
        });
        mockMvc.perform(post("/api/recipes/report")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "recipeId", "ai-draft-1234",
                                "dishName", "Bánh tai yến",
                                "reason", "Sai định lượng nước",
                                "details", "Bột bị quá loãng khi làm theo"
                        ))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.reported").value(true));

        // 4. Post-cooking review with cookedTested + accuracyRating + feasibilityNote
        when(recipeRepo.findById(existingRecipeId)).thenReturn(Optional.of(banhMi));
        when(reviewRepo.findByRecipeIdAndAccount_Id(existingRecipeId, uid)).thenReturn(Optional.empty());
        when(reviewRepo.save(any(DanhGiaCongThuc.class))).thenAnswer(inv -> {
            DanhGiaCongThuc rv = inv.getArgument(0);
            rv.setId(UUID.randomUUID());
            return rv;
        });
        when(reviewRepo.findByRecipeIdOrderByUpdatedAtDesc(existingRecipeId)).thenAnswer(inv -> {
            DanhGiaCongThuc rv = new DanhGiaCongThuc();
            rv.setId(UUID.randomUUID());
            rv.setRecipeId(existingRecipeId);
            rv.setAccount(user);
            rv.setRating(5);
            rv.setCookedTested(true);
            rv.setAccuracyRating(4);
            rv.setFeasibilityNote("CHUAN_VI");
            rv.setComment("Nấu thử chuẩn vị miền Tây");
            return List.of(rv);
        });

        mockMvc.perform(post("/api/recipes/" + existingRecipeId + "/reviews")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "rating", 5,
                                "comment", "Nấu thử chuẩn vị miền Tây",
                                "cookedTested", true,
                                "accuracyRating", 4,
                                "feasibilityNote", "CHUAN_VI"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.review.cookedTested").value(true))
                .andExpect(jsonPath("$.review.accuracyRating").value(4))
                .andExpect(jsonPath("$.review.feasibilityNote").value("CHUAN_VI"))
                .andExpect(jsonPath("$.cookedTestedCount").value(1));
    }
}
