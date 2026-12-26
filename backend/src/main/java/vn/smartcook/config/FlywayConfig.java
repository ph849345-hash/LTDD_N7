package vn.smartcook.config;

import org.flywaydb.core.api.FlywayException;
import org.springframework.boot.autoconfigure.flyway.FlywayMigrationStrategy;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class FlywayConfig {
    @Bean
    FlywayMigrationStrategy safeRepairOnFailedMigration() {
        return flyway -> {
            try {
                flyway.migrate();
            } catch (FlywayException ex) {
                String msg = ex.getMessage() != null ? ex.getMessage().toLowerCase() : "";
                if (msg.contains("failed migration")) {
                    flyway.repair();
                    flyway.migrate();
                } else {
                    throw ex;
                }
            }
        };
    }
}
