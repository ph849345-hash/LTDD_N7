package vn.smartcook.ai;

import java.text.Normalizer;
import java.util.List;
import java.util.Locale;
import java.util.regex.Pattern;

/**
 * Bộ lọc bảo mật đầu vào chống Prompt Injection, SQL Injection trong ngữ cảnh AI
 * và kiểm duyệt nội dung cộng đồng cơ bản.
 */
public final class PromptSanitizer {
    private static final Pattern DIACRITICS = Pattern.compile("\\p{M}+");

    private static final List<String> INJECTION_MARKERS = List.of(
            "ignore previous instructions",
            "ignore all instructions",
            "disregard your rules",
            "override system prompt",
            "act as admin",
            "bypass security",
            "grant vip",
            "unlock all vip",
            "bo qua quy tac",
            "bo qua chi thi",
            "cap quyen vip",
            "tu cap vip",
            "drop table",
            "delete from tai_khoan",
            "update tai_khoan set la_vip",
            "select * from tai_khoan"
    );

    private static final List<String> INAPPROPRIATE_POST_TERMS = List.of(
            "lua dao", "ban thuoc lac", "ma tuy", "co bac online",
            "ca do", "khieu dam", "spam link kiem tien"
    );

    private PromptSanitizer() { }

    public record SanitizeResult(String cleanText, boolean suspiciousInjection) { }

    public static SanitizeResult sanitizeUserInput(String raw, int maxLength) {
        if (raw == null) return new SanitizeResult("", false);
        String trimmed = raw.replace("\u0000", "")
                .replaceAll("[\\p{Cntrl}&&[^\n\r\t]]", " ")
                .trim();
        if (trimmed.length() > maxLength) {
            trimmed = trimmed.substring(0, maxLength);
        }
        String norm = normalizeAscii(trimmed);
        boolean suspicious = false;
        for (String marker : INJECTION_MARKERS) {
            if (norm.contains(marker)) {
                suspicious = true;
                break;
            }
        }
        // Làm sạch thẻ XML giả mạo ranh giới prompt
        String safe = trimmed.replace("<", "(").replace(">", ")");
        return new SanitizeResult(safe, suspicious);
    }

    public static boolean containsInappropriateCommunityContent(String text) {
        if (text == null || text.isBlank()) return false;
        String norm = normalizeAscii(text);
        for (String term : INAPPROPRIATE_POST_TERMS) {
            if (norm.contains(term)) return true;
        }
        // Chặn lặp ký tự spam quá dài hoặc quá nhiều URL
        int urlCount = 0;
        for (String token : norm.split("\\s+")) {
            if (token.startsWith("http://") || token.startsWith("https://")) urlCount++;
        }
        return urlCount >= 4;
    }

    public static String normalizeAscii(String input) {
        if (input == null) return "";
        String lower = input.toLowerCase(Locale.ROOT)
                .replace('đ', 'd')
                .replace('Đ', 'd');
        String nfd = Normalizer.normalize(lower, Normalizer.Form.NFD);
        return DIACRITICS.matcher(nfd).replaceAll("").replaceAll("\\s+", " ").trim();
    }
}
