package vn.smartcook.community;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.profile.TheoDoiNguoiDung;
import vn.smartcook.profile.TheoDoiRepository;
import vn.smartcook.recipe.CongThuc;
import vn.smartcook.recipe.CongThucRepository;
import vn.smartcook.recipe.YeuThichCongThuc;
import vn.smartcook.recipe.YeuThichRepository;

/**
 * Bộ khởi tạo idempotent cho hệ thống tài khoản mẫu cộng đồng ẩm thực SmartCook:
 * - 5 Đầu bếp chuyên môn (Món Việt, Gia đình, Healthy, Làm bánh, Món chay)
 * - 5 Thành viên yêu nấu ăn đa dạng (lộ trình bình dân, khám phá món mới, mới học nấu...)
 * - Quan hệ theo dõi thật (theo_doi_nguoi_dung), liên kết tác giả công thức,
 *   bài viết đa dạng kèm ảnh món xác thực, lượt thích & bình luận chân thực.
 * Tuyệt đối không ghi đè dữ liệu người dùng thật và không sinh trùng khi restart.
 */
@Component
public class CommunitySeedService {
    private static final Logger log = LoggerFactory.getLogger(CommunitySeedService.class);

    public static final UUID CHEF_MINH_ANH = UUID.fromString("10000000-0000-4000-a000-000000000001");
    public static final UUID CHEF_HOANG_NAM = UUID.fromString("10000000-0000-4000-a000-000000000002");
    public static final UUID CHEF_THU_HA = UUID.fromString("10000000-0000-4000-a000-000000000003");
    public static final UUID CHEF_QUOC_BAO = UUID.fromString("10000000-0000-4000-a000-000000000004");
    public static final UUID CHEF_NGOC_LINH = UUID.fromString("10000000-0000-4000-a000-000000000005");

    public static final UUID MEMBER_KHANH_VY = UUID.fromString("10000000-0000-4000-a000-000000000006");
    public static final UUID MEMBER_DUC_MINH = UUID.fromString("10000000-0000-4000-a000-000000000007");
    public static final UUID MEMBER_THAO_NHI = UUID.fromString("10000000-0000-4000-a000-000000000008");
    public static final UUID MEMBER_GIA_HAN = UUID.fromString("10000000-0000-4000-a000-000000000009");
    public static final UUID MEMBER_THANH_DAT = UUID.fromString("10000000-0000-4000-a000-000000000010");

    private final TaiKhoanRepository accountRepo;
    private final TheoDoiRepository followRepo;
    private final BaiVietRepository postRepo;
    private final BinhLuanRepository commentRepo;
    private final LuotThichRepository likeRepo;
    private final CongThucRepository recipeRepo;
    private final YeuThichRepository favoriteRepo;
    private final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder();

    public CommunitySeedService(
            TaiKhoanRepository accountRepo,
            TheoDoiRepository followRepo,
            BaiVietRepository postRepo,
            BinhLuanRepository commentRepo,
            LuotThichRepository likeRepo,
            CongThucRepository recipeRepo,
            YeuThichRepository favoriteRepo
    ) {
        this.accountRepo = accountRepo;
        this.followRepo = followRepo;
        this.postRepo = postRepo;
        this.commentRepo = commentRepo;
        this.likeRepo = likeRepo;
        this.recipeRepo = recipeRepo;
        this.favoriteRepo = favoriteRepo;
    }

    @EventListener(ApplicationReadyEvent.class)
    @Transactional
    public void seedOnStartup() {
        try {
            seedCommunityIfNeeded();
        } catch (Exception e) {
            log.warn("Skipped optional community demo seed cleanly: {}", e.getMessage());
        }
    }

    @Transactional
    public void seedCommunityIfNeeded() {
        Map<UUID, TaiKhoan> personas = new LinkedHashMap<>();
        personas.put(CHEF_MINH_ANH, ensurePersona(
                CHEF_MINH_ANH, "Nguyễn Minh Anh", "chef_minhanh",
                "Đầu bếp món Việt truyền thống • Đam mê cơm nhà đậm vị từ kỹ thuật thắng nước màu, kho tộ và mẹo bếp Việt chuẩn vị.",
                "assets/images/avatars/chef_minh_anh.jpg",
                "assets/images/banners/home_hero.jpg",
                "CHEF", "Món Việt truyền thống", "Đầu bếp món Việt", "chef",
                LocalDate.of(1996, 4, 18), 45
        ));
        personas.put(CHEF_HOANG_NAM, ensurePersona(
                CHEF_HOANG_NAM, "Trần Hoàng Nam", "bep_hoangnam",
                "Đầu bếp món ăn gia đình • Chuyên thực đơn 3 món gọn nhẹ, đủ chất và tiết kiệm thời gian cho gia đình bận rộn.",
                "assets/images/avatars/chef_hoang_nam.jpg",
                "assets/images/banners/autumn_banner.jpg",
                "CHEF", "Món ăn gia đình", "Đầu bếp gia đình", "family",
                LocalDate.of(1990, 9, 5), 40
        ));
        personas.put(CHEF_THU_HA, ensurePersona(
                CHEF_THU_HA, "Lê Thu Hà", "thuha_healthy",
                "Chuyên gia món ăn lành mạnh & Eat Clean • Chia sẻ cách giữ vị ngon tự nhiên với ít dầu mỡ và cân bằng đạm - xơ.",
                "assets/images/avatars/chef_thu_ha.jpg",
                "assets/images/banners/summer_banner.jpg",
                "CHEF", "Món ăn healthy", "Chuyên gia Healthy", "healthy",
                LocalDate.of(1998, 2, 12), 36
        ));
        personas.put(CHEF_QUOC_BAO, ensurePersona(
                CHEF_QUOC_BAO, "Phạm Quốc Bảo", "quocbao_bakery",
                "Đầu bếp bánh & món tráng miệng • Hướng dẫn cân đong chuẩn xác, làm bánh flan, pancake và chè Việt ít ngọt.",
                "assets/images/avatars/chef_quoc_bao.jpg",
                "assets/images/banners/food_hero.jpg",
                "CHEF", "Làm bánh & tráng miệng", "Đầu bếp bánh", "bakery",
                LocalDate.of(1993, 11, 22), 32
        ));
        personas.put(CHEF_NGOC_LINH, ensurePersona(
                CHEF_NGOC_LINH, "Võ Ngọc Linh", "ngoclinh_chay",
                "Đầu bếp ẩm thực chay • Tôn vinh vị ngọt thanh từ nước dùng rau củ, nấm hương và các món đậu hũ sáng tạo.",
                "assets/images/avatars/chef_ngoc_linh.jpg",
                "assets/images/banners/spring_banner.jpg",
                "CHEF", "Ẩm thực chay", "Đầu bếp món chay", "vegetarian",
                LocalDate.of(1995, 7, 8), 28
        ));

        personas.put(MEMBER_KHANH_VY, ensurePersona(
                MEMBER_KHANH_VY, "Nguyễn Khánh Vy", "khanhvy_homecook",
                "Yêu thích nấu ăn tại nhà • Mê bày mâm cơm gia đình cuối tuần và sưu tầm công thức dễ nấu cho người đi làm.",
                "assets/images/avatars/member_khanh_vy.jpg",
                "assets/images/banners/spring_banner.jpg",
                "MEMBER", "Món ăn gia đình", "Yêu nấu ăn", "family",
                LocalDate.of(1999, 5, 14), 22
        ));
        personas.put(MEMBER_DUC_MINH, ensurePersona(
                MEMBER_DUC_MINH, "Trần Đức Minh", "ducminh_explorer",
                "Người thích khám phá món mới • Thử thách nấu món đặc sản 3 miền mỗi dịp cuối tuần.",
                "assets/images/avatars/member_duc_minh.jpg",
                "assets/images/banners/winter_banner.jpg",
                "MEMBER", "Khám phá món mới", "Khám phá ẩm thực", "home_cook",
                LocalDate.of(1996, 12, 2), 18
        ));
        personas.put(MEMBER_THAO_NHI, ensurePersona(
                MEMBER_THAO_NHI, "Phạm Thảo Nhi", "thaonhi_tapnau",
                "Người mới học nấu ăn • Đang tập tành từ những món chiên, canh đơn giản và hay hỏi mẹo từ các đầu bếp!",
                "assets/images/avatars/member_thao_nhi.jpg",
                "assets/images/banners/summer_banner.jpg",
                "BEGINNER", "Người mới học nấu ăn", "Người mới học nấu", "beginner",
                LocalDate.of(2004, 3, 25), 14
        ));
        personas.put(MEMBER_GIA_HAN, ensurePersona(
                MEMBER_GIA_HAN, "Lê Gia Hân", "giahan_sweet",
                "Yêu thích làm bánh • Thích làm bánh flan, pancake và đồ tráng miệng ít ngọt tại gian bếp nhỏ.",
                "assets/images/avatars/member_gia_han.jpg",
                "assets/images/banners/food_hero.jpg",
                "MEMBER", "Yêu thích làm bánh", "Tín đồ làm bánh", "bakery",
                LocalDate.of(2001, 8, 9), 11
        ));
        personas.put(MEMBER_THANH_DAT, ensurePersona(
                MEMBER_THANH_DAT, "Đặng Thành Đạt", "thanhdat_bepnha",
                "Chia sẻ các bữa ăn gia đình • Cuối tuần vào bếp nấu lẩu hoặc món nướng sum họp cùng vợ con.",
                "assets/images/avatars/member_thanh_dat.jpg",
                "assets/images/banners/autumn_banner.jpg",
                "MEMBER", "Bữa ăn gia đình", "Đầu bếp tại gia", "family",
                LocalDate.of(1985, 6, 19), 9
        ));

        // 2. Liên kết công thức thư viện chính thức với đầu bếp tương ứng (chỉ gắn khi author đang NULL)
        Map<String, CongThuc> recipesByNormName = indexRecipesByNormName();
        assignChefAuthorToRecipes(recipesByNormName, personas.get(CHEF_MINH_ANH), List.of(
                "Cá kho tộ", "Phở bò", "Canh cần ô cá thác lác", "Bánh xèo", "Canh cần ô nấu thịt bằm"
        ));
        assignChefAuthorToRecipes(recipesByNormName, personas.get(CHEF_HOANG_NAM), List.of(
                "Gà chiên nước mắm", "Thịt kho tộ", "Sườn non xào chua ngọt", "Cơm gà áp chảo", "Canh bí xanh nấu tôm"
        ));
        assignChefAuthorToRecipes(recipesByNormName, personas.get(CHEF_THU_HA), List.of(
                "Cá hồi sốt mật ong", "Bún gà trộn thanh mát", "Salad bơ trứng lòng đào", "Cơm gà nướng chanh"
        ));
        assignChefAuthorToRecipes(recipesByNormName, personas.get(CHEF_QUOC_BAO), List.of(
                "Bánh flan truyền thống", "Bánh pancake trái cây", "Bánh mì thịt nướng rau củ", "Chè ba màu"
        ));
        assignChefAuthorToRecipes(recipesByNormName, personas.get(CHEF_NGOC_LINH), List.of(
                "Đậu hũ sốt cà chua", "Canh cần ô đậu hũ nấm chay", "Canh cà chua đậu hũ nấm chay", "Cải xanh xào tỏi", "Súp nấm kem"
        ));

        // 3. Khởi tạo quan hệ theo dõi thực tế (Mỗi thành viên thường có 3-4 người theo dõi, đầu bếp có 5-7)
        seedFollowGraph();

        // 4. Lưu công thức yêu thích thực tế cho nhóm thành viên yêu nấu ăn
        seedMemberFavorites(recipesByNormName);

        // 5. Khởi tạo 27 bài viết đa dạng + lượt thích & bình luận liên kết thực tế
        seedCommunityPostsAndInteractions(personas, recipesByNormName);
    }

    private TaiKhoan ensurePersona(
            UUID id,
            String fullName,
            String username,
            String bio,
            String avatarUrl,
            String coverUrl,
            String role,
            String specialty,
            String roleBadge,
            String specialtyGroup,
            LocalDate birthday,
            int daysAgoJoined
    ) {
        Optional<TaiKhoan> existing = accountRepo.findById(id);
        if (existing.isPresent()) {
            TaiKhoan tk = existing.get();
            if (tk.getAvatarUrl() == null || !tk.getAvatarUrl().equals(avatarUrl)) {
                tk.setAvatarUrl(avatarUrl);
            }
            if (tk.getCoverUrl() == null) tk.setCoverUrl(coverUrl);
            tk.setCommunityRole(role);
            tk.setSpecialty(specialty);
            tk.setRoleBadge(roleBadge);
            tk.setSpecialtyGroup(specialtyGroup);
            tk.setDemo(true);
            tk.setDiscoverable(true);
            tk.setActive(true);
            return accountRepo.save(tk);
        }

        // Tránh xung đột nếu DB đã có username/email trùng
        if (accountRepo.existsByUsernameIgnoreCase(username)) {
            return accountRepo.findByUsernameIgnoreCase(username).orElseThrow();
        }

        TaiKhoan tk = new TaiKhoan();
        tk.setId(id);
        tk.setFullName(fullName);
        tk.setUsername(username);
        tk.setEmail("demo." + username + "@smartcook.local");
        tk.setPasswordHash(encoder.encode("DemoLocked#" + id));
        tk.setAvatarUrl(avatarUrl);
        tk.setCoverUrl(coverUrl);
        tk.setBio(bio);
        tk.setBirthday(birthday);
        tk.setBirthdayVisibility("day_month");
        tk.setShowZodiac(true);
        tk.setDiscoverable(true);
        tk.setActive(true);
        tk.setCommunityRole(role);
        tk.setSpecialty(specialty);
        tk.setRoleBadge(roleBadge);
        tk.setSpecialtyGroup(specialtyGroup);
        tk.setDemo(true);
        tk.setCreatedAt(LocalDateTime.now().minusDays(daysAgoJoined));
        return accountRepo.save(tk);
    }

    private void seedFollowGraph() {
        // Đầu bếp Minh Anh: 7 người theo dõi
        followPairs(CHEF_MINH_ANH, List.of(
                CHEF_HOANG_NAM, CHEF_THU_HA, MEMBER_KHANH_VY, MEMBER_DUC_MINH,
                MEMBER_THAO_NHI, MEMBER_GIA_HAN, MEMBER_THANH_DAT
        ));
        // Đầu bếp Hoàng Nam: 6 người theo dõi
        followPairs(CHEF_HOANG_NAM, List.of(
                CHEF_MINH_ANH, CHEF_NGOC_LINH, MEMBER_KHANH_VY,
                MEMBER_DUC_MINH, MEMBER_THAO_NHI, MEMBER_THANH_DAT
        ));
        // Chuyên gia Thu Hà: 6 người theo dõi
        followPairs(CHEF_THU_HA, List.of(
                CHEF_MINH_ANH, CHEF_NGOC_LINH, MEMBER_KHANH_VY,
                MEMBER_THAO_NHI, MEMBER_GIA_HAN, MEMBER_THANH_DAT
        ));
        // Đầu bếp Quốc Bảo: 5 người theo dõi
        followPairs(CHEF_QUOC_BAO, List.of(
                CHEF_MINH_ANH, CHEF_THU_HA, MEMBER_KHANH_VY, MEMBER_GIA_HAN, MEMBER_THAO_NHI
        ));
        // Đầu bếp Ngọc Linh: 5 người theo dõi
        followPairs(CHEF_NGOC_LINH, List.of(
                CHEF_MINH_ANH, CHEF_HOANG_NAM, CHEF_THU_HA, MEMBER_KHANH_VY, MEMBER_DUC_MINH
        ));

        // Thành viên bình thường: mỗi người đúng 3-4 người theo dõi thật trong DB
        followPairs(MEMBER_KHANH_VY, List.of(CHEF_MINH_ANH, CHEF_HOANG_NAM, MEMBER_DUC_MINH, MEMBER_GIA_HAN)); // 4
        followPairs(MEMBER_DUC_MINH, List.of(CHEF_MINH_ANH, MEMBER_KHANH_VY, MEMBER_THANH_DAT)); // 3
        followPairs(MEMBER_THAO_NHI, List.of(CHEF_MINH_ANH, CHEF_QUOC_BAO, MEMBER_KHANH_VY, MEMBER_GIA_HAN)); // 4
        followPairs(MEMBER_GIA_HAN, List.of(CHEF_QUOC_BAO, MEMBER_KHANH_VY, MEMBER_THAO_NHI)); // 3
        followPairs(MEMBER_THANH_DAT, List.of(CHEF_HOANG_NAM, MEMBER_KHANH_VY, MEMBER_DUC_MINH)); // 3
    }

    private void followPairs(UUID targetUserId, List<UUID> followerIds) {
        if (!accountRepo.existsById(targetUserId)) return;
        for (UUID fid : followerIds) {
            if (!fid.equals(targetUserId) && accountRepo.existsById(fid)
                    && !followRepo.existsByIdFollowerIdAndIdFollowingId(fid, targetUserId)) {
                followRepo.save(new TheoDoiNguoiDung(fid, targetUserId));
            }
        }
    }

    private void seedMemberFavorites(Map<String, CongThuc> recipesByNormName) {
        linkFav(MEMBER_KHANH_VY, recipesByNormName, List.of("Cá kho tộ", "Sườn non xào chua ngọt", "Canh bí xanh nấu tôm"));
        linkFav(MEMBER_DUC_MINH, recipesByNormName, List.of("Phở bò", "Cơm gà áp chảo", "Gà chiên nước mắm"));
        linkFav(MEMBER_THAO_NHI, recipesByNormName, List.of("Trứng sốt cà chua", "Canh cần ô nấu thịt bằm", "Bánh pancake trái cây"));
        linkFav(MEMBER_GIA_HAN, recipesByNormName, List.of("Bánh flan truyền thống", "Bánh pancake trái cây", "Salad bơ trứng lòng đào"));
        linkFav(MEMBER_THANH_DAT, recipesByNormName, List.of("Lẩu Thái Tom Yum hải sản chua cay", "Thịt nướng BBQ kiểu Việt", "Cá kho tộ"));
    }

    private void linkFav(UUID accountId, Map<String, CongThuc> recipesByNormName, List<String> dishNames) {
        if (!accountRepo.existsById(accountId)) return;
        for (String name : dishNames) {
            CongThuc rec = recipesByNormName.get(normalize(name));
            if (rec != null && !favoriteRepo.existsByAccountIdAndRecipeId(accountId, rec.getId())) {
                favoriteRepo.save(new YeuThichCongThuc(accountId, rec.getId()));
            }
        }
    }

    private void seedCommunityPostsAndInteractions(
            Map<UUID, TaiKhoan> personas,
            Map<String, CongThuc> recipesByNormName
    ) {
        // --- ĐẦU BẾP 1: NGUYỄN MINH ANH (4 bài) ---
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000001"),
                personas.get(CHEF_MINH_ANH), "recipe",
                "Cá kho tộ chuẩn vị cơm nhà",
                "Món cá kho tộ là món ăn quen thuộc trong bữa cơm Việt. Bí quyết để cá đậm vị, chắc thịt mà không tanh là xát muối rửa sạch nhớt, thắng nước màu cánh gián vừa tới, ướp cá đủ 25 phút rồi kho riu riu lửa nhỏ không đậy nắp ở 10 phút cuối để nước sốt sánh óng.",
                "Cá kho tộ", "assets/images/recipes/ca_kho.jpg",
                recipesByNormName, List.of(CHEF_HOANG_NAM, MEMBER_KHANH_VY, MEMBER_DUC_MINH, MEMBER_THAO_NHI, MEMBER_THANH_DAT),
                List.of(
                        new CommentSeed("30000000-0000-4000-c000-000000000001", personas.get(MEMBER_THAO_NHI), "Cô Minh Anh ơi, lúc thắng nước màu em hay bị đắng nhẹ thì hạ lửa lúc nào chuẩn ạ?"),
                        new CommentSeed("30000000-0000-4000-c000-000000000002", personas.get(CHEF_MINH_ANH), "Ngay khi đường chuyển màu nâu hổ phách và nổi bọt lăn tăn là em nhấc chảo khỏi bếp rồi cho nước ấm vào liền nhé!")
                )
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000002"),
                personas.get(CHEF_MINH_ANH), "post",
                "Bánh xèo cuối tuần giòn rụm lâu không bị ỉu",
                "Buổi sáng cuối tuần thử làm một phần bánh xèo giòn rụm cho cả nhà. Để bánh giòn lâu, cần kiểm soát lượng nước trong bột (thêm chút nước cốt dừa và nửa lon soda nhẹ hoặc bia) cùng chảo gang thật nóng trước khi láng một lớp bột mỏng đều.",
                "Bánh xèo", "assets/images/recipes/banh_xeo.jpg",
                recipesByNormName, List.of(MEMBER_KHANH_VY, MEMBER_DUC_MINH, MEMBER_GIA_HAN),
                List.of(new CommentSeed("30000000-0000-4000-c000-000000000003", personas.get(MEMBER_DUC_MINH), "Em áp dụng mẹo để chảo nóng rẫy mới đổ bột, viền bánh giòn tan tới chiều luôn!"))
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000003"),
                personas.get(CHEF_MINH_ANH), "post",
                "3 mẹo giúp rau luộc giữ màu xanh đẹp mắt",
                "Nhiều bạn hỏi vì sao luộc rau cải hay rau muống hay bị thâm vàng:\n1. Đợi nước sôi bùng mới thả rau cùng 1/3 muỗng cà phê muối.\n2. Luộc lửa lớn và KHÔNG đậy vung để axit tự nhiên bay hơi.\n3. Vớt rau ra đĩa thoáng hoặc nhúng nhanh nước lọc mát trong 5 giây rồi vớt ra ráo.",
                "Cải xanh xào tỏi", "assets/images/recipes/real_cai_xanh_xao.jpg",
                recipesByNormName, List.of(CHEF_NGOC_LINH, MEMBER_THAO_NHI, MEMBER_KHANH_VY),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000004"),
                personas.get(CHEF_MINH_ANH), "post",
                "Cách chiên đậu hũ vỏ giòn ruộm bên trong vẫn béo mềm",
                "Lỗi phổ biến khi chiên đậu hũ là bỏ trực tiếp từ hộp ướt vào chảo gây bắn dầu và nát miếng. Hãy thấm khô 4 mặt bằng khăn giấy sạch, bỏ vào ngăn mát 10 phút cho ráo bề mặt rồi chiên ở lửa vừa dầu ngập khoảng 1/3 miếng đậu, đợi mặt dưới vàng cứng mới lật!",
                "Đậu hũ sốt cà chua", "assets/images/recipes/dau_hu_chien.jpg",
                recipesByNormName, List.of(CHEF_NGOC_LINH, MEMBER_KHANH_VY, MEMBER_THANH_DAT),
                List.of()
        );

        // --- ĐẦU BẾP 2: TRẦN HOÀNG NAM (4 bài) ---
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000005"),
                personas.get(CHEF_HOANG_NAM), "recipe",
                "Gà chiên nước mắm tỏi ớt áo sốt bóng bẩy",
                "Cánh gà hoặc đùi gà chặt vừa ăn, thấm ráo trước khi chiên 2 lần lửa để da giòn. Khi áo sốt nước mắm - đường - tỏi phi chỉ đảo nhanh 40 giây trên lửa vừa để sốt sệt bám quanh từng miếng gà mà không làm mềm vỏ.",
                "Gà chiên nước mắm", "assets/images/recipes/ga_chien.jpg",
                recipesByNormName, List.of(CHEF_MINH_ANH, MEMBER_DUC_MINH, MEMBER_THANH_DAT, MEMBER_KHANH_VY),
                List.of(new CommentSeed("30000000-0000-4000-c000-000000000004", personas.get(MEMBER_THANH_DAT), "Món tủ của hai nhóc nhà mình mỗi tối thứ Sáu, áo sốt nhanh gọn mà thơm nức mũi."))
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000006"),
                personas.get(CHEF_HOANG_NAM), "menu",
                "Thực đơn cơm gia đình 3 món dưới 35 phút",
                "Buổi tối đi làm về muộn mình hay lên mâm cân bằng: món mặn Sườn non xào chua ngọt + Canh bí xanh nấu tôm thanh mát + rau luộc ăn kèm. Nấu song song 2 bếp: đặt nồi canh và chảo xào cùng lúc giúp cả nhà có cơm nóng đúng giờ.",
                "Sườn non xào chua ngọt", "assets/images/recipes/suon_xao_chua_ngot.jpg",
                recipesByNormName, List.of(MEMBER_KHANH_VY, MEMBER_THANH_DAT, CHEF_MINH_ANH),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000007"),
                personas.get(CHEF_HOANG_NAM), "post",
                "Mẹo chọn thịt ba chỉ kho và bảo quản tươi ngon 3 ngày",
                "Khi mua thịt ba chỉ kho tộ hay thịt kho trứng, hãy chọn miếng có tỷ lệ nạc mỡ xen đều 7:3, da mỏng trắng, ấn tay thấy đàn hồi tốt. Nếu chưa nấu hết ngay, bọc màng thực phẩm sát mặt thịt rồi đặt ở ngăn đông mềm 0–2°C để giữ độ mọng.",
                "Thịt kho tộ", "assets/images/recipes/thit_kho.jpg",
                recipesByNormName, List.of(MEMBER_KHANH_VY, MEMBER_THAO_NHI),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000008"),
                personas.get(CHEF_HOANG_NAM), "post",
                "Giải cứu món canh bị mặn gắt cực đơn giản",
                "Lỡ tay nêm canh bí hoặc canh chua hơi đậm vị, đừng vội đổ thêm thật nhiều nước lã khiến món nhạt nhẽo. Hãy thả 3–4 lát khoai tây sống hoặc một miếng đậu hũ trắng vào nấu cùng 5 phút để hút bớt muối rồi vớt khoai ra — nước canh dịu hẳn ngay.",
                "Canh bí xanh nấu tôm", "assets/images/recipes/real_canh_bi_xanh.jpg",
                recipesByNormName, List.of(MEMBER_THAO_NHI, CHEF_THU_HA, MEMBER_DUC_MINH),
                List.of()
        );

        // --- ĐẦU BẾP 3: LÊ THU HÀ (4 bài) ---
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000009"),
                personas.get(CHEF_THU_HA), "recipe",
                "Cá hồi sốt mật ong áp chảo béo vừa đủ cho bữa tối healthy",
                "Chọn phi lê cá hồi tươi dày khoảng 2.5cm, áp chảo mặt da trước 3 phút cho vàng giòn rồi mới lật. Giảm lượng mật ong xuống 1 muỗng canh pha chút nước cốt chanh và gừng băm giúp món thơm bùi, giàu Omega-3 mà không bị ngán.",
                "Cá hồi sốt mật ong", "assets/images/recipes/real_ca_hoi_sot_mat_ong.jpg",
                recipesByNormName, List.of(CHEF_MINH_ANH, MEMBER_KHANH_VY, MEMBER_GIA_HAN),
                List.of(new CommentSeed("30000000-0000-4000-c000-000000000005", personas.get(MEMBER_KHANH_VY), "Chị Hà cho em hỏi áp chảo có cần dùng dầu oliu không hay tận dụng mỡ cá hồi luôn ạ?"))
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000010"),
                personas.get(CHEF_THU_HA), "post",
                "Bí quyết giữ Salad bơ trứng lòng đào tươi ngon khi mang đi làm",
                "Nhiều bạn chuẩn bị salad mang văn phòng hay bị xà lách nhũn. Mẹo nhỏ là xếp rau, cà chua bi ở ngăn dưới, trứng luộc 6 phút 30 giây còn nguyên quả, còn phần sốt dầu giấm và bơ cắt hạt lựu đựng riêng hộp nhỏ rưới ngay trước khi ăn!",
                "Salad bơ trứng lòng đào", "assets/images/recipes/salad_bo_trung.jpg",
                recipesByNormName, List.of(MEMBER_GIA_HAN, MEMBER_KHANH_VY, MEMBER_THAO_NHI),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000011"),
                personas.get(CHEF_THU_HA), "post",
                "Bún gà trộn thanh mát cho trưa hè nhẹ bụng",
                "Kết hợp ức gà xé phay luộc gừng, rau thơm và dưa leo thái sợi cùng nước trộn chanh tỏi ớt ít đường cho bữa trưa nhanh gọn nhưng vẫn đầy đủ đạm và chất xơ tự nhiên.",
                "Bún gà trộn thanh mát", "assets/images/recipes/real_bun_ga_tron.jpg",
                recipesByNormName, List.of(MEMBER_DUC_MINH, MEMBER_KHANH_VY),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000012"),
                personas.get(CHEF_THU_HA), "post",
                "Cách luộc và áp chảo ức gà mềm mọng không bị khô xơ",
                "Ngâm ức gà trong nước muối loãng 1% khoảng 20 phút rồi lau khô trước khi áp chảo. Khi áp chảo xong, đừng cắt ngay mà cho thịt nghỉ trên thớt 4 phút để nước thịt phân bố đều lại bên trong.",
                "Cơm gà nướng chanh", "assets/images/recipes/real_com_ga_nuong.jpg",
                recipesByNormName, List.of(CHEF_HOANG_NAM, MEMBER_DUC_MINH, MEMBER_THAO_NHI),
                List.of()
        );

        // --- ĐẦU BẾP 4: PHẠM QUỐC BẢO (4 bài) ---
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000013"),
                personas.get(CHEF_QUOC_BAO), "recipe",
                "Bánh flan caramen mịn mượt không bị rỗ mặt",
                "Bí quyết làm bánh flan mềm mịn là đánh trứng nhẹ tay theo một chiều để không tạo bọt khí, lọc hỗn hợp trứng sữa qua rây ít nhất 2 lần và hấp cách thủy lửa nhỏ liu riu, hé nhẹ nắp hoặc phủ khăn thấm hơi nước ngưng tụ.",
                "Bánh flan truyền thống", null,
                recipesByNormName, List.of(MEMBER_GIA_HAN, MEMBER_THAO_NHI, CHEF_THU_HA),
                List.of(new CommentSeed("30000000-0000-4000-c000-000000000006", personas.get(MEMBER_GIA_HAN), "Nhờ mẹo bọc khăn lên nắp nồi hấp của anh Bảo mà mẻ bánh flan hôm qua mịn láng luôn!"))
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000014"),
                personas.get(CHEF_QUOC_BAO), "post",
                "Bánh pancake trái cây ăn sáng chỉ với chảo chống dính",
                "Để chiếc pancake xốp mịn đều màu vàng ruộm: trộn nguyên liệu khô và ướt riêng trước khi gộp lại, KHÔNG khuấy bột quá kỹ (vài lợn cợn nhỏ tự tan khi nghỉ 10 phút) và chỉ lật bánh khi thấy bọt khí li ti nổi đều trên mặt.",
                "Bánh pancake trái cây", null,
                recipesByNormName, List.of(MEMBER_GIA_HAN, MEMBER_KHANH_VY),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000015"),
                personas.get(CHEF_QUOC_BAO), "post",
                "Cách cân chỉnh nhiệt độ khi nướng bánh mì giòn vỏ mềm ruột",
                "Với lò nướng gia đình dung tích nhỏ hay bị lệch nhiệt, hãy làm nóng lò trước 15 phút và xịt chút nước sạch vào thành lò lúc mới đưa bánh vào 5 phút đầu — hơi ẩm giúp vỏ bánh mì nở bung giòn mà không bị nứt xé cứng.",
                "Bánh mì thịt nướng rau củ", "assets/images/recipes/banh_mi.jpg",
                recipesByNormName, List.of(MEMBER_GIA_HAN, MEMBER_DUC_MINH),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000016"),
                personas.get(CHEF_QUOC_BAO), "post",
                "Nấu chè ba màu thanh mát giải nhiệt: bí quyết nấu đậu bùi không nát",
                "Khi nấu đậu đỏ hay đậu xanh ăn chè ba màu, ngâm đậu nước ấm trước 3–4 tiếng và chỉ nấu vừa chín bở trong nước đường nhạt trước khi rưới nước cốt dừa lá dứa để hạt đậu nguyên vẹn đẹp mắt.",
                "Chè ba màu", "assets/images/recipes/che_ba_mau.jpg",
                recipesByNormName, List.of(MEMBER_GIA_HAN, CHEF_MINH_ANH, MEMBER_KHANH_VY),
                List.of()
        );

        // --- ĐẦU BẾP 5: VÕ NGỌC LINH (4 bài) ---
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000017"),
                personas.get(CHEF_NGOC_LINH), "recipe",
                "Đậu hũ sốt cà chua đậm đà cho ngày ăn chay thanh tịnh",
                "Cà chua băm nhuyễn xào chín kỹ cùng một thìa nhỏ dầu điều tạo màu tự nhiên trước khi cho đậu hũ đã chiên vàng vào om nhẹ 6 phút. Thêm chút hành boa-rô phi thơm giúp món chay vẫn đầy đặn hương vị cơm nhà.",
                "Đậu hũ sốt cà chua", "assets/images/recipes/dau_phu_sot_ca.jpg",
                recipesByNormName, List.of(CHEF_MINH_ANH, CHEF_THU_HA, MEMBER_KHANH_VY, MEMBER_THAO_NHI),
                List.of(new CommentSeed("30000000-0000-4000-c000-000000000007", personas.get(CHEF_MINH_ANH), "Dùng boa-rô phi nhẹ thay hành tím rất hợp vị thanh đạm luôn Linh ơi!"))
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000018"),
                personas.get(CHEF_NGOC_LINH), "post",
                "Canh cần ô đậu hũ nấm chay ngọt từ rau củ không cần hạt nêm công nghiệp",
                "Hầm nhẹ bắp ngọt, củ cải trắng và nấm hương khô khoảng 20 phút lấy nước dùng Dashi chay ngọt hậu tự nhiên, sau đó mới thả rau cần ô (tần ô) vào nấu chín tới để giữ trọn mùi thơm.",
                "Canh cần ô đậu hũ nấm chay", "assets/images/recipes/real_canh_can_o_chay.jpg",
                recipesByNormName, List.of(CHEF_THU_HA, MEMBER_KHANH_VY),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000019"),
                personas.get(CHEF_NGOC_LINH), "post",
                "Mẹo xào nấm săn ngọt không bị ra nước lênh láng",
                "Không ngâm rửa nấm quá lâu trong chậu nước mà chỉ lau sạch và xối nhanh dưới vòi; làm nóng chảo thật đều trước khi cho nấm vào đảo trên lửa lớn trong 3 phút đầu.",
                "Súp nấm kem", "assets/images/recipes/real_sup_nam.jpg",
                recipesByNormName, List.of(MEMBER_THAO_NHI, MEMBER_GIA_HAN),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000020"),
                personas.get(CHEF_NGOC_LINH), "post",
                "Bún đậu chay thanh đạm với chén nước chấm chanh dứa thơm dịu",
                "Đổi vị cuối tuần với mẹt bún lá ép, đậu hũ chiên giòn, nấm đùi gà áp chảo giòn và nước chấm pha từ tương đậu lên men băm nhuyễn cùng dứa chín.",
                "Bún đậu chay", "assets/images/recipes/real_bun_dau_chay.jpg",
                recipesByNormName, List.of(MEMBER_KHANH_VY, MEMBER_DUC_MINH, CHEF_HOANG_NAM),
                List.of()
        );

        // --- NHÓM B: 5 THÀNH VIÊN YÊU NẤU ĂN (7 bài đa dạng) ---
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000021"),
                personas.get(MEMBER_KHANH_VY), "post",
                "Thành phẩm Sườn non xào chua ngọt tối nay cả nhà khen tấm tắc",
                "Lần đầu tự làm sườn non xào chua ngọt theo công thức cân chỉnh cho 3 người trên SmartCook. Sườn mềm róc xương, nước sốt dứa cà chua vừa vặn không bị quá ngọt, ăn cùng cơm nóng hết veo hai chén!",
                "Sườn non xào chua ngọt", "assets/images/recipes/suon_xao_chua_ngot.jpg",
                recipesByNormName, List.of(CHEF_HOANG_NAM, MEMBER_THAO_NHI, MEMBER_THANH_DAT),
                List.of(new CommentSeed("30000000-0000-4000-c000-000000000008", personas.get(CHEF_HOANG_NAM), "Màu sốt óng đẹp lắm Khánh Vy ơi!"))
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000022"),
                personas.get(MEMBER_KHANH_VY), "menu",
                "Chia sẻ danh sách 3 món tủ nấu nhanh sau giờ tan làm",
                "Từ ngày dùng mục Đi chợ tự động gom nguyên liệu theo thực đơn tuần, mình tiết kiệm được gần 30 phút mỗi tối. Mọi người thử phối Trứng sốt cà chua + Canh bí xanh nấu tôm cho ngày bận rộn nhé.",
                "Canh bí xanh nấu tôm", "assets/images/recipes/real_canh_bi_xanh.jpg",
                recipesByNormName, List.of(MEMBER_GIA_HAN, MEMBER_DUC_MINH),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000023"),
                personas.get(MEMBER_DUC_MINH), "post",
                "Thử nấu Phở bò tại nhà cuối tuần – mất công hầm xương nhưng cực kỳ xứng đáng",
                "Sáng thứ Bảy dậy sớm nướng gừng, hành tây và thảo quả thả vào nồi nước hầm xương 3 tiếng. Lúc chan tô phở nóng hổi thơm lừng cả gian bếp mới thấy công sức bỏ ra thật vui!",
                "Phở bò", "assets/images/recipes/pho_bo.jpg",
                recipesByNormName, List.of(CHEF_MINH_ANH, MEMBER_KHANH_VY, MEMBER_THANH_DAT),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000024"),
                personas.get(MEMBER_THAO_NHI), "question",
                "Mới tập nấu ăn nên ưu tiên những món gì để không bị nản ạ?",
                "Mình mới tập vào bếp được 2 tuần, hôm qua làm xong đĩa Trứng sốt cà chua lần đầu mà mừng quá. Nhờ các đầu bếp và anh chị gợi ý thêm 2–3 món đơn giản, ít bước để mình luyện dần cuối tuần này nha!",
                "Trứng sốt cà chua", null,
                recipesByNormName, List.of(CHEF_MINH_ANH, CHEF_HOANG_NAM, MEMBER_KHANH_VY),
                List.of(new CommentSeed("30000000-0000-4000-c000-000000000009", personas.get(CHEF_HOANG_NAM), "Em thử tập thêm Canh cần ô nấu thịt bằm và Cải xanh xào tỏi nha, vừa nhanh 15 phút vừa dễ nêm nếm!"))
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000025"),
                personas.get(MEMBER_GIA_HAN), "post",
                "Cuối tuần vào bếp thử công thức bánh ngọt ít đường cùng gia đình",
                "Mình vừa đọc xong các bài mẹo của anh Quốc Bảo và chuẩn bị sẵn bột yến mạch, chuối chín cùng trứng gà để làm mẻ pancake sáng Chủ nhật. Ai cùng mê làm bánh ở nhà kết bạn trao đổi kinh nghiệm nha!",
                "Bánh pancake trái cây", null,
                recipesByNormName, List.of(CHEF_QUOC_BAO, MEMBER_KHANH_VY, MEMBER_THAO_NHI),
                List.of()
        );
        seedPost(
                UUID.fromString("20000000-0000-4000-b000-000000000026"),
                personas.get(MEMBER_THANH_DAT), "post",
                "Nồi Lẩu Thái chua cay ấm bụng cho buổi họp mặt gia đình tối Chủ nhật",
                "Chuẩn bị sẵn nồi nước dùng sả riềng lá chanh chua dịu, thêm tôm tươi và nấm kim châm, cả nhà quây quần vừa ăn vừa nói chuyện rôm rả. Vào bếp cuối tuần đúng là niềm vui giản dị nhất.",
                "Lẩu Thái Tom Yum hải sản chua cay", "assets/images/recipes/lau_thai.jpg",
                recipesByNormName, List.of(CHEF_HOANG_NAM, MEMBER_DUC_MINH, MEMBER_KHANH_VY),
                List.of()
        );
    }

    private record CommentSeed(String id, TaiKhoan author, String content) { }

    private void seedPost(
            UUID postId,
            TaiKhoan author,
            String postType,
            String title,
            String content,
            String dishName,
            String fallbackDishAsset,
            Map<String, CongThuc> recipesByNormName,
            List<UUID> likerIds,
            List<CommentSeed> comments
    ) {
        if (author == null) return;
        CongThuc linkedRecipe = recipesByNormName.get(normalize(dishName));
        String resolvedImage = null;
        if (linkedRecipe != null
                && linkedRecipe.getImageUrl() != null
                && !linkedRecipe.getImageUrl().isBlank()
                && "VERIFIED".equalsIgnoreCase(linkedRecipe.getVerificationStatus())) {
            resolvedImage = linkedRecipe.getImageUrl();
        } else if (fallbackDishAsset != null && !fallbackDishAsset.isBlank()) {
            resolvedImage = fallbackDishAsset;
        }

        BaiVietCongDong post = postRepo.findById(postId).orElse(null);
        if (post == null) {
            post = new BaiVietCongDong();
            post.setId(postId);
            post.setAuthor(author);
            post.setPostType(postType);
            post.setTitle(title);
            post.setContent(content);
            post.setDishName(dishName);
            post.setImageUrl(resolvedImage);
            post.setPrivacy("public");
            post.setDemo(true);
            if (linkedRecipe != null) {
                post.setLinkedRecipeId(linkedRecipe.getId());
            }
            post.setLikes(likerIds.size());
            post = postRepo.save(post);
        }

        for (int i = 0; i < likerIds.size(); i++) {
            UUID uid = likerIds.get(i);
            if (accountRepo.existsById(uid) && !likeRepo.existsByIdPostIdAndIdAccountId(post.getId(), uid)) {
                LuotThichBaiViet like = new LuotThichBaiViet(post.getId(), uid);
                like.setReactionType(i % 2 == 0 ? "love" : "like");
                likeRepo.save(like);
            }
        }

        for (CommentSeed cs : comments) {
            UUID cid = UUID.fromString(cs.id());
            if (cs.author() != null && !commentRepo.existsById(cid)) {
                BinhLuanBaiViet cmt = new BinhLuanBaiViet();
                cmt.setId(cid);
                cmt.setPost(post);
                cmt.setAuthor(cs.author());
                cmt.setContent(cs.content());
                commentRepo.save(cmt);
            }
        }
    }

    private Map<String, CongThuc> indexRecipesByNormName() {
        Map<String, CongThuc> map = new HashMap<>();
        for (CongThuc r : recipeRepo.findAll()) {
            String key = normalize(r.getName());
            if (!key.isEmpty()) map.putIfAbsent(key, r);
        }
        return map;
    }

    private void assignChefAuthorToRecipes(
            Map<String, CongThuc> recipesByNormName,
            TaiKhoan chef,
            List<String> recipeNames
    ) {
        if (chef == null) return;
        for (String name : recipeNames) {
            CongThuc rec = recipesByNormName.get(normalize(name));
            if (rec != null && rec.getAuthor() == null) {
                rec.setAuthor(chef);
                recipeRepo.save(rec);
            }
        }
    }

    private static String normalize(String raw) {
        if (raw == null) return "";
        return java.text.Normalizer.normalize(raw.toLowerCase(Locale.ROOT).trim(), java.text.Normalizer.Form.NFD)
                .replaceAll("\\p{InCombiningDiacriticalMarks}+", "")
                .replace('đ', 'd')
                .replaceAll("\\s+", " ");
    }
}
