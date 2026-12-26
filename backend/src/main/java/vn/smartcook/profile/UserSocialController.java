package vn.smartcook.profile;

import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/users")
public class UserSocialController {
    private final ProfileService profileService;

    public UserSocialController(ProfileService profileService) {
        this.profileService = profileService;
    }

    @GetMapping("/new")
    public Map<String, Object> listNewUsers(
            @RequestParam(defaultValue = "20") int limit,
            @RequestParam(defaultValue = "all") String role,
            HttpServletRequest request) {
        UUID viewerId = getOptionalAccountId(request);
        List<Map<String, Object>> users = profileService.getNewestUsers(viewerId, limit, role);
        return Map.of("users", users);
    }

    @GetMapping("/suggestions")
    public Map<String, Object> listSuggestions(
            @RequestParam(defaultValue = "20") int limit,
            @RequestParam(defaultValue = "all") String role,
            HttpServletRequest request) {
        UUID viewerId = getOptionalAccountId(request);
        List<Map<String, Object>> users = profileService.getSuggestedUsers(viewerId, limit, role);
        return Map.of("users", users);
    }

    @GetMapping("/search")
    public Map<String, Object> searchUsers(
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "25") int limit,
            @RequestParam(defaultValue = "all") String role,
            HttpServletRequest request) {
        UUID viewerId = getOptionalAccountId(request);
        List<Map<String, Object>> users = profileService.searchUsers(viewerId, q, limit, role);
        return Map.of("users", users);
    }

    @GetMapping("/{id}")
    public Map<String, Object> getUserProfile(
            @PathVariable UUID id,
            HttpServletRequest request) {
        UUID viewerId = getOptionalAccountId(request);
        return Map.of("profile", profileService.getUserProfile(id, viewerId));
    }

    @PostMapping("/{id}/follow")
    public Map<String, Object> follow(
            @PathVariable UUID id,
            HttpServletRequest request) {
        UUID viewerId = requireAccountId(request);
        return profileService.followUser(viewerId, id);
    }

    @DeleteMapping("/{id}/follow")
    public Map<String, Object> unfollow(
            @PathVariable UUID id,
            HttpServletRequest request) {
        UUID viewerId = requireAccountId(request);
        return profileService.unfollowUser(viewerId, id);
    }

    @GetMapping("/{id}/follow-status")
    public Map<String, Object> followStatus(
            @PathVariable UUID id,
            HttpServletRequest request) {
        UUID viewerId = getOptionalAccountId(request);
        return profileService.getFollowStatus(viewerId, id);
    }

    @GetMapping("/{id}/followers")
    public Map<String, Object> followers(
            @PathVariable UUID id,
            HttpServletRequest request) {
        UUID viewerId = getOptionalAccountId(request);
        return Map.of("users", profileService.getFollowers(id, viewerId));
    }

    @GetMapping("/{id}/following")
    public Map<String, Object> following(
            @PathVariable UUID id,
            HttpServletRequest request) {
        UUID viewerId = getOptionalAccountId(request);
        return Map.of("users", profileService.getFollowing(id, viewerId));
    }

    private UUID getOptionalAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }

    private UUID requireAccountId(HttpServletRequest request) {
        UUID id = getOptionalAccountId(request);
        if (id == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập.");
        }
        return id;
    }
}
