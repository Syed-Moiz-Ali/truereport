package com.truereport.identity;

import java.util.Set;
import java.util.UUID;

/**
 * M5-02: the authenticated service principal behind an {@code X-API-Key}
 * request (M5-enterprise §E). No user, no session: the key row supplies the
 * organisation scope, the optional branch binding and the granted scopes.
 *
 * <p>Never carries the raw key or its hash - only the display prefix.
 */
public record ApiKeyPrincipal(UUID keyId, UUID organisationId, UUID workshopId,
                              String prefix, String name, Set<String> scopes) {

    public ApiKeyPrincipal {
        scopes = scopes == null ? Set.of() : Set.copyOf(scopes);
    }

    public boolean hasScope(String scope) {
        return scopes.contains(scope);
    }
}
