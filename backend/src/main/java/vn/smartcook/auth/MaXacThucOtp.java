package vn.smartcook.auth;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "ma_xac_thuc_otp")
public class MaXacThucOtp {
    @Id
    private UUID id;

    @Column(name = "so_dien_thoai", nullable = false, length = 20)
    private String phoneNumber;

    @Column(name = "ma_otp_hash", nullable = false, length = 64)
    private String otpHash;

    @Column(name = "loai", nullable = false, length = 30)
    private String purpose;

    @Column(name = "het_han_luc", nullable = false)
    private LocalDateTime expiresAt;

    @Column(name = "so_lan_thu", nullable = false)
    private int attempts = 0;

    @Column(name = "da_su_dung", nullable = false)
    private boolean used = false;

    @Column(name = "gui_lai_lan_cuoi", nullable = false)
    private LocalDateTime lastSentAt;

    @Column(name = "so_lan_gui", nullable = false)
    private int sendCount = 1;

    @Column(name = "nha_cung_cap", length = 40)
    private String providerName;

    @Column(name = "ma_tham_chieu_sms", length = 120)
    private String providerMessageId;

    @Column(name = "trang_thai_gui", length = 30)
    private String deliveryStatus;

    @Column(name = "ngay_tao", nullable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = LocalDateTime.now();
        if (lastSentAt == null) lastSentAt = LocalDateTime.now();
    }

    public UUID getId() { return id; }
    public String getPhoneNumber() { return phoneNumber; }
    public void setPhoneNumber(String phoneNumber) { this.phoneNumber = phoneNumber; }
    public String getOtpHash() { return otpHash; }
    public void setOtpHash(String otpHash) { this.otpHash = otpHash; }
    public String getPurpose() { return purpose; }
    public void setPurpose(String purpose) { this.purpose = purpose; }
    public LocalDateTime getExpiresAt() { return expiresAt; }
    public void setExpiresAt(LocalDateTime expiresAt) { this.expiresAt = expiresAt; }
    public int getAttempts() { return attempts; }
    public void setAttempts(int attempts) { this.attempts = attempts; }
    public boolean isUsed() { return used; }
    public void setUsed(boolean used) { this.used = used; }
    public LocalDateTime getLastSentAt() { return lastSentAt; }
    public void setLastSentAt(LocalDateTime lastSentAt) { this.lastSentAt = lastSentAt; }
    public int getSendCount() { return sendCount; }
    public void setSendCount(int sendCount) { this.sendCount = sendCount; }
    public String getProviderName() { return providerName; }
    public void setProviderName(String providerName) { this.providerName = providerName; }
    public String getProviderMessageId() { return providerMessageId; }
    public void setProviderMessageId(String providerMessageId) { this.providerMessageId = providerMessageId; }
    public String getDeliveryStatus() { return deliveryStatus; }
    public void setDeliveryStatus(String deliveryStatus) { this.deliveryStatus = deliveryStatus; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
}
