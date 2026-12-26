package vn.smartcook.shopping;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.HttpServletRequest;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockMultipartFile;
import vn.smartcook.common.AiChatContext;
import vn.smartcook.common.AiController;
import vn.smartcook.common.AiProperties;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.nutrition.NutritionFoodService;
import vn.smartcook.nutrition.ThucPhamDinhDuong;
import vn.smartcook.nutrition.ThucPhamDinhDuongRepository;

class ShoppingAndKitchenLogicTest {

    private HttpServletRequest authReq(UUID accountId) {
        MockHttpServletRequest req = new MockHttpServletRequest();
        req.setAttribute("accountId", accountId);
        return req;
    }

    @Test
    void nutritionEstimateGrams_handlesGenericSpoonSliceCloveAndLemongrass() {
        ThucPhamDinhDuongRepository repo = mock(ThucPhamDinhDuongRepository.class);
        NutritionFoodService svc = new NutritionFoodService(repo);

        ThucPhamDinhDuong ginger = new ThucPhamDinhDuong();
        ginger.setNameVi("Gừng tươi");
        ginger.setDefaultUnit("nhánh");
        ginger.setServingWeightGrams(BigDecimal.valueOf(15));

        ThucPhamDinhDuong fishSauce = new ThucPhamDinhDuong();
        fishSauce.setNameVi("Nước mắm");
        fishSauce.setDefaultUnit("ml");
        fishSauce.setServingWeightGrams(BigDecimal.valueOf(100));

        assertEquals(15.0, svc.estimateGrams(1, "muỗng", fishSauce).grams());
        assertEquals(5.0, svc.estimateGrams(1, "muỗng cà phê", fishSauce).grams());
        assertEquals(3.0, svc.estimateGrams(1, "lát", ginger).grams());
        assertEquals(9.0, svc.estimateGrams(3, "lát", ginger).grams());
        assertEquals(4.0, svc.estimateGrams(1, "tép", null).grams());
        assertEquals(15.0, svc.estimateGrams(1, "cây", null).grams());
    }

    @Test
    void fridgeMatchingAndUnitConversion_avoidFalseSubstringsAndConvertSpoons() {
        assertFalse(FridgeController.matchesIngredientName("Cá", "Cà chua"));
        assertFalse(FridgeController.matchesIngredientName("Bơ", "Thịt bò"));
        assertFalse(FridgeController.matchesIngredientName("Ớt", "Tương ớt"));
        assertTrue(FridgeController.matchesIngredientName("Nước tương", "Xì dầu"));
        assertTrue(FridgeController.matchesIngredientName("Hành lá", "Hành hoa"));
        assertTrue(FridgeController.matchesIngredientName("Ức gà", "Gà"));

        BigDecimal ml = FridgeController.tryConvertToTargetUnit(
                BigDecimal.valueOf(2), "muỗng canh", "ml").orElseThrow();
        assertEquals(0, BigDecimal.valueOf(30).compareTo(ml.stripTrailingZeros()));

        BigDecimal tbsp = FridgeController.tryConvertToTargetUnit(
                BigDecimal.valueOf(3), "muỗng cà phê", "muỗng canh").orElseThrow();
        assertEquals(0, BigDecimal.ONE.compareTo(tbsp.stripTrailingZeros()));
    }

    @Test
    void addBoughtToFridge_mergesConvertibleExistingFridgeItem() {
        UUID uid = UUID.randomUUID();
        DiChoRepository shoppingRepo = mock(DiChoRepository.class);
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);

        DanhSachDiCho boughtChicken = new DanhSachDiCho();
        boughtChicken.setId(UUID.randomUUID());
        boughtChicken.setAccountId(uid);
        boughtChicken.setName("Thịt gà");
        boughtChicken.setAmount(BigDecimal.valueOf(500));
        boughtChicken.setUnit("g");
        boughtChicken.setBought(true);

        NguyenLieuTuLanh existing = new NguyenLieuTuLanh();
        existing.setId(UUID.randomUUID());
        existing.setAccountId(uid);
        existing.setName("Thịt gà");
        existing.setQuantity(BigDecimal.ONE);
        existing.setUnit("kg");
        existing.setExpiryDate(LocalDate.now().plusDays(2));

        when(shoppingRepo.findByAccountIdAndBoughtTrue(uid)).thenReturn(List.of(boughtChicken));
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(uid)).thenReturn(List.of(existing));
        when(fridgeRepo.save(any(NguyenLieuTuLanh.class))).thenAnswer(inv -> inv.getArgument(0));

        ShoppingController ctrl = new ShoppingController(shoppingRepo, fridgeRepo);
        Map<String, Object> res = ctrl.addBoughtToFridge(authReq(uid));

        assertEquals(1, res.get("addedCount"));
        assertEquals(0, BigDecimal.valueOf(1.5).compareTo(existing.getQuantity().stripTrailingZeros()));
        verify(fridgeRepo, times(1)).save(existing);
        verify(shoppingRepo, times(1)).deleteAll(List.of(boughtChicken));
    }

    @Test
    void aiChatAndCleaner_neverEmitRawMarkdownAsterisks() {
        Map<String, Object> ctx = Map.of(
                "fridge", List.of(Map.of("name", "Trứng gà", "quantity", 4, "unit", "quả", "daysLeft", 2)),
                "expiring", List.of("Trứng gà"),
                "budget", 500000,
                "members", 3
        );
        for (String q : List.of(
                "Hôm nay nên nấu món gì?",
                "Sơ chế cá",
                "Thay thế mật ong",
                "Cứu món quá mặn cháy",
                "Món theo ngân sách",
                "Thực đơn gia đình",
                "Xin chào"
        )) {
            String answer = AiChatContext.fallbackReply(q, ctx).answer();
            assertFalse(answer.contains("**"), "Answer contained ** for query: " + q);
        }

        String cleaned = GeminiVisionService.cleanAiChatText(
                "### Gợi ý món:\n* **Canh bí đỏ**: nấu 15-20 phút\n- **Trứng chiên**: nhanh gọn"
        );
        assertFalse(cleaned.contains("**"));
        assertFalse(cleaned.contains("###"));
        assertTrue(cleaned.contains("• Canh bí đỏ: nấu 15-20 phút"));
        assertTrue(cleaned.contains("• Trứng chiên: nhanh gọn"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void recognizeIngredients_classifiesFreshExpiringAndSpoiledItemsCorrectly() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");

        String aiJson = """
                {
                  "status": "completed",
                  "steps": [
                    {
                      "type": "model_output",
                      "content": [
                        {
                          "type": "text",
                          "text": "{\\"items\\":[{\\"name\\":\\"Cà rốt\\",\\"quantity\\":2,\\"unit\\":\\"củ\\",\\"category\\":\\"Rau củ\\",\\"shelfLifeDays\\":10,\\"freshnessStatus\\":\\"tuoi\\",\\"freshnessNote\\":\\"Củ cứng, màu cam tươi\\"},{\\"name\\":\\"Chuối\\",\\"quantity\\":3,\\"unit\\":\\"quả\\",\\"category\\":\\"Trái cây\\",\\"shelfLifeDays\\":1,\\"freshnessStatus\\":\\"sap_hong\\",\\"freshnessNote\\":\\"Vỏ có nhiều đốm nâu chín rục, nên dùng ngay\\"},{\\"name\\":\\"Bánh mì\\",\\"quantity\\":1,\\"unit\\":\\"ổ\\",\\"category\\":\\"Thực phẩm\\",\\"shelfLifeDays\\":0,\\"freshnessStatus\\":\\"hong\\",\\"freshnessNote\\":\\"Có mốc trắng ở rìa - không nên ăn\\"}]}"
                        }
                      ]
                    }
                  ]
                }
                """;

        GeminiVisionService svc = new GeminiVisionService(
                props, new ObjectMapper(), (url, headers, body) -> new GeminiVisionService.HttpResult(200, aiJson)
        );
        AiController controller = new AiController(props, svc);
        MockMultipartFile file = new MockMultipartFile(
                "image", "fridge.jpg", "image/jpeg", "fake-jpg-content".getBytes(StandardCharsets.UTF_8));
        ResponseEntity<Map<String, Object>> resp = controller.recognizeIngredients(file);

        assertEquals(HttpStatus.OK, resp.getStatusCode());
        Map<String, Object> body = resp.getBody();
        assertNotNull(body);
        assertEquals(1, body.get("freshCount"));
        assertEquals(1, body.get("expiringCount"));
        assertEquals(1, body.get("spoiledCount"));

        List<Map<String, Object>> items = (List<Map<String, Object>>) body.get("suggestedItems");
        assertEquals(3, items.size());
        assertEquals("tuoi", items.get(0).get("freshnessStatus"));
        assertEquals(true, items.get(0).get("edible"));
        assertEquals("sap_hong", items.get(1).get("freshnessStatus"));
        assertEquals(true, items.get(1).get("edible"));
        assertEquals("hong", items.get(2).get("freshnessStatus"));
        assertEquals(false, items.get(2).get("edible"));
    }
}
