package com.truereport.billing;

/**
 * M3-03/M3-08: gateway seam (spec M3-billing §E, decision T6/#3). The manual
 * invoicing model only needs the ledger; a real gateway (Razorpay/Stripe,
 * go-live M5-08) implements this interface and plugs in without touching the
 * invoice, payment or webhook tables:
 *
 * <ul>
 *   <li>checkout - the gateway returns a provider reference plus a redirect,
 *       the manual provider returns instructions instead;</li>
 *   <li>webhook signature verification - each provider owns its scheme
 *       (HMAC over the raw body today, timestamped signatures later);</li>
 *   <li>webhook parsing - the vendor payload is mapped to the canonical
 *       {@link WebhookEvent} the ledger service understands.</li>
 * </ul>
 */
public interface PaymentProvider {

    /** Canonical event type that credits an invoice through the ledger. */
    String PAYMENT_SUCCEEDED = "payment.succeeded";

    /** Stable provider key stored on references and webhook rows, e.g. MANUAL. */
    String providerName();

    /** Gateway checkout (or manual payment instructions) for an issued invoice. */
    Checkout createCheckout(Invoice invoice);

    /**
     * Constant-time check of the provider's own signature scheme over the raw
     * request body. False means the request must be rejected unprocessed.
     */
    boolean verifyWebhookSignature(byte[] payload, String signature);

    /**
     * Maps the vendor payload to the canonical ledger event. Malformed input
     * throws (the intake answers 400 and stores nothing).
     */
    WebhookEvent parseWebhook(byte[] payload);

    /**
     * Checkout result: {@code reference} is the provider-side reference,
     * {@code checkoutUrl} the redirect. The manual provider has no redirect
     * (null) - the instruction is to pay against the invoice number.
     */
    record Checkout(String provider, String reference, String checkoutUrl) {
    }

    /**
     * Canonical webhook event: vendor-neutral fields the ledger applies.
     * {@code providerEventId} is unique per provider and drives idempotency;
     * {@code invoiceNumber} is the issued INV-YYYY-NNNNNN the payment settles.
     */
    record WebhookEvent(String provider, String providerEventId, String eventType,
                        String invoiceNumber, long amountMinor, String reference) {
    }
}
