package vn.smartcook.nutrition;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

public final class NutritionHealthDtos {
    private NutritionHealthDtos() {}

    public record HealthProfileRequest(
            Integer age,
            String gender,
            Double heightCm,
            Double weightKg,
            String activityLevel,
            String weightGoal,
            Double targetWeightKg,
            List<String> dietModes,
            List<String> allergies,
            List<String> dislikes,
            Boolean pregnantOrMedicalCondition,
            String healthNote
    ) {}

    public record BmiCalculateRequest(
            Integer age,
            Double heightCm,
            Double weightKg
    ) {}

    public record WeightEntryRequest(
            Double weightKg,
            Double heightCm,
            LocalDate recordedDate,
            String note
    ) {}

    public record BmiEvaluationDto(
            double bmi,
            boolean isAdult,
            boolean adultClassificationApplicable,
            String categoryCode,
            String categoryLabel,
            String standardName,
            Double minHealthyWeightKg,
            Double maxHealthyWeightKg,
            String guidance,
            String medicalDisclaimer
    ) {}

    public record HealthProfileDto(
            UUID accountId,
            int age,
            String gender,
            String genderLabel,
            double heightCm,
            double weightKg,
            String activityLevel,
            String activityLevelLabel,
            String weightGoal,
            String weightGoalLabel,
            Double targetWeightKg,
            List<String> dietModes,
            List<String> allergies,
            List<String> dislikes,
            boolean pregnantOrMedicalCondition,
            String healthNote,
            LocalDateTime updatedAt
    ) {}

    public record WeightHistoryEntryDto(
            UUID id,
            LocalDate recordedDate,
            double weightKg,
            Double heightCm,
            Double bmi,
            Double deltaFromPreviousKg,
            String note,
            LocalDateTime createdAt
    ) {}

    public record WeightSummaryDto(
            int totalEntries,
            Double startWeightKg,
            Double latestWeightKg,
            Double totalChangeKg,
            Double minWeightKg,
            Double maxWeightKg
    ) {}

    public record SuggestedDefaultsDto(
            Integer age,
            List<String> dietModes,
            List<String> allergies,
            List<String> dislikes
    ) {}

    public record HealthOverviewResponse(
            boolean configured,
            HealthProfileDto profile,
            BmiEvaluationDto bmi,
            List<WeightHistoryEntryDto> weightHistory,
            WeightSummaryDto weightSummary,
            SuggestedDefaultsDto suggestedDefaults,
            String message
    ) {}

    public record ActivityLogRequest(
            String activityType,
            LocalDate activityDate,
            Integer durationMinutes,
            String intensity,
            String note
    ) {}

    public record ActivityLogDto(
            UUID id,
            String activityType,
            String activityLabel,
            LocalDate activityDate,
            int durationMinutes,
            String intensity,
            String intensityLabel,
            double estimatedCaloriesKcal,
            boolean isEstimate,
            String note,
            LocalDateTime createdAt
    ) {}

    public record ActivitySummaryDto(
            int totalSessions,
            int totalMinutes,
            double totalEstimatedCaloriesKcal,
            String estimateDisclaimer
    ) {}

    public record WeightGoalProgressDto(
            String weightGoal,
            String weightGoalLabel,
            Double startWeightKg,
            double currentWeightKg,
            Double targetWeightKg,
            Double remainingDeltaKg,
            double progressPercent,
            boolean targetReached,
            String guidance
    ) {}

    public record PersonalizedMealItemDto(
            UUID recipeId,
            String mealType,
            String mealLabel,
            String dishName,
            String category,
            int minutes,
            String imageUrl,
            String verificationStatus,
            Double estimatedCalories,
            Double estimatedProtein,
            Double estimatedCarb,
            Double estimatedFat,
            List<String> ingredientsPreview,
            boolean hasVerifiedImage,
            String reason
    ) {}

    public record HealthReportResponse(
            boolean configured,
            String period,
            String periodLabel,
            LocalDate fromDate,
            LocalDate toDate,
            BmiEvaluationDto bmi,
            HealthProfileDto profile,
            WeightSummaryDto filteredWeightSummary,
            List<WeightHistoryEntryDto> filteredWeightHistory,
            WeightGoalProgressDto goalProgress,
            double bmrKcal,
            double tdeeKcal,
            int recommendedDailyCalories,
            double recommendedProteinG,
            double recommendedCarbG,
            double recommendedFatG,
            String calorieNote,
            List<ActivityLogDto> activities,
            ActivitySummaryDto activitySummary,
            List<PersonalizedMealItemDto> dailyMenu,
            boolean safetyRestrictionActive,
            String safetyNotice
    ) {}
}
