package com.truereport.shared.web;

import com.truereport.identity.ApiKeyPrincipal;
import com.truereport.shared.security.ApiKeyAuthentication;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.slf4j.MDC;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;

import java.util.Set;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * M6-08: the MDC carries a stable caller id for every log line - the JWT
 * {@code uid} claim (never the email subject) or the API-key prefix - and it
 * is removed when the request finishes.
 */
class MdcUserFilterTest {

    private final MdcUserFilter filter = new MdcUserFilter();

    @AfterEach
    void clear() {
        SecurityContextHolder.clearContext();
        MDC.clear();
    }

    private String userIdDuringChain() throws Exception {
        AtomicReference<String> during = new AtomicReference<>();
        filter.doFilter(new MockHttpServletRequest(), new MockHttpServletResponse(),
                (request, response) -> during.set(MDC.get(RequestLogContext.USER_MDC_KEY)));
        return during.get();
    }

    @Test
    void jwtUsesUidClaimNotTheEmailSubject() throws Exception {
        UUID uid = UUID.randomUUID();
        Jwt jwt = Jwt.withTokenValue("token")
                .header("alg", "HS256")
                .subject("someone@example.test")
                .claim("uid", uid.toString())
                .build();
        SecurityContextHolder.getContext().setAuthentication(new JwtAuthenticationToken(jwt));

        assertEquals(uid.toString(), userIdDuringChain());
        assertNull(MDC.get(RequestLogContext.USER_MDC_KEY), "MDC must be cleaned");
    }

    @Test
    void apiKeyUsesThePrefix() throws Exception {
        ApiKeyPrincipal principal = new ApiKeyPrincipal(UUID.randomUUID(), UUID.randomUUID(),
                null, "trk_ab12", "integration", Set.of("jobs:read"));
        SecurityContextHolder.getContext().setAuthentication(new ApiKeyAuthentication(principal));

        assertEquals("api-key:trk_ab12", userIdDuringChain());
    }

    @Test
    void anonymousLeavesMdcEmpty() throws Exception {
        assertNull(userIdDuringChain());
    }
}
