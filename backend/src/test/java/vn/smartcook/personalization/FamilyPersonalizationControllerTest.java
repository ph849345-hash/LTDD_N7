package vn.smartcook.personalization;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import java.math.BigDecimal;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.recipe.*;
import vn.smartcook.auth.TaiKhoanRepository;

class FamilyPersonalizationControllerTest {

    private MockHttpServletRequest authReq(UUID uid) {
        MockHttpServletRequest req = new MockHttpServletRequest();
        req.setAttribute("accountId", uid);
        return req;
    }

    private CongThuc makeRecipe(String name, String category, List<String> ingredients, String desc) {
        CongThuc r = new CongThuc();
        r.setId(UUID.randomUUID());
        r.setName(name);
        r.setCategory(category);
        r.setDifficulty("Dễ");
        r.setMinutes(20);
        r.setCost(45000);
        r.setServings(2);
        r.setDescription(desc);
        List<NguyenLieuCongThuc> list = new ArrayList<>();
        for (String ing : ingredients) {
            NguyenLieuCongThuc nl = new NguyenLieuCongThuc();
            nl.setName(ing);
            nl.setAmount(BigDecimal.ONE);
            nl.setUnit("phần");
            list.add(nl);
        }
        r.setIngredients(list);
        return r;
    }

    @Test
    @SuppressWarnings("unchecked")
    void preferencesAndMembersCrudWorkAndAggregateFamilySummary() {
        UUID uid = UUID.randomUUID();
        SoThichAnUongRepository prefRepo = mock(SoThichAnUongRepository.class);
        ThanhVienGiaDinhRepository memberRepo = mock(ThanhVienGiaDinhRepository.class);

        final SoThichAnUong[] savedPref = {null};
        when(prefRepo.findById(uid)).thenAnswer(inv -> Optional.ofNullable(savedPref[0]));
        when(prefRepo.save(any(SoThichAnUong.class))).thenAnswer(inv -> {
            savedPref[0] = inv.getArgument(0);
            return savedPref[0];
        });

        List<ThanhVienGiaDinh> dbMembers = new ArrayList<>();
        when(memberRepo.findByAccountIdOrderByCreatedAtAsc(uid)).thenAnswer(inv -> new ArrayList<>(dbMembers));
        when(memberRepo.save(any(ThanhVienGiaDinh.class))).thenAnswer(inv -> {
            ThanhVienGiaDinh m = inv.getArgument(0);
            if (m.getId() == null) m.setId(UUID.randomUUID());
            dbMembers.removeIf(e -> e.getId().equals(m.getId()));
            dbMembers.add(m);
            return m;
        });

        FamilyPersonalizationController ctrl = new FamilyPersonalizationController(prefRepo, memberRepo);

        ctrl.createMember(Map.of(
                "name", "Bé Bi",
                "groupType", "tre_em",
                "age", 5,
                "allergies", List.of("Đậu phộng"),
                "dislikes", List.of("Ớt")
        ), authReq(uid));

        ctrl.createMember(Map.of(
                "name", "Mẹ bầu Lan",
                "groupType", "phu_nu_mang_thai",
                "age", 29,
                "diets", List.of("giau_dam")
        ), authReq(uid));

        Map<String, Object> updated = ctrl.updatePreferences(Map.of(
                "likes", List.of("Thanh đạm", "Món nước"),
                "diets", List.of("it_dau"),
                "allergies", List.of("Hải sản"),
                "dislikes", List.of("Mắm tôm")
        ), authReq(uid));

        Map<String, Object> summary = (Map<String, Object>) updated.get("summary");
        assertEquals(2, summary.get("totalMembers"));
        assertTrue(((List<String>) summary.get("activeAudiences")).containsAll(List.of("tre_em", "phu_nu_mang_thai")));
        assertTrue(((List<String>) summary.get("allAllergies")).containsAll(List.of("Hải sản", "Đậu phộng")));
    }

    @Test
    @SuppressWarnings("unchecked")
    void recipeFilteringRespectsAudienceDietAllergyAndFamilyFit() {
        UUID uid = UUID.randomUUID();
        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        YeuThichRepository favRepo = mock(YeuThichRepository.class);
        TaiKhoanRepository accRepo = mock(TaiKhoanRepository.class);
        DanhGiaCongThucRepository reviewRepo = mock(DanhGiaCongThucRepository.class);
        BoSuuTapCongThucRepository colRepo = mock(BoSuuTapCongThucRepository.class);
        BoSuuTapMonAnRepository colItemRepo = mock(BoSuuTapMonAnRepository.class);
        GeminiVisionService ai = mock(GeminiVisionService.class);
        RecipeImageService imgSvc = mock(RecipeImageService.class);
        SoThichAnUongRepository prefRepo = mock(SoThichAnUongRepository.class);
        ThanhVienGiaDinhRepository memberRepo = mock(ThanhVienGiaDinhRepository.class);

        CongThuc tofuSoup = makeRecipe("Canh đậu hũ nấm thanh đạm", "Món chay", List.of("Đậu hũ", "Nấm", "Cà rốt"), "Canh mềm bổ dưỡng ít dầu mỡ");
        CongThuc spicyHotpot = makeRecipe("Lẩu Thái cay hải sản", "Bữa tối", List.of("Tôm tươi", "Mực tươi", "Ớt tươi", "Sa tế"), "Lẩu chua cay nồng");
        CongThuc pateBread = makeRecipe("Bánh mì pate trứng lòng đào", "Bữa sáng", List.of("Bánh mì", "Pate gan", "Trứng lòng đào"), "Bữa sáng nhanh");
        CongThuc chickenSoup = makeRecipe("Cháo gà hầm hạt sen", "Bữa sáng", List.of("Ức gà", "Gạo", "Cà rốt"), "Cháo mềm giàu đạm dễ tiêu");

        when(recipeRepo.findAll()).thenReturn(List.of(tofuSoup, spicyHotpot, pateBread, chickenSoup));
        when(favRepo.findByAccountId(uid)).thenReturn(List.of());
        when(reviewRepo.findAll()).thenReturn(List.of());

        SoThichAnUong pref = new SoThichAnUong();
        pref.setAccountId(uid);
        pref.setAllergies("Hải sản");
        when(prefRepo.findById(uid)).thenReturn(Optional.of(pref));

        ThanhVienGiaDinh child = new ThanhVienGiaDinh();
        child.setId(UUID.randomUUID());
        child.setAccountId(uid);
        child.setName("Bé Bi");
        child.setGroupType("tre_em");

        ThanhVienGiaDinh pregnant = new ThanhVienGiaDinh();
        pregnant.setId(UUID.randomUUID());
        pregnant.setAccountId(uid);
        pregnant.setName("Chị Hoa");
        pregnant.setGroupType("phu_nu_mang_thai");

        when(memberRepo.findByAccountIdOrderByCreatedAtAsc(uid)).thenReturn(List.of(child, pregnant));

        RecipeController ctrl = new RecipeController(
                recipeRepo, favRepo, accRepo, reviewRepo, colRepo, colItemRepo, ai, imgSvc, prefRepo, memberRepo
        );

        // 1. Lọc Món chay
        Map<String, Object> vegRes = ctrl.listRecipes(null, null, null, null, null, "chay", null, false, false, authReq(uid));
        assertEquals(1, vegRes.get("total"));

        // 2. Lọc Phụ nữ mang thai (loại Lẩu cay và Bánh mì pate trứng lòng đào)
        Map<String, Object> pregRes = ctrl.listRecipes(null, null, null, null, "phu_nu_mang_thai", null, null, false, false, authReq(uid));
        List<Map<String, Object>> pregList = (List<Map<String, Object>>) pregRes.get("recipes");
        assertEquals(2, pregList.size());
        assertTrue(pregList.stream().noneMatch(m -> m.get("name").toString().contains("pate")));

        // 3. Lọc theo hồ sơ gia đình (familyFit=true): loại hải sản + cay + pate -> giữ Canh đậu hũ & Cháo gà
        Map<String, Object> famRes = ctrl.listRecipes(null, null, null, null, null, null, null, true, false, authReq(uid));
        assertEquals(2, famRes.get("total"));
    }
}
