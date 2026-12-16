package com.truereport.jobs;

import io.micrometer.core.instrument.MeterRegistry;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Arrays;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

/**
 * M2-05 retirement evidence: counts every request to the legacy workshop-jobs
 * bridge as {@code legacy.endpoint{path,outcome}}.
 *
 * <p>Registered ahead of the security chain on purpose: a caller that is
 * rejected with 401/403 is still traffic that blocks retirement, so it must be
 * counted too. {@code path} is the request path with UUID segments replaced by
 * {@code {id}} (e.g. {@code /workshop/legacy/jobs/{id}/assignments}) and the
 * {@code /api/v1} prefix dropped - never a raw id, so the tag stays
 * low-cardinality. {@code outcome} is {@code served} while
 * {@code truereport.legacy.jobs-retirement} is OFF and {@code retired} once it
 * is ON; it reflects the gate state, not the final HTTP status.</p>
 *
 * <p>Prometheus: {@code legacy_endpoint_total}. Evidence procedure and the
 * flip criteria live in {@code docs/qa/m2-05/LEGACY-RETIREMENT.md}.</p>
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
public class LegacyEndpointMetricsFilter extends OncePerRequestFilter {

    static final String COUNTER = "legacy.endpoint";
    static final String LEGACY_JOBS_PREFIX = "/api/v1/workshop/legacy/jobs";
    private static final String API_PREFIX = "/api/v1";
    private static final Pattern UUID_SEGMENT = Pattern.compile(
            "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}");

    private final MeterRegistry meterRegistry;
    private final LegacyJobsRetirement retirement;

    public LegacyEndpointMetricsFilter(MeterRegistry meterRegistry,
                                       LegacyJobsRetirement retirement) {
        this.meterRegistry = meterRegistry;
        this.retirement = retirement;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                    FilterChain filterChain) throws ServletException, IOException {
        String uri = request.getRequestURI();
        if (isLegacyJobsPath(uri)) {
            meterRegistry.counter(COUNTER,
                            "path", normalizedPath(uri),
                            "outcome", retirement.retired() ? "retired" : "served")
                    .increment();
        }
        filterChain.doFilter(request, response);
    }

    static boolean isLegacyJobsPath(String uri) {
        return uri != null
                && (uri.equals(LEGACY_JOBS_PREFIX) || uri.startsWith(LEGACY_JOBS_PREFIX + "/"));
    }

    /** Normalized template tag: no {@code /api/v1} prefix, no raw UUIDs. */
    static String normalizedPath(String uri) {
        String path = uri.startsWith(API_PREFIX + "/") ? uri.substring(API_PREFIX.length()) : uri;
        if (path.length() > 1 && path.endsWith("/")) {
            path = path.substring(0, path.length() - 1);
        }
        return Arrays.stream(path.split("/", -1))
                .map(segment -> UUID_SEGMENT.matcher(segment).matches() ? "{id}" : segment)
                .collect(Collectors.joining("/"));
    }
}
