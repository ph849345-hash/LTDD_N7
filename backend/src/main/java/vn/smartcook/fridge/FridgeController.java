package vn.smartcook.fridge;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/fridge/items")
public class FridgeController {
    private final NguyenLieuRepository repository;
    public FridgeController(NguyenLieuRepository repository) { this.repository = repository; }

    @GetMapping
    Map<String, Object> list(HttpServletRequest request) {
        UUID accountId = accountId(request);
        return Map.of("items", repository.findByAccountIdOrderByExpiryDateAsc(accountId).stream().map(FridgeDto::from).toList());
    }

    @PostMapping
    Map<String, Object> create(@Valid @RequestBody IngredientRequest body, HttpServletRequest request) {
        NguyenLieuTuLanh item = new NguyenLieuTuLanh();
        item.setAccountId(accountId(request));
        apply(item, body);
        return Map.of("item", FridgeDto.from(repository.save(item)));
    }

    @PatchMapping("/{id}")
    Map<String, Object> update(@PathVariable UUID id, @Valid @RequestBody IngredientRequest body, HttpServletRequest request) {
        NguyenLieuTuLanh item = repository.findByIdAndAccountId(id, accountId(request))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy nguyên liệu."));
        apply(item, body);
        return Map.of("item", FridgeDto.from(repository.save(item)));
    }

    @DeleteMapping("/{id}")
    Map<String, String> delete(@PathVariable UUID id, HttpServletRequest request) {
        NguyenLieuTuLanh item = repository.findByIdAndAccountId(id, accountId(request))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy nguyên liệu."));
        repository.delete(item);
        return Map.of("message", "Đã xóa nguyên liệu.");
    }

    private void apply(NguyenLieuTuLanh item, IngredientRequest body) {
        item.setName(body.name().trim());
        item.setQuantity(body.quantity());
        item.setUnit(body.unit().trim());
        item.setExpiryDate(body.expiryDate());
    }

    private UUID accountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Phiên đăng nhập không hợp lệ.");
    }

    public record IngredientRequest(@NotBlank @Size(max = 150) String name,
                                    @NotNull @DecimalMin("0.001") BigDecimal quantity,
                                    @NotBlank @Size(max = 30) String unit,
                                    LocalDate expiryDate) { }
    public record FridgeDto(String id, String name, BigDecimal quantity, String unit, LocalDate expiryDate) {
        static FridgeDto from(NguyenLieuTuLanh item) { return new FridgeDto(item.getId().toString(), item.getName(), item.getQuantity(), item.getUnit(), item.getExpiryDate()); }
    }
}
