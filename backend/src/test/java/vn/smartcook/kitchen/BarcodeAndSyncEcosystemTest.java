package vn.smartcook.kitchen;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;
import vn.smartcook.common.AiProperties;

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
}
