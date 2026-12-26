package vn.smartcook.recipe;

import java.text.Normalizer;
import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import vn.smartcook.common.GeminiVisionService.GeneratedRecipe;
import vn.smartcook.common.GeminiVisionService.GeneratedRecipeIngredient;

/**
 * Bộ kiểm tra độc lập chất lượng công thức AI tại backend trước khi trả về client hoặc lưu cá nhân.
 * Tuyệt đối không tin tưởng mù quáng dữ liệu do LLM sinh ra:
 * - Xác thực đúng món ăn người dùng yêu cầu (chống nhầm món tương tự như bánh tai yến <-> bánh bò/bánh tiêu).
 * - Xác thực nguyên liệu đầy đủ, định lượng > 0, đơn vị hợp lệ tiếng Việt, không chứa mục rỗng/giả.
 * - Đối chiếu chéo 2 chiều: mọi nguyên liệu liệt kê phải được dùng trong các bước,
 *   và nguyên liệu thiết yếu nhắc trong bước (nước ấm, dầu ăn chiên, nước cốt dừa, nước mắm, bột...) không bị thiếu.
 * - Loại bỏ các bước mơ hồ ("nấu cho chín", "chế biến tùy ý"), kiểm tra thời gian/khẩu phần & dị ứng.
 */
public final class AiRecipeValidator {

    public record ValidationResult(
            boolean valid,
            boolean dishMatched,
            List<String> errors,
            List<String> warnings
    ) {
        public String summaryText() {
            if (errors.isEmpty() && warnings.isEmpty()) {
                return "Đã qua kiểm tra định lượng & tính nhất quán SmartCook.";
            }
            if (!errors.isEmpty()) {
                return String.join("; ", errors);
            }
            return String.join("; ", warnings);
        }
    }

    private static final Set<String> SUPPORTED_UNITS = Set.of(
            "g", "gr", "gram", "kg", "ml", "l", "lit",
            "qua", "trai", "cu", "nhanh", "lat", "tep", "cay", "bo", "la",
            "goi", "hop", "bia", "con", "khuc", "mieng", "chen", "bat", "to",
            "muong canh", "muong ca phe", "thia canh", "thia ca phe", "muong", "thia",
            "o", "cai", "chiec", "vien", "nhum", "it", "phan", "nam", "giot", "coc", "ly", "hu", "lon"
    );

    private static final Set<String> BANNED_PLACEHOLDER_INGREDIENTS = Set.of(
            "gia vi", "gia vi co ban", "nguyen lieu", "nguyen lieu chinh", "nguyen lieu phu",
            "phu gia", "do an", "mon an kem", "tat ca", "khac", "tuy chon"
    );

    private static final List<String> VAGUE_STEP_PHRASES = List.of(
            "nau cho chin", "lam cho chin", "che bien mon an", "nau nhu binh thuong",
            "lam theo huong dan", "tuy thich che bien"
    );

    private static final Set<String> STOP_TOKENS = Set.of(
            "mon", "cach", "lam", "nau", "chuan", "vi", "viet", "nam", "truyen", "thong",
            "nha", "thom", "ngon", "gion", "beo", "cho", "gia", "dinh", "va", "voi", "cung",
            "nhanh", "de", "thom ngon", "hap dan", "tai", "tuoi", "sach", "vua", "du", "nho",
            "thai", "lat", "bam", "nhuyen", "xay", "lat mong", "cat khuc", "nguyen", "chat"
    );

    private static final Map<String, List<String>> DISH_CONFUSION_BLACKLIST = Map.of(
            "banh tai yen", List.of("banh bo", "banh tieu", "banh ran", "banh cam", "banh chuoi", "banh xeo"),
            "banh bo", List.of("banh tai yen", "banh tieu", "banh gio"),
            "banh xeo", List.of("banh khot", "banh cuon"),
            "banh khot", List.of("banh xeo", "banh can"),
            "pho", List.of("hu tieu", "mi quang"),
            "ca kho", List.of("ca chien", "ca ran"),
            "bun cha", List.of("bun rieu", "bun bo hue")
    );

    private static final Map<String, List<String>> ESSENTIAL_STEP_INGREDIENTS = Map.ofEntries(
            Map.entry("nuoc am", List.of("nuoc am", "nuoc loc", "nuoc")),
            Map.entry("nuoc soi", List.of("nuoc soi", "nuoc loc", "nuoc")),
            Map.entry("nuoc cot dua", List.of("nuoc cot dua", "cot dua")),
            Map.entry("dau an", List.of("dau an", "dau thuc vat", "dau phong", "dau oliu", "dau me", "mo heo", "bo")),
            Map.entry("chien ngap", List.of("dau an", "dau thuc vat", "dau ran", "mo heo")),
            Map.entry("chao dau", List.of("dau an", "dau thuc vat", "dau ran", "mo heo")),
            Map.entry("nuoc mam", List.of("nuoc mam")),
            Map.entry("bot gao", List.of("bot gao")),
            Map.entry("bot nang", List.of("bot nang")),
            Map.entry("bot mi", List.of("bot mi")),
            Map.entry("duong", List.of("duong")),
            Map.entry("muoi", List.of("muoi", "hat nem", "gia vi"))
    );

    private static final Pattern NUMBER_ONLY = Pattern.compile("^[0-9.,\\s]+$");

    private AiRecipeValidator() { }

    public static ValidationResult validate(
            GeneratedRecipe recipe,
            String requestedQuery,
            String requiredIngredient,
            List<String> excludedIngredients
    ) {
        List<String> errors = new ArrayList<>();
        List<String> warnings = new ArrayList<>();

        if (recipe == null) {
            return new ValidationResult(false, false, List.of("Công thức rỗng."), List.of());
        }

        String name = safeTrim(recipe.name());
        if (name.length() < 2 || name.length() > 160) {
            errors.add("Tên món ăn không hợp lệ.");
        }

        if (recipe.servings() < 1 || recipe.servings() > 20) {
            errors.add("Khẩu phần phải nằm trong khoảng 1–20 người.");
        }
        int prep = Math.max(0, recipe.prepMinutes());
        int cook = recipe.cookMinutes();
        if (cook <= 0 || cook > 480 || (prep + cook) <= 0) {
            errors.add("Thời gian chế biến không hợp lệ.");
        }

        // 1. Kiểm tra khớp món ăn yêu cầu (chống đánh tráo món)
        boolean dishMatched = checkDishAlignment(requestedQuery, name, recipe.description(), recipe.regionVariantsNote(), errors);

        // 2. Kiểm tra danh sách nguyên liệu & định lượng
        List<GeneratedRecipeIngredient> ings = recipe.ingredients() != null ? recipe.ingredients() : List.of();
        if (ings.size() < 2 || ings.size() > 30) {
            errors.add("Danh sách nguyên liệu phải có từ 2 đến 30 mục rõ ràng.");
        }

        String normAllSteps = normalizeText(joinStepsText(recipe));

        Set<String> normIngredientPool = new LinkedHashSet<>();
        for (int i = 0; i < ings.size(); i++) {
            GeneratedRecipeIngredient ing = ings.get(i);
            String iName = safeTrim(ing.name());
            String normIName = normalizeText(iName);
            String normUnit = normalizeText(ing.unit());
            if (iName.length() < 2 || BANNED_PLACEHOLDER_INGREDIENTS.contains(normIName)) {
                errors.add("Nguyên liệu thứ " + (i + 1) + " bị mơ hồ hoặc thiếu tên cụ thể (\"" + iName + "\").");
                continue;
            }
            if (Double.isNaN(ing.amount()) || Double.isInfinite(ing.amount()) || ing.amount() <= 0 || ing.amount() > 20000) {
                errors.add("Định lượng cho nguyên liệu \"" + iName + "\" phải lớn hơn 0.");
            }
            if (normUnit.isEmpty() || NUMBER_ONLY.matcher(normUnit).matches() || !isRecognizedUnit(normUnit)) {
                errors.add("Đơn vị đo của \"" + iName + "\" không hợp lệ hoặc không rõ ràng (\"" + ing.unit() + "\").");
            }
            normIngredientPool.add(normIName);

            // Kiểm tra từng nguyên liệu phải xuất hiện trong các bước chế biến (trừ đồ ăn kèm/trang trí)
            String role = normalizeText(ing.role());
            boolean optionalGarnish = role.contains("trang tri") || role.contains("an kem") || normIName.contains("trang tri");
            if (!optionalGarnish && !normAllSteps.isEmpty() && !ingredientMentionedInSteps(normIName, normAllSteps)) {
                errors.add("Nguyên liệu \"" + iName + "\" có trong danh sách nhưng không xuất hiện ở bất kỳ bước chế biến nào.");
            }
        }

        // Kiểm tra bộ lọc nguyên liệu bắt buộc nếu người dùng yêu cầu
        if (requiredIngredient != null && !requiredIngredient.isBlank()) {
            String reqNorm = normalizeText(requiredIngredient);
            boolean hasReq = normIngredientPool.stream().anyMatch(n -> n.contains(reqNorm) || reqNorm.contains(n))
                    || normalizeText(name).contains(reqNorm);
            if (!hasReq) {
                errors.add("Công thức chưa bao gồm nguyên liệu bắt buộc \"" + requiredIngredient.trim() + "\".");
            }
        }

        // 3. Kiểm tra bước nấu & phát hiện nguyên liệu thiết yếu bị sót khỏi danh sách
        List<String> steps = recipe.steps() != null ? recipe.steps() : List.of();
        if (steps.size() < 2) {
            errors.add("Các bước chế biến phải có ít nhất 2 bước cụ thể.");
        } else {
            for (int i = 0; i < steps.size(); i++) {
                String st = safeTrim(steps.get(i));
                String normSt = normalizeText(st);
                if (normSt.length() < 12 || isVagueStep(normSt)) {
                    errors.add("Bước " + (i + 1) + " quá chung chung, thiếu hướng dẫn hành động/dấu hiệu nhận biết.");
                }
            }
        }

        for (Map.Entry<String, List<String>> entry : ESSENTIAL_STEP_INGREDIENTS.entrySet()) {
            String stepCue = entry.getKey();
            if (normAllSteps.contains(stepCue)) {
                // Nếu step nhắc tới "dầu ăn" hoặc "chiên ngập dầu" nhưng chỉ bảo "không dầu" thì bỏ qua
                if (("dau an".equals(stepCue) || "chien ngap".equals(stepCue))
                        && (normAllSteps.contains("noi chien khong dau") || normAllSteps.contains("khong dung dau"))) {
                    continue;
                }
                boolean found = false;
                for (String ingText : normIngredientPool) {
                    for (String expected : entry.getValue()) {
                        if (ingText.contains(expected)) {
                            found = true;
                            break;
                        }
                    }
                    if (found) break;
                }
                if (!found) {
                    if ("muoi".equals(stepCue) && !normAllSteps.contains("them muoi") && !normAllSteps.contains("nem muoi")) {
                        continue;
                    }
                    errors.add("Các bước chế biến có sử dụng \"" + humanCueLabel(stepCue)
                            + "\" nhưng chưa khai báo trong danh sách nguyên liệu.");
                }
            }
        }

        // 4. Kiểm tra dị ứng / thành phần cần loại trừ của gia đình
        if (excludedIngredients != null && !excludedIngredients.isEmpty()) {
            List<String> allTextTokens = new ArrayList<>();
            allTextTokens.add(name);
            allTextTokens.add(safeTrim(recipe.description()));
            for (GeneratedRecipeIngredient i : ings) {
                allTextTokens.add(safeTrim(i.name()));
            }
            allTextTokens.addAll(steps);
            String joinedNorm = normalizeText(String.join(" ", allTextTokens));
            for (String ex : excludedIngredients) {
                String cleanEx = normalizeText(ex);
                if (cleanEx.length() < 2) continue;
                if (containsWholeTerm(joinedNorm, cleanEx)) {
                    errors.add("Công thức chứa thành phần cần tránh/dị ứng: \"" + ex.trim() + "\".");
                }
            }
        }

        // 5. Cảnh báo minh bạch nếu thiếu một số thông tin phụ trợ
        if (recipe.tools() == null || recipe.tools().isEmpty()) {
            warnings.add("Chưa liệt kê đầy đủ dụng cụ nấu ăn.");
        }
        if (safeTrim(recipe.safetyNotes()).isEmpty()) {
            warnings.add("Luôn kiểm tra kỹ độ chín và nguồn nguyên liệu tươi sạch khi thực hành.");
        }
        if (recipe.nutritionEstimate() == null || recipe.nutritionEstimate().calories() <= 0) {
            warnings.add("Thông tin dinh dưỡng sẽ được hệ thống tính ước lượng từ bảng chuẩn SmartCook.");
        }

        return new ValidationResult(errors.isEmpty(), dishMatched, errors, warnings);
    }

    private static boolean checkDishAlignment(
            String requestedQuery,
            String name,
            String description,
            String variantNote,
            List<String> errors
    ) {
        String qNorm = normalizeText(requestedQuery);
        if (qNorm.isEmpty()) return true;
        String nNorm = normalizeText(name);
        String fullNorm = normalizeText(name + " " + safeTrim(description) + " " + safeTrim(variantNote));

        for (Map.Entry<String, List<String>> e : DISH_CONFUSION_BLACKLIST.entrySet()) {
            if (qNorm.contains(e.getKey()) && !nNorm.contains(e.getKey())) {
                for (String confused : e.getValue()) {
                    if (nNorm.contains(confused)) {
                        errors.add("Món \"" + name + "\" là món khác, không phải \"" + requestedQuery.trim() + "\".");
                        return false;
                    }
                }
            }
        }

        List<String> sigTokens = significantTokens(qNorm);
        if (sigTokens.isEmpty()) return true;

        int matched = 0;
        for (String tok : sigTokens) {
            if (fullNorm.contains(tok)) {
                matched++;
            }
        }
        if (sigTokens.size() >= 2 && matched < Math.max(2, (sigTokens.size() + 1) / 2)) {
            errors.add("Tên công thức \"" + name + "\" chưa khớp chính xác với món \"" + requestedQuery.trim() + "\".");
            return false;
        }
        if (sigTokens.size() == 1 && matched == 0) {
            errors.add("Tên công thức \"" + name + "\" không liên quan tới từ khóa \"" + requestedQuery.trim() + "\".");
            return false;
        }
        return true;
    }

    private static boolean ingredientMentionedInSteps(String normIngName, String normAllSteps) {
        if (normAllSteps.contains(normIngName)) return true;

        // Xử lý từ đồng nghĩa phổ biến Việt Nam (Cần ô / Tần ô / Cải cúc, Đậu hũ / Đậu phụ, Trứng gà / Trứng...)
        String simplified = normIngName
                .replaceAll("\\([^)]*\\)", " ")
                .replaceAll("\\s+", " ")
                .trim();
        if (simplified.length() >= 2 && normAllSteps.contains(simplified)) return true;

        List<String> synonyms = switch (simplified) {
            case "can o", "tan o", "cai cuc" -> List.of("can o", "tan o", "cai cuc");
            case "dau hu", "dau phu" -> List.of("dau hu", "dau phu");
            case "thit heo", "thit lon" -> List.of("thit heo", "thit lon", "thit");
            case "ngo ri", "rau mui" -> List.of("ngo ri", "rau mui", "ngo");
            default -> List.of();
        };
        for (String syn : synonyms) {
            if (normAllSteps.contains(syn)) return true;
        }

        List<String> tokens = new ArrayList<>();
        for (String t : simplified.split(" ")) {
            if (t.length() >= 2 && !STOP_TOKENS.contains(t)) {
                tokens.add(t);
            }
        }
        if (tokens.isEmpty()) return true;

        // Với nguyên liệu ghép 2+ từ (ví dụ "Thịt ba chỉ", "Nước cốt dừa", "Bột gạo tẻ", "Đường cát trắng")
        // kiểm tra cụm 2 từ đầu hoặc đa số token cốt lõi xuất hiện trong bước
        if (tokens.size() >= 2) {
            String firstTwo = tokens.get(0) + " " + tokens.get(1);
            if (normAllSteps.contains(firstTwo)) return true;
        }

        // Trường hợp gia vị đóng gói / thảo mộc (Hành lá -> hành, Đường cát -> đường, Dầu ăn -> dầu, Nước mắm -> mắm)
        for (String tok : tokens) {
            if (Set.of("hanh", "toi", "gung", "sa", "ot", "tieu", "muoi", "duong", "dau", "trung", "bot", "sua", "mam").contains(tok)
                    && containsWholeTerm(normAllSteps, tok)) {
                return true;
            }
        }

        int hits = 0;
        for (String tok : tokens) {
            if (containsWholeTerm(normAllSteps, tok)) hits++;
        }
        return hits >= Math.max(1, tokens.size() - 1) && (tokens.size() == 1 ? hits == 1 : hits >= 1);
    }

    private static boolean isVagueStep(String normStep) {
        for (String vague : VAGUE_STEP_PHRASES) {
            if (normStep.equals(vague) || (normStep.contains(vague) && normStep.length() < 36)) {
                return true;
            }
        }
        return false;
    }

    private static boolean isRecognizedUnit(String normUnit) {
        if (SUPPORTED_UNITS.contains(normUnit)) return true;
        for (String u : SUPPORTED_UNITS) {
            if (normUnit.equals(u + "s") || (u.length() >= 3 && normUnit.startsWith(u))) {
                return true;
            }
        }
        return false;
    }

    private static List<String> significantTokens(String normQuery) {
        List<String> out = new ArrayList<>();
        for (String raw : normQuery.split("[\\s,.;:/()\\-]+")) {
            if (raw.length() >= 2 && !STOP_TOKENS.contains(raw)) {
                out.add(raw);
            }
        }
        return out;
    }

    private static String joinStepsText(GeneratedRecipe recipe) {
        StringBuilder sb = new StringBuilder();
        if (recipe.steps() != null) {
            for (String s : recipe.steps()) {
                if (s != null) sb.append(s).append(' ');
            }
        }
        if (recipe.detailedSteps() != null) {
            for (var ds : recipe.detailedSteps()) {
                if (ds != null) {
                    sb.append(safeTrim(ds.action())).append(' ')
                            .append(safeTrim(ds.instruction())).append(' ')
                            .append(safeTrim(ds.doneCue())).append(' ');
                    if (ds.ingredientsUsed() != null) {
                        for (String u : ds.ingredientsUsed()) {
                            sb.append(safeTrim(u)).append(' ');
                        }
                    }
                }
            }
        }
        return sb.toString();
    }

    private static String humanCueLabel(String cue) {
        return switch (cue) {
            case "nuoc am" -> "nước ấm";
            case "nuoc soi" -> "nước sôi";
            case "nuoc cot dua" -> "nước cốt dừa";
            case "dau an", "chien ngap", "chao dau" -> "dầu ăn";
            case "nuoc mam" -> "nước mắm";
            case "bot gao" -> "bột gạo";
            case "bot nang" -> "bột năng";
            case "bot mi" -> "bột mì";
            case "duong" -> "đường";
            case "muoi" -> "muối";
            default -> cue;
        };
    }

    private static boolean containsWholeTerm(String haystack, String term) {
        if (haystack.isEmpty() || term.isEmpty()) return false;
        Matcher m = Pattern.compile("(^|[^a-z0-9])" + Pattern.quote(term) + "($|[^a-z0-9])").matcher(haystack);
        return m.find();
    }

    public static String normalizeText(String raw) {
        if (raw == null) return "";
        String decomposed = Normalizer.normalize(raw.toLowerCase(Locale.ROOT), Normalizer.Form.NFD);
        String noAccent = decomposed.replaceAll("\\p{InCombiningDiacriticalMarks}+", "")
                .replace('đ', 'd')
                .replace('Đ', 'd');
        return noAccent.replaceAll("[^a-z0-9\\s]", " ").replaceAll("\\s+", " ").trim();
    }

    private static String safeTrim(String s) {
        return s == null ? "" : s.trim();
    }
}
