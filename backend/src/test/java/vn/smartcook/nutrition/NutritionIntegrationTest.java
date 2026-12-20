package vn.smartcook.nutrition;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.common.AiProperties;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.nutrition.NutritionWorkflowDtos.*;
import vn.smartcook.personalization.SoThichAnUongRepository;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.NguyenLieuCongThuc;

class NutritionIntegrationTest {

    private ThucPhamDinhDuong food(
            String nameVi, String norm, String state, String unit, double servingG,
            double cal, double pro, double carb, double fat, double fib, double sug, double na, String kw) {
        ThucPhamDinhDuong f = new ThucPhamDinhDuong();
        f.setId(UUID.randomUUID());
        f.setNameVi(nameVi);
        f.setNormalizedName(norm);
        f.setFoodGroup("Thực phẩm");
        f.setCookingState(state);
        f.setDefaultUnit(unit);
        f.setServingWeightGrams(BigDecimal.valueOf(servingG));
        f.setCaloriesPer100g(BigDecimal.valueOf(cal));
        f.setProteinPer100g(BigDecimal.valueOf(pro));
        f.setCarbPer100g(BigDecimal.valueOf(carb));
        f.setFatPer100g(BigDecimal.valueOf(fat));
        f.setFiberPer100g(BigDecimal.valueOf(fib));
        f.setSugarPer100g(BigDecimal.valueOf(sug));
        f.setSodiumMgPer100g(BigDecimal.valueOf(na));
        f.setSearchKeywords(kw);
        return f;
    }

    private MockHttpServletRequest authReq(UUID uid) {
        MockHttpServletRequest req = new MockHttpServletRequest();
        req.setAttribute("accountId", uid);
        return req;
    }

    @Test
    void nutritionFoodService_distinguishesRawAndCookedAndNeverFabricatesUnknownFoods() {
        ThucPhamDinhDuongRepository repo = mock(ThucPhamDinhDuongRepository.class);
        List<ThucPhamDinhDuong> db = List.of(
                food("Thịt bò nạc", "thit bo", "song", "g", 100, 143, 21.4, 0, 5.9, 0, 0, 58, "thit bo,bo nac"),
                food("Thịt bò (đã nấu chín)", "thit bo", "chin", "g", 100, 217, 26.1, 0, 11.8, 0, 0, 66, "thit bo chin,bo xao"),
                food("Bơ trái", "bo trai", "song", "quả", 150, 160, 2.0, 8.5, 14.7, 6.7, 0.7, 7, "bo,qua bo"),
                food("Bơ đậu phộng", "bo dau phong", "chin", "muỗng canh", 16, 588, 25.1, 20.0, 50.4, 6.0, 9.2, 429, "bo dau phong,bo lac")
        );
        when(repo.findAll()).thenReturn(db);

        NutritionFoodService svc = new NutritionFoodService(repo);

        // Thịt bò 200g sống vs chín
        IngredientNutritionBreakdown rawBeef = svc.evaluateIngredient(
                new IngredientLookupInput("Thịt bò", 200.0, "g", 200.0, "song", null));
        assertTrue(rawBeef.hasNutritionData());
        assertEquals("song", rawBeef.cookingState());
        assertEquals(286.0, rawBeef.total().calories());
        assertEquals(42.8, rawBeef.total().protein());

        IngredientNutritionBreakdown cookedBeef = svc.evaluateIngredient(
                new IngredientLookupInput("Thịt bò", 200.0, "g", 200.0, "chin", null));
        assertTrue(cookedBeef.hasNutritionData());
        assertEquals("chin", cookedBeef.cookingState());
        assertEquals(434.0, cookedBeef.total().calories());

        // Bơ đậu phộng KHÔNG được khớp nhầm sang Bơ trái
        IngredientNutritionBreakdown pb = svc.evaluateIngredient(
                new IngredientLookupInput("Bơ đậu phộng", 2.0, "muỗng canh", null, null, null));
        assertTrue(pb.hasNutritionData());
        assertEquals("Bơ đậu phộng", pb.matchedFoodName());

        // Thực phẩm chưa có dữ liệu -> báo false, không tự bịa số liệu
        IngredientNutritionBreakdown unknown = svc.evaluateIngredient(
                new IngredientLookupInput("Lá rừng đặc sản hiếm", 50.0, "g", 50.0, "song", null));
        assertFalse(unknown.hasNutritionData());
        assertNull(unknown.total());
        assertNotNull(unknown.notice());
    }

    @Test
    @SuppressWarnings("unchecked")
    void fridgeController_autoDeletesExpiredItemsAndConnectsSuggestionsToHealthProfile() {
        UUID uid = UUID.randomUUID();
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        ThucPhamDinhDuongRepository foodRepo = mock(ThucPhamDinhDuongRepository.class);
        HoSoSucKhoeRepository healthRepo = mock(HoSoSucKhoeRepository.class);
        SoThichAnUongRepository prefRepo = mock(SoThichAnUongRepository.class);
        NhatKyTruTuLanhRepository deductRepo = mock(NhatKyTruTuLanhRepository.class);
        GeminiVisionService ai = new GeminiVisionService(new AiProperties(), new ObjectMapper());

        when(foodRepo.findAll()).thenReturn(List.of(
                food("Chuối", "chuoi", "song", "trái", 118, 89, 1.1, 22.8, 0.3, 2.6, 12.2, 1, "chuoi"),
                food("Tôm tươi", "tom tuoi", "song", "g", 100, 85, 20.1, 0, 0.5, 0, 0, 119, "tom,tom tuoi")
        ));

        NguyenLieuTuLanh expiredMilk = new NguyenLieuTuLanh();
        expiredMilk.setId(UUID.randomUUID());
        expiredMilk.setAccountId(uid);
        expiredMilk.setName("Sữa hết hạn");
        expiredMilk.setQuantity(BigDecimal.ONE);
        expiredMilk.setUnit("hộp");
        expiredMilk.setExpiryDate(LocalDate.now().minusDays(1));

        NguyenLieuTuLanh todayBanana = new NguyenLieuTuLanh();
        todayBanana.setId(UUID.randomUUID());
        todayBanana.setAccountId(uid);
        todayBanana.setName("Chuối");
        todayBanana.setQuantity(BigDecimal.valueOf(2));
        todayBanana.setUnit("trái");
        todayBanana.setExpiryDate(LocalDate.now());

        List<NguyenLieuTuLanh> db = new ArrayList<>(List.of(expiredMilk, todayBanana));
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(uid)).thenAnswer(inv -> new ArrayList<>(db));
        doAnswer(inv -> {
            NguyenLieuTuLanh t = inv.getArgument(0);
            db.removeIf(x -> x.getId().equals(t.getId()));
            return null;
        }).when(fridgeRepo).delete(any(NguyenLieuTuLanh.class));

        HoSoSucKhoe profile = new HoSoSucKhoe();
        profile.setAccountId(uid);
        profile.setAge(24);
        profile.setGender("nu");
        profile.setHeightCm(BigDecimal.valueOf(162));
        profile.setWeightKg(BigDecimal.valueOf(55));
        profile.setWeightGoal("lanh_manh");
        profile.setAllergies("Tôm");
        when(healthRepo.findById(uid)).thenReturn(Optional.of(profile));
        when(prefRepo.findById(uid)).thenReturn(Optional.empty());

        CongThuc bananaDish = new CongThuc();
        bananaDish.setId(UUID.randomUUID());
        bananaDish.setName("Sinh tố chuối");
        bananaDish.setCategory("Bữa sáng");
        bananaDish.setMinutes(5);
        bananaDish.setDifficulty("Dễ");
        bananaDish.setCost(20000);
        bananaDish.setServings(2);
        bananaDish.setDescription("Ngọt tự nhiên");
        NguyenLieuCongThuc bi = new NguyenLieuCongThuc();
        bi.setName("Chuối");
        bi.setAmount(BigDecimal.valueOf(2));
        bi.setUnit("trái");
        bananaDish.setIngredients(List.of(bi));

        CongThuc shrimpBananaDish = new CongThuc();
        shrimpBananaDish.setId(UUID.randomUUID());
        shrimpBananaDish.setName("Gỏi tôm chuối xanh");
        shrimpBananaDish.setCategory("Món chính");
        shrimpBananaDish.setMinutes(15);
        shrimpBananaDish.setDifficulty("Dễ");
        shrimpBananaDish.setCost(45000);
        shrimpBananaDish.setServings(2);
        shrimpBananaDish.setDescription("Gỏi tôm");
        NguyenLieuCongThuc si1 = new NguyenLieuCongThuc();
        si1.setName("Tôm tươi");
        si1.setAmount(BigDecimal.valueOf(200));
        si1.setUnit("g");
        NguyenLieuCongThuc si2 = new NguyenLieuCongThuc();
        si2.setName("Chuối");
        si2.setAmount(BigDecimal.valueOf(1));
        si2.setUnit("trái");
        shrimpBananaDish.setIngredients(List.of(si1, si2));

        when(recipeRepo.findAll()).thenReturn(List.of(bananaDish, shrimpBananaDish));

        NutritionFoodService foodSvc = new NutritionFoodService(foodRepo);
        RecipeNutritionService recipeNutSvc = new RecipeNutritionService(recipeRepo, foodSvc);
        FridgeController ctrl = new FridgeController(
                fridgeRepo, recipeRepo, ai, foodSvc, recipeNutSvc, healthRepo, prefRepo, deductRepo);

        // 1. Tự xóa Sữa hết hạn (lố 1 ngày), giữ lại Chuối (hết hạn hôm nay)
        Map<String, Object> listed = ctrl.list(authReq(uid));
        assertEquals(1, listed.get("autoRemovedExpiredCount"));
        assertEquals(1, ((List<?>) listed.get("items")).size());

        // 2. Không cho thêm nguyên liệu đã quá hạn
        assertThrows(ResponseStatusException.class, () -> ctrl.create(
                new FridgeController.IngredientRequest(
                        "Thịt ôi", BigDecimal.ONE, "g", "Thực phẩm",
                        LocalDate.now().minusDays(3), LocalDate.now().minusDays(1), null),
                authReq(uid)));

        // 3. Gợi ý món loại trừ món chứa Tôm (dị ứng) và đính kèm dinh dưỡng trên mỗi khẩu phần
        Map<String, Object> sug = ctrl.suggestRecipes(true, false, authReq(uid));
        List<Map<String, Object>> suggestions = (List<Map<String, Object>>) sug.get("suggestions");
        assertEquals(1, suggestions.size());
        assertEquals("Sinh tố chuối", suggestions.get(0).get("name"));
        assertNotNull(suggestions.get(0).get("caloriesPerServing"));
        assertTrue(((Number) suggestions.get(0).get("caloriesPerServing")).doubleValue() > 90);
        Map<String, Object> hc = (Map<String, Object>) sug.get("healthContext");
        assertEquals(1, hc.get("excludedAllergyCount"));
    }

    @Test
    void completeCooking_calculatesEatenServingsAndPreventsDuplicateDeductionAndDiary() {
        UUID uid = UUID.randomUUID();
        UUID recipeId = UUID.randomUUID();
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        ThucPhamDinhDuongRepository foodRepo = mock(ThucPhamDinhDuongRepository.class);
        NhatKyAnUongRepository diaryRepo = mock(NhatKyAnUongRepository.class);
        MucTieuDinhDuongRepository goalRepo = mock(MucTieuDinhDuongRepository.class);
        HoSoSucKhoeRepository healthRepo = mock(HoSoSucKhoeRepository.class);
        NhatKyTruTuLanhRepository deductRepo = mock(NhatKyTruTuLanhRepository.class);
        GeminiVisionService ai = new GeminiVisionService(new AiProperties(), new ObjectMapper());

        when(foodRepo.findAll()).thenReturn(List.of(
                food("Trứng gà", "trung ga", "song", "quả", 50, 143, 12.6, 0.7, 9.5, 0, 0.4, 142, "trung ga,trung"),
                food("Cà chua", "ca chua", "song", "quả", 100, 18, 0.9, 3.9, 0.2, 1.2, 2.6, 5, "ca chua")
        ));

        CongThuc recipe = new CongThuc();
        recipe.setId(recipeId);
        recipe.setName("Trứng sốt cà chua");
        recipe.setServings(2);
        NguyenLieuCongThuc i1 = new NguyenLieuCongThuc();
        i1.setName("Trứng gà");
        i1.setAmount(BigDecimal.valueOf(4));
        i1.setUnit("quả");
        NguyenLieuCongThuc i2 = new NguyenLieuCongThuc();
        i2.setName("Cà chua");
        i2.setAmount(BigDecimal.valueOf(2));
        i2.setUnit("quả");
        recipe.setIngredients(List.of(i1, i2));
        when(recipeRepo.findById(recipeId)).thenReturn(Optional.of(recipe));

        NguyenLieuTuLanh eggs = new NguyenLieuTuLanh();
        eggs.setId(UUID.randomUUID());
        eggs.setAccountId(uid);
        eggs.setName("Trứng gà");
        eggs.setQuantity(BigDecimal.valueOf(10));
        eggs.setUnit("quả");
        eggs.setExpiryDate(LocalDate.now().plusDays(5));

        List<NguyenLieuTuLanh> fridgeDb = new ArrayList<>(List.of(eggs));
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(uid)).thenAnswer(inv -> new ArrayList<>(fridgeDb));
        when(fridgeRepo.save(any(NguyenLieuTuLanh.class))).thenAnswer(inv -> inv.getArgument(0));

        List<NhatKyTruTuLanh> deductLogs = new ArrayList<>();
        when(deductRepo.findByAccountIdAndCookingSessionId(eq(uid), anyString())).thenAnswer(inv -> {
            String sid = inv.getArgument(1);
            return deductLogs.stream().filter(d -> sid.equals(d.getCookingSessionId())).findFirst();
        });
        when(deductRepo.save(any(NhatKyTruTuLanh.class))).thenAnswer(inv -> {
            NhatKyTruTuLanh e = inv.getArgument(0);
            if (e.getId() == null) e.setId(UUID.randomUUID());
            deductLogs.add(e);
            return e;
        });

        List<NhatKyAnUong> diaryDb = new ArrayList<>();
        when(diaryRepo.findByAccountIdAndCookingSessionId(eq(uid), anyString())).thenAnswer(inv -> {
            String sid = inv.getArgument(1);
            return diaryDb.stream().filter(d -> sid.equals(d.getCookingSessionId())).findFirst();
        });
        when(diaryRepo.save(any(NhatKyAnUong.class))).thenAnswer(inv -> {
            NhatKyAnUong e = inv.getArgument(0);
            if (e.getId() == null) e.setId(UUID.randomUUID());
            diaryDb.add(e);
            return e;
        });

        NutritionFoodService foodSvc = new NutritionFoodService(foodRepo);
        RecipeNutritionService recipeNutSvc = new RecipeNutritionService(recipeRepo, foodSvc);
        FoodDiaryService diarySvc = new FoodDiaryService(diaryRepo, goalRepo, healthRepo);
        FridgeController fridgeCtrl = new FridgeController(
                fridgeRepo, recipeRepo, ai, foodSvc, recipeNutSvc, healthRepo, null, deductRepo);
        NutritionWorkflowController workflowCtrl = new NutritionWorkflowController(
                foodSvc, recipeNutSvc, diarySvc, fridgeCtrl, recipeRepo);

        CompleteCookingRequest req = new CompleteCookingRequest(
                "cook-session-001", recipeId, null, 2, 1.0, "trua", LocalDate.now(), true, true, "Ngon", null);

        // Lần 1: Trừ 4 trứng (10 -> 6) và lưu 1 khẩu phần (161 kcal) vào nhật ký
        Map<String, Object> first = workflowCtrl.completeCooking(req, authReq(uid));
        assertEquals(true, first.get("fridgeDeducted"));
        assertEquals(false, first.get("alreadyDeducted"));
        assertEquals(true, first.get("diarySaved"));
        assertEquals(false, first.get("alreadySavedToDiary"));
        assertEquals(0, BigDecimal.valueOf(6).compareTo(eggs.getQuantity()));
        assertEquals(1, diaryDb.size());
        MacroValues eaten = (MacroValues) first.get("eatenNutrition");
        // 4 trứng = 200g * 143/100 = 286 kcal; 2 cà chua = 200g * 18/100 = 36 kcal -> tổng 322 -> 1 khẩu phần = 161 kcal
        assertEquals(161.0, eaten.calories());

        // Lần 2 (bấm trùng / retry cùng cookingSessionId): KHÔNG trừ thêm, KHÔNG lưu nhật ký trùng!
        Map<String, Object> second = workflowCtrl.completeCooking(req, authReq(uid));
        assertEquals(false, second.get("fridgeDeducted"));
        assertEquals(true, second.get("alreadyDeducted"));
        assertEquals(false, second.get("diarySaved"));
        assertEquals(true, second.get("alreadySavedToDiary"));
        assertEquals(0, BigDecimal.valueOf(6).compareTo(eggs.getQuantity()));
        assertEquals(1, diaryDb.size());
    }
}
