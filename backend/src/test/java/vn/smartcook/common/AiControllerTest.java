package vn.smartcook.common;

import static org.junit.jupiter.api.Assertions.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockMultipartFile;

class AiControllerTest {

    private final ObjectMapper mapper = new ObjectMapper();

    @Test
    void recognizeIngredients_failsClearlyWhenApiKeyMissingInsteadOfReturningFakeItems() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("");

        GeminiVisionService service = new GeminiVisionService(props, mapper, (u, h, b) -> {
            fail("Should not call external AI when API key is missing");
            return null;
        });
        AiController controller = new AiController(props, service);

        MockMultipartFile file = new MockMultipartFile(
                "image", "fridge.jpg", "image/jpeg", new byte[] {1, 2, 3, 4});
        ResponseEntity<Map<String, Object>> resp = controller.recognizeIngredients(file);

        assertEquals(HttpStatus.SERVICE_UNAVAILABLE, resp.getStatusCode());
        assertNotNull(resp.getBody());
        assertTrue(resp.getBody().get("message").toString().contains("AI_API_KEY"));
        assertNull(resp.getBody().get("suggestedItems"));
    }

    @Test
    void recognizeIngredients_rejectsMissingOrEmptyImage() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");
        AiController controller = new AiController(props, new GeminiVisionService(props, mapper));

        ResponseEntity<Map<String, Object>> missing = controller.recognizeIngredients(null);
        assertEquals(HttpStatus.BAD_REQUEST, missing.getStatusCode());

        MockMultipartFile empty = new MockMultipartFile("image", "empty.jpg", "image/jpeg", new byte[0]);
        ResponseEntity<Map<String, Object>> emptyResp = controller.recognizeIngredients(empty);
        assertEquals(HttpStatus.BAD_REQUEST, emptyResp.getStatusCode());
    }

    @Test
    @SuppressWarnings("unchecked")
    void recognizeIngredients_parsesRealGeminiInteractionsJsonForTomatoBananaAndEggs() throws Exception {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-gemini-key");
        props.setModel("gemini-4-hydrogen");

        AtomicReference<String> sentUrl = new AtomicReference<>();
        AtomicReference<String> sentApiKeyHeader = new AtomicReference<>();
        AtomicReference<String> sentRevisionHeader = new AtomicReference<>();

        String geminiJson = """
                {
                  "status": "completed",
                  "steps": [
                    {
                      "type": "model_output",
                      "content": [
                        {
                          "type": "text",
                          "text": "{\\"items\\":[{\\"name\\":\\"Cà chua\\",\\"quantity\\":1,\\"unit\\":\\"quả\\",\\"category\\":\\"Rau củ\\",\\"shelfLifeDays\\":5},{\\"name\\":\\"Chuối\\",\\"quantity\\":1,\\"unit\\":\\"quả\\",\\"category\\":\\"Trái cây\\",\\"shelfLifeDays\\":4},{\\"name\\":\\"Trứng gà\\",\\"quantity\\":3,\\"unit\\":\\"quả\\",\\"category\\":\\"Thực phẩm\\",\\"shelfLifeDays\\":14}]}"
                        }
                      ]
                    }
                  ]
                }
                """;

        GeminiVisionService service = new GeminiVisionService(props, mapper, (url, headers, body) -> {
            sentUrl.set(url);
            sentApiKeyHeader.set(headers.get("x-goog-api-key"));
            sentRevisionHeader.set(headers.get("Api-Revision"));
            assertTrue(body.contains("\"type\":\"image\""));
            assertTrue(body.contains("\"mime_type\":\"image/png\""));
            return new GeminiVisionService.HttpResult(200, geminiJson);
        });
        AiController controller = new AiController(props, service);

        MockMultipartFile file = new MockMultipartFile(
                "image", "items.png", "image/png", "png-bytes".getBytes(StandardCharsets.UTF_8));
        ResponseEntity<Map<String, Object>> resp = controller.recognizeIngredients(file);

        assertEquals(HttpStatus.OK, resp.getStatusCode());
        assertEquals("https://generativelanguage.googleapis.com/v1beta/interactions", sentUrl.get());
        assertEquals("test-gemini-key", sentApiKeyHeader.get());
        assertEquals("2026-05-20", sentRevisionHeader.get());

        Map<String, Object> body = resp.getBody();
        assertNotNull(body);
        assertEquals(3, body.get("detectedCount"));
        List<Map<String, Object>> items = (List<Map<String, Object>>) body.get("suggestedItems");
        assertEquals("Cà chua", items.get(0).get("name"));
        assertEquals(1.0, items.get(0).get("quantity"));
        assertEquals("Chuối", items.get(1).get("name"));
        assertEquals(1.0, items.get(1).get("quantity"));
        assertEquals("Trứng gà", items.get(2).get("name"));
        assertEquals(3.0, items.get(2).get("quantity"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void recognizeIngredients_supportsGenerateContentEndpointAndEmptyArray() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");
        props.setProviderUrl("https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent");
        props.setModel("gemini-3.8-flash");

        String classicResp = """
                {
                  "candidates": [
                    {
                      "content": {
                        "parts": [
                          { "text": "```json\\n{\\"items\\": []}\\n```" }
                        ]
                      }
                    }
                  ]
                }
                """;

        AtomicReference<String> sentUrl = new AtomicReference<>();
        GeminiVisionService service = new GeminiVisionService(props, mapper, (url, headers, body) -> {
            sentUrl.set(url);
            assertTrue(body.contains("\"inline_data\""));
            return new GeminiVisionService.HttpResult(200, classicResp);
        });
        AiController controller = new AiController(props, service);

        MockMultipartFile file = new MockMultipartFile(
                "image", "empty_table.jpg", "image/jpeg", new byte[] {9, 8, 7});
        ResponseEntity<Map<String, Object>> resp = controller.recognizeIngredients(file);

        assertEquals(HttpStatus.OK, resp.getStatusCode());
        assertEquals(
                "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent",
                sentUrl.get());
        assertEquals(0, resp.getBody().get("detectedCount"));
        assertTrue(((List<Object>) resp.getBody().get("suggestedItems")).isEmpty());
    }

    @Test
    @SuppressWarnings("unchecked")
    void recognizeIngredients_fallsBackToSecondaryModelOn503Overload() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");
        props.setModel("gemini-4-hydrogen");

        java.util.List<String> attemptedBodies = new java.util.ArrayList<>();
        GeminiVisionService service = new GeminiVisionService(props, mapper, (url, headers, body) -> {
            attemptedBodies.add(body);
            if (attemptedBodies.size() == 1) {
                return new GeminiVisionService.HttpResult(
                        503, "{\"error\":{\"message\":\"high demand\"}}");
            }
            return new GeminiVisionService.HttpResult(
                    200,
                    "{\"steps\":[{\"type\":\"model_output\",\"content\":[{\"type\":\"text\",\"text\":\"{\\\"items\\\":[{\\\"name\\\":\\\"Cà chua\\\",\\\"quantity\\\":1,\\\"unit\\\":\\\"quả\\\",\\\"category\\\":\\\"Rau củ\\\",\\\"shelfLifeDays\\\":5}]}\"}]}]}");
        });
        AiController controller = new AiController(props, service);

        MockMultipartFile file = new MockMultipartFile("image", "tomato.jpg", "image/jpeg", new byte[] {1, 2});
        ResponseEntity<Map<String, Object>> resp = controller.recognizeIngredients(file);

        assertEquals(HttpStatus.OK, resp.getStatusCode());
        assertEquals(2, attemptedBodies.size());
        assertEquals("Google Gemini (gemini-3.5-flash-lite)", resp.getBody().get("provider"));
        List<Map<String, Object>> items = (List<Map<String, Object>>) resp.getBody().get("suggestedItems");
        assertEquals(1, items.size());
        assertEquals("Cà chua", items.get(0).get("name"));
    }

    @Test
    void recognizeIngredients_detectsPngMagicBytesEvenWhenFlutterWebSendsOctetStream() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");
        props.setModel("gemini-3.5-flash-lite");

        AtomicReference<String> sentBody = new AtomicReference<>();
        GeminiVisionService service = new GeminiVisionService(props, mapper, (url, headers, body) -> {
            sentBody.set(body);
            return new GeminiVisionService.HttpResult(
                    200,
                    "{\"steps\":[{\"type\":\"model_output\",\"content\":[{\"type\":\"text\",\"text\":\"{\\\"items\\\":[]}\"}]}]}");
        });
        AiController controller = new AiController(props, service);

        byte[] pngHeader = new byte[] {(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0};
        MockMultipartFile file = new MockMultipartFile("image", "upload.png", "application/octet-stream", pngHeader);
        ResponseEntity<Map<String, Object>> resp = controller.recognizeIngredients(file);

        assertEquals(HttpStatus.OK, resp.getStatusCode());
        assertTrue(sentBody.get().contains("\"mime_type\":\"image/png\""));
        assertTrue(sentBody.get().contains("\"thinking_level\":\"minimal\""));
        assertTrue(sentBody.get().contains("\"max_output_tokens\":2048"));
    }

    @Test
    void recognizeIngredients_retriesPrimaryOnTransientIoExceptionAndFallsBackOnTruncatedJson() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");
        props.setModel("gemini-3.5-flash-lite");

        java.util.List<String> attempts = new java.util.ArrayList<>();
        GeminiVisionService service = new GeminiVisionService(props, mapper, (url, headers, body) -> {
            attempts.add(body);
            if (attempts.size() == 1) {
                throw new java.io.IOException("GOAWAY received");
            }
            if (attempts.size() == 2) {
                return new GeminiVisionService.HttpResult(
                        200,
                        "{\"steps\":[{\"type\":\"model_output\",\"content\":[{\"type\":\"text\",\"text\":\"{\\\"items\\\":[{\\\"name\\\":\\\"Cà chua\\\"\"}]}]}");
            }
            return new GeminiVisionService.HttpResult(
                    200,
                    "{\"steps\":[{\"type\":\"model_output\",\"content\":[{\"type\":\"text\",\"text\":\"{\\\"items\\\":[{\\\"name\\\":\\\"Trứng gà\\\",\\\"quantity\\\":3,\\\"unit\\\":\\\"quả\\\",\\\"category\\\":\\\"Thực phẩm\\\",\\\"shelfLifeDays\\\":10}]}\"}]}]}");
        });
        AiController controller = new AiController(props, service);

        MockMultipartFile file = new MockMultipartFile("image", "fridge.jpg", "image/jpeg", new byte[] {1, 2, 3});
        ResponseEntity<Map<String, Object>> resp = controller.recognizeIngredients(file);

        assertEquals(HttpStatus.OK, resp.getStatusCode());
        assertEquals(3, attempts.size());
        assertEquals("Google Gemini (gemini-3.1-flash-lite)", resp.getBody().get("provider"));
        assertEquals(1, resp.getBody().get("detectedCount"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void chat_usesLiveGeminiWithHistoryAndDietsAndExposesProviderMetadata() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");
        props.setModel("gemini-3.5-flash-lite");

        AtomicReference<String> sentPayload = new AtomicReference<>();
        java.util.concurrent.atomic.AtomicInteger calls = new java.util.concurrent.atomic.AtomicInteger();
        GeminiVisionService service = new GeminiVisionService(props, mapper, (url, headers, body) -> {
            sentPayload.set(body);
            if (calls.incrementAndGet() == 1) {
                throw new java.io.IOException("transient reset");
            }
            return new GeminiVisionService.HttpResult(
                    200,
                    "{\"steps\":[{\"type\":\"model_output\",\"content\":[{\"type\":\"text\",\"text\":\"**Món gợi ý:**\\n* Trứng hấp cà chua: 15 phút, ít dầu mỡ.\"}]}]}");
        });
        AiController controller = new AiController(props, service);

        Map<String, Object> ctx = Map.of(
                "fridge", List.of(Map.of("name", "Trứng gà", "quantity", 4, "unit", "quả", "daysLeft", 2)),
                "diets", List.of("Ít dầu"),
                "likes", List.of("Thanh đạm"),
                "members", 2);
        List<Map<String, String>> history = List.of(
                Map.of("role", "user", "text", "Tối nay nhà có trứng gà"),
                Map.of("role", "ai", "text", "Bạn có thể làm trứng hấp hoặc canh trứng cà chua."));

        ResponseEntity<Map<String, Object>> resp = controller.chat(
                new AiController.ChatRequest("Làm chi tiết món đầu tiên giúp mình", ctx, history));

        assertEquals(HttpStatus.OK, resp.getStatusCode());
        assertEquals(2, calls.get());
        assertEquals("gemini", resp.getBody().get("provider"));
        assertEquals("gemini-3.5-flash-lite", resp.getBody().get("model"));
        assertTrue(sentPayload.get().contains("Ít dầu"));
        assertTrue(sentPayload.get().contains("Thanh đạm"));
        assertTrue(sentPayload.get().contains("Tối nay nhà có trứng gà"));
        assertFalse(resp.getBody().get("reply").toString().contains("**"));
        assertTrue(resp.getBody().get("richReply").toString().contains("**Món gợi ý:**"));
        assertTrue(resp.getBody().get("reply").toString().contains("• Trứng hấp cà chua"));
        assertFalse(((List<String>) resp.getBody().get("suggestions")).isEmpty());
    }

    @Test
    @SuppressWarnings("unchecked")
    void chat_comfortsEmotionalMessagesWithoutForcingUnsolicitedRecipeOrFridgeContext() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");
        props.setModel("gemini-3.5-flash-lite");

        AtomicReference<String> sentPayload = new AtomicReference<>();
        GeminiVisionService service = new GeminiVisionService(props, mapper, (url, headers, body) -> {
            sentPayload.set(body);
            return new GeminiVisionService.HttpResult(
                    200,
                    "{\"steps\":[{\"type\":\"model_output\",\"content\":[{\"type\":\"text\",\"text\":\"Mình rất hiểu cảm giác của bạn lúc này. Hôm nay có chuyện gì làm bạn buồn vậy, kể mình nghe nhé.\"}]}]}");
        });
        AiController controller = new AiController(props, service);

        Map<String, Object> ctx = Map.of(
                "fridge", List.of(),
                "budget", 500000,
                "members", 2,
                "dislikes", List.of("Thịt mỡ", "Nội tạng"));

        ResponseEntity<Map<String, Object>> resp = controller.chat(
                new AiController.ChatRequest("hôm nay tôi buồn", ctx, List.of()));

        assertEquals(HttpStatus.OK, resp.getStatusCode());
        assertEquals("gemini", resp.getBody().get("provider"));
        assertFalse(sentPayload.get().contains("500.000đ"));
        assertFalse(sentPayload.get().contains("Thịt mỡ"));
        assertFalse(sentPayload.get().contains("Định lượng nguyên liệu"));
        assertTrue(sentPayload.get().contains("TUYỆT ĐỐI KHÔNG tự ý gợi ý món nấu"));
        List<String> suggestions = (List<String>) resp.getBody().get("suggestions");
        assertTrue(suggestions.stream().noneMatch(s -> s.contains("món 1")));
    }

    @Test
    void uploadChatImage_persistsAndServesImageSafely() throws Exception {
        AiProperties props = new AiProperties();
        AiController controller = new AiController(props, new GeminiVisionService(props, mapper));

        MockHttpServletRequest req = new MockHttpServletRequest();
        req.setAttribute("accountId", UUID.randomUUID());
        byte[] sampleBytes = new byte[] {(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 5, 6, 7};
        MockMultipartFile file = new MockMultipartFile("image", "dish.png", "image/png", sampleBytes);

        Map<String, Object> uploaded = controller.uploadChatImage(file, null, req);
        String url = uploaded.get("imageUrl").toString();
        assertTrue(url.startsWith("/api/ai/media/"));

        String fname = url.substring("/api/ai/media/".length());
        try {
            ResponseEntity<Resource> media = controller.serveChatMedia(fname);
            assertEquals(HttpStatus.OK, media.getStatusCode());
            assertNotNull(media.getBody());
            assertArrayEquals(sampleBytes, media.getBody().getContentAsByteArray());
        } finally {
            Files.deleteIfExists(AiController.AI_CHAT_UPLOAD_DIR.resolve(fname));
        }
    }
}
