package vn.smartcook.engagement;

import jakarta.servlet.http.HttpServletRequest;
import java.sql.Date;
import java.sql.Timestamp;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

/**
 * API cộng đồng nâng cao & an toàn tài khoản (Mục 9 & 11):
 * - Thử thách nấu ăn, tham gia, cập nhật tiến độ và huy hiệu.
 * - Nhật ký bếp cá nhân.
 * - Hoạt động "Nấu cùng nhau" & album thành phẩm chung.
 * - Báo cáo vi phạm, chặn/bỏ chặn người dùng và quản lý bài viết đã ẩn.
 */
@RestController
@RequestMapping("/api/engagement")
public class EngagementController {
    private final JdbcTemplate jdbc;
    private final EngagementService engagementService;

    public EngagementController(JdbcTemplate jdbc, EngagementService engagementService) {
        this.jdbc = jdbc;
        this.engagementService = engagementService;
    }

    // ---------------------------------------------------------------- Thử thách & Huy hiệu

    @GetMapping("/challenges")
    public Map<String, Object> listChallenges(HttpServletRequest request) {
        UUID viewerId = getAccountId(request);
        List<Map<String, Object>> list = jdbc.query(
                "SELECT id, tieu_de, mo_ta, so_mon_muc_tieu, huy_hieu, bieu_tuong, ngay_bat_dau, ngay_ket_thuc, tao_boi "
                        + "FROM thu_thach_nau_an ORDER BY ngay_tao DESC",
                (rs, i) -> {
                    String id = rs.getString("id").toLowerCase();
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", id);
                    m.put("title", rs.getString("tieu_de"));
                    m.put("description", rs.getString("mo_ta") != null ? rs.getString("mo_ta") : "");
                    m.put("targetCount", rs.getInt("so_mon_muc_tieu"));
                    m.put("badgeName", rs.getString("huy_hieu"));
                    m.put("badgeIcon", rs.getString("bieu_tuong"));
                    m.put("startDate", String.valueOf(rs.getDate("ngay_bat_dau")));
                    m.put("endDate", String.valueOf(rs.getDate("ngay_ket_thuc")));
                    m.put("participantsCount", 0);
                    m.put("joined", false);
                    m.put("progress", 0);
                    m.put("completed", false);
                    return m;
                });
        if (!list.isEmpty()) {
            Map<String, Map<String, Object>> byId = new LinkedHashMap<>(list.size() * 2);
            for (Map<String, Object> item : list) {
                byId.put(String.valueOf(item.get("id")), item);
            }
            jdbc.query(
                    "SELECT thu_thach_id, COUNT(*) FROM tham_gia_thu_thach GROUP BY thu_thach_id",
                    rs -> {
                        Map<String, Object> item = byId.get(rs.getString(1).toLowerCase());
                        if (item != null) item.put("participantsCount", rs.getInt(2));
                    });
            if (viewerId != null) {
                jdbc.query(
                        "SELECT thu_thach_id, so_mon_da_nau, hoan_thanh FROM tham_gia_thu_thach WHERE tai_khoan_id = ?",
                        rs -> {
                            Map<String, Object> item = byId.get(rs.getString("thu_thach_id").toLowerCase());
                            if (item != null) {
                                item.put("joined", true);
                                item.put("progress", rs.getInt("so_mon_da_nau"));
                                item.put("completed", rs.getBoolean("hoan_thanh"));
                            }
                        },
                        viewerId.toString());
            }
        }
        return Map.of("challenges", list);
    }

    @PostMapping("/challenges")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> createChallenge(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        String title = str(body.get("title"));
        if (title.length() < 3) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên thử thách cần ít nhất 3 ký tự.");
        }
        String desc = str(body.get("description"));
        int target = clamp(body.get("targetCount"), 3, 1, 30);
        String badge = str(body.get("badgeName"));
        if (badge.isEmpty()) badge = "Đầu bếp SmartCook";
        String icon = str(body.get("badgeIcon"));
        if (icon.isEmpty()) icon = "trophy";
        int days = clamp(body.get("durationDays"), 14, 1, 90);
        UUID id = UUID.randomUUID();
        LocalDate start = LocalDate.now();
        LocalDate end = start.plusDays(days);

        jdbc.update(
                "INSERT INTO thu_thach_nau_an (id, tieu_de, mo_ta, so_mon_muc_tieu, huy_hieu, bieu_tuong, ngay_bat_dau, ngay_ket_thuc, tao_boi) "
                        + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                id.toString(), title, desc, target, badge, icon, Date.valueOf(start), Date.valueOf(end), viewerId.toString());
        jdbc.update("INSERT INTO tham_gia_thu_thach (thu_thach_id, tai_khoan_id) VALUES (?, ?)",
                id.toString(), viewerId.toString());

        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", id.toString());
        dto.put("title", title);
        dto.put("description", desc);
        dto.put("targetCount", target);
        dto.put("badgeName", badge);
        dto.put("badgeIcon", icon);
        dto.put("startDate", start.toString());
        dto.put("endDate", end.toString());
        dto.put("participantsCount", 1);
        dto.put("joined", true);
        dto.put("progress", 0);
        dto.put("completed", false);
        return Map.of("challenge", dto, "message", "Đã tạo thử thách \"" + title + "\".");
    }

    @PostMapping("/challenges/{id}/join")
    @Transactional
    public Map<String, Object> joinChallenge(@PathVariable UUID id, HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        List<Map<String, Object>> rows = jdbc.queryForList(
                "SELECT tieu_de, tao_boi FROM thu_thach_nau_an WHERE id = ?", id.toString());
        if (rows.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy thử thách.");
        }
        Integer exists = jdbc.queryForObject(
                "SELECT COUNT(*) FROM tham_gia_thu_thach WHERE thu_thach_id = ? AND tai_khoan_id = ?",
                Integer.class, id.toString(), viewerId.toString());
        if (exists == null || exists == 0) {
            jdbc.update("INSERT INTO tham_gia_thu_thach (thu_thach_id, tai_khoan_id) VALUES (?, ?)",
                    id.toString(), viewerId.toString());
            Object creatorObj = rows.get(0).get("tao_boi");
            if (creatorObj != null) {
                UUID creatorId = UUID.fromString(creatorObj.toString());
                engagementService.notifyUser(
                        creatorId,
                        viewerId,
                        "challenge",
                        "Có người tham gia thử thách",
                        engagementService.displayName(viewerId) + " đã tham gia thử thách \"" + rows.get(0).get("tieu_de") + "\".",
                        id
                );
            }
        }
        return Map.of("joined", true, "message", "Đã tham gia thử thách \"" + rows.get(0).get("tieu_de") + "\"!");
    }

    @PostMapping("/challenges/{id}/progress")
    @Transactional
    public Map<String, Object> logChallengeProgress(@PathVariable UUID id, HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        List<Map<String, Object>> rows = jdbc.queryForList(
                "SELECT tieu_de, so_mon_muc_tieu, huy_hieu, bieu_tuong FROM thu_thach_nau_an WHERE id = ?",
                id.toString());
        if (rows.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy thử thách.");
        }
        Map<String, Object> ch = rows.get(0);
        int target = ((Number) ch.get("so_mon_muc_tieu")).intValue();
        String badgeName = String.valueOf(ch.get("huy_hieu"));
        String badgeIcon = String.valueOf(ch.get("bieu_tuong"));

        Integer exists = jdbc.queryForObject(
                "SELECT COUNT(*) FROM tham_gia_thu_thach WHERE thu_thach_id = ? AND tai_khoan_id = ?",
                Integer.class, id.toString(), viewerId.toString());
        if (exists == null || exists == 0) {
            jdbc.update("INSERT INTO tham_gia_thu_thach (thu_thach_id, tai_khoan_id) VALUES (?, ?)",
                    id.toString(), viewerId.toString());
        }

        int current = jdbc.queryForObject(
                "SELECT so_mon_da_nau FROM tham_gia_thu_thach WHERE thu_thach_id = ? AND tai_khoan_id = ?",
                Integer.class, id.toString(), viewerId.toString());
        int next = Math.min(target, current + 1);
        boolean completed = next >= target;
        jdbc.update(
                "UPDATE tham_gia_thu_thach SET so_mon_da_nau = ?, hoan_thanh = ?, "
                        + "ngay_hoan_thanh = CASE WHEN ? = 1 AND ngay_hoan_thanh IS NULL THEN SYSUTCDATETIME() ELSE ngay_hoan_thanh END "
                        + "WHERE thu_thach_id = ? AND tai_khoan_id = ?",
                next, completed ? 1 : 0, completed ? 1 : 0, id.toString(), viewerId.toString());

        boolean badgeAwarded = false;
        if (completed) {
            Integer hasBadge = jdbc.queryForObject(
                    "SELECT COUNT(*) FROM huy_hieu_nguoi_dung WHERE tai_khoan_id = ? AND thu_thach_id = ?",
                    Integer.class, viewerId.toString(), id.toString());
            if (hasBadge == null || hasBadge == 0) {
                jdbc.update(
                        "INSERT INTO huy_hieu_nguoi_dung (tai_khoan_id, thu_thach_id, ten, bieu_tuong) VALUES (?, ?, ?, ?)",
                        viewerId.toString(), id.toString(), badgeName, badgeIcon);
                badgeAwarded = true;
            }
        }
        return Map.of(
                "progress", next,
                "targetCount", target,
                "completed", completed,
                "badgeAwarded", badgeAwarded,
                "badgeName", badgeName,
                "message", badgeAwarded
                        ? "Chúc mừng! Bạn đã hoàn thành thử thách và nhận huy hiệu \"" + badgeName + "\"!"
                        : "Đã ghi nhận +1 món hoàn thành (" + next + "/" + target + ")."
        );
    }

    @GetMapping("/badges")
    public Map<String, Object> listBadges(HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        List<Map<String, Object>> badges = jdbc.query(
                "SELECT id, ten, bieu_tuong, ngay_nhan FROM huy_hieu_nguoi_dung "
                        + "WHERE tai_khoan_id = ? ORDER BY ngay_nhan DESC",
                (rs, i) -> Map.of(
                        "id", rs.getString("id").toLowerCase(),
                        "name", rs.getString("ten"),
                        "icon", rs.getString("bieu_tuong"),
                        "earnedAt", String.valueOf(rs.getTimestamp("ngay_nhan"))
                ), viewerId.toString());
        return Map.of("badges", badges);
    }

    // ---------------------------------------------------------------- Nhật ký bếp cá nhân

    @GetMapping("/diary")
    public Map<String, Object> listDiary(HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        List<Map<String, Object>> items = jdbc.query(
                "SELECT id, ten_mon, ghi_chu, anh_url, danh_gia, ngay_nau, ngay_tao FROM nhat_ky_bep "
                        + "WHERE tai_khoan_id = ? ORDER BY ngay_nau DESC, ngay_tao DESC",
                (rs, i) -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", rs.getString("id").toLowerCase());
                    m.put("dishName", rs.getString("ten_mon"));
                    m.put("note", rs.getString("ghi_chu") != null ? rs.getString("ghi_chu") : "");
                    m.put("imageUrl", rs.getString("anh_url"));
                    m.put("rating", rs.getObject("danh_gia"));
                    m.put("cookedDate", String.valueOf(rs.getDate("ngay_nau")));
                    return m;
                }, viewerId.toString());
        return Map.of("entries", items);
    }

    @PostMapping("/diary")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> addDiary(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        String dishName = str(body.get("dishName"));
        if (dishName.length() < 2) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập tên món ăn.");
        }
        String note = str(body.get("note"));
        String imageUrl = str(body.get("imageUrl"));
        Integer rating = body.get("rating") instanceof Number n ? Math.max(1, Math.min(5, n.intValue())) : 5;
        UUID id = UUID.randomUUID();
        LocalDate today = LocalDate.now();
        jdbc.update(
                "INSERT INTO nhat_ky_bep (id, tai_khoan_id, ten_mon, ghi_chu, anh_url, danh_gia, ngay_nau) "
                        + "VALUES (?, ?, ?, ?, ?, ?, ?)",
                id.toString(), viewerId.toString(), dishName, note.isEmpty() ? null : note,
                imageUrl.isEmpty() ? null : imageUrl, rating, Date.valueOf(today));

        Map<String, Object> entry = new LinkedHashMap<>();
        entry.put("id", id.toString());
        entry.put("dishName", dishName);
        entry.put("note", note);
        entry.put("imageUrl", imageUrl.isEmpty() ? null : imageUrl);
        entry.put("rating", rating);
        entry.put("cookedDate", today.toString());
        return Map.of("entry", entry, "message", "Đã ghi món \"" + dishName + "\" vào Nhật ký bếp!");
    }

    @DeleteMapping("/diary/{id}")
    @Transactional
    public Map<String, Object> deleteDiary(@PathVariable UUID id, HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        int affected = jdbc.update("DELETE FROM nhat_ky_bep WHERE id = ? AND tai_khoan_id = ?",
                id.toString(), viewerId.toString());
        if (affected == 0) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy nhật ký.");
        }
        return Map.of("deleted", true, "message", "Đã xóa ghi chép nhật ký bếp.");
    }

    // ---------------------------------------------------------------- Nấu cùng nhau + Album thành phẩm

    @GetMapping("/cook-together")
    public Map<String, Object> listCookTogether(HttpServletRequest request) {
        UUID viewerId = getAccountId(request);
        List<Map<String, Object>> events = jdbc.query(
                "SELECT h.id, h.tieu_de, h.mo_ta, h.ten_mon, h.thoi_gian_bat_dau, h.tao_boi, t.ho_ten "
                        + "FROM hoat_dong_nau_cung h LEFT JOIN tai_khoan t ON t.id = h.tao_boi "
                        + "ORDER BY h.thoi_gian_bat_dau DESC",
                (rs, i) -> {
                    String id = rs.getString("id").toLowerCase();
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", id);
                    m.put("title", rs.getString("tieu_de"));
                    m.put("description", rs.getString("mo_ta") != null ? rs.getString("mo_ta") : "");
                    m.put("dishName", rs.getString("ten_mon"));
                    m.put("startAt", String.valueOf(rs.getTimestamp("thoi_gian_bat_dau")));
                    m.put("hostName", rs.getString("ho_ten") != null ? rs.getString("ho_ten") : "SmartCook Community");
                    m.put("participantsCount", 0);
                    m.put("joined", false);
                    m.put("album", new ArrayList<>());
                    return m;
                });
        if (!events.isEmpty()) {
            Map<String, Map<String, Object>> byId = new LinkedHashMap<>(events.size() * 2);
            for (Map<String, Object> ev : events) {
                byId.put(String.valueOf(ev.get("id")), ev);
            }
            String viewerStr = viewerId != null ? viewerId.toString() : null;
            jdbc.query(
                    "SELECT p.hoat_dong_id, p.tai_khoan_id, u.ho_ten, u.anh_dai_dien_url, p.anh_url, p.ghi_chu, p.ngay_tham_gia "
                            + "FROM tham_gia_nau_cung p LEFT JOIN tai_khoan u ON u.id = p.tai_khoan_id "
                            + "ORDER BY p.ngay_tham_gia DESC",
                    rs -> {
                        String evId = rs.getString("hoat_dong_id").toLowerCase();
                        Map<String, Object> ev = byId.get(evId);
                        if (ev == null) return;
                        String uid = rs.getString("tai_khoan_id").toLowerCase();
                        @SuppressWarnings("unchecked")
                        List<Map<String, Object>> album = (List<Map<String, Object>>) ev.get("album");
                        Map<String, Object> a = new LinkedHashMap<>();
                        a.put("userId", uid);
                        a.put("userName", rs.getString("ho_ten") != null ? rs.getString("ho_ten") : "Thành viên SmartCook");
                        a.put("avatarUrl", rs.getString("anh_dai_dien_url"));
                        a.put("imageUrl", rs.getString("anh_url"));
                        a.put("note", rs.getString("ghi_chu") != null ? rs.getString("ghi_chu") : "");
                        a.put("joinedAt", String.valueOf(rs.getTimestamp("ngay_tham_gia")));
                        album.add(a);
                        ev.put("participantsCount", album.size());
                        if (viewerStr != null && viewerStr.equalsIgnoreCase(uid)) {
                            ev.put("joined", true);
                        }
                    });
        }
        return Map.of("events", events);
    }

    @PostMapping("/cook-together")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> createCookTogether(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        String title = str(body.get("title"));
        String dishName = str(body.get("dishName"));
        if (title.length() < 3 || dishName.length() < 2) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập tên hoạt động và tên món ăn.");
        }
        String desc = str(body.get("description"));
        UUID id = UUID.randomUUID();
        LocalDateTime startAt = LocalDateTime.now().plusHours(2);
        jdbc.update(
                "INSERT INTO hoat_dong_nau_cung (id, tieu_de, mo_ta, ten_mon, thoi_gian_bat_dau, tao_boi) VALUES (?, ?, ?, ?, ?, ?)",
                id.toString(), title, desc.isEmpty() ? null : desc, dishName, Timestamp.valueOf(startAt), viewerId.toString());
        jdbc.update(
                "INSERT INTO tham_gia_nau_cung (hoat_dong_id, tai_khoan_id, ghi_chu) VALUES (?, ?, ?)",
                id.toString(), viewerId.toString(), "Chủ phòng nấu cùng");
        return Map.of("id", id.toString(), "message", "Đã tạo hoạt động Nấu cùng nhau \"" + title + "\"!");
    }

    @PostMapping("/cook-together/{id}/join")
    @Transactional
    public Map<String, Object> joinOrSubmitAlbum(
            @PathVariable UUID id,
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        Integer existsEvent = jdbc.queryForObject("SELECT COUNT(*) FROM hoat_dong_nau_cung WHERE id = ?",
                Integer.class, id.toString());
        if (existsEvent == null || existsEvent == 0) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy hoạt động nấu cùng.");
        }
        String imageUrl = body != null ? str(body.get("imageUrl")) : "";
        String note = body != null ? str(body.get("note")) : "";
        if (note.isEmpty()) note = "Đã tham gia nấu cùng mọi người!";

        Integer joined = jdbc.queryForObject(
                "SELECT COUNT(*) FROM tham_gia_nau_cung WHERE hoat_dong_id = ? AND tai_khoan_id = ?",
                Integer.class, id.toString(), viewerId.toString());
        if (joined == null || joined == 0) {
            jdbc.update(
                    "INSERT INTO tham_gia_nau_cung (hoat_dong_id, tai_khoan_id, anh_url, ghi_chu) VALUES (?, ?, ?, ?)",
                    id.toString(), viewerId.toString(), imageUrl.isEmpty() ? null : imageUrl, note);
        } else {
            jdbc.update(
                    "UPDATE tham_gia_nau_cung SET anh_url = COALESCE(NULLIF(?, ''), anh_url), ghi_chu = ? "
                            + "WHERE hoat_dong_id = ? AND tai_khoan_id = ?",
                    imageUrl, note, id.toString(), viewerId.toString());
        }
        return Map.of("joined", true, "message",
                imageUrl.isEmpty() ? "Đã đăng ký tham gia Nấu cùng nhau!" : "Đã thêm ảnh thành phẩm vào album chung!");
    }

    // ---------------------------------------------------------------- An toàn, Báo cáo, Chặn & Bài viết ẩn

    @PostMapping("/reports")
    @Transactional
    public Map<String, Object> reportContent(@RequestBody Map<String, Object> body, HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        String targetType = str(body.get("targetType")).toLowerCase(Locale.ROOT);
        if (!"post".equals(targetType) && !"comment".equals(targetType)) targetType = "post";
        UUID targetId;
        try {
            targetId = UUID.fromString(str(body.get("targetId")));
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã nội dung báo cáo không hợp lệ.");
        }
        String reason = str(body.get("reason"));
        if (reason.isEmpty()) reason = "Nội dung không phù hợp";
        if (reason.length() > 290) reason = reason.substring(0, 290);

        Integer exists = jdbc.queryForObject(
                "SELECT COUNT(*) FROM bao_cao_vi_pham WHERE tai_khoan_id = ? AND loai_doi_tuong = ? AND doi_tuong_id = ?",
                Integer.class, viewerId.toString(), targetType, targetId.toString());
        if (exists == null || exists == 0) {
            jdbc.update(
                    "INSERT INTO bao_cao_vi_pham (tai_khoan_id, loai_doi_tuong, doi_tuong_id, ly_do) VALUES (?, ?, ?, ?)",
                    viewerId.toString(), targetType, targetId.toString(), reason);
        }
        return Map.of("reported", true, "message", "Đã gửi báo cáo vi phạm. Cảm ơn bạn đã góp phần giữ cộng đồng lành mạnh!");
    }

    @GetMapping("/blocks")
    public Map<String, Object> listBlockedUsers(HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        return Map.of("users", engagementService.blockedUsers(viewerId));
    }

    @PostMapping("/blocks/{userId}")
    @Transactional
    public Map<String, Object> blockUser(@PathVariable UUID userId, HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        if (viewerId.equals(userId)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Bạn không thể tự chặn chính mình.");
        }
        engagementService.block(viewerId, userId);
        return Map.of("blocked", true, "message", "Đã chặn người dùng này. Bài viết của họ sẽ không hiển thị với bạn.");
    }

    @DeleteMapping("/blocks/{userId}")
    @Transactional
    public Map<String, Object> unblockUser(@PathVariable UUID userId, HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        engagementService.unblock(viewerId, userId);
        return Map.of("blocked", false, "message", "Đã bỏ chặn người dùng.");
    }

    @GetMapping("/hidden-posts")
    public Map<String, Object> listHiddenPosts(HttpServletRequest request) {
        UUID viewerId = requireUser(request);
        List<Map<String, Object>> items = jdbc.query(
                "SELECT a.bai_viet_id, b.tieu_de, b.noi_dung, a.ngay_tao "
                        + "FROM an_bai_viet a JOIN bai_viet_cong_dong b ON b.id = a.bai_viet_id "
                        + "WHERE a.tai_khoan_id = ? ORDER BY a.ngay_tao DESC",
                (rs, i) -> Map.of(
                        "postId", rs.getString("bai_viet_id").toLowerCase(),
                        "title", rs.getString("tieu_de"),
                        "text", rs.getString("noi_dung"),
                        "hiddenAt", String.valueOf(rs.getTimestamp("ngay_tao"))
                ), viewerId.toString());
        return Map.of("hiddenPosts", items);
    }

    private UUID requireUser(HttpServletRequest request) {
        UUID id = getAccountId(request);
        if (id == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        return id;
    }

    private UUID getAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }

    private static String str(Object o) {
        return o == null ? "" : o.toString().trim();
    }

    private static int clamp(Object raw, int def, int min, int max) {
        if (raw instanceof Number n) return Math.max(min, Math.min(max, n.intValue()));
        return def;
    }
}
