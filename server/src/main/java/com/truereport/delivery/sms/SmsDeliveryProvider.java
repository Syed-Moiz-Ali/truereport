package com.truereport.delivery.sms;

import com.truereport.delivery.DeliveryProvider;
import com.truereport.shared.ratelimit.InMemoryRateLimitStore;
import com.truereport.shared.ratelimit.RateLimitStore;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Conditional;
import org.springframework.stereotype.Component;

import java.time.Clock;

/**
 * M5-05: the {@code sms} delivery provider behind the existing registry
 * (M5-enterprise §E: {@code SmsHttpProvider implements DeliveryProvider
 * name=sms}). It is registered only when a transport exists (HTTP gateway, or
 * the dev logging no-op outside prod), so the registry never advertises SMS
 * without one.
 *
 * <p>Per send it normalises the recipient to E.164, applies the per-recipient
 * abuse limiter, delegates to the configured {@link SmsProvider} and maps the
 * outcome to a {@link DeliveryResult} - a vendor failure is always a failure,
 * never a fake success. The plan feature/cap gate and the retry lifecycle live
 * in the delivery service around this call; the send itself runs on the
 * asynchronous delivery worker, never inside the request that queued it.
 */
@Component
@Conditional(SmsProviderConfiguredCondition.class)
public class SmsDeliveryProvider implements DeliveryProvider {

    /** Template key the vendor receives as message metadata. */
    public static final String TEMPLATE_KEY = "sms.body";

    private final SmsProvider provider;
    private final SmsRecipientLimiter limiter;
    private final MeterRegistry meterRegistry;

    @Autowired
    public SmsDeliveryProvider(SmsProvider provider, MeterRegistry meterRegistry,
                               @Value("${truereport.sms.rate-per-recipient-per-hour:20}")
                               int ratePerRecipientPerHour,
                               RateLimitStore rateLimitStore) {
        this.provider = provider;
        this.meterRegistry = meterRegistry;
        this.limiter = new SmsRecipientLimiter(ratePerRecipientPerHour, rateLimitStore);
    }

    /** Keeps the pre-M6-06 signature for tests: its own in-memory store on the same clock. */
    public SmsDeliveryProvider(SmsProvider provider, MeterRegistry meterRegistry, Clock clock,
                               int ratePerRecipientPerHour) {
        this(provider, meterRegistry, ratePerRecipientPerHour,
                new InMemoryRateLimitStore(clock));
    }

    @Override
    public String name() {
        return "sms";
    }

    @Override
    public DeliveryResult send(DeliveryMessage message) {
        String to = E164.normalize(message.recipient());
        if (to.isEmpty()) {
            return failed("RECIPIENT_INVALID", "The recipient is not an E.164 phone number");
        }
        SmsRecipientLimiter.Decision decision = limiter.acquire(to);
        if (!decision.allowed()) {
            return failed("SMS_RATE_LIMITED",
                    "Too many messages to this recipient; retry in "
                            + decision.retryAfterSeconds() + "s");
        }
        SmsProvider.SmsResult result =
                provider.send(to, message.body() == null ? "" : message.body(), TEMPLATE_KEY);
        if (result.accepted()) {
            meterRegistry.counter("truereport.sms.sent").increment();
            return DeliveryResult.sent(result.providerMessageId());
        }
        return failed(result.errorCode(), result.errorMessage());
    }

    private DeliveryResult failed(String code, String message) {
        String safeCode = code == null ? "SMS_FAILED" : code;
        meterRegistry.counter("truereport.sms.failed", "reason", safeCode).increment();
        return DeliveryResult.failed(safeCode, message);
    }
}
