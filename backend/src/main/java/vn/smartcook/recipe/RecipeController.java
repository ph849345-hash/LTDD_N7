package vn.smartcook.recipe;

import jakarta.servlet.http.HttpServletRequest;
import java.util.*;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/recipes")
public class RecipeController {
    private final CongThucRepository recipeRepo;
    private final YeuThichRepository favoriteRepo;

    public RecipeController(CongThucRepository recipeRepo, YeuThichRepository favoriteRepo) {
        this.recipeRepo = recipeRepo;
        this.favoriteRepo = favoriteRepo;
    }

    @GetMapping
    public Map<String, Object> listRecipes(
            @RequestParam(required = false) String search,
            @RequestParam(required = false) String category,
            HttpServletRequest request
    ) {
        UUID accountId = getAccountId(request);
        List<CongThuc> list;
        if (search != null && !search.isBlank()) {
            list = recipeRepo.findByNameContainingIgnoreCase(search.trim());
        } else if (category != null && !category.isBlank()) {
            list = recipeRepo.findByCategoryIgnoreCase(category.trim());
        } else {
            list = recipeRepo.findAll();
        }

        Set<UUID> favorites = (accountId != null)
                ? favoriteRepo.findByAccountId(accountId).stream().map(YeuThichCongThuc::getRecipeId).collect(Collectors.toSet())
                : Collections.emptySet();

        List<Map<String, Object>> result = list.stream().map(r -> toDto(r, favorites.contains(r.getId()))).toList();
        return Map.of("recipes", result);
    }

    @GetMapping("/{id}")
    public Map<String, Object> getRecipe(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        CongThuc recipe = recipeRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        boolean isFav = accountId != null && favoriteRepo.existsByAccountIdAndRecipeId(accountId, id);
        return Map.of("recipe", toDto(recipe, isFav));
    }

    @PostMapping("/{id}/favorite")
    @Transactional
    public Map<String, Object> toggleFavorite(@PathVariable UUID id, HttpServletRequest request) {
        UUID accountId = getAccountId(request);
        if (accountId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập để lưu món yêu thích.");
        }
        if (!recipeRepo.existsById(id)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức.");
        }

        boolean exists = favoriteRepo.existsByAccountIdAndRecipeId(accountId, id);
        if (exists) {
            favoriteRepo.deleteByAccountIdAndRecipeId(accountId, id);
            return Map.of("saved", false, "message", "Đã xóa khỏi món yêu thích.");
        } else {
            favoriteRepo.save(new YeuThichCongThuc(accountId, id));
            return Map.of("saved", true, "message", "Đã thêm vào món yêu thích.");
        }
    }

    private Map<String, Object> toDto(CongThuc r, boolean saved) {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("id", r.getId().toString());
        map.put("name", r.getName());
        map.put("category", r.getCategory());
        map.put("minutes", r.getMinutes());
        map.put("difficulty", r.getDifficulty());
        map.put("cost", r.getCost());
        map.put("servings", r.getServings());
        map.put("description", r.getDescription());
        map.put("saved", saved);
        map.put("imageUrl", r.getImageUrl() != null ? r.getImageUrl() : "assets/images/food_hero.png");

        List<Map<String, Object>> ingList = r.getIngredients().stream().map(i -> {
            Map<String, Object> m = new HashMap<>();
            m.put("name", i.getName());
            m.put("amount", i.getAmount().doubleValue());
            m.put("unit", i.getUnit());
            return m;
        }).toList();
        map.put("ingredients", ingList);

        List<String> stepList = r.getSteps().stream().map(BuocNau::getContent).toList();
        map.put("steps", stepList);
        return map;
    }

    private UUID getAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }
}
