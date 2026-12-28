package vn.smartcook.kitchen;

import java.security.SecureRandom;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.auth.TaiKhoan;
import vn.smartcook.auth.TaiKhoanRepository;
import vn.smartcook.fridge.NguyenLieuRepository;
import vn.smartcook.fridge.NguyenLieuTuLanh;
import vn.smartcook.mealplan.KeHoachBuaAn;
import vn.smartcook.mealplan.KeHoachBuaAnRepository;
import vn.smartcook.shopping.DanhSachDiCho;
import vn.smartcook.shopping.DiChoRepository;

/**
 * Quản lý Nhóm Gia đình đa tài khoản (dùng chung Tủ lạnh, Danh sách Đi chợ & Thực đơn tuần).
 */
@Service
public class FamilyGroupService {
    private static final String CODE_ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
    private static final SecureRandom RANDOM = new SecureRandom();

    private final NhomGiaDinhRepository groupRepo;
    private final ThanhVienNhomGiaDinhRepository memberRepo;
    private final TaiKhoanRepository accountRepo;
    private final NguyenLieuRepository fridgeRepo;
    private final DiChoRepository shoppingRepo;
    private final KeHoachBuaAnRepository mealPlanRepo;
    private FamilySyncEventService syncEventService;

    @Autowired(required = false)
    public void setSyncEventService(FamilySyncEventService syncEventService) {
        this.syncEventService = syncEventService;
    }

    @Autowired
    public FamilyGroupService(
            NhomGiaDinhRepository groupRepo,
            ThanhVienNhomGiaDinhRepository memberRepo,
            TaiKhoanRepository accountRepo,
            NguyenLieuRepository fridgeRepo,
            DiChoRepository shoppingRepo,
            KeHoachBuaAnRepository mealPlanRepo
    ) {
        this.groupRepo = groupRepo;
        this.memberRepo = memberRepo;
        this.accountRepo = accountRepo;
        this.fridgeRepo = fridgeRepo;
        this.shoppingRepo = shoppingRepo;
        this.mealPlanRepo = mealPlanRepo;
    }

    public Optional<UUID> resolveActiveGroupId(UUID accountId) {
        if (accountId == null) return Optional.empty();
        return memberRepo.findByAccountId(accountId).map(ThanhVienNhomGiaDinh::getGroupId);
    }

    public Map<String, Object> getGroupOverview(UUID accountId) {
        Optional<ThanhVienNhomGiaDinh> membershipOpt = memberRepo.findByAccountId(accountId);
        if (membershipOpt.isEmpty()) {
            return Map.of(
                    "hasGroup", false,
                    "group", Map.of(),
                    "members", List.of()
            );
        }
        ThanhVienNhomGiaDinh me = membershipOpt.get();
        NhomGiaDinh group = groupRepo.findById(me.getGroupId()).orElse(null);
        if (group == null) {
            return Map.of("hasGroup", false, "group", Map.of(), "members", List.of());
        }
        return buildGroupDto(group, accountId);
    }

    @Transactional
    public Map<String, Object> createGroup(UUID accountId, String groupName, String nickname) {
        if (memberRepo.findByAccountId(accountId).isPresent()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Bạn đang tham gia một nhóm gia đình rồi.");
        }
        String cleanName = (groupName != null && !groupName.trim().isEmpty())
                ? groupName.trim()
                : "Bếp gia đình SmartCook";
        if (cleanName.length() > 120) cleanName = cleanName.substring(0, 120);

        NhomGiaDinh group = new NhomGiaDinh();
        group.setName(cleanName);
        group.setOwnerId(accountId);
        group.setInviteCode(generateUniqueInviteCode());
        group = groupRepo.save(group);

        ThanhVienNhomGiaDinh ownerMember = new ThanhVienNhomGiaDinh();
        ownerMember.setGroupId(group.getId());
        ownerMember.setAccountId(accountId);
        ownerMember.setRole("OWNER");
        ownerMember.setNickname(normalizeNickname(nickname, accountId));
        memberRepo.save(ownerMember);

        attachAccountDataToGroup(accountId, group.getId());
        if (syncEventService != null) {
            syncEventService.publishGroupEvent(group.getId(), accountId, "family_group", "join", "Có thành viên mới tham gia nhóm");
        }

        Map<String, Object> res = new LinkedHashMap<>(buildGroupDto(group, accountId));
        res.put("message", "Đã tạo nhóm \"" + group.getName() + "\"! Mã mời: " + group.getInviteCode());
        return res;
    }

    @Transactional
    public Map<String, Object> joinByInviteCode(UUID accountId, String inviteCode, String nickname) {
        String code = inviteCode == null ? "" : inviteCode.trim().toUpperCase(Locale.ROOT);
        if (code.length() < 4) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã mời gia đình không hợp lệ.");
        }
        NhomGiaDinh group = groupRepo.findByInviteCodeIgnoreCase(code)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy nhóm với mã mời " + code + "."));

        Optional<ThanhVienNhomGiaDinh> existing = memberRepo.findByAccountId(accountId);
        if (existing.isPresent()) {
            if (existing.get().getGroupId().equals(group.getId())) {
                return buildGroupDto(group, accountId);
            }
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Vui lòng rời nhóm hiện tại trước khi tham gia nhóm mới.");
        }

        ThanhVienNhomGiaDinh m = new ThanhVienNhomGiaDinh();
        m.setGroupId(group.getId());
        m.setAccountId(accountId);
        m.setRole("MEMBER");
        m.setNickname(normalizeNickname(nickname, accountId));
        memberRepo.save(m);

        attachAccountDataToGroup(accountId, group.getId());
        if (syncEventService != null) {
            syncEventService.publishGroupEvent(group.getId(), accountId, "family_group", "join", "Có thành viên mới tham gia nhóm");
        }

        Map<String, Object> res = new LinkedHashMap<>(buildGroupDto(group, accountId));
        res.put("message", "Đã tham gia nhóm \"" + group.getName() + "\" — Tủ lạnh & Đi chợ đã đồng bộ chung!");
        return res;
    }

    @Transactional
    public Map<String, Object> leaveGroup(UUID accountId) {
        ThanhVienNhomGiaDinh me = memberRepo.findByAccountId(accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Bạn chưa tham gia nhóm gia đình nào."));
        UUID groupId = me.getGroupId();
        List<ThanhVienNhomGiaDinh> allMembers = memberRepo.findByGroupIdOrderByJoinedAtAsc(groupId);

        if ("OWNER".equalsIgnoreCase(me.getRole()) && allMembers.size() > 1) {
            // Chuyển quyền chủ nhóm cho thành viên kế tiếp
            for (ThanhVienNhomGiaDinh other : allMembers) {
                if (!other.getAccountId().equals(accountId)) {
                    other.setRole("OWNER");
                    memberRepo.save(other);
                    groupRepo.findById(groupId).ifPresent(g -> {
                        g.setOwnerId(other.getAccountId());
                        groupRepo.save(g);
                    });
                    break;
                }
            }
        }

        detachAccountDataFromGroup(accountId, groupId);
        memberRepo.delete(me);
        if (syncEventService != null) {
            syncEventService.publishGroupEvent(groupId, accountId, "family_group", "leave", "Một thành viên đã rời nhóm");
        }

        if (allMembers.size() <= 1) {
            groupRepo.deleteById(groupId);
        }

        return Map.of(
                "hasGroup", false,
                "message", "Đã rời nhóm gia đình. Dữ liệu do bạn tạo vẫn được giữ nguyên."
        );
    }

    @Transactional
    public Map<String, Object> regenerateInviteCode(UUID accountId) {
        ThanhVienNhomGiaDinh me = memberRepo.findByAccountId(accountId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Bạn chưa tham gia nhóm gia đình nào."));
        NhomGiaDinh group = groupRepo.findById(me.getGroupId())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy nhóm."));
        if (!"OWNER".equalsIgnoreCase(me.getRole()) && !accountId.equals(group.getOwnerId())) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Chỉ trưởng nhóm mới có thể đổi mã mời.");
        }
        group.setInviteCode(generateUniqueInviteCode());
        group = groupRepo.save(group);
        Map<String, Object> res = new LinkedHashMap<>(buildGroupDto(group, accountId));
        res.put("message", "Đã tạo mã mời mới: " + group.getInviteCode());
        return res;
    }

    private void attachAccountDataToGroup(UUID accountId, UUID groupId) {
        List<NguyenLieuTuLanh> fridge = fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId);
        if (!fridge.isEmpty()) {
            for (NguyenLieuTuLanh item : fridge) {
                if (item.getFamilyGroupId() == null) item.setFamilyGroupId(groupId);
            }
            fridgeRepo.saveAll(fridge);
        }
        List<DanhSachDiCho> shopping = shoppingRepo.findByAccountIdOrderByCreatedAtDesc(accountId);
        if (!shopping.isEmpty()) {
            for (DanhSachDiCho item : shopping) {
                if (item.getFamilyGroupId() == null) item.setFamilyGroupId(groupId);
            }
            shoppingRepo.saveAll(shopping);
        }
        mealPlanRepo.findFirstByAccountIdAndActiveTrueOrderByUpdatedAtDesc(accountId).ifPresent(plan -> {
            if (plan.getFamilyGroupId() == null) {
                plan.setFamilyGroupId(groupId);
                mealPlanRepo.save(plan);
            }
        });
    }

    private void detachAccountDataFromGroup(UUID accountId, UUID groupId) {
        List<NguyenLieuTuLanh> fridge = fridgeRepo.findByAccountIdOrderByExpiryDateAsc(accountId);
        for (NguyenLieuTuLanh item : fridge) {
            if (groupId.equals(item.getFamilyGroupId())) item.setFamilyGroupId(null);
        }
        if (!fridge.isEmpty()) fridgeRepo.saveAll(fridge);

        List<DanhSachDiCho> shopping = shoppingRepo.findByAccountIdOrderByCreatedAtDesc(accountId);
        for (DanhSachDiCho item : shopping) {
            if (groupId.equals(item.getFamilyGroupId())) item.setFamilyGroupId(null);
        }
        if (!shopping.isEmpty()) shoppingRepo.saveAll(shopping);

        for (KeHoachBuaAn plan : mealPlanRepo.findByAccountIdOrderByUpdatedAtDesc(accountId)) {
            if (groupId.equals(plan.getFamilyGroupId())) {
                plan.setFamilyGroupId(null);
                mealPlanRepo.save(plan);
            }
        }
    }

    private Map<String, Object> buildGroupDto(NhomGiaDinh group, UUID viewerId) {
        List<ThanhVienNhomGiaDinh> members = memberRepo.findByGroupIdOrderByJoinedAtAsc(group.getId());
        List<Map<String, Object>> memberDtos = new ArrayList<>(members.size());
        for (ThanhVienNhomGiaDinh m : members) {
            TaiKhoan acc = accountRepo.findById(m.getAccountId()).orElse(null);
            String fullName = acc != null && acc.getFullName() != null ? acc.getFullName() : "Thành viên SmartCook";
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("id", m.getId().toString());
            item.put("accountId", m.getAccountId().toString());
            item.put("name", (m.getNickname() != null && !m.getNickname().isBlank()) ? m.getNickname() : fullName);
            item.put("fullName", fullName);
            item.put("role", m.getRole());
            item.put("avatarUrl", acc != null ? acc.getAvatarUrl() : null);
            item.put("isMe", viewerId.equals(m.getAccountId()));
            item.put("joinedAt", m.getJoinedAt() != null ? m.getJoinedAt().toString() : null);
            memberDtos.add(item);
        }

        int sharedFridgeCount = fridgeRepo.findByFamilyGroupIdOrderByExpiryDateAsc(group.getId()).size();
        int sharedShoppingCount = shoppingRepo.findByFamilyGroupIdOrderByCreatedAtDesc(group.getId()).size();

        Map<String, Object> groupDto = new LinkedHashMap<>();
        groupDto.put("id", group.getId().toString());
        groupDto.put("name", group.getName());
        groupDto.put("inviteCode", group.getInviteCode());
        groupDto.put("ownerId", group.getOwnerId().toString());
        groupDto.put("isOwner", viewerId.equals(group.getOwnerId()));
        groupDto.put("memberCount", memberDtos.size());
        groupDto.put("sharedFridgeCount", sharedFridgeCount);
        groupDto.put("sharedShoppingCount", sharedShoppingCount);
        groupDto.put("createdAt", group.getCreatedAt() != null ? group.getCreatedAt().toString() : null);

        Map<String, Object> root = new LinkedHashMap<>();
        root.put("hasGroup", true);
        root.put("group", groupDto);
        root.put("members", memberDtos);
        return root;
    }

    private String normalizeNickname(String raw, UUID accountId) {
        if (raw != null && !raw.trim().isEmpty()) {
            String t = raw.trim();
            return t.length() > 100 ? t.substring(0, 100) : t;
        }
        return accountRepo.findById(accountId)
                .map(TaiKhoan::getFullName)
                .filter(s -> s != null && !s.isBlank())
                .orElse("Thành viên");
    }

    private String generateUniqueInviteCode() {
        for (int attempt = 0; attempt < 20; attempt++) {
            StringBuilder sb = new StringBuilder(6);
            for (int i = 0; i < 6; i++) {
                sb.append(CODE_ALPHABET.charAt(RANDOM.nextInt(CODE_ALPHABET.length())));
            }
            String candidate = sb.toString();
            if (groupRepo.findByInviteCodeIgnoreCase(candidate).isEmpty()) {
                return candidate;
            }
        }
        return UUID.randomUUID().toString().replace("-", "").substring(0, 6).toUpperCase(Locale.ROOT);
    }
}
