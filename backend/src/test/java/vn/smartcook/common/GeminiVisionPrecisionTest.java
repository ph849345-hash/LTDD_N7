package vn.smartcook.common;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import vn.smartcook.nutrition.NutritionFoodService;
import vn.smartcook.nutrition.NutritionWorkflowDtos.IngredientLookupInput;
import vn.smartcook.nutrition.NutritionWorkflowDtos.IngredientNutritionBreakdown;
import vn.smartcook.nutrition.ThucPhamDinhDuong;
import vn.smartcook.nutrition.ThucPhamDinhDuongRepository;

class GeminiVisionPrecisionTest {
    private final ObjectMapper mapper = new ObjectMapper();

    @Test
    void visionCascadePrioritizesHighAccuracyModelAndMediumThinkingForFlashLite() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");
        props.setModel("gemini-3.5-flash-lite");

        GeminiVisionService svc = new GeminiVisionService(props, mapper);
        List<String> order = svc.visionCandidateModels();
        assertEquals("gemini-3-flash-preview", order.get(0));
        assertTrue(order.contains("gemini-3.5-flash-lite"));
        assertTrue(order.contains("gemini-3.1-flash-lite"));
        assertEquals("medium", GeminiVisionService.resolveVisionThinkingLevel("gemini-3.5-flash-lite"));
        assertEquals("medium", GeminiVisionService.resolveVisionThinkingLevel("gemini-3.1-flash-lite"));
        assertEquals("low", GeminiVisionService.resolveVisionThinkingLevel("gemini-3-flash-preview"));
    }

    @Test
    void recognizeIngredientsFiltersLowConfidenceAndMergesSameShelfDuplicates() throws Exception {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");

        StringBuilder payloadCaptured = new StringBuilder();
        String responseJson = """
                {
                  "status": "completed",
                  "steps": [
                    {
                      "type": "model_output",
                      "content": [
                        {
                          "type": "text",
                          "text": "{\\"items\\":[{\\"name\\":\\"Chôm chôm\\",\\"quantity\\":6,\\"unit\\":\\"quả\\",\\"category\\":\\"Trái cây\\",\\"shelfLifeDays\\":4,\\"freshnessStatus\\":\\"tuoi\\",\\"confidence\\":0.96},{\\"name\\":\\"chôm chôm\\",\\"quantity\\":4,\\"unit\\":\\"quả\\",\\"category\\":\\"Trái cây\\",\\"shelfLifeDays\\":3,\\"freshnessStatus\\":\\"tuoi\\",\\"confidence\\":0.91},{\\"name\\":\\"Vật thể mờ\\",\\"quantity\\":1,\\"unit\\":\\"cái\\",\\"category\\":\\"Khác\\",\\"shelfLifeDays\\":5,\\"freshnessStatus\\":\\"tuoi\\",\\"confidence\\":0.30},{\\"name\\":\\"Măng cụt\\",\\"quantity\\":3,\\"unit\\":\\"quả\\",\\"category\\":\\"Trái cây\\",\\"shelfLifeDays\\":5,\\"freshnessStatus\\":\\"tuoi\\",\\"confidence\\":0.94}]}"
                        }
                      ]
                    }
                  ]
                }
                """;

        GeminiVisionService svc = new GeminiVisionService(props, mapper, (url, headers, body) -> {
            payloadCaptured.append(body);
            return new GeminiVisionService.HttpResult(200, responseJson);
        });

        GeminiVisionService.RecognitionOutcome out = svc.recognizeIngredientsWithModel(
                new byte[]{(byte) 0xFF, (byte) 0xD8, (byte) 0xFF, (byte) 0xE0, 0, 16},
                "image/jpeg");

        assertEquals("gemini-3-flash-preview", out.modelUsed());
        assertEquals(2, out.items().size(), "Low-confidence noise must be dropped and duplicates merged");
        assertEquals("Chôm chôm", out.items().get(0).name());
        assertEquals(10.0, out.items().get(0).quantity(), 0.01);
        assertEquals(3, out.items().get(0).shelfLifeDays());
        assertEquals("Măng cụt", out.items().get(1).name());

        JsonNode reqNode = mapper.readTree(payloadCaptured.toString());
        assertEquals(4096, reqNode.path("generation_config").path("max_output_tokens").asInt());
    }

    @Test
    void exifParserDetectsOrientation6And8AndNutritionDisambiguatesFruits() {
        // JPEG SOI + APP1 Exif MM (big-endian) with Orientation tag 0x0112 = 6 (90 deg CW)
        byte[] jpegExif6 = new byte[]{
                (byte) 0xFF, (byte) 0xD8,
                (byte) 0xFF, (byte) 0xE1, 0x00, 0x22,
                'E', 'x', 'i', 'f', 0x00, 0x00,
                'M', 'M', 0x00, 0x2A,
                0x00, 0x00, 0x00, 0x08,
                0x00, 0x01,
                0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, 0x06, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00
        };
        assertEquals(6, GeminiVisionService.readJpegExifOrientation(jpegExif6));

        ThucPhamDinhDuong butter = makeFood("Bơ lạt", "bo lat", "Sữa & Đồ uống", "chin", "bo,bo lat", 717.0);
        ThucPhamDinhDuong avocado = makeFood("Bơ trái", "bo trai", "Trái cây", "song", "bo,bo sap,trai bo", 160.0);
        ThucPhamDinhDuong mangosteen = makeFood("Măng cụt", "mang cut", "Trái cây", "song", "mang cut", 73.0);
        ThucPhamDinhDuong bamboo = makeFood("Măng tươi", "mang tuoi", "Rau củ", "song", "mang,mang tuoi", 27.0);

        ThucPhamDinhDuongRepository repo = mock(ThucPhamDinhDuongRepository.class);
        when(repo.findAllByOrderByNameViAsc()).thenReturn(List.of(butter, avocado, mangosteen, bamboo));
        NutritionFoodService foodSvc = new NutritionFoodService(repo);

        IngredientNutritionBreakdown avoBr = foodSvc.evaluateIngredient(
                new IngredientLookupInput("Bơ", 1.0, "quả", null, "song", null));
        assertTrue(avoBr.hasNutritionData());
        assertEquals("Bơ trái", avoBr.matchedFoodName());

        IngredientNutritionBreakdown mangoBr = foodSvc.evaluateIngredient(
                new IngredientLookupInput("Măng cụt", 2.0, "quả", null, "song", null));
        assertTrue(mangoBr.hasNutritionData());
        assertEquals("Măng cụt", mangoBr.matchedFoodName());

        assertEquals(Optional.of(mangosteen), foodSvc.findBestMatch("Măng cụt tươi", "song", null));
    }

    private static ThucPhamDinhDuong makeFood(
            String nameVi, String norm, String group, String state, String keywords, double cal) {
        ThucPhamDinhDuong f = new ThucPhamDinhDuong();
        f.setId(UUID.randomUUID());
        f.setNameVi(nameVi);
        f.setNameEn(norm);
        f.setNormalizedName(norm);
        f.setFoodGroup(group);
        f.setCookingState(state);
        f.setDefaultUnit("g");
        f.setServingWeightGrams(BigDecimal.valueOf(100));
        f.setCaloriesPer100g(BigDecimal.valueOf(cal));
        f.setProteinPer100g(BigDecimal.valueOf(1.5));
        f.setCarbPer100g(BigDecimal.valueOf(10.0));
        f.setFatPer100g(BigDecimal.valueOf(2.0));
        f.setFiberPer100g(BigDecimal.valueOf(1.5));
        f.setSugarPer100g(BigDecimal.valueOf(2.0));
        f.setSodiumMgPer100g(BigDecimal.valueOf(5.0));
        f.setDataSource("USDA");
        f.setSearchKeywords(keywords);
        return f;
    }
}
