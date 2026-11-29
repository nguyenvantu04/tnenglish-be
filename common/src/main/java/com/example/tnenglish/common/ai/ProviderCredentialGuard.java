package com.example.tnenglish.common.ai;

import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

/** Do not combine a saved secret with any changed endpoint, even another path on the same host. */
public final class ProviderCredentialGuard {
    private ProviderCredentialGuard() {}
    public static void requireExplicitKey(String candidate, String current, String suppliedKey) {
        if(candidate==null) return;
        if(!normalize(candidate).equals(normalize(current))&&(suppliedKey==null||suppliedKey.isBlank()))
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"AI_ENDPOINT_CHANGE_REQUIRES_NEW_KEY");
    }
    private static String normalize(String value) { return value==null?"":value.strip().replaceAll("/+$",""); }
}
