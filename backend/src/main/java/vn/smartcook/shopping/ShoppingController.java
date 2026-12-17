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
        // Trả món mới thêm lên đầu để người dùng thấy ngay khi vừa thêm từ công thức
        List<DanhSachDiCho> items = shoppingRepo.findByAccountIdOrderByCreatedAtDesc(accountId);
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
        Object rawNote = body.get("sourceNote");
        String sourceNote = rawNote != null ? rawNote.toString().trim() : null;
        if (sourceNote != null && sourceNote.isEmpty()) sourceNote = null;
        if (sourceNote != null && sourceNote.length() > 200) sourceNote = sourceNote.substring(0, 200);

        DanhSachDiCho item = new DanhSachDiCho();
        item.setAccountId(accountId);
        item.setName(name != null ? name.trim() : "Nguyên liệu");
        item.setAmount(BigDecimal.valueOf(amount.doubleValue()));
        item.setUnit(unit != null ? unit.trim() : "phần");
        item.setPrice(Math.max(0, price.intValue()));
        item.setSourceNote(sourceNote);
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

    @PatchMapping("/items/{id}/price")
    @Transactional
    public Map<String, Object> updatePrice(
            @PathVariable UUID id,
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        DanhSachDiCho item = shoppingRepo.findById(id)
                .filter(i -> i.getAccountId().equals(accountId))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy món hàng."));
        Object rawPrice = body != null ? body.get("actualPrice") : null;
        if (rawPrice == null) {
            item.setActualPrice(null);
        } else if (rawPrice instanceof Number num) {
            item.setActualPrice(Math.max(0, num.intValue()));
        } else {
            try {
                item.setActualPrice(Math.max(0, Integer.parseInt(rawPrice.toString().trim())));
            } catch (NumberFormatException e) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Giá thực tế không hợp lệ.");
            }
        }
        shoppingRepo.save(item);
        return Map.of("item", toDto(item));
    }

    @PatchMapping("/items/{id}")
    @Transactional
    public Map<String, Object> updateItem(
            @PathVariable UUID id,
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request
    ) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        DanhSachDiCho item = shoppingRepo.findById(id)
                .filter(i -> i.getAccountId().equals(accountId))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy món hàng."));
        if (body != null) {
            if (body.get("name") instanceof String s && !s.trim().isEmpty()) {
                item.setName(s.trim());
            }
            if (body.get("price") instanceof Number n) {
                item.setPrice(Math.max(0, n.intValue()));
            }
            if (body.containsKey("actualPrice")) {
                Object rawActual = body.get("actualPrice");
                item.setActualPrice(rawActual instanceof Number n ? Math.max(0, n.intValue()) : null);
            }
            if (body.get("unit") instanceof String u && !u.trim().isEmpty()) {
                item.setUnit(u.trim());
            }
            if (body.get("amount") instanceof Number a) {
                item.setAmount(BigDecimal.valueOf(a.doubleValue()));
            }
        }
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

    @DeleteMapping("/items")
    @Transactional
    public Map<String, Object> clearItems(
            @RequestParam(required = false, defaultValue = "false") boolean boughtOnly,
            HttpServletRequest request
    ) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        if (boughtOnly) {
            shoppingRepo.deleteByAccountIdAndBoughtTrue(accountId);
            return Map.of("cleared", true, "message", "Đã xóa các món đã mua khỏi danh sách đi chợ.");
        }
        shoppingRepo.deleteByAccountId(accountId);
        return Map.of("cleared", true, "message", "Đã dọn sạch toàn bộ danh sách đi chợ.");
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
            fridgeItem.setCategory(vn.smartcook.fridge.FridgeController.inferCategory(b.getName()));
            fridgeItem.setPurchasedDate(LocalDate.now());
            fridgeItem.setExpiryDate(LocalDate.now().plusDays(4));
            fridgeRepo.save(fridgeItem);
            count++;
        }

        shoppingRepo.deleteAll(boughtItems);
        return Map.of("addedCount", count, "message", "Đã chuyển " + count + " nguyên liệu vào tủ lạnh thành công.");
    }

    private Map<String, Object> toDto(DanhSachDiCho item) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", item.getId().toString());
        m.put("name", item.getName());
        m.put("amount", item.getAmount().doubleValue());
        m.put("unit", item.getUnit());
        m.put("price", item.getPrice());
        m.put("actualPrice", item.getActualPrice());
        m.put("bought", item.isBought());
        m.put("sourceNote", item.getSourceNote() != null ? item.getSourceNote() : "");
        return m;
    }

    private UUID getAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }
}
