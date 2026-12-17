package com.truereport.push;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.TestPropertySource;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-07: config selects the transport. With {@code PUSH_PROVIDER=logging} the
 * dev no-op is the single {@link PushProvider} and a send traverses it without
 * any network. The property-absent case (no push transport) is covered by the
 * device-token API suite, whose context has no push provider bean.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.push.provider=logging",
        "truereport.delivery.worker-enabled=false",
        "truereport.webhook.worker-enabled=false",
})
class PushProviderSelectionTest {

    @Autowired
    private PushProvider pushProvider;

    @Test
    void loggingConfigSelectsTheNoOpTransport() {
        assertInstanceOf(LoggingPushProvider.class, pushProvider);
        assertEquals("logging", pushProvider.name());

        PushProvider.PushResult result = pushProvider.send(new PushProvider.PushMessage(
                "device-token-1", "ANDROID", "TrueReport", "body", Map.of("type", "JOB_ASSIGNED")));
        assertTrue(result.accepted());
        assertTrue(result.providerMessageId().startsWith("log-"));
    }
}
