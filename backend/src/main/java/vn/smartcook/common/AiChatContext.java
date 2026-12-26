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

    public record Reply(String answer, String richAnswer, List<String> suggestions) {
        public Reply(String answer, List<String> suggestions) {
            this(GeminiVisionService.cleanAiChatText(answer), GeminiVisionService.formatRichAiChatText(answer), suggestions);
        }
    }

    private final List<FridgeEntry> fridge;
    private final List<String> expiring;
    private final long budget;
    private final int members;
    private final List<String> allergies;
    private final List<String> dislikes;
    private final List<String> diets;
    private final List<String> likes;
    private final List<String> recentScanned;
    private final List<String> audiences;

    private AiChatContext(
            List<FridgeEntry> fridge,
            List<String> expiring,
            long budget,
            int members,
            List<String> allergies,
            List<String> dislikes,
            List<String> diets,
            List<String> likes,
            List<String> recentScanned,
            List<String> audiences) {
        this.fridge = fridge;
        this.expiring = expiring;
        this.budget = budget;
        this.members = members;
        this.allergies = allergies;
        this.dislikes = dislikes;
        this.diets = diets;
        this.likes = likes;
        this.recentScanned = recentScanned;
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
                strings(m.get("allergies")), strings(m.get("dislikes")),
                strings(m.get("diets")), strings(m.get("likes")),
                strings(m.get("recentScanned")), strings(m.get("audiences")));
    }

    public boolean isEmpty() {
        return fridge.isEmpty() && budget <= 0 && members <= 0 && allergies.isEmpty()
                && dislikes.isEmpty() && diets.isEmpty() && likes.isEmpty()
                && recentScanned.isEmpty() && audiences.isEmpty() && expiring.isEmpty();
    }

    /** Khối văn bản nối vào prompt Gemini; rỗng nếu không có ngữ cảnh truyền vào. */
    public static String toPromptBlock(Map<String, Object> raw) {
        if (raw == null || raw.isEmpty()) return "";
        AiChatContext c = from(raw);
        if (c.isEmpty()) {
            return "\n\nNgữ cảnh của người dùng:\n- Tủ lạnh: Hiện đang trống (không tự suy đoán nguyên liệu trong tủ lạnh).\n";
        }
        StringBuilder sb = new StringBuilder("\n\nNgữ cảnh thực tế của người dùng (chỉ bám sát dữ liệu này, không bịa thêm):\n");
        if (!c.fridge.isEmpty()) {
            sb.append("- Tủ lạnh hiện có: ");
            int limit = Math.min(c.fridge.size(), 25);
            for (int i = 0; i < limit; i++) {
                FridgeEntry f = c.fridge.get(i);
                if (i > 0) sb.append("; ");
                sb.append(f.name());
                if (!f.quantity().isEmpty()) sb.append(" (").append(f.quantity()).append(')');
                if (f.daysLeft() < 99) sb.append(" [còn ").append(f.daysLeft()).append(" ngày]");
            }
            sb.append('\n');
        } else {
            sb.append("- Tủ lạnh hiện có: Đang trống (chưa có nguyên liệu nào được lưu).\n");
        }
        if (!c.expiring.isEmpty()) sb.append("- Sắp hết hạn (ưu tiên dùng trước): ").append(String.join(", ", c.expiring)).append('\n');
        if (!c.recentScanned.isEmpty()) sb.append("- Vừa quét từ ảnh tủ lạnh: ").append(String.join(", ", c.recentScanned)).append('\n');
        if (c.budget > 0) sb.append("- Ngân sách tuần: ").append(money(c.budget)).append('\n');
        if (c.members > 0) sb.append("- Số người ăn: ").append(c.members).append('\n');
        if (!c.likes.isEmpty()) sb.append("- Khẩu vị/món yêu thích: ").append(String.join(", ", c.likes)).append('\n');
        if (!c.diets.isEmpty()) sb.append("- Chế độ ăn ưu tiên: ").append(String.join(", ", c.diets)).append('\n');
        if (!c.allergies.isEmpty()) sb.append("- DỊ ỨNG (tuyệt đối KHÔNG đề xuất): ").append(String.join(", ", c.allergies)).append('\n');
        if (!c.dislikes.isEmpty()) sb.append("- Không thích (nên tránh): ").append(String.join(", ", c.dislikes)).append('\n');
        if (!c.audiences.isEmpty()) sb.append("- Đối tượng đặc biệt: ").append(String.join(", ", c.audiences)).append('\n');
        sb.append("Quy tắc bắt buộc: tránh hoàn toàn nguyên liệu dị ứng, ưu tiên nguyên liệu sắp hết hạn, tôn trọng chế độ ăn/đối tượng đặc biệt, bám sát ngân sách, không tự bịa số liệu hay nguyên liệu không có trong ngữ cảnh.");
        return sb.toString();
    }

    /** Xác định tin nhắn (hoặc lượt nối tiếp gần nhất) có liên quan tới nấu ăn, món ăn, thực đơn hoặc dinh dưỡng không. */
    public static boolean isCookingOrFoodIntent(String message, List<Map<String, String>> history) {
        String q = message == null ? "" : message.toLowerCase(Locale.ROOT).trim();
        if (q.isEmpty()) return false;

        boolean hasEmotionalMarker = hasAnyToken(q,
                "buồn", "buon", "mệt", "met", "stress", "áp lực", "ap luc",
                "chán", "chan", "cô đơn", "co don", "khóc", "khoc",
                "tâm sự", "tam su", "thất vọng", "that vong", "lo lắng", "lo lang",
                "tổn thương", "ton thuong", "chia tay", "cãi nhau", "cai nhau");

        boolean hasFoodKeyword = hasAnyToken(q,
                "nấu", "nau", "món", "mon", "công thức", "cong thuc", "bếp", "bep",
                "nguyên liệu", "nguyen lieu", "tủ lạnh", "tu lanh", "thực đơn", "thuc don",
                "ăn gì", "an gi", "đi chợ", "di cho", "sơ chế", "so che",
                "thay thế", "thay the", "gia vị", "gia vi", "chiên", "chien",
                "xào", "xao", "kho ", " kho", "canh ", "hấp", "hap", "nướng", "nuong",
                "luộc", "luoc", "nêm", "nem", "mặn", "nhạt", "cháy", "khét", "cứu món",
                "dinh dưỡng", "dinh duong", "calo", "bữa sáng", "bữa trưa", "bữa tối",
                "đói", "thức ăn", "đồ ăn", "đồ uống", "nước uống", "trà", "sinh tố", "cơm");

        if (hasFoodKeyword) return true;
        if (hasEmotionalMarker) return false;

        // Chỉ coi là câu hỏi nối tiếp chủ đề bếp khi lượt trước đó thực sự đang nói về nấu ăn
        if (history != null && !history.isEmpty()) {
            boolean followUpTone = hasAnyToken(q,
                    "chi tiết", "chi tiet", "bước ", "buoc ", "thêm", "them",
                    "thay bằng", "thay bang", "bao nhiêu", "bao nhieu", "mấy phút", "may phut",
                    "cách làm", "cach lam", "làm sao", "lam sao", "món 1", "món 2", "món đó",
                    "trẻ em", "người lớn", "ăn được không", "an duoc khong");
            if (followUpTone) {
                for (int i = history.size() - 1; i >= Math.max(0, history.size() - 4); i--) {
                    Map<String, String> turn = history.get(i);
                    if (turn == null) continue;
                    String prev = str(turn.get("text")).toLowerCase(Locale.ROOT);
                    if (hasAnyToken(prev, "nấu", "nguyên liệu", "thời gian", "bước", "món gợi ý", "công thức")) {
                        return true;
                    }
                }
            }
        }
        return false;
    }

    public static boolean isEmotionalOrSupportMessage(String message) {
        String q = message == null ? "" : message.toLowerCase(Locale.ROOT).trim();
        return hasAnyToken(q,
                "buồn", "buon", "mệt", "met", "stress", "áp lực", "ap luc",
                "chán", "chan", "cô đơn", "co don", "khóc", "khoc",
                "tâm sự", "tam su", "thất vọng", "that vong", "lo lắng", "lo lang",
                "tổn thương", "ton thuong", "chia tay", "cãi nhau", "cai nhau");
    }

    private static boolean hasAnyToken(String text, String... tokens) {
        for (String token : tokens) {
            if (text.contains(token)) return true;
        }
        return false;
    }

    // ---------------------------------------------------------------- rule-based fallback

    public static Reply fallbackReply(String message, Map<String, Object> rawContext) {
        AiChatContext c = from(rawContext);
        String q = message == null ? "" : message.toLowerCase(Locale.ROOT).trim();

        if (!isCookingOrFoodIntent(q, List.of())) {
            if (isEmotionalOrSupportMessage(q)) {
                return c.empathyReply(q);
            }
            return c.casualReply(q);
        }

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

    private Reply empathyReply(String q) {
        String lead = q.contains("mệt") || q.contains("áp lực") || q.contains("stress")
                ? "💛 Nghe bạn nói thấy mệt như vậy, mình thật sự hiểu cảm giác kiệt sức khi mọi thứ dồn lại. **Bạn đừng tự tạo thêm áp lực cho mình ngay lúc này nhé.**"
                : "💛 Nghe bạn chia sẻ đang thấy buồn, mình thật sự thương và ở đây lắng nghe bạn nhé. **Không phải ngày nào mình cũng cần phải mạnh mẽ hay ổn ngay đâu.**";
        String answer = lead
                + "\n\n🌿 Bạn có muốn kể cho mình nghe hôm nay có chuyện gì làm bạn nặng lòng không? Đôi khi nói ra hết sẽ thấy nhẹ hơn một chút."
                + "\n\n☕ Bạn cứ nghỉ ngơi, hít thở chậm vài nhịp; còn khi nào bạn muốn tìm món gì nhẹ nhàng hay chỉ đơn giản là trò chuyện tiếp, mình luôn sẵn sàng.";
        return new Reply(answer, List.of("Mình muốn tâm sự thêm", "Gợi ý cách thư giãn nhanh", "Lúc nào cần nấu món nhẹ thì gợi ý nhé"));
    }

    private Reply casualReply(String q) {
        if (q.contains("cảm ơn") || q.contains("cam on") || q.contains("thanks")) {
            return new Reply(
                    "✨ Không có gì đâu! **Rất vui vì giúp được bạn.** Khi nào cần trò chuyện hay hỏi về chuyện bếp núc, cứ nhắn mình nhé.",
                    List.of("Hôm nay nên nấu món gì?", "Trò chuyện tiếp nhé", "Mẹo nấu ăn hay"));
        }
        return welcomeReply();
    }

    private Reply welcomeReply() {
        String answer = "👋 Chào bạn! Mình là **Trợ lý AI SmartCook**.\n\n"
                + "✨ Mình có thể hỗ trợ bạn:\n"
                + "• 🍳 **Gợi ý món ăn** từ tủ lạnh, ưu tiên đồ sắp hết hạn\n"
                + "• 🥗 **Lập thực đơn** theo ngân sách và số người ăn\n"
                + "• 💡 **Sơ chế, thay nguyên liệu**, cứu món mặn/cháy hoặc **trò chuyện tâm sự**\n\n"
                + "💬 Hôm nay bạn muốn chia sẻ điều gì hoặc đang định nấu món nào nè?";
        return new Reply(answer, List.of("Hôm nay nên nấu món gì?", "Cứu món mặn/nhạt/cháy", "Thực đơn cho gia đình"));
    }

    private Reply todayReply() {
        List<String> usable = usableIngredients();
        StringBuilder sb = new StringBuilder("🍽️ Gợi ý cho hôm nay");
        if (members > 0) sb.append(" (").append(members).append(" người)");
        sb.append(":\n\n");
        if (usable.isEmpty()) {
            sb.append("Tủ lạnh của bạn hiện chưa có nguyên liệu phù hợp nên mình gợi ý 2 món dễ đi chợ:\n")
                    .append("1. Canh bí đỏ thịt bằm (30 phút) – ngọt thanh, dễ nấu.\n")
                    .append("2. Trứng chiên cà chua (15 phút) – nhanh gọn, đủ đạm.\n");
        } else {
            if (!expiring.isEmpty()) {
                sb.append("⏰ Nên dùng sớm: ").append(String.join(", ", expiring)).append(".\n\n");
            }
            appendDishIdeas(sb, usable, 3);
        }
        appendConstraintNotes(sb);
        return new Reply(sb.toString().trim(), List.of("Gợi ý món từ nguyên liệu mình nhập", "Món theo ngân sách", "Cách sơ chế nguyên liệu"));
    }

    private Reply ingredientsReply(String q) {
        List<String> typed = extractTypedIngredients(q);
        List<String> base = typed.isEmpty() ? usableIngredients() : filterAllergy(typed);
        StringBuilder sb = new StringBuilder("🍳 Gợi ý món từ nguyên liệu sẵn có");
        if (!typed.isEmpty()) sb.append(" bạn vừa nhập");
        sb.append(":\n\n");
        if (base.isEmpty()) {
            sb.append("Mình chưa thấy nguyên liệu nào. Bạn hãy nhập theo mẫu \"Mình có: trứng, cà chua, hành lá\" hoặc thêm đồ vào Tủ lạnh nhé.");
            return new Reply(sb.toString(), List.of("Gợi ý món từ ảnh tủ lạnh", "Hôm nay nên nấu món gì?"));
        }
        sb.append("Nguyên liệu đang dùng: ").append(String.join(", ", base.subList(0, Math.min(base.size(), 8)))).append("\n\n");
        appendDishIdeas(sb, base, 3);
        appendConstraintNotes(sb);
        return new Reply(sb.toString().trim(), List.of("Cách sơ chế nguyên liệu", "Món theo ngân sách", "Thực đơn cho gia đình"));
    }

    private Reply prepReply(String q) {
        StringBuilder sb = new StringBuilder("🔪 Mẹo sơ chế nhanh:\n\n");
        boolean specific = false;
        String[][] tips = {
                {"cá", "Cá: cạo vảy, bỏ ruột, rửa với muối và lát gừng hoặc rượu trắng 5 phút để hết tanh."},
                {"tôm", "Tôm: cắt râu, rút chỉ đen ở lưng, ngâm nước muối loãng 5 phút cho thịt chắc."},
                {"gà", "Thịt gà: chà muối hạt + vài lát gừng, rửa sạch, trụng nhanh nước sôi nếu muốn thịt trắng sạch."},
                {"thịt", "Thịt heo/bò: rửa nhanh với nước muối loãng, thấm khô; thái ngang thớ để thịt mềm."},
                {"mực", "Mực: bỏ mắt, mỏ, túi mực; lột da, rửa với nước gừng để khử mùi tanh."},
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
                {"mật ong", "đường nâu hoặc đường phèn nấu chảy (tỉ lệ 1:1)"},
                {"kem tươi", "sữa tươi nấu sệt với chút bơ, hoặc sữa chua không đường"},
                {"bơ", "dầu ăn + chút muối hoặc bơ thực vật"},
                {"thịt bò", "thịt heo nạc hoặc ức gà (thường tiết kiệm hơn khoảng 30%)"},
                {"cá hồi", "cá basa hoặc cá thu (thường tiết kiệm hơn khoảng 50%)"},
                {"tôm", "trứng hoặc đậu hũ"},
                {"rau mùi", "hành lá hoặc ngò gai"},
                {"mì ý", "bún hoặc mì trứng"},
                {"bột bắp", "bột năng hoặc bột gạo"},
                {"chanh", "giấm táo hoặc quất"},
                {"sả", "lá chanh hoặc gừng thái lát"},
        };
        StringBuilder sb = new StringBuilder("🔄 Gợi ý nguyên liệu thay thế:\n\n");
        boolean specific = false;
        for (String[] s : subs) {
            if (q.contains(s[0])) {
                sb.append("• ").append(s[0]).append(": thay bằng ").append(s[1]).append('\n');
                specific = true;
            }
        }
        if (!specific) {
            for (int i = 0; i < 6; i++) sb.append("• ").append(subs[i][0]).append(": thay bằng ").append(subs[i][1]).append('\n');
        }
        if (!allergies.isEmpty()) {
            sb.append("\n⚠️ Lưu ý dị ứng của gia đình: ").append(String.join(", ", allergies))
                    .append(" – tránh chọn nguyên liệu thay thế chứa các nhóm này.");
        }
        return new Reply(sb.toString().trim(), List.of("Món theo ngân sách", "Cứu món mặn/nhạt/cháy"));
    }

    private Reply rescueReply(String q) {
        StringBuilder sb = new StringBuilder("🛟 Cách cứu món ăn:\n\n");
        boolean any = false;
        if (q.contains("mặn")) {
            sb.append("• Quá mặn: thêm khoai tây, bí hoặc đậu hũ vào nấu thêm 5 phút, châm thêm nước sôi và một ít nước cốt chanh hoặc chút đường.\n");
            any = true;
        }
        if (q.contains("nhạt")) {
            sb.append("• Quá nhạt: nêm thêm từng muỗng cà phê nước mắm hoặc chút muối, đun sôi lại 1–2 phút rồi nếm lại.\n");
            any = true;
        }
        if (q.contains("cháy") || q.contains("khét")) {
            sb.append("• Bị cháy/khét: chuyển ngay phần chưa cháy sang nồi sạch (không cạo đáy nồi), thêm vài lát hành hoặc gừng và vài giọt chanh để át mùi khét.\n");
            any = true;
        }
        if (q.contains("quá chua")) {
            sb.append("• Quá chua: thêm nửa muỗng đường hoặc ít nước dừa tươi, nêm lại nước mắm cho hài hòa.\n");
            any = true;
        }
        if (q.contains("quá ngọt")) {
            sb.append("• Quá ngọt: thêm vài giọt chanh/giấm và chút nước mắm để cân bằng vị.\n");
            any = true;
        }
        if (!any) {
            sb.append("• Quá mặn: thêm khoai tây, rau củ hoặc nước sôi.\n")
                    .append("• Quá nhạt: nêm thêm từng muỗng cà phê nước mắm hoặc muối.\n")
                    .append("• Bị cháy/khét: đổi sang nồi mới, bỏ phần cháy, thêm hành hoặc lát gừng để át mùi.\n");
        }
        return new Reply(sb.toString().trim(), List.of("Thay thế nguyên liệu", "Hôm nay nên nấu món gì?"));
    }

    private Reply budgetReply() {
        long weekly = budget > 0 ? budget : 500_000L;
        int people = members > 0 ? members : 3;
        long perDay = weekly / 7;
        long perMeal = perDay / 3;
        StringBuilder sb = new StringBuilder("💰 Gợi ý theo ngân sách:\n\n");
        sb.append("Ngân sách tuần ").append(money(weekly)).append(" cho ").append(people).append(" người ≈ ")
                .append(money(perDay)).append("/ngày (~").append(money(perMeal)).append("/bữa).\n\n");
        sb.append("• Ưu tiên đạm hợp túi tiền: trứng, đậu hũ, cá basa, thịt heo nạc.\n")
                .append("• Chọn rau củ theo mùa (bí, rau muống, cải) cho món canh và xào.\n");
        if (!expiring.isEmpty()) sb.append("• Dùng trước đồ sắp hết hạn: ").append(String.join(", ", expiring)).append(" để tránh lãng phí.\n");
        if (perMeal < 30_000L) sb.append("• Mỗi bữa nên nấu 1 món mặn + 1 món canh rau để vừa ngân sách.\n");
        else sb.append("• Bạn có thể bố trí 1 món đạm chính + 1 món canh/rau cho mỗi bữa trưa và tối.\n");
        appendConstraintNotes(sb);
        return new Reply(sb.toString().trim(), List.of("Thực đơn cho gia đình", "Thay thế nguyên liệu"));
    }

    private Reply familyReply() {
        int people = members > 0 ? members : 3;
        StringBuilder sb = new StringBuilder("👨‍👩‍👧 Thực đơn gợi ý cho gia đình ").append(people).append(" người:\n\n");
        sb.append("• Sáng: cháo, bún hoặc bánh mì trứng – nhanh gọn, nhẹ bụng.\n")
                .append("• Trưa: cơm + 1 món mặn + 1 món canh + rau.\n")
                .append("• Tối: món hấp/luộc hoặc canh thanh đạm, dễ tiêu.\n");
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
                    picked.add(d[1] + " – tận dụng " + ing);
                    break;
                }
            }
            if (picked.size() >= max) break;
        }
        if (picked.isEmpty()) {
            picked.add("Xào chung các nguyên liệu với tỏi (15 phút) – nhanh gọn, ít hao.");
            picked.add("Nấu canh nguyên liệu cùng chút thịt hoặc trứng (20 phút) – thanh mát, dễ ăn.");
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
