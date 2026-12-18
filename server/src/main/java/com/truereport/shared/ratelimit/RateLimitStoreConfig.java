package com.truereport.shared.ratelimit;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;

import java.time.Clock;

/**
 * M6-06: selects the {@link RateLimitStore}. {@code RATE_LIMIT_STORE=memory}
 * (default) keeps the per-instance state; {@code jdbc} shares the
 * {@code rate_limit_buckets} table (V186) across instances and is only meant
 * for a deployment that actually runs a second API instance.
 */
@Configuration
public class RateLimitStoreConfig {

    @Bean
    public RateLimitStore rateLimitStore(Clock clock, JdbcTemplate jdbc,
                                         @Value("${truereport.rate-limit.store:memory}")
                                         String store) {
        if ("jdbc".equalsIgnoreCase(store)) {
            return new JdbcRateLimitStore(jdbc, clock);
        }
        if ("memory".equalsIgnoreCase(store)) {
            return new InMemoryRateLimitStore(clock);
        }
        throw new IllegalStateException(
                "Unknown truereport.rate-limit.store '" + store + "' (expected memory or jdbc)");
    }
}
