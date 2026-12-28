package vn.smartcook.config;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import org.springframework.boot.web.servlet.FilterRegistrationBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.Ordered;
import org.springframework.http.HttpHeaders;
import org.springframework.web.filter.OncePerRequestFilter;
import org.springframework.web.filter.ShallowEtagHeaderFilter;

/**
 * Tối ưu băng thông & cache HTTP cho các API đọc dữ liệu:
 * - Bật ETag có điều kiện (304 Not Modified) chỉ trên các endpoint JSON chuẩn, không đụng upload/streaming.
 * - Đặt Cache-Control an toàn: chỉ public ngắn cho GET ẩn danh không mang Bearer token; dữ liệu cá nhân luôn private.
 */
@Configuration
public class HttpPerformanceConfig {

    @Bean
    FilterRegistrationBean<ShallowEtagHeaderFilter> smartCookEtagFilter() {
        ShallowEtagHeaderFilter etagFilter = new ShallowEtagHeaderFilter();
        // Bắt buộc dùng Weak ETag (W/"...") để Tomcat vẫn nén GZIP trên responses >= 1KB
        // theo RFC 7232 (Tomcat bỏ qua nén GZIP nếu gặp strong ETag).
        etagFilter.setWriteWeakETag(true);
        FilterRegistrationBean<ShallowEtagHeaderFilter> bean =
                new FilterRegistrationBean<>(etagFilter);
        bean.addUrlPatterns(
                "/api/recipes",
                "/api/recipes/*",
                "/api/community/posts",
                "/api/learning/topics",
                "/api/nutrition/foods"
        );
        bean.setOrder(Ordered.LOWEST_PRECEDENCE - 20);
        return bean;
    }

    @Bean
    FilterRegistrationBean<OncePerRequestFilter> smartCookCacheControlFilter() {
        OncePerRequestFilter filter = new OncePerRequestFilter() {
            @Override
            protected void doFilterInternal(
                    HttpServletRequest request,
                    HttpServletResponse response,
                    FilterChain chain
            ) throws ServletException, IOException {
                if ("GET".equalsIgnoreCase(request.getMethod())) {
                    String path = request.getRequestURI();
                    String auth = request.getHeader(HttpHeaders.AUTHORIZATION);
                    boolean hasAuth = auth != null && !auth.isBlank();
                    if (!hasAuth && (path.equals("/api/recipes")
                            || path.equals("/api/learning/topics")
                            || path.equals("/api/nutrition/foods"))) {
                        response.setHeader(
                                HttpHeaders.CACHE_CONTROL,
                                "public, max-age=30, stale-while-revalidate=120"
                        );
                    } else if (path.startsWith("/api/")) {
                        response.setHeader(
                                HttpHeaders.CACHE_CONTROL,
                                "private, no-cache"
                        );
                    }
                }
                chain.doFilter(request, response);
            }
        };
        FilterRegistrationBean<OncePerRequestFilter> bean = new FilterRegistrationBean<>(filter);
        bean.addUrlPatterns("/api/*");
        bean.setOrder(Ordered.LOWEST_PRECEDENCE - 30);
        return bean;
    }
}
