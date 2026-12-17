package com.truereport.delivery.whatsapp;

import com.truereport.delivery.DeliveryProvider;
import com.truereport.delivery.DeliveryProviderRegistry;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.TestPropertySource;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-06: config selects the transport. With {@code WHATSAPP_PROVIDER=logging}
 * the dev no-op is the single {@link WhatsAppProvider}, the registry
 * advertises the WhatsApp channel and a send traverses the adapter without
 * any network. The property-absent case (no WhatsApp channel) is covered by
 * the readiness suite, whose context has no WhatsApp provider bean.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.whatsapp.provider=logging",
        "truereport.delivery.worker-enabled=false",
        "truereport.webhook.worker-enabled=false",
})
class WhatsAppProviderSelectionTest {

    @Autowired
    private WhatsAppProvider whatsAppProvider;
    @Autowired
    private DeliveryProviderRegistry registry;

    @Test
    void loggingConfigSelectsTheNoOpAndAdvertisesTheChannel() {
        assertInstanceOf(LoggingWhatsAppProvider.class, whatsAppProvider);
        assertEquals("logging", whatsAppProvider.name());

        assertTrue(registry.isConfigured("WHATSAPP"));
        assertEquals("whatsapp", registry.forChannel("WHATSAPP").name());

        DeliveryProvider.DeliveryResult sent = registry.forChannel("WHATSAPP").send(
                new DeliveryProvider.DeliveryMessage("WHATSAPP", "+971500000001", "en",
                        "TrueReport", "TrueReport: ready", "RPT-1", null, null));
        assertTrue(sent.accepted());
        assertTrue(sent.providerMessageId().startsWith("log-"));

        DeliveryProvider.DeliveryResult invalid = registry.forChannel("WHATSAPP").send(
                new DeliveryProvider.DeliveryMessage("WHATSAPP", "not-a-number", "en",
                        "TrueReport", "body", "RPT-1", null, null));
        assertFalse(invalid.accepted());
        assertEquals("RECIPIENT_INVALID", invalid.errorCode());
    }
}
