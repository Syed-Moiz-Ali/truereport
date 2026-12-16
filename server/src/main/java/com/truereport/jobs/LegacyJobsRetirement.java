package com.truereport.jobs;

import com.truereport.shared.error.ApiException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * M2-05 retirement gate for the legacy workshop-jobs bridge
 * ({@code /api/v1/workshop/legacy/jobs/**}, {@code WorkshopJobController}).
 *
 * <p>The flag must never be flipped silently. Retirement is only allowed once
 * the evidence recorded in {@code docs/qa/m2-05/LEGACY-RETIREMENT.md} holds:
 * at least 14 consecutive days with zero {@code legacy.endpoint} calls in any
 * environment's metrics log, and zero client callers in the repo. Every call
 * to the bridge is counted by {@link LegacyEndpointMetricsFilter} (including
 * 404s and refused requests), so the zero-call window is trustworthy.</p>
 *
 * <p>OFF (default): the bridge keeps today's behaviour. ON: every mapped
 * legacy endpoint answers 410 Gone with the stable code
 * {@value #CODE}, rendered through the same ProblemDetail envelope as every
 * other API error. The tables and code stay until the M6 drop window; flipping
 * the flag is one line of config and is reversible the same way.</p>
 */
@Component
public class LegacyJobsRetirement {

    /** Stable error code callers can key on once the bridge is retired. */
    public static final String CODE = "LEGACY_ENDPOINT_RETIRED";

    private final boolean retired;

    public LegacyJobsRetirement(
            @Value("${truereport.legacy.jobs-retirement:false}") boolean retired) {
        this.retired = retired;
    }

    public boolean retired() {
        return retired;
    }

    /** Throws the stable 410 for every legacy endpoint when the flag is ON. */
    public void rejectIfRetired() {
        if (retired) {
            throw new ApiException(HttpStatus.GONE, CODE, "error.legacy.retired",
                    "This legacy endpoint has been retired. Use the platform job APIs.");
        }
    }
}
