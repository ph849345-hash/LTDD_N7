package vn.smartcook.fridge;

import java.nio.file.Path;
import java.time.Duration;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.recipe.RecipeImageService;

@RestController
@RequestMapping("/api/fridge/images")
public class FridgeImageController {
    private final RecipeImageService recipeImageService;

    @Autowired
    public FridgeImageController(@Autowired(required = false) RecipeImageService recipeImageService) {
        this.recipeImageService = recipeImageService;
    }

    @GetMapping("/{filename:.+}")
    public ResponseEntity<Resource> serveIngredientImage(@PathVariable String filename) {
        if (recipeImageService == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Dịch vụ ảnh nguyên liệu chưa sẵn sàng.");
        }
        Path file = recipeImageService.resolveIngredientImage(filename)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy ảnh nguyên liệu."));
        String contentType = RecipeImageService.resolveImageContentType(file, filename);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(contentType))
                .cacheControl(CacheControl.maxAge(Duration.ofDays(1)).cachePublic())
                .body(new FileSystemResource(file));
    }
}
