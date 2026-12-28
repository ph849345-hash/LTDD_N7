package vn.smartcook.kitchen;

import jakarta.servlet.http.HttpServletRequest;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

@RestController
@RequestMapping("/api/family-group")
public class FamilyGroupController {
    private final FamilyGroupService familyGroupService;
    private FamilySyncEventService syncEventService;

    @Autowired(required = false)
    public void setSyncEventService(FamilySyncEventService syncEventService) {
        this.syncEventService = syncEventService;
    }

    public FamilyGroupController(FamilyGroupService familyGroupService) {
        this.familyGroupService = familyGroupService;
    }

    @GetMapping(value = "/stream", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    public SseEmitter streamGroupUpdates(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        if (syncEventService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Dịch vụ đồng bộ thời gian thực chưa sẵn sàng.");
        }
        UUID channelKey = familyGroupService.resolveActiveGroupId(accountId).orElse(accountId);
        return syncEventService.subscribe(channelKey, accountId);
    }

    @GetMapping
    public Map<String, Object> getGroup(HttpServletRequest request) {
        return familyGroupService.getGroupOverview(requireAccountId(request));
    }

    @PostMapping
    public Map<String, Object> createGroup(@RequestBody(required = false) Map<String, Object> body, HttpServletRequest request) {
        String name = body != null && body.get("name") != null ? body.get("name").toString() : null;
        String nickname = body != null && body.get("nickname") != null ? body.get("nickname").toString() : null;
        return familyGroupService.createGroup(requireAccountId(request), name, nickname);
    }

    @PostMapping("/join")
    public Map<String, Object> joinGroup(@RequestBody(required = false) Map<String, Object> body, HttpServletRequest request) {
        String code = body != null && body.get("inviteCode") != null ? body.get("inviteCode").toString() : "";
        String nickname = body != null && body.get("nickname") != null ? body.get("nickname").toString() : null;
        return familyGroupService.joinByInviteCode(requireAccountId(request), code, nickname);
    }

    @PostMapping("/regenerate-code")
    public Map<String, Object> regenerateCode(HttpServletRequest request) {
        return familyGroupService.regenerateInviteCode(requireAccountId(request));
    }

    @DeleteMapping("/leave")
    public Map<String, Object> leaveGroup(HttpServletRequest request) {
        return familyGroupService.leaveGroup(requireAccountId(request));
    }

    private UUID requireAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
    }
}
