package vn.smartcook.kitchen;

import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.springframework.stereotype.Service;
import vn.smartcook.fridge.FridgeController;
import vn.smartcook.recipe.BuocNau;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;

/**
 * Trình tạo Timeline Nấu Cả Mâm Cơm (Multi-Dish Meal Prep Timeline) & Điều phối giờ ra món ngược (Reverse Timeline):
 * Ghép các bước sơ chế, ướp/cắm cơm, hầm lâu và xào/luộc hoàn thiện theo thứ tự song song thông minh
 * để cả mâm cơm 2–5 món hoàn thành nóng hổi cùng lúc tại giờ ăn mục tiêu.
 */
@Service
public class MealPrepTimelineService {
    private static final Pattern DURATION_PATTERN = Pattern.compile("(\\d+)\\s*(?:[-–]\\s*\\d+\\s*)?(phut|tieng|gio)", Pattern.CASE_INSENSITIVE);
    private static final DateTimeFormatter CLOCK_FMT = DateTimeFormatter.ofPattern("HH:mm");

    private final CongThucRepository recipeRepo;

    public MealPrepTimelineService(CongThucRepository recipeRepo) {
        this.recipeRepo = recipeRepo;
    }

    public Map<String, Object> buildTimeline(List<UUID> recipeIds, int servings) {
        return buildTimeline(recipeIds, servings, null);
    }

    public Map<String, Object> buildTimeline(List<UUID> recipeIds, int servings, String targetServeTimeRaw) {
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
                    "steps", List.of(),
                    "tips", List.of("Hãy chọn ít nhất 1 món trong thực đơn để tạo lịch trình nấu ăn.")
            );
        }

        LocalTime serveClock = parseServeClock(targetServeTimeRaw);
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
                            Math.max(3, Math.min(mins > 0 ? mins : 5, 15)), "Sơ chế & Chuẩn bị",
                            "Bàn sơ chế", passiveLong && norm.contains("uop")));
                } else if (i == steps.size() - 1 && (norm.contains("bay ") || norm.contains("don ")
                        || norm.contains("rac ") || norm.contains("thuong thuc") || norm.contains("tat bep"))) {
                    finishTasks.add(new PrepTask(dish.getId().toString(), dish.getName(), text,
                            Math.max(2, Math.min(mins > 0 ? mins : 3, 8)), "Hoàn thiện & Lên mâm",
                            "Ra mâm nóng", false));
                } else if (passiveLong) {
                    slowTasks.add(new PrepTask(dish.getId().toString(), dish.getName(), text,
                            Math.max(10, Math.min(mins > 0 ? mins : 15, 45)), "Nấu nền / Hầm / Nướng trước",
                            "Bếp 1 • Hầm/Kho", true));
                } else {
                    activeCookTasks.add(new PrepTask(dish.getId().toString(), dish.getName(), text,
                            Math.max(3, Math.min(mins > 0 ? mins : 6, 15)), "Chế biến nhanh trên bếp",
                            "Bếp 2 • Xào/Canh", false));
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
        List<int[]> rawOffsets = new ArrayList<>(ordered.size());
        for (PrepTask task : ordered) {
            sequentialSum += task.durationMinutes();
            int start = cursorMinute;
            int end = start + task.durationMinutes();
            rawOffsets.add(new int[]{start, end});
            cursorMinute += task.passiveTimer() ? Math.max(2, task.durationMinutes() / 3) : task.durationMinutes();
        }

        int maxEnd = rawOffsets.stream().mapToInt(a -> a[1]).max().orElse(0);
        int totalParallelMinutes = Math.max(cursorMinute, maxEnd);
        int savedMinutes = Math.max(0, sequentialSum - totalParallelMinutes);
        LocalTime startWallClock = serveClock != null ? serveClock.minusMinutes(totalParallelMinutes) : null;

        List<Map<String, Object>> stepDtos = new ArrayList<>(ordered.size());
        for (int i = 0; i < ordered.size(); i++) {
            PrepTask task = ordered.get(i);
            int start = rawOffsets.get(i)[0];
            int end = Math.min(totalParallelMinutes, rawOffsets.get(i)[1]);
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("index", i);
            m.put("recipeId", task.recipeId());
            m.put("dishName", task.dishName());
            m.put("phaseTitle", task.phaseTitle());
            m.put("station", task.station());
            m.put("instruction", task.instruction());
            m.put("startMinute", start);
            m.put("durationMinutes", task.durationMinutes());
            m.put("minutesBeforeServe", Math.max(0, totalParallelMinutes - start));
            m.put("isPassiveTimer", task.passiveTimer());
            if (startWallClock != null) {
                m.put("startClock", startWallClock.plusMinutes(start).format(CLOCK_FMT));
                m.put("endClock", startWallClock.plusMinutes(end).format(CLOCK_FMT));
            }
            stepDtos.add(m);
        }

        List<Map<String, Object>> dishDtos = dishes.stream().map(d -> Map.<String, Object>of(
                "id", d.getId().toString(),
                "name", d.getName(),
                "minutes", d.getMinutes(),
                "imageUrl", d.getImageUrl() != null ? d.getImageUrl() : ""
        )).toList();

        List<String> tips = new ArrayList<>();
        if (serveClock != null && startWallClock != null) {
            tips.add("Chế độ tính ngược: hãy vào bếp lúc " + startWallClock.format(CLOCK_FMT)
                    + " để cả " + dishes.size() + " món chín nóng đồng loạt đúng " + serveClock.format(CLOCK_FMT) + ".");
        }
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
        if (serveClock != null && startWallClock != null) {
            res.put("targetServeTime", serveClock.format(CLOCK_FMT));
            res.put("recommendedStartClock", startWallClock.format(CLOCK_FMT));
        }
        res.put("steps", stepDtos);
        res.put("tips", tips);
        return res;
    }

    private static LocalTime parseServeClock(String raw) {
        if (raw == null || raw.isBlank()) return null;
        try {
            String trimmed = raw.trim();
            if (trimmed.length() == 4 && trimmed.charAt(1) == ':') {
                trimmed = "0" + trimmed;
            }
            return LocalTime.parse(trimmed, CLOCK_FMT);
        } catch (Exception ignored) {
            return null;
        }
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
            String station,
            boolean passiveTimer
    ) { }
}
