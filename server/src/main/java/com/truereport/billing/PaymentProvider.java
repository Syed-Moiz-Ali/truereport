package com.truereport.billing;

/**
 * M3-03: gateway seam (spec M3-billing §E, decision T6). The manual invoicing
 * model only needs the ledger; a real gateway (Razorpay/Stripe, M3-08 seam /
 * M5-08 go-live) implements checkout and webhook parsing later without
 * touching the invoice or payment tables.
 */
public interface PaymentProvider {

    /** Stable provider key stored on references, e.g. MANUAL. */
    String providerName();

    /** Gateway checkout for an issued invoice (not available for manual). */
    Checkout createCheckout(Invoice invoice);

    /** Parses a signed provider webhook into a ledger-relevant event. */
    WebhookEvent parseWebhook(byte[] payload, String signature);

    record Checkout(String provider, String reference, String checkoutUrl) {
    }

    record WebhookEvent(String provider, String providerEventId, String payloadHash) {
    }
}
