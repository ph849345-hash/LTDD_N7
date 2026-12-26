package vn.smartcook.learning;

import jakarta.servlet.http.HttpServletRequest;
import java.nio.file.Path;
import java.time.Duration;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.recipe.RecipeImageService;

@RestController
@RequestMapping("/api")
public class LearningController {
    private final LearningAndProgressionService service;
    private RecipeImageService recipeImageService;
    private LessonImageCurationService lessonImageCurationService;

    public LearningController(LearningAndProgressionService service) {
        this.service = service;
    }

    @Autowired(required = false)
    public void setRecipeImageService(RecipeImageService recipeImageService) {
        this.recipeImageService = recipeImageService;
    }

    @Autowired(required = false)
    public void setLessonImageCurationService(LessonImageCurationService lessonImageCurationService) {
        this.lessonImageCurationService = lessonImageCurationService;
    }

    @GetMapping("/learning/overview")
    public Map<String, Object> getOverview(HttpServletRequest request) {
        return service.getLearningOverview(accountId(request));
    }

    @PostMapping("/learning/check-in")
    public Map<String, Object> checkIn(HttpServletRequest request) {
        return service.checkInDaily(accountId(request));
    }

    @PostMapping("/learning/lessons/{lessonId}/complete")
    public Map<String, Object> completeLesson(@PathVariable UUID lessonId, HttpServletRequest request) {
        return service.completeLesson(accountId(request), lessonId);
    }

    @GetMapping("/learning/quiz")
    public Map<String, Object> getQuiz(@RequestParam(required = false) String topicCode) {
        return Map.of("questions", service.getQuizQuestions(topicCode));
    }

    @PostMapping("/learning/quiz/submit")
    public Map<String, Object> submitQuiz(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        Object rawAnswers = body != null ? body.get("answers") : null;
        if (!(rawAnswers instanceof Map<?, ?> map)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu dữ liệu câu trả lời trắc nghiệm.");
        }
        Map<String, Integer> parsed = new LinkedHashMap<>();
        for (Map.Entry<?, ?> e : map.entrySet()) {
            if (e.getKey() != null && e.getValue() instanceof Number n) {
                parsed.put(e.getKey().toString(), n.intValue());
            }
        }
        return service.submitQuizAnswers(accountId(request), parsed);
    }

    @PostMapping("/themes/unlock/{seasonKey}")
    public Map<String, Object> unlockTheme(@PathVariable String seasonKey, HttpServletRequest request) {
        return service.unlockTheme(accountId(request), seasonKey);
    }

    @GetMapping("/learning/images/{filename:.+}")
    public ResponseEntity<Resource> serveLessonImage(@PathVariable String filename) {
        if (recipeImageService == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Dịch vụ ảnh chưa sẵn sàng.");
        }
        Path file = recipeImageService.resolveLessonImage(filename)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy ảnh bài học."));
        String contentType = RecipeImageService.resolveImageContentType(file, filename);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(contentType))
                .cacheControl(CacheControl.maxAge(Duration.ofDays(1)).cachePublic())
                .body(new FileSystemResource(file));
    }

    @PostMapping("/learning/images/curate-missing")
    public Map<String, Object> curateMissingLessonImages(
            @RequestParam(defaultValue = "false") boolean forceRefresh,
            HttpServletRequest request
    ) {
        accountId(request);
        if (lessonImageCurationService == null) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Chưa cấu hình dịch vụ kiểm duyệt ảnh bài học.");
        }
        return lessonImageCurationService.curateMissingLessonImages(forceRefresh);
    }

    private UUID accountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        if (id instanceof UUID uuid) return uuid;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Phiên đăng nhập không hợp lệ.");
    }
}
