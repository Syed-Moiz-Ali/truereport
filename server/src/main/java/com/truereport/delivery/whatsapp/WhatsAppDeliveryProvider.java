package com.truereport.delivery.whatsapp;

import com.truereport.delivery.DeliveryProvider;
import com.truereport.delivery.sms.E164;
import com.truereport.shared.ratelimit.InMemoryRateLimitStore;
import com.truereport.shared.ratelimit.RateLimitStore;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Conditional;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.util.List;

/**
 * M5-06: the {@code whatsapp} delivery provider behind the existing registry
 * (M5-enterprise §E: {@code WhatsAppHttpProvider implements DeliveryProvider
 * name=whatsapp}). It is registered only when a transport exists (HTTP
 * gateway, or the dev logging no-op outside prod), so the registry never
 * advertises WhatsApp without one.
 *
 * <p>Per send it normalises the recipient to E.164 (the M5-05 validator is
 * shared - national formats are rejected, never guessed), applies the
 * per-recipient abuse limiter, delegates to the configured
 * {@link WhatsAppProvider} as an approved <em>template</em> message (WhatsApp
 * rejects free text) and maps the outcome to a {@link DeliveryResult} - a
 * vendor failure is always a failure, never a fake success. The plan
 * feature/cap gate and the retry lifecycle live in the delivery service
 * around this call; the send itself runs on the asynchronous delivery worker,
 * never inside the request that queued it.
 */
@Component
@Conditional(WhatsAppProviderConfiguredCondition.class)
public class WhatsAppDeliveryProvider implements DeliveryProvider {

    /**
     * Logical template key the transport resolves to the approved template
     * name. The single body parameter is the rendered delivery text (report
     * number + public link), so the approved template has one placeholder.
     */
    public static final String TEMPLATE_KEY = "report_ready";

    private final WhatsAppProvider provider;
    private final WhatsAppRecipientLimiter limiter;
    private final MeterRegistry meterRegistry;

    @Autowired
    public WhatsAppDeliveryProvider(WhatsAppProvider provider, MeterRegistry meterRegistry,
                                    @Value("${truereport.whatsapp.rate-per-recipient-per-hour:20}")
                                    int ratePerRecipientPerHour,
                                    RateLimitStore rateLimitStore) {
        this.provider = provider;
        this.meterRegistry = meterRegistry;
        this.limiter = new WhatsAppRecipientLimiter(ratePerRecipientPerHour, rateLimitStore);
    }

    /** Keeps the pre-M6-06 signature for tests: its own in-memory store on the same clock. */
    public WhatsAppDeliveryProvider(WhatsAppProvider provider, MeterRegistry meterRegistry,
                                    Clock clock, int ratePerRecipientPerHour) {
        this(provider, meterRegistry, ratePerRecipientPerHour,
                new InMemoryRateLimitStore(clock));
    }

    @Override
    public String name() {
        return "whatsapp";
    }

    @Override
    public DeliveryResult send(DeliveryMessage message) {
        String to = E164.normalize(message.recipient());
        if (to.isEmpty()) {
            return failed("RECIPIENT_INVALID", "The recipient is not an E.164 phone number");
        }
        WhatsAppRecipientLimiter.Decision decision = limiter.acquire(to);
        if (!decision.allowed()) {
            return failed("WHATSAPP_RATE_LIMITED",
                    "Too many messages to this recipient; retry in "
                            + decision.retryAfterSeconds() + "s");
        }
        WhatsAppProvider.WhatsAppResult result = provider.send(to, TEMPLATE_KEY,
                List.of(message.body() == null ? "" : message.body()));
        if (result.accepted()) {
            meterRegistry.counter("truereport.whatsapp.sent").increment();
            return DeliveryResult.sent(result.providerMessageId());
        }
        return failed(result.errorCode(), result.errorMessage());
    }

    private DeliveryResult failed(String code, String message) {
        String safeCode = code == null ? "WHATSAPP_FAILED" : code;
        meterRegistry.counter("truereport.whatsapp.failed", "reason", safeCode).increment();
        return DeliveryResult.failed(safeCode, message);
    }
}
