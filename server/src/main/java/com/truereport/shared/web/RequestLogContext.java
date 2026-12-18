package com.truereport.shared.web;

import com.truereport.shared.security.ApiKeyAuthentication;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.servlet.HandlerMapping;

/**
 * M6-08: request-scoped values that are safe to write to logs and error
 * trackers. The JWT subject is an email and is never used here: callers are
 * identified by the {@code uid} claim (a UUID) or the API-key prefix only.
 */
public final class RequestLogContext {

    /** MDC key carrying the caller id on every log line (an ECS field in prod). */
    public static final String USER_MDC_KEY = "userId";
    /** Bounded fallback when no handler pattern is available. */
    public static final String UNKNOWN_PATH = "UNKNOWN";
    private static final int MAX_LENGTH = 100;

    private RequestLogContext() {
    }

    public static String userId() {
        return userId(SecurityContextHolder.getContext().getAuthentication());
    }

    public static String userId(Authentication authentication) {
        String value = null;
        if (authentication instanceof JwtAuthenticationToken jwt) {
            value = jwt.getToken().getClaimAsString("uid");
        } else if (authentication instanceof ApiKeyAuthentication apiKey) {
            value = "api-key:" + apiKey.getPrincipal().prefix();
        }
        return bounded(value);
    }

    /**
     * Handler path template ({@code /api/v1/workshop/jobs/{id}}), never the
     * concrete URI: path variables and other request data stay out of metric
     * tags and error payloads.
     */
    public static String pathTemplate(HttpServletRequest request) {
        Object pattern = request.getAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE);
        String value = pattern == null ? null : pattern.toString();
        return value == null || value.isBlank() ? UNKNOWN_PATH : bounded(value);
    }

    /** Correlation id already put in the MDC by {@link RequestIdFilter}. */
    public static String requestId() {
        return org.slf4j.MDC.get(RequestIdFilter.MDC_KEY);
    }

    private static String bounded(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        String clean = value.replaceAll("[^A-Za-z0-9._:/{}-]", "_");
        return clean.length() <= MAX_LENGTH ? clean : clean.substring(0, MAX_LENGTH);
    }
}
