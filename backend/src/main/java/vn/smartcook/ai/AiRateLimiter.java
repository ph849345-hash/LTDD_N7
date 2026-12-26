package vn.smartcook.ai;

import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;

/**
 * Giới hạn tần suất (Rate Limiting) theo từng tài khoản và nhóm tác vụ AI
 * nhằm bảo vệ hạn mức Gemini API, chống spam và nghẽn tài nguyên.
 */
@Component
public class AiRateLimiter {
    private static final long WINDOW_MS = 60_000L;
    private final Map<String, Deque<Long>> buckets = new ConcurrentHashMap<>();

    public void checkAllowed(String keyPrefix, String accountKey, int maxPerMinute) {
        String key = keyPrefix + ":" + (accountKey == null || accountKey.isBlank() ? "anon" : accountKey);
        long now = System.currentTimeMillis();
        Deque<Long> timestamps = buckets.computeIfAbsent(key, k -> new ArrayDeque<>());
        synchronized (timestamps) {
            while (!timestamps.isEmpty() && now - timestamps.peekFirst() > WINDOW_MS) {
                timestamps.pollFirst();
            }
            if (timestamps.size() >= maxPerMinute) {
                throw new ResponseStatusException(
                        HttpStatus.TOO_MANY_REQUESTS,
                        "Bạn đang thao tác trợ lý AI quá nhanh. Vui lòng đợi khoảng 1 phút rồi thử lại."
                );
            }
            timestamps.addLast(now);
        }
    }
}
