package com.example.tnenglish.common.security;

import java.util.function.Supplier;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;

/** Decorates the service's existing signature/time decoder, retaining its cryptographic policy. */
public final class AccountStateJwtDecoder implements JwtDecoder {
    private final JwtDecoder delegate;
    private final Supplier<AccountAccessVerifier> verifier;

    public AccountStateJwtDecoder(JwtDecoder delegate, Supplier<AccountAccessVerifier> verifier) {
        this.delegate = delegate;
        this.verifier = verifier;
    }

    @Override
    public Jwt decode(String token) {
        Jwt jwt = delegate.decode(token);
        verifier.get().verify(jwt);
        return jwt;
    }
}
