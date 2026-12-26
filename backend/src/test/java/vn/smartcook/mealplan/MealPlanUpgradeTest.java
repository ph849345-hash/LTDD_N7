package vn.smartcook.mealplan;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.*;
import org.junit.jupiter.api.Test;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.nutrition.FoodDiaryService;
import vn.smartcook.nutrition.HoSoSucKhoeRepository;
import vn.smartcook.nutrition.NutritionWorkflowDtos.DailyNutritionGoalDto;
import vn.smartcook.nutrition.NutritionWorkflowDtos.MacroValues;
import vn.smartcook.nutrition.NutritionWorkflowDtos.RecipeNutritionSummary;
import vn.smartcook.nutrition.RecipeNutritionService;
import vn.smartcook.personalization.SoThichAnUong;
import vn.smartcook.personalization.SoThichAnUongRepository;
import vn.smartcook.personalization.ThanhVienGiaDinhRepository;
import vn.smartcook.recipe.BuocNau;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.NguyenLieuCongThuc;
import vn.smartcook.shopping.DanhSachDiCho;
import vn.smartcook.shopping.DiChoRepository;
import vn.smartcook.shopping.ShoppingController;

class MealPlanUpgradeTest {

    private final ObjectMapper mapper = new ObjectMapper().findAndRegisterModules();

    private CongThuc makeRecipe(String name, String category, int minutes, int cost, List<String> ingNames) {
        CongThuc r = new CongThuc();
        r.setId(UUID.randomUUID());
        r.setName(name);
        r.setCategory(category);
        r.setMinutes(minutes);
        r.setDifficulty("Dễ");
        r.setCost(cost);
        r.setServings(2);
        r.setDescription("Món ngon chuẩn vị");
        r.setPrivacy("public");
        List<NguyenLieuCongThuc> ings = new ArrayList<>();
        for (int i = 0; i < ingNames.size(); i++) {
            NguyenLieuCongThuc ni = new NguyenLieuCongThuc();
            ni.setRecipe(r);
            ni.setName(ingNames.get(i));
            ni.setAmount(BigDecimal.valueOf(200));
            ni.setUnit("g");
            ings.add(ni);
        }
        r.setIngredients(ings);
        BuocNau b = new BuocNau();
        b.setRecipe(r);
        b.setStepNumber(1);
        b.setMinutes(minutes);
        b.setContent("Chế biến " + name);
        r.setSteps(List.of(b));
        return r;
    }

    @Test
    @SuppressWarnings("unchecked")
    void generateSingleSlotAndMultiWeekLookupAndAddSlotBehaveCleanly() {
        UUID uid = UUID.randomUUID();

        CongThuc shrimp = makeRecipe("Tôm hấp sả", "Bữa tối", 20, 90000, List.of("Tôm tươi", "Sả"));
        CongThuc pork = makeRecipe("Thịt heo luộc", "Bữa tối", 25, 60000, List.of("Thịt heo"));
        CongThuc slowBeef = makeRecipe("Bò hầm tiêu xanh", "Bữa tối", 55, 110000, List.of("Thịt bò"));
        List<CongThuc> recipes = List.of(shrimp, pork, slowBeef);

        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        when(recipeRepo.findAll()).thenReturn(recipes);
        when(recipeRepo.findById(any())).thenAnswer(inv -> {
            UUID id = inv.getArgument(0);
            return recipes.stream().filter(r -> r.getId().equals(id)).findFirst();
        });
        when(recipeRepo.findAllById(any())).thenAnswer(inv -> recipes);

        List<KeHoachBuaAn> planStore = new ArrayList<>();
        KeHoachBuaAnRepository planRepo = mock(KeHoachBuaAnRepository.class);
        when(planRepo.save(any())).thenAnswer(inv -> {
            KeHoachBuaAn p = inv.getArgument(0);
            if (p.getId() == null) p.setId(UUID.randomUUID());
            for (ChiTietKeHoachBuaAn item : p.getItems()) {
                if (item.getId() == null) item.setId(UUID.randomUUID());
            }
            planStore.removeIf(x -> x.getId().equals(p.getId()));
            planStore.add(p);
            return p;
        });
        when(planRepo.findById(any())).thenAnswer(inv -> {
            UUID id = inv.getArgument(0);
            return planStore.stream().filter(p -> p.getId().equals(id)).findFirst();
        });
        when(planRepo.findByAccountIdOrderByUpdatedAtDesc(uid)).thenAnswer(inv -> new ArrayList<>(planStore));
        when(planRepo.findFirstByAccountIdAndWeekStartDateOrderByUpdatedAtDesc(any(), any())).thenAnswer(inv -> {
            UUID aid = inv.getArgument(0);
            LocalDate ws = inv.getArgument(1);
            return planStore.stream()
                    .filter(p -> p.getAccountId().equals(aid) && ws.equals(p.getWeekStartDate()))
                    .findFirst();
        });

        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(uid)).thenReturn(List.of());
        HoSoSucKhoeRepository healthRepo = mock(HoSoSucKhoeRepository.class);
        when(healthRepo.findById(uid)).thenReturn(Optional.empty());

        SoThichAnUongRepository prefRepo = mock(SoThichAnUongRepository.class);
        SoThichAnUong pref = new SoThichAnUong();
        pref.setAccountId(uid);
        pref.setAllergies("Hải sản");
        when(prefRepo.findById(uid)).thenReturn(Optional.of(pref));

        ThanhVienGiaDinhRepository memberRepo = mock(ThanhVienGiaDinhRepository.class);
        when(memberRepo.findByAccountIdOrderByCreatedAtAsc(uid)).thenReturn(List.of());

        FoodDiaryService diaryService = mock(FoodDiaryService.class);
        when(diaryService.resolveDailyGoal(uid)).thenReturn(
                new DailyNutritionGoalDto(2000, 75, 250, 65, 25, 30, 1500, true, true, "Mục tiêu cân bằng")
        );

        RecipeNutritionService rNutri = mock(RecipeNutritionService.class);
        when(rNutri.calculateForRecipe(any(), anyInt())).thenReturn(
                new RecipeNutritionSummary(
                        UUID.randomUUID(),
                        "Test",
                        2,
                        1,
                        1,
                        List.of(),
                        200.0,
                        new MacroValues(600, 30, 50, 20, 5, 4, 400),
                        new MacroValues(300, 15, 25, 10, 2.5, 2, 200),
                        List.of(),
                        "USDA"
                )
        );

        ShoppingController shoppingCtrl = mock(ShoppingController.class);
        MealPlanService svc = new MealPlanService(
                planRepo, recipeRepo, fridgeRepo, healthRepo, prefRepo, memberRepo,
                diaryService, rNutri, shoppingCtrl, mapper
        );

        // 1. Swapping must respect allergy ("Hải sản" -> never pick shrimp) AND maxMinutes (<= 30 -> never slowBeef)
        Map<String, Object> swapOk = svc.generateSingleSlot(uid, new MealPlanService.SlotSwapRequest(
                "toi", 0, 2, 500000, 30, true, false, true, null, false,
                null, List.of()
        ));
        assertEquals(true, swapOk.get("found"));
        Map<String, Object> swappedSlot = (Map<String, Object>) swapOk.get("slot");
        assertEquals("Thịt heo luộc", swappedSlot.get("dishName"));

        // 2. When excluding the only safe fast dish, returns found=false cleanly instead of forcing shrimp/slowBeef
        Map<String, Object> swapBlocked = svc.generateSingleSlot(uid, new MealPlanService.SlotSwapRequest(
                "toi", 0, 2, 500000, 30, true, false, true, null, false,
                pork.getId().toString(), List.of()
        ));
        assertEquals(false, swapBlocked.get("found"));

        // 3. Saving week plan stores weekStartDate Monday; another week stays unscheduled (hasPlan=false)
        LocalDate monday = LocalDate.now().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        Map<String, Object> saved = svc.savePlan(uid, Map.of(
                "title", "Tuần thử nghiệm",
                "scope", "week",
                "daysCount", 7,
                "members", 2,
                "budget", 500000,
                "weekStartDate", monday.plusDays(2).toString(),
                "slots", List.of(swappedSlot)
        ));
        Map<String, Object> savedDto = (Map<String, Object>) saved.get("plan");
        UUID planId = UUID.fromString(savedDto.get("id").toString());

        assertEquals(true, svc.getActivePlan(uid, monday).get("hasPlan"));
        assertEquals(false, svc.getActivePlan(uid, monday.plusWeeks(1)).get("hasPlan"));

        // 4. Adding a Bữa phụ ("phu") slot persists and updates plan
        Map<String, Object> afterAdd = svc.addSlot(uid, planId, Map.of(
                "dayOrder", 1,
                "mealType", "phu",
                "recipeId", pork.getId().toString(),
                "servings", 2
        ));
        Map<String, Object> updatedPlan = (Map<String, Object>) afterAdd.get("plan");
        List<Map<String, Object>> slots = (List<Map<String, Object>>) updatedPlan.get("slots");
        assertEquals(2, slots.size());
        assertTrue(slots.stream().anyMatch(s -> "phu".equals(s.get("mealType"))));
    }

    @Test
    @SuppressWarnings("unchecked")
    void shoppingSyncFlagsUnconvertibleFridgeItemAndUsesStandardCategories() {
        UUID uid = UUID.randomUUID();
        DiChoRepository shoppingRepo = mock(DiChoRepository.class);
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);

        NguyenLieuTuLanh sauce = new NguyenLieuTuLanh();
        sauce.setId(UUID.randomUUID());
        sauce.setAccountId(uid);
        sauce.setName("Nước mắm");
        sauce.setQuantity(BigDecimal.ONE);
        sauce.setUnit("chai");
        sauce.setExpiryDate(LocalDate.now().plusDays(30));

        List<DanhSachDiCho> shoppingStore = new ArrayList<>();
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(uid)).thenReturn(List.of(sauce));
        when(shoppingRepo.findByAccountIdOrderByCreatedAtDesc(uid)).thenAnswer(inv -> new ArrayList<>(shoppingStore));
        when(shoppingRepo.save(any())).thenAnswer(inv -> {
            DanhSachDiCho d = inv.getArgument(0);
            if (d.getId() == null) d.setId(UUID.randomUUID());
            shoppingStore.removeIf(x -> x.getId().equals(d.getId()));
            shoppingStore.add(d);
            return d;
        });

        ShoppingController ctrl = new ShoppingController(shoppingRepo, fridgeRepo);
        Map<String, Object> res = ctrl.applySmartSync(uid, List.of(
                new ShoppingController.SmartIngredientInput("Nước mắm", 30, "g", 15000, "Thứ 2"),
                new ShoppingController.SmartIngredientInput("Cá hồi", 300, "g", 90000, "Thứ 2")
        ), "meal_plan", true, true);

        List<Map<String, Object>> items = (List<Map<String, Object>>) res.get("items");
        assertEquals(2, items.size());
        Map<String, Object> fishSauceRow = items.stream()
                .filter(i -> "Nước mắm".equals(i.get("name"))).findFirst().orElseThrow();
        assertTrue(fishSauceRow.get("sourceNote").toString().contains("Cần kiểm tra tủ lạnh"));
        assertEquals("Cá và hải sản", items.stream()
                .filter(i -> "Cá hồi".equals(i.get("name"))).findFirst().orElseThrow().get("category"));
    }
}
