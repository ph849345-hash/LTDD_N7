package vn.smartcook.preference;

import jakarta.servlet.http.HttpServletRequest;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.learning.LearningAndProgressionService;

@RestController
@RequestMapping("/api/preferences/theme")
public class PreferenceController {
    private static final Set<String> VALID_SEASONS = Set.of(
            "classic",
            "spring",
            "summer",
            "autumn",
            "winter",
            "sakura",
            "harvestSeason",
            "countryItaly",
            "festivalTet",
            "countryFrance",
            "bts",
            "blackpink",
            "bpDiamondStage",
            "bpPinkRoyale",
            "bpMidnight",
            "btsBorahaeDream",
            "btsEternalUniverse",
            "btsRoyalStage",
            "vipLunarNewYear",
            "vipMidAutumn",
            "vipJapanSakura",
            "vipDiwali",
            "vipRioCarnival",
            "vipLanternFest",
            "vipSpringBlossom",
            "vipSummerParadise",
            "vipAutumnMaple",
            "vipWinterAurora",
            "vipGoldenHarvest",
            "vipSakuraRain",
            "vipVietnamHeritage",
            "vipTokyoMidnight",
            "vipItalyAmalfi",
            "vipSwissAlpine",
            "vipEgyptDesert",
            "vipMoroccoRoyal"
    );
    private static final Set<String> VALID_MODES = Set.of("light", "dark", "system");

    private final TuyChonGiaoDienRepository repository;
    private LearningAndProgressionService learningService;

    public PreferenceController(TuyChonGiaoDienRepository repository) {
        this.repository = repository;
    }

    @Autowired(required = false)
    public void setLearningService(LearningAndProgressionService learningService) {
        this.learningService = learningService;
    }

    @GetMapping
    public ThemePreferenceDto getTheme(HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        return repository.findById(accountId)
                .map(p -> new ThemePreferenceDto(p.getSeasonalTheme(), p.getThemeMode(), p.isLiquidGlassEnabled()))
                .orElse(new ThemePreferenceDto("classic", "system", true));
    }

    @PutMapping
    public ThemePreferenceDto saveTheme(@RequestBody ThemePreferenceDto body, HttpServletRequest request) {
        UUID accountId = requireAccountId(request);
        String rawSeason = body.seasonalTheme() != null ? body.seasonalTheme().trim() : "";
        if (!rawSeason.isEmpty() && !VALID_SEASONS.contains(rawSeason)) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Chủ đề giao diện không hợp lệ: " + rawSeason
            );
        }
        String season = rawSeason.isEmpty() ? "classic" : rawSeason;
        if (learningService != null && !learningService.isThemeUnlockedForUser(accountId, season)) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "Bạn chưa mở khóa hoặc chưa sở hữu quyền VIP cho chủ đề \"" + season + "\"."
            );
        }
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
        if (body.liquidGlassEnabled() != null) {
            pref.setLiquidGlassEnabled(body.liquidGlassEnabled());
        }
        repository.save(pref);
        return new ThemePreferenceDto(pref.getSeasonalTheme(), pref.getThemeMode(), pref.isLiquidGlassEnabled());
    }

    private UUID requireAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Phiên đăng nhập không hợp lệ.");
    }

    public record ThemePreferenceDto(String seasonalTheme, String themeMode, Boolean liquidGlassEnabled) {
        public ThemePreferenceDto(String seasonalTheme, String themeMode) {
            this(seasonalTheme, themeMode, null);
        }
    }
}
