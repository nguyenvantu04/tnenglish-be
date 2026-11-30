package com.example.tnenglish.common.autoconfigure;

import com.example.tnenglish.common.cache.CatalogCacheAspect;
import com.example.tnenglish.common.cache.CatalogResponseCache;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.boot.autoconfigure.AutoConfiguration;
import org.springframework.boot.autoconfigure.condition.ConditionalOnClass;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.core.env.Environment;
import org.springframework.data.redis.connection.RedisConnectionFactory;
import org.springframework.data.redis.core.StringRedisTemplate;

/** Explicit opt-in, independent from API's existing Spring CacheManager/category cache. */
@AutoConfiguration(afterName = "org.springframework.boot.autoconfigure.data.redis.RedisAutoConfiguration")
@ConditionalOnClass(RedisConnectionFactory.class)
@ConditionalOnProperty(prefix = "tnenglish.catalog-cache", name = "enabled", havingValue = "true")
public class CatalogCacheAutoConfiguration {
    @Bean
    CatalogResponseCache catalogResponseCache(RedisConnectionFactory connections, ObjectMapper json, Environment env) {
        String service = env.getRequiredProperty("spring.application.name");
        if (!service.matches("[a-zA-Z0-9_-]+")) throw new IllegalArgumentException("Invalid catalog cache namespace");
        return new CatalogResponseCache(new StringRedisTemplate(connections), json, service);
    }

    @Bean
    CatalogCacheAspect catalogCacheAspect(CatalogResponseCache cache, ObjectMapper json) {
        return new CatalogCacheAspect(cache, json);
    }
}
