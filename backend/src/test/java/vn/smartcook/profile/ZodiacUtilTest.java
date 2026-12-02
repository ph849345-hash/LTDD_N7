package vn.smartcook.profile;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;

import java.time.LocalDate;
import org.junit.jupiter.api.Test;

class ZodiacUtilTest {
    @Test
    void resolvesAllTwelveZodiacSignsCorrectly() {
        assertEquals("Bạch Dương", ZodiacUtil.resolve(LocalDate.of(2000, 3, 25)).name());
        assertEquals("Kim Ngưu", ZodiacUtil.resolve(LocalDate.of(2000, 5, 1)).name());
        assertEquals("Song Tử", ZodiacUtil.resolve(LocalDate.of(2000, 6, 10)).name());
        assertEquals("Cự Giải", ZodiacUtil.resolve(LocalDate.of(2000, 7, 4)).name());
        assertEquals("Sư Tử", ZodiacUtil.resolve(LocalDate.of(2000, 8, 15)).name());
        assertEquals("Xử Nữ", ZodiacUtil.resolve(LocalDate.of(2000, 9, 10)).name());
        assertEquals("Thiên Bình", ZodiacUtil.resolve(LocalDate.of(2000, 10, 5)).name());
        assertEquals("Bọ Cạp", ZodiacUtil.resolve(LocalDate.of(2000, 11, 11)).name());
        assertEquals("Nhân Mã", ZodiacUtil.resolve(LocalDate.of(2000, 12, 1)).name());
        assertEquals("Ma Kết", ZodiacUtil.resolve(LocalDate.of(2000, 1, 5)).name());
        assertEquals("Bảo Bình", ZodiacUtil.resolve(LocalDate.of(2000, 2, 14)).name());
        assertEquals("Song Ngư", ZodiacUtil.resolve(LocalDate.of(2000, 3, 10)).name());
        assertNotNull(ZodiacUtil.resolve(LocalDate.of(2000, 12, 31)));
    }
}
