package vn.smartcook.notification;

import jakarta.servlet.http.HttpServletRequest;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.engagement.EngagementService;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;

@RestController
@RequestMapping("/api/notifications")
public class NotificationController {
    private final ThongBaoRepository notifRepo;
    private final NguyenLieuRepository fridgeRepo;
    private final EngagementService engagementService;
    private SmartNotificationScheduler smartScheduler;

    @Autowired(required = false)
    public void setSmartScheduler(SmartNotificationScheduler smartScheduler) {
        this.smartScheduler = smartScheduler;
    }

    public NotificationController(ThongBaoRepository notifRepo, NguyenLieuRepository fridgeRepo) {
        this(notifRepo, fridgeRepo, null);
    }

    @Autowired
    public NotificationController(
            ThongBaoRepository notifRepo,
            NguyenLieuRepository fridgeRepo,
            EngagementService engagementService
    ) {
        this.notifRepo = notifRepo;
        this.fridgeRepo = fridgeRepo;
        this.engagementService = engagementService;
    }

    @GetMapping
    @Transactional
    public Map<String, Object> listNotifications(HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }

        // Đồng bộ cảnh báo hạn sử dụng THẬT từ tủ lạnh của người dùng và dùng lại luôn danh sách đã đọc
        List<ThongBao> list = syncRealFridgeExpiryNotifications(accountId);
        if (smartScheduler != null) {
            List<ThongBao> extra = smartScheduler.syncSmartRemindersForAccount(accountId);
            if (!extra.isEmpty()) {
                List<ThongBao> merged = new ArrayList<>(extra.size() + list.size());
                merged.addAll(extra);
                merged.addAll(list);
                list = merged;
            }
        }
        List<Map<String, Object>> dtos = list.stream().map(this::toDto).toList();
        return Map.of("notifications", dtos);
    }

    @PostMapping("/sync-reminders")
    @Transactional
    public Map<String, Object> syncRemindersNow(HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        List<ThongBao> created = smartScheduler != null
                ? smartScheduler.syncSmartRemindersForAccount(accountId)
                : List.of();
        List<ThongBao> all = notifRepo.findByAccountIdOrderByCreatedAtDesc(accountId);
        return Map.of(
                "createdCount", created.size(),
                "created", created.stream().map(this::toDto).toList(),
                "notifications", all.stream().map(this::toDto).toList()
        );
    }

    @PatchMapping("/{id}/read")
    @Transactional
    public Map<String, Object> markAsRead(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        ThongBao tb = notifRepo.findById(id)
                .filter(t -> t.getAccountId().equals(accountId))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy thông báo."));
        tb.setRead(true);
        notifRepo.save(tb);
        return Map.of("notification", toDto(tb));
    }

    @PostMapping("/read-all")
    @Transactional
    public Map<String, Object> markAllAsRead(HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        List<ThongBao> list = notifRepo.findByAccountIdOrderByCreatedAtDesc(accountId);
        int updated = 0;
        for (ThongBao tb : list) {
            if (!tb.isRead()) {
                tb.setRead(true);
                updated++;
            }
        }
        if (updated > 0) notifRepo.saveAll(list);
        return Map.of("updated", updated, "message", "Đã đánh dấu tất cả thông báo là đã đọc.");
    }

    @PostMapping("/reminders")
    @Transactional
    public Map<String, Object> createReminder(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        String type = body.get("type") != null ? body.get("type").toString().trim() : "meal_plan";
        if (engagementService != null && !engagementService.isNotificationEnabled(accountId, type)) {
            return Map.of("skipped", true, "message", "Bạn đang tắt loại thông báo này.");
        }
        String title = body.get("title") != null ? body.get("title").toString().trim() : "Nhắc lịch thực đơn";
        String content = body.get("content") != null ? body.get("content").toString().trim() : "Đã đến giờ chuẩn bị bữa ăn!";
        ThongBao tb = new ThongBao();
        tb.setAccountId(accountId);
        tb.setTitle(title.length() > 190 ? title.substring(0, 190) : title);
        tb.setContent(content.length() > 990 ? content.substring(0, 990) : content);
        tb.setType(type.isEmpty() ? "meal_plan" : type);
        tb = notifRepo.save(tb);
        return Map.of("notification", toDto(tb));
    }

    @GetMapping("/settings")
    public Map<String, Object> getSettings(HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        Map<String, Boolean> settings = engagementService != null
                ? engagementService.getNotificationSettings(accountId)
                : defaultSettings();
        return Map.of("settings", settings);
    }

    @PutMapping("/settings")
    @Transactional
    public Map<String, Object> updateSettings(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        Object raw = body.get("settings") instanceof Map<?, ?> ? body.get("settings") : body;
        Map<String, Boolean> incoming = new LinkedHashMap<>();
        if (raw instanceof Map<?, ?> map) {
            for (var e : map.entrySet()) {
                if (e.getKey() != null && e.getValue() instanceof Boolean b) {
                    incoming.put(e.getKey().toString(), b);
                }
            }
        }
        if (engagementService != null) {
            engagementService.saveNotificationSettings(accountId, incoming);
            return Map.of("settings", engagementService.getNotificationSettings(accountId),
                    "message", "Đã lưu cài đặt thông báo.");
        }
        Map<String, Boolean> merged = defaultSettings();
        merged.putAll(incoming);
        return Map.of("settings", merged, "message", "Đã lưu cài đặt thông báo.");
    }

    private Map<String, Boolean> defaultSettings() {
        Map<String, Boolean> map = new LinkedHashMap<>();
        for (String key : EngagementService.SETTING_KEYS) map.put(key, true);
        return map;
    }

    private List<ThongBao> syncRealFridgeExpiryNotifications(UUID accountId) {
        List<ThongBao> existing = notifRepo.findByAccountIdOrderByCreatedAtDesc(accountId);
        if (engagementService != null && !engagementService.isNotificationEnabled(accountId, "expiry")) {
            return existing;
        }
        List<NguyenLieuTuLanh> fridgeItems = fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId);
        if (fridgeItems.isEmpty()) return existing;

        Set<String> existingContents = new HashSet<>();
        for (ThongBao tb : existing) {
            if (tb.getContent() != null) {
                existingContents.add(tb.getContent().trim());
            }
        }

        LocalDate today = LocalDate.now();
        List<ThongBao> toCreate = new ArrayList<>();
        for (NguyenLieuTuLanh item : fridgeItems) {
            if (item.getExpiryDate() == null) continue;
            long daysLeft = ChronoUnit.DAYS.between(today, item.getExpiryDate());
            if (daysLeft > 2) continue;

            String title;
            String content;
            if (daysLeft < 0) {
                title = "Nguyên liệu đã hết hạn";
                content = item.getName() + " trong tủ lạnh đã hết hạn ("
                        + item.getExpiryDate() + "). Hãy kiểm tra và loại bỏ.";
            } else {
                String when = daysLeft == 0 ? "hôm nay" : (daysLeft == 1 ? "ngày mai" : "trong " + daysLeft + " ngày tới");
                title = "Cảnh báo hạn sử dụng";
                content = item.getName() + " sẽ hết hạn vào " + when
                        + " (" + item.getExpiryDate() + "). Hãy ưu tiên nấu ngay!";
            }

            if (existingContents.add(content.trim())) {
                ThongBao tb = new ThongBao();
                tb.setAccountId(accountId);
                tb.setTitle(title);
                tb.setContent(content);
                tb.setType("expiry");
                toCreate.add(tb);
            }
        }

        if (!toCreate.isEmpty()) {
            List<ThongBao> saved = notifRepo.saveAll(toCreate);
            List<ThongBao> combined = new ArrayList<>(saved.size() + existing.size());
            // Mới thêm đặt trước, giữ thứ tự createdAt giảm dần gần nhất
            for (int i = saved.size() - 1; i >= 0; i--) {
                combined.add(saved.get(i));
            }
            combined.addAll(existing);
            return combined;
        }
        return existing;
    }

    private Map<String, Object> toDto(ThongBao tb) {
        Map<String, Object> m = new HashMap<>();
        m.put("id", tb.getId().toString());
        m.put("title", tb.getTitle());
        m.put("content", tb.getContent());
        m.put("type", tb.getType());
        m.put("read", tb.isRead());
        m.put("refId", tb.getRefId() != null ? tb.getRefId().toString() : null);
        m.put("createdAt", tb.getCreatedAt() != null ? tb.getCreatedAt().toString() : java.time.LocalDateTime.now().toString());
        return m;
    }

    private UUID getAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }
}
