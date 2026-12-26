package vn.smartcook.learning;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import jakarta.servlet.http.HttpServletRequest;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.http.HttpClient;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.time.Duration;
import java.util.*;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.common.GeminiVisionService.VisionImageAuditResult;
import vn.smartcook.preference.PreferenceController;
import vn.smartcook.preference.PreferenceController.ThemePreferenceDto;
import vn.smartcook.preference.TuyChonGiaoDien;
import vn.smartcook.preference.TuyChonGiaoDienRepository;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.RecipeImageService;

class LessonImageCurationAndGlassPreferenceTest {

    @TempDir
    Path tempDir;

    private final ObjectMapper mapper = new ObjectMapper();

    private static byte[] fakeJpeg(int size, byte fill) {
        byte[] b = new byte[Math.max(size, 64)];
        b[0] = (byte) 0xFF;
        b[1] = (byte) 0xD8;
        b[2] = (byte) 0xFF;
        b[3] = (byte) 0xE0;
        Arrays.fill(b, 4, b.length, fill);
        return b;
    }

    @Test
    void curatesAccurateVisionVerifiedLessonImageAndLeavesUnverifiedAsPending() throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        int port = server.getAddress().getPort();
        String base = "http://127.0.0.1:" + port;

        server.createContext("/serper/images", ex -> {
            String json = """
                    {
                      "images": [
                        {"title": "Nước dùng rau củ chay dashi", "domain": "cook.vn", "imageUrl": "%s/img/dashi.jpg", "link": "https://cook.vn/dashi", "imageWidth": 800, "imageHeight": 600}
                      ]
                    }
                    """.formatted(base);
            byte[] out = json.getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().set("Content-Type", "application/json");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.createContext("/img/dashi.jpg", ex -> {
            byte[] out = fakeJpeg(5500, (byte) 0x33);
            ex.getResponseHeaders().set("Content-Type", "image/jpeg");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.start();

        try {
            HttpClient client = HttpClient.newBuilder().followRedirects(HttpClient.Redirect.NEVER).build();
            RecipeImageService imageService = new RecipeImageService(
                    tempDir.resolve("recipes"), mapper, client, "serper-test", base + "/serper/images",
                    Duration.ofSeconds(3), base + "/wiki/", uri -> "127.0.0.1".equals(uri.getHost())
            );

            BaiHocNauAn dashiLesson = new BaiHocNauAn();
            dashiLesson.setId(UUID.randomUUID());
            dashiLesson.setSortOrder(1);
            dashiLesson.setTitle("Nước dùng rau củ (Dashi chay) ngọt thanh");
            dashiLesson.setSummary("Kết hợp củ cải trắng, cà rốt, bắp ngọt và nấm hương tạo nên nước canh đậm đà.");

            BaiHocNauAn mushroomLesson = new BaiHocNauAn();
            mushroomLesson.setId(UUID.randomUUID());
            mushroomLesson.setSortOrder(2);
            mushroomLesson.setTitle("Xào nấm săn ngọt không ra nước");
            mushroomLesson.setSummary("Làm nóng chảo trước khi xào nấm.");

            BaiHocNauAn tofuLesson = new BaiHocNauAn();
            tofuLesson.setId(UUID.randomUUID());
            tofuLesson.setSortOrder(3);
            tofuLesson.setTitle("Chế biến đậu hũ giòn ngoài mềm trong");
            UUID tofuRecipeId = UUID.randomUUID();
            tofuLesson.setLinkedRecipeId(tofuRecipeId);

            CongThuc tofuRecipe = new CongThuc();
            tofuRecipe.setId(tofuRecipeId);
            tofuRecipe.setName("Đậu hũ sốt cà chua");
            tofuRecipe.setImageUrl("assets/images/recipes/dau_phu_sot_ca.jpg");
            tofuRecipe.setThumbnailUrl("assets/images/recipes/dau_phu_sot_ca.jpg");
            tofuRecipe.setImageType("VERIFIED_ASSET");
            tofuRecipe.setVerificationStatus("VERIFIED");

            BaiHocNauAnRepository lessonRepo = mock(BaiHocNauAnRepository.class);
            when(lessonRepo.findAll()).thenReturn(List.of(dashiLesson, mushroomLesson, tofuLesson));
            when(lessonRepo.save(any(BaiHocNauAn.class))).thenAnswer(inv -> inv.getArgument(0));

            CongThucRepository recipeRepo = mock(CongThucRepository.class);
            when(recipeRepo.findById(tofuRecipeId)).thenReturn(Optional.of(tofuRecipe));

            GeminiVisionService vision = mock(GeminiVisionService.class);
            AtomicInteger checks = new AtomicInteger();
            when(vision.verifyDishImage(anyString(), any(), anyList(), anyString(), any(), anyString()))
                    .thenAnswer(inv -> {
                        String dish = inv.getArgument(0);
                        checks.incrementAndGet();
                        if (dish.contains("dashi")) {
                            return new VisionImageAuditResult(
                                    true, true, 0.92, "Nước dùng rau củ chay",
                                    List.of("cà rốt", "nấm hương"), List.of()
                            );
                        }
                        return new VisionImageAuditResult(
                                true, false, 0.30, "Sai món", List.of(), List.of("Không đúng nấm xào")
                        );
                    });

            LessonImageCurationService curation = new LessonImageCurationService(
                    lessonRepo, recipeRepo, imageService, vision
            );
            Map<String, Object> summary = curation.curateMissingLessonImages(false);

            assertEquals(3, summary.get("total"));
            assertEquals(1, summary.get("linkedFromRecipe"));
            assertEquals(1, summary.get("newlyVerified"));
            assertEquals(1, summary.get("pending"));

            // Dashi chay: verified & stored locally under /api/learning/images/
            assertEquals("VERIFIED", dashiLesson.getVerificationStatus());
            assertNotNull(dashiLesson.getImageUrl());
            assertTrue(dashiLesson.getImageUrl().startsWith("/api/learning/images/"));
            assertTrue(imageService.isLocalUploadAccessible(dashiLesson.getImageUrl()));

            // Đậu hũ: synced from linked VERIFIED recipe
            assertEquals("VERIFIED", tofuLesson.getVerificationStatus());
            assertEquals("assets/images/recipes/dau_phu_sot_ca.jpg", tofuLesson.getImageUrl());

            // Xào nấm: AI Vision rejected -> stays PENDING & null (NEVER fake image!)
            assertEquals("PENDING", mushroomLesson.getVerificationStatus());
            assertNull(mushroomLesson.getImageUrl());
            assertTrue(checks.get() >= 2);
        } finally {
            server.stop(0);
        }
    }

    @Test
    void preferenceControllerSyncsLiquidGlassToggleAndKeepsBackwardCompat() {
        TuyChonGiaoDienRepository repo = mock(TuyChonGiaoDienRepository.class);
        UUID accountId = UUID.randomUUID();
        TuyChonGiaoDien stored = new TuyChonGiaoDien();
        stored.setAccountId(accountId);
        when(repo.findById(accountId)).thenReturn(Optional.of(stored));
        when(repo.save(any(TuyChonGiaoDien.class))).thenAnswer(inv -> inv.getArgument(0));

        PreferenceController controller = new PreferenceController(repo);
        HttpServletRequest req = mock(HttpServletRequest.class);
        when(req.getAttribute("accountId")).thenReturn(accountId);

        ThemePreferenceDto offDto = controller.saveTheme(
                new ThemePreferenceDto("classic", "dark", false), req
        );
        assertEquals("classic", offDto.seasonalTheme());
        assertEquals("dark", offDto.themeMode());
        assertEquals(Boolean.FALSE, offDto.liquidGlassEnabled());
        assertFalse(stored.isLiquidGlassEnabled());

        // Legacy 2-arg call does not wipe liquidGlassEnabled
        ThemePreferenceDto legacyDto = controller.saveTheme(
                new ThemePreferenceDto("winter", "light"), req
        );
        assertEquals("winter", legacyDto.seasonalTheme());
        assertEquals(Boolean.FALSE, legacyDto.liquidGlassEnabled());
    }
}
