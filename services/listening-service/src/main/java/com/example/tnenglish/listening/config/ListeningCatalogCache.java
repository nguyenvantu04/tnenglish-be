package com.example.tnenglish.listening.config;

import com.example.tnenglish.common.cache.CatalogCacheAspect;
import com.example.tnenglish.common.cache.CatalogCached;
import com.example.tnenglish.common.cache.CatalogResponseCache;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.aspectj.lang.ProceedingJoinPoint;
import org.aspectj.lang.annotation.Around;
import org.aspectj.lang.annotation.Aspect;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.data.redis.connection.RedisConnectionFactory;
import org.springframework.data.redis.core.StringRedisTemplate;

/** Preserve logical-module Redis generations/namespaces and the existing post-commit cache policy. */
@Configuration(proxyBeanMethods = false)
@ConditionalOnProperty(prefix = "tnenglish.catalog-cache", name = "enabled", havingValue = "true")
public class ListeningCatalogCache {
    @Bean ModuleCacheAspect listeningCatalogCacheAspect(RedisConnectionFactory redis, ObjectMapper json) {
        var template = new StringRedisTemplate(redis);
        return new ModuleCacheAspect(
                new CatalogCacheAspect(new CatalogResponseCache(template, json, "tnenglish-dictation-service"), json),
                new CatalogCacheAspect(new CatalogResponseCache(template, json, "tnenglish-shadowing-service"), json));
    }
    @Aspect
    @Order(Ordered.HIGHEST_PRECEDENCE + 100)
    public static class ModuleCacheAspect {
        private final CatalogCacheAspect dictation;
        private final CatalogCacheAspect shadowing;
        ModuleCacheAspect(CatalogCacheAspect dictation, CatalogCacheAspect shadowing) {
            this.dictation = dictation; this.shadowing = shadowing;
        }
        private CatalogCacheAspect owner(ProceedingJoinPoint call) {
            Class<?> type = org.springframework.aop.support.AopUtils.getTargetClass(call.getTarget());
            // Capabilities now share controller/service packages. Attribute cache ownership by concrete type,
            // never by a broad package prefix that would invalidate or read the other catalog.
            if (java.util.Set.of(
                    com.example.tnenglish.listening.controller.DictationCategoriesController.class,
                    com.example.tnenglish.listening.controller.DictationClassificationController.class,
                    com.example.tnenglish.listening.controller.DictationPublicTopicsController.class,
                    com.example.tnenglish.listening.controller.DictationTopicsController.class,
                    com.example.tnenglish.listening.repository.DictationTopicProjection.class,
                    com.example.tnenglish.listening.service.impl.DictationImplement.class,
                    com.example.tnenglish.listening.service.impl.DictationProcessingImplement.class).contains(type)) return dictation;
            if (java.util.Set.of(
                    com.example.tnenglish.listening.controller.ShadowingCategoriesController.class,
                    com.example.tnenglish.listening.controller.ShadowingClassificationController.class,
                    com.example.tnenglish.listening.service.ShadowingCatalogService.class).contains(type)) return shadowing;
            throw new IllegalStateException("Unknown Listening catalog cache owner");
        }
        @Around(value = "@annotation(policy)", argNames = "call,policy")
        public Object read(ProceedingJoinPoint call, CatalogCached policy) throws Throwable { return owner(call).read(call, policy); }
        @Around("@annotation(com.example.tnenglish.common.cache.CatalogChanged)")
        public Object changed(ProceedingJoinPoint call) throws Throwable { return owner(call).changed(call); }
    }
}
