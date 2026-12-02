package vn.smartcook.profile;

import java.time.LocalDate;

/**
 * Xác định 12 cung hoàng đạo từ ngày/tháng sinh (chỉ mang tính giải trí và khám phá bản thân).
 */
public final class ZodiacUtil {
    private ZodiacUtil() {}

    public record ZodiacInfo(
            String key,
            String name,
            String symbol,
            String dateRange
    ) {}

    public static ZodiacInfo resolve(LocalDate birthday) {
        if (birthday == null) return null;
        int m = birthday.getMonthValue();
        int d = birthday.getDayOfMonth();

        if ((m == 3 && d >= 21) || (m == 4 && d <= 19)) {
            return new ZodiacInfo("aries", "Bạch Dương", "♈", "21/03 – 19/04");
        }
        if ((m == 4 && d >= 20) || (m == 5 && d <= 20)) {
            return new ZodiacInfo("taurus", "Kim Ngưu", "♉", "20/04 – 20/05");
        }
        if ((m == 5 && d >= 21) || (m == 6 && d <= 20)) {
            return new ZodiacInfo("gemini", "Song Tử", "♊", "21/05 – 20/06");
        }
        if ((m == 6 && d >= 21) || (m == 7 && d <= 22)) {
            return new ZodiacInfo("cancer", "Cự Giải", "♋", "21/06 – 22/07");
        }
        if ((m == 7 && d >= 23) || (m == 8 && d <= 22)) {
            return new ZodiacInfo("leo", "Sư Tử", "♌", "23/07 – 22/08");
        }
        if ((m == 8 && d >= 23) || (m == 9 && d <= 22)) {
            return new ZodiacInfo("virgo", "Xử Nữ", "♍", "23/08 – 22/09");
        }
        if ((m == 9 && d >= 23) || (m == 10 && d <= 22)) {
            return new ZodiacInfo("libra", "Thiên Bình", "♎", "23/09 – 22/10");
        }
        if ((m == 10 && d >= 23) || (m == 11 && d <= 21)) {
            return new ZodiacInfo("scorpio", "Bọ Cạp", "♏", "23/10 – 21/11");
        }
        if ((m == 11 && d >= 22) || (m == 12 && d <= 21)) {
            return new ZodiacInfo("sagittarius", "Nhân Mã", "♐", "22/11 – 21/12");
        }
        if ((m == 12 && d >= 22) || (m == 1 && d <= 19)) {
            return new ZodiacInfo("capricorn", "Ma Kết", "♑", "22/12 – 19/01");
        }
        if ((m == 1 && d >= 20) || (m == 2 && d <= 18)) {
            return new ZodiacInfo("aquarius", "Bảo Bình", "♒", "20/01 – 18/02");
        }
        return new ZodiacInfo("pisces", "Song Ngư", "♓", "19/02 – 20/03");
    }
}
