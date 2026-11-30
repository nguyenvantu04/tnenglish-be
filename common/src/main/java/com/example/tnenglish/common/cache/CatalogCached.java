package com.example.tnenglish.common.cache;

import java.lang.annotation.*;

/** Only for public, user-independent catalog DTOs, never entities, permissions or attempts. */
@Target(ElementType.METHOD)
@Retention(RetentionPolicy.RUNTIME)
public @interface CatalogCached {
    int seconds() default 30;
    String condition() default "true";
    /** Optional SpEL key; default serializes all arguments, preserving nulls and argument boundaries. */
    String key() default "";
}
