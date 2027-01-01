package vn.smartcook.common;

import java.net.URI;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * Chuẩn hóa đường dẫn ảnh/media nội bộ về dạng tương đối {@code /api/...} khi lưu vào SQL Server
 * và khi trả DTO, tránh lưu cứng host tạm như {@code localhost:8081}, {@code 127.0.0.1},
 * IP LAN hoặc domain {@code *.ngrok*} khiến thiết bị thật không tải được ảnh khi đổi mạng/URL.
 */
public final class MediaUrlNormalizer {

    private static final List<String> INTERNAL_MEDIA_PREFIXES = List.of(
            "/api/community/media/",
            "/api/recipes/images/",
            "/api/learning/images/",
            "/api/fridge/images/",
            "/api/ai/media/"
    );

    private static final Set<String> LOCAL_HOSTS = Set.of(
            "localhost",
            "127.0.0.1",
            "10.0.2.2",
            "0.0.0.0"
    );

    private MediaUrlNormalizer() { }

    public static String toPortablePath(String raw) {
        if (raw == null) return null;
        String s = raw.trim();
        if (s.isEmpty()) return null;

        String lower = s.toLowerCase(Locale.ROOT);
        if (lower.startsWith("/api/")) {
            return s;
        }
        if (lower.startsWith("api/")) {
            return "/" + s;
        }
        if (lower.startsWith("assets/") || lower.startsWith("svg-")) {
            return s;
        }
        if (!lower.startsWith("http://") && !lower.startsWith("https://")) {
            return s;
        }

        try {
            URI uri = URI.create(s);
            String path = uri.getRawPath();
            if (path == null || !path.toLowerCase(Locale.ROOT).startsWith("/api/")) {
                return s;
            }
            String lowerPath = path.toLowerCase(Locale.ROOT);
            boolean matchesInternalPrefix = false;
            for (String prefix : INTERNAL_MEDIA_PREFIXES) {
                if (lowerPath.startsWith(prefix)) {
                    matchesInternalPrefix = true;
                    break;
                }
            }
            String host = uri.getHost() == null ? "" : uri.getHost().toLowerCase(Locale.ROOT);
            if (matchesInternalPrefix || isLocalOrTunnelHost(host)) {
                String query = uri.getRawQuery();
                return (query != null && !query.isBlank()) ? path + "?" + query : path;
            }
        } catch (IllegalArgumentException ignored) {
            // URL không hợp lệ -> giữ nguyên để caller tự xử lý validate nếu cần
        }
        return s;
    }

    public static String normalizePipeSeparatedPaths(String raw) {
        if (raw == null || raw.isBlank()) return null;
        String[] parts = raw.split("\\|");
        StringBuilder sb = new StringBuilder();
        for (String part : parts) {
            String clean = toPortablePath(part);
            if (clean == null || clean.isBlank()) continue;
            if (!sb.isEmpty()) sb.append('|');
            sb.append(clean);
        }
        return sb.isEmpty() ? null : sb.toString();
    }

    private static boolean isLocalOrTunnelHost(String host) {
        if (host.isEmpty()) return false;
        if (LOCAL_HOSTS.contains(host) || host.contains("ngrok")) {
            return true;
        }
        if (host.startsWith("10.") || host.startsWith("192.168.")) {
            return true;
        }
        if (host.startsWith("172.")) {
            String[] segs = host.split("\\.");
            if (segs.length >= 2) {
                try {
                    int second = Integer.parseInt(segs[1]);
                    return second >= 16 && second <= 31;
                } catch (NumberFormatException ignored) {
                    return false;
                }
            }
        }
        return false;
    }
}
