package vn.smartcook.profile;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.community.BaiVietRepository;

class ProfileServiceTest {
    private TaiKhoanRepository accountRepo;
    private TheoDoiRepository followRepo;
    private BaiVietRepository postRepo;
    private ProfileService service;

    @BeforeEach
    void setUp() {
        accountRepo = mock(TaiKhoanRepository.class);
        followRepo = mock(TheoDoiRepository.class);
        postRepo = mock(BaiVietRepository.class);
        service = new ProfileService(accountRepo, followRepo, postRepo);
    }

    @Test
    void renameEnforcesSevenDayCooldownOnServer() {
        UUID userId = UUID.randomUUID();
        TaiKhoan user = new TaiKhoan();
        user.setId(userId);
        user.setFullName("Nguyễn Minh Anh");
        user.setActive(true);

        when(accountRepo.findById(userId)).thenReturn(Optional.of(user));
        when(accountRepo.save(any())).thenAnswer(inv -> inv.getArgument(0));

        // Lần đổi tên đầu tiên thành công & giữ nguyên dấu tiếng Việt
        Map<String, Object> first = service.renameDisplayName(userId, "Nguyễn Văn Phúc");
        assertEquals("Nguyễn Văn Phúc", first.get("fullName"));
        assertNotNull(user.getNextRenameAllowedAt());
        assertTrue(user.getNextRenameAllowedAt().isAfter(LocalDateTime.now().plusDays(6)));

        // Gọi API đổi tên lần thứ hai trong vòng 7 ngày phải bị từ chối ở Backend
        assertThrows(RenameCooldownException.class, () -> service.renameDisplayName(userId, "Đặng Thị Hồng"));
    }

    @Test
    void birthdayRejectsFutureDateAndRespectsPrivacyForOtherViewers() {
        UUID ownerId = UUID.randomUUID();
        UUID strangerId = UUID.randomUUID();
        TaiKhoan owner = new TaiKhoan();
        owner.setId(ownerId);
        owner.setFullName("Đặng Thị Hồng");
        owner.setEmail("hong@example.com");
        owner.setBirthday(LocalDate.of(1998, 10, 15));
        owner.setBirthdayVisibility("hidden");
        owner.setShowZodiac(true);
        owner.setActive(true);

        when(accountRepo.findById(ownerId)).thenReturn(Optional.of(owner));

        // Từ chối ngày sinh ở tương lai
        assertThrows(ResponseStatusException.class, () ->
                service.updateProfile(ownerId, Map.of("birthday", LocalDate.now().plusDays(2).toString())));

        // Người lạ không được xem email hay ngày sinh đầy đủ khi hidden
        Map<String, Object> publicView = service.getUserProfile(ownerId, strangerId);
        assertFalse(publicView.containsKey("email"));
        assertFalse(publicView.containsKey("birthday"));
        assertNull(publicView.get("publicBirthdayDisplay"));
        assertEquals("Thiên Bình", publicView.get("zodiacName"));
    }

    @Test
    void cannotFollowSelf() {
        UUID me = UUID.randomUUID();
        assertThrows(ResponseStatusException.class, () -> service.followUser(me, me));
    }

    @Test
    void updateProfileAndDtoNormalizeLocalhostAndNgrokMediaUrlsToPortablePaths() {
        UUID userId = UUID.randomUUID();
        TaiKhoan user = new TaiKhoan();
        user.setId(userId);
        user.setFullName("Nguyễn Hoàng Phúc");
        user.setActive(true);

        when(accountRepo.findById(userId)).thenReturn(Optional.of(user));
        when(accountRepo.save(any())).thenAnswer(inv -> inv.getArgument(0));

        Map<String, Object> updated = service.updateProfile(userId, Map.of(
                "avatarUrl", "http://localhost:8081/api/community/media/avatar-1.png",
                "coverUrl", "https://old-tunnel.ngrok-free.app/api/community/media/cover-1.jpg"
        ));

        assertEquals("/api/community/media/avatar-1.png", user.getAvatarUrl());
        assertEquals("/api/community/media/cover-1.jpg", user.getCoverUrl());
        assertEquals("/api/community/media/avatar-1.png", updated.get("avatarUrl"));
        assertEquals("/api/community/media/cover-1.jpg", updated.get("coverUrl"));
    }
}
