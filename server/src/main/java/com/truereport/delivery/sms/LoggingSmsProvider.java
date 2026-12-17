package com.truereport.delivery.sms;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import java.util.UUID;

/**
 * M5-05: dev no-op SMS transport (M5-enterprise §E). It logs a masked
 * recipient and the template key - never the message body or the full
 * number - and reports acceptance so the delivery lifecycle can be exercised
 * without a vendor account. It is not registered under the {@code prod}
 * profile: production either has the HTTP gateway configured or the SMS
 * channel is simply unavailable, never a silent fake success.
 */
@Component
@Profile("!prod")
@ConditionalOnProperty(name = "truereport.sms.provider", havingValue = "logging")
public class LoggingSmsProvider implements SmsProvider {

    private static final Logger log = LoggerFactory.getLogger(LoggingSmsProvider.class);

    @Override
    public String name() {
        return "logging";
    }

    @Override
    public SmsResult send(String to, String message, String templateKey) {
        log.info("SMS (logging provider) to {} template={} length={}",
                E164.masked(to), templateKey, message == null ? 0 : message.length());
        return SmsResult.accepted("log-" + UUID.randomUUID());
    }
}
