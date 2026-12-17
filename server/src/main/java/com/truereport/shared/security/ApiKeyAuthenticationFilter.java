package com.truereport.shared.security;

import com.truereport.identity.ApiKeyPrincipal;
import com.truereport.identity.ApiKeyService;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Optional;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * M5-02: {@code X-API-Key} authentication (M5-enterprise §E), running before
 * the JWT bearer filter.
 *
 * <p>Deliberately narrow so the JWT chain is untouched:
 * <ul>
 *   <li>Only the {@code X-API-Key} header is read. A request that also carries
 *   {@code Authorization} is left entirely to the JWT resource server, so
 *   existing clients and tests behave exactly as before.</li>
 *   <li>A valid key is authenticated with {@code APIKEY_<SCOPE>} authorities
 *   only - never {@code ROLE_*}. Deny-by-default: the request path must be
 *   explicitly mapped to one of the key's scopes ({@link #scopeAllows}), so a
 *   key can never reach a JWT-only controller.</li>
 *   <li>Invalid/revoked/expired key -> 401 {@code API_KEY_INVALID};
 *   unmapped path -> 403 {@code API_KEY_SCOPE}; over the per-key rate ->
 *   429 {@code API_KEY_RATE_LIMITED} (§F error contract).</li>
 * </ul>
 * The raw key value is never logged, audited or stored - only its SHA-256 is
 * looked up, and the hashed client IP is written to {@code last_used_ip_hash}.
 */
@Component
public class ApiKeyAuthenticationFilter extends OncePerRequestFilter {

    public static final String HEADER = "X-API-Key";

    /** v1 callable surface: scope -> method + path. Everything else is denied. */
    private static final Pattern JOB_DETAIL = Pattern.compile(
            "^/api/v1/workshop/jobs/[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}"
                    + "-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$");

    private final ApiKeyService keys;
    private final ApiKeyRateLimiter rateLimiter;
    private final ClientIpResolver clientIpResolver;
    private final SecurityProblemWriter problemWriter;
    private final MeterRegistry meterRegistry;

    public ApiKeyAuthenticationFilter(ApiKeyService keys,
                                      ApiKeyRateLimiter rateLimiter,
                                      ClientIpResolver clientIpResolver,
                                      SecurityProblemWriter problemWriter,
                                      MeterRegistry meterRegistry) {
        this.keys = keys;
        this.rateLimiter = rateLimiter;
        this.clientIpResolver = clientIpResolver;
        this.problemWriter = problemWriter;
        this.meterRegistry = meterRegistry;
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        String header = request.getHeader(HEADER);
        return header == null || header.isBlank()
                || request.getHeader(HttpHeaders.AUTHORIZATION) != null
                || "OPTIONS".equalsIgnoreCase(request.getMethod());
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                    FilterChain filterChain) throws ServletException, IOException {
        String raw = request.getHeader(HEADER).trim();
        // Rate limit before the database: buckets key on SHA-256 of the
        // presented credential, so a flood of guesses costs no queries.
        ApiKeyRateLimiter.Decision rate = rateLimiter.acquire(
                java.util.HexFormat.of().formatHex(ApiKeyService.hash(raw)));
        if (!rate.allowed()) {
            count("rate_limited");
            problemWriter.commenceApiKeyRateLimited(request, response, rate.retryAfterSeconds());
            return;
        }
        Optional<ApiKeyPrincipal> resolved = keys.validate(raw);
        if (resolved.isEmpty()) {
            count("invalid");
            problemWriter.commenceApiKey(request, response, HttpStatus.UNAUTHORIZED,
                    "API_KEY_INVALID", "error.apiKey.invalid");
            return;
        }
        ApiKeyPrincipal principal = resolved.get();
        if (!scopeAllows(principal.scopes(), request.getMethod(), request.getRequestURI())) {
            count("scope_denied");
            problemWriter.commenceApiKey(request, response, HttpStatus.FORBIDDEN,
                    "API_KEY_SCOPE", "error.apiKey.scope");
            return;
        }
        keys.touchUsage(principal.keyId(), clientIpResolver.resolve(request));
        count("ok");
        SecurityContextHolder.getContext()
                .setAuthentication(new ApiKeyAuthentication(principal));
        filterChain.doFilter(request, response);
    }

    /**
     * The only paths a key may call in v1. {@code jobs:read} reuses the
     * workshop job reads (branch binding is enforced by the key principal);
     * {@code jobs:create} and {@code reports:read} are reserved until their
     * endpoints are API-key-enabled.
     */
    static boolean scopeAllows(Set<String> scopes, String method, String path) {
        if (!"GET".equalsIgnoreCase(method)) {
            return false;
        }
        if (!scopes.contains(ApiKeyService.SCOPE_JOBS_READ)) {
            return false;
        }
        return "/api/v1/workshop/jobs".equals(path) || JOB_DETAIL.matcher(path).matches();
    }

    private void count(String result) {
        meterRegistry.counter("truereport.apikey.auth", "result", result).increment();
    }
}
