package vn.smartcook.engagement;

import java.util.Collection;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import vn.smartcook.notification.ThongBao;
import vn.smartcook.notification.ThongBaoRepository;

/**
 * Dịch vụ dùng chung cho các tính năng cộng đồng mở rộng: chặn người dùng, ẩn bài viết,
 * bình chọn, cảm xúc bình luận và hệ thống thông báo có tôn trọng cài đặt thông báo của người dùng.
 */
@Service
public class EngagementService {
    /** Ánh xạ loại thông báo -> cột bật/tắt trong bảng cai_dat_thong_bao. */
    public static final Map<String, String> SETTING_COLUMNS;

    static {
        Map<String, String> m = new LinkedHashMap<>();
        m.put("reaction", "bat_cam_xuc");
        m.put("comment", "bat_binh_luan");
        m.put("reply", "bat_tra_loi");
        m.put("share", "bat_chia_se");
        m.put("follow", "bat_theo_doi");
        m.put("challenge", "bat_thu_thach");
        m.put("expiry", "bat_han_su_dung");
        m.put("meal_plan", "bat_nhac_thuc_don");
        SETTING_COLUMNS = Map.copyOf(m);
    }

    /** Thứ tự khóa hiển thị cho API cài đặt thông báo. */
    public static final List<String> SETTING_KEYS =
            List.of("reaction", "comment", "reply", "share", "follow", "challenge", "expiry", "meal_plan");

    private final JdbcTemplate jdbc;
    private final ThongBaoRepository notifRepo;

    public EngagementService(JdbcTemplate jdbc, ThongBaoRepository notifRepo) {
        this.jdbc = jdbc;
        this.notifRepo = notifRepo;
    }

    // ---------------------------------------------------------------- Chặn / ẩn

    /** Tập người dùng mà [viewer] đã chặn hoặc đã chặn [viewer] (hai chiều). */
    public Set<UUID> blockedWith(UUID viewer) {
        Set<UUID> ids = new HashSet<>();
        if (viewer == null) return ids;
        ids.addAll(queryUuids("SELECT bi_chan_id FROM chan_nguoi_dung WHERE tai_khoan_id = ?", viewer));
        ids.addAll(queryUuids("SELECT tai_khoan_id FROM chan_nguoi_dung WHERE bi_chan_id = ?", viewer));
        return ids;
    }

    public List<Map<String, Object>> blockedUsers(UUID viewer) {
        return jdbc.query(
                "SELECT c.bi_chan_id, t.ho_ten, t.anh_dai_dien_url, c.ngay_tao FROM chan_nguoi_dung c "
                        + "JOIN tai_khoan t ON t.id = c.bi_chan_id WHERE c.tai_khoan_id = ? ORDER BY c.ngay_tao DESC",
                (rs, i) -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("userId", rs.getString(1).toLowerCase());
                    m.put("fullName", rs.getString(2));
                    m.put("avatarUrl", vn.smartcook.common.MediaUrlNormalizer.toPortablePath(rs.getString(3)));
                    m.put("blockedAt", String.valueOf(rs.getTimestamp(4)));
                    return m;
                }, viewer.toString());
    }

    public void block(UUID viewer, UUID target) {
        if (jdbc.queryForObject("SELECT COUNT(*) FROM chan_nguoi_dung WHERE tai_khoan_id = ? AND bi_chan_id = ?",
                Integer.class, viewer.toString(), target.toString()) == 0) {
            jdbc.update("INSERT INTO chan_nguoi_dung (tai_khoan_id, bi_chan_id) VALUES (?, ?)",
                    viewer.toString(), target.toString());
        }
        // Chặn đồng thời bỏ theo dõi hai chiều
        jdbc.update("DELETE FROM theo_doi_nguoi_dung WHERE (nguoi_theo_doi_id = ? AND nguoi_duoc_theo_doi_id = ?) "
                        + "OR (nguoi_theo_doi_id = ? AND nguoi_duoc_theo_doi_id = ?)",
                viewer.toString(), target.toString(), target.toString(), viewer.toString());
    }

    public void unblock(UUID viewer, UUID target) {
        jdbc.update("DELETE FROM chan_nguoi_dung WHERE tai_khoan_id = ? AND bi_chan_id = ?",
                viewer.toString(), target.toString());
    }

    public Set<UUID> hiddenPostIds(UUID viewer) {
        if (viewer == null) return new HashSet<>();
        return new HashSet<>(queryUuids("SELECT bai_viet_id FROM an_bai_viet WHERE tai_khoan_id = ?", viewer));
    }

    public void hidePost(UUID viewer, UUID postId) {
        if (jdbc.queryForObject("SELECT COUNT(*) FROM an_bai_viet WHERE tai_khoan_id = ? AND bai_viet_id = ?",
                Integer.class, viewer.toString(), postId.toString()) == 0) {
            jdbc.update("INSERT INTO an_bai_viet (tai_khoan_id, bai_viet_id) VALUES (?, ?)",
                    viewer.toString(), postId.toString());
        }
    }

    public void unhidePost(UUID viewer, UUID postId) {
        jdbc.update("DELETE FROM an_bai_viet WHERE tai_khoan_id = ? AND bai_viet_id = ?",
                viewer.toString(), postId.toString());
    }

    // ---------------------------------------------------------------- Bình chọn

    public int voteCount(UUID postId) {
        Integer n = jdbc.queryForObject("SELECT COUNT(*) FROM binh_chon_bai_viet WHERE bai_viet_id = ?",
                Integer.class, postId.toString());
        return n == null ? 0 : n;
    }

    public boolean hasVoted(UUID viewer, UUID postId) {
        if (viewer == null) return false;
        Integer n = jdbc.queryForObject(
                "SELECT COUNT(*) FROM binh_chon_bai_viet WHERE bai_viet_id = ? AND tai_khoan_id = ?",
                Integer.class, postId.toString(), viewer.toString());
        return n != null && n > 0;
    }

    /** Đổi trạng thái bình chọn; trả về true nếu hiện đang bình chọn. */
    public boolean toggleVote(UUID viewer, UUID postId) {
        if (hasVoted(viewer, postId)) {
            jdbc.update("DELETE FROM binh_chon_bai_viet WHERE bai_viet_id = ? AND tai_khoan_id = ?",
                    postId.toString(), viewer.toString());
            return false;
        }
        jdbc.update("INSERT INTO binh_chon_bai_viet (bai_viet_id, tai_khoan_id) VALUES (?, ?)",
                postId.toString(), viewer.toString());
        return true;
    }

    /** Dọn dữ liệu phụ khi xóa bài viết. */
    public void cleanupPost(UUID postId) {
        String id = postId.toString();
        jdbc.update("DELETE FROM binh_chon_bai_viet WHERE bai_viet_id = ?", id);
        jdbc.update("DELETE FROM an_bai_viet WHERE bai_viet_id = ?", id);
        jdbc.update("DELETE FROM bao_cao_vi_pham WHERE loai_doi_tuong = 'post' AND doi_tuong_id = ?", id);
        jdbc.update("DELETE FROM cam_xuc_binh_luan WHERE binh_luan_id IN "
                + "(SELECT id FROM binh_luan_bai_viet WHERE bai_viet_id = ?)", id);
    }

    // ---------------------------------------------------------------- Cảm xúc bình luận

    public Map<String, Integer> commentReactionCounts(UUID commentId) {
        Map<String, Integer> counts = new LinkedHashMap<>();
        jdbc.query("SELECT loai, COUNT(*) FROM cam_xuc_binh_luan WHERE binh_luan_id = ? GROUP BY loai",
                rs -> {
                    counts.put(rs.getString(1), rs.getInt(2));
                }, commentId.toString());
        return counts;
    }

    public String myCommentReaction(UUID viewer, UUID commentId) {
        if (viewer == null) return null;
        List<String> list = jdbc.query(
                "SELECT loai FROM cam_xuc_binh_luan WHERE binh_luan_id = ? AND tai_khoan_id = ?",
                (rs, i) -> rs.getString(1), commentId.toString(), viewer.toString());
        return list.isEmpty() ? null : list.get(0);
    }

    /** Thả / đổi / gỡ cảm xúc bình luận. Trả về cảm xúc hiện tại (null nếu đã gỡ). */
    public String reactToComment(UUID viewer, UUID commentId, String reaction) {
        String current = myCommentReaction(viewer, commentId);
        if (current != null && (reaction == null || current.equals(reaction))) {
            jdbc.update("DELETE FROM cam_xuc_binh_luan WHERE binh_luan_id = ? AND tai_khoan_id = ?",
                    commentId.toString(), viewer.toString());
            return null;
        }
        String chosen = reaction == null ? "love" : reaction;
        if (current == null) {
            jdbc.update("INSERT INTO cam_xuc_binh_luan (binh_luan_id, tai_khoan_id, loai) VALUES (?, ?, ?)",
                    commentId.toString(), viewer.toString(), chosen);
        } else {
            jdbc.update("UPDATE cam_xuc_binh_luan SET loai = ? WHERE binh_luan_id = ? AND tai_khoan_id = ?",
                    chosen, commentId.toString(), viewer.toString());
        }
        return chosen;
    }

    // ---------------------------------------------------------------- Thông báo

    public Map<String, Boolean> getNotificationSettings(UUID accountId) {
        Map<String, Boolean> result = new LinkedHashMap<>();
        for (String key : SETTING_KEYS) result.put(key, true);
        jdbc.query("SELECT bat_cam_xuc, bat_binh_luan, bat_tra_loi, bat_chia_se, bat_theo_doi, bat_thu_thach, "
                + "bat_han_su_dung, bat_nhac_thuc_don FROM cai_dat_thong_bao WHERE tai_khoan_id = ?", rs -> {
            int i = 1;
            for (String key : SETTING_KEYS) {
                result.put(key, rs.getBoolean(i++));
            }
        }, accountId.toString());
        return result;
    }

    public void saveNotificationSettings(UUID accountId, Map<String, Boolean> incoming) {
        Map<String, Boolean> merged = getNotificationSettings(accountId);
        for (String key : SETTING_KEYS) {
            if (incoming.containsKey(key) && incoming.get(key) != null) merged.put(key, incoming.get(key));
        }
        Integer exists = jdbc.queryForObject("SELECT COUNT(*) FROM cai_dat_thong_bao WHERE tai_khoan_id = ?",
                Integer.class, accountId.toString());
        if (exists == null || exists == 0) {
            jdbc.update("INSERT INTO cai_dat_thong_bao (tai_khoan_id) VALUES (?)", accountId.toString());
        }
        StringBuilder sql = new StringBuilder("UPDATE cai_dat_thong_bao SET ");
        Object[] args = new Object[SETTING_KEYS.size() + 1];
        int idx = 0;
        for (String key : SETTING_KEYS) {
            if (idx > 0) sql.append(", ");
            sql.append(SETTING_COLUMNS.get(key)).append(" = ?");
            args[idx++] = merged.get(key) ? 1 : 0;
        }
        sql.append(" WHERE tai_khoan_id = ?");
        args[idx] = accountId.toString();
        jdbc.update(sql.toString(), args);
    }

    public boolean isNotificationEnabled(UUID accountId, String type) {
        String column = SETTING_COLUMNS.get(type);
        if (column == null) return true;
        Boolean enabled = getNotificationSettings(accountId).get(type);
        return enabled == null || enabled;
    }

    /**
     * Tạo thông báo cho [to] nếu người nhận bật loại thông báo đó và không phải tự thông báo cho chính mình.
     * Không bao giờ ném lỗi ra ngoài để không làm hỏng thao tác chính.
     */
    public void notifyUser(UUID to, UUID from, String type, String title, String content, UUID refId) {
        try {
            if (to == null || to.equals(from)) return;
            if (!isNotificationEnabled(to, type)) return;
            ThongBao tb = new ThongBao();
            tb.setAccountId(to);
            tb.setTitle(title);
            tb.setContent(content.length() > 990 ? content.substring(0, 990) : content);
            tb.setType(type);
            tb.setRefId(refId);
            notifRepo.save(tb);
        } catch (RuntimeException ignored) {
            // Thông báo là tính năng phụ: bỏ qua lỗi.
        }
    }

    public String displayName(UUID accountId) {
        if (accountId == null) return "Một người dùng";
        List<String> names = jdbc.query("SELECT ho_ten FROM tai_khoan WHERE id = ?",
                (rs, i) -> rs.getString(1), accountId.toString());
        return names.isEmpty() || names.get(0) == null ? "Một người dùng" : names.get(0);
    }

    // ---------------------------------------------------------------- Tiện ích

    public List<UUID> queryUuids(String sql, UUID arg) {
        return jdbc.query(sql, (rs, i) -> UUID.fromString(rs.getString(1)), arg.toString());
    }

    public Map<UUID, Integer> voteCountsByPostIds(Collection<UUID> postIds) {
        Map<UUID, Integer> counts = new HashMap<>();
        if (postIds == null || postIds.isEmpty()) return counts;
        for (UUID id : postIds) counts.put(id, 0);
        String placeholders = String.join(",", Collections.nCopies(postIds.size(), "?"));
        Object[] args = postIds.stream().map(UUID::toString).toArray();
        jdbc.query(
                "SELECT bai_viet_id, COUNT(*) FROM binh_chon_bai_viet WHERE bai_viet_id IN (" + placeholders
                        + ") GROUP BY bai_viet_id",
                rs -> {
                    try {
                        UUID pid = UUID.fromString(rs.getString(1));
                        counts.put(pid, rs.getInt(2));
                    } catch (Exception ignored) { }
                },
                args);
        return counts;
    }

    public Set<UUID> votedPostIds(UUID viewer, Collection<UUID> postIds) {
        Set<UUID> voted = new HashSet<>();
        if (viewer == null || postIds == null || postIds.isEmpty()) return voted;
        String placeholders = String.join(",", Collections.nCopies(postIds.size(), "?"));
        Object[] args = new Object[postIds.size() + 1];
        args[0] = viewer.toString();
        int idx = 1;
        for (UUID id : postIds) args[idx++] = id.toString();
        jdbc.query(
                "SELECT bai_viet_id FROM binh_chon_bai_viet WHERE tai_khoan_id = ? AND bai_viet_id IN ("
                        + placeholders + ")",
                rs -> {
                    try {
                        voted.add(UUID.fromString(rs.getString(1)));
                    } catch (Exception ignored) { }
                },
                args);
        return voted;
    }

    public Map<UUID, Integer> countByIds(String sqlTemplate, Collection<UUID> ids) {
        Map<UUID, Integer> out = new HashMap<>();
        for (UUID id : ids) out.put(id, 0);
        return out;
    }
}
