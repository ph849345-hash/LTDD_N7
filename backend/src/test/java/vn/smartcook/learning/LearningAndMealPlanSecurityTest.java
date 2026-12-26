package vn.smartcook.learning;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.LocalDateTime;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import vn.smartcook.ai.AiActionPreviewService;
import vn.smartcook.ai.AiRateLimiter;
import vn.smartcook.ai.SmartCookAiHubService;
import vn.smartcook.auth.AuthService;
import vn.smartcook.auth.PhienDangNhap;
import vn.smartcook.auth.PhienDangNhapRepository;
import vn.smartcook.common.AiController;
import vn.smartcook.common.AiProperties;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.config.CorsConfig;
import vn.smartcook.mealplan.MealPlanController;
import vn.smartcook.mealplan.MealPlanService;
import vn.smartcook.nutrition.NutritionFoodService;
import vn.smartcook.preference.PreferenceController;
import vn.smartcook.preference.TuyChonGiaoDienRepository;

@WebMvcTest({AiController.class, LearningController.class, MealPlanController.class, PreferenceController.class})
@Import(CorsConfig.class)
class LearningAndMealPlanSecurityTest {
    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @MockitoBean
    private AiProperties aiProperties;
    @MockitoBean
    private GeminiVisionService geminiVisionService;
    @MockitoBean
    private NutritionFoodService nutritionFoodService;
    @MockitoBean
    private SmartCookAiHubService aiHubService;
    @MockitoBean
    private AiActionPreviewService actionPreviewService;
    @MockitoBean
    private AiRateLimiter rateLimiter;
    @MockitoBean
    private LearningAndProgressionService learningService;
    @MockitoBean
    private MealPlanService mealPlanService;
    @MockitoBean
    private TuyChonGiaoDienRepository themeRepo;
    @MockitoBean
    private PhienDangNhapRepository sessionRepo;

    @Test
    void unauthenticatedRequestsToAiLearningMealPlanAreRejectedWith401() throws Exception {
        UUID anyId = UUID.randomUUID();

        mockMvc.perform(post("/api/ai/chat")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("message", "Hôm nay nấu gì"))))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(post("/api/ai/actions/" + anyId + "/confirm"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(get("/api/learning/overview"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(get("/api/meal-plans/active"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void authenticatedUserCannotSwitchToLockedVipThemeViaDirectApiCall() throws Exception {
        UUID uid = UUID.randomUUID();
        String token = "locked-theme-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        when(learningService.isThemeUnlockedForUser(uid, "blackpink")).thenReturn(false);

        mockMvc.perform(put("/api/preferences/theme")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "seasonalTheme", "blackpink",
                                "themeMode", "dark"
                        ))))
                .andExpect(status().isForbidden());
    }
}
