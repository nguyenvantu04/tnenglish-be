package com.example.tnenglish.dictationworker.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;

/** Bật @PreAuthorize cho AdminDictationController (chain security từ common auto-config). */
@Configuration(proxyBeanMethods = false)
@EnableMethodSecurity
public class MethodSecurityConfig {
}
