package com.truereport.shared.security;

import org.junit.jupiter.api.Test;
import java.util.Map;
import static org.junit.jupiter.api.Assertions.*;

class PiiSearchTest {
    static final String OLD = java.util.Base64.getEncoder().encodeToString(new byte[32]);
    static final String NEW =
            java.util.Base64.getEncoder()
                    .encodeToString("12345678901234567890123456789012".getBytes());

    @Test
    void indexesAreTenantFieldAndPurposeSeparatedWithNormalization() {
        var crypto = new PiiCrypto("v1", Map.of("v1", OLD));
        assertEquals(
                crypto.searchToken("a", "vin", "9BW-ZZZ377 VT123456"),
                crypto.searchToken("a", "vin", "9bwzzz377vt123456"));
        assertNotEquals(
                crypto.searchToken("a", "vin", "TEST"), crypto.searchToken("b", "vin", "TEST"));
        assertNotEquals(
                crypto.searchToken("a", "vin", "TEST"), crypto.searchToken("a", "plate", "TEST"));
        assertEquals(
                crypto.searchToken("a", "phone", "+971 50 000 0099"),
                crypto.searchToken("a", "phone", "971500000099"));
        assertNotEquals(crypto.encrypt("TEST"), crypto.encrypt("TEST"));
    }

    @Test
    void configuredOldKeyRemainsSearchableDuringRotation() {
        var old = new PiiCrypto("v1", Map.of("v1", OLD));
        var rotated = new PiiCrypto("v2", Map.of("v1", OLD, "v2", NEW));
        assertTrue(
                rotated.searchTokens("tenant", "name", "Owner")
                        .contains(old.searchToken("tenant", "name", "owner")));
        assertNotEquals(
                rotated.searchToken("tenant", "name", "owner"),
                old.searchToken("tenant", "name", "owner"));
    }
}
