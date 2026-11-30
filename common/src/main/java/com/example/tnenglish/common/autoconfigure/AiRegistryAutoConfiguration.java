package com.example.tnenglish.common.autoconfigure;

import com.example.tnenglish.common.ai.AiConnectionRegistry;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.AutoConfiguration;
import org.springframework.boot.autoconfigure.condition.ConditionalOnBean;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;

@AutoConfiguration(afterName={"org.springframework.boot.autoconfigure.jdbc.JdbcTemplateAutoConfiguration",
        "org.springframework.boot.autoconfigure.jdbc.DataSourceTransactionManagerAutoConfiguration",
        "org.springframework.boot.autoconfigure.orm.jpa.HibernateJpaAutoConfiguration"})
@ConditionalOnBean({JdbcTemplate.class, PlatformTransactionManager.class})
public class AiRegistryAutoConfiguration {
    @Bean(destroyMethod="close") @ConditionalOnMissingBean
    com.example.tnenglish.common.ai.AiAllowance aiAllowance(AiConnectionRegistry registry) {
        return new com.example.tnenglish.common.ai.AiAllowance(registry);
    }
    @Bean @ConditionalOnMissingBean
    com.example.tnenglish.common.ai.AiOperationScopeAspect aiOperationScopeAspect() {
        return new com.example.tnenglish.common.ai.AiOperationScopeAspect();
    }
    @Bean(destroyMethod="close") @ConditionalOnMissingBean
    com.example.tnenglish.common.ai.AiRuntimeMonitor aiRuntimeMonitor(JdbcTemplate jdbc, AiConnectionRegistry registry,
            @Value("${spring.application.name:}") String application,
            @Value("${app.ai-monitoring.enabled:false}") boolean enabled) {
        return new com.example.tnenglish.common.ai.AiRuntimeMonitor(jdbc, registry, application, enabled);
    }
    @Bean @ConditionalOnMissingBean
    AiConnectionRegistry aiConnectionRegistry(JdbcTemplate jdbc, PlatformTransactionManager manager,
            @Value("${app.ai-registry.key-file:C:/tnenglish/be-tnenglish/.local/secrets/ai-registry.key}") String keyFile,
            @Value("${app.ai-registry.enabled:false}") boolean enabled,
            @Value("${app.ai-registry.encryption-key:}") String encryptionKey,
            @Value("${spring.application.name:}") String application,
            @Value("${app.ai-registry.owner-url:http://localhost:8081}") String ownerUrl,
            @Value("${app.ai-registry.owner-trusted-http-origin:}") String trustedHttpOrigin,
            @Value("${app.ai-registry.service-token:}") String serviceToken) {
        var registry = new AiConnectionRegistry(jdbc,manager,keyFile,enabled,encryptionKey);
        String module=application.replaceFirst("^tnenglish-", "").replaceFirst("-service$", "");
        if(java.util.Set.of("reading","writing","vocabulary","dictation","shadowing","speaking").contains(module))
            registry.useOwner(new com.example.tnenglish.common.ai.AiRegistryClient(ownerUrl,module,serviceToken,trustedHttpOrigin));
        return registry;
    }
}
