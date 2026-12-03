package com.example.tnenglish.listening.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;

/** Protect admin catalog writes independently of the authenticated learner HTTP boundary. */
@Configuration
@EnableMethodSecurity
public class ShadowingCatalogSecurity {}
