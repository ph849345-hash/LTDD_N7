package vn.smartcook.auth;

import java.io.IOException;
import java.time.LocalDateTime;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

@Component
public class TokenAuthFilter extends OncePerRequestFilter {
    private final PhienDangNhapRepository sessionRepository;

    public TokenAuthFilter(PhienDangNhapRepository sessionRepository) {
        this.sessionRepository = sessionRepository;
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        String path = request.getRequestURI();
        return path.startsWith("/api/auth/") || path.equals("/api/health");
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        String token = AuthService.extractBearer(request.getHeader("Authorization"));
        String path = request.getRequestURI();

        boolean requireAuth = path.startsWith("/api/fridge")
                || path.startsWith("/api/shopping")
                || path.startsWith("/api/notifications")
                || path.startsWith("/api/preferences")
                || path.startsWith("/api/profile")
                || (path.startsWith("/api/recipes/") && path.endsWith("/favorite"))
                || (path.startsWith("/api/users/") && !request.getMethod().equalsIgnoreCase("GET"))
                || (path.startsWith("/api/community/") && !request.getMethod().equalsIgnoreCase("GET"))
                || (path.startsWith("/api/stories") && !request.getMethod().equalsIgnoreCase("GET"));

        if (token != null && !token.isBlank()) {
            var session = sessionRepository.findByTokenHashAndRevokedFalseAndExpiresAtAfter(
                    AuthService.sha256(token), LocalDateTime.now());
            if (session.isPresent()) {
                request.setAttribute("accountId", session.get().getAccountId());
            } else if (requireAuth) {
                unauthorized(response, "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.");
                return;
            }
        } else if (requireAuth) {
            unauthorized(response, "Bạn cần đăng nhập để sử dụng chức năng này.");
            return;
        }

        chain.doFilter(request, response);
    }

    private void unauthorized(HttpServletResponse response, String message) throws IOException {
        response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
        response.setContentType("application/json;charset=UTF-8");
        response.getWriter().write("{\"message\":\"" + message + "\"}");
    }
}
