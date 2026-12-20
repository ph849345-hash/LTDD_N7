package vn.smartcook.nutrition;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.nutrition.NutritionHealthDtos.*;
import vn.smartcook.personalization.SoThichAnUong;
import vn.smartcook.personalization.SoThichAnUongRepository;

class HealthProfileServiceTest {
    private HoSoSucKhoeRepository healthRepo;
    private LichSuCanNangRepository weightRepo;
    private SoThichAnUongRepository prefRepo;
    private TaiKhoanRepository accountRepo;
    private HealthProfileService service;

    @BeforeEach
    void setUp() {
        healthRepo = mock(HoSoSucKhoeRepository.class);
        weightRepo = mock(LichSuCanNangRepository.class);
        prefRepo = mock(SoThichAnUongRepository.class);
        accountRepo = mock(TaiKhoanRepository.class);
        service = new HealthProfileService(healthRepo, weightRepo, prefRepo, accountRepo);
    }

    @Test
    void evaluateBmi_classifiesAdultWhoThresholdsAccurately() {
        BmiEvaluationDto under = service.evaluateBmi(50.0, 170.0, 24);
        assertEquals(17.3, under.bmi());
        assertTrue(under.isAdult());
        assertTrue(under.adultClassificationApplicable());
        assertEquals("underweight", under.categoryCode());
        assertEquals("Thiếu cân", under.categoryLabel());

        BmiEvaluationDto normal = service.evaluateBmi(62.0, 170.0, 24);
        assertEquals(21.5, normal.bmi());
        assertEquals("normal", normal.categoryCode());
        assertEquals("Bình thường", normal.categoryLabel());
        assertNotNull(normal.minHealthyWeightKg());
        assertNotNull(normal.maxHealthyWeightKg());

        BmiEvaluationDto over = service.evaluateBmi(78.0, 170.0, 30);
        assertEquals(27.0, over.bmi());
        assertEquals("overweight", over.categoryCode());
        assertEquals("Thừa cân", over.categoryLabel());

        BmiEvaluationDto obese = service.evaluateBmi(92.0, 170.0, 35);
        assertEquals(31.8, obese.bmi());
        assertEquals("obese", obese.categoryCode());
        assertEquals("Béo phì", obese.categoryLabel());
    }

    @Test
    void evaluateBmi_doesNotApplyAdultClassificationToChildrenUnder18() {
        BmiEvaluationDto child = service.evaluateBmi(42.0, 150.0, 12);
        assertEquals(18.7, child.bmi());
        assertFalse(child.isAdult());
        assertFalse(child.adultClassificationApplicable());
        assertEquals("child_not_applicable", child.categoryCode());
        assertNull(child.minHealthyWeightKg());
        assertNull(child.maxHealthyWeightKg());
        assertTrue(child.guidance().contains("dưới 18 tuổi"));
    }

    @Test
    void evaluateBmi_rejectsZeroOrNegativeHeightWeightAndInvalidAge() {
        ResponseStatusException e1 = assertThrows(ResponseStatusException.class,
                () -> service.evaluateBmi(60.0, 0.0, 25));
        assertEquals(HttpStatus.BAD_REQUEST, e1.getStatusCode());

        ResponseStatusException e2 = assertThrows(ResponseStatusException.class,
                () -> service.evaluateBmi(-5.0, 170.0, 25));
        assertEquals(HttpStatus.BAD_REQUEST, e2.getStatusCode());

        ResponseStatusException e3 = assertThrows(ResponseStatusException.class,
                () -> service.evaluateBmi(60.0, -165.0, 25));
        assertEquals(HttpStatus.BAD_REQUEST, e3.getStatusCode());

        ResponseStatusException e4 = assertThrows(ResponseStatusException.class,
                () -> service.evaluateBmi(60.0, 170.0, 0));
        assertEquals(HttpStatus.BAD_REQUEST, e4.getStatusCode());
    }

    @Test
    void saveHealthProfile_blocksWeightLossGoalForChildOrPregnant() {
        UUID uid = UUID.randomUUID();
        HealthProfileRequest childLose = new HealthProfileRequest(
                14, "nu", 155.0, 48.0, "van_dong_vua", "giam_can", null,
                List.of("can_bang"), List.of(), List.of(), false, null
        );
        ResponseStatusException ex1 = assertThrows(ResponseStatusException.class,
                () -> service.saveHealthProfile(uid, childLose));
        assertEquals(HttpStatus.BAD_REQUEST, ex1.getStatusCode());

        HealthProfileRequest pregnantLose = new HealthProfileRequest(
                28, "nu", 160.0, 62.0, "van_dong_nhe", "giam_can", null,
                List.of("can_bang"), List.of(), List.of(), true, null
        );
        ResponseStatusException ex2 = assertThrows(ResponseStatusException.class,
                () -> service.saveHealthProfile(uid, pregnantLose));
        assertEquals(HttpStatus.BAD_REQUEST, ex2.getStatusCode());
    }

    @Test
    void saveHealthProfile_savesProfileSyncsFoodPreferencesAndLogsWeightHistory() {
        UUID uid = UUID.randomUUID();
        when(healthRepo.findById(uid)).thenReturn(Optional.empty());
        when(healthRepo.save(any(HoSoSucKhoe.class))).thenAnswer(inv -> inv.getArgument(0));
        when(prefRepo.findById(uid)).thenReturn(Optional.empty());
        when(prefRepo.save(any(SoThichAnUong.class))).thenAnswer(inv -> inv.getArgument(0));
        when(accountRepo.findById(uid)).thenReturn(Optional.empty());
        when(weightRepo.findTopByAccountIdAndRecordedDateOrderByCreatedAtDesc(eq(uid), any()))
                .thenReturn(Optional.empty());

        List<LichSuCanNang> savedWeights = new ArrayList<>();
        when(weightRepo.save(any(LichSuCanNang.class))).thenAnswer(inv -> {
            LichSuCanNang w = inv.getArgument(0);
            if (w.getId() == null) w.setId(UUID.randomUUID());
            savedWeights.add(w);
            return w;
        });
        when(weightRepo.findByAccountIdOrderByRecordedDateAscCreatedAtAsc(uid))
                .thenAnswer(inv -> List.copyOf(savedWeights));

        HealthProfileRequest req = new HealthProfileRequest(
                22, "nu", 160.0, 52.0, "van_dong_vua", "duy_tri", 51.0,
                List.of("it_duong", "giau_protein", "han_che_muoi"),
                List.of("Tôm", "Mắm tôm"),
                List.of("Hành lá"),
                false,
                "Khỏe mạnh"
        );

        HealthOverviewResponse res = service.saveHealthProfile(uid, req);

        assertTrue(res.configured());
        assertEquals(20.3, res.bmi().bmi());
        assertEquals("normal", res.bmi().categoryCode());
        assertEquals(1, res.weightHistory().size());
        assertEquals(52.0, res.weightHistory().get(0).weightKg());

        verify(prefRepo).save(argThat(p ->
                p.getAccountId().equals(uid)
                        && p.getDiets().contains("it_duong")
                        && p.getDiets().contains("giau_dam")
                        && p.getAllergies().contains("Tôm")
                        && p.getDislikes().contains("Hành lá")
        ));
    }

    @Test
    void deleteWeightEntry_rejectsForeignOwnership() {
        UUID userA = UUID.randomUUID();
        UUID entryId = UUID.randomUUID();
        when(weightRepo.findByIdAndAccountId(entryId, userA)).thenReturn(Optional.empty());

        ResponseStatusException ex = assertThrows(ResponseStatusException.class,
                () -> service.deleteWeightEntry(userA, entryId));
        assertEquals(HttpStatus.NOT_FOUND, ex.getStatusCode());
        verify(weightRepo, never()).delete(any());
    }

    @Test
    void addWeightEntry_updatesLatestProfileWeightAndComputesDeltas() {
        UUID uid = UUID.randomUUID();
        HoSoSucKhoe existing = new HoSoSucKhoe();
        existing.setAccountId(uid);
        existing.setAge(25);
        existing.setGender("nam");
        existing.setHeightCm(new BigDecimal("175.00"));
        existing.setWeightKg(new BigDecimal("72.00"));

        LichSuCanNang older = new LichSuCanNang();
        older.setId(UUID.randomUUID());
        older.setAccountId(uid);
        older.setRecordedDate(LocalDate.now().minusDays(7));
        older.setWeightKg(new BigDecimal("72.00"));
        older.setHeightCm(new BigDecimal("175.00"));
        older.setBmi(new BigDecimal("23.50"));

        List<LichSuCanNang> store = new ArrayList<>();
        store.add(older);

        when(healthRepo.findById(uid)).thenReturn(Optional.of(existing));
        when(healthRepo.save(any(HoSoSucKhoe.class))).thenAnswer(inv -> inv.getArgument(0));
        when(prefRepo.findById(uid)).thenReturn(Optional.empty());
        when(accountRepo.findById(uid)).thenReturn(Optional.empty());
        when(weightRepo.save(any(LichSuCanNang.class))).thenAnswer(inv -> {
            LichSuCanNang e = inv.getArgument(0);
            if (e.getId() == null) e.setId(UUID.randomUUID());
            store.add(e);
            return e;
        });
        when(weightRepo.findByAccountIdOrderByRecordedDateAscCreatedAtAsc(uid))
                .thenAnswer(inv -> List.copyOf(store));

        HealthOverviewResponse res = service.addWeightEntry(
                uid,
                new WeightEntryRequest(70.5, null, LocalDate.now(), "Sau 1 tuần ăn lành mạnh")
        );

        assertEquals(2, res.weightHistory().size());
        assertEquals(-1.5, res.weightHistory().get(1).deltaFromPreviousKg());
        assertEquals(-1.5, res.weightSummary().totalChangeKg());
        assertEquals(70.5, res.profile().weightKg());
        assertEquals(23.0, res.bmi().bmi());
    }
}
