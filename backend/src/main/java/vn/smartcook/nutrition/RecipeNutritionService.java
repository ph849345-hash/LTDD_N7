package vn.smartcook.nutrition;

import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.nutrition.NutritionWorkflowDtos.*;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.NguyenLieuCongThuc;

@Service
public class RecipeNutritionService {
    private static final String DISCLAIMER =
            "Số liệu dinh dưỡng tính theo định lượng nguyên liệu từ kho chuẩn USDA FoodData Central (phân biệt sống/chín). "
                    + "Lượng dầu mỡ, đường và muối thực tế có thể thay đổi tùy cách nêm nếm.";

    private final CongThucRepository recipeRepo;
    private final NutritionFoodService foodService;

    public RecipeNutritionService(CongThucRepository recipeRepo, NutritionFoodService foodService) {
        this.recipeRepo = recipeRepo;
        this.foodService = foodService;
    }

    public RecipeNutritionSummary calculateForRecipeId(UUID recipeId, Integer targetServings) {
        CongThuc recipe = recipeRepo.findById(recipeId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        return calculateForRecipe(recipe, targetServings);
    }

    public RecipeNutritionSummary calculateForRecipe(CongThuc recipe, Integer targetServings) {
        int baseServings = Math.max(1, recipe.getServings());
        int servings = (targetServings != null && targetServings > 0) ? targetServings : baseServings;
        double scale = (double) servings / baseServings;

        List<IngredientLookupInput> inputs = new ArrayList<>();
        for (NguyenLieuCongThuc ing : recipe.getIngredients()) {
            double scaledAmt = ing.getAmount() != null ? ing.getAmount().doubleValue() * scale : 1.0;
            String state = inferRecipeIngredientState(ing.getName());
            inputs.add(new IngredientLookupInput(
                    ing.getName(),
                    NutritionWorkflowDtos.round1(scaledAmt),
                    ing.getUnit(),
                    null,
                    state,
                    null
            ));
        }

        return computeSummary(recipe.getId(), recipe.getName(), servings, inputs);
    }

    public RecipeNutritionSummary calculateCustom(CustomRecipeCalculationRequest req) {
        if (req == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu thông tin nguyên liệu để tính dinh dưỡng.");
        }
        int servings = (req.servings() != null && req.servings() > 0) ? req.servings() : 1;
        String name = (req.recipeName() != null && !req.recipeName().isBlank()) ? req.recipeName().trim() : "Món ăn tùy chỉnh";
        if ((req.ingredients() == null || req.ingredients().isEmpty()) && req.recipeId() != null) {
            return calculateForRecipeId(req.recipeId(), servings);
        }
        return computeSummary(req.recipeId(), name, servings, req.ingredients() != null ? req.ingredients() : List.of());
    }

    private RecipeNutritionSummary computeSummary(
            UUID recipeId,
            String recipeName,
            int servings,
            List<IngredientLookupInput> inputs
    ) {
        List<IngredientNutritionBreakdown> breakdowns = foodService.evaluateBatch(inputs);
        MacroValues total = MacroValues.ZERO;
        double totalWeight = 0.0;
        int matchedCount = 0;
        List<String> missing = new ArrayList<>();

        for (IngredientNutritionBreakdown b : breakdowns) {
            totalWeight += b.weightGrams();
            if (b.hasNutritionData() && b.total() != null) {
                matchedCount++;
                total = total.add(b.total());
            } else if (b.ingredientName() != null && !b.ingredientName().isBlank()) {
                missing.add(b.ingredientName());
            }
        }

        int safeServings = Math.max(1, servings);
        MacroValues perServing = total.scale(1.0 / safeServings);

        return new RecipeNutritionSummary(
                recipeId,
                recipeName,
                safeServings,
                matchedCount,
                breakdowns.size(),
                missing,
                NutritionWorkflowDtos.round1(totalWeight),
                total,
                perServing,
                breakdowns,
                DISCLAIMER
        );
    }

    /**
     * Nguyên liệu tươi trong công thức thường đo theo khối lượng trước khi nấu (sống),
     * còn thực phẩm đã chế biến sẵn (bún, bánh mì, đậu hũ chiên, chả cá, gia vị...) dùng trạng thái chín.
     */
    private String inferRecipeIngredientState(String ingredientName) {
        return NutritionFoodService.inferCookingState(NutritionFoodService.normalize(ingredientName));
    }
}
