package vn.smartcook.nutrition;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.AuthService;
import vn.smartcook.auth.PhienDangNhap;
import vn.smartcook.auth.PhienDangNhapRepository;
import vn.smartcook.config.CorsConfig;
import vn.smartcook.nutrition.NutritionHealthDtos.*;

@WebMvcTest(HealthProfileController.class)
@Import(CorsConfig.class)
class HealthProfileControllerTest {
    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @MockitoBean
    private HealthProfileService healthProfileService;

    @MockitoBean
    private PhienDangNhapRepository sessionRepo;

    @Test
    void unauthenticatedRequestsToNutritionEndpointsReturn401() throws Exception {
        mockMvc.perform(get("/api/nutrition/health-profile"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(post("/api/nutrition/weight-history")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"weightKg\":60}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void authenticatedUserCanSaveProfileAndLogWeight() throws Exception {
        UUID uid = UUID.randomUUID();
        String token = "health-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        BmiEvaluationDto bmi = new BmiEvaluationDto(
                21.5, true, true, "normal", "Bình thường",
                "Chuẩn WHO cho người trưởng thành (≥ 18 tuổi)", 53.5, 72.0,
                "BMI cân đối.", HealthProfileService.MEDICAL_DISCLAIMER
        );
        HealthProfileDto profile = new HealthProfileDto(
                uid, 23, "nu", "Nữ", 162.0, 56.4,
                "van_dong_vua", "Vận động vừa", "duy_tri", "Duy trì cân nặng",
                55.0, List.of("can_bang"), List.of("Tôm"), List.of("Hành"),
                false, null, LocalDateTime.now()
        );
        WeightHistoryEntryDto wEntry = new WeightHistoryEntryDto(
                UUID.randomUUID(), LocalDate.now(), 56.4, 162.0, 21.5, null, "Hôm nay", LocalDateTime.now()
        );
        HealthOverviewResponse overview = new HealthOverviewResponse(
                true, profile, bmi, List.of(wEntry),
                new WeightSummaryDto(1, 56.4, 56.4, 0.0, 56.4, 56.4),
                new SuggestedDefaultsDto(23, List.of("can_bang"), List.of("Tôm"), List.of("Hành")),
                "Đã lưu hồ sơ sức khỏe và cập nhật chỉ số BMI."
        );
        when(healthProfileService.saveHealthProfile(eq(uid), any())).thenReturn(overview);
        when(healthProfileService.addWeightEntry(eq(uid), any())).thenReturn(overview);

        mockMvc.perform(put("/api/nutrition/health-profile")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "age", 23,
                                "gender", "nu",
                                "heightCm", 162.0,
                                "weightKg", 56.4,
                                "activityLevel", "van_dong_vua",
                                "weightGoal", "duy_tri",
                                "dietModes", List.of("can_bang")
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.configured").value(true))
                .andExpect(jsonPath("$.bmi.bmi").value(21.5))
                .andExpect(jsonPath("$.bmi.categoryCode").value("normal"));

        mockMvc.perform(post("/api/nutrition/weight-history")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"weightKg\":56.4}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.weightHistory[0].weightKg").value(56.4));
    }

    @Test
    void invalidWeightReturns400AndForeignDeleteReturns404() throws Exception {
        UUID uid = UUID.randomUUID();
        UUID foreignId = UUID.randomUUID();
        String token = "health-tok-2";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(2))));

        when(healthProfileService.saveHealthProfile(eq(uid), any()))
                .thenThrow(new ResponseStatusException(HttpStatus.BAD_REQUEST, "Chiều cao phải lớn hơn 0 cm."));
        when(healthProfileService.deleteWeightEntry(uid, foreignId))
                .thenThrow(new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bản ghi cân nặng."));

        mockMvc.perform(put("/api/nutrition/health-profile")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"age\":25,\"heightCm\":0,\"weightKg\":60}"))
                .andExpect(status().isBadRequest());

        mockMvc.perform(delete("/api/nutrition/weight-history/" + foreignId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound());
    }
}
