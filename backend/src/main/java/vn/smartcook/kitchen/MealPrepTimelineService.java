package vn.smartcook.kitchen;

import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.springframework.stereotype.Service;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.recipe.BuocNau;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;

/**
 * Trình tạo Timeline Nấu Cả Mâm Cơm (Multi-Dish Meal Prep Timeline):
 * Ghép các bước sơ chế, ướp/cắm cơm, hầm lâu và xào/luộc hoàn thiện theo thứ tự song song thông minh
 * để cả mâm cơm 2–5 món hoàn thành nóng hổi cùng lúc.
 */
@Service
public class MealPrepTimelineService {
    private static final Pattern DURATION_PATTERN = Pattern.compile("(\\d+)\\s*(?:[-–]\\s*\\d+\\s*)?(phut|tieng|gio)", Pattern.CASE_INSENSITIVE);

    private final CongThucRepository recipeRepo;

    public MealPrepTimelineService(CongThucRepository recipeRepo) {
        this.recipeRepo = recipeRepo;
    }

    public Map<String, Object> buildTimeline(List<UUID> recipeIds, int servings) {
        List<CongThuc> dishes = new ArrayList<>();
        if (recipeIds != null) {
            for (UUID id : recipeIds) {
                if (id != null) {
                    recipeRepo.findById(id).ifPresent(dishes::add);
                }
            }
        }
        if (dishes.isEmpty()) {
            return Map.of(
                    "dishes", List.of(),
                    "totalMinutes", 0,
                    "phases", List.of(),
                    "steps", List.of(),
                    "tips", List.of("Hãy chọn ít nhất 1 món trong thực đơn để tạo lịch trình nấu ăn.")
            );
        }

        List<PrepTask> prepTasks = new ArrayList<>();
        List<PrepTask> slowTasks = new ArrayList<>();
        List<PrepTask> activeCookTasks = new ArrayList<>();
        List<PrepTask> finishTasks = new ArrayList<>();

        for (CongThuc dish : dishes) {
            List<String> steps = dish.getSteps() != null
                    ? dish.getSteps().stream().map(BuocNau::getContent).toList()
                    : List.of();
            for (int i = 0; i < steps.size(); i++) {
                String text = steps.get(i);
                int mins = extractMinutes(text);
                String norm = FridgeController.normalizeName(text);
                boolean passiveLong = mins >= 12 || norm.contains("uop") || norm.contains("ham")
                        || norm.contains("kho ") || norm.contains("ninh") || norm.contains("hap ")
                        || norm.contains("nuong") || norm.contains("noi com");

                if (i == 0 || norm.contains("rua ") || norm.contains("so che") || norm.contains("cat ")
                        || norm.contains("thai ") || norm.contains("bam ") || norm.contains("uop")) {
                    prepTasks.add(new PrepTask(dish.getId().toString(), dish.getName(), text,
                            Math.max(3, Math.min(mins > 0 ? mins : 5, 15)), "Sơ chế & Chuẩn bị", passiveLong && norm.contains("uop")));
                } else if (i == steps.size() - 1 && (norm.contains("bay ") || norm.contains("don ")
                        || norm.contains("rac ") || norm.contains("thuong thuc") || norm.contains("tat bep"))) {
                    finishTasks.add(new PrepTask(dish.getId().toString(), dish.getName(), text,
                            Math.max(2, Math.min(mins > 0 ? mins : 3, 8)), "Hoàn thiện & Lên mâm", false));
                } else if (passiveLong) {
                    slowTasks.add(new PrepTask(dish.getId().toString(), dish.getName(), text,
                            Math.max(10, Math.min(mins > 0 ? mins : 15, 45)), "Nấu nền / Hầm / Nướng trước", true));
                } else {
                    activeCookTasks.add(new PrepTask(dish.getId().toString(), dish.getName(), text,
                            Math.max(3, Math.min(mins > 0 ? mins : 6, 15)), "Chế biến nhanh trên bếp", false));
                }
            }
        }

        List<PrepTask> ordered = new ArrayList<>();
        ordered.addAll(prepTasks);
        ordered.addAll(slowTasks);
        ordered.addAll(activeCookTasks);
        ordered.addAll(finishTasks);

        int cursorMinute = 0;
        int sequentialSum = 0;
        List<Map<String, Object>> stepDtos = new ArrayList<>(ordered.size());
        for (int i = 0; i < ordered.size(); i++) {
            PrepTask task = ordered.get(i);
            sequentialSum += task.durationMinutes();
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("index", i);
            m.put("recipeId", task.recipeId());
            m.put("dishName", task.dishName());
            m.put("phaseTitle", task.phaseTitle());
            m.put("instruction", task.instruction());
            m.put("startMinute", cursorMinute);
            m.put("durationMinutes", task.durationMinutes());
            m.put("isPassiveTimer", task.passiveTimer());
            stepDtos.add(m);
            // Tác vụ chạy ngầm (hầm/ướp/nồi cơm) có thể gối đầu với bước kế tiếp để tiết kiệm thời gian
            cursorMinute += task.passiveTimer() ? Math.max(2, task.durationMinutes() / 3) : task.durationMinutes();
        }

        int totalParallelMinutes = Math.max(cursorMinute, slowTasks.stream().mapToInt(PrepTask::durationMinutes).max().orElse(0));
        int savedMinutes = Math.max(0, sequentialSum - totalParallelMinutes);

        List<Map<String, Object>> dishDtos = dishes.stream().map(d -> Map.<String, Object>of(
                "id", d.getId().toString(),
                "name", d.getName(),
                "minutes", d.getMinutes(),
                "imageUrl", d.getImageUrl() != null ? d.getImageUrl() : ""
        )).toList();

        List<String> tips = new ArrayList<>();
        tips.add("Sơ chế toàn bộ rau củ trước khi xử lý thịt/cá để giữ thớt sạch và rút ngắn thời gian rửa lại.");
        if (!slowTasks.isEmpty()) {
            tips.add("Các món kho/hầm/ướp được đưa lên đầu kèm hẹn giờ chạy ngầm để bạn tranh thủ làm món xào/canh song song.");
        }
        tips.add("Các món xào & canh nóng đặt gần cuối để cả mâm cơm lên bàn cùng lúc vẫn nóng hổi.");

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("servings", Math.max(1, servings));
        res.put("dishes", dishDtos);
        res.put("totalMinutes", totalParallelMinutes);
        res.put("sequentialMinutes", sequentialSum);
        res.put("savedMinutes", savedMinutes);
        res.put("steps", stepDtos);
        res.put("tips", tips);
        return res;
    }

    private static int extractMinutes(String stepText) {
        String norm = FridgeController.normalizeName(stepText);
        Matcher m = DURATION_PATTERN.matcher(norm);
        if (!m.find()) return 0;
        try {
            int val = Integer.parseInt(m.group(1));
            String unit = m.group(2);
            if (unit != null && (unit.contains("tieng") || unit.contains("gio"))) {
                return val * 60;
            }
            return val;
        } catch (NumberFormatException e) {
            return 0;
        }
    }

    private record PrepTask(
            String recipeId,
            String dishName,
            String instruction,
            int durationMinutes,
            String phaseTitle,
            boolean passiveTimer
    ) { }
}
