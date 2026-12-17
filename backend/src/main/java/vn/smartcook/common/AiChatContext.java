package vn.smartcook.common;

import java.text.NumberFormat;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Ngữ cảnh người dùng gửi kèm mỗi tin nhắn chat AI (tủ lạnh, ngân sách, thành viên, dị ứng...)
 * và bộ trả lời rule-based dùng khi Gemini chưa sẵn sàng. Mọi trường đều tùy chọn.
 */
public final class AiChatContext {
    public record FridgeEntry(String name, String quantity, int daysLeft) { }

    public record Reply(String answer, List<String> suggestions) { }

    private final List<FridgeEntry> fridge;
    private final List<String> expiring;
    private final long budget;
    private final int members;
    private final List<String> allergies;
    private final List<String> dislikes;
    private final List<String> audiences;

    private AiChatContext(
            List<FridgeEntry> fridge,
            List<String> expiring,
            long budget,
            int members,
            List<String> allergies,
            List<String> dislikes,
            List<String> audiences) {
        this.fridge = fridge;
        this.expiring = expiring;
        this.budget = budget;
        this.members = members;
        this.allergies = allergies;
        this.dislikes = dislikes;
        this.audiences = audiences;
    }

    public static AiChatContext from(Map<String, Object> raw) {
        Map<String, Object> m = raw == null ? Map.of() : raw;
        List<FridgeEntry> fridge = new ArrayList<>();
        Object rawFridge = m.get("fridge");
        if (rawFridge instanceof List<?> list) {
            for (Object o : list) {
                if (o instanceof Map<?, ?> e) {
                    String name = str(e.get("name"));
                    if (name.isEmpty()) continue;
                    String qty = formatQty(e.get("quantity")) + (str(e.get("unit")).isEmpty() ? "" : " " + str(e.get("unit")));
                    int daysLeft = e.get("daysLeft") instanceof Number n ? n.intValue() : 99;
                    fridge.add(new FridgeEntry(name, qty.trim(), daysLeft));
                } else if (o instanceof String s && !s.isBlank()) {
                    fridge.add(new FridgeEntry(s.trim(), "", 99));
                }
            }
        }
        List<String> expiring = strings(m.get("expiring"));
        if (expiring.isEmpty()) {
            for (FridgeEntry f : fridge) {
                if (f.daysLeft() >= 0 && f.daysLeft() <= 3) expiring.add(f.name());
            }
        }
        long budget = m.get("budget") instanceof Number n ? n.longValue() : 0L;
        int members = m.get("members") instanceof Number n ? Math.max(0, n.intValue()) : 0;
        return new AiChatContext(
                fridge, expiring, budget, members,
                strings(m.get("allergies")), strings(m.get("dislikes")), strings(m.get("audiences")));
    }

    public boolean isEmpty() {
        return fridge.isEmpty() && budget <= 0 && members <= 0 && allergies.isEmpty()
                && dislikes.isEmpty() && audiences.isEmpty() && expiring.isEmpty();
    }

    /** Khối văn bản nối vào prompt Gemini; rỗng nếu không có ngữ cảnh. */
    public static String toPromptBlock(Map<String, Object> raw) {
        AiChatContext c = from(raw);
        if (c.isEmpty()) return "";
        StringBuilder sb = new StringBuilder("\n\nNgữ cảnh của người dùng (hãy dựa vào đây để cá nhân hóa câu trả lời):\n");
        if (!c.fridge.isEmpty()) {
            sb.append("- Tủ lạnh: ");
            int limit = Math.min(c.fridge.size(), 25);
            for (int i = 0; i < limit; i++) {
                FridgeEntry f = c.fridge.get(i);
                if (i > 0) sb.append("; ");
                sb.append(f.name());
                if (!f.quantity().isEmpty()) sb.append(" (").append(f.quantity()).append(')');
                if (f.daysLeft() < 99) sb.append(" [còn ").append(f.daysLeft()).append(" ngày]");
            }
            sb.append('\n');
        }
        if (!c.expiring.isEmpty()) sb.append("- Sắp hết hạn (ưu tiên dùng trước): ").append(String.join(", ", c.expiring)).append('\n');
        if (c.budget > 0) sb.append("- Ngân sách tuần: ").append(money(c.budget)).append('\n');
        if (c.members > 0) sb.append("- Số thành viên: ").append(c.members).append('\n');
        if (!c.allergies.isEmpty()) sb.append("- DỊ ỨNG (tuyệt đối KHÔNG đề xuất): ").append(String.join(", ", c.allergies)).append('\n');
        if (!c.dislikes.isEmpty()) sb.append("- Không thích (nên tránh): ").append(String.join(", ", c.dislikes)).append('\n');
        if (!c.audiences.isEmpty()) sb.append("- Đối tượng đặc biệt: ").append(String.join(", ", c.audiences)).append('\n');
        sb.append("Quy tắc: tránh hoàn toàn nguyên liệu dị ứng, ưu tiên nguyên liệu sắp hết hạn, bám sát ngân sách.");
        return sb.toString();
    }

    // ---------------------------------------------------------------- rule-based fallback

    public static Reply fallbackReply(String message, Map<String, Object> rawContext) {
        AiChatContext c = from(rawContext);
        String q = message == null ? "" : message.toLowerCase(Locale.ROOT).trim();

        if (q.contains("mình có") || q.contains("với những nguyên liệu") || q.contains("với nguyên liệu")
                || q.contains("vừa quét")) {
            return c.ingredientsReply(q);
        }
        if (q.contains("sơ chế") || q.contains("so che")) return c.prepReply(q);
        if (q.contains("mặn") || q.contains("nhạt") || q.contains("cháy") || q.contains("khét")
                || q.contains("cứu món") || q.contains("quá chua") || q.contains("quá ngọt")) {
            return c.rescueReply(q);
        }
        if (q.contains("thay thế") || q.contains("thay bằng")) {
            return c.substituteReply(q);
        }
        if (q.contains("ngân sách") || q.contains("tiết kiệm") || q.contains("tiền")) return c.budgetReply();
        if (q.contains("gia đình") || q.contains("thực đơn")) return c.familyReply();
        if (q.contains("nên nấu") || q.contains("hôm nay") || q.contains("ăn gì")) return c.todayReply();
        if (q.contains("tủ lạnh") || q.contains("nguyên liệu") || q.contains("có gì") || q.contains("nấu gì")) {
            return c.ingredientsReply(q);
        }
        return c.welcomeReply();
    }

    private Reply welcomeReply() {
        String answer = "Chào bạn! Tôi là **Trợ lý Bếp AI SmartCook**. Tôi có thể:\n\n"
                + "• Gợi ý món hôm nay từ tủ lạnh, ưu tiên đồ sắp hết hạn.\n"
                + "• Lập thực đơn theo ngân sách và số người trong gia đình.\n"
                + "• Hướng dẫn sơ chế, thay thế nguyên liệu và cứu món mặn/nhạt/cháy.\n\n"
                + "Hôm nay gian bếp nhà bạn cần giúp gì?";
        return new Reply(answer, List.of("Hôm nay nên nấu món gì?", "Cứu món mặn/nhạt/cháy", "Thực đơn cho gia đình"));
    }

    private Reply todayReply() {
        List<String> usable = usableIngredients();
        StringBuilder sb = new StringBuilder("🍽️ **Gợi ý cho hôm nay");
        if (members > 0) sb.append(" (").append(members).append(" người)");
        sb.append(":**\n\n");
        if (usable.isEmpty()) {
            sb.append("Tủ lạnh của bạn đang trống nên mình gợi ý món dễ đi chợ:\n")
                    .append("1. **Canh bí đỏ thịt bằm (30 phút)** – ngọt thanh, ít tốn kém.\n")
                    .append("2. **Trứng chiên cà chua (15 phút)** – nhanh, đủ đạm.\n");
        } else {
            if (!expiring.isEmpty()) {
                sb.append("⏰ Nên dùng sớm: **").append(String.join(", ", expiring)).append("**.\n\n");
            }
            appendDishIdeas(sb, usable, 3);
        }
        appendConstraintNotes(sb);
        return new Reply(sb.toString().trim(), List.of("Gợi ý món từ nguyên liệu mình nhập", "Món theo ngân sách", "Cách sơ chế nguyên liệu"));
    }

    private Reply ingredientsReply(String q) {
        List<String> typed = extractTypedIngredients(q);
        List<String> base = typed.isEmpty() ? usableIngredients() : filterAllergy(typed);
        StringBuilder sb = new StringBuilder("🍳 **Gợi ý món từ nguyên liệu sẵn có");
        if (!typed.isEmpty()) sb.append(" bạn vừa nhập");
        sb.append(":**\n\n");
        if (base.isEmpty()) {
            sb.append("Mình chưa thấy nguyên liệu nào. Hãy nhập dạng: *Mình có: trứng, cà chua, hành lá* hoặc thêm đồ vào Tủ lạnh nhé.");
            return new Reply(sb.toString(), List.of("Gợi ý món từ ảnh tủ lạnh", "Hôm nay nên nấu món gì?"));
        }
        sb.append("Nguyên liệu: ").append(String.join(", ", base.subList(0, Math.min(base.size(), 8)))).append("\n\n");
        appendDishIdeas(sb, base, 3);
        appendConstraintNotes(sb);
        return new Reply(sb.toString().trim(), List.of("Cách sơ chế nguyên liệu", "Món theo ngân sách", "Thực đơn cho gia đình"));
    }

    private Reply prepReply(String q) {
        StringBuilder sb = new StringBuilder("🔪 **Mẹo sơ chế nhanh:**\n\n");
        boolean specific = false;
        String[][] tips = {
                {"cá", "Cá: cạo vảy, bỏ ruột, rửa với muối + gừng/rượu trắng rồi để ráo 5 phút để hết tanh."},
                {"tôm", "Tôm: cắt râu, rút chỉ đen ở lưng, ngâm nước muối loãng 5 phút cho thịt chắc."},
                {"gà", "Thịt gà: chà muối hạt + gừng, rửa sạch, trụng nhanh nước sôi nếu muốn thịt trắng, sạch mùi."},
                {"thịt", "Thịt heo/bò: rửa nhanh với nước muối loãng, thấm khô; thái ngang thớ để thịt mềm."},
                {"mực", "Mực: bỏ mắt, mỏ, túi mực; lột da, ngâm nước gừng/rượu để bớt tanh."},
                {"rau", "Rau lá: ngâm nước muối pha loãng 10 phút, rửa dưới vòi nước chảy rồi để ráo."},
                {"hành", "Hành/tỏi: ngâm nước ấm 2 phút sẽ dễ bóc vỏ; khi băm, thêm chút muối để không dính dao."},
                {"khoai", "Khoai/củ: gọt xong ngâm nước để không thâm, cắt miếng đều nhau để chín đồng loạt."},
                {"đậu", "Đậu hũ: để ráo nước, thấm khô trước khi chiên để không bắn dầu."},
        };
        for (String[] t : tips) {
            if (q.contains(t[0])) {
                sb.append("• ").append(t[1]).append('\n');
                specific = true;
            }
        }
        if (!specific) {
            for (String[] t : tips) sb.append("• ").append(t[1]).append('\n');
            if (!expiring.isEmpty()) {
                sb.append("\n⏰ Hãy sơ chế trước: ").append(String.join(", ", expiring)).append('.');
            }
        }
        return new Reply(sb.toString().trim(), List.of("Thay thế nguyên liệu", "Cứu món mặn/nhạt/cháy"));
    }

    private Reply substituteReply(String q) {
        String[][] subs = {
                {"mật ong", "đường nâu/đường phèn nấu chảy (tỉ lệ 1:1)"},
                {"kem tươi", "sữa tươi nấu sệt với chút bơ, hoặc sữa chua Hy Lạp"},
                {"bơ", "dầu ăn + chút muối hoặc margarine"},
                {"thịt bò", "thịt heo nạc hoặc ức gà (rẻ hơn 30-40%)"},
                {"cá hồi", "cá basa/cá thu (rẻ hơn ~50%)"},
                {"tôm", "trứng hoặc đậu hũ"},
                {"rau mùi", "hành lá hoặc ngò gai"},
                {"mì ý", "bún hoặc mì gói"},
                {"bột bắp", "bột năng hoặc bột gạo"},
                {"chanh", "giấm táo hoặc quất"},
                {"sả", "lá chanh hoặc gừng thái sợi"},
        };
        StringBuilder sb = new StringBuilder("🔄 **Gợi ý nguyên liệu thay thế:**\n\n");
        boolean specific = false;
        for (String[] s : subs) {
            if (q.contains(s[0])) {
                sb.append("• **").append(s[0]).append(":** ").append(s[1]).append('\n');
                specific = true;
            }
        }
        if (!specific) {
            for (int i = 0; i < 6; i++) sb.append("• **").append(subs[i][0]).append(":** ").append(subs[i][1]).append('\n');
        }
        if (!allergies.isEmpty()) {
            sb.append("\n⚠️ Lưu ý dị ứng của gia đình: ").append(String.join(", ", allergies))
                    .append(" – đừng chọn nguyên liệu thay thế chứa các chất này.");
        }
        return new Reply(sb.toString().trim(), List.of("Món theo ngân sách", "Cứu món mặn/nhạt/cháy"));
    }

    private Reply rescueReply(String q) {
        StringBuilder sb = new StringBuilder("🛟 **Cách cứu món ăn:**\n\n");
        boolean any = false;
        if (q.contains("mặn")) {
            sb.append("• **Quá mặn:** thêm khoai tây/bí/đậu hũ vào hầm 5 phút, châm thêm nước sôi và một chút chanh hoặc đường.\n");
            any = true;
        }
        if (q.contains("nhạt")) {
            sb.append("• **Quá nhạt:** nêm từng chút nước mắm/muối, thêm chút hạt nêm, đun sôi lại 1-2 phút rồi nếm.\n");
            any = true;
        }
        if (q.contains("cháy") || q.contains("khét")) {
            sb.append("• **Cháy/khét:** chuyển ngay phần chưa cháy sang nồi mới (không cạo đáy), thêm lát hành/gừng, cho vài giọt chanh để át mùi khét.\n");
            any = true;
        }
        if (q.contains("quá chua")) {
            sb.append("• **Quá chua:** thêm chút đường hoặc nước dừa, nêm lại nước mắm.\n");
            any = true;
        }
        if (q.contains("quá ngọt")) {
            sb.append("• **Quá ngọt:** thêm vài giọt chanh/giấm và chút nước mắm để cân bằng.\n");
            any = true;
        }
        if (!any) {
            sb.append("• **Mặn:** thêm khoai tây, rau củ hoặc nước sôi.\n")
                    .append("• **Nhạt:** nêm từng chút nước mắm/muối.\n")
                    .append("• **Cháy/khét:** đổi sang nồi mới, bỏ phần cháy, thêm hành/gừng để át mùi.\n");
        }
        return new Reply(sb.toString().trim(), List.of("Thay thế nguyên liệu", "Hôm nay nên nấu món gì?"));
    }

    private Reply budgetReply() {
        long weekly = budget > 0 ? budget : 500_000L;
        int people = members > 0 ? members : 3;
        long perDay = weekly / 7;
        long perMeal = perDay / 3;
        StringBuilder sb = new StringBuilder("💰 **Món theo ngân sách**\n\n");
        sb.append("Ngân sách tuần ").append(money(weekly)).append(" cho ").append(people).append(" người ≈ ")
                .append(money(perDay)).append("/ngày (~").append(money(perMeal)).append("/bữa).\n\n");
        sb.append("• Ưu tiên đạm rẻ: trứng, đậu hũ, cá basa, thịt heo nạc.\n")
                .append("• Dùng rau củ theo mùa (bí, rau muống, cải) cho canh/xào.\n");
        if (!expiring.isEmpty()) sb.append("• Dùng trước đồ sắp hết hạn: ").append(String.join(", ", expiring)).append(" để không lãng phí.\n");
        if (perMeal < 30_000L) sb.append("• Mỗi bữa nên 1 món mặn + 1 canh + rau để vừa ngân sách.\n");
        else sb.append("• Bạn có thể thêm 1 món đạm chính mỗi bữa trưa/tối.\n");
        appendConstraintNotes(sb);
        return new Reply(sb.toString().trim(), List.of("Thực đơn cho gia đình", "Thay thế nguyên liệu"));
    }

    private Reply familyReply() {
        int people = members > 0 ? members : 3;
        StringBuilder sb = new StringBuilder("👨‍👩‍👧 **Thực đơn cho gia đình ").append(people).append(" người**\n\n");
        sb.append("• Sáng: cháo/bún/bánh mì trứng – nhanh gọn, nhẹ bụng.\n")
                .append("• Trưa: cơm + 1 món mặn + canh + rau.\n")
                .append("• Tối: món hấp/luộc/canh thanh đạm, dễ tiêu.\n");
        if (audiences.stream().anyMatch(a -> a.toLowerCase(Locale.ROOT).contains("trẻ"))) {
            sb.append("• Có trẻ nhỏ: nấu mềm, ít cay, cắt nhỏ, ưu tiên cá/trứng/rau xanh.\n");
        }
        if (audiences.stream().anyMatch(a -> a.toLowerCase(Locale.ROOT).contains("cao tuổi") || a.toLowerCase(Locale.ROOT).contains("người già"))) {
            sb.append("• Có người lớn tuổi: giảm muối, món hầm/cháo mềm, nhiều rau.\n");
        }
        if (budget > 0) sb.append("• Ngân sách tuần: ").append(money(budget)).append(" – dùng mục Thực đơn để tạo kế hoạch 7 ngày.\n");
        appendConstraintNotes(sb);
        return new Reply(sb.toString().trim(), List.of("Món theo ngân sách", "Hôm nay nên nấu món gì?"));
    }

    // ---------------------------------------------------------------- helpers

    private List<String> usableIngredients() {
        List<String> names = new ArrayList<>();
        for (String e : expiring) addDistinct(names, e);
        for (FridgeEntry f : fridge) {
            if (f.daysLeft() >= 0) addDistinct(names, f.name());
        }
        return filterAllergy(names);
    }

    private static void addDistinct(List<String> names, String name) {
        for (String n : names) if (n.equalsIgnoreCase(name)) return;
        names.add(name);
    }

    private List<String> filterAllergy(List<String> names) {
        List<String> out = new ArrayList<>();
        for (String n : names) {
            if (!conflicts(n)) out.add(n);
        }
        return out;
    }

    private boolean conflicts(String ingredient) {
        String lower = ingredient.toLowerCase(Locale.ROOT);
        for (String a : allergies) {
            String al = a.toLowerCase(Locale.ROOT);
            if (al.length() >= 2 && (lower.contains(al) || al.contains(lower))) return true;
        }
        return false;
    }

    private void appendConstraintNotes(StringBuilder sb) {
        if (!allergies.isEmpty()) {
            sb.append("\n⚠️ Đã tránh các nguyên liệu dị ứng: ").append(String.join(", ", allergies)).append('.');
        }
        if (!dislikes.isEmpty()) {
            sb.append("\n🙅 Gia đình không thích: ").append(String.join(", ", dislikes)).append('.');
        }
        if (budget > 0) {
            sb.append("\n💰 Bám ngân sách tuần ").append(money(budget)).append('.');
        }
    }

    private static List<String> extractTypedIngredients(String q) {
        int idx = q.indexOf(':');
        String tail = null;
        if (idx >= 0 && idx + 1 < q.length()) {
            tail = q.substring(idx + 1);
        } else if (q.contains("mình có")) {
            tail = q.substring(q.indexOf("mình có") + "mình có".length());
        }
        List<String> out = new ArrayList<>();
        if (tail == null) return out;
        for (String part : tail.split("[,;\\n]|\\svà\\s")) {
            String p = part.replace("?", "").replace(".", "").trim();
            if (p.length() >= 2 && p.length() <= 40 && !p.contains("nấu gì")) out.add(p);
        }
        return out;
    }

    private void appendDishIdeas(StringBuilder sb, List<String> ingredients, int max) {
        String[][] dishes = {
                {"trứng", "Trứng chiên/ cuộn hành hoa (12 phút)"},
                {"cà chua", "Canh/ sốt cà chua (15 phút)"},
                {"gà", "Gà kho gừng hoặc gà xào sả ớt (30 phút)"},
                {"heo", "Thịt heo kho trứng/ rim tiêu (40 phút)"},
                {"thịt", "Thịt xào rau củ hoặc thịt luộc chấm mắm (25 phút)"},
                {"bò", "Bò xào hành tây (20 phút)"},
                {"cá", "Cá kho tiêu hoặc canh chua cá (30 phút)"},
                {"tôm", "Tôm rim mặn ngọt (20 phút)"},
                {"đậu", "Đậu hũ sốt cà chua (20 phút)"},
                {"bí", "Canh bí nấu thịt bằm (20 phút)"},
                {"rau", "Rau xào tỏi hoặc luộc chấm tương (10 phút)"},
                {"cải", "Cải xào tỏi hoặc canh cải thịt bằm (12 phút)"},
                {"nấm", "Nấm xào bơ tỏi hoặc canh nấm (15 phút)"},
                {"khoai", "Khoai tây chiên/ nấu canh xương (25 phút)"},
                {"mì", "Mì xào rau củ (15 phút)"},
                {"bún", "Bún trộn rau thịt (15 phút)"},
                {"gạo", "Cháo trắng nấu với thịt/ trứng (30 phút)"},
        };
        List<String> picked = new ArrayList<>();
        Set<String> seen = new LinkedHashSet<>();
        for (String ing : ingredients) {
            String lower = ing.toLowerCase(Locale.ROOT);
            for (String[] d : dishes) {
                if (lower.contains(d[0]) && seen.add(d[1])) {
                    picked.add("**" + d[1] + "** – dùng " + ing);
                    break;
                }
            }
            if (picked.size() >= max) break;
        }
        if (picked.isEmpty()) {
            picked.add("**Xào chung các nguyên liệu với tỏi (15 phút)** – nhanh, ít hao.");
            picked.add("**Nấu canh nguyên liệu + chút thịt/trứng (20 phút)** – dễ ăn.");
        }
        for (int i = 0; i < picked.size(); i++) {
            sb.append(i + 1).append(". ").append(picked.get(i)).append('\n');
        }
    }

    private static String money(long amount) {
        return NumberFormat.getInstance(Locale.GERMANY).format(amount) + "đ";
    }

    private static String formatQty(Object v) {
        if (v instanceof Number n) {
            double d = n.doubleValue();
            return d == Math.rint(d) ? String.valueOf((long) d) : String.valueOf(d);
        }
        return "";
    }

    private static String str(Object o) {
        return o == null ? "" : o.toString().trim();
    }

    private static List<String> strings(Object o) {
        List<String> out = new ArrayList<>();
        if (o instanceof List<?> list) {
            for (Object x : list) {
                String s = str(x);
                if (!s.isEmpty() && out.stream().noneMatch(e -> e.equalsIgnoreCase(s))) out.add(s);
            }
        }
        return out;
    }
}
