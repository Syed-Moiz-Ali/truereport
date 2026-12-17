package com.truereport.push;

import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-07: the dev no-op transport and the payload allow-list.
 */
class LoggingPushProviderTest {

    @Test
    void acceptsAndReturnsALogMessageId() {
        LoggingPushProvider provider = new LoggingPushProvider();

        assertEquals("logging", provider.name());
        PushProvider.PushResult result = provider.send(new PushProvider.PushMessage(
                "device-token-1", "ANDROID", "TrueReport", "body",
                Map.of("type", "JOB_ASSIGNED")));
        assertTrue(result.accepted());
        assertTrue(result.providerMessageId().startsWith("log-"));
    }

    @Test
    void emptyTokenIsRejectedNotFaked() {
        PushProvider.PushResult result = new LoggingPushProvider().send(
                new PushProvider.PushMessage("", "IOS", "T", "B", Map.of()));

        assertFalse(result.accepted());
        assertTrue(result.invalidToken());
    }

    @Test
    void masksAllButAHeartbeatOfTheToken() {
        assertEquals("****", LoggingPushProvider.mask("short"));
        String masked = LoggingPushProvider.mask("abcdefghijklmnop");
        assertTrue(masked.startsWith("abcdef"));
        assertFalse(masked.contains("ijklmnop"), "the tail never reaches a log line");
    }

    @Test
    void theDataAllowListKeepsIdsAndDropsEverythingElse() {
        Map<String, String> data = PushSender.dataOf("JOB_ASSIGNED", Map.of(
                "jobId", "j-1", "reference", "JOB-1", "reason", "busy",
                "customerPhone", "+971500000001", "customerName", "Someone"));

        assertEquals(Map.of("type", "JOB_ASSIGNED", "jobId", "j-1",
                "reference", "JOB-1", "reason", "busy"), data);
    }

    @Test
    void theBodyNamesTheEventAndReference() {
        assertEquals("New job assignment: JOB-1",
                PushMessages.body("JOB_ASSIGNED", "JOB-1"));
        assertEquals("Job update", PushMessages.body("SOMETHING_NEW", null));
        assertEquals("Job update: JOB-9", PushMessages.body(null, "JOB-9"));
    }
}
