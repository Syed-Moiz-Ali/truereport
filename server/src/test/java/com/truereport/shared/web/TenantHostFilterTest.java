package com.truereport.shared.web;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.slf4j.MDC;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;

import java.util.List;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertSame;

/**
 * BRND-01: the Host -> slug rule is exact - one label under the configured
 * apex, reserved {@code www}/{@code api} excluded, port/case/trailing dot
 * normalised, and everything else (apex, localhost, IPs, foreign or
 * multi-label hosts, invalid labels, blank config) resolves to nothing. The
 * filter only sets presentation metadata (request attribute + MDC) and never
 * touches the authenticated principal.
 */
class TenantHostFilterTest {

    private static final String APEX = "example.com";

    private static TenantHostFilter filter(String apex) {
        return new TenantHostFilter(apex);
    }

    private static String run(TenantHostFilter filter, MockHttpServletRequest request,
                              AtomicReference<String> attributeDuring,
                              AtomicReference<String> mdcDuring) throws Exception {
        filter.doFilter(request, new MockHttpServletResponse(), (req, res) -> {
            attributeDuring.set((String) req.getAttribute(TenantHostFilter.SLUG_ATTRIBUTE));
            mdcDuring.set(MDC.get(TenantHostFilter.MDC_KEY));
        });
        return (String) request.getAttribute(TenantHostFilter.SLUG_ATTRIBUTE);
    }

    private static MockHttpServletRequest request(String host) {
        MockHttpServletRequest request = new MockHttpServletRequest();
        if (host != null) {
            request.addHeader("Host", host);
        }
        return request;
    }

    @AfterEach
    void clearSecurityContext() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void subdomainHostsResolveTheSingleLabelSlug() throws Exception {
        for (String host : List.of("acme.example.com", "ACME.Example.COM",
                "acme.example.com:8443", "acme.example.com.")) {
            assertEquals("acme",
                    run(filter(APEX), request(host), new AtomicReference<>(),
                            new AtomicReference<>()),
                    host);
        }
        assertEquals("acme", run(filter("Example.COM."), request("acme.example.com"),
                new AtomicReference<>(), new AtomicReference<>()), "apex is normalised too");
    }

    @Test
    void nonTenantHostsResolveNothing() throws Exception {
        for (String host : List.of("example.com", "www.example.com", "api.example.com",
                "localhost", "localhost:8080", "127.0.0.1", "127.0.0.1:8080", "[::1]:8080",
                "a.b.example.com", "example.com.evil.com", "notexample.com",
                "bad_label.example.com", "-acme.example.com", "acme-.example.com",
                "acme.example.com:not-a-port", "", " ")) {
            AtomicReference<String> mdcDuring = new AtomicReference<>();
            assertNull(run(filter(APEX), request(host), new AtomicReference<>(), mdcDuring),
                    host);
            assertNull(mdcDuring.get(), "no MDC entry for " + host);
        }
    }

    @Test
    void blankApexDisablesResolution() throws Exception {
        for (String apex : new String[]{null, "", "  "}) {
            assertNull(run(filter(apex), request("acme.example.com"),
                    new AtomicReference<>(), new AtomicReference<>()));
        }
    }

    @Test
    void setsAttributeAndMdcForTheChainAndCleansMdcAfterwards() throws Exception {
        MockHttpServletRequest request = request("acme.example.com");
        AtomicReference<String> attributeDuring = new AtomicReference<>();
        AtomicReference<String> mdcDuring = new AtomicReference<>();

        String attributeAfter = run(filter(APEX), request, attributeDuring, mdcDuring);

        assertEquals("acme", attributeDuring.get());
        assertEquals("acme", mdcDuring.get());
        assertEquals("acme", attributeAfter, "downstream code keeps the request attribute");
        assertNull(MDC.get(TenantHostFilter.MDC_KEY), "MDC is cleaned after the chain");
    }

    @Test
    void fallsBackToServerNameWhenTheHostHeaderIsMissing() throws Exception {
        MockHttpServletRequest request = new MockHttpServletRequest();
        request.setServerName("acme.example.com");

        assertEquals("acme", run(filter(APEX), request, new AtomicReference<>(),
                new AtomicReference<>()));
    }

    @Test
    void neverChangesTheAuthenticatedPrincipal() throws Exception {
        Authentication platform = new UsernamePasswordAuthenticationToken("platform-admin",
                null, List.of(new SimpleGrantedAuthority("ROLE_PLATFORM_ADMIN")));
        SecurityContextHolder.getContext().setAuthentication(platform);
        MockHttpServletRequest request = request("acme.example.com");
        AtomicReference<Authentication> authDuring = new AtomicReference<>();

        filter(APEX).doFilter(request, new MockHttpServletResponse(),
                (req, res) -> authDuring.set(
                        SecurityContextHolder.getContext().getAuthentication()));

        assertSame(platform, authDuring.get(),
                "a tenant host must not change the token-derived identity");
        assertSame(platform, SecurityContextHolder.getContext().getAuthentication());
        assertEquals("acme", request.getAttribute(TenantHostFilter.SLUG_ATTRIBUTE));
    }
}
