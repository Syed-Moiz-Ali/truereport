package com.truereport.delivery.sms;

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
 * M5-05: config selects the transport. With {@code SMS_PROVIDER=logging} the
 * dev no-op is the single {@link SmsProvider}, the registry advertises the
 * SMS channel and a send traverses the adapter without any network. The
 * property-absent case (no SMS channel) is pinned by the existing readiness
 * suite, whose context has no SMS provider bean.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.sms.provider=logging",
        "truereport.delivery.worker-enabled=false",
        "truereport.webhook.worker-enabled=false",
})
class SmsProviderSelectionTest {

    @Autowired
    private SmsProvider smsProvider;
    @Autowired
    private DeliveryProviderRegistry registry;

    @Test
    void loggingConfigSelectsTheNoOpAndAdvertisesTheChannel() {
        assertInstanceOf(LoggingSmsProvider.class, smsProvider);
        assertEquals("logging", smsProvider.name());

        assertTrue(registry.isConfigured("SMS"));
        assertEquals("sms", registry.forChannel("SMS").name());

        DeliveryProvider.DeliveryResult sent = registry.forChannel("SMS").send(
                new DeliveryProvider.DeliveryMessage("SMS", "+971500000001", "en",
                        "TrueReport", "TrueReport: ready", "RPT-1", null, null));
        assertTrue(sent.accepted());
        assertTrue(sent.providerMessageId().startsWith("log-"));

        DeliveryProvider.DeliveryResult invalid = registry.forChannel("SMS").send(
                new DeliveryProvider.DeliveryMessage("SMS", "not-a-number", "en",
                        "TrueReport", "body", "RPT-1", null, null));
        assertFalse(invalid.accepted());
        assertEquals("RECIPIENT_INVALID", invalid.errorCode());
    }
}
