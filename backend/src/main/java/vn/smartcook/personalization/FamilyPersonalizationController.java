package vn.smartcook.personalization;

import jakarta.servlet.http.HttpServletRequest;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.nutrition.HoSoSucKhoeRepository;

/**
 * Quản lý cá nhân hóa ăn uống (Chức năng 4, 5, 6, 11):
 * - Sở thích ăn uống, chế độ dinh dưỡng, dị ứng & nguyên liệu không thích của hộ gia đình
 * - Hồ sơ từng thành viên gia đình (Trẻ em, Người lớn, Người lớn tuổi, Phụ nữ mang thai)
 */
@RestController
@RequestMapping("/api/personalization")
public class FamilyPersonalizationController {
    private final SoThichAnUongRepository prefRepo;
    private final ThanhVienGiaDinhRepository memberRepo;
    private HoSoSucKhoeRepository healthProfileRepo;

    @Autowired(required = false)
    public void setHealthProfileRepo(HoSoSucKhoeRepository healthProfileRepo) {
        this.healthProfileRepo = healthProfileRepo;
    }

    public FamilyPersonalizationController(
            SoThichAnUongRepository prefRepo,
            ThanhVienGiaDinhRepository memberRepo
    ) {
        this.prefRepo = prefRepo;
        this.memberRepo = memberRepo;
    }

    @GetMapping
    public Map<String, Object> getOverview(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        SoThichAnUong pref = prefRepo.findById(accountId).orElseGet(() -> defaultPref(accountId));
        List<ThanhVienGiaDinh> members = memberRepo.findByAccountIdOrderByCreatedAtAsc(accountId);
        return buildOverviewResponse(pref, members);
    }

    @GetMapping("/preferences")
    public Map<String, Object> getPreferences(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        SoThichAnUong pref = prefRepo.findById(accountId).orElseGet(() -> defaultPref(accountId));
        return Map.of("preferences", toPrefDto(pref));
    }

    @PutMapping("/preferences")
    @Transactional
    public Map<String, Object> updatePreferences(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        SoThichAnUong pref = prefRepo.findById(accountId).orElseGet(() -> defaultPref(accountId));

        if (body.containsKey("likes")) {
            pref.setLikes(DietaryTagClassifier.joinCsv(readStringList(body.get("likes"))));
        }
        if (body.containsKey("diets")) {
            List<String> normalizedDiets = readStringList(body.get("diets")).stream()
                    .map(DietaryTagClassifier::normalizeDiet)
                    .filter(s -> !s.isEmpty())
                    .toList();
            pref.setDiets(DietaryTagClassifier.joinCsv(normalizedDiets));
        }
        if (body.containsKey("allergies")) {
            pref.setAllergies(DietaryTagClassifier.joinCsv(readStringList(body.get("allergies"))));
        }
        if (body.containsKey("dislikes")) {
            pref.setDislikes(DietaryTagClassifier.joinCsv(readStringList(body.get("dislikes"))));
        }
        if (body.get("autoApplyFamilyFilter") instanceof Boolean b) {
            pref.setAutoApplyFamilyFilter(b);
        }

        pref = prefRepo.save(pref);
        syncFoodPrefsBackToHealthProfile(accountId, pref);
        List<ThanhVienGiaDinh> members = memberRepo.findByAccountIdOrderByCreatedAtAsc(accountId);
        Map<String, Object> res = new LinkedHashMap<>(buildOverviewResponse(pref, members));
        res.put("message", "Đã lưu thiết lập sở thích ăn uống và dị ứng!");
        return res;
    }

    private void syncFoodPrefsBackToHealthProfile(UUID accountId, SoThichAnUong pref) {
        if (healthProfileRepo == null) return;
        healthProfileRepo.findById(accountId).ifPresent(hp -> {
            List<String> hDiets = new ArrayList<>();
            for (String d : DietaryTagClassifier.splitCsv(pref.getDiets())) {
                switch (d) {
                    case DietaryTagClassifier.DIET_VEGETARIAN -> hDiets.add("an_chay");
                    case DietaryTagClassifier.DIET_LOW_OIL -> hDiets.add("it_chat_beo");
                    case DietaryTagClassifier.DIET_LOW_SUGAR -> hDiets.add("it_duong");
                    case DietaryTagClassifier.DIET_HIGH_PROTEIN -> hDiets.add("giau_protein");
                    case "han_che_muoi" -> hDiets.add("han_che_muoi");
                    default -> { }
                }
            }
            if (hDiets.isEmpty()) hDiets.add("can_bang");
            hp.setDietModes(DietaryTagClassifier.joinCsv(hDiets));
            hp.setAllergies(pref.getAllergies());
            hp.setDislikes(pref.getDislikes());
            healthProfileRepo.save(hp);
        });
    }

    @GetMapping("/members")
    public Map<String, Object> listMembers(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        List<Map<String, Object>> dtos = memberRepo.findByAccountIdOrderByCreatedAtAsc(accountId).stream()
                .map(FamilyPersonalizationController::toMemberDto)
                .toList();
        return Map.of("members", dtos, "total", dtos.size());
    }

    @PostMapping("/members")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> createMember(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        String name = str(body.get("name"));
        if (name.length() < 1 || name.length() > 100) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập tên thành viên (tối đa 100 ký tự).");
        }
        ThanhVienGiaDinh m = new ThanhVienGiaDinh();
        m.setAccountId(accountId);
        applyMemberFields(m, body, name);
        m = memberRepo.save(m);
        return Map.of(
                "member", toMemberDto(m),
                "message", "Đã thêm hồ sơ thành viên \"" + m.getName() + "\"."
        );
    }

    @PatchMapping("/members/{id}")
    @Transactional
    public Map<String, Object> updateMember(
            @PathVariable UUID id,
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request);
        ThanhVienGiaDinh m = memberRepo.findByIdAndAccountId(id, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy hồ sơ thành viên."));
        String name = body.containsKey("name") ? str(body.get("name")) : m.getName();
        if (name.isEmpty() || name.length() > 100) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên thành viên không hợp lệ.");
        }
        applyMemberFields(m, body, name);
        m = memberRepo.save(m);
        return Map.of(
                "member", toMemberDto(m),
                "message", "Đã cập nhật hồ sơ thành viên \"" + m.getName() + "\"."
        );
    }

    @DeleteMapping("/members/{id}")
    @Transactional
    public Map<String, Object> deleteMember(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        ThanhVienGiaDinh m = memberRepo.findByIdAndAccountId(id, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy hồ sơ thành viên."));
        memberRepo.delete(m);
        return Map.of("deleted", true, "message", "Đã xóa hồ sơ thành viên.");
    }

    private void applyMemberFields(ThanhVienGiaDinh m, Map<String, Object> body, String name) {
        m.setName(name);
        if (body.containsKey("groupType")) {
            String gt = DietaryTagClassifier.normalizeAudience(str(body.get("groupType")));
            m.setGroupType(gt.isEmpty() ? DietaryTagClassifier.AUDIENCE_ADULT : gt);
        }
        if (body.containsKey("age")) {
            Object rawAge = body.get("age");
            if (rawAge == null || rawAge.toString().isBlank()) {
                m.setAge(null);
            } else {
                try {
                    int parsed = (rawAge instanceof Number n) ? n.intValue() : Integer.parseInt(rawAge.toString().trim());
                    m.setAge(Math.max(0, Math.min(120, parsed)));
                } catch (NumberFormatException ignored) {
                    m.setAge(null);
                }
            }
        }
        if (body.containsKey("diets")) {
            List<String> normDiets = readStringList(body.get("diets")).stream()
                    .map(DietaryTagClassifier::normalizeDiet)
                    .filter(s -> !s.isEmpty())
                    .toList();
            m.setDiets(DietaryTagClassifier.joinCsv(normDiets));
        }
        if (body.containsKey("allergies")) {
            m.setAllergies(DietaryTagClassifier.joinCsv(readStringList(body.get("allergies"))));
        }
        if (body.containsKey("dislikes")) {
            m.setDislikes(DietaryTagClassifier.joinCsv(readStringList(body.get("dislikes"))));
        }
        if (body.containsKey("note")) {
            String note = str(body.get("note"));
            m.setNote(note.length() > 400 ? note.substring(0, 400) : (note.isEmpty() ? null : note));
        }
    }

    private static Map<String, Object> buildOverviewResponse(SoThichAnUong pref, List<ThanhVienGiaDinh> members) {
        Set<String> activeAudiences = new LinkedHashSet<>();
        Set<String> activeDiets = new LinkedHashSet<>(DietaryTagClassifier.splitCsv(pref.getDiets()));
        Set<String> allAllergies = new LinkedHashSet<>(DietaryTagClassifier.splitCsv(pref.getAllergies()));
        Set<String> allDislikes = new LinkedHashSet<>(DietaryTagClassifier.splitCsv(pref.getDislikes()));

        for (ThanhVienGiaDinh m : members) {
            String gt = DietaryTagClassifier.normalizeAudience(m.getGroupType());
            if (!gt.isEmpty() && !DietaryTagClassifier.AUDIENCE_ADULT.equals(gt)) {
                activeAudiences.add(gt);
            }
            activeDiets.addAll(DietaryTagClassifier.splitCsv(m.getDiets()));
            allAllergies.addAll(DietaryTagClassifier.splitCsv(m.getAllergies()));
            allDislikes.addAll(DietaryTagClassifier.splitCsv(m.getDislikes()));
        }

        Map<String, Object> summary = new LinkedHashMap<>();
        summary.put("totalMembers", Math.max(1, members.size()));
        summary.put("memberProfileCount", members.size());
        summary.put("activeAudiences", new ArrayList<>(activeAudiences));
        summary.put("activeDiets", new ArrayList<>(activeDiets));
        summary.put("allAllergies", new ArrayList<>(allAllergies));
        summary.put("allDislikes", new ArrayList<>(allDislikes));

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("preferences", toPrefDto(pref));
        out.put("members", members.stream().map(FamilyPersonalizationController::toMemberDto).toList());
        out.put("summary", summary);
        return out;
    }

    public static Map<String, Object> toPrefDto(SoThichAnUong pref) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("likes", DietaryTagClassifier.splitCsv(pref.getLikes()));
        m.put("diets", DietaryTagClassifier.splitCsv(pref.getDiets()));
        m.put("allergies", DietaryTagClassifier.splitCsv(pref.getAllergies()));
        m.put("dislikes", DietaryTagClassifier.splitCsv(pref.getDislikes()));
        m.put("autoApplyFamilyFilter", pref.isAutoApplyFamilyFilter());
        return m;
    }

    public static Map<String, Object> toMemberDto(ThanhVienGiaDinh tv) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", tv.getId() != null ? tv.getId().toString() : "");
        m.put("name", tv.getName());
        m.put("groupType", tv.getGroupType());
        m.put("groupLabel", groupLabel(tv.getGroupType()));
        m.put("age", tv.getAge());
        m.put("diets", DietaryTagClassifier.splitCsv(tv.getDiets()));
        m.put("allergies", DietaryTagClassifier.splitCsv(tv.getAllergies()));
        m.put("dislikes", DietaryTagClassifier.splitCsv(tv.getDislikes()));
        m.put("note", tv.getNote() != null ? tv.getNote() : "");
        return m;
    }

    private static String groupLabel(String groupType) {
        return switch (DietaryTagClassifier.normalizeAudience(groupType)) {
            case DietaryTagClassifier.AUDIENCE_CHILDREN -> "Trẻ em";
            case DietaryTagClassifier.AUDIENCE_ELDERLY -> "Người lớn tuổi";
            case DietaryTagClassifier.AUDIENCE_PREGNANT -> "Phụ nữ mang thai";
            default -> "Người lớn";
        };
    }

    private static SoThichAnUong defaultPref(UUID accountId) {
        SoThichAnUong p = new SoThichAnUong();
        p.setAccountId(accountId);
        return p;
    }

    private static List<String> readStringList(Object raw) {
        if (raw == null) return List.of();
        if (raw instanceof List<?> list) {
            return list.stream()
                    .filter(Objects::nonNull)
                    .map(Object::toString)
                    .map(String::trim)
                    .filter(s -> !s.isEmpty())
                    .toList();
        }
        return DietaryTagClassifier.splitCsv(raw.toString());
    }

    private static String str(Object o) {
        return o == null ? "" : o.toString().trim();
    }

    private UUID requireAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập để thiết lập cá nhân hóa.");
    }
}
