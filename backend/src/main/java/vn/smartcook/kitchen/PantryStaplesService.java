package vn.smartcook.kitchen;

import java.math.BigDecimal;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.shopping.DanhSachDiCho;
import vn.smartcook.shopping.DiChoRepository;

/**
 * Tủ gia vị nền luôn có sẵn (Nước mắm, Muối, Đường, Tiêu, Dầu ăn, Tỏi, Hành tím...):
 * - Tự động khởi tạo 12 gia vị cốt lõi với co_san = true cho mỗi tài khoản.
 * - Loại trừ các gia vị đang còn sẵn khỏi danh sách nguyên liệu thiếu và Đi chợ tuần.
 * - Hỗ trợ 1 chạm "Vừa hết" -> đánh dấu hết + đẩy thẳng vào Danh sách Đi chợ.
 */
@Service
public class PantryStaplesService {
    private record DefaultStaple(String name, String category, String unit, int priceVnd) {}

    private static final List<DefaultStaple> DEFAULT_STAPLES = List.of(
            new DefaultStaple("Nước mắm", "Gia vị", "chai", 32000),
            new DefaultStaple("Muối", "Gia vị", "gói", 8000),
            new DefaultStaple("Đường", "Gia vị", "gói", 26000),
            new DefaultStaple("Tiêu xay", "Gia vị", "lọ", 25000),
            new DefaultStaple("Dầu ăn", "Gia vị", "chai", 52000),
            new DefaultStaple("Tỏi", "Gia vị", "củ", 15000),
            new DefaultStaple("Hành tím", "Gia vị", "củ", 18000),
            new DefaultStaple("Hạt nêm", "Gia vị", "gói", 34000),
            new DefaultStaple("Nước tương", "Gia vị", "chai", 28000),
            new DefaultStaple("Giấm ăn", "Gia vị", "chai", 16000),
            new DefaultStaple("Ớt tươi", "Gia vị", "lạng", 10000),
            new DefaultStaple("Gừng", "Gia vị", "nhánh", 12000)
    );

    private final GiaViNenRepository stapleRepo;
    private final DiChoRepository shoppingRepo;
    private FamilyGroupService familyGroupService;
    private LearnedPriceService learnedPriceService;
    private FamilySyncEventService syncEventService;

    @Autowired(required = false)
    public void setFamilyGroupService(FamilyGroupService familyGroupService) {
        this.familyGroupService = familyGroupService;
    }

    @Autowired(required = false)
    public void setLearnedPriceService(LearnedPriceService learnedPriceService) {
        this.learnedPriceService = learnedPriceService;
    }

    @Autowired(required = false)
    public void setSyncEventService(FamilySyncEventService syncEventService) {
        this.syncEventService = syncEventService;
    }

    public PantryStaplesService(GiaViNenRepository stapleRepo, DiChoRepository shoppingRepo) {
        this.stapleRepo = stapleRepo;
        this.shoppingRepo = shoppingRepo;
    }

    @Transactional
    public List<Map<String, Object>> listStaples(UUID accountId) {
        List<GiaViNen> items = ensureSeeded(accountId);
        return items.stream().map(this::toDto).toList();
    }

    @Transactional
    public List<GiaViNen> ensureSeeded(UUID accountId) {
        List<GiaViNen> existing = stapleRepo.findByAccountIdOrderByNameAsc(accountId);
        if (!existing.isEmpty()) {
            return existing;
        }
        List<GiaViNen> created = new ArrayList<>(DEFAULT_STAPLES.size());
        for (DefaultStaple def : DEFAULT_STAPLES) {
            GiaViNen g = new GiaViNen();
            g.setAccountId(accountId);
            g.setName(def.name());
            g.setNormalizedName(FridgeController.normalizeName(def.name()));
            g.setCategory(def.category());
            g.setUnit(def.unit());
            g.setDefaultPriceVnd(def.priceVnd());
            g.setInStock(true);
            created.add(g);
        }
        return stapleRepo.saveAll(created);
    }

    @Transactional(readOnly = true)
    public Set<String> getAvailableStapleNamesNormalized(UUID accountId) {
        if (accountId == null) return Set.of();
        List<GiaViNen> items = stapleRepo.findByAccountIdOrderByNameAsc(accountId);
        if (items.isEmpty()) {
            // Tài khoản mới chưa mở tủ gia vị lần nào vẫn mặc định có sẵn 12 gia vị cốt lõi
            Set<String> defs = new LinkedHashSet<>();
            for (DefaultStaple d : DEFAULT_STAPLES) {
                defs.add(FridgeController.normalizeName(d.name()));
            }
            return defs;
        }
        Set<String> out = new LinkedHashSet<>();
        for (GiaViNen g : items) {
            if (g.isInStock() && g.getNormalizedName() != null && !g.getNormalizedName().isBlank()) {
                out.add(g.getNormalizedName());
            }
        }
        return out;
    }

    public static boolean matchesAvailableStaple(String ingredientName, Set<String> availableNormalized) {
        if (ingredientName == null || ingredientName.isBlank() || availableNormalized == null || availableNormalized.isEmpty()) {
            return false;
        }
        String normIng = FridgeController.normalizeName(ingredientName);
        if (normIng.isEmpty()) return false;
        for (String stapleNorm : availableNormalized) {
            if (normIng.equals(stapleNorm)) return true;
            // Tránh khớp nhầm "đậu phộng" với "đường" hoặc "nước lọc" với "nước mắm"
            if (stapleNorm.length() >= 3 && hasWholePhrase(normIng, stapleNorm)) {
                return true;
            }
        }
        return false;
    }

    private static boolean hasWholePhrase(String haystack, String needle) {
        int idx = haystack.indexOf(needle);
        if (idx < 0) return false;
        boolean leftOk = idx == 0 || haystack.charAt(idx - 1) == ' ';
        int end = idx + needle.length();
        boolean rightOk = end == haystack.length() || haystack.charAt(end) == ' ';
        return leftOk && rightOk;
    }

    @Transactional
    public Map<String, Object> toggleOrAddStaple(UUID accountId, Map<String, Object> body) {
        if (body == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu thông tin gia vị nền.");
        }
        ensureSeeded(accountId);
        GiaViNen target = null;
        if (body.get("id") != null && !body.get("id").toString().isBlank()) {
            try {
                UUID id = UUID.fromString(body.get("id").toString().trim());
                target = stapleRepo.findByIdAndAccountId(id, accountId).orElse(null);
            } catch (IllegalArgumentException ignored) {}
        }
        if (target == null && body.get("name") != null && !body.get("name").toString().isBlank()) {
            String rawName = body.get("name").toString().trim();
            String norm = FridgeController.normalizeName(rawName);
            target = stapleRepo.findByAccountIdAndNormalizedName(accountId, norm).orElseGet(() -> {
                GiaViNen g = new GiaViNen();
                g.setAccountId(accountId);
                g.setName(rawName.length() > 120 ? rawName.substring(0, 120) : rawName);
                g.setNormalizedName(norm.length() > 120 ? norm.substring(0, 120) : norm);
                g.setCategory("Gia vị");
                String u = body.get("unit") != null && !body.get("unit").toString().isBlank()
                        ? body.get("unit").toString().trim() : "chai";
                g.setUnit(u.length() > 30 ? u.substring(0, 30) : u);
                int price = body.get("defaultPriceVnd") instanceof Number n ? Math.max(0, n.intValue()) : 20000;
                g.setDefaultPriceVnd(price);
                g.setInStock(true);
                return g;
            });
        }
        if (target == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy gia vị nền.");
        }

        if (body.containsKey("inStock")) {
            target.setInStock(Boolean.TRUE.equals(body.get("inStock")));
        } else if (target.getId() != null) {
            target.setInStock(!target.isInStock());
        }
        target = stapleRepo.save(target);

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("staple", toDto(target));
        res.put("staples", listStaples(accountId));
        res.put("message", target.isInStock()
                ? "Đã bật sẵn có \"" + target.getName() + "\" trong tủ gia vị nền."
                : "Đã đánh dấu tạm hết \"" + target.getName() + "\".");
        return res;
    }

    @Transactional
    public Map<String, Object> markOutAndAddToShopping(UUID accountId, UUID stapleId) {
        ensureSeeded(accountId);
        GiaViNen target = stapleRepo.findByIdAndAccountId(stapleId, accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy gia vị nền."));
        target.setInStock(false);
        target = stapleRepo.save(target);

        UUID groupId = familyGroupService != null
                ? familyGroupService.resolveActiveGroupId(accountId).orElse(null)
                : null;
        List<DanhSachDiCho> existingShopping = groupId != null
                ? shoppingRepo.findByFamilyGroupIdOrderByCreatedAtDesc(groupId)
                : shoppingRepo.findByAccountIdOrderByCreatedAtDesc(accountId);

        final String stapleName = target.getName();
        DanhSachDiCho matchingUnbought = existingShopping.stream()
                .filter(s -> !s.isBought() && FridgeController.matchesIngredientName(s.getName(), stapleName))
                .findFirst()
                .orElse(null);

        DanhSachDiCho shoppingItem;
        if (matchingUnbought != null) {
            shoppingItem = matchingUnbought;
        } else {
            int learned = learnedPriceService != null
                    ? learnedPriceService.estimatePriceForIngredient(accountId, target.getName(), 1.0, target.getUnit())
                    : 0;
            int price = learned > 0 ? learned : target.getDefaultPriceVnd();
            DanhSachDiCho item = new DanhSachDiCho();
            item.setAccountId(accountId);
            item.setFamilyGroupId(groupId);
            item.setName(target.getName());
            item.setAmount(BigDecimal.ONE);
            item.setUnit(target.getUnit());
            item.setPrice(price);
            item.setSourceType("pantry_staple");
            item.setSourceNote("Tủ gia vị nền báo vừa hết");
            item.setCategory("Gia vị");
            item.setBought(false);
            shoppingItem = shoppingRepo.save(item);
        }

        if (syncEventService != null) {
            UUID ch = groupId != null ? groupId : accountId;
            syncEventService.publishToChannel(ch, accountId, "shopping", "pantry_out",
                    "Gia vị nền \"" + target.getName() + "\" vừa hết -> đã thêm vào Đi chợ");
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("staple", toDto(target));
        res.put("staples", listStaples(accountId));
        res.put("addedShoppingItemId", shoppingItem.getId().toString());
        res.put("message", "Đã đánh dấu \"" + target.getName() + "\" vừa hết và thêm vào Danh sách đi chợ.");
        return res;
    }

    private Map<String, Object> toDto(GiaViNen g) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", g.getId().toString());
        m.put("name", g.getName());
        m.put("category", g.getCategory());
        m.put("inStock", g.isInStock());
        m.put("unit", g.getUnit());
        m.put("defaultPriceVnd", g.getDefaultPriceVnd());
        return m;
    }
}
