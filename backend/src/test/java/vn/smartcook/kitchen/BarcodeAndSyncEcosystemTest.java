package vn.smartcook.kitchen;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import java.io.OutputStream;
import java.math.BigDecimal;
import java.net.InetSocketAddress;
import java.net.http.HttpClient;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.time.Duration;
import java.time.LocalDate;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;
import vn.smartcook.common.AiProperties;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.recipe.BuocNau;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.RecipeImageService;
import vn.smartcook.shopping.DanhSachDiCho;
import vn.smartcook.shopping.DiChoRepository;

class BarcodeAndSyncEcosystemTest {

    @Test
    void barcodeLookupUsesLocalCacheAndFallsBackToOpenFoodFactsAndValidatesChecksum() {
        ThucPhamMaVachRepository repo = mock(ThucPhamMaVachRepository.class);
        ObjectMapper mapper = new ObjectMapper();

        ThucPhamMaVach local = new ThucPhamMaVach();
        local.setBarcode("8934673100124");
        local.setProductName("Sữa tươi Vinamilk 1L");
        local.setCategory("Sữa & Đồ uống");
        local.setCaloriesPer100g(BigDecimal.valueOf(62));
        when(repo.findById("8934673100124")).thenReturn(Optional.of(local));
        when(repo.findById("3017620422003")).thenReturn(Optional.empty());
        when(repo.save(any(ThucPhamMaVach.class))).thenAnswer(inv -> inv.getArgument(0));

        BarcodeCatalogService svc = new BarcodeCatalogService(
                repo,
                mapper,
                null,
                new AiProperties(),
                code -> {
                    if ("3017620422003".equals(code)) {
                        return Optional.of("""
                                {
                                  "status": 1,
                                  "product": {
                                    "product_name_vi": "Hạt phỉ cacao Nutella",
                                    "brands": "Ferrero",
                                    "quantity": "400g",
                                    "nutriments": {
                                      "energy-kcal_100g": 539,
                                      "proteins_100g": 6.3,
                                      "carbohydrates_100g": 57.5,
                                      "fat_100g": 30.9,
                                      "sodium_100g": 0.042
                                    }
                                  }
                                }
                                """);
                    }
                    return Optional.empty();
                }
        );

        assertTrue(BarcodeCatalogService.isValidGs1Checksum("3017620422003"));
        assertFalse(BarcodeCatalogService.isValidGs1Checksum("3017620422000"));

        Map<String, Object> localHit = svc.lookupByCode("8934673100124");
        assertEquals(Boolean.TRUE, localHit.get("found"));
        assertEquals(Boolean.TRUE, localHit.get("cached"));

        Map<String, Object> offHit = svc.lookupByCode("3017620422003");
        assertEquals(Boolean.TRUE, offHit.get("found"));
        assertEquals(Boolean.FALSE, offHit.get("cached"));
        @SuppressWarnings("unchecked")
        Map<String, Object> prod = (Map<String, Object>) offHit.get("product");
        assertEquals("Hạt phỉ cacao Nutella", prod.get("productName"));
        assertEquals(400.0, prod.get("weightGrams"));
        assertEquals(539.0, prod.get("caloriesPer100g"));
        assertEquals(42.0, prod.get("sodiumMgPer100g"));
        verify(repo, times(1)).save(any(ThucPhamMaVach.class));

        assertThrows(ResponseStatusException.class, () -> svc.lookupByCode("12"));
    }

    @Test
    void barcodeLookupEnrichesProductImagesAndSupportsNameAndPreviewImage() {
        ThucPhamMaVachRepository repo = mock(ThucPhamMaVachRepository.class);
        RecipeImageService imageService = mock(RecipeImageService.class);
        ObjectMapper mapper = new ObjectMapper();

        ThucPhamMaVach local = new ThucPhamMaVach();
        local.setBarcode("8934673100124");
        local.setProductName("Sữa tươi Vinamilk 1L");
        local.setBrand("Vinamilk");
        local.setCategory("Sữa & Đồ uống");
        when(repo.findById("8934673100124")).thenReturn(Optional.of(local));
        when(repo.findById("8939999111124")).thenReturn(Optional.empty());
        when(repo.save(any(ThucPhamMaVach.class))).thenAnswer(inv -> inv.getArgument(0));
        when(imageService.resolveOrFetchBarcodeProductPhoto(
                "8934673100124", "Sữa tươi Vinamilk 1L", "Vinamilk", null))
                .thenReturn(Optional.of("/api/fridge/images/thumb-barcode-8934673100124.jpg"));
        when(imageService.resolveOrFetchBarcodeProductPhoto(
                "8939999111124", "", "", null))
                .thenReturn(Optional.of("/api/fridge/images/thumb-barcode-8939999111124.jpg"));

        BarcodeCatalogService svc = new BarcodeCatalogService(
                repo, mapper, null, new AiProperties(), code -> Optional.empty());
        svc.setRecipeImageService(imageService);

        Map<String, Object> hit = svc.lookupByCode("8934673100124");
        assertEquals(Boolean.TRUE, hit.get("found"));
        @SuppressWarnings("unchecked")
        Map<String, Object> prod = (Map<String, Object>) hit.get("product");
        assertEquals("Sữa tươi Vinamilk 1L", prod.get("productName"));
        assertEquals("Sữa tươi Vinamilk 1L", prod.get("name"));
        assertEquals("/api/fridge/images/thumb-barcode-8934673100124.jpg", prod.get("imageUrl"));
        assertEquals("/api/fridge/images/thumb-barcode-8934673100124.jpg", local.getImageUrl());

        Map<String, Object> miss = svc.lookupByCode("8939999111124");
        assertEquals(Boolean.FALSE, miss.get("found"));
        assertEquals("/api/fridge/images/thumb-barcode-8939999111124.jpg", miss.get("previewImageUrl"));

        Map<String, Object> saved = svc.saveCustomProduct(
                UUID.randomUUID(),
                Map.of(
                        "barcode", "8939999111124",
                        "name", "Sữa đậu nành mới",
                        "imageUrl", "https://demo.ngrok-free.dev/api/community/media/scan-1.jpg"
                ));
        @SuppressWarnings("unchecked")
        Map<String, Object> savedProd = (Map<String, Object>) saved.get("product");
        assertEquals("Sữa đậu nành mới", savedProd.get("productName"));
        assertEquals("/api/community/media/scan-1.jpg", savedProd.get("imageUrl"));
    }

    @Test
    void familySyncEventServiceTracksSubscribersAndPublishesSyncEvents() {
        FamilySyncEventService sync = new FamilySyncEventService();
        UUID groupId = UUID.randomUUID();
        UUID actorId = UUID.randomUUID();

        SseEmitter emitter = sync.subscribe(groupId, actorId);
        assertNotNull(emitter);
        assertEquals(1, sync.activeSubscriberCount(groupId));

        assertDoesNotThrow(() -> sync.publishGroupEvent(groupId, actorId, "shopping", "toggle", "Đã mua Trứng"));
        assertDoesNotThrow(sync::sendHeartbeats);

        emitter.complete();
    }

    @Test
    void pantryStaplesMatchesWholeWordAndMarksOutIntoShoppingList() {
        GiaViNenRepository stapleRepo = mock(GiaViNenRepository.class);
        DiChoRepository shoppingRepo = mock(DiChoRepository.class);
        UUID uid = UUID.randomUUID();
        UUID stapleId = UUID.randomUUID();

        GiaViNen nuocMam = new GiaViNen();
        nuocMam.setId(stapleId);
        nuocMam.setAccountId(uid);
        nuocMam.setName("Nước mắm");
        nuocMam.setNormalizedName("nuoc mam");
        nuocMam.setUnit("chai");
        nuocMam.setDefaultPriceVnd(32000);
        nuocMam.setInStock(true);

        when(stapleRepo.findByAccountIdOrderByNameAsc(uid)).thenReturn(List.of(nuocMam));
        when(stapleRepo.findByIdAndAccountId(stapleId, uid)).thenReturn(Optional.of(nuocMam));
        when(stapleRepo.save(any(GiaViNen.class))).thenAnswer(inv -> inv.getArgument(0));
        when(shoppingRepo.findByAccountIdOrderByCreatedAtDesc(uid)).thenReturn(List.of());
        when(shoppingRepo.save(any(DanhSachDiCho.class))).thenAnswer(inv -> {
            DanhSachDiCho s = inv.getArgument(0);
            if (s.getId() == null) s.setId(UUID.randomUUID());
            return s;
        });

        assertTrue(PantryStaplesService.matchesAvailableStaple("Nước mắm ngon", Set.of("nuoc mam", "duong")));
        assertFalse(PantryStaplesService.matchesAvailableStaple("Đậu phộng rang", Set.of("duong")));

        PantryStaplesService svc = new PantryStaplesService(stapleRepo, shoppingRepo);
        Map<String, Object> out = svc.markOutAndAddToShopping(uid, stapleId);
        assertFalse(nuocMam.isInStock());
        assertNotNull(out.get("addedShoppingItemId"));
        verify(shoppingRepo, times(1)).save(argThat(s ->
                "pantry_staple".equals(s.getSourceType()) && "Nước mắm".equals(s.getName())));
    }

    @Test
    void learnedPriceServiceEstimatesAcrossCompatibleUnitsAndReverseTimelineCalculatesStartClock() {
        LichSuGiaNguyenLieuRepository priceRepo = mock(LichSuGiaNguyenLieuRepository.class);
        UUID uid = UUID.randomUUID();
        LichSuGiaNguyenLieu saved = new LichSuGiaNguyenLieu();
        saved.setAccountId(uid);
        saved.setName("Thịt bò thăn");
        saved.setNormalizedName("thit bo than");
        saved.setStoreName("WinMart");
        saved.setUnit("kg");
        saved.setQuantity(BigDecimal.ONE);
        saved.setUnitPriceVnd(240000);
        saved.setTotalPriceVnd(240000);
        saved.setPurchaseDate(LocalDate.now());
        when(priceRepo.save(any(LichSuGiaNguyenLieu.class))).thenAnswer(inv -> inv.getArgument(0));
        when(priceRepo.findTop20ByAccountIdAndNormalizedNameOrderByCreatedAtDesc(uid, "thit bo than"))
                .thenReturn(List.of(saved));

        LearnedPriceService priceSvc = new LearnedPriceService(priceRepo);
        priceSvc.recordPurchasePrice(uid, "Thịt bò thăn", 1.0, "kg", 240000, "WinMart", "receipt", LocalDate.now());
        int est500g = priceSvc.estimatePriceForIngredient(uid, "Thịt bò thăn", 500, "g");
        assertEquals(120000, est500g);

        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        UUID rid = UUID.randomUUID();
        CongThuc dish = new CongThuc();
        dish.setId(rid);
        dish.setName("Thịt kho tàu");
        dish.setMinutes(30);
        BuocNau b1 = new BuocNau();
        b1.setStepNumber(1);
        b1.setContent("Sơ chế và ướp thịt trong 10 phút");
        BuocNau b2 = new BuocNau();
        b2.setStepNumber(2);
        b2.setContent("Kho nhỏ lửa 20 phút");
        BuocNau b3 = new BuocNau();
        b3.setStepNumber(3);
        b3.setContent("Bày ra đĩa thưởng thức 3 phút");
        dish.setSteps(List.of(b1, b2, b3));
        when(recipeRepo.findById(rid)).thenReturn(Optional.of(dish));

        MealPrepTimelineService timelineSvc = new MealPrepTimelineService(recipeRepo);
        Map<String, Object> tl = timelineSvc.buildTimeline(List.of(rid), 4, "18:30");
        assertEquals("18:30", tl.get("targetServeTime"));
        assertNotNull(tl.get("recommendedStartClock"));
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> steps = (List<Map<String, Object>>) tl.get("steps");
        assertEquals(3, steps.size());
        assertNotNull(steps.get(0).get("startClock"));
        assertNotNull(steps.get(0).get("station"));
    }

    @Test
    void tier3SerperWebAndGeminiResolvesVietnameseBarcodeAndCachesPackagedPhoto(@TempDir Path tempDir) throws Exception {
        byte[] fakeJpg = new byte[4500];
        fakeJpg[0] = (byte) 0xFF;
        fakeJpg[1] = (byte) 0xD8;
        fakeJpg[2] = (byte) 0xFF;

        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        int port = server.getAddress().getPort();
        String base = "http://127.0.0.1:" + port;
        ObjectMapper mapper = new ObjectMapper();

        server.createContext("/serper/search", ex -> {
            String json = mapper.writeValueAsString(Map.of(
                    "organic", List.of(
                            Map.of(
                                    "title", "Trà Ô Long TEA+ Plus Chai 450ml - WinMart",
                                    "link", "https://winmart.vn/tra-o-long-tea-plus-450ml",
                                    "snippet", "Mã sản phẩm: 8934588022210. Thương hiệu Suntory PepsiCo Việt Nam. Dung tích 450ml."
                            )
                    )
            ));
            byte[] out = json.getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().set("Content-Type", "application/json");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });

        server.createContext("/serper/images", ex -> {
            String json = mapper.writeValueAsString(Map.of(
                    "images", List.of(
                            Map.of(
                                    "title", "Tea bottle watermark",
                                    "domain", "shutterstock.com",
                                    "imageUrl", base + "/img/tea.jpg",
                                    "imageWidth", 800,
                                    "imageHeight", 800
                            ),
                            Map.of(
                                    "title", "8934588022210 Trà Ô Long TEA+ Plus 450ml",
                                    "domain", "susercontent.com",
                                    "link", "https://shopee.vn/tea-plus-8934588022210",
                                    "imageUrl", base + "/img/tea.jpg",
                                    "imageWidth", 720,
                                    "imageHeight", 720
                            )
                    )
            ));
            byte[] out = json.getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().set("Content-Type", "application/json");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });

        server.createContext("/img/tea.jpg", ex -> {
            ex.getResponseHeaders().set("Content-Type", "image/jpeg");
            ex.sendResponseHeaders(200, fakeJpg.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(fakeJpg); }
        });
        server.start();

        try (HttpClient client = HttpClient.newBuilder().followRedirects(HttpClient.Redirect.NEVER).build()) {
            // 1. Verify recipe mode STILL blocks susercontent.com while packaged-product mode allows it
            JsonNode dishShopeeCandidate = mapper.readTree("""
                    {"title":"Trà sữa","domain":"susercontent.com","imageUrl":"https://down-vn.img.susercontent.com/a.jpg","imageWidth":800,"imageHeight":600}
                    """);
            assertFalse(RecipeImageService.isAcceptableSerperCandidate(dishShopeeCandidate, false));
            assertTrue(RecipeImageService.isAcceptableSerperCandidate(dishShopeeCandidate, true));

            RecipeImageService imgSvc = new RecipeImageService(
                    tempDir.resolve("recipes"), mapper, client, "serper-test-key", base + "/serper/images",
                    Duration.ofSeconds(3), base + "/wiki/", uri -> true
            );

            AiProperties aiProps = new AiProperties();
            aiProps.setEnabled(true);
            aiProps.setApiKey("gemini-test-key");
            String geminiText = "{\"identified\":true,\"productName\":\"Trà Ô Long TEA+ Plus 450ml\",\"brand\":\"Suntory PepsiCo\",\"category\":\"Sữa & Đồ uống\",\"unit\":\"chai\",\"weightGrams\":450,\"shelfLifeDays\":180,\"caloriesPer100g\":32,\"proteinPer100g\":0,\"carbPer100g\":8,\"fatPer100g\":0,\"matchedSource\":\"WinMart\"}";
            String geminiEnvelope = mapper.writeValueAsString(Map.of(
                    "status", "completed",
                    "steps", List.of(Map.of(
                            "type", "model_output",
                            "content", List.of(Map.of("type", "text", "text", geminiText))
                    ))
            ));
            GeminiVisionService geminiSvc = new GeminiVisionService(
                    aiProps, mapper, (url, headers, body) -> new GeminiVisionService.HttpResult(200, geminiEnvelope));

            ThucPhamMaVachRepository repo = mock(ThucPhamMaVachRepository.class);
            when(repo.findById("8934588022210")).thenReturn(Optional.empty());
            when(repo.save(any(ThucPhamMaVach.class))).thenAnswer(inv -> inv.getArgument(0));

            BarcodeCatalogService svc = new BarcodeCatalogService(
                    repo, mapper, geminiSvc, aiProps, code -> Optional.empty(), code -> Optional.empty());
            svc.setRecipeImageService(imgSvc);

            Map<String, Object> hit = svc.lookupByCode("8934588022210");
            assertEquals(Boolean.TRUE, hit.get("found"));
            @SuppressWarnings("unchecked")
            Map<String, Object> prod = (Map<String, Object>) hit.get("product");
            assertEquals("Trà Ô Long TEA+ Plus 450ml", prod.get("productName"));
            assertEquals("Suntory PepsiCo", prod.get("brand"));
            assertEquals("Sữa & Đồ uống", prod.get("category"));
            assertEquals(450.0, prod.get("weightGrams"));
            assertEquals(32.0, prod.get("caloriesPer100g"));
            assertEquals("/api/fridge/images/thumb-barcode-8934588022210.jpg", prod.get("imageUrl"));
            verify(repo, times(1)).save(any(ThucPhamMaVach.class));
        } finally {
            server.stop(0);
        }
    }

    @Test
    void upcItemDbInStoreWeightBarcodeAndPackagingFallbackWorkCleanly() throws Exception {
        ObjectMapper mapper = new ObjectMapper();
        ThucPhamMaVachRepository repo = mock(ThucPhamMaVachRepository.class);
        when(repo.findById(any())).thenReturn(Optional.empty());
        when(repo.save(any(ThucPhamMaVach.class))).thenAnswer(inv -> inv.getArgument(0));

        AiProperties aiProps = new AiProperties();
        aiProps.setEnabled(true);
        aiProps.setApiKey("gemini-test-key");
        String visionJson = "{\"barcode\":\"\",\"productName\":\"Thịt ba rọi heo tươi 450g\",\"brand\":\"WinMart\",\"weightGrams\":450,\"unit\":\"hộp\",\"category\":\"Thịt & Hải sản\",\"shelfLifeDays\":3,\"caloriesPer100g\":260,\"proteinPer100g\":17.5,\"carbPer100g\":0,\"fatPer100g\":21}";
        String visionEnvelope = mapper.writeValueAsString(Map.of(
                "status", "completed",
                "steps", List.of(Map.of(
                        "type", "model_output",
                        "content", List.of(Map.of("type", "text", "text", visionJson))
                ))
        ));
        GeminiVisionService geminiSvc = new GeminiVisionService(
                aiProps, mapper, (url, headers, body) -> new GeminiVisionService.HttpResult(200, visionEnvelope));

        BarcodeCatalogService svc = new BarcodeCatalogService(
                repo,
                mapper,
                geminiSvc,
                aiProps,
                code -> Optional.empty(),
                code -> "7622210449283".equals(code)
                        ? Optional.of("""
                                {"code":"OK","total":1,"items":[{"title":"Bánh quy Oreo Vani 133g","brand":"Oreo","size":"133g","category":"Food"}]}
                                """)
                        : Optional.empty()
        );

        // Tier 2b UPCitemdb hit
        Map<String, Object> upcHit = svc.lookupByCode("7622210449283");
        assertEquals(Boolean.TRUE, upcHit.get("found"));
        @SuppressWarnings("unchecked")
        Map<String, Object> upcProd = (Map<String, Object>) upcHit.get("product");
        assertEquals("Bánh quy Oreo Vani 133g", upcProd.get("productName"));
        assertEquals(133.0, upcProd.get("weightGrams"));

        // In-store supermarket weight barcode (prefix 20-29) -> clear Cách 3 prompt
        assertTrue(BarcodeCatalogService.isInStoreWeightBarcode("2100450123405"));
        Map<String, Object> storeMiss = svc.lookupByCode("2100450123405");
        assertEquals(Boolean.FALSE, storeMiss.get("found"));
        assertEquals(Boolean.TRUE, storeMiss.get("inStoreWeightBarcode"));

        // Cách 3: snap front package photo with hintBarcode merges barcode + calories/macros
        byte[] dummyJpg = new byte[]{(byte) 0xFF, (byte) 0xD8, (byte) 0xFF, (byte) 0xE0, 0, 16};
        Map<String, Object> fallbackScan = svc.scanFromImage(dummyJpg, "image/jpeg", "2100450123405");
        assertEquals("2100450123405", fallbackScan.get("barcode"));
        @SuppressWarnings("unchecked")
        Map<String, Object> suggestion = (Map<String, Object>) fallbackScan.get("visionSuggestion");
        assertNotNull(suggestion);
        assertEquals("Thịt ba rọi heo tươi 450g", suggestion.get("productName"));
        assertEquals(450.0, suggestion.get("weightGrams"));
        assertEquals(260.0, suggestion.get("caloriesPer100g"));
        assertEquals(17.5, suggestion.get("proteinPer100g"));
    }
}
