package com.truereport.delivery.sms;

import com.truereport.delivery.DeliveryProvider;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-05: the {@code sms} delivery adapter - E.164 before anything is sent,
 * per-recipient limiter, template key, vendor-failure mapping (never a fake
 * success) and the {@code sms.sent} counter.
 */
class SmsDeliveryProviderTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-12-18T10:00:00Z"), ZoneOffset.UTC);

    private static final class RecordingSmsProvider implements SmsProvider {
        private final List<String> recipients = new ArrayList<>();
        private final List<String> bodies = new ArrayList<>();
        private final List<String> templates = new ArrayList<>();
        private SmsResult result = SmsResult.accepted("vendor-1");

        @Override
        public String name() {
            return "recording";
        }

        @Override
        public SmsResult send(String to, String message, String templateKey) {
            recipients.add(to);
            bodies.add(message);
            templates.add(templateKey);
            return result;
        }
    }

    private RecordingSmsProvider sms;
    private SimpleMeterRegistry meters;

    @BeforeEach
    void setUp() {
        sms = new RecordingSmsProvider();
        meters = new SimpleMeterRegistry();
    }

    private SmsDeliveryProvider provider(int ratePerHour) {
        return new SmsDeliveryProvider(sms, meters, CLOCK, ratePerHour);
    }

    private static DeliveryProvider.DeliveryMessage message(String recipient, String body) {
        return new DeliveryProvider.DeliveryMessage("SMS", recipient, "en", "TrueReport",
                body, "RPT-1", null, null);
    }

    @Test
    void normalisesToE164AndForwardsTheTemplateKey() {
        DeliveryProvider.DeliveryResult result =
                provider(20).send(message("+971 50 000 0001", "TrueReport: ready"));

        assertTrue(result.accepted());
        assertEquals("vendor-1", result.providerMessageId());
        assertEquals(List.of("+971500000001"), sms.recipients);
        assertEquals(List.of("TrueReport: ready"), sms.bodies);
        assertEquals(List.of(SmsDeliveryProvider.TEMPLATE_KEY), sms.templates);
        assertEquals(1.0, meters.get("truereport.sms.sent").counter().count());
    }

    @Test
    void invalidRecipientFailsBeforeAnyVendorCall() {
        DeliveryProvider.DeliveryResult result =
                provider(20).send(message("0501234567", "hi"));

        assertFalse(result.accepted());
        assertEquals("RECIPIENT_INVALID", result.errorCode());
        assertTrue(sms.recipients.isEmpty());
        assertEquals(1.0, meters.get("truereport.sms.failed")
                .tag("reason", "RECIPIENT_INVALID").counter().count());
    }

    @Test
    void vendorFailureIsMappedNeverFakedAsSuccess() {
        sms.result = SmsProvider.SmsResult.failed("SMS_REJECTED", "HTTP 400");

        DeliveryProvider.DeliveryResult result = provider(20).send(message("+971500000001", "hi"));

        assertFalse(result.accepted());
        assertEquals("SMS_REJECTED", result.errorCode());
        assertEquals("HTTP 400", result.errorMessage());
        var sent = meters.find("truereport.sms.sent").counter();
        assertEquals(0.0, sent == null ? 0.0 : sent.count(),
                "a vendor failure is never counted as sent");
        assertEquals(1.0, meters.get("truereport.sms.failed")
                .tag("reason", "SMS_REJECTED").counter().count());
    }

    @Test
    void perRecipientLimiterBlocksOnlyTheSameNumber() {
        SmsDeliveryProvider provider = provider(1);

        assertTrue(provider.send(message("+971500000001", "one")).accepted());
        DeliveryProvider.DeliveryResult limited = provider.send(message("+971500000001", "two"));
        assertFalse(limited.accepted());
        assertEquals("SMS_RATE_LIMITED", limited.errorCode());
        assertEquals(1, sms.recipients.size(), "the limited send never reaches the vendor");

        assertTrue(provider.send(message("+971500000002", "other number")).accepted());
        assertEquals(2, sms.recipients.size());
    }

    @Test
    void nullBodyIsSentAsEmptyText() {
        assertTrue(provider(20).send(message("+971500000001", null)).accepted());
        assertEquals(List.of(""), sms.bodies);
    }
}
