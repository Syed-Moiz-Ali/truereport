package com.truereport.shared.error;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * M6-08: one {@link ErrorTrackingService} bean. The local structured log sink
 * is always on; the Sentry-compatible HTTP sender exists only when
 * {@code SENTRY_DSN} is configured, so a blank DSN keeps the card fully
 * hermetic and offline.
 */
@Configuration
public class ErrorTrackingConfig {

    @Bean
    ErrorTrackingService errorTrackingService(ErrorTrackingProperties properties,
                                              ObjectMapper objectMapper) {
        String dsn = properties.sentryDsn();
        SentryEnvelopeSender sender = dsn == null || dsn.isBlank()
                ? null
                : new SentryEnvelopeSender(dsn, objectMapper,
                        properties.environment(), properties.release());
        return new DefaultErrorTrackingService(sender, properties.sampleRate());
    }
}
