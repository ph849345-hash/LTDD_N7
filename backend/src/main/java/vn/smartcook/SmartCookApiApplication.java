package vn.smartcook;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication
public class SmartCookApiApplication {
    public static void main(String[] args) {
        loadDotEnvIfPresent();
        SpringApplication.run(SmartCookApiApplication.class, args);
    }

    /**
     * Tự động nạp backend/.env khi chạy trực tiếp từ IDE hoặc `mvn spring-boot:run`
     * mà không cần đi qua script `.bat`; không ghi đè biến môi trường hệ thống đã đặt.
     */
    static void loadDotEnvIfPresent() {
        List<Path> candidates = List.of(
                Path.of(".env"),
                Path.of("backend", ".env")
        );
        for (Path path : candidates) {
            if (!Files.isRegularFile(path)) continue;
            try {
                for (String rawLine : Files.readAllLines(path, StandardCharsets.UTF_8)) {
                    String line = rawLine.trim();
                    if (line.isEmpty() || line.startsWith("#")) continue;
                    int eq = line.indexOf('=');
                    if (eq <= 0) continue;
                    String key = line.substring(0, eq).trim();
                    String val = line.substring(eq + 1).trim();
                    if (val.length() >= 2
                            && ((val.startsWith("\"") && val.endsWith("\""))
                                    || (val.startsWith("'") && val.endsWith("'")))) {
                        val = val.substring(1, val.length() - 1);
                    }
                    if (!key.isEmpty() && System.getenv(key) == null && System.getProperty(key) == null) {
                        System.setProperty(key, val);
                    }
                }
            } catch (IOException ignored) {
            }
            return;
        }
    }
}
