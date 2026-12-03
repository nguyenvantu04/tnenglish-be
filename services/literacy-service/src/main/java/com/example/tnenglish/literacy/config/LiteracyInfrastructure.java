package com.example.tnenglish.literacy.config;

import com.example.tnenglish.common.ai.*;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.env.Environment;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;

/** Logical AI capabilities retain their provider identity; infrastructure belongs to this service. */
@Configuration(proxyBeanMethods = false)
public class LiteracyInfrastructure {
    @Bean
    AiConnectionRegistry readingRegistry(JdbcTemplate jdbc, PlatformTransactionManager transactions, Environment environment) {
        return registry("reading", jdbc, transactions, environment);
    }
    @Bean(destroyMethod = "close")
    AiAllowance readingAllowance(@Qualifier("readingRegistry") AiConnectionRegistry registry, Environment environment) {
        return new AiAllowance(registry, environment.getProperty("app.background.enabled", Boolean.class, true));
    }
    @Bean(destroyMethod = "close")
    AiRuntimeMonitor readingMonitor(JdbcTemplate jdbc, @Qualifier("readingRegistry") AiConnectionRegistry registry, Environment environment) {
        return new AiRuntimeMonitor(jdbc, registry, "reading-service", environment.getProperty("app.ai-monitoring.enabled", Boolean.class, false));
    }
    @Bean
    AiConnectionRegistry writingRegistry(JdbcTemplate jdbc, PlatformTransactionManager transactions, Environment environment) {
        return registry("writing", jdbc, transactions, environment);
    }
    @Bean(destroyMethod = "close")
    AiAllowance writingAllowance(@Qualifier("writingRegistry") AiConnectionRegistry registry, Environment environment) {
        return new AiAllowance(registry, environment.getProperty("app.background.enabled", Boolean.class, true));
    }
    @Bean(destroyMethod = "close")
    AiRuntimeMonitor writingMonitor(JdbcTemplate jdbc, @Qualifier("writingRegistry") AiConnectionRegistry registry, Environment environment) {
        return new AiRuntimeMonitor(jdbc, registry, "writing-service", environment.getProperty("app.ai-monitoring.enabled", Boolean.class, false));
    }
    @Bean AiOperationScopeAspect aiOperationScopeAspect() { return new AiOperationScopeAspect(); }

    private static AiConnectionRegistry registry(String capability, JdbcTemplate jdbc,
            PlatformTransactionManager transactions, Environment environment) {
        String path = "app.ai-registry.";
        var registry = new AiConnectionRegistry(jdbc, transactions,
                environment.getProperty(path + "key-file", ".local/secrets/ai-registry.key"),
                environment.getProperty(path + "enabled", Boolean.class, false),
                environment.getProperty(path + "encryption-key", ""));
        registry.useOwner(new AiRegistryClient(environment.getRequiredProperty(path + "owner-url"), capability,
                environment.getRequiredProperty(path + capability + "-service-token"),
                environment.getProperty(path + "owner-trusted-http-origin", "")));
        return registry;
    }
}
