package com.truereport.shared.error;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** M6-08: PII/secret masking used by error logs and error-tracking payloads. */
class PiiSanitizerTest {

    @Test
    void masksEmailsTokensAndSecretPairs() {
        String input = "user a.b@example.com failed: Authorization=Bearer sk_live_123 "
                + "password=hunter2 api_key: abc refresh_token=zzz";
        String clean = PiiSanitizer.sanitize(input);

        assertFalse(clean.contains("a.b@example.com"));
        assertFalse(clean.contains("sk_live_123"));
        assertFalse(clean.contains("hunter2"));
        assertFalse(clean.contains("abc"));
        assertFalse(clean.contains("zzz"));
        assertTrue(clean.contains("[redacted]"));
    }

    @Test
    void masksJwtsAndBoundsLength() {
        String jwt = "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ4In0.c2lnbmF0dXJl";
        String clean = PiiSanitizer.sanitize("token " + jwt);
        assertFalse(clean.contains(jwt));

        String longValue = PiiSanitizer.sanitize("x".repeat(2000));
        assertEquals(503, longValue.length(), "500 chars + ellipsis");
    }

    @Test
    void keepsHarmlessTextAndNull() {
        assertEquals("job 42 not found", PiiSanitizer.sanitize("job 42 not found"));
        assertNull(PiiSanitizer.sanitize((String) null));
    }

    @Test
    void sanitizedThrowableKeepsTypeFramesAndCauseChainButMasksMessages() {
        IllegalStateException error = new IllegalStateException(
                "failed for user@example.com with token=abc123",
                new RuntimeException("password=hunter2"));
        error.addSuppressed(new IllegalArgumentException("owner is other@example.com"));

        Throwable safe = PiiSanitizer.sanitize(error);

        assertNotNull(safe);
        assertTrue(safe.getMessage().contains("IllegalStateException"), "original type is kept in text");
        assertFalse(safe.getMessage().contains("user@example.com"));
        assertFalse(safe.getMessage().contains("abc123"));
        assertNotNull(safe.getCause());
        assertFalse(safe.getCause().getMessage().contains("hunter2"));
        assertEquals(1, safe.getSuppressed().length);
        assertFalse(safe.getSuppressed()[0].getMessage().contains("other@example.com"));
        assertEquals(error.getStackTrace().length, safe.getStackTrace().length);
        assertNull(PiiSanitizer.sanitize((Throwable) null));
    }
}
