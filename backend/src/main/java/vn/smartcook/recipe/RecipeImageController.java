package vn.smartcook.recipe;

import jakarta.servlet.http.HttpServletRequest;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;

/**
 * API quản lý, tải lên và kiểm duyệt AI Vision cho hình ảnh công thức SmartCook.
 * Bảo toàn phân quyền: không cho phép người dùng thường ghi đè ảnh đã xác minh của công thức chính thức.
 */
@RestController
@RequestMapping("/api/recipes")
public class RecipeImageController {
    private final CongThucRepository recipeRepo;
    private final TaiKhoanRepository accountRepo;
    private final RecipeImageCurationService curationService;

    public RecipeImageController(
            CongThucRepository recipeRepo,
            TaiKhoanRepository accountRepo,
            RecipeImageCurationService curationService
    ) {
        this.recipeRepo = recipeRepo;
        this.accountRepo = accountRepo;
        this.curationService = curationService;
    }

    @GetMapping("/{id}/images")
    public Map<String, Object> listRecipeImages(@PathVariable UUID id, HttpServletRequest request) {
        UUID viewerId = getAccountId(request);
        CongThuc recipe = recipeRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        if ("private".equalsIgnoreCase(recipe.getPrivacy())
                && (recipe.getAuthor() == null || !recipe.getAuthor().getId().equals(viewerId))) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Bạn không có quyền xem ảnh công thức riêng tư này.");
        }

        List<Map<String, Object>> images = curationService.toImageDtoList(id);
        return Map.of(
                "recipeId", id.toString(),
                "dishName", recipe.getName(),
                "verificationStatus", recipe.getVerificationStatus(),
                "primaryImageUrl", recipe.getImageUrl() != null ? recipe.getImageUrl() : "",
                "primaryThumbnailUrl", recipe.getThumbnailUrl() != null ? recipe.getThumbnailUrl() : "",
                "imageType", recipe.getImageType() != null ? recipe.getImageType() : "",
                "images", images
        );
    }

    @PostMapping(value = "/{id}/images/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public Map<String, Object> uploadAuthorRecipeImage(
            @PathVariable UUID id,
            @RequestParam("file") MultipartFile file,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập để tải ảnh công thức.");
        CongThuc recipe = recipeRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        if (recipe.getAuthor() == null || !recipe.getAuthor().getId().equals(accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                    "Chỉ tác giả của công thức mới có quyền tải ảnh lên cho công thức này.");
        }
        if (file == null || file.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng chọn tệp ảnh hợp lệ.");
        }
        String uploaderName = accountRepo.findById(accountId)
                .map(TaiKhoan::getFullName)
                .orElse("Đầu bếp SmartCook");
        try {
            RecipeImageCurationService.CurationResult result = curationService.verifyAndSaveUploadedImage(
                    recipe, file.getBytes(), file.getContentType(), uploaderName
            );
            return Map.of(
                    "result", result,
                    "images", curationService.toImageDtoList(id)
            );
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, e.getMessage());
        } catch (Exception e) {
            throw new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "Không thể xử lý ảnh: " + e.getMessage());
        }
    }

    @PostMapping("/{id}/images/{imageId}/primary")
    public Map<String, Object> selectPrimaryImage(
            @PathVariable UUID id,
            @PathVariable UUID imageId,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập.");
        CongThuc recipe = recipeRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        if (recipe.getAuthor() == null || !recipe.getAuthor().getId().equals(accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                    "Không được phép thay đổi ảnh đại diện của công thức hệ thống hoặc người dùng khác.");
        }
        try {
            AnhCongThuc primary = curationService.selectVerifiedImageAsPrimary(recipe, imageId);
            return Map.of("primaryImage", curationService.toImageDto(primary));
        } catch (IllegalArgumentException | IllegalStateException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, e.getMessage());
        }
    }

    @DeleteMapping("/{id}/images/{imageId}")
    @Transactional
    public Map<String, Object> deleteRecipeImage(
            @PathVariable UUID id,
            @PathVariable UUID imageId,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập.");
        CongThuc recipe = recipeRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));
        if (recipe.getAuthor() == null || !recipe.getAuthor().getId().equals(accountId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                    "Chỉ tác giả mới có quyền xóa ảnh công thức này.");
        }
        try {
            curationService.deleteSingleRecipeImage(recipe, imageId);
            return Map.of("deleted", true, "images", curationService.toImageDtoList(id));
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, e.getMessage());
        }
    }

    /**
     * Tìm kiếm + kiểm tra AI Vision (+ tạo ảnh AI dự phòng) cho công thức chưa có ảnh xác minh.
     * Nếu công thức đã có ảnh chính thức VERIFIED, chỉ chủ sở hữu mới được forceRefresh.
     */
    @PostMapping("/{id}/images/curate")
    public Map<String, Object> curateSingleRecipeImage(
            @PathVariable UUID id,
            @RequestParam(defaultValue = "false") boolean forceRefresh,
            @RequestParam(defaultValue = "true") boolean allowAi,
            HttpServletRequest request
    ) {
        UUID accountId = requireAccountId(request, "Vui lòng đăng nhập.");
        CongThuc recipe = recipeRepo.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy công thức."));

        boolean isOwner = recipe.getAuthor() != null && recipe.getAuthor().getId().equals(accountId);
        if (forceRefresh && !isOwner
                && RecipeImageCurationService.STATUS_VERIFIED.equalsIgnoreCase(recipe.getVerificationStatus())) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                    "Không thể ghi đè ảnh đã xác minh của công thức chính thức.");
        }

        RecipeImageCurationService.CurationResult result = curationService.curateRecipeImage(
                recipe, forceRefresh && isOwner, allowAi
        );
        return Map.of("result", result, "images", curationService.toImageDtoList(id));
    }

    @PostMapping("/images/curate-missing")
    public Map<String, Object> curateMissingImages(
            @RequestParam(defaultValue = "15") int limit,
            @RequestParam(defaultValue = "true") boolean allowAi,
            HttpServletRequest request
    ) {
        requireAccountId(request, "Vui lòng đăng nhập.");
        List<RecipeImageCurationService.CurationResult> results = curationService.curatePendingRecipes(limit, allowAi);
        return Map.of(
                "processedCount", results.size(),
                "results", results,
                "auditReport", curationService.buildAuditReport()
        );
    }

    @GetMapping("/images/audit-report")
    public Map<String, Object> getImageAuditReport() {
        return curationService.buildAuditReport();
    }

    private UUID getAccountId(HttpServletRequest request) {
        Object id = request.getAttribute("accountId");
        return (id instanceof UUID uuid) ? uuid : null;
    }

    private UUID requireAccountId(HttpServletRequest request, String message) {
        UUID id = getAccountId(request);
        if (id == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, message);
        }
        return id;
    }
}
