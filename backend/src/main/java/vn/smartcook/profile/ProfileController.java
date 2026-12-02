package vn.smartcook.profile;

import jakarta.servlet.http.HttpServletRequest;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/profile")
public class ProfileController {
    private final ProfileService profileService;

    public ProfileController(ProfileService profileService) {
        this.profileService = profileService;
    }

    @GetMapping
    public Map<String, Object> getMyProfile(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        return Map.of("profile", profileService.getMyProfile(accountId));
    }

    @PutMapping
    public Map<String, Object> updateProfile(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        return Map.of("profile", profileService.updateProfile(accountId, body));
    }

    @PatchMapping("/privacy")
    public Map<String, Object> updatePrivacy(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        return Map.of("profile", profileService.updateProfile(accountId, body));
    }

    @PostMapping("/rename")
    public Map<String, Object> renameDisplayName(
            @RequestBody Map<String, String> body,
            HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        String newName = body.get("fullName");
        Map<String, Object> res = profileService.renameDisplayName(accountId, newName);
        return Map.of(
                "profile", res,
                "message", res.getOrDefault("message", "Đổi tên thành công!")
        );
    }

    private UUID requireAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
    }
}
