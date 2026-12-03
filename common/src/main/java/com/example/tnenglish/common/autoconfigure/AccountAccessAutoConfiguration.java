package com.example.tnenglish.common.autoconfigure;

import com.example.tnenglish.common.security.AccountAccessStateProvider;
import com.example.tnenglish.common.security.AccountAccessVerifier;
import com.example.tnenglish.common.security.AccountStateJwtDecoder;
import com.example.tnenglish.common.security.HttpAccountAccessStateProvider;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.boot.autoconfigure.AutoConfiguration;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.context.annotation.Bean;
import org.springframework.core.env.Environment;
import org.springframework.security.oauth2.jwt.JwtDecoder;

/** Enforces live account state even when a service supplies its own security chain/decoder. */
@AutoConfiguration
@ConditionalOnWebApplication(type = ConditionalOnWebApplication.Type.SERVLET)
public class AccountAccessAutoConfiguration {
    @Bean
    @ConditionalOnMissingBean(AccountAccessStateProvider.class)
    AccountAccessStateProvider remoteAccountAccessStateProvider(Environment environment, ObjectMapper json) {
        return new HttpAccountAccessStateProvider(
                environment.getProperty("tnenglish.security.account-state.base-url",
                        environment.getProperty("AUTH_SERVICE_URL", "http://localhost:8083")),
                environment.getProperty("tnenglish.security.account-state.internal-token",
                        environment.getProperty("INTERNAL_API_TOKEN", "")),
                environment.getProperty("tnenglish.security.account-state.trusted-http-origin", ""), json);
    }

    @Bean
    AccountAccessVerifier accountAccessVerifier(AccountAccessStateProvider states) {
        return new AccountAccessVerifier(states);
    }

    @Bean
    static BeanPostProcessor accountStateJwtDecoderPostProcessor(ObjectProvider<AccountAccessVerifier> verifier) {
        return new BeanPostProcessor() {
            @Override
            public Object postProcessAfterInitialization(Object bean, String name) {
                if (bean instanceof JwtDecoder decoder && !(bean instanceof AccountStateJwtDecoder)) {
                    return new AccountStateJwtDecoder(decoder, verifier::getObject);
                }
                return bean;
            }
        };
    }
}
