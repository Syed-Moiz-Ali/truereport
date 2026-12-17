package com.truereport.billing;

import org.springframework.stereotype.Component;

/**
 * M3-03: the only payment provider in the manual-invoicing model (decision
 * #3/T6). It records nothing itself - the ledger rows are written by
 * {@link InvoiceService} - and the gateway operations stay unimplemented
 * until the gateway card (M3-08 seam, go-live M5-08).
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
        throw new UnsupportedOperationException(
                "Gateway checkout is not available for manual invoicing");
    }

    @Override
    public WebhookEvent parseWebhook(byte[] payload, String signature) {
        throw new UnsupportedOperationException(
                "Gateway webhooks are not available for manual invoicing");
    }
}
