package com.truereport.push;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import java.util.UUID;

/**
 * M5-07: dev no-op push transport (M5-enterprise §C.4). It logs a masked token,
 * the platform, the title and the data keys - never the full token - and
 * reports acceptance so the registration/send lifecycle can be exercised
 * without FCM/APNs credentials. It is not registered under the {@code prod}
 * profile: production either has the HTTP gateway configured or push is
 * simply unavailable, never a silent fake success.
 */
@Component
@Profile("!prod")
@ConditionalOnProperty(name = "truereport.push.provider", havingValue = "logging")
public class LoggingPushProvider implements PushProvider {

    private static final Logger log = LoggerFactory.getLogger(LoggingPushProvider.class);

    @Override
    public String name() {
        return "logging";
    }

    @Override
    public PushResult send(PushMessage message) {
        if (message == null || message.token() == null || message.token().isBlank()) {
            return PushResult.invalidToken("PUSH_TOKEN_INVALID", "The device token is empty");
        }
        log.info("Push (logging provider) to {} platform={} title={} dataKeys={}",
                mask(message.token()), message.platform(), message.title(),
                message.data() == null ? 0 : message.data().size());
        return PushResult.accepted("log-" + UUID.randomUUID());
    }

    /** First 6 characters + length: enough to correlate, never the whole token. */
    static String mask(String token) {
        String value = token == null ? "" : token;
        return value.length() <= 6 ? "****"
                : value.substring(0, 6) + "...(" + value.length() + ")";
    }
}
