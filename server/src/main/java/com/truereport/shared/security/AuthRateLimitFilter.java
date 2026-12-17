package com.truereport.shared.security;

import com.truereport.shared.audit.FieldAuditService;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.HexFormat;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Per-IP throttling for pre-auth endpoints (M0-07, spec rule 5/§L.4).
 * Sliding-window attempt log per (bucket, client IP), mirroring
 * {@code PublicReportRateLimitFilter}'s in-memory deque pattern.
 * Breach -> 429 RATE_LIMITED via {@link SecurityProblemWriter} with a
 * Retry-After header. Buckets: login 30, password/request 5,
 * password/reset 10, refresh 60, 2fa 10, sso (GET start + callback) 30 per
 * window (defaults tunable via truereport.auth.rate-limit.*). Raw IPs are
 * never logged or audited — only their SHA-256 hash.
 */
@Component
public class AuthRateLimitFilter extends OncePerRequestFilter {

    private static final Logger log = LoggerFactory.getLogger(AuthRateLimitFilter.class);
    static final int MAX_TRACKED_KEYS = 10_000;

    private final ClientIpResolver clientIpResolver;
    private final SecurityProblemWriter problemWriter;
    private final MeterRegistry meterRegistry;
    private final FieldAuditService auditService;
    private final Clock clock;
    private final Duration window;
    private final int loginMax;
    private final int passwordRequestMax;
    private final int passwordResetMax;
    private final int refreshMax;
    private final int twoFactorMax;
    private final int ssoMax;
    private final Map<String, Deque<Instant>> hits = new ConcurrentHashMap<>();

    public AuthRateLimitFilter(ClientIpResolver clientIpResolver,
                               SecurityProblemWriter problemWriter,
                               MeterRegistry meterRegistry,
                               FieldAuditService auditService,
                               Clock clock,
                               @Value("${truereport.auth.rate-limit.window:PT10M}") Duration window,
                               @Value("${truereport.auth.rate-limit.login-max-attempts:30}") int loginMax,
                               @Value("${truereport.auth.rate-limit.password-request-max-attempts:5}")
                               int passwordRequestMax,
                               @Value("${truereport.auth.rate-limit.password-reset-max-attempts:10}")
                               int passwordResetMax,
                               @Value("${truereport.auth.rate-limit.refresh-max-attempts:60}") int refreshMax,
                               @Value("${truereport.auth.rate-limit.two-factor-max-attempts:10}")
                               int twoFactorMax,
                               @Value("${truereport.auth.rate-limit.sso-max-attempts:30}")
                               int ssoMax) {
        this.clientIpResolver = clientIpResolver;
        this.problemWriter = problemWriter;
        this.meterRegistry = meterRegistry;
        this.auditService = auditService;
        this.clock = clock;
        this.window = window;
        this.loginMax = loginMax;
        this.passwordRequestMax = passwordRequestMax;
        this.passwordResetMax = passwordResetMax;
        this.refreshMax = refreshMax;
        this.twoFactorMax = twoFactorMax;
        this.ssoMax = ssoMax;
    }

    static String bucketOf(HttpServletRequest request) {
        String uri = request.getRequestURI();
        if ("GET".equals(request.getMethod())) {
            // M5-09: SSO start + callback share the pre-auth limiter.
            return uri.startsWith("/api/v1/auth/sso/") ? "sso" : null;
        }
        if (!"POST".equals(request.getMethod())) {
            return null;
        }
        if ("/api/v1/auth/login".equals(uri)) {
            return "login";
        }
        if ("/api/v1/auth/refresh".equals(uri)) {
            return "refresh";
        }
        if ("/api/v1/auth/password/request".equals(uri)) {
            return "password-request";
        }
        if ("/api/v1/auth/password/reset".equals(uri)) {
            return "password-reset";
        }
        if (uri.startsWith("/api/v1/auth/2fa/")) {
            return "two-factor";
        }
        return null;
    }

    private int maxFor(String bucket) {
        return switch (bucket) {
            case "login" -> loginMax;
            case "password-request" -> passwordRequestMax;
            case "password-reset" -> passwordResetMax;
            case "refresh" -> refreshMax;
            case "sso" -> ssoMax;
            default -> twoFactorMax;
        };
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        return bucketOf(request) == null;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                    FilterChain filterChain) throws ServletException, IOException {
        String bucket = bucketOf(request);
        if (bucket == null) {
            filterChain.doFilter(request, response);
            return;
        }
        String ip = clientIpResolver.resolve(request);
        Instant now = clock.instant();
        String key = bucket + "|" + ip;
        Deque<Instant> attempts = hits.computeIfAbsent(key, ignored -> new ArrayDeque<>());
        boolean breached;
        long retryAfterSeconds = 0;
        synchronized (attempts) {
            Instant cutoff = now.minus(window);
            while (!attempts.isEmpty() && !attempts.peekFirst().isAfter(cutoff)) {
                attempts.removeFirst();
            }
            breached = attempts.size() >= maxFor(bucket);
            if (breached) {
                retryAfterSeconds = Math.max(1,
                        Duration.between(now, attempts.peekFirst().plus(window)).getSeconds());
            } else {
                attempts.addLast(now);
            }
        }
        evictExpiredIfOversized(now);
        if (!breached) {
            filterChain.doFilter(request, response);
            return;
        }
        String ipHash = sha256Hex(ip);
        meterRegistry.counter("truereport.auth.rate_limited", "path", bucket).increment();
        // ipHash only in metadata; request passed nowhere, so no raw IP is
        // written to ip_address either (M0-07 invariant preserved).
        auditService.recordActor(null, null, "AUTH_RATE_LIMITED", "AUTH", null,
                Map.of("ipHash", ipHash), "RATE_LIMITED", null, null);
        log.warn("Auth rate limit exceeded path={} ipHash={}", bucket, ipHash);
        problemWriter.commenceRateLimited(request, response, retryAfterSeconds);
    }

    private void evictExpiredIfOversized(Instant now) {
        if (hits.size() <= MAX_TRACKED_KEYS) {
            return;
        }
        Instant cutoff = now.minus(window);
        for (Map.Entry<String, Deque<Instant>> entry : hits.entrySet()) {
            Deque<Instant> attempts = entry.getValue();
            synchronized (attempts) {
                while (!attempts.isEmpty() && !attempts.peekFirst().isAfter(cutoff)) {
                    attempts.removeFirst();
                }
                if (attempts.isEmpty()) {
                    hits.remove(entry.getKey(), attempts);
                }
            }
        }
    }

    /** Visible for tests: current number of tracked (bucket, IP) keys. */
    int trackedKeys() {
        return hits.size();
    }

    private String sha256Hex(String value) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256")
                    .digest(String.valueOf(value).getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 unavailable", e);
        }
    }
}
