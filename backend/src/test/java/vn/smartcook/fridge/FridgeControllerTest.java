package vn.smartcook.fridge;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.net.http.HttpClient;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.LocalDate;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.mock.web.MockHttpServletRequest;
import vn.smartcook.common.AiProperties;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.notification.NotificationController;
import vn.smartcook.notification.ThongBao;
import vn.smartcook.notification.ThongBaoRepository;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.NguyenLieuCongThuc;
import vn.smartcook.recipe.RecipeImageService;

class FridgeControllerTest {

    private MockHttpServletRequest authReq(UUID accountId) {
        MockHttpServletRequest req = new MockHttpServletRequest();
        req.setAttribute("accountId", accountId);
        return req;
    }

    private NguyenLieuTuLanh makeFridgeItem(
            UUID accountId, String name, double qty, String unit, String category, LocalDate purchased, LocalDate expiry) {
        NguyenLieuTuLanh item = new NguyenLieuTuLanh();
        item.setId(UUID.randomUUID());
        item.setAccountId(accountId);
        item.setName(name);
        item.setQuantity(BigDecimal.valueOf(qty));
        item.setUnit(unit);
        item.setCategory(category);
        item.setPurchasedDate(purchased);
        item.setExpiryDate(expiry);
        return item;
    }

    @Test
    void createAndUpdate_persistCategoryPurchasedDateAndExpiryDate() {
        UUID uid = UUID.randomUUID();
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        GeminiVisionService ai = new GeminiVisionService(new AiProperties(), new ObjectMapper());
        when(fridgeRepo.save(any(NguyenLieuTuLanh.class))).thenAnswer(inv -> {
            NguyenLieuTuLanh e = inv.getArgument(0);
            if (e.getId() == null) e.setId(UUID.randomUUID());
            return e;
        });

        FridgeController ctrl = new FridgeController(fridgeRepo, recipeRepo, ai);
        LocalDate bought = LocalDate.now().minusDays(1);
        LocalDate exp = LocalDate.now().plusDays(4);

        Map<String, Object> created = ctrl.create(
                new FridgeController.IngredientRequest(
                        "Chuối", BigDecimal.valueOf(2), "trái", "Trái cây", bought, exp, "/api/uploads/chuoi-custom.jpg"),
                authReq(uid)
        );
        FridgeController.FridgeDto dto = (FridgeController.FridgeDto) created.get("item");
        assertEquals("Chuối", dto.name());
        assertEquals("Trái cây", dto.category());
        assertEquals(bought, dto.purchasedDate());
        assertEquals(exp, dto.expiryDate());
        assertEquals(4L, dto.daysLeft());
        assertEquals("fresh", dto.status());
        assertEquals("/api/uploads/chuoi-custom.jpg", dto.imageUrl());
        assertEquals("Thức ăn thừa", FridgeController.inferCategory("Thịt kho tàu còn dư"));
        assertEquals("Rau củ", FridgeController.inferCategory("Cần ô"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void consumeAfterCooking_deductsAndRemovesDepletedItemsWithUnitConversion() {
        UUID uid = UUID.randomUUID();
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        GeminiVisionService ai = new GeminiVisionService(new AiProperties(), new ObjectMapper());

        NguyenLieuTuLanh eggs = makeFridgeItem(uid, "Trứng gà", 3, "quả", "Thực phẩm", LocalDate.now(), LocalDate.now().plusDays(5));
        NguyenLieuTuLanh chicken = makeFridgeItem(uid, "Thịt gà", 1, "kg", "Thịt & Hải sản", LocalDate.now(), LocalDate.now().plusDays(2));
        NguyenLieuTuLanh tomato = makeFridgeItem(uid, "Cà chua", 1, "quả", "Rau củ", LocalDate.now(), LocalDate.now().plusDays(1));

        List<NguyenLieuTuLanh> db = new ArrayList<>(List.of(tomato, chicken, eggs));
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(uid)).thenAnswer(inv -> new ArrayList<>(db));
        when(fridgeRepo.save(any(NguyenLieuTuLanh.class))).thenAnswer(inv -> inv.getArgument(0));
        doAnswer(inv -> {
            NguyenLieuTuLanh target = inv.getArgument(0);
            db.removeIf(i -> i.getId().equals(target.getId()));
            return null;
        }).when(fridgeRepo).delete(any(NguyenLieuTuLanh.class));

        FridgeController ctrl = new FridgeController(fridgeRepo, recipeRepo, ai);
        Map<String, Object> res = ctrl.consumeAfterCooking(
                new FridgeController.ConsumeRequest(
                        null,
                        null,
                        List.of(
                                new FridgeController.UsedIngredient("Trứng gà", BigDecimal.valueOf(2), "quả"),
                                new FridgeController.UsedIngredient("Thịt gà", BigDecimal.valueOf(250), "g"),
                                new FridgeController.UsedIngredient("Cà chua", BigDecimal.valueOf(1), "quả")
                        )
                ),
                authReq(uid)
        );

        assertEquals(2, res.get("updatedCount"));
        assertEquals(1, res.get("removedCount"));
        assertEquals(0, BigDecimal.valueOf(1).compareTo(eggs.getQuantity()));
        assertEquals(0, new BigDecimal("0.75").compareTo(chicken.getQuantity()));
        List<FridgeController.FridgeDto> remaining = (List<FridgeController.FridgeDto>) res.get("items");
        assertEquals(2, remaining.size());
    }

    @Test
    @SuppressWarnings("unchecked")
    void suggestRecipes_prioritizesExpiringIngredientsOverNonExpiring() {
        UUID uid = UUID.randomUUID();
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        GeminiVisionService ai = new GeminiVisionService(new AiProperties(), new ObjectMapper());

        NguyenLieuTuLanh expiringTomato = makeFridgeItem(uid, "Cà chua", 2, "quả", "Rau củ", LocalDate.now(), LocalDate.now().plusDays(1));
        NguyenLieuTuLanh freshChicken = makeFridgeItem(uid, "Thịt gà", 500, "g", "Thịt & Hải sản", LocalDate.now(), LocalDate.now().plusDays(10));
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(uid)).thenReturn(List.of(expiringTomato, freshChicken));

        CongThuc freshRecipe = new CongThuc();
        freshRecipe.setId(UUID.randomUUID());
        freshRecipe.setName("Gà luộc");
        freshRecipe.setCategory("Món chính");
        freshRecipe.setMinutes(20);
        freshRecipe.setDifficulty("Dễ");
        freshRecipe.setCost(50000);
        freshRecipe.setDescription("desc");
        NguyenLieuCongThuc ing1 = new NguyenLieuCongThuc();
        ing1.setName("Thịt gà");
        ing1.setAmount(BigDecimal.valueOf(300));
        ing1.setUnit("g");
        freshRecipe.setIngredients(List.of(ing1));

        CongThuc expiringRecipe = new CongThuc();
        expiringRecipe.setId(UUID.randomUUID());
        expiringRecipe.setName("Trứng sốt cà chua");
        expiringRecipe.setCategory("Món chính");
        expiringRecipe.setMinutes(15);
        expiringRecipe.setDifficulty("Dễ");
        expiringRecipe.setCost(30000);
        expiringRecipe.setDescription("desc");
        NguyenLieuCongThuc ing2 = new NguyenLieuCongThuc();
        ing2.setName("Cà chua");
        ing2.setAmount(BigDecimal.valueOf(2));
        ing2.setUnit("quả");
        expiringRecipe.setIngredients(List.of(ing2));

        when(recipeRepo.findAll()).thenReturn(List.of(freshRecipe, expiringRecipe));

        FridgeController ctrl = new FridgeController(fridgeRepo, recipeRepo, ai);
        Map<String, Object> res = ctrl.suggestRecipes(true, false, authReq(uid));

        List<Map<String, Object>> suggestions = (List<Map<String, Object>>) res.get("suggestions");
        assertEquals(2, suggestions.size());
        assertEquals("Trứng sốt cà chua", suggestions.get(0).get("name"));
        assertEquals("Ưu tiên dùng nguyên liệu sắp hết hạn", suggestions.get(0).get("badge"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void generateLeftoverIdeas_suggestsDishesForBananaEggsTomato() {
        UUID uid = UUID.randomUUID();
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        GeminiVisionService ai = new GeminiVisionService(new AiProperties(), new ObjectMapper());

        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(uid)).thenReturn(List.of(
                makeFridgeItem(uid, "Chuối", 1, "trái", "Trái cây", LocalDate.now(), LocalDate.now().plusDays(1)),
                makeFridgeItem(uid, "Trứng gà", 3, "quả", "Thực phẩm", LocalDate.now(), LocalDate.now().plusDays(7)),
                makeFridgeItem(uid, "Cà chua", 1, "trái", "Rau củ", LocalDate.now(), LocalDate.now().plusDays(4))
        ));

        FridgeController ctrl = new FridgeController(fridgeRepo, recipeRepo, ai);
        Map<String, Object> res = ctrl.generateLeftoverIdeas(authReq(uid));
        List<Map<String, Object>> ideas = (List<Map<String, Object>>) res.get("ideas");
        assertTrue(ideas.size() >= 2);
    }

    @Test
    void notificationController_generatesRealExpiryAlertFromFridgeItems() {
        UUID uid = UUID.randomUUID();
        ThongBaoRepository notifRepo = mock(ThongBaoRepository.class);
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);

        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(uid)).thenReturn(List.of(
                makeFridgeItem(uid, "Chuối", 1, "trái", "Trái cây", LocalDate.now(), LocalDate.now().plusDays(1))
        ));
        List<ThongBao> stored = new ArrayList<>();
        when(notifRepo.findByAccountIdOrderByCreatedAtDesc(uid)).thenAnswer(inv -> new ArrayList<>(stored));
        when(notifRepo.saveAll(anyList())).thenAnswer(inv -> {
            List<ThongBao> incoming = inv.getArgument(0);
            for (ThongBao tb : incoming) {
                tb.setId(UUID.randomUUID());
                stored.add(tb);
            }
            return incoming;
        });

        NotificationController ctrl = new NotificationController(notifRepo, fridgeRepo);
        Map<String, Object> first = ctrl.listNotifications(authReq(uid));
        Map<String, Object> second = ctrl.listNotifications(authReq(uid));

        assertEquals(1, ((List<?>) first.get("notifications")).size());
        assertEquals(1, ((List<?>) second.get("notifications")).size());
        assertTrue(stored.get(0).getContent().contains("Chuối"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void listBackfillsMissingRealIngredientPhotoAndServesOverFridgeImagesEndpoint(@TempDir Path tempDir) throws Exception {
        UUID uid = UUID.randomUUID();
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        GeminiVisionService ai = new GeminiVisionService(new AiProperties(), new ObjectMapper());

        Path ingredientsDir = tempDir.resolve("ingredients");
        Files.createDirectories(ingredientsDir);
        byte[] dummyJpg = new byte[2400];
        dummyJpg[0] = (byte) 0xFF;
        dummyJpg[1] = (byte) 0xD8;
        dummyJpg[2] = (byte) 0xFF;
        dummyJpg[3] = (byte) 0xE0;
        Arrays.fill(dummyJpg, 4, dummyJpg.length, (byte) 0x2B);
        Files.write(ingredientsDir.resolve("ing-dau-tay.jpg"), dummyJpg);

        try (HttpClient client = HttpClient.newHttpClient()) {
            RecipeImageService imageService = new RecipeImageService(
                    tempDir.resolve("recipes"),
                    new ObjectMapper(),
                    client,
                    "",
                    "https://google.serper.dev/images",
                    Duration.ofSeconds(3),
                    "https://vi.wikipedia.org/api/rest_v1/page/summary/",
                    uri -> false
            );

            NguyenLieuTuLanh strawberry = makeFridgeItem(
                    uid, "Dâu tây", 1, "hộp", "Trái cây", LocalDate.now(), LocalDate.now().plusDays(3));
            assertNull(strawberry.getImageUrl());
            when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(uid)).thenReturn(List.of(strawberry));
            when(fridgeRepo.save(any(NguyenLieuTuLanh.class))).thenAnswer(inv -> inv.getArgument(0));

            FridgeController ctrl = new FridgeController(fridgeRepo, recipeRepo, ai);
            ctrl.setRecipeImageService(imageService);

            Map<String, Object> res = ctrl.list(authReq(uid));
            List<FridgeController.FridgeDto> dtos = (List<FridgeController.FridgeDto>) res.get("items");
            assertEquals(1, dtos.size());
            assertEquals("/api/fridge/images/ing-dau-tay.jpg", dtos.get(0).imageUrl());
            verify(fridgeRepo, times(1)).save(strawberry);

            FridgeImageController imgCtrl = new FridgeImageController(imageService);
            var imgResp = imgCtrl.serveIngredientImage("ing-dau-tay.jpg");
            assertEquals(200, imgResp.getStatusCode().value());
        }
    }
}
