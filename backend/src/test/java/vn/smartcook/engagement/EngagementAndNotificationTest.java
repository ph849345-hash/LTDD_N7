package vn.smartcook.engagement;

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
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import vn.smartcook.auth.AuthService;
import vn.smartcook.auth.PhienDangNhap;
import vn.smartcook.auth.PhienDangNhapRepository;
import vn.smartcook.config.CorsConfig;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.notification.NotificationController;
import vn.smartcook.notification.ThongBao;
import vn.smartcook.notification.ThongBaoRepository;

@WebMvcTest({NotificationController.class, EngagementController.class})
@Import(CorsConfig.class)
class EngagementAndNotificationTest {
    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @MockitoBean
    private ThongBaoRepository notifRepo;

    @MockitoBean
    private NguyenLieuRepository fridgeRepo;

    @MockitoBean
    private EngagementService engagementService;

    @MockitoBean
    private JdbcTemplate jdbc;

    @MockitoBean
    private PhienDangNhapRepository sessionRepo;

    @Test
    void authenticatedUserCanCreateReminderAndSaveNotificationSettings() throws Exception {
        UUID uid = UUID.randomUUID();
        String token = "notif-test-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(1))));

        when(engagementService.isNotificationEnabled(uid, "meal_plan")).thenReturn(true);
        when(notifRepo.save(any(ThongBao.class))).thenAnswer(inv -> {
            ThongBao tb = inv.getArgument(0);
            if (tb.getId() == null) tb.setId(UUID.randomUUID());
            return tb;
        });

        mockMvc.perform(post("/api/notifications/reminders")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "title", "Nhắc thực đơn hôm nay",
                                "content", "Bữa trưa nấu Canh cần ô",
                                "type", "meal_plan"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.notification.title").value("Nhắc thực đơn hôm nay"))
                .andExpect(jsonPath("$.notification.type").value("meal_plan"));

        when(engagementService.getNotificationSettings(uid)).thenReturn(Map.of("reaction", false, "expiry", true));
        mockMvc.perform(put("/api/notifications/settings")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("settings", Map.of("reaction", false)))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.settings.reaction").value(false));

        verify(engagementService).saveNotificationSettings(eq(uid), any());
    }

    @Test
    void authenticatedUserCanReportContentAndBlockUser() throws Exception {
        UUID uid = UUID.randomUUID();
        UUID targetPost = UUID.randomUUID();
        UUID targetUser = UUID.randomUUID();
        String token = "safety-test-tok";
        when(sessionRepo.findByTokenHashAndRevokedFalseAndExpiresAtAfter(eq(AuthService.sha256(token)), any()))
                .thenReturn(Optional.of(new PhienDangNhap(AuthService.sha256(token), uid, LocalDateTime.now().plusHours(1))));

        when(jdbc.queryForObject(anyString(), eq(Integer.class), any(), any(), any())).thenReturn(0);
        when(jdbc.update(anyString(), any(), any(), any(), any())).thenReturn(1);

        mockMvc.perform(post("/api/engagement/reports")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "targetType", "post",
                                "targetId", targetPost.toString(),
                                "reason", "Spam"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.reported").value(true));

        mockMvc.perform(post("/api/engagement/blocks/" + targetUser)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.blocked").value(true));
        verify(engagementService).block(uid, targetUser);
    }
}
