package com.truereport.billing;

import com.truereport.shared.error.ApiException;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Clock;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * M3-08: signed gateway webhook intake (spec M3-billing §E/§J). Mirrors the
 * delivery webhook precedent: the endpoint is public, the signature is the
 * authentication, and the event row is the idempotency record.
 *
 * <p>Processing order is fixed: unknown provider 404, invalid signature 401
 * (nothing stored), malformed payload 400, already-seen (provider, event id)
 * silent no-op, then - for {@code payment.succeeded} - the invoice is credited
 * through the same ledger rules as a manual payment ({@link
 * InvoiceService#recordGatewayPayment}) and the event row is stored in the
 * same transaction. A concurrent duplicate loses the unique constraint and
 * rolls the payment back with it, so a redelivery can never pay twice.
 */
@Service
public class PaymentWebhookService {

    private final Map<String, PaymentProvider> providers;
    private final PaymentWebhookEventRepository events;
    private final InvoiceService invoices;
    private final MeterRegistry meterRegistry;
    private final Clock clock;

    public PaymentWebhookService(List<PaymentProvider> providers,
                                 PaymentWebhookEventRepository events,
                                 InvoiceService invoices, MeterRegistry meterRegistry,
                                 Clock clock) {
        this.providers = providers.stream().collect(Collectors.toUnmodifiableMap(
                provider -> provider.providerName().toUpperCase(Locale.ROOT),
                Function.identity()));
        this.events = events;
        this.invoices = invoices;
        this.meterRegistry = meterRegistry;
        this.clock = clock;
    }

    @Transactional
    public void handle(String providerName, String payload, String signature) {
        PaymentProvider provider = providers.get(
                providerName == null ? "" : providerName.trim().toUpperCase(Locale.ROOT));
        if (provider == null) {
            throw ApiException.notFound();
        }
        byte[] raw = payload == null ? new byte[0] : payload.getBytes(StandardCharsets.UTF_8);
        if (!provider.verifyWebhookSignature(raw, signature)) {
            meterRegistry.counter("truereport.billing.webhook",
                    "provider", provider.providerName(), "status", "invalid").increment();
            throw new ApiException(HttpStatus.UNAUTHORIZED, "WEBHOOK_SIGNATURE_INVALID",
                    "error.webhook.signature", "Webhook signature is invalid");
        }
        PaymentProvider.WebhookEvent event;
        try {
            event = provider.parseWebhook(raw);
        } catch (RuntimeException exception) {
            throw invalidPayload();
        }
        if (event == null || event.providerEventId() == null
                || event.providerEventId().isBlank()) {
            throw invalidPayload();
        }
        if (events.existsByProviderAndProviderEventId(provider.providerName(),
                event.providerEventId())) {
            return;
        }
        if (PaymentProvider.PAYMENT_SUCCEEDED.equals(event.eventType())) {
            if (event.invoiceNumber() == null || event.invoiceNumber().isBlank()
                    || event.amountMinor() <= 0) {
                throw invalidPayload();
            }
            invoices.recordGatewayPayment(event.invoiceNumber(), event.amountMinor(),
                    event.reference());
        }
        LocalDateTime now = LocalDateTime.now(clock);
        events.save(new PaymentWebhookEvent(provider.providerName(), event.providerEventId(),
                sha256(raw), now, now));
        meterRegistry.counter("truereport.billing.webhook",
                "provider", provider.providerName(), "status", "processed").increment();
    }

    private static ApiException invalidPayload() {
        return new ApiException(HttpStatus.BAD_REQUEST, "WEBHOOK_INVALID",
                "error.webhook.invalid", "Webhook payload is invalid");
    }

    private static byte[] sha256(byte[] value) {
        try {
            return MessageDigest.getInstance("SHA-256").digest(value);
        } catch (Exception exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }
}
