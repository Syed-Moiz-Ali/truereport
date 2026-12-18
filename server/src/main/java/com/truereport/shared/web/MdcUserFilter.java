package com.truereport.shared.web;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.MDC;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

/**
 * M6-08: puts the authenticated caller's stable id into the MDC so every
 * structured log line carries it next to {@code requestId} (Spring Boot's ECS
 * JSON format includes all MDC entries in production). Runs after the security
 * filter chain (order 0 &gt; -100), so the authentication is resolved, and
 * never uses the JWT subject (an email).
 */
@Component
@Order(0)
public class MdcUserFilter extends OncePerRequestFilter {

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                    FilterChain filterChain) throws ServletException, IOException {
        String userId = RequestLogContext.userId();
        if (userId != null) {
            MDC.put(RequestLogContext.USER_MDC_KEY, userId);
        }
        try {
            filterChain.doFilter(request, response);
        } finally {
            MDC.remove(RequestLogContext.USER_MDC_KEY);
        }
    }
}
