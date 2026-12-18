package com.truereport.shared.error;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * M6-08 error tracking. {@code sentry-dsn} is blank by default (local logging
 * only); when set, the minimal envelope sender posts to that Sentry-compatible
 * backend (hosted Sentry or self-hosted GlitchTip - Q91 is a deployment
 * choice). Env names only, never values in the repo.
 */
@ConfigurationProperties(prefix = "truereport.errors")
public record ErrorTrackingProperties(
        String sentryDsn,
        double sampleRate,
        String environment,
        String release
) {

    public ErrorTrackingProperties {
        if (sampleRate < 0 || sampleRate > 1) {
            throw new IllegalArgumentException("SENTRY_SAMPLE_RATE must be between 0 and 1");
        }
    }
}
