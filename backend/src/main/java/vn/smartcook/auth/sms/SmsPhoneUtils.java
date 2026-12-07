package vn.smartcook.auth.sms;

/**
 * Tiện ích xử lý số điện thoại cho cổng gửi SMS và ghi log an toàn.
 */
public final class SmsPhoneUtils {
    private SmsPhoneUtils() { }

    /**
     * Chuyển số điện thoại nội địa Việt Nam (0xxxxxxxxx) sang định dạng E.164 (+84xxxxxxxxx).
     */
    public static String toE164Vietnam(String normalizedPhone) {
        if (normalizedPhone == null) return "";
        String cleaned = normalizedPhone.trim();
        if (cleaned.startsWith("+")) return cleaned;
        if (cleaned.startsWith("84") && cleaned.length() >= 11) {
            return "+" + cleaned;
        }
        if (cleaned.startsWith("0") && cleaned.length() >= 10) {
            return "+84" + cleaned.substring(1);
        }
        return cleaned;
    }

    /**
     * Che bớt chữ số ở giữa để ghi log hoặc hiển thị giao diện mà không lộ toàn bộ số điện thoại.
     */
    public static String maskPhone(String phone) {
        if (phone == null || phone.length() < 7) return "***";
        return phone.substring(0, 3) + "****" + phone.substring(phone.length() - 3);
    }
}
