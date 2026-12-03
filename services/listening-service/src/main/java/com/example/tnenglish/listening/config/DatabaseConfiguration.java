package com.example.tnenglish.listening.config;

import com.zaxxer.hikari.HikariDataSource;
import org.springframework.core.env.Environment;

/** Validate the actual bound datasource before exposing it to repositories or background work. */
final class DatabaseConfiguration {
    private DatabaseConfiguration() {}

    static void verify(HikariDataSource source, Environment environment) {
        String url = source.getJdbcUrl();
        if (url == null || !url.startsWith("jdbc:sqlserver://"))
            throw new IllegalStateException("Listening requires a SQL Server datasource");
        if (source.getMaximumPoolSize() < 1 || source.getMaximumPoolSize() > 32)
            throw new IllegalStateException("Listening pool size must be between 1 and 32");
        if (!"none".equals(environment.getProperty("spring.jpa.hibernate.ddl-auto"))
                || !"never".equals(environment.getProperty("spring.sql.init.mode"))
                || environment.getProperty("spring.main.allow-bean-definition-overriding", Boolean.class, false))
            throw new IllegalStateException("Automatic schema initialization and bean overriding must stay disabled");
        for (String legacy : java.util.List.of("dictation", "shadowing")) {
            String prefix = legacy.toUpperCase(java.util.Locale.ROOT);
            for (String suffix : java.util.List.of("DATASOURCE_URL", "DB_USERNAME", "DB_PASSWORD", "DB_POOL_SIZE", "EXPECTED_DATABASE")) {
                if (environment.containsProperty(prefix + "_" + suffix))
                    throw new IllegalStateException("Use service-level datasource properties, not legacy " + prefix + " settings");
            }
        }
        try (var connection = source.getConnection();
             var statement = connection.prepareStatement("SELECT DB_NAME(),"
                     + "OBJECT_ID(N'dictation.dictation_lessons',N'U'),OBJECT_ID(N'shadowing.shadowing_lessons',N'U')")) {
            statement.setQueryTimeout(10);
            try (var result = statement.executeQuery()) {
                if (!result.next() || !"tnenglish_listening".equals(result.getString(1))
                        || result.getObject(2) == null || result.getObject(3) == null)
                    throw new IllegalStateException("Listening database identity/schema mismatch; application not started");
            }
        } catch (java.sql.SQLException error) {
            throw new IllegalStateException("Listening database verification failed (SQLState="
                    + error.getSQLState() + ", code=" + error.getErrorCode() + ")");
        }
    }
}
