package com.truereport.shared.security;

import com.truereport.identity.ApiKeyPrincipal;
import org.springframework.security.authentication.AbstractAuthenticationToken;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;

import java.util.Collection;
import java.util.List;
import java.util.Locale;

/**
 * M5-02: authentication token for a request bearing a valid {@code X-API-Key}
 * (M5-enterprise §E). The principal is the service principal resolved from
 * the key row; authorities are the key's scopes as {@code APIKEY_JOBS_READ}
 * style names - never a {@code ROLE_*} authority, so an API key can never
 * satisfy an existing role matcher by itself. Endpoints opt in explicitly
 * with {@code hasAuthority('APIKEY_...')}.
 */
public final class ApiKeyAuthentication extends AbstractAuthenticationToken {

    public static final String AUTHORITY_PREFIX = "APIKEY_";

    private final ApiKeyPrincipal principal;

    public ApiKeyAuthentication(ApiKeyPrincipal principal) {
        super(authorities(principal));
        this.principal = principal;
        setAuthenticated(true);
    }

    private static Collection<GrantedAuthority> authorities(ApiKeyPrincipal principal) {
        List<GrantedAuthority> granted = principal.scopes().stream()
                .map(scope -> (GrantedAuthority) new SimpleGrantedAuthority(authority(scope)))
                .toList();
        return List.copyOf(granted);
    }

    /** {@code jobs:read} -> {@code APIKEY_JOBS_READ}. */
    public static String authority(String scope) {
        return AUTHORITY_PREFIX + scope.toUpperCase(Locale.ROOT).replace(':', '_');
    }

    @Override
    public Object getCredentials() {
        return null;
    }

    @Override
    public ApiKeyPrincipal getPrincipal() {
        return principal;
    }

    @Override
    public String getName() {
        return "api-key:" + principal.prefix();
    }
}
