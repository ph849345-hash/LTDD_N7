package vn.smartcook.kitchen;

import java.io.IOException;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

/**
 * Kênh đồng bộ thời gian thực (Server-Sent Events) cho Nhóm Gia đình và Tủ lạnh/Đi chợ/Thực đơn.
 * Khi một thành viên thay đổi dữ liệu dùng chung, các thiết bị khác trong nhóm nhận sự kiện ngay lập tức.
 */
@Service
public class FamilySyncEventService {
    private static final long EMITTER_TIMEOUT_MS = 300_000L;

    private final Map<UUID, CopyOnWriteArrayList<SseEmitter>> channels = new ConcurrentHashMap<>();

    public SseEmitter subscribe(UUID channelKey, UUID subscriberAccountId) {
        SseEmitter emitter = new SseEmitter(EMITTER_TIMEOUT_MS);
        channels.computeIfAbsent(channelKey, k -> new CopyOnWriteArrayList<>()).add(emitter);

        Runnable cleanup = () -> removeEmitter(channelKey, emitter);
        emitter.onCompletion(cleanup);
        emitter.onTimeout(cleanup);
        emitter.onError(ex -> cleanup.run());

        try {
            emitter.send(SseEmitter.event()
                    .name("connected")
                    .data(Map.of(
                            "channelId", channelKey.toString(),
                            "accountId", subscriberAccountId != null ? subscriberAccountId.toString() : "",
                            "connectedAt", Instant.now().toString()
                    )));
        } catch (IOException e) {
            cleanup.run();
        }
        return emitter;
    }

    public void publishGroupEvent(
            UUID groupId,
            UUID actorAccountId,
            String domain,
            String action,
            String summary
    ) {
        if (groupId == null) return;
        publishToChannel(groupId, actorAccountId, domain, action, summary);
    }

    public void publishToChannel(
            UUID channelKey,
            UUID actorAccountId,
            String domain,
            String action,
            String summary
    ) {
        List<SseEmitter> list = channels.get(channelKey);
        if (list == null || list.isEmpty()) return;

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("channelId", channelKey.toString());
        payload.put("actorId", actorAccountId != null ? actorAccountId.toString() : "");
        payload.put("domain", domain);
        payload.put("action", action);
        payload.put("summary", summary != null ? summary : "");
        payload.put("timestamp", Instant.now().toString());

        for (SseEmitter emitter : list) {
            try {
                emitter.send(SseEmitter.event().name("sync").data(payload));
            } catch (Exception e) {
                removeEmitter(channelKey, emitter);
            }
        }
    }

    @Scheduled(fixedDelay = 25_000L, initialDelay = 25_000L)
    public void sendHeartbeats() {
        for (Map.Entry<UUID, CopyOnWriteArrayList<SseEmitter>> entry : channels.entrySet()) {
            UUID key = entry.getKey();
            for (SseEmitter emitter : entry.getValue()) {
                try {
                    emitter.send(SseEmitter.event().comment("ping"));
                } catch (Exception e) {
                    removeEmitter(key, emitter);
                }
            }
        }
    }

    private void removeEmitter(UUID channelKey, SseEmitter emitter) {
        CopyOnWriteArrayList<SseEmitter> list = channels.get(channelKey);
        if (list != null) {
            list.remove(emitter);
            if (list.isEmpty()) {
                channels.remove(channelKey, list);
            }
        }
    }

    public int activeSubscriberCount(UUID channelKey) {
        List<SseEmitter> list = channels.get(channelKey);
        return list != null ? list.size() : 0;
    }
}
