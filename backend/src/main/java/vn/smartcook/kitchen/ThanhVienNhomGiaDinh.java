package vn.smartcook.kitchen;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "thanh_vien_nhom_gia_dinh")
public class ThanhVienNhomGiaDinh {
    @Id
    private UUID id;

    @Column(name = "nhom_id", nullable = false)
    private UUID groupId;

    @Column(name = "tai_khoan_id", nullable = false, unique = true)
    private UUID accountId;

    @Column(name = "vai_tro", nullable = false, length = 20)
    private String role = "MEMBER";

    @Column(name = "biet_danh", length = 100)
    private String nickname;

    @Column(name = "ngay_tham_gia", nullable = false)
    private LocalDateTime joinedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (joinedAt == null) joinedAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getGroupId() { return groupId; }
    public void setGroupId(UUID groupId) { this.groupId = groupId; }
    public UUID getAccountId() { return accountId; }
    public void setAccountId(UUID accountId) { this.accountId = accountId; }
    public String getRole() { return role; }
    public void setRole(String role) { this.role = role; }
    public String getNickname() { return nickname; }
    public void setNickname(String nickname) { this.nickname = nickname; }
    public LocalDateTime getJoinedAt() { return joinedAt; }
    public void setJoinedAt(LocalDateTime joinedAt) { this.joinedAt = joinedAt; }
}
