package com.truereport.shared.security;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.audit.FieldAuditService;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import jakarta.servlet.FilterChain;
import jakarta.servlet.http.HttpServletRequest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

import java.io.IOException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M0-07 (spec §L.4): deterministic window behaviour with an injected
 * clock — 30 logins pass, the 31st is 429 with the RATE_LIMITED
 * envelope; other IPs and other buckets are unaffected; advancing the
 * clock past the window restores access; spoofed XFF does not move
 * the bucket by default.
 */
class AuthRateLimitFilterTest {

    private static final Instant START = Instant.parse("2026-12-15T10:00:00Z");

    private final AtomicReference<Instant> now = new AtomicReference<>(START);
    private final List<HttpServletRequest> passed = new ArrayList<>();
    private MeterRegistry meterRegistry;
    private FieldAuditService auditService;
    private AuthRateLimitFilter filter;

    private final Clock clock = new Clock() {
        @Override
        public ZoneOffset getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(java.time.ZoneId zone) {
            return this;
        }

        @Override
        public Instant instant() {
            return now.get();
        }
    };

    @BeforeEach
    void setup() {
        meterRegistry = new SimpleMeterRegistry();
        auditService = Mockito.mock(FieldAuditService.class);
        passed.clear();
        filter = new AuthRateLimitFilter(
                new ClientIpResolver(0),
                new SecurityProblemWriter(new ObjectMapper()),
                meterRegistry,
                auditService,
                clock,
                Duration.ofMinutes(10),
                30, 5, 10, 60, 10, 30);
    }

    private MockHttpServletRequest request(String method, String uri, String remoteAddr) {
        MockHttpServletRequest request = new MockHttpServletRequest(method, uri);
        request.setRequestURI(uri);
        request.setRemoteAddr(remoteAddr);
        return request;
    }

    private int attempt(MockHttpServletRequest request) throws Exception {
        MockHttpServletResponse response = new MockHttpServletResponse();
        FilterChain chain = (req, res) -> passed.add((HttpServletRequest) req);
        filter.doFilter(request, response, chain);
        return response.getStatus();
    }

    @Test
    void thirtyLoginsPassThirtyFirstIs429WithEnvelope() throws Exception {
        for (int i = 0; i < 30; i++) {
            assertEquals(200, attempt(request("POST", "/api/v1/auth/login", "203.0.113.9")),
                    "attempt " + (i + 1) + " must pass");
        }
        MockHttpServletResponse blocked = new MockHttpServletResponse();
        filter.doFilter(request("POST", "/api/v1/auth/login", "203.0.113.9"), blocked,
                (req, res) -> passed.add((HttpServletRequest) req));
        assertEquals(429, blocked.getStatus());
        assertEquals("application/problem+json", blocked.getContentType());
        String body = blocked.getContentAsString();
        assertTrue(body.contains("\"code\":\"RATE_LIMITED\""), body);
        assertTrue(body.contains("\"messageKey\":\"error.rateLimited\""), body);
        assertTrue(body.contains("\"status\":429"), body);
        String retryAfter = blocked.getHeader("Retry-After");
        assertNotNull(retryAfter);
        long seconds = Long.parseLong(retryAfter);
        assertTrue(seconds > 0 && seconds <= 600, "Retry-After=" + seconds);
        assertEquals(30, passed.size());
    }

    @Test
    void otherIpAndOtherBucketsUnaffectedAndWindowExpiryRestores() throws Exception {
        for (int i = 0; i < 30; i++) {
            attempt(request("POST", "/api/v1/auth/login", "203.0.113.9"));
        }
        assertEquals(429, attempt(request("POST", "/api/v1/auth/login", "203.0.113.9")));
        // Another IP has its own bucket.
        assertEquals(200, attempt(request("POST", "/api/v1/auth/login", "198.51.100.2")));
        // Same IP, different bucket (refresh) is unaffected.
        assertEquals(200, attempt(request("POST", "/api/v1/auth/refresh", "203.0.113.9")));

        // Advance past the window: the original IP succeeds again.
        now.set(START.plus(Duration.ofMinutes(11)));
        assertEquals(200, attempt(request("POST", "/api/v1/auth/login", "203.0.113.9")));
    }

    @Test
    void bucketsAreScopedPerPath() throws Exception {
        // password/request budget is 5: sixth attempt is 429 while login still passes.
        for (int i = 0; i < 5; i++) {
            assertEquals(200, attempt(request("POST", "/api/v1/auth/password/request", "203.0.113.9")));
        }
        assertEquals(429, attempt(request("POST", "/api/v1/auth/password/request", "203.0.113.9")));
        assertEquals(200, attempt(request("POST", "/api/v1/auth/password/reset", "203.0.113.9")));
        assertEquals(200, attempt(request("POST", "/api/v1/auth/login", "203.0.113.9")));
        // 2fa bucket: 10 pass, 11th blocked.
        for (int i = 0; i < 10; i++) {
            assertEquals(200, attempt(request("POST", "/api/v1/auth/2fa/verify", "203.0.113.9")));
        }
        assertEquals(429, attempt(request("POST", "/api/v1/auth/2fa/verify", "203.0.113.9")));
    }

    @Test
    void ssoGetEndpointsShareTheirOwnBucket() throws Exception {
        // M5-09: both SSO GETs count against the sso bucket (30 here)...
        for (int i = 0; i < 30; i++) {
            String uri = i % 2 == 0
                    ? "/api/v1/auth/sso/acme/login"
                    : "/api/v1/auth/sso/callback";
            assertEquals(200, attempt(request("GET", uri, "203.0.113.9")),
                    "attempt " + (i + 1) + " must pass");
        }
        assertEquals(429, attempt(request("GET", "/api/v1/auth/sso/acme/login", "203.0.113.9")));
        // ...without touching the login bucket or other GETs.
        assertEquals(200, attempt(request("POST", "/api/v1/auth/login", "203.0.113.9")));
        assertEquals(200, attempt(request("GET", "/api/v1/auth/me", "203.0.113.9")));
    }

    @Test
    void signupBucketUsesItsOwnHourlyWindow() throws Exception {
        // M7-01: 5 per hour, independent from the shared 10-minute window.
        AuthRateLimitFilter hourly = new AuthRateLimitFilter(
                new ClientIpResolver(0),
                new SecurityProblemWriter(new ObjectMapper()),
                meterRegistry,
                auditService,
                clock,
                Duration.ofMinutes(10),
                30, 5, 10, 60, 10, 30,
                Duration.ofHours(1), 5);
        for (int i = 0; i < 5; i++) {
            MockHttpServletResponse response = new MockHttpServletResponse();
            hourly.doFilter(request("POST", "/api/v1/public/signup/request-verification", "203.0.113.9"),
                    response, (req, res) -> passed.add((HttpServletRequest) req));
            assertEquals(200, response.getStatus(), "attempt " + (i + 1) + " must pass");
        }
        MockHttpServletResponse blocked = new MockHttpServletResponse();
        hourly.doFilter(request("POST", "/api/v1/public/signup/request-verification", "203.0.113.9"),
                blocked, (req, res) -> passed.add((HttpServletRequest) req));
        assertEquals(429, blocked.getStatus());

        // 11 minutes later the 10-minute buckets would reset; signup has not.
        now.set(START.plus(Duration.ofMinutes(11)));
        MockHttpServletResponse stillBlocked = new MockHttpServletResponse();
        hourly.doFilter(request("POST", "/api/v1/public/signup/request-verification", "203.0.113.9"),
                stillBlocked, (req, res) -> passed.add((HttpServletRequest) req));
        assertEquals(429, stillBlocked.getStatus());

        // Past the hour the sliding window is empty again.
        now.set(START.plus(Duration.ofMinutes(61)));
        MockHttpServletResponse recovered = new MockHttpServletResponse();
        hourly.doFilter(request("POST", "/api/v1/public/signup/request-verification", "203.0.113.9"),
                recovered, (req, res) -> passed.add((HttpServletRequest) req));
        assertEquals(200, recovered.getStatus());
    }

    @Test
    void spoofedXForwardedForDoesNotResetTheBucketByDefault() throws Exception {        for (int i = 0; i < 30; i++) {
            attempt(request("POST", "/api/v1/auth/login", "203.0.113.9"));
        }
        MockHttpServletRequest spoofed = request("POST", "/api/v1/auth/login", "203.0.113.9");
        spoofed.addHeader("X-Forwarded-For", "198.51.100.99");
        assertEquals(429, attempt(spoofed));
    }

    @Test
    void nonScopedPathsAreNeverLimited() throws Exception {
        for (int i = 0; i < 40; i++) {
            assertEquals(200, attempt(request("GET", "/actuator/health", "203.0.113.9")));
            assertEquals(200, attempt(request("GET", "/r/abc123", "203.0.113.9")));
            assertEquals(200, attempt(request("GET", "/api/v1/auth/me", "203.0.113.9")));
        }
    }

    @Test
    void breachEmitsCounterAndAuditWithIpHashOnly() throws Exception {
        for (int i = 0; i < 31; i++) {
            attempt(request("POST", "/api/v1/auth/login", "203.0.113.9"));
        }
        assertEquals(1.0, meterRegistry.get("truereport.auth.rate_limited")
                .tag("path", "login").counter().count());
        var invocation = Mockito.mockingDetails(auditService).getInvocations().stream()
                .filter(call -> call.getMethod().getName().equals("recordActor"))
                .findFirst().orElseThrow();
        Object metadataArg = invocation.getArgument(5);
        String metadata = String.valueOf(metadataArg);
        assertTrue(metadata.contains("ipHash"), metadata);
        assertTrue(!metadata.contains("203.0.113.9"), metadata);
    }

    private void assertNotNull(String value) {
        org.junit.jupiter.api.Assertions.assertNotNull(value);
    }

    @Test
    void expiredEntriesAreEvictedKeepingTheMapBounded() throws Exception {
        AtomicInteger counter = new AtomicInteger();
        for (int i = 0; i < 20_000; i++) {
            String ip = "203.0." + (i / 250) + "." + (i % 250);
            attempt(request("POST", "/api/v1/auth/login", ip));
            counter.incrementAndGet();
        }
        now.set(START.plus(Duration.ofMinutes(11)));
        // The next request triggers the opportunistic eviction sweep.
        assertEquals(200, attempt(request("POST", "/api/v1/auth/login", "203.0.113.9")));
        assertTrue(filter.trackedKeys() <= 10_000,
                "map must stay bounded, was " + filter.trackedKeys());
    }

    @Test
    void concurrentAttemptsNeverExceedTheLimit() throws Exception {
        int threads = 8;
        int perThread = 10;
        java.util.concurrent.ExecutorService pool =
                java.util.concurrent.Executors.newFixedThreadPool(threads);
        java.util.concurrent.CountDownLatch ready = new java.util.concurrent.CountDownLatch(threads);
        java.util.concurrent.CountDownLatch go = new java.util.concurrent.CountDownLatch(1);
        AtomicInteger accepted = new AtomicInteger();
        java.util.List<java.util.concurrent.Future<?>> futures = new ArrayList<>();
        for (int t = 0; t < threads; t++) {
            futures.add(pool.submit(() -> {
                ready.countDown();
                go.await();
                for (int i = 0; i < perThread; i++) {
                    MockHttpServletRequest req = request("POST", "/api/v1/auth/login", "203.0.113.9");
                    MockHttpServletResponse res = new MockHttpServletResponse();
                    try {
                        filter.doFilter(req, res, (q, s) -> {
                        });
                    } catch (Exception e) {
                        throw new IllegalStateException(e);
                    }
                    if (res.getStatus() == 200) {
                        accepted.incrementAndGet();
                    }
                }
                return null;
            }));
        }
        ready.await();
        go.countDown();
        for (var f : futures) {
            f.get();
        }
        pool.shutdown();
        assertEquals(30, accepted.get(), "exactly the budget may pass under concurrency");
    }
}
