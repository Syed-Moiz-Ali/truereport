package com.truereport.shared.security;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.ApiKeyPrincipal;
import com.truereport.identity.ApiKeyService;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.core.context.SecurityContextHolder;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * M5-02: the X-API-Key filter contract - header precedence, 401/403/429 codes,
 * scope mapping and context population (M5-enterprise §E/§F).
 */
class ApiKeyAuthenticationFilterTest {

    private static final String RAW = "tr_testkey000000000000000000000000000000000000000";
    private static final Instant T0 = Instant.parse("2026-12-17T10:00:00Z");

    private ApiKeyService keys;
    private ApiKeyRateLimiter limiter;
    private ApiKeyAuthenticationFilter filter;

    @BeforeEach
    void setUp() {
        keys = Mockito.mock(ApiKeyService.class);
        limiter = new ApiKeyRateLimiter(8, Clock.fixed(T0, ZoneOffset.UTC));
        filter = new ApiKeyAuthenticationFilter(keys, limiter,
                new ClientIpResolver(0),
                new SecurityProblemWriter(new ObjectMapper()),
                new SimpleMeterRegistry());
    }

    @AfterEach
    void clearContext() {
        SecurityContextHolder.clearContext();
    }

    private static ApiKeyPrincipal principal(String... scopes) {
        return new ApiKeyPrincipal(UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID(),
                RAW.substring(0, 12), "Integration", Set.of(scopes));
    }

    private static MockHttpServletRequest request(String method, String path, String apiKey) {
        MockHttpServletRequest request = new MockHttpServletRequest(method, path);
        request.setRequestURI(path);
        if (apiKey != null) {
            request.addHeader(ApiKeyAuthenticationFilter.HEADER, apiKey);
        }
        return request;
    }

    @Test
    void noHeaderLeavesTheChainAlone() throws Exception {
        MockFilterChain chain = new MockFilterChain();
        filter.doFilter(request("GET", "/api/v1/workshop/jobs", null),
                new MockHttpServletResponse(), chain);
        assertTrue(chain.getRequest() != null, "chain must continue");
        assertNull(SecurityContextHolder.getContext().getAuthentication());
        verify(keys, never()).validate(anyString());
    }

    @Test
    void authorizationHeaderWinsOverTheApiKey() throws Exception {
        MockHttpServletRequest request = request("GET", "/api/v1/workshop/jobs", RAW);
        request.addHeader("Authorization", "Bearer jwt-value");
        MockFilterChain chain = new MockFilterChain();
        filter.doFilter(request, new MockHttpServletResponse(), chain);
        assertTrue(chain.getRequest() != null, "chain must continue");
        assertNull(SecurityContextHolder.getContext().getAuthentication());
        verify(keys, never()).validate(anyString());
    }

    @Test
    void invalidKeyIs401ApiKeyInvalid() throws Exception {
        when(keys.validate(RAW)).thenReturn(Optional.empty());
        MockHttpServletResponse response = new MockHttpServletResponse();
        MockFilterChain chain = new MockFilterChain();
        filter.doFilter(request("GET", "/api/v1/workshop/jobs", RAW), response, chain);
        assertEquals(401, response.getStatus());
        assertTrue(response.getContentAsString().contains("API_KEY_INVALID"),
                response.getContentAsString());
        assertNull(chain.getRequest(), "chain must stop on an invalid key");
    }

    @Test
    void exhaustedBucketIs429WithRetryAfter() throws Exception {
        when(keys.validate(RAW)).thenReturn(Optional.of(principal("jobs:read")));
        String bucketKey = java.util.HexFormat.of().formatHex(ApiKeyService.hash(RAW));
        for (int i = 0; i < 8; i++) {
            assertTrue(limiter.acquire(bucketKey, T0).allowed());
        }
        MockHttpServletResponse response = new MockHttpServletResponse();
        MockFilterChain chain = new MockFilterChain();
        filter.doFilter(request("GET", "/api/v1/workshop/jobs", RAW), response, chain);
        assertEquals(429, response.getStatus());
        assertTrue(response.getContentAsString().contains("API_KEY_RATE_LIMITED"),
                response.getContentAsString());
        assertTrue(response.getHeader("Retry-After") != null, "Retry-After expected");
        assertNull(chain.getRequest());
    }

    @Test
    void scopeDeniedIs403ApiKeyScope() throws Exception {
        when(keys.validate(RAW)).thenReturn(Optional.of(principal("reports:read")));
        MockHttpServletResponse response = new MockHttpServletResponse();
        MockFilterChain chain = new MockFilterChain();
        filter.doFilter(request("GET", "/api/v1/workshop/jobs", RAW), response, chain);
        assertEquals(403, response.getStatus());
        assertTrue(response.getContentAsString().contains("API_KEY_SCOPE"),
                response.getContentAsString());
        assertNull(chain.getRequest());

        // Write method on a read path is out of scope too.
        when(keys.validate(RAW)).thenReturn(Optional.of(principal("jobs:read")));
        MockHttpServletResponse postResponse = new MockHttpServletResponse();
        filter.doFilter(request("POST", "/api/v1/workshop/jobs", RAW), postResponse,
                new MockFilterChain());
        assertEquals(403, postResponse.getStatus());

        // Unmapped path (JWT-only endpoint) is denied, never reaching a controller.
        MockHttpServletResponse orgResponse = new MockHttpServletResponse();
        filter.doFilter(request("GET", "/api/v1/org/billing", RAW), orgResponse,
                new MockFilterChain());
        assertEquals(403, orgResponse.getStatus());
    }

    @Test
    void scopedKeyAuthenticatesTheJobReadGroup() throws Exception {
        ApiKeyPrincipal principal = principal("jobs:read");
        when(keys.validate(RAW)).thenReturn(Optional.of(principal));
        MockFilterChain chain = new MockFilterChain();
        filter.doFilter(request("GET", "/api/v1/workshop/jobs", RAW),
                new MockHttpServletResponse(), chain);
        assertTrue(chain.getRequest() != null, "chain must continue");
        var authentication = SecurityContextHolder.getContext().getAuthentication();
        assertTrue(authentication instanceof ApiKeyAuthentication);
        assertTrue(authentication.getAuthorities().stream()
                .anyMatch(authority -> "APIKEY_JOBS_READ".equals(authority.getAuthority())));
        assertFalse(authentication.getAuthorities().stream()
                .anyMatch(authority -> authority.getAuthority().startsWith("ROLE_")),
                "an API key must never carry a user role");
        verify(keys).touchUsage(any(), any());
    }
}
