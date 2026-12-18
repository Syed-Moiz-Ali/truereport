package com.truereport.shared.security;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.ratelimit.InMemoryRateLimitStore;
import com.truereport.shared.ratelimit.RateLimitStore;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.Duration;
import java.util.HexFormat;
import java.util.Map;

/**
 * Per-IP throttling for pre-auth endpoints (M0-07, spec rule 5/§L.4).
 * Sliding-window attempt log per (bucket, client IP), mirroring
 * {@code PublicReportRateLimitFilter}'s in-memory deque pattern.
 * Breach -> 429 RATE_LIMITED via {@link SecurityProblemWriter} with a
 * Retry-After header. Buckets: login 30, password/request 5,
 * password/reset 10, refresh 60, 2fa 10, sso (GET start + callback) 30 per
 * window (defaults tunable via truereport.auth.rate-limit.*). The public
 * signup bucket (M7-01) keeps its own window: 5 per hour by default
 * (truereport.signup.rate-limit.ip-max/ip-window, M7 §E). Raw IPs are
 * never logged or audited — only their SHA-256 hash.
 *
 * <p>M6-06: the attempt log lives in the shared {@link RateLimitStore}
 * (key {@code auth:<bucket>|<ip>}), so the limiter is unchanged when a second
 * instance flips {@code RATE_LIMIT_STORE} to jdbc.
 */
@Component
public class AuthRateLimitFilter extends OncePerRequestFilter {

    private static final Logger log = LoggerFactory.getLogger(AuthRateLimitFilter.class);

    private final ClientIpResolver clientIpResolver;
    private final SecurityProblemWriter problemWriter;
    private final MeterRegistry meterRegistry;
    private final FieldAuditService auditService;
    private final RateLimitStore rateLimitStore;
    private final Duration window;
    private final Duration signupWindow;
    private final int loginMax;
    private final int passwordRequestMax;
    private final int passwordResetMax;
    private final int refreshMax;
    private final int twoFactorMax;
    private final int ssoMax;
    private final int signupMax;

    @Autowired
    public AuthRateLimitFilter(ClientIpResolver clientIpResolver,
                               SecurityProblemWriter problemWriter,
                               MeterRegistry meterRegistry,
                               FieldAuditService auditService,
                               RateLimitStore rateLimitStore,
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
                               int ssoMax,
                               @Value("${truereport.signup.rate-limit.ip-window:PT1H}")
                               Duration signupWindow,
                               @Value("${truereport.signup.rate-limit.ip-max:5}") int signupMax) {
        this.clientIpResolver = clientIpResolver;
        this.problemWriter = problemWriter;
        this.meterRegistry = meterRegistry;
        this.auditService = auditService;
        this.rateLimitStore = rateLimitStore;
        this.window = window;
        this.signupWindow = signupWindow;
        this.loginMax = loginMax;
        this.passwordRequestMax = passwordRequestMax;
        this.passwordResetMax = passwordResetMax;
        this.refreshMax = refreshMax;
        this.twoFactorMax = twoFactorMax;
        this.ssoMax = ssoMax;
        this.signupMax = signupMax;
    }

    /** Keeps the pre-M6-06 signature for tests: its own in-memory store on the same clock. */
    public AuthRateLimitFilter(ClientIpResolver clientIpResolver,
                               SecurityProblemWriter problemWriter,
                               MeterRegistry meterRegistry,
                               FieldAuditService auditService,
                               Clock clock,
                               Duration window,
                               int loginMax,
                               int passwordRequestMax,
                               int passwordResetMax,
                               int refreshMax,
                               int twoFactorMax,
                               int ssoMax) {
        this(clientIpResolver, problemWriter, meterRegistry, auditService,
                new InMemoryRateLimitStore(clock), window, loginMax, passwordRequestMax,
                passwordResetMax, refreshMax, twoFactorMax, ssoMax, Duration.ofHours(1), 5);
    }

    /** Test constructor with explicit signup budget (M7-01). */
    public AuthRateLimitFilter(ClientIpResolver clientIpResolver,
                               SecurityProblemWriter problemWriter,
                               MeterRegistry meterRegistry,
                               FieldAuditService auditService,
                               Clock clock,
                               Duration window,
                               int loginMax,
                               int passwordRequestMax,
                               int passwordResetMax,
                               int refreshMax,
                               int twoFactorMax,
                               int ssoMax,
                               Duration signupWindow,
                               int signupMax) {
        this(clientIpResolver, problemWriter, meterRegistry, auditService,
                new InMemoryRateLimitStore(clock), window, loginMax, passwordRequestMax,
                passwordResetMax, refreshMax, twoFactorMax, ssoMax, signupWindow, signupMax);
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
        // M7-01: the public signup surface shares one per-IP bucket.
        if (uri.startsWith("/api/v1/public/signup/")) {
            return "signup";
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
            case "signup" -> signupMax;
            default -> twoFactorMax;
        };
    }

    /** The signup bucket runs on its own (hourly) window; every other bucket shares one. */
    private Duration windowFor(String bucket) {
        return "signup".equals(bucket) ? signupWindow : window;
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
        RateLimitStore.Decision decision = rateLimitStore.hit(
                "auth:" + bucket + "|" + ip, windowFor(bucket), maxFor(bucket));
        if (decision.allowed()) {
            filterChain.doFilter(request, response);
            return;
        }
        long retryAfterSeconds = decision.retryAfterSeconds();
        String ipHash = sha256Hex(ip);
        meterRegistry.counter("truereport.auth.rate_limited", "path", bucket).increment();
        // ipHash only in metadata; request passed nowhere, so no raw IP is
        // written to ip_address either (M0-07 invariant preserved).
        auditService.recordActor(null, null, "AUTH_RATE_LIMITED", "AUTH", null,
                Map.of("ipHash", ipHash), "RATE_LIMITED", null, null);
        log.warn("Auth rate limit exceeded path={} ipHash={}", bucket, ipHash);
        problemWriter.commenceRateLimited(request, response, retryAfterSeconds);
    }

    /** Visible for tests: current number of tracked (bucket, IP) keys in the in-memory store. */
    int trackedKeys() {
        return rateLimitStore instanceof InMemoryRateLimitStore memory ? memory.trackedKeys() : -1;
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
