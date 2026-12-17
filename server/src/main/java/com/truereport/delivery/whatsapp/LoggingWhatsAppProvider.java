package com.truereport.delivery.whatsapp;

import com.truereport.delivery.sms.E164;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.UUID;

/**
 * M5-06: dev no-op WhatsApp transport (M5-enterprise §E). It logs a masked
 * recipient, the template key and the parameter count - never the parameter
 * values or the full number - and reports acceptance so the delivery lifecycle
 * can be exercised without a WhatsApp Business account. It is not registered
 * under the {@code prod} profile: production either has the HTTP gateway
 * configured or the WhatsApp channel is simply unavailable, never a silent
 * fake success.
 */
@Component
@Profile("!prod")
@ConditionalOnProperty(name = "truereport.whatsapp.provider", havingValue = "logging")
public class LoggingWhatsAppProvider implements WhatsAppProvider {

    private static final Logger log = LoggerFactory.getLogger(LoggingWhatsAppProvider.class);

    @Override
    public String name() {
        return "logging";
    }

    @Override
    public WhatsAppResult send(String to, String templateKey, List<String> params) {
        log.info("WhatsApp (logging provider) to {} template={} params={}",
                E164.masked(to), templateKey, params == null ? 0 : params.size());
        return WhatsAppResult.accepted("log-" + UUID.randomUUID());
    }
}
