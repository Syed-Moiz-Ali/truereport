package com.truereport.shared.error;

import com.truereport.shared.web.RequestIdFilter;
import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.slf4j.MDC;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.HttpRequestMethodNotSupportedException;
import org.springframework.web.servlet.HandlerMapping;

import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-08: 5xx responses only increment {@code truereport.errors{code,path}}
 * with bounded tags and produce one tracked error carrying the correlation id
 * and the caller id (never an email); 4xx and framework statuses stay
 * untouched.
 */
class ApiExceptionHandlerErrorTrackingTest {

    private final SimpleMeterRegistry registry = new SimpleMeterRegistry();
    private final List<ErrorTrackingService.ErrorContext> tracked = new ArrayList<>();
    private final ApiExceptionHandler handler = new ApiExceptionHandler(null, null, registry,
            (error, context) -> tracked.add(context));

    @AfterEach
    void clear() {
        MDC.clear();
        SecurityContextHolder.clearContext();
    }

    private MockHttpServletRequest request(String uri, String pattern) {
        MockHttpServletRequest request = new MockHttpServletRequest("GET", uri);
        if (pattern != null) {
            request.setAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE, pattern);
        }
        return request;
    }

    private void authenticate() {
        Jwt jwt = Jwt.withTokenValue("token").header("alg", "HS256")
                .subject("someone@example.test")
                .claim("uid", "11111111-1111-1111-1111-111111111111")
                .build();
        SecurityContextHolder.getContext().setAuthentication(new JwtAuthenticationToken(jwt));
        MDC.put(RequestIdFilter.MDC_KEY, "rid-9");
    }

    private Counter errors(String code, String path) {
        return registry.find("truereport.errors").tags("code", code, "path", path).counter();
    }

    @Test
    void unhandledExceptionCountsAndTracksWithBoundedContext() {
        authenticate();
        ResponseEntity<ProblemDetail> response = handler.handleUnexpected(
                new IllegalStateException("boom"), request("/api/v1/workshop/jobs/42",
                        "/api/v1/workshop/jobs/{id}"));

        assertEquals(HttpStatus.INTERNAL_SERVER_ERROR, response.getStatusCode());
        ProblemDetail detail = response.getBody();
        assertNotNull(detail);
        assertEquals("INTERNAL_ERROR", detail.getProperties().get("code"));
        assertEquals("rid-9", detail.getProperties().get("traceId"));

        Counter counter = errors("INTERNAL_ERROR", "/api/v1/workshop/jobs/{id}");
        assertNotNull(counter, "bounded code+path tags");
        assertEquals(1.0, counter.count());

        assertEquals(1, tracked.size());
        ErrorTrackingService.ErrorContext context = tracked.get(0);
        assertEquals("INTERNAL_ERROR", context.code());
        assertEquals(500, context.status());
        assertEquals("/api/v1/workshop/jobs/{id}", context.path());
        assertEquals("rid-9", context.requestId());
        assertEquals("11111111-1111-1111-1111-111111111111", context.userId(),
                "caller id is the uid claim, never the email subject");
    }

    @Test
    void apiExceptionWith5xxStatusIsCounted() {
        ResponseEntity<ProblemDetail> response = handler.handleApi(
                new ApiException(HttpStatus.INTERNAL_SERVER_ERROR, "REPORT_FAILED",
                        "error.internal", "boom"),
                request("/api/v1/workshop/reports/9", "/api/v1/workshop/reports/{id}"));

        assertEquals(HttpStatus.INTERNAL_SERVER_ERROR, response.getStatusCode());
        assertEquals(1.0, errors("REPORT_FAILED", "/api/v1/workshop/reports/{id}").count());
        assertEquals(1, tracked.size());
        assertNull(tracked.get(0).userId(), "anonymous request has no caller id");
    }

    @Test
    void clientErrorsAreNeitherCountedNorTracked() {
        handler.handleApi(ApiException.validation("THING_INVALID", "bad", List.of()),
                request("/api/v1/workshop/jobs", "/api/v1/workshop/jobs"));

        assertEquals(0, registry.getMeters().size(), "no meter for 4xx");
        assertEquals(0, tracked.size());
    }

    @Test
    void frameworkClientErrorsKeepTheirStatusAndStayUncounted() {
        ResponseEntity<ProblemDetail> response = handler.handleUnexpected(
                new HttpRequestMethodNotSupportedException("POST"),
                request("/api/v1/workshop/jobs", "/api/v1/workshop/jobs"));

        assertEquals(HttpStatus.METHOD_NOT_ALLOWED, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(0, registry.getMeters().size());
        assertEquals(0, tracked.size());
    }

    @Test
    void securityExceptionsAreRethrownForTheSecurityChain() {
        org.springframework.security.authorization.AuthorizationDeniedException denied =
                new org.springframework.security.authorization.AuthorizationDeniedException("Access Denied");
        org.springframework.security.access.AccessDeniedException rethrown = assertThrows(
                org.springframework.security.access.AccessDeniedException.class,
                () -> handler.rethrowSecurityException(denied));
        assertEquals(denied, rethrown, "the same exception reaches ExceptionTranslationFilter");
    }

    @Test
    void pathFallsBackToUnknownAndIsBounded() {
        handler.handleUnexpected(new IllegalStateException("boom"), request("/r/raw-id", null));
        assertNotNull(errors("INTERNAL_ERROR", "UNKNOWN"));

        String huge = "/api/v1/" + "a".repeat(300) + "<script>";
        handler.handleUnexpected(new IllegalStateException("boom"), request("/x", huge));

        List<String> paths = registry.find("truereport.errors").counters().stream()
                .flatMap(counter -> counter.getId().getTags().stream())
                .filter(tag -> tag.getKey().equals("path"))
                .map(tag -> tag.getValue())
                .toList();
        assertTrue(paths.contains("UNKNOWN"), "no handler pattern -> UNKNOWN");
        String bounded = paths.stream().filter(path -> !path.equals("UNKNOWN"))
                .findFirst().orElseThrow();
        assertEquals(100, bounded.length(), "path tag is capped");
        assertFalse(bounded.contains("<"), "path tag keeps only safe characters");
    }
}
