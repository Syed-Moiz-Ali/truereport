package com.truereport.shared.security;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.web.RequestIdFilter;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.MDC;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ProblemDetail;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.web.AuthenticationEntryPoint;
import org.springframework.security.web.access.AccessDeniedHandler;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.net.URI;

@Component
public class SecurityProblemWriter implements AuthenticationEntryPoint, AccessDeniedHandler {

    private final ObjectMapper objectMapper;

    public SecurityProblemWriter(ObjectMapper objectMapper) {
        this.objectMapper = objectMapper;
    }

    @Override
    public void commence(HttpServletRequest request, HttpServletResponse response,
                         AuthenticationException authException) throws IOException {
        write(request, response, HttpStatus.UNAUTHORIZED, "UNAUTHENTICATED", "error.unauthenticated");
    }

    @Override
    public void handle(HttpServletRequest request, HttpServletResponse response,
                       AccessDeniedException accessDeniedException) throws IOException {
        write(request, response, HttpStatus.FORBIDDEN, "FORBIDDEN", "error.forbidden");
    }

    /** M0-07: 429 for the auth rate-limit filter, same envelope + Retry-After. */
    public void commenceRateLimited(HttpServletRequest request, HttpServletResponse response,
                                    long retryAfterSeconds) throws IOException {
        response.setHeader("Retry-After", Long.toString(retryAfterSeconds));
        write(request, response, HttpStatus.TOO_MANY_REQUESTS, "RATE_LIMITED", "error.rateLimited");
    }

    /**
     * M5-02: API key failures use the same problem envelope with the §F codes
     * (401 API_KEY_INVALID, 403 API_KEY_SCOPE).
     */
    public void commenceApiKey(HttpServletRequest request, HttpServletResponse response,
                               HttpStatus status, String code, String messageKey)
            throws IOException {
        write(request, response, status, code, messageKey);
    }

    /** M5-02: 429 API_KEY_RATE_LIMITED, same envelope + Retry-After. */
    public void commenceApiKeyRateLimited(HttpServletRequest request, HttpServletResponse response,
                                          long retryAfterSeconds) throws IOException {
        response.setHeader("Retry-After", Long.toString(retryAfterSeconds));
        write(request, response, HttpStatus.TOO_MANY_REQUESTS, "API_KEY_RATE_LIMITED",
                "error.apiKey.rateLimited");
    }

    private void write(HttpServletRequest request, HttpServletResponse response,
                       HttpStatus status, String code, String messageKey) throws IOException {
        ProblemDetail detail = ProblemDetail.forStatusAndDetail(status, "Request denied");
        detail.setType(URI.create("https://truereport.example/problems/" + code.toLowerCase()));
        detail.setTitle(status.getReasonPhrase());
        detail.setInstance(URI.create(request.getRequestURI()));
        detail.setProperty("code", code);
        detail.setProperty("messageKey", messageKey);
        // M6-08: the validated/generated id from RequestIdFilter (also on the
        // response header), not the raw client header.
        detail.setProperty("traceId", MDC.get(RequestIdFilter.MDC_KEY));
        response.setStatus(status.value());
        response.setContentType(MediaType.APPLICATION_PROBLEM_JSON_VALUE);
        objectMapper.writeValue(response.getOutputStream(), detail);
    }
}
