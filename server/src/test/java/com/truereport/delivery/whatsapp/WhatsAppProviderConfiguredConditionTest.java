package com.truereport.delivery.whatsapp;

import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.ConditionContext;
import org.springframework.mock.env.MockEnvironment;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * M5-06: the WhatsApp transport condition - the {@code whatsapp} channel
 * exists only when a transport can actually send (HTTP in any profile,
 * logging only outside prod).
 */
class WhatsAppProviderConfiguredConditionTest {

    private final WhatsAppProviderConfiguredCondition condition =
            new WhatsAppProviderConfiguredCondition();

    private boolean matches(String provider, String... profiles) {
        MockEnvironment environment = new MockEnvironment();
        if (provider != null) {
            environment.setProperty(WhatsAppProviderConfiguredCondition.PROPERTY, provider);
        }
        environment.setActiveProfiles(profiles);
        ConditionContext context = mock(ConditionContext.class);
        when(context.getEnvironment()).thenReturn(environment);
        return condition.matches(context, null);
    }

    @Test
    void noPropertyMeansNoWhatsAppChannel() {
        assertFalse(matches(null));
        assertFalse(matches(""));
        assertFalse(matches("   "));
        assertFalse(matches("fake"));
    }

    @Test
    void httpMatchesEveryProfile() {
        assertTrue(matches("http"));
        assertTrue(matches("HTTP"));
        assertTrue(matches(" http ", "prod"));
    }

    @Test
    void loggingMatchesOnlyOutsideProd() {
        assertTrue(matches("logging"));
        assertTrue(matches("Logging", "dev"));
        assertFalse(matches("logging", "prod"));
        assertFalse(matches("logging", "dev", "prod"));
    }
}
