package com.truereport.delivery.whatsapp;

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
 * M5-06: the {@code whatsapp} delivery adapter - E.164 before anything is
 * sent, per-recipient limiter, template key with the rendered body as the
 * single template parameter, vendor-failure mapping (never a fake success) and
 * the {@code whatsapp.sent} counter.
 */
class WhatsAppDeliveryProviderTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-12-18T10:00:00Z"), ZoneOffset.UTC);

    private static final class RecordingWhatsAppProvider implements WhatsAppProvider {
        private final List<String> recipients = new ArrayList<>();
        private final List<String> templates = new ArrayList<>();
        private final List<List<String>> parameterLists = new ArrayList<>();
        private WhatsAppResult result = WhatsAppResult.accepted("wamid-1");

        @Override
        public String name() {
            return "recording";
        }

        @Override
        public WhatsAppResult send(String to, String templateKey, List<String> params) {
            recipients.add(to);
            templates.add(templateKey);
            parameterLists.add(params);
            return result;
        }
    }

    private RecordingWhatsAppProvider whatsapp;
    private SimpleMeterRegistry meters;

    @BeforeEach
    void setUp() {
        whatsapp = new RecordingWhatsAppProvider();
        meters = new SimpleMeterRegistry();
    }

    private WhatsAppDeliveryProvider provider(int ratePerHour) {
        return new WhatsAppDeliveryProvider(whatsapp, meters, CLOCK, ratePerHour);
    }

    private static DeliveryProvider.DeliveryMessage message(String recipient, String body) {
        return new DeliveryProvider.DeliveryMessage("WHATSAPP", recipient, "en", "TrueReport",
                body, "RPT-1", null, null);
    }

    @Test
    void normalisesToE164AndForwardsTheTemplateWithTheBodyParameter() {
        DeliveryProvider.DeliveryResult result =
                provider(20).send(message("+971 50 000 0001", "TrueReport: ready"));

        assertTrue(result.accepted());
        assertEquals("wamid-1", result.providerMessageId());
        assertEquals(List.of("+971500000001"), whatsapp.recipients);
        assertEquals(List.of(WhatsAppDeliveryProvider.TEMPLATE_KEY), whatsapp.templates);
        assertEquals(List.of(List.of("TrueReport: ready")), whatsapp.parameterLists);
        assertEquals(1.0, meters.get("truereport.whatsapp.sent").counter().count());
    }

    @Test
    void invalidRecipientFailsBeforeAnyVendorCall() {
        DeliveryProvider.DeliveryResult result = provider(20).send(message("0501234567", "hi"));

        assertFalse(result.accepted());
        assertEquals("RECIPIENT_INVALID", result.errorCode());
        assertTrue(whatsapp.recipients.isEmpty());
        assertEquals(1.0, meters.get("truereport.whatsapp.failed")
                .tag("reason", "RECIPIENT_INVALID").counter().count());
    }

    @Test
    void vendorFailureIsMappedNeverFakedAsSuccess() {
        whatsapp.result = WhatsAppProvider.WhatsAppResult.failed("WHATSAPP_REJECTED", "HTTP 400");

        DeliveryProvider.DeliveryResult result =
                provider(20).send(message("+971500000001", "hi"));

        assertFalse(result.accepted());
        assertEquals("WHATSAPP_REJECTED", result.errorCode());
        assertEquals("HTTP 400", result.errorMessage());
        var sent = meters.find("truereport.whatsapp.sent").counter();
        assertEquals(0.0, sent == null ? 0.0 : sent.count(),
                "a vendor failure is never counted as sent");
        assertEquals(1.0, meters.get("truereport.whatsapp.failed")
                .tag("reason", "WHATSAPP_REJECTED").counter().count());
    }

    @Test
    void perRecipientLimiterBlocksOnlyTheSameNumber() {
        WhatsAppDeliveryProvider provider = provider(1);

        assertTrue(provider.send(message("+971500000001", "one")).accepted());
        DeliveryProvider.DeliveryResult limited =
                provider.send(message("+971500000001", "two"));
        assertFalse(limited.accepted());
        assertEquals("WHATSAPP_RATE_LIMITED", limited.errorCode());
        assertEquals(1, whatsapp.recipients.size(), "the limited send never reaches the vendor");

        assertTrue(provider.send(message("+971500000002", "other number")).accepted());
        assertEquals(2, whatsapp.recipients.size());
    }

    @Test
    void nullBodyIsSentAsAnEmptyParameter() {
        assertTrue(provider(20).send(message("+971500000001", null)).accepted());
        assertEquals(List.of(List.of("")), whatsapp.parameterLists);
    }
}
