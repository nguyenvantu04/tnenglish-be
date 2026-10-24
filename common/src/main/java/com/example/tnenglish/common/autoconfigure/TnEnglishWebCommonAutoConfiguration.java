package com.example.tnenglish.common.autoconfigure;

import com.example.tnenglish.common.exception.GlobalExceptionHandler;
import org.springframework.boot.autoconfigure.AutoConfiguration;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.context.annotation.Bean;

/**
 * Đăng ký {@link GlobalExceptionHandler} dùng chung (bật bằng
 * {@code tnenglish.exception-handler.enabled=true}). Service đã có handler
 * riêng thì không bật (hoặc handler của service được ưu tiên vì @ConditionalOnMissingBean).
 */
@AutoConfiguration
@ConditionalOnWebApplication(type = ConditionalOnWebApplication.Type.SERVLET)
@ConditionalOnProperty(prefix = "tnenglish.exception-handler", name = "enabled", havingValue = "true")
public class TnEnglishWebCommonAutoConfiguration {

    @Bean
    @ConditionalOnMissingBean
    GlobalExceptionHandler globalExceptionHandler() {
        return new GlobalExceptionHandler();
    }
}
