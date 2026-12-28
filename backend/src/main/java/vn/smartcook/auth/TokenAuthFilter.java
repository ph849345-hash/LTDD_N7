package vn.smartcook.auth;

import java.io.IOException;
import java.time.LocalDateTime;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

@Component
public class TokenAuthFilter extends OncePerRequestFilter {
    private static final long SESSION_CACHE_TTL_MS = 20_000L;
    private static final int MAX_SESSION_CACHE_ENTRIES = 2048;

    private record CachedAuthEntry(
            UUID accountId,
            LocalDateTime expiresAt,
            boolean active,
            long cachedAtMillis
    ) { }

    private final PhienDangNhapRepository sessionRepository;
    private TaiKhoanRepository accountRepository;
    private final Map<String, CachedAuthEntry> sessionCache = new ConcurrentHashMap<>();

    public TokenAuthFilter(PhienDangNhapRepository sessionRepository) {
        this.sessionRepository = sessionRepository;
    }

    public void invalidateTokenHash(String tokenHash) {
        if (tokenHash != null) {
            sessionCache.remove(tokenHash);
        }
    }

    public void invalidateAccount(UUID accountId) {
        if (accountId == null) return;
        sessionCache.entrySet().removeIf(e -> accountId.equals(e.getValue().accountId()));
    }

    @Autowired(required = false)
    public void setAccountRepository(TaiKhoanRepository accountRepository) {
        this.accountRepository = accountRepository;
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        if ("OPTIONS".equalsIgnoreCase(request.getMethod())) {
            return true;
        }
        String path = request.getRequestURI();
        return path.startsWith("/api/auth/") || path.equals("/api/health");
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        String token = AuthService.extractBearer(request.getHeader("Authorization"));
        String path = request.getRequestURI();
        String method = request.getMethod();
        if ((token == null || token.isBlank()) && "/api/family-group/stream".equals(path)) {
            String queryTok = request.getParameter("token");
            if (queryTok != null && !queryTok.isBlank()) {
                token = queryTok.trim();
            }
        }

        boolean requireAuth = (path.startsWith("/api/fridge")
                        && !(path.startsWith("/api/fridge/images/") && method.equalsIgnoreCase("GET")))
                || path.startsWith("/api/shopping")
                || path.startsWith("/api/kitchen")
                || path.startsWith("/api/family-group")
                || path.startsWith("/api/notifications")
                || path.startsWith("/api/preferences")
                || path.startsWith("/api/personalization")
                || path.startsWith("/api/nutrition")
                || path.startsWith("/api/profile")
                || (path.startsWith("/api/ai") && !path.startsWith("/api/ai/media/"))
                || path.startsWith("/api/engagement")
                || path.startsWith("/api/meal-plans")
                || (path.startsWith("/api/learning")
                        && !(path.startsWith("/api/learning/images/") && method.equalsIgnoreCase("GET")))
                || path.startsWith("/api/themes")
                || (path.startsWith("/api/recipes")
                        && !method.equalsIgnoreCase("GET"))
                || (path.startsWith("/api/recipes/collections")
                        && !path.equals("/api/recipes/collections/public"))
                || path.equals("/api/recipes/favorites")
                || (path.startsWith("/api/users/") && !method.equalsIgnoreCase("GET"))
                || (path.startsWith("/api/community/") && !method.equalsIgnoreCase("GET"))
                || path.equals("/api/community/bookmarks")
                || (path.startsWith("/api/stories") && !method.equalsIgnoreCase("GET"));

        if (token != null && !token.isBlank()) {
            String tokenHash = AuthService.sha256(token);
            LocalDateTime nowDt = LocalDateTime.now();
            long nowMs = System.currentTimeMillis();
            CachedAuthEntry cached = sessionCache.get(tokenHash);
            if (cached != null
                    && (nowMs - cached.cachedAtMillis()) < SESSION_CACHE_TTL_MS
                    && cached.expiresAt().isAfter(nowDt)) {
                if (!cached.active()) {
                    unauthorized(request, response, "Tài khoản này đã bị tạm khóa.");
                    return;
                }
                request.setAttribute("accountId", cached.accountId());
            } else {
                if (cached != null) sessionCache.remove(tokenHash, cached);
                var session = sessionRepository.findByTokenHashAndRevokedFalseAndExpiresAtAfter(tokenHash, nowDt);
                if (session.isPresent()) {
                    var accountId = session.get().getAccountId();
                    boolean active = true;
                    if (accountRepository != null) {
                        var acc = accountRepository.findById(accountId);
                        if (acc.isPresent() && !acc.get().isActive()) {
                            active = false;
                        }
                    }
                    if (sessionCache.size() >= MAX_SESSION_CACHE_ENTRIES) {
                        sessionCache.clear();
                    }
                    sessionCache.put(tokenHash, new CachedAuthEntry(accountId, session.get().getExpiresAt(), active, nowMs));
                    if (!active) {
                        unauthorized(request, response, "Tài khoản này đã bị tạm khóa.");
                        return;
                    }
                    request.setAttribute("accountId", accountId);
                } else if (requireAuth) {
                    unauthorized(request, response, "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.");
                    return;
                }
            }
        } else if (requireAuth) {
            unauthorized(request, response, "Bạn cần đăng nhập để sử dụng chức năng này.");
            return;
        }

        chain.doFilter(request, response);
    }

    private void unauthorized(HttpServletRequest request, HttpServletResponse response, String message) throws IOException {
        String origin = request.getHeader("Origin");
        if (origin != null && !origin.isBlank()) {
            response.setHeader("Access-Control-Allow-Origin", origin);
            response.setHeader("Vary", "Origin");
            response.setHeader("Access-Control-Allow-Headers", "*");
            response.setHeader("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS");
        }
        response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
        response.setContentType("application/json;charset=UTF-8");
        response.getWriter().write("{\"message\":\"" + message + "\"}");
    }
}
