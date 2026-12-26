package vn.smartcook.mealplan;

import jakarta.servlet.http.HttpServletRequest;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.mealplan.MealPlanService.PlanGenerationRequest;
import vn.smartcook.mealplan.MealPlanService.SlotSwapRequest;

@RestController
@RequestMapping("/api/meal-plans")
public class MealPlanController {
    private final MealPlanService mealPlanService;

    public MealPlanController(MealPlanService mealPlanService) {
        this.mealPlanService = mealPlanService;
    }

    @GetMapping("/active")
    public Map<String, Object> getActivePlan(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate weekStart,
            HttpServletRequest request
    ) {
        return mealPlanService.getActivePlan(accountId(request), weekStart);
    }

    @GetMapping("/week")
    public Map<String, Object> getPlanByWeek(
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate weekStart,
            HttpServletRequest request
    ) {
        return mealPlanService.getActivePlan(accountId(request), weekStart);
    }

    @GetMapping
    public Map<String, Object> listPlans(HttpServletRequest request) {
        return Map.of("plans", mealPlanService.listPlans(accountId(request)));
    }

    @PostMapping("/generate")
    public Map<String, Object> generateDraft(
            @RequestBody(required = false) PlanGenerationRequest body,
            HttpServletRequest request
    ) {
        return Map.of("plan", mealPlanService.generateDraftPlan(accountId(request), body));
    }

    @PostMapping("/generate-slot")
    public Map<String, Object> generateSlot(
            @RequestBody(required = false) SlotSwapRequest body,
            HttpServletRequest request
    ) {
        return mealPlanService.generateSingleSlot(accountId(request), body);
    }

    @RequestMapping(method = {RequestMethod.POST, RequestMethod.PUT})
    @ResponseStatus(HttpStatus.OK)
    public Map<String, Object> savePlan(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        return mealPlanService.savePlan(accountId(request), body);
    }

    @PostMapping("/{planId}/slots")
    public Map<String, Object> addSlot(
            @PathVariable UUID planId,
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        return mealPlanService.addSlot(accountId(request), planId, body);
    }

    @PatchMapping("/{planId}/slots/{slotId}")
    public Map<String, Object> updateSlot(
            @PathVariable UUID planId,
            @PathVariable UUID slotId,
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        return mealPlanService.updateSlot(accountId(request), planId, slotId, body);
    }

    @DeleteMapping("/{planId}/slots/{slotId}")
    public Map<String, Object> deleteSlot(
            @PathVariable UUID planId,
            @PathVariable UUID slotId,
            HttpServletRequest request
    ) {
        return mealPlanService.deleteSlot(accountId(request), planId, slotId);
    }

    @PostMapping("/{planId}/sync-shopping")
    public Map<String, Object> syncToShopping(
            @PathVariable UUID planId,
            @RequestParam(defaultValue = "true") boolean deductFridge,
            HttpServletRequest request
    ) {
        return mealPlanService.syncToShopping(accountId(request), planId, deductFridge);
    }

    private UUID accountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Phiên đăng nhập không hợp lệ.");
    }
}
