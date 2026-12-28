package vn.smartcook.recipe;

import static org.junit.jupiter.api.Assertions.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.http.HttpClient;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.Arrays;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

class RecipeImageServiceTest {

    @TempDir
    Path tempDir;

    private final ObjectMapper mapper = new ObjectMapper();

    private static byte[] fakeJpeg(int size) {
        byte[] b = new byte[Math.max(size, 16)];
        b[0] = (byte) 0xFF;
        b[1] = (byte) 0xD8;
        b[2] = (byte) 0xFF;
        b[3] = (byte) 0xE0;
        Arrays.fill(b, 4, b.length, (byte) 0x2A);
        return b;
    }

    private static byte[] fakeWebp(int size) {
        byte[] b = new byte[Math.max(size, 16)];
        System.arraycopy("RIFF".getBytes(StandardCharsets.US_ASCII), 0, b, 0, 4);
        System.arraycopy("WEBP".getBytes(StandardCharsets.US_ASCII), 0, b, 8, 4);
        Arrays.fill(b, 12, b.length, (byte) 0x11);
        return b;
    }

    @Test
    void serperFiltersJunkCachesToDiskAndSkipsSecondApiCall() throws Exception {
        AtomicInteger serperCalls = new AtomicInteger();
        AtomicReference<String> receivedKey = new AtomicReference<>();
        AtomicReference<String> receivedBody = new AtomicReference<>();

        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        int port = server.getAddress().getPort();
        String base = "http://127.0.0.1:" + port;

        server.createContext("/serper/images", ex -> {
            serperCalls.incrementAndGet();
            receivedKey.set(ex.getRequestHeaders().getFirst("X-API-KEY"));
            try (InputStream reqBody = ex.getRequestBody()) {
                receivedBody.set(new String(reqBody.readAllBytes(), StandardCharsets.UTF_8));
            }
            String json = """
                    {
                      "images": [
                        {"title": "Bánh mì stock", "domain": "shutterstock.com", "imageUrl": "%s/img/valid.jpg", "imageWidth": 800, "imageHeight": 600},
                        {"title": "Logo tiệm bánh mì", "domain": "example.com", "imageUrl": "%s/img/valid.jpg", "imageWidth": 800, "imageHeight": 600},
                        {"title": "Bánh mì trang lỗi HTML", "domain": "example.com", "imageUrl": "%s/img/html.jpg", "imageWidth": 800, "imageHeight": 600},
                        {"title": "Bánh mì xíu mại chén Đà Lạt ngon", "domain": "cooky.vn", "imageUrl": "%s/img/good.webp", "thumbnailUrl": "%s/img/thumb.jpg", "imageWidth": 1024, "imageHeight": 768}
                      ]
                    }
                    """.formatted(base, base, base, base, base);
            byte[] out = json.getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().set("Content-Type", "application/json");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.createContext("/img/html.jpg", ex -> {
            byte[] out = "<html>403 blocked</html>".getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().set("Content-Type", "text/html");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.createContext("/img/good.webp", ex -> {
            byte[] out = fakeWebp(5000);
            ex.getResponseHeaders().set("Content-Type", "image/webp");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.start();
        try (HttpClient client = HttpClient.newBuilder().followRedirects(HttpClient.Redirect.NEVER).build()) {
            RecipeImageService svc = new RecipeImageService(
                    tempDir, mapper, client, "test-serper-key", base + "/serper/images",
                    Duration.ofSeconds(3), base + "/wiki/", uri -> true
            );

            assertTrue(svc.isSerperConfigured());
            String firstUrl = svc.fetchAndSaveDishImage("Bánh mì xíu mại chén Đà Lạt", "Vietnamese meatball bread");
            assertNotNull(firstUrl);
            assertTrue(firstUrl.startsWith("/api/recipes/images/dish-banh-mi-xiu-mai-chen-da-lat-"));
            assertTrue(firstUrl.endsWith(".webp"));
            assertEquals("test-serper-key", receivedKey.get());
            assertTrue(receivedBody.get().contains("\"gl\":\"vn\""));
            assertTrue(receivedBody.get().contains("\"hl\":\"vi\""));
            assertEquals(1, serperCalls.get());

            String filename = firstUrl.substring("/api/recipes/images/".length());
            assertTrue(svc.resolveStoredImage(filename).isPresent());

            // Lần 2 gọi cùng tên món -> tái sử dụng cache ổ cứng, KHÔNG tốn thêm lượt Serper
            String secondUrl = svc.fetchAndSaveDishImage("Bánh mì xíu mại chén Đà Lạt", "Vietnamese meatball bread");
            assertEquals(firstUrl, secondUrl);
            assertEquals(1, serperCalls.get());

            // forceRefresh -> gọi lại, tạo tên file mới có timestamp và xóa file cũ
            String refreshedUrl = svc.fetchAndSaveDishImage("Bánh mì xíu mại chén Đà Lạt", null, true);
            assertNotNull(refreshedUrl);
            assertNotEquals(firstUrl, refreshedUrl);
            assertEquals(2, serperCalls.get());
            assertFalse(Files.exists(tempDir.resolve(filename)));

            // Sau forceRefresh, lần gọi bình thường vẫn tái sử dụng được file timestamped
            String thirdUrl = svc.fetchAndSaveDishImage("Bánh mì xíu mại chén Đà Lạt", null, false);
            assertEquals(refreshedUrl, thirdUrl);
            assertEquals(2, serperCalls.get());
        } finally {
            server.stop(0);
        }
    }

    @Test
    void serperFallsBackToThumbnailWhenFullImageBlocked() throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        int port = server.getAddress().getPort();
        String base = "http://127.0.0.1:" + port;

        server.createContext("/serper/images", ex -> {
            String json = """
                    {
                      "images": [
                        {"title": "Cá lóc hấp gừng hành", "domain": "food.vn", "imageUrl": "%s/img/blocked.jpg", "thumbnailUrl": "%s/img/thumb.jpg", "imageWidth": 900, "imageHeight": 600}
                      ]
                    }
                    """.formatted(base, base);
            byte[] out = json.getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().set("Content-Type", "application/json");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.createContext("/img/blocked.jpg", ex -> {
            ex.sendResponseHeaders(403, -1);
            ex.close();
        });
        server.createContext("/img/thumb.jpg", ex -> {
            byte[] out = fakeJpeg(2600);
            ex.getResponseHeaders().set("Content-Type", "image/jpeg");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.start();
        try (HttpClient client = HttpClient.newBuilder().followRedirects(HttpClient.Redirect.NEVER).build()) {
            RecipeImageService svc = new RecipeImageService(
                    tempDir, mapper, client, "k", base + "/serper/images",
                    Duration.ofSeconds(3), base + "/wiki/", uri -> true
            );
            String saved = svc.fetchAndSaveDishImage("Cá lóc hấp gừng hành", null);
            assertNotNull(saved);
            assertTrue(saved.endsWith(".jpg"));
        } finally {
            server.stop(0);
        }
    }

    @Test
    void wikipediaViUsedWhenSerperUnconfiguredAndRejectsNonFood() throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        int port = server.getAddress().getPort();
        String base = "http://127.0.0.1:" + port;

        server.createContext("/wiki/", ex -> {
            String path = ex.getRequestURI().getRawPath();
            String json;
            if (path.contains("B%C3%BAn_ch%E1%BA%A3")) {
                json = """
                        {"type":"standard","description":"Món ăn truyền thống Việt Nam","extract":"Bún chả là món ăn đặc sản Hà Nội.","thumbnail":{"source":"%s/img/buncha.jpg"}}
                        """.formatted(base);
            } else {
                json = """
                        {"type":"standard","description":"Xã thuộc tỉnh ABC","extract":"Đây là một đơn vị hành chính.","thumbnail":{"source":"%s/img/buncha.jpg"}}
                        """.formatted(base);
            }
            byte[] out = json.getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().set("Content-Type", "application/json");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.createContext("/img/buncha.jpg", ex -> {
            byte[] out = fakeJpeg(4500);
            ex.getResponseHeaders().set("Content-Type", "image/jpeg");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.start();
        try (HttpClient client = HttpClient.newBuilder().followRedirects(HttpClient.Redirect.NEVER).build()) {
            RecipeImageService svc = new RecipeImageService(
                    tempDir, mapper, client, "", base + "/serper/images",
                    Duration.ofSeconds(3), base + "/wiki/", uri -> true
            );
            assertFalse(svc.isSerperConfigured());
            String ok = svc.fetchAndSaveDishImage("Bún chả", null);
            assertNotNull(ok);
            assertTrue(ok.endsWith(".jpg"));

            // Không phải món ăn (và chuỗi 2 ký tự nên Wikimedia cũng không có token >= 3)
            assertNull(svc.fetchAndSaveDishImage("An", null));
        } finally {
            server.stop(0);
        }
    }

    @Test
    void stripsVietnameseAccentsDetectsMagicBytesAndBlocksPrivateHosts() {
        assertEquals(List.of("bun", "dau", "mam", "tom"), RecipeImageService.extractCoreTokens("Bún đậu mắm tôm"));
        assertEquals("bun-dau-mam-tom", RecipeImageService.dishSlug("Bún đậu mắm tôm").replaceFirst("-[0-9a-f]{8}$", ""));

        assertEquals(".jpg", RecipeImageService.detectImageExtension(fakeJpeg(16)));
        assertEquals(".webp", RecipeImageService.detectImageExtension(fakeWebp(16)));
        byte[] png = new byte[]{(byte) 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0};
        assertEquals(".png", RecipeImageService.detectImageExtension(png));
        assertNull(RecipeImageService.detectImageExtension("<html>not image</html>".getBytes(StandardCharsets.UTF_8)));

        assertFalse(RecipeImageService.isSafePublicHttpUri(URI.create("http://127.0.0.1:8080/a.jpg")));
        assertFalse(RecipeImageService.isSafePublicHttpUri(URI.create("http://localhost/a.jpg")));
        assertFalse(RecipeImageService.isSafePublicHttpUri(URI.create("http://192.168.10.86:8080/a.jpg")));
        assertFalse(RecipeImageService.isSafePublicHttpUri(URI.create("http://10.0.0.1/a.jpg")));
        assertFalse(RecipeImageService.isSafePublicHttpUri(URI.create("file:///C:/Windows/win.ini")));
    }

    @Test
    void ingredientPhotoResolutionFiltersWatermarksResolvesSeededAndFetchesMissing() throws Exception {
        Path ingDir = tempDir.resolve("ingredients");
        Files.createDirectories(ingDir);
        Files.write(ingDir.resolve("ing-bong-cai-xanh.jpg"), fakeJpeg(2600));

        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        int port = server.getAddress().getPort();
        String base = "http://127.0.0.1:" + port;

        server.createContext("/serper/images", ex -> {
            String json = mapper.writeValueAsString(java.util.Map.of(
                    "images", List.of(
                            java.util.Map.of(
                                    "imageUrl", "https://plus.unsplash.com/premium_photo.jpg",
                                    "domain", "plus.unsplash.com",
                                    "title", "Watermarked dragonfruit",
                                    "imageWidth", 800,
                                    "imageHeight", 600
                            ),
                            java.util.Map.of(
                                    "imageUrl", "https://cdn.example.com/sticker.png",
                                    "domain", "cdn.example.com",
                                    "title", "Dragon fruit transparent checkerboard",
                                    "imageWidth", 800,
                                    "imageHeight", 600
                            ),
                            java.util.Map.of(
                                    "imageUrl", base + "/img/thanhlong.jpg",
                                    "domain", "127.0.0.1",
                                    "title", "Quả thanh long ruột đỏ tươi ngon",
                                    "imageWidth", 800,
                                    "imageHeight", 600
                            )
                    )
            ));
            byte[] out = json.getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().set("Content-Type", "application/json; charset=UTF-8");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.createContext("/img/thanhlong.jpg", ex -> {
            byte[] out = fakeJpeg(4500);
            ex.getResponseHeaders().set("Content-Type", "image/jpeg");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        server.start();
        try (HttpClient client = HttpClient.newBuilder().followRedirects(HttpClient.Redirect.NEVER).build()) {
            RecipeImageService svc = new RecipeImageService(
                    tempDir.resolve("recipes"), mapper, client, "test-key", base + "/serper/images",
                    Duration.ofSeconds(3), base + "/wiki/", uri -> true
            );

            // Seeded canonical match works offline with 0 HTTP
            String broccoli = svc.resolveOrFetchIngredientPhoto("Bông cải xanh hữu cơ", "Rau củ", false);
            assertEquals("/api/fridge/images/ing-bong-cai-xanh.jpg", broccoli);

            // Leftover dish does not falsely map to raw broccoli/pork seed photo
            assertNull(svc.resolveOrFetchIngredientPhoto("Bông cải xanh xào còn dư", "Thức ăn thừa", false));

            // Unknown item fetches clean candidate from Serper and skips watermarked/transparent results
            String dragonFruit = svc.resolveOrFetchIngredientPhoto("Thanh long", "Trái cây", true);
            assertNotNull(dragonFruit);
            assertTrue(dragonFruit.startsWith("/api/fridge/images/"));
            String filename = dragonFruit.substring("/api/fridge/images/".length());
            assertTrue(svc.resolveIngredientImage(filename).isPresent());
        } finally {
            server.stop(0);
        }
    }
}
