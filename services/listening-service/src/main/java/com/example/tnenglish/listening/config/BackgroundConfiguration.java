package com.example.tnenglish.listening.config;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/** Disable all scheduled work explicitly for read-only startup inspection. */
@Configuration(proxyBeanMethods = false)
@EnableScheduling
@ConditionalOnProperty(prefix = "app.background", name = "enabled", havingValue = "true", matchIfMissing = true)
public class BackgroundConfiguration {
}
