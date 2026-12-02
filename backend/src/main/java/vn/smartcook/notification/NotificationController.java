package vn.smartcook.notification;

import jakarta.servlet.http.HttpServletRequest;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/notifications")
public class NotificationController {
    private final ThongBaoRepository notifRepo;

    public NotificationController(ThongBaoRepository notifRepo) {
        this.notifRepo = notifRepo;
    }

    @GetMapping
    public Map<String, Object> listNotifications(HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        List<ThongBao> list = notifRepo.findByAccountIdOrderByCreatedAtDesc(accountId);
        if (list.isEmpty()) {
            list = initSampleNotifications(accountId);
        }
        List<Map<String, Object>> dtos = list.stream().map(this::toDto).toList();
        return Map.of("notifications", dtos);
    }

    @PatchMapping("/{id}/read")
    @Transactional
    public Map<String, Object> markAsRead(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        ThongBao tb = notifRepo.findById(id)
                .filter(t -> t.getAccountId().equals(accountId))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy thông báo."));
        tb.setRead(true);
        notifRepo.save(tb);
        return Map.of("notification", toDto(tb));
    }

    private List<ThongBao> initSampleNotifications(UUID accountId) {
        List<ThongBao> samples = new ArrayList<>();
        ThongBao t1 = new ThongBao();
        t1.setAccountId(accountId);
        t1.setTitle("Cảnh báo hạn sử dụng");
        t1.setContent("Cải thìa trong tủ lạnh sẽ hết hạn vào ngày mai. Hãy ưu tiên dùng ngay!");
        t1.setType("expiry");
        samples.add(t1);

        ThongBao t2 = new ThongBao();
        t2.setAccountId(accountId);
        t2.setTitle("Gợi ý bữa tối");
        t2.setContent("Tủ lạnh bạn đang có cá hồi và mật ong. Món 'Cá hồi sốt mật ong' là lựa chọn tuyệt vời hôm nay!");
        t2.setType("suggestion");
        samples.add(t2);

        ThongBao t3 = new ThongBao();
        t3.setAccountId(accountId);
        t3.setTitle("Tương tác cộng đồng");
        t3.setContent("Bếp nhà Linh và 12 người khác đã thả tim bài viết của bạn.");
        t3.setType("community");
        samples.add(t3);

        return notifRepo.saveAll(samples);
    }

    private Map<String, Object> toDto(ThongBao tb) {
        Map<String, Object> m = new HashMap<>();
        m.put("id", tb.getId().toString());
        m.put("title", tb.getTitle());
        m.put("content", tb.getContent());
        m.put("type", tb.getType());
        m.put("read", tb.isRead());
        m.put("createdAt", tb.getCreatedAt().toString());
        return m;
    }

    private UUID getAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }
}
