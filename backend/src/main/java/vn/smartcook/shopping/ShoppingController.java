package vn.smartcook.shopping;

import jakarta.servlet.http.HttpServletRequest;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;

@RestController
@RequestMapping("/api/shopping")
public class ShoppingController {
    private final DiChoRepository shoppingRepo;
    private final NguyenLieuRepository fridgeRepo;

    public ShoppingController(DiChoRepository shoppingRepo, NguyenLieuRepository fridgeRepo) {
        this.shoppingRepo = shoppingRepo;
        this.fridgeRepo = fridgeRepo;
    }

    @GetMapping("/items")
    public Map<String, Object> listItems(HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        List<DanhSachDiCho> items = shoppingRepo.findByAccountIdOrderByCreatedAtAsc(accountId);
        if (items.isEmpty()) {
            // Seed 4 initial items if empty
            items = initSampleItems(accountId);
        }
        List<Map<String, Object>> list = items.stream().map(this::toDto).toList();
        return Map.of("items", list);
    }

    @PostMapping("/items")
    public Map<String, Object> addItem(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        String name = (String) body.get("name");
        Number amount = (Number) body.getOrDefault("amount", 1);
        String unit = (String) body.getOrDefault("unit", "phần");
        Number price = (Number) body.getOrDefault("price", 0);

        DanhSachDiCho item = new DanhSachDiCho();
        item.setAccountId(accountId);
        item.setName(name != null ? name.trim() : "Nguyên liệu");
        item.setAmount(BigDecimal.valueOf(amount.doubleValue()));
        item.setUnit(unit != null ? unit.trim() : "phần");
        item.setPrice(price.intValue());
        item.setBought(false);

        item = shoppingRepo.save(item);
        return Map.of("item", toDto(item));
    }

    @PatchMapping("/items/{id}/toggle")
    @Transactional
    public Map<String, Object> toggleBought(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        DanhSachDiCho item = shoppingRepo.findById(id)
                .filter(i -> i.getAccountId().equals(accountId))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy món hàng."));
        item.setBought(!item.isBought());
        shoppingRepo.save(item);
        return Map.of("item", toDto(item));
    }

    @DeleteMapping("/items/{id}")
    @Transactional
    public Map<String, String> deleteItem(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        DanhSachDiCho item = shoppingRepo.findById(id)
                .filter(i -> i.getAccountId().equals(accountId))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy món hàng."));
        shoppingRepo.delete(item);
        return Map.of("message", "Đã xóa khỏi danh sách đi chợ.");
    }

    @PostMapping("/add-to-fridge")
    @Transactional
    public Map<String, Object> addBoughtToFridge(HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        List<DanhSachDiCho> boughtItems = shoppingRepo.findByAccountIdAndBoughtTrue(accountId);
        if (boughtItems.isEmpty()) {
            return Map.of("addedCount", 0, "message", "Chưa có nguyên liệu nào được đánh dấu đã mua.");
        }

        int count = 0;
        for (DanhSachDiCho b : boughtItems) {
            NguyenLieuTuLanh fridgeItem = new NguyenLieuTuLanh();
            fridgeItem.setAccountId(accountId);
            fridgeItem.setName(b.getName());
            fridgeItem.setQuantity(b.getAmount());
            fridgeItem.setUnit(b.getUnit());
            fridgeItem.setExpiryDate(LocalDate.now().plusDays(4));
            fridgeRepo.save(fridgeItem);
            count++;
        }

        shoppingRepo.deleteAll(boughtItems);
        return Map.of("addedCount", count, "message", "Đã chuyển " + count + " nguyên liệu vào tủ lạnh thành công.");
    }

    private List<DanhSachDiCho> initSampleItems(UUID accountId) {
        List<DanhSachDiCho> seed = new ArrayList<>();
        seed.add(createSeed(accountId, "Thịt gà tươi", 500, "g", 65000, false));
        seed.add(createSeed(accountId, "Cá hồi fillet", 300, "g", 118000, false));
        seed.add(createSeed(accountId, "Gia vị sốt mật ong", 1, "gói", 12000, true));
        seed.add(createSeed(accountId, "Sữa tươi thanh trùng", 1, "hộp", 32000, false));
        return shoppingRepo.saveAll(seed);
    }

    private DanhSachDiCho createSeed(UUID accountId, String name, double amount, String unit, int price, boolean bought) {
        DanhSachDiCho d = new DanhSachDiCho();
        d.setAccountId(accountId);
        d.setName(name);
        d.setAmount(BigDecimal.valueOf(amount));
        d.setUnit(unit);
        d.setPrice(price);
        d.setBought(bought);
        return d;
    }

    private Map<String, Object> toDto(DanhSachDiCho item) {
        Map<String, Object> m = new HashMap<>();
        m.put("id", item.getId().toString());
        m.put("name", item.getName());
        m.put("amount", item.getAmount().doubleValue());
        m.put("unit", item.getUnit());
        m.put("price", item.getPrice());
        m.put("bought", item.isBought());
        return m;
    }

    private UUID getAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }
}
