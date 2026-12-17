package com.truereport.billing;

import org.springframework.stereotype.Component;

/**
 * M3-08: the only payment provider shipped with manual invoicing (decision
 * #3/T6). It never calls an external service: checkout returns the manual
 * instruction (pay against the invoice number), there is no signed webhook to
 * verify (no provider secret exists), and parsing stays unsupported. A real
 * gateway implements {@link PaymentProvider} beside it; the ledger rows are
 * written by {@link InvoiceService} either way.
 */
@Component
public class ManualPaymentProvider implements PaymentProvider {

    public static final String PROVIDER = "MANUAL";

    @Override
    public String providerName() {
        return PROVIDER;
    }

    @Override
    public Checkout createCheckout(Invoice invoice) {
        return new Checkout(PROVIDER, invoice.getNumber(), null);
    }

    @Override
    public boolean verifyWebhookSignature(byte[] payload, String signature) {
        // Manual payments have no provider secret, so no signature can be valid.
        return false;
    }

    @Override
    public WebhookEvent parseWebhook(byte[] payload) {
        throw new UnsupportedOperationException(
                "Gateway webhooks are not available for manual invoicing");
    }
}
