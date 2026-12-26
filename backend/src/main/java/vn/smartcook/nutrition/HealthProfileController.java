package vn.smartcook.nutrition;

import jakarta.servlet.http.HttpServletRequest;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.nutrition.NutritionHealthDtos.*;

/**
 * REST API cho Hồ sơ sức khỏe cá nhân, tính chỉ số BMI và lịch sử thay đổi cân nặng (Giai đoạn 1).
 * Mọi endpoint đều yêu cầu Bearer token qua TokenAuthFilter và chỉ truy cập dữ liệu của chính accountId.
 */
@RestController
@RequestMapping("/api/nutrition")
public class HealthProfileController {
    private final HealthProfileService service;

    public HealthProfileController(HealthProfileService service) {
        this.service = service;
    }

    @GetMapping("/health-profile")
    public HealthOverviewResponse getHealthProfile(HttpServletRequest request) {
        return service.getHealthOverview(requireAccountId(request));
    }

    @PutMapping("/health-profile")
    public HealthOverviewResponse saveHealthProfile(
            @RequestBody HealthProfileRequest body,
            HttpServletRequest request
    ) {
        return service.saveHealthProfile(requireAccountId(request), body);
    }

    @PostMapping("/bmi/calculate")
    public BmiEvaluationDto calculateBmi(
            @RequestBody BmiCalculateRequest body,
            HttpServletRequest request
    ) {
        requireAccountId(request);
        if (body == null || body.age() == null || body.heightCm() == null || body.weightKg() == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập đầy đủ tuổi, chiều cao và cân nặng.");
        }
        return service.evaluateBmi(body.weightKg(), body.heightCm(), body.age());
    }

    @GetMapping("/weight-history")
    public Map<String, Object> listWeightHistory(
            @RequestParam(defaultValue = "all") String period,
            HttpServletRequest request
    ) {
        UUID uid = requireAccountId(request);
        var entries = service.listWeightHistory(uid, period);
        var summary = service.summarizeEntries(entries);
        return Map.of(
                "entries", entries,
                "summary", summary,
                "period", period,
                "total", entries.size()
        );
    }

    @PostMapping("/weight-history")
    @ResponseStatus(HttpStatus.CREATED)
    public HealthOverviewResponse addWeightEntry(
            @RequestBody WeightEntryRequest body,
            HttpServletRequest request
    ) {
        return service.addWeightEntry(requireAccountId(request), body);
    }

    @DeleteMapping("/weight-history/{id}")
    public HealthOverviewResponse deleteWeightEntry(
            @PathVariable UUID id,
            HttpServletRequest request
    ) {
        return service.deleteWeightEntry(requireAccountId(request), id);
    }

    @GetMapping("/activities")
    public Map<String, Object> listActivities(
            @RequestParam(defaultValue = "30d") String period,
            HttpServletRequest request
    ) {
        UUID uid = requireAccountId(request);
        var list = service.listActivities(uid, period);
        return Map.of(
                "activities", list,
                "summary", service.summarizeActivities(list),
                "period", period,
                "total", list.size()
        );
    }

    @PostMapping("/activities")
    @ResponseStatus(HttpStatus.CREATED)
    public Map<String, Object> addActivity(
            @RequestBody ActivityLogRequest body,
            @RequestParam(defaultValue = "30d") String period,
            HttpServletRequest request
    ) {
        UUID uid = requireAccountId(request);
        var created = service.addActivity(uid, body);
        var list = service.listActivities(uid, period);
        return Map.of(
                "entry", created,
                "activities", list,
                "summary", service.summarizeActivities(list),
                "message", "Đã ghi nhận hoạt động " + created.activityLabel() + " (" + created.durationMinutes() + " phút)."
        );
    }

    @DeleteMapping("/activities/{id}")
    public Map<String, Object> deleteActivity(
            @PathVariable UUID id,
            @RequestParam(defaultValue = "30d") String period,
            HttpServletRequest request
    ) {
        UUID uid = requireAccountId(request);
        service.deleteActivity(uid, id);
        var list = service.listActivities(uid, period);
        return Map.of(
                "deleted", true,
                "activities", list,
                "summary", service.summarizeActivities(list),
                "message", "Đã xóa nhật ký hoạt động."
        );
    }

    @GetMapping("/health-report")
    public HealthReportResponse getHealthReport(
            @RequestParam(defaultValue = "30d") String period,
            HttpServletRequest request
    ) {
        return service.getHealthReport(requireAccountId(request), period);
    }

    private UUID requireAccountId(HttpServletRequest request) {
        UUID id = (UUID) request.getAttribute("accountId");
        if (id == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Bạn cần đăng nhập để truy cập hồ sơ sức khỏe cá nhân.");
        }
        return id;
    }
}
