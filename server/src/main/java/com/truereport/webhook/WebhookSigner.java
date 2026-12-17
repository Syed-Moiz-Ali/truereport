package com.truereport.webhook;

import org.springframework.stereotype.Component;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.util.HexFormat;

/**
 * M5-04 outbound HMAC-SHA256 signing, the same primitive as the inbound
 * provider verification in {@code DeliveryWebhookService} (§E): the signature
 * covers {@code eventId.timestamp.payload} so a captured request cannot be
 * replayed with a different event id or body, and receivers can reject stale
 * timestamps. Header value format matches the inbound pattern:
 * {@code sha256=<hex>}.
 */
@Component
public class WebhookSigner {

    public static final String SIGNATURE_HEADER = "X-TrueReport-Signature";
    public static final String EVENT_ID_HEADER = "X-TrueReport-Event-Id";
    public static final String EVENT_TYPE_HEADER = "X-TrueReport-Event-Type";
    public static final String TIMESTAMP_HEADER = "X-TrueReport-Timestamp";
    public static final String DELIVERY_ID_HEADER = "X-TrueReport-Delivery-Id";

    public String sign(String secret, String eventId, String timestamp, String payload) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            String signed = eventId + "." + timestamp + "." + payload;
            return "sha256=" + HexFormat.of().formatHex(
                    mac.doFinal(signed.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception exception) {
            throw new IllegalStateException("HMAC-SHA256 is unavailable", exception);
        }
    }
}
