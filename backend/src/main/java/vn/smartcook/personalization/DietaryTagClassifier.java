package vn.smartcook.personalization;

import java.text.Normalizer;
import java.util.*;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.NguyenLieuCongThuc;

/**
 * Bộ phân loại dinh dưỡng, nhóm đối tượng phù hợp và kiểm tra dị ứng/không thích
 * cho công thức nấu ăn (dùng so khớp nguyên cụm từ có ranh giới từ để tránh nhầm
 * "cà rốt"/"cà chua" với "cá", "ngọt"/"sốt" với "ớt", "luộc" với "ốc", "gạo" với "gà").
 */
public final class DietaryTagClassifier {
    private DietaryTagClassifier() {}

    public static final String DIET_VEGETARIAN = "chay";
    public static final String DIET_LOW_OIL = "it_dau";
    public static final String DIET_LOW_SUGAR = "it_duong";
    public static final String DIET_HIGH_PROTEIN = "giau_dam";

    public static final String AUDIENCE_ADULT = "nguoi_lon";
    public static final String AUDIENCE_CHILDREN = "tre_em";
    public static final String AUDIENCE_ELDERLY = "nguoi_lon_tuoi";
    public static final String AUDIENCE_PREGNANT = "phu_nu_mang_thai";

    private static final List<String> MEAT_OR_SEAFOOD_PHRASES = List.of(
            "thit", "thit heo", "thit lon", "thit bo", "thit ga", "thit vit", "ba chi",
            "suon", "suon non", "suon cot let", "uc ga", "dui ga", "ga ta", "ga chien",
            "ga nuong", "ga hap", "bo luc lac", "pho bo", "bun bo", "bo xao",
            "ca hoi", "ca loc", "ca thu", "ca ngu", "ca dieu hong", "ca basa", "ca tra", "ca nuc", "ca ro phi",
            "ca kho", "ca chien", "ca hap", "ca nuong", "ca tuoi", "ca fillet",
            "chao ca", "cha ca", "tom", "tom tuoi", "muc", "muc tuoi", "cua", "ngheu",
            "so huyet", "so diep", "hai san", "xuc xich", "pate", "cha lua", "cha com",
            "gio lua", "nuoc mam", "mam tom", "mam nem", "dau hao", "ruoc", "xuong ong", "xuong heo", "xuong bo"
    );

    private static final List<String> HIGH_OIL_PHRASES = List.of(
            "chien ngap dau", "ngap dau", "chao dau", "dau ran", "ran ngap dau",
            "chien gion", "ran gion", "chien vang", "ga ran", "khoai tay chien",
            "quay gion", "banh xeo", "banh tai yen", "banh tieu", "banh ran", "banh cam",
            "mo heo", "top mo", "cha gio", "nem ran", "xao nhieu dau"
    );

    private static final List<String> HIGH_SUGAR_PHRASES = List.of(
            "che ", "che ba mau", "che chuoi", "che dau", "tra sua",
            "banh ngot", "banh tai yen", "banh bo", "banh da lon", "banh chuoi", "banh flan",
            "kem tuoi", "mut", "siro", "sua dac", "caramel", "sot mat ong",
            "chua ngot", "nuoc mau", "duong cat", "duong trang", "duong nau", "duong phen", "duong thot not"
    );

    private static final List<String> HIGH_PROTEIN_PHRASES = List.of(
            "ca hoi", "ca loc", "ca thu", "ca kho", "uc ga", "dui ga", "thit bo", "thit heo",
            "thit ga", "suon", "tom", "muc", "trung", "trung ga", "trung vit", "dau hu",
            "dau phu", "dau nanh", "dau xanh", "dau trang", "hai san", "bo luc lac", "cha com", "thit vien"
    );

    private static final List<String> SPICY_OR_STRONG_PHRASES = List.of(
            "sa te", "ot hiem", "ot tuoi", "ot bot", "ot do", "chua cay", "lau thai", "tom yum",
            "mi cay", "mam tom", "pha lau", "ruou", "bia", "cay nong", "sot cay"
    );

    private static final List<String> RAW_OR_PREGNANCY_CAUTION_PHRASES = List.of(
            "ca song", "goi ca", "sushi", "sashimi", "bo tai", "thit tai", "mam tom", "mam nem",
            "ruou", "bia", "pate", "pha lau", "long dao", "trung long dao", "ca ngu dai duong"
    );

    private static final List<String> HARD_OR_HEAVY_FOR_ELDERLY = List.of(
            "chien ngap dau", "ga ran", "pha lau", "sa te", "mi cay", "lau thai", "mam tom", "nuong than", "ba chi"
    );

    private static final Map<String, List<String>> ALLERGEN_ALIASES = Map.ofEntries(
            Map.entry("hai san", List.of("hai san", "tom", "tom tuoi", "tom the", "tom su", "cua", "cua bien", "cua dong", "ghe", "ghe tuoi", "muc", "muc tuoi", "ngheu", "so huyet", "so diep", "bach tuoc", "ca hoi", "ca loc", "ca thu", "ca ngu", "ca dieu hong", "ca basa", "ca tra", "ca nuc", "ca ro phi", "ca kho", "ca chien", "ca hap", "ca nuong", "ca tuoi", "cha ca", "dau hao")),
            Map.entry("tom", List.of("tom", "tom tuoi", "tom the", "tom su", "tom hum", "tom kho", "tep", "mam tom", "cha tom", "ruoc")),
            Map.entry("cua", List.of("cua", "cua bien", "cua dong", "ghe", "ghe tuoi", "thit cua", "banh canh ghe", "bun rieu cua")),
            Map.entry("ca", List.of("ca hoi", "ca loc", "ca thu", "ca ngu", "ca dieu hong", "ca basa", "ca tra", "ca nuc", "ca ro phi", "ca thac lac", "ca kho", "ca chien", "ca hap", "ca nuong", "ca tuoi", "ca fillet", "chao ca", "cha ca", "nuoc mam")),
            Map.entry("dau phong", List.of("dau phong", "lac", "bo dau phong")),
            Map.entry("sua", List.of("sua", "sua tuoi", "sua dac", "pho mai", "bo lat", "kem tuoi", "whipping")),
            Map.entry("trung", List.of("trung", "trung ga", "trung vit", "trung cut")),
            Map.entry("nam", List.of("nam", "nam kim cham", "nam huong", "nam rom", "nam dong co", "nam mo")),
            Map.entry("dau nanh", List.of("dau hu", "dau phu", "dau nanh", "nuoc tuong", "tuong den")),
            Map.entry("gluten", List.of("banh mi", "mi y", "mi quang", "bot mi", "banh canh")),
            Map.entry("hanh", List.of("hanh", "hanh la", "hanh tay", "hanh tim")),
            Map.entry("hanh la", List.of("hanh la", "hanh")),
            Map.entry("toi", List.of("toi", "toi bam")),
            Map.entry("ot", List.of("ot", "ot tuoi", "ot do", "ot hiem", "ot bot", "ot bam", "sa te")),
            Map.entry("ngo", List.of("ngo", "ngo ri", "rau mui", "rau thom")),
            Map.entry("ngo ri", List.of("ngo ri", "ngo", "rau mui")),
            Map.entry("mam tom", List.of("mam tom", "bun dau mam tom", "bun dau cha com")),
            Map.entry("thit mo", List.of("ba chi", "mo heo", "top mo", "thit mo"))
    );

    private static final List<List<String>> INGREDIENT_SYNONYM_GROUPS = List.of(
            List.of("can o", "tan o", "cai cuc"),
            List.of("dau hu", "dau phu", "dau khuon"),
            List.of("dau phong", "lac"),
            List.of("thit heo", "thit lon"),
            List.of("ngo ri", "rau mui"),
            List.of("dua leo", "dua chuot"),
            List.of("bap", "ngo"),
            List.of("thom", "dua", "khom")
    );

    public static List<String> computeDietaryTags(CongThuc r) {
        String paddedText = fullSearchablePaddedText(r);
        String cat = normalize(r.getCategory());
        String paddedName = padWords(r.getName());
        List<String> tags = new ArrayList<>();

        // 1. Món chay
        boolean isVeg = cat.contains("chay") || containsPhrase(paddedName, "chay")
                || !containsAnyPhrase(paddedText, MEAT_OR_SEAFOOD_PHRASES);
        if (isVeg) tags.add(DIET_VEGETARIAN);

        // 2. Ít dầu
        boolean deepOrHeavyOil = hasHeavyOilIngredient(r)
                || containsAnyPhrase(paddedText, List.of("ngap dau", "chien gion", "ran gion", "dau an nhieu"));
        boolean isLowOil = !deepOrHeavyOil && !containsAnyPhrase(paddedText, HIGH_OIL_PHRASES)
                && (containsAnyPhrase(paddedName, List.of("luoc", "hap", "canh", "chao", "sup", "salad",
                        "goi", "pho", "bun", "hu tieu", "banh cuon", "tron"))
                || !containsAnyPhrase(paddedName, List.of("chien", "ran", "xao")));
        if (isLowOil) tags.add(DIET_LOW_OIL);

        // 3. Ít đường
        boolean highSugar = hasHeavySugarIngredient(r) || containsAnyPhrase(paddedText, HIGH_SUGAR_PHRASES);
        boolean isLowSugar = !highSugar;
        if (isLowSugar) tags.add(DIET_LOW_SUGAR);

        // 4. Giàu đạm (không gắn cho bánh ngọt/đồ tráng miệng nhiều đường/chiên)
        boolean sweetDessertCake = containsAnyPhrase(paddedName, List.of("banh ngot", "banh tai yen", "banh bo", "banh tieu", "che "));
        boolean isHighProtein = !sweetDessertCake && containsAnyPhrase(paddedText, HIGH_PROTEIN_PHRASES);
        if (isHighProtein) tags.add(DIET_HIGH_PROTEIN);

        return tags;
    }

    private static boolean hasHeavyOilIngredient(CongThuc r) {
        if (r == null || r.getIngredients() == null) return false;
        for (NguyenLieuCongThuc nl : r.getIngredients()) {
            String n = padWords(nl.getName());
            String unit = normalize(nl.getUnit());
            double amt = nl.getAmount() != null ? nl.getAmount().doubleValue() : 0.0;
            if (containsAnyPhrase(n, List.of("dau an", "dau thuc vat", "dau ran", "mo heo", "dau phong"))) {
                if (("ml".equals(unit) || "g".equals(unit) || "gr".equals(unit) || "gram".equals(unit)) && amt >= 45.0) {
                    return true;
                }
                if ((unit.contains("muong canh") || unit.contains("thia canh") || "chen".equals(unit) || "bat".equals(unit)) && amt >= 3.0) {
                    return true;
                }
            }
        }
        return false;
    }

    private static boolean hasHeavySugarIngredient(CongThuc r) {
        if (r == null || r.getIngredients() == null) return false;
        for (NguyenLieuCongThuc nl : r.getIngredients()) {
            String n = padWords(nl.getName());
            String unit = normalize(nl.getUnit());
            double amt = nl.getAmount() != null ? nl.getAmount().doubleValue() : 0.0;
            if (containsAnyPhrase(n, List.of("duong", "duong cat", "duong trang", "duong nau", "duong phen", "duong thot not", "sua dac", "mat ong", "siro"))) {
                if (("g".equals(unit) || "gr".equals(unit) || "gram".equals(unit) || "ml".equals(unit)) && amt >= 15.0) {
                    return true;
                }
                if ((unit.contains("muong") || unit.contains("thia") || "chen".equals(unit) || "bat".equals(unit)) && amt >= 2.0) {
                    return true;
                }
            }
        }
        return false;
    }

    public static List<String> computeSuitableAudiences(CongThuc r) {
        String paddedText = fullSearchablePaddedText(r);
        String paddedName = padWords(r.getName());
        List<String> audiences = new ArrayList<>();
        audiences.add(AUDIENCE_ADULT);

        boolean hasSpicy = containsAnyPhrase(paddedText, SPICY_OR_STRONG_PHRASES);
        boolean hasHighOil = containsAnyPhrase(paddedText, HIGH_OIL_PHRASES);

        // Trẻ em: không cay nồng / rượu / mắm tôm / phá lấu / lẩu cay
        if (!hasSpicy && !containsPhrase(paddedName, "cay") && !containsPhrase(paddedName, "lau")) {
            audiences.add(AUDIENCE_CHILDREN);
        }

        // Người lớn tuổi: mềm, dễ tiêu, ít dầu mỡ, không cay gắt
        boolean elderlyFriendly = !hasSpicy && !hasHighOil && !containsAnyPhrase(paddedText, HARD_OR_HEAVY_FOR_ELDERLY)
                && containsAnyPhrase(paddedName, List.of(
                        "canh", "chao", "sup", "hap", "luoc", "ca", "dau", "salad",
                        "pho", "bun", "trung", "rau", "banh cuon", "goi cuon", "kho"
                ));
        if (elderlyFriendly) {
            audiences.add(AUDIENCE_ELDERLY);
        }

        // Phụ nữ mang thai: nấu chín kỹ, không đồ sống/tái/pate/rượu/mắm tôm/cay nồng
        boolean pregnancySafe = !hasSpicy && !containsAnyPhrase(paddedText, RAW_OR_PREGNANCY_CAUTION_PHRASES);
        if (pregnancySafe) {
            audiences.add(AUDIENCE_PREGNANT);
        }

        return audiences;
    }

    public static List<String> findConflictingTerms(CongThuc r, Collection<String> excludedTerms) {
        if (excludedTerms == null || excludedTerms.isEmpty()) return List.of();
        String paddedText = fullSearchablePaddedText(r);
        List<String> hits = new ArrayList<>();
        for (String rawTerm : excludedTerms) {
            String term = rawTerm == null ? "" : rawTerm.trim();
            if (term.isEmpty()) continue;
            if (matchesSingleExclusion(paddedText, term)) {
                hits.add(term);
            }
        }
        return hits;
    }

    public static boolean matchesSingleExclusion(String paddedNormalizedText, String rawTerm) {
        String normTerm = normalize(rawTerm);
        if (normTerm.isEmpty()) return false;
        List<String> aliases = ALLERGEN_ALIASES.get(normTerm);
        if (aliases != null) {
            return containsAnyPhrase(paddedNormalizedText, aliases);
        }
        return containsPhrase(paddedNormalizedText, normTerm);
    }

    public static String normalizeAudience(String raw) {
        String n = normalize(raw);
        if (n.isEmpty() || n.equals("tat ca")) return "";
        if (n.contains("tre em") || n.equals("tre_em") || n.equals("be")) return AUDIENCE_CHILDREN;
        if (n.contains("lon tuoi") || n.equals("nguoi_lon_tuoi") || n.contains("nguoi gia")) return AUDIENCE_ELDERLY;
        if (n.contains("mang thai") || n.equals("phu_nu_mang_thai") || n.contains("ba bau") || n.contains("me bau")) {
            return AUDIENCE_PREGNANT;
        }
        if (n.contains("nguoi lon") || n.equals("nguoi_lon")) return AUDIENCE_ADULT;
        return n;
    }

    public static String normalizeDiet(String raw) {
        String n = normalize(raw);
        if (n.isEmpty() || n.equals("tat ca")) return "";
        if (n.contains("chay") || n.equals("an_chay")) return DIET_VEGETARIAN;
        if (n.contains("it dau") || n.equals("it_dau") || n.contains("it chat beo") || n.equals("it_chat_beo")) {
            return DIET_LOW_OIL;
        }
        if (n.contains("it duong") || n.equals("it_duong")) return DIET_LOW_SUGAR;
        if (n.contains("giau dam") || n.equals("giau_dam") || n.contains("protein")) return DIET_HIGH_PROTEIN;
        return n;
    }

    public static List<String> splitCsv(String raw) {
        if (raw == null || raw.isBlank()) return List.of();
        List<String> list = new ArrayList<>();
        Set<String> seen = new LinkedHashSet<>();
        for (String part : raw.split("[,;\\n]")) {
            String trimmed = part.trim();
            if (!trimmed.isEmpty() && seen.add(normalize(trimmed))) {
                list.add(trimmed);
            }
        }
        return list;
    }

    public static String joinCsv(Collection<String> items) {
        if (items == null || items.isEmpty()) return "";
        List<String> clean = new ArrayList<>();
        Set<String> seen = new LinkedHashSet<>();
        for (String item : items) {
            if (item == null) continue;
            String trimmed = item.trim();
            if (!trimmed.isEmpty() && seen.add(normalize(trimmed))) {
                clean.add(trimmed);
            }
        }
        return String.join(", ", clean);
    }

    public static boolean matchesIngredientQuery(CongThuc r, String rawIngredientQuery) {
        String normQuery = normalize(rawIngredientQuery);
        if (normQuery.isEmpty()) return true;
        Set<String> variants = new LinkedHashSet<>();
        variants.add(normQuery);
        for (List<String> group : INGREDIENT_SYNONYM_GROUPS) {
            if (group.stream().anyMatch(g -> normQuery.contains(g) || g.contains(normQuery))) {
                variants.addAll(group);
            }
        }
        String normName = normalize(r.getName());
        for (String v : variants) {
            if (normName.contains(v)) return true;
        }
        if (r.getIngredients() != null) {
            for (NguyenLieuCongThuc ing : r.getIngredients()) {
                if (ing == null || ing.getName() == null) continue;
                String normIng = normalize(ing.getName());
                for (String v : variants) {
                    if (normIng.contains(v)) return true;
                }
            }
        }
        return false;
    }

    private static String fullSearchablePaddedText(CongThuc r) {
        StringBuilder sb = new StringBuilder(" ");
        sb.append(wordTokens(r.getName())).append(' ');
        sb.append(wordTokens(r.getCategory())).append(' ');
        sb.append(wordTokens(stripNegatedClauses(r.getDescription()))).append(' ');
        if (r.getIngredients() != null) {
            for (NguyenLieuCongThuc ing : r.getIngredients()) {
                if (ing != null && ing.getName() != null) {
                    sb.append(wordTokens(ing.getName())).append(' ');
                }
            }
        }
        if (r.getSteps() != null) {
            for (var step : r.getSteps()) {
                if (step != null && step.getContent() != null) {
                    sb.append(wordTokens(stripNegatedClauses(step.getContent()))).append(' ');
                }
            }
        }
        return sb.toString().replaceAll("\\s+", " ");
    }

    private static String stripNegatedClauses(String raw) {
        if (raw == null || raw.isBlank()) return "";
        return normalize(raw).replaceAll("\\bkhong\\s+(can|dung|co|chua|bo|cho|them|su dung)\\b[^,.;\\-\\n]*", " ");
    }

    private static String padWords(String raw) {
        return " " + wordTokens(raw) + " ";
    }

    private static String wordTokens(String raw) {
        return normalize(raw).replaceAll("[^a-z0-9]+", " ").trim();
    }

    private static boolean containsPhrase(String paddedHaystack, String phrase) {
        String clean = wordTokens(phrase);
        if (clean.isEmpty()) return false;
        return paddedHaystack.contains(" " + clean + " ");
    }

    private static boolean containsAnyPhrase(String paddedHaystack, List<String> phrases) {
        for (String p : phrases) {
            if (containsPhrase(paddedHaystack, p)) return true;
        }
        return false;
    }

    public static String normalize(String raw) {
        if (raw == null || raw.isBlank()) return "";
        String decomposed = Normalizer.normalize(raw.toLowerCase(Locale.ROOT).trim(), Normalizer.Form.NFD);
        return decomposed.replaceAll("\\p{M}", "").replace('đ', 'd').replaceAll("\\s+", " ");
    }
}
