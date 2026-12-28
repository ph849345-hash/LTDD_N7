package vn.smartcook.kitchen;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.common.AiProperties;
import vn.smartcook.common.GeminiVisionService;
import vn.smartcook.engagement.EngagementService;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.learning.LearningAndProgressionService;
import vn.smartcook.mealplan.ChiTietKeHoachBuaAn;
import vn.smartcook.mealplan.KeHoachBuaAn;
import vn.smartcook.mealplan.KeHoachBuaAnRepository;
import vn.smartcook.notification.SmartNotificationScheduler;
import vn.smartcook.notification.ThongBao;
import vn.smartcook.notification.ThongBaoRepository;
import vn.smartcook.nutrition.HoSoSucKhoe;
import vn.smartcook.nutrition.HoSoSucKhoeRepository;
import vn.smartcook.nutrition.LichSuCanNang;
import vn.smartcook.nutrition.LichSuCanNangRepository;
import vn.smartcook.nutrition.NhatKyAnUong;
import vn.smartcook.nutrition.NhatKyAnUongRepository;
import vn.smartcook.recipe.BuocNau;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.shopping.DanhSachDiCho;
import vn.smartcook.shopping.DiChoRepository;

class AdvancedKitchenEcosystemTest {

    private final ObjectMapper mapper = new ObjectMapper();

    @Test
    void receiptVisionRetriesFallbackOnTruncatedJsonAndParsesItems() {
        AiProperties props = new AiProperties();
        props.setEnabled(true);
        props.setApiKey("test-key");
        props.setModel("gemini-4-hydrogen");

        var calls = new ArrayList<String>();
        String truncatedResp = """
                {
                  "status": "completed",
                  "steps": [
                    { "type": "model_output", "content": [ { "type": "text", "text": "{\\"storeName\\": \\"WinMart", "items": [" } ] }
                  ]
                }
                """;
        String validResp = """
                {
                  "status": "completed",
                  "steps": [
                    {
                      "type": "model_output",
                      "content": [
                        {
                          "type": "text",
                          "text": "{\\"storeName\\": \\"WinMart Plus\\", \\"purchaseDate\\": \\"2026-12-27\\", \\"totalAmountVnd\\": 145000, \\"items\\": [{\\"name\\": \\"Thịt ba chỉ\\", \\"quantity\\": 500, \\"unit\\": \\"g\\", \\"priceVnd\\": 85000, \\"category\\": \\"Thịt & Hải sản\\", \\"shelfLifeDays\\": 3}, {\\"name\\": \\"Cà chua\\", \\"quantity\\": 4, \\"unit\\": \\"quả\\", \\"priceVnd\\": 20000, \\"category\\": \\"Rau củ\\", \\"shelfLifeDays\\": 5}]}"
                        }
                      ]
                    }
                  ]
                }
                """;

        GeminiVisionService vision = new GeminiVisionService(props, mapper, (url, headers, body) -> {
            calls.add(body);
            return new GeminiVisionService.HttpResult(200, calls.size() == 1 ? truncatedResp : validResp);
        });

        GeminiVisionService.ReceiptScanOutcome outcome =
                vision.scanReceiptWithModel(new byte[] {1, 2, 3, 4}, "image/jpeg");

        assertTrue(calls.size() >= 2, "Should fall back to secondary model when primary receipt JSON is truncated");
        assertEquals("WinMart Plus", outcome.storeName());
        assertEquals(145000, outcome.totalAmountVnd());
        assertEquals(2, outcome.items().size());
        assertEquals("Thịt ba chỉ", outcome.items().get(0).name());
        assertEquals(85000, outcome.items().get(0).priceVnd());
    }

    @Test
    void confirmReceipt_mergesFridgeUpdatesShoppingAndSavesArchive() {
        UUID accountId = UUID.randomUUID();
        UUID groupId = UUID.randomUUID();

        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        DiChoRepository shoppingRepo = mock(DiChoRepository.class);
        HoaDonQuetRepository receiptRepo = mock(HoaDonQuetRepository.class);
        FamilyGroupService groupService = mock(FamilyGroupService.class);
        LearningAndProgressionService learningService = mock(LearningAndProgressionService.class);

        when(groupService.resolveActiveGroupId(accountId)).thenReturn(Optional.of(groupId));

        NguyenLieuTuLanh existingBeef = new NguyenLieuTuLanh();
        existingBeef.setId(UUID.randomUUID());
        existingBeef.setAccountId(accountId);
        existingBeef.setName("Thịt bò");
        existingBeef.setQuantity(BigDecimal.valueOf(200));
        existingBeef.setUnit("g");
        existingBeef.setExpiryDate(LocalDate.now().plusDays(1));
        when(fridgeRepo.findByFamilyGroupIdOrderByExpiryDateAsc(groupId))
                .thenReturn(new ArrayList<>(List.of(existingBeef)));

        DanhSachDiCho pendingBeef = new DanhSachDiCho();
        pendingBeef.setId(UUID.randomUUID());
        pendingBeef.setAccountId(accountId);
        pendingBeef.setName("Thịt bò");
        pendingBeef.setAmount(BigDecimal.valueOf(500));
        pendingBeef.setUnit("g");
        pendingBeef.setPrice(110000);
        pendingBeef.setBought(false);
        when(shoppingRepo.findByFamilyGroupIdOrderByCreatedAtDesc(groupId))
                .thenReturn(new ArrayList<>(List.of(pendingBeef)));

        when(fridgeRepo.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(shoppingRepo.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(receiptRepo.save(any())).thenAnswer(inv -> {
            HoaDonQuet h = inv.getArgument(0);
            if (h.getId() == null) h.setId(UUID.randomUUID());
            return h;
        });

        KitchenEcosystemController controller = new KitchenEcosystemController(
                new AiProperties(),
                mock(GeminiVisionService.class),
                receiptRepo,
                fridgeRepo,
                shoppingRepo,
                mock(ZeroWasteService.class),
                mock(MealPrepTimelineService.class),
                mapper,
                groupService,
                null,
                null,
                learningService,
                null,
                null,
                null,
                null
        );

        MockHttpServletRequest req = new MockHttpServletRequest();
        req.setAttribute("accountId", accountId);

        Map<String, Object> payload = Map.of(
                "storeName", "Co.opmart",
                "purchaseDate", LocalDate.now().toString(),
                "importToFridge", true,
                "syncToShoppingExpense", true,
                "items", List.of(
                        Map.of("name", "Thịt bò", "quantity", 0.5, "unit", "kg", "priceVnd", 125000, "shelfLifeDays", 4),
                        Map.of("name", "Rau cải ngọt", "quantity", 1, "unit", "bó", "priceVnd", 15000, "shelfLifeDays", 3)
                )
        );

        Map<String, Object> res = controller.confirmReceipt(payload, req);

        assertEquals(2, res.get("addedToFridge"));
        assertEquals(1, res.get("matchedShoppingUpdated"));
        assertEquals(1, res.get("createdExpenseEntries"));
        assertEquals(140000, res.get("totalAmountVnd"));
        assertEquals(0, existingBeef.getQuantity().compareTo(BigDecimal.valueOf(700)));
        assertEquals(125000, pendingBeef.getActualPrice());
        assertTrue(pendingBeef.isBought());
        verify(learningService).recordIngredientCollected(accountId);
    }

    @Test
    void zeroWasteService_tracksRescuedAndWastedAndComputesSavings() {
        UUID accountId = UUID.randomUUID();
        NhatKyLangPhiRepository wasteRepo = mock(NhatKyLangPhiRepository.class);
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        LearningAndProgressionService learning = mock(LearningAndProgressionService.class);

        List<NhatKyLangPhiThucPham> savedRows = new ArrayList<>();
        when(wasteRepo.save(any())).thenAnswer(inv -> {
            NhatKyLangPhiThucPham r = inv.getArgument(0);
            if (r.getId() == null) r.setId(UUID.randomUUID());
            if (r.getRecordedAt() == null) r.setRecordedAt(LocalDateTime.now());
            savedRows.add(r);
            return r;
        });

        ZeroWasteService service = new ZeroWasteService(wasteRepo, fridgeRepo, null, learning);

        NguyenLieuTuLanh salmonSoon = new NguyenLieuTuLanh();
        salmonSoon.setName("Cá hồi fillet");
        salmonSoon.setCategory("Thịt & Hải sản");
        salmonSoon.setQuantity(BigDecimal.valueOf(250));
        salmonSoon.setUnit("g");
        salmonSoon.setExpiryDate(LocalDate.now().plusDays(1));

        NguyenLieuTuLanh spoiledMilk = new NguyenLieuTuLanh();
        spoiledMilk.setName("Sữa tươi");
        spoiledMilk.setCategory("Sữa");
        spoiledMilk.setQuantity(BigDecimal.ONE);
        spoiledMilk.setUnit("hộp");
        spoiledMilk.setExpiryDate(LocalDate.now().minusDays(1));

        service.recordConsumedIngredient(accountId, null, salmonSoon, BigDecimal.valueOf(250));
        service.recordExpiredWaste(accountId, null, spoiledMilk);

        verify(learning).recordZeroWasteRescued(accountId, 1);
        assertEquals(2, savedRows.size());
        assertEquals(ZeroWasteService.STATUS_RESCUED_EXPIRING, savedRows.get(0).getStatus());
        assertEquals(ZeroWasteService.STATUS_EXPIRED_WASTED, savedRows.get(1).getStatus());

        when(wasteRepo.findByAccountIdAndRecordedAtAfterOrderByRecordedAtDesc(eq(accountId), any()))
                .thenReturn(savedRows);
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId)).thenReturn(List.of(salmonSoon));

        Map<String, Object> summary = service.getSummary(accountId, 30);
        assertEquals(1, summary.get("rescuedExpiringCount"));
        assertEquals(1, summary.get("expiredWastedCount"));
        assertEquals(50, summary.get("savedRatePercent"));
        assertTrue(((Number) summary.get("estimatedSavedVnd")).longValue() >= 60_000L);
        assertEquals(1, summary.get("expiringReadyCount"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void mealPrepTimeline_interleavesPrepSlowAndQuickStepsToSaveTime() {
        CongThucRepository recipeRepo = mock(CongThucRepository.class);
        UUID r1Id = UUID.randomUUID();
        UUID r2Id = UUID.randomUUID();

        CongThuc stew = new CongThuc();
        stew.setId(r1Id);
        stew.setName("Thịt kho tàu");
        stew.setMinutes(45);
        stew.setSteps(List.of(
                step(1, "Sơ chế thái thịt 5 phút và ướp nước mắm."),
                step(2, "Kho liu riu thịt heo 30 phút cho mềm thấm vị."),
                step(3, "Dọn ra đĩa thưởng thức cùng cơm nóng.")
        ));

        CongThuc stirFry = new CongThuc();
        stirFry.setId(r2Id);
        stirFry.setName("Cải thìa xào tỏi");
        stirFry.setMinutes(10);
        stirFry.setSteps(List.of(
                step(1, "Rửa cải thìa và băm tỏi 4 phút."),
                step(2, "Xào nhanh lửa lớn 3 phút cho xanh giòn.")
        ));

        when(recipeRepo.findById(r1Id)).thenReturn(Optional.of(stew));
        when(recipeRepo.findById(r2Id)).thenReturn(Optional.of(stirFry));

        MealPrepTimelineService timelineService = new MealPrepTimelineService(recipeRepo);
        Map<String, Object> res = timelineService.buildTimeline(List.of(r1Id, r2Id), 4);

        int seqMins = ((Number) res.get("sequentialMinutes")).intValue();
        int totalMins = ((Number) res.get("totalMinutes")).intValue();
        int savedMins = ((Number) res.get("savedMinutes")).intValue();
        List<Map<String, Object>> steps = (List<Map<String, Object>>) res.get("steps");

        assertEquals(4, res.get("servings"));
        assertEquals(5, steps.size());
        assertTrue(savedMins > 0, "Parallel scheduling should save time vs sequential cooking");
        assertTrue(totalMins < seqMins);
        assertEquals("Sơ chế & Chuẩn bị", steps.get(0).get("phaseTitle"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void familyGroupLifecycle_createJoinEnforceOwnerAndLeaveCleanly() {
        NhomGiaDinhRepository groupRepo = mock(NhomGiaDinhRepository.class);
        ThanhVienNhomGiaDinhRepository memberRepo = mock(ThanhVienNhomGiaDinhRepository.class);
        TaiKhoanRepository accountRepo = mock(TaiKhoanRepository.class);
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        DiChoRepository shoppingRepo = mock(DiChoRepository.class);
        KeHoachBuaAnRepository mealPlanRepo = mock(KeHoachBuaAnRepository.class);

        UUID ownerId = UUID.randomUUID();
        UUID memberId = UUID.randomUUID();
        UUID groupId = UUID.randomUUID();

        TaiKhoan ownerAcc = new TaiKhoan();
        ownerAcc.setId(ownerId);
        ownerAcc.setFullName("Nguyễn Văn A");
        TaiKhoan memberAcc = new TaiKhoan();
        memberAcc.setId(memberId);
        memberAcc.setFullName("Trần Thị B");
        when(accountRepo.findById(ownerId)).thenReturn(Optional.of(ownerAcc));
        when(accountRepo.findById(memberId)).thenReturn(Optional.of(memberAcc));

        NguyenLieuTuLanh ownerTomato = new NguyenLieuTuLanh();
        ownerTomato.setAccountId(ownerId);
        ownerTomato.setName("Cà chua");
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(ownerId)).thenReturn(List.of(ownerTomato));

        NguyenLieuTuLanh memberEgg = new NguyenLieuTuLanh();
        memberEgg.setAccountId(memberId);
        memberEgg.setName("Trứng gà");
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(memberId)).thenReturn(List.of(memberEgg));
        when(shoppingRepo.findByAccountIdOrderByCreatedAtDesc(any())).thenReturn(List.of());
        when(mealPlanRepo.findFirstByAccountIdAndActiveTrueOrderByUpdatedAtDesc(any())).thenReturn(Optional.empty());
        when(mealPlanRepo.findByAccountIdOrderByUpdatedAtDesc(any())).thenReturn(List.of());

        List<NhomGiaDinh> groups = new ArrayList<>();
        List<ThanhVienNhomGiaDinh> members = new ArrayList<>();

        when(groupRepo.findByInviteCodeIgnoreCase(any())).thenAnswer(inv -> {
            String code = inv.getArgument(0);
            return groups.stream().filter(g -> g.getInviteCode().equalsIgnoreCase(code)).findFirst();
        });
        when(groupRepo.findById(any())).thenAnswer(inv -> {
            UUID id = inv.getArgument(0);
            return groups.stream().filter(g -> g.getId().equals(id)).findFirst();
        });
        when(groupRepo.save(any())).thenAnswer(inv -> {
            NhomGiaDinh g = inv.getArgument(0);
            if (g.getId() == null) g.setId(groupId);
            if (!groups.contains(g)) groups.add(g);
            return g;
        });

        when(memberRepo.findByAccountId(any())).thenAnswer(inv -> {
            UUID id = inv.getArgument(0);
            return members.stream().filter(m -> m.getAccountId().equals(id)).findFirst();
        });
        when(memberRepo.findByGroupIdOrderByJoinedAtAsc(any())).thenAnswer(inv -> {
            UUID id = inv.getArgument(0);
            return members.stream().filter(m -> m.getGroupId().equals(id)).toList();
        });
        when(memberRepo.save(any())).thenAnswer(inv -> {
            ThanhVienNhomGiaDinh m = inv.getArgument(0);
            if (m.getId() == null) m.setId(UUID.randomUUID());
            if (!members.contains(m)) members.add(m);
            return m;
        });
        doAnswer(inv -> {
            members.remove(inv.getArgument(0));
            return null;
        }).when(memberRepo).delete(any());

        FamilyGroupService service = new FamilyGroupService(
                groupRepo, memberRepo, accountRepo, fridgeRepo, shoppingRepo, mealPlanRepo);

        Map<String, Object> created = service.createGroup(ownerId, "Bếp Nhà Mình", "Bố");
        assertEquals(Boolean.TRUE, created.get("hasGroup"));
        String code = ((Map<String, Object>) created.get("group")).get("inviteCode").toString();
        assertEquals(groupId, ownerTomato.getFamilyGroupId());

        Map<String, Object> joined = service.joinByInviteCode(memberId, code, "Mẹ");
        assertEquals(2, ((List<?>) joined.get("members")).size());
        assertEquals(groupId, memberEgg.getFamilyGroupId());

        ResponseStatusException forbidden = assertThrows(
                ResponseStatusException.class,
                () -> service.regenerateInviteCode(memberId)
        );
        assertEquals(HttpStatus.FORBIDDEN, forbidden.getStatusCode());

        Map<String, Object> left = service.leaveGroup(memberId);
        assertEquals(Boolean.FALSE, left.get("hasGroup"));
        assertNull(memberEgg.getFamilyGroupId());
        assertEquals(1, members.size());
    }

    @Test
    @SuppressWarnings("unchecked")
    void monthlyReport_aggregatesHealthNutritionSpendingAndZeroWaste() {
        UUID accountId = UUID.randomUUID();
        HoSoSucKhoeRepository hpRepo = mock(HoSoSucKhoeRepository.class);
        LichSuCanNangRepository wRepo = mock(LichSuCanNangRepository.class);
        NhatKyAnUongRepository diaryRepo = mock(NhatKyAnUongRepository.class);
        DiChoRepository shoppingRepo = mock(DiChoRepository.class);
        HoaDonQuetRepository receiptRepo = mock(HoaDonQuetRepository.class);
        ZeroWasteService wasteService = mock(ZeroWasteService.class);
        FamilyGroupService groupService = mock(FamilyGroupService.class);

        when(groupService.resolveActiveGroupId(accountId)).thenReturn(Optional.of(UUID.randomUUID()));

        HoSoSucKhoe hp = new HoSoSucKhoe();
        hp.setAccountId(accountId);
        hp.setBmi(BigDecimal.valueOf(21.4));
        hp.setBmiCategory("Bình thường");
        hp.setWeightKg(BigDecimal.valueOf(58.0));
        hp.setHeightCm(BigDecimal.valueOf(165.0));
        hp.setTargetWeightKg(BigDecimal.valueOf(56.0));
        hp.setWeightGoal("giam_nhe");
        when(hpRepo.findById(accountId)).thenReturn(Optional.of(hp));

        LichSuCanNang w1 = new LichSuCanNang();
        w1.setWeightKg(BigDecimal.valueOf(59.2));
        LichSuCanNang w2 = new LichSuCanNang();
        w2.setWeightKg(BigDecimal.valueOf(58.0));
        when(wRepo.findByAccountIdOrderByRecordedDateAscCreatedAtAsc(accountId)).thenReturn(List.of(w1, w2));

        NhatKyAnUong e1 = new NhatKyAnUong();
        e1.setMealDate(LocalDate.now());
        e1.setCalories(BigDecimal.valueOf(1820));
        e1.setProtein(BigDecimal.valueOf(68));
        e1.setCarb(BigDecimal.valueOf(210));
        e1.setFat(BigDecimal.valueOf(52));
        when(diaryRepo.findByAccountIdAndMealDateBetweenOrderByMealDateAscCreatedAtAsc(eq(accountId), any(), any()))
                .thenReturn(List.of(e1));

        DanhSachDiCho s1 = new DanhSachDiCho();
        s1.setName("Ức gà");
        s1.setPrice(50000);
        s1.setActualPrice(46000);
        s1.setBought(true);
        when(shoppingRepo.findByFamilyGroupIdOrderByCreatedAtDesc(any())).thenReturn(List.of(s1));
        when(receiptRepo.findTop20ByFamilyGroupIdOrderByScannedAtDesc(any())).thenReturn(List.of());
        when(wasteService.getSummary(accountId, 30)).thenReturn(Map.of("savedRatePercent", 94, "estimatedSavedVnd", 180000));

        KitchenEcosystemController controller = new KitchenEcosystemController(
                new AiProperties(), mock(GeminiVisionService.class), receiptRepo,
                mock(NguyenLieuRepository.class), shoppingRepo, wasteService, mock(MealPrepTimelineService.class),
                mapper, groupService, null, null, null, hpRepo, wRepo, diaryRepo, null
        );
        MockHttpServletRequest req = new MockHttpServletRequest();
        req.setAttribute("accountId", accountId);

        Map<String, Object> report = controller.getMonthlyReport(30, req);
        assertEquals(Boolean.TRUE, report.get("sharedHousehold"));
        Map<String, Object> health = (Map<String, Object>) report.get("health");
        assertEquals(-1.2, health.get("weightDeltaKg"));
        Map<String, Object> nutrition = (Map<String, Object>) report.get("nutrition");
        assertEquals(1820L, ((Number) nutrition.get("avgDailyCalories")).longValue());
        Map<String, Object> spending = (Map<String, Object>) report.get("spending");
        assertEquals(46000L, ((Number) spending.get("actualVnd")).longValue());
    }

    @Test
    void smartNotificationScheduler_createsDeduplicatedExpiryMealPlanAndStreakReminders() {
        UUID accountId = UUID.randomUUID();
        ThongBaoRepository notifRepo = mock(ThongBaoRepository.class);
        NguyenLieuRepository fridgeRepo = mock(NguyenLieuRepository.class);
        KeHoachBuaAnRepository planRepo = mock(KeHoachBuaAnRepository.class);
        EngagementService engagement = mock(EngagementService.class);
        LearningAndProgressionService learning = mock(LearningAndProgressionService.class);

        when(engagement.isNotificationEnabled(eq(accountId), any())).thenReturn(true);

        NguyenLieuTuLanh soonItem = new NguyenLieuTuLanh();
        soonItem.setName("Thịt heo");
        soonItem.setExpiryDate(LocalDate.now().plusDays(1));
        when(fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId)).thenReturn(List.of(soonItem));

        KeHoachBuaAn plan = new KeHoachBuaAn();
        plan.setActive(true);
        ChiTietKeHoachBuaAn slot = new ChiTietKeHoachBuaAn();
        slot.setDayOrder(LocalDate.now().getDayOfWeek().getValue() - DayOfWeek.MONDAY.getValue());
        slot.setDishName("Canh chua cá lóc");
        plan.setItems(List.of(slot));
        when(planRepo.findFirstByAccountIdAndActiveTrueOrderByUpdatedAtDesc(accountId)).thenReturn(Optional.of(plan));

        when(learning.getProgressionSnapshot(accountId)).thenReturn(
                new LearningAndProgressionService.ProgressionSnapshotDto(
                        120, 2, 4, null, false, 80, 3, 2, 5, 2, 1, 0, 1, false, null, List.of()
                )
        );

        List<ThongBao> stored = new ArrayList<>();
        when(notifRepo.findByAccountIdOrderByCreatedAtDesc(accountId)).thenAnswer(inv -> new ArrayList<>(stored));
        when(notifRepo.saveAll(any())).thenAnswer(inv -> {
            @SuppressWarnings("unchecked")
            List<ThongBao> batch = (List<ThongBao>) inv.getArgument(0);
            for (ThongBao tb : batch) {
                org.springframework.test.util.ReflectionTestUtils.setField(tb, "createdAt", LocalDateTime.now());
                stored.add(tb);
            }
            return batch;
        });

        SmartNotificationScheduler scheduler = new SmartNotificationScheduler(
                notifRepo, fridgeRepo, planRepo, engagement, learning);

        List<ThongBao> created = scheduler.syncSmartRemindersForAccount(accountId);
        assertEquals(3, created.size());
        assertTrue(created.stream().anyMatch(n -> "expiry".equals(n.getType()) && n.getContent().contains("Thịt heo")));
        assertTrue(created.stream().anyMatch(n -> "meal_plan".equals(n.getType()) && n.getContent().contains("Canh chua cá lóc")));
        assertTrue(created.stream().anyMatch(n -> "system".equals(n.getType()) && n.getContent().contains("4 ngày")));

        // Đồng bộ lại lần 2 trong cùng ngày không được tạo trùng lặp
        List<ThongBao> duplicateRun = scheduler.syncSmartRemindersForAccount(accountId);
        assertTrue(duplicateRun.isEmpty());
    }

    private static BuocNau step(int order, String content) {
        BuocNau b = new BuocNau();
        b.setContent(content);
        b.setTitle("Bước " + order);
        return b;
    }
}
