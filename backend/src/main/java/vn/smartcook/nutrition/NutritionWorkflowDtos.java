package vn.smartcook.nutrition;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public final class NutritionWorkflowDtos {
    private NutritionWorkflowDtos() { }

    public record MacroValues(
            double calories,
            double protein,
            double carb,
            double fat,
            double fiber,
            double sugar,
            double sodiumMg
    ) {
        public static final MacroValues ZERO = new MacroValues(0, 0, 0, 0, 0, 0, 0);

        public MacroValues scale(double factor) {
            return new MacroValues(
                    round1(calories * factor),
                    round1(protein * factor),
                    round1(carb * factor),
                    round1(fat * factor),
                    round1(fiber * factor),
                    round1(sugar * factor),
                    round1(sodiumMg * factor)
            );
        }

        public MacroValues add(MacroValues other) {
            return new MacroValues(
                    round1(calories + other.calories),
                    round1(protein + other.protein),
                    round1(carb + other.carb),
                    round1(fat + other.fat),
                    round1(fiber + other.fiber),
                    round1(sugar + other.sugar),
                    round1(sodiumMg + other.sodiumMg)
            );
        }
    }

    public record NutritionFoodDto(
            UUID id,
            String nameVi,
            String nameEn,
            String foodGroup,
            String cookingState,
            String cookingStateLabel,
            String defaultUnit,
            double servingWeightGrams,
            MacroValues per100g,
            String dataSource,
            String externalSourceId
    ) {
        public static NutritionFoodDto from(ThucPhamDinhDuong e) {
            return new NutritionFoodDto(
                    e.getId(),
                    e.getNameVi(),
                    e.getNameEn(),
                    e.getFoodGroup(),
                    e.getCookingState(),
                    "chin".equalsIgnoreCase(e.getCookingState()) ? "Đã chế biến" : "Nguyên liệu sống",
                    e.getDefaultUnit(),
                    e.getServingWeightGrams().doubleValue(),
                    new MacroValues(
                            e.getCaloriesPer100g().doubleValue(),
                            e.getProteinPer100g().doubleValue(),
                            e.getCarbPer100g().doubleValue(),
                            e.getFatPer100g().doubleValue(),
                            e.getFiberPer100g().doubleValue(),
                            e.getSugarPer100g().doubleValue(),
                            e.getSodiumMgPer100g().doubleValue()
                    ),
                    e.getDataSource(),
                    e.getExternalSourceId()
            );
        }
    }

    public record IngredientLookupInput(
            String name,
            Double quantity,
            String unit,
            Double weightGrams,
            String cookingState,
            UUID foodId
    ) { }

    public record IngredientNutritionBreakdown(
            String ingredientName,
            double amount,
            String unit,
            double weightGrams,
            boolean weightEstimatedFromUnit,
            boolean hasNutritionData,
            UUID foodId,
            String matchedFoodName,
            String foodGroup,
            String cookingState,
            String cookingStateLabel,
            String dataSource,
            MacroValues per100g,
            MacroValues total,
            String notice
    ) { }

    public record RecipeNutritionSummary(
            UUID recipeId,
            String recipeName,
            int servings,
            int matchedIngredientCount,
            int totalIngredientCount,
            List<String> missingIngredients,
            double totalWeightGrams,
            MacroValues total,
            MacroValues perServing,
            List<IngredientNutritionBreakdown> ingredients,
            String disclaimer
    ) { }

    public record CustomRecipeCalculationRequest(
            UUID recipeId,
            String recipeName,
            Integer servings,
            List<IngredientLookupInput> ingredients
    ) { }

    public record CompleteCookingRequest(
            String cookingSessionId,
            UUID recipeId,
            String recipeName,
            Integer cookedServings,
            Double eatenServings,
            String mealType,
            LocalDate mealDate,
            Boolean deductFridge,
            Boolean saveToDiary,
            String note,
            List<IngredientLookupInput> customIngredients
    ) { }

    public record DailyNutritionGoalDto(
            int dailyCalories,
            double proteinG,
            double carbG,
            double fatG,
            double fiberG,
            double maxSugarG,
            int maxSodiumMg,
            boolean autoCalculated,
            boolean adultEstimateApplicable,
            String guidanceNote
    ) { }

    public record FoodDiaryEntryDto(
            UUID id,
            LocalDate mealDate,
            String mealType,
            String mealLabel,
            String dishName,
            String source,
            UUID recipeId,
            String cookingSessionId,
            String imageUrl,
            double servingMultiplier,
            Double weightGrams,
            MacroValues nutrition,
            String note
    ) { }

    public record CreateDiaryEntryRequest(
            LocalDate mealDate,
            String mealType,
            String dishName,
            String source,
            UUID recipeId,
            String cookingSessionId,
            String imageUrl,
            Double servingMultiplier,
            Double weightGrams,
            MacroValues nutrition,
            String note,
            List<IngredientNutritionBreakdown> ingredients
    ) { }

    public record UpdateDiaryEntryRequest(
            String mealType,
            Double servingMultiplier,
            Double weightGrams,
            String note
    ) { }

    public record DailyGoalUpdateRequest(
            Boolean autoCalculated,
            Integer dailyCalories,
            Double proteinG,
            Double carbG,
            Double fatG,
            Double fiberG,
            Double maxSugarG,
            Integer maxSodiumMg
    ) { }

    public static double round1(double v) {
        return Math.round(v * 10.0) / 10.0;
    }
}
