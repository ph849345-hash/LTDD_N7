package vn.smartcook.recipe;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.http.HttpClient;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.*;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.common.GeminiVisionService.GeneratedDishImage;
import vn.smartcook.common.GeminiVisionService.VisionImageAuditResult;

class RecipeImageCurationTest {

    @TempDir
    Path tempDir;

    private final ObjectMapper mapper = new ObjectMapper();

    private static byte[] fakeJpeg(int size, byte fillByte) {
        byte[] b = new byte[Math.max(size, 64)];
        b[0] = (byte) 0xFF;
        b[1] = (byte) 0xD8;
        b[2] = (byte) 0xFF;
        b[3] = (byte) 0xE0;
        Arrays.fill(b, 4, b.length, fillByte);
        return b;
    }

    private static CongThuc makeRecipe(UUID id, String name, String desc) {
        CongThuc r = new CongThuc();
        r.setId(id);
        r.setName(name);
        r.setCategory("Bữa tối");
        r.setMinutes(20);
        r.setDifficulty("Dễ");
        r.setCost(40000);
        r.setServings(2);
        r.setDescription(desc);
        NguyenLieuCongThuc nl = new NguyenLieuCongThuc();
        nl.setName("Trứng gà");
        nl.setUnit("quả");
        r.setIngredients(List.of(nl));
        return r;
    }

    @Test
    void rejectsWrongCandidateViaVisionAndPromotesVerifiedThumbnailPair() throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        int port = server.getAddress().getPort();
        String base = "http://127.0.0.1:" + port;

        server.createContext("/serper/images", ex -> {
            String json = """
                    {
                      "images": [
                        {"title": "Trứng sốt cà chua món ăn 1", "domain": "site1.vn", "imageUrl": "%s/img/wrong.jpg", "link": "https://site1.vn/a", "imageWidth": 800, "imageHeight": 600},
                        {"title": "Trứng sốt cà chua món ăn 2", "domain": "site2.vn", "imageUrl": "%s/img/right.jpg", "link": "https://site2.vn/b", "imageWidth": 800, "imageHeight": 600}
                      ]
                    }
                    """.formatted(base, base);
            byte[] out = json.getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().set("Content-Type", "application/json");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.createContext("/img/wrong.jpg", ex -> {
            byte[] out = fakeJpeg(5500, (byte) 0x11);
            ex.getResponseHeaders().set("Content-Type", "image/jpeg");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.createContext("/img/right.jpg", ex -> {
            byte[] out = fakeJpeg(6000, (byte) 0x22);
            ex.getResponseHeaders().set("Content-Type", "image/jpeg");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.start();
        try (HttpClient client = HttpClient.newBuilder().followRedirects(HttpClient.Redirect.NEVER).build()) {
            RecipeImageService imageService = new RecipeImageService(
                    tempDir, mapper, client, "serper-test", base + "/serper/images",
                    Duration.ofSeconds(3), base + "/wiki/", uri -> "127.0.0.1".equals(uri.getHost())
            );

            CongThucRepository recipeRepo = mock(CongThucRepository.class);
            AnhCongThucRepository imageRepo = mock(AnhCongThucRepository.class);
            GeminiVisionService visionService = mock(GeminiVisionService.class);

            UUID recipeId = UUID.randomUUID();
            CongThuc recipe = makeRecipe(recipeId, "Trứng sốt cà chua", "Trứng nấu trong sốt cà chua.");

            List<AnhCongThuc> savedImages = new ArrayList<>();
            when(imageRepo.findFirstByRecipeIdAndVerificationStatusAndIsPrimaryTrue(recipeId, "VERIFIED"))
                    .thenReturn(Optional.empty());
            when(imageRepo.findByRecipeIdOrderByIsPrimaryDescUpdatedAtDesc(recipeId))
                    .thenAnswer(inv -> savedImages);
            when(imageRepo.existsByImageUrlAndRecipeIdNotAndVerificationStatusIn(anyString(), eq(recipeId), anyCollection()))
                    .thenReturn(false);
            when(imageRepo.save(any(AnhCongThuc.class))).thenAnswer(inv -> {
                AnhCongThuc a = inv.getArgument(0);
                if (a.getId() == null) a.setId(UUID.randomUUID());
                savedImages.add(a);
                return a;
            });
            when(recipeRepo.save(any(CongThuc.class))).thenAnswer(inv -> inv.getArgument(0));

            AtomicInteger visionCall = new AtomicInteger();
            when(visionService.verifyDishImage(eq("Trứng sốt cà chua"), any(), anyList(), anyString(), any(), anyString()))
                    .thenAnswer(inv -> {
                        if (visionCall.incrementAndGet() == 1) {
                            return new VisionImageAuditResult(true, false, 0.22, "Mì quảng", List.of("mì"), List.of("Sai món"));
                        }
                        return new VisionImageAuditResult(true, true, 0.91, "Trứng sốt cà chua", List.of("trứng", "cà chua"), List.of());
                    });

            RecipeImageCurationService curation = new RecipeImageCurationService(recipeRepo, imageRepo, imageService, visionService);
            RecipeImageCurationService.CurationResult result = curation.curateRecipeImage(recipe, false, false);

            assertEquals("VERIFIED", result.verificationStatus());
            assertEquals("REAL_PHOTO", result.imageType());
            assertEquals("SERPER", result.imageSource());
            assertFalse(result.aiGeneratedImage());
            assertEquals(1, result.rejectedCandidates());
            assertNotNull(result.imageUrl());
            assertNotNull(result.thumbnailUrl());
            assertTrue(result.thumbnailUrl().contains("thumb-"));

            String fullFile = result.imageUrl().substring("/api/recipes/images/".length());
            assertTrue(imageService.resolveStoredImage(fullFile).isPresent());

            // Phát hiện khi tệp ảnh bị xóa khỏi ổ đĩa -> chuyển BROKEN
            Files.deleteIfExists(tempDir.resolve(fullFile));
            when(imageRepo.findByVerificationStatus("VERIFIED")).thenReturn(
                    savedImages.stream().filter(i -> "VERIFIED".equals(i.getVerificationStatus())).toList()
            );
            when(recipeRepo.findById(recipeId)).thenReturn(Optional.of(recipe));
            int broken = curation.detectAndMarkBrokenImages();
            assertEquals(1, broken);
            assertEquals("BROKEN", recipe.getVerificationStatus());
            assertNull(recipe.getImageUrl());
        } finally {
            server.stop(0);
        }
    }

    @Test
    void fallsBackToAiGeneratedImageWithDistinctLabelAndNoRegeneration() {
        try (HttpClient client = HttpClient.newBuilder().followRedirects(HttpClient.Redirect.NEVER).build()) {
            RecipeImageService imageService = new RecipeImageService(
                    tempDir, mapper, client, "", "http://127.0.0.1:9/serper",
                    Duration.ofSeconds(2), "http://127.0.0.1:9/wiki/", uri -> "127.0.0.1".equals(uri.getHost())
            );
            CongThucRepository recipeRepo = mock(CongThucRepository.class);
            AnhCongThucRepository imageRepo = mock(AnhCongThucRepository.class);
            GeminiVisionService visionService = mock(GeminiVisionService.class);

            UUID recipeId = UUID.randomUUID();
            CongThuc recipe = makeRecipe(recipeId, "Món lạ thử nghiệm X99", "Món ăn đặc biệt.");

            List<AnhCongThuc> savedImages = new ArrayList<>();
            when(imageRepo.findFirstByRecipeIdAndVerificationStatusAndIsPrimaryTrue(recipeId, "VERIFIED"))
                    .thenAnswer(inv -> savedImages.stream().filter(i -> "VERIFIED".equals(i.getVerificationStatus()) && i.isPrimary()).findFirst());
            when(imageRepo.findByRecipeIdOrderByIsPrimaryDescUpdatedAtDesc(recipeId))
                    .thenAnswer(inv -> savedImages);
            when(imageRepo.existsByImageUrlAndRecipeIdNotAndVerificationStatusIn(anyString(), eq(recipeId), anyCollection()))
                    .thenReturn(false);
            when(imageRepo.save(any(AnhCongThuc.class))).thenAnswer(inv -> {
                AnhCongThuc a = inv.getArgument(0);
                if (a.getId() == null) a.setId(UUID.randomUUID());
                if (!savedImages.contains(a)) savedImages.add(a);
                return a;
            });
            when(recipeRepo.save(any(CongThuc.class))).thenAnswer(inv -> inv.getArgument(0));

            when(visionService.generateDishIllustration(eq("Món lạ thử nghiệm X99"), any(), anyList(), anyString(), anyString()))
                    .thenReturn(Optional.of(new GeneratedDishImage(fakeJpeg(4200, (byte) 0x33), "image/jpeg", "gemini-2.5-flash-image", "prompt")));
            when(visionService.verifyDishImage(eq("Món lạ thử nghiệm X99"), any(), anyList(), anyString(), any(), anyString()))
                    .thenReturn(new VisionImageAuditResult(true, true, 0.88, "Món lạ thử nghiệm X99", List.of("trứng"), List.of()));

            RecipeImageCurationService curation = new RecipeImageCurationService(recipeRepo, imageRepo, imageService, visionService);
            RecipeImageCurationService.CurationResult first = curation.curateRecipeImage(recipe, false, true);

            assertEquals("VERIFIED", first.verificationStatus());
            assertEquals("AI_GENERATED", first.imageType());
            assertTrue(first.aiGeneratedImage());
            assertTrue(first.licenseInformation().contains("AI Illustration"));
            assertTrue(first.newlyFetched());

            // Gọi lại lần 2 -> Tái sử dụng ảnh AI đã lưu, không tạo lại
            RecipeImageCurationService.CurationResult second = curation.curateRecipeImage(recipe, false, true);
            assertFalse(second.newlyFetched());
            assertEquals(first.imageUrl(), second.imageUrl());
            verify(visionService, times(1)).generateDishIllustration(anyString(), any(), anyList(), anyString(), anyString());
        }
    }
}
