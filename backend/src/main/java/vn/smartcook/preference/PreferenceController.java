package vn.smartcook.preference;

import jakarta.servlet.http.HttpServletRequest;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/preferences/theme")
public class PreferenceController {
    private static final Set<String> VALID_SEASONS = Set.of("classic", "spring", "summer", "autumn", "winter", "sakura");
    private static final Set<String> VALID_MODES = Set.of("light", "dark", "system");

    private final TuyChonGiaoDienRepository repository;

    public PreferenceController(TuyChonGiaoDienRepository repository) {
        this.repository = repository;
    }

    @GetMapping
    public ThemePreferenceDto getTheme(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        return repository.findById(accountId)
                .map(p -> new ThemePreferenceDto(p.getSeasonalTheme(), p.getThemeMode()))
                .orElse(new ThemePreferenceDto("classic", "system"));
    }

    @PutMapping
    public ThemePreferenceDto saveTheme(@RequestBody ThemePreferenceDto body, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        String season = (body.seasonalTheme() != null && VALID_SEASONS.contains(body.seasonalTheme()))
                ? body.seasonalTheme()
                : "classic";
        String mode = (body.themeMode() != null && VALID_MODES.contains(body.themeMode()))
                ? body.themeMode()
                : "system";

        TuyChonGiaoDien pref = repository.findById(accountId).orElseGet(() -> {
            TuyChonGiaoDien created = new TuyChonGiaoDien();
            created.setAccountId(accountId);
            return created;
        });
        pref.setSeasonalTheme(season);
        pref.setThemeMode(mode);
        repository.save(pref);
        return new ThemePreferenceDto(pref.getSeasonalTheme(), pref.getThemeMode());
    }

    private UUID requireAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Phiên đăng nhập không hợp lệ.");
    }

    public record ThemePreferenceDto(String seasonalTheme, String themeMode) { }
}
