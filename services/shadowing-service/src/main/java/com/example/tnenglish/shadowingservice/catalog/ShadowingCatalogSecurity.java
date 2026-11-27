package com.example.tnenglish.shadowingservice.catalog;

import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;

/** Protect admin catalog writes independently of the authenticated learner HTTP boundary. */
@Configuration
@EnableMethodSecurity
public class ShadowingCatalogSecurity {}
