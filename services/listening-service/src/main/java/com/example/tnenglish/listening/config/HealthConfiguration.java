package com.example.tnenglish.listening.config;

import jakarta.servlet.Filter;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.boot.availability.ApplicationAvailability;
import org.springframework.boot.availability.ReadinessState;
import org.springframework.boot.web.servlet.FilterRegistrationBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.Ordered;

/** Preserve the private readiness URL; Gateway still blocks /internal/**. */
@Configuration(proxyBeanMethods = false)
public class HealthConfiguration {
    @Bean
    FilterRegistrationBean<Filter> runtimeReadiness(ApplicationAvailability availability) {
        var bean = new FilterRegistrationBean<Filter>((request, response, chain) -> {
            var http = (HttpServletRequest) request;
            var output = (HttpServletResponse) response;
            boolean ready = availability.getReadinessState() == ReadinessState.ACCEPTING_TRAFFIC;
            output.setStatus("GET".equals(http.getMethod()) ? ready ? 200 : 503 : 405);
            output.setContentType("application/json");
            output.setHeader("Cache-Control", "no-store");
            output.getWriter().write(ready ? "{\"status\":\"UP\"}" : "{\"status\":\"DOWN\"}");
        });
        bean.addUrlPatterns("/internal/runtime/health");
        bean.setOrder(Ordered.HIGHEST_PRECEDENCE);
        return bean;
    }
}
