package com.example.tnenglish.common.cache;

import java.lang.annotation.*;

/** Rotate the service-local catalog generation only after successful commit. */
@Target(ElementType.METHOD)
@Retention(RetentionPolicy.RUNTIME)
public @interface CatalogChanged {}
