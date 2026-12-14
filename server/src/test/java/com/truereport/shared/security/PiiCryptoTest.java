package com.truereport.shared.security;

import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (shared/security): PiiCrypto key-ring guards, environment/
 * string parsing, envelope encrypt/decrypt incl. retired-key decrypt and
 * tamper/short-payload rejection, isEncrypted shapes, and search-token
 * normalization per field family.
 */
class PiiCryptoTest {

    private static String keyB64(int fill) {
        byte[] bytes = new byte[32];
        java.util.Arrays.fill(bytes, (byte) fill);
        return Base64.getEncoder().encodeToString(bytes);
    }

    private static PiiCrypto ring() {
        Map<String, String> keys = new LinkedHashMap<>();
        keys.put("v1", keyB64(1));
        keys.put("v2", keyB64(2));
        return new PiiCrypto("v2", keys);
    }

    @Test
    void constructorGuards() {
        assertThrows(IllegalArgumentException.class, () -> new PiiCrypto(null, Map.of("v1", keyB64(1))));
        assertThrows(IllegalArgumentException.class, () -> new PiiCrypto("bad id!", Map.of("v1", keyB64(1))));
        assertThrows(IllegalArgumentException.class, () -> new PiiCrypto("", Map.of("v1", keyB64(1))));
        assertThrows(IllegalArgumentException.class, () -> new PiiCrypto("v1", null));
        assertThrows(IllegalArgumentException.class, () -> new PiiCrypto("v1", Map.of()));
        assertThrows(IllegalArgumentException.class, () -> new PiiCrypto("v9", Map.of("v1", keyB64(1))),
                "active key must be in the ring");
        assertThrows(IllegalArgumentException.class,
                () -> new PiiCrypto("v1", Map.of("v1", Base64.getEncoder().encodeToString(new byte[16]))),
                "keys must be 32 bytes");
        assertThrows(IllegalArgumentException.class, () -> new PiiCrypto("v1", Map.of("v1", "  ")));
        assertThrows(IllegalArgumentException.class, () -> new PiiCrypto("v1", Map.of("v1", "not!base64")));
        Map<String, String> nullValue = new LinkedHashMap<>();
        nullValue.put("v1", null);
        assertThrows(IllegalArgumentException.class, () -> new PiiCrypto("v1", nullValue));
        assertThrows(IllegalArgumentException.class,
                () -> new PiiCrypto("v1", Map.of("bad id", keyB64(1))), "entry ids validated too");
    }

    @Test
    void fromStringsParsing() {
        assertNull(PiiCrypto.fromStrings(null, null, "v1"));
        assertNull(PiiCrypto.fromStrings("", "  ", "v1"));
        assertThrows(IllegalArgumentException.class,
                () -> PiiCrypto.fromStrings("v1missingcolon", null, "v1"));
        assertThrows(IllegalArgumentException.class,
                () -> PiiCrypto.fromStrings("v1:", null, "v1"));
        assertThrows(IllegalArgumentException.class,
                () -> PiiCrypto.fromStrings(":abc", null, "v1"));

        PiiCrypto fromFallback = PiiCrypto.fromStrings(null, keyB64(7), null);
        assertEquals("v1", fromFallback.activeKeyId(), "blank active defaults to v1");
        assertTrue(fromFallback.decrypt(fromFallback.encrypt("secret")).equals("secret"));

        PiiCrypto fromRing = PiiCrypto.fromStrings(" v1 : " + keyB64(1) + " , v2:" + keyB64(2), null, "v2");
        assertEquals("v2", fromRing.activeKeyId());
        assertEquals("secret", fromRing.decrypt(fromRing.encrypt("secret")));
    }

    @Test
    void fromEnvironmentUsesProperties() {
        String previousKeys = System.getProperty("APP_PII_KEYS");
        String previousFallback = System.getProperty("APP_ENCRYPTION_KEY");
        String previousActive = System.getProperty("APP_PII_ACTIVE_KEY_ID");
        try {
            System.setProperty("APP_PII_KEYS", "v1:" + keyB64(3) + ",v2:" + keyB64(4));
            System.setProperty("APP_PII_ACTIVE_KEY_ID", "v2");
            PiiCrypto crypto = PiiCrypto.fromEnvironment();
            assertEquals("v2", crypto.activeKeyId());
            assertEquals("x", crypto.decrypt(crypto.encrypt("x")));

            // A non-blank property always wins over any process env value, so
            // this stays deterministic wherever the suite runs.
            System.setProperty("APP_PII_KEYS", "v9:" + keyB64(5));
            System.setProperty("APP_PII_ACTIVE_KEY_ID", "v9");
            PiiCrypto fallback = PiiCrypto.fromEnvironment();
            assertEquals("v9", fallback.activeKeyId());
            assertEquals("y", fallback.decrypt(fallback.encrypt("y")));
        } finally {
            restore("APP_PII_KEYS", previousKeys);
            restore("APP_ENCRYPTION_KEY", previousFallback);
            restore("APP_PII_ACTIVE_KEY_ID", previousActive);
        }
    }

    private static void restore(String name, String value) {
        if (value == null) {
            System.clearProperty(name);
        } else {
            System.setProperty(name, value);
        }
    }

    @Test
    void encryptDecryptRoundTripAndPassthrough() {
        PiiCrypto crypto = ring();
        assertNull(crypto.encrypt(null));
        assertEquals("", crypto.encrypt(""));
        assertNull(crypto.decrypt(null));
        assertEquals("", crypto.decrypt(""));

        String stored = crypto.encrypt("+971 50 123 4567");
        assertTrue(stored.startsWith("v2:"), "stored value carries the active key id");
        assertEquals("+971 50 123 4567", crypto.decrypt(stored));

        // Retired key still decrypts: encrypt under a v1-only ring, read with v1+v2.
        PiiCrypto oldRing = new PiiCrypto("v1", Map.of("v1", keyB64(1)));
        String legacy = oldRing.encrypt("legacy-vin");
        assertEquals("legacy-vin", crypto.decrypt(legacy));

        // Plain legacy values (no key prefix) pass through untouched.
        assertEquals("plain-text", crypto.decrypt("plain-text"));
        assertEquals(":leading-colon", crypto.decrypt(":leading-colon"));
    }

    @Test
    void decryptRejectsUnknownShortAndTampered() {
        PiiCrypto crypto = ring();
        assertThrows(IllegalStateException.class, () -> crypto.decrypt("v9:AAAA"),
                "unknown key id");
        String shortPayload = "v2:" + Base64.getEncoder().encodeToString(new byte[5]);
        assertThrows(IllegalStateException.class, () -> crypto.decrypt(shortPayload),
                "payload must exceed the IV length");
        String tampered = crypto.encrypt("sensitive");
        char[] chars = tampered.toCharArray();
        int flipAt = 10; // inside the base64 payload, away from padding bits
        chars[flipAt] = chars[flipAt] == 'A' ? 'B' : 'A';
        assertThrows(IllegalStateException.class, () -> crypto.decrypt(new String(chars)),
                "GCM tag verification must reject tampering");
    }

    @Test
    void isEncryptedShapes() {
        PiiCrypto crypto = ring();
        assertFalse(crypto.isEncrypted(null));
        assertFalse(crypto.isEncrypted(""));
        assertFalse(crypto.isEncrypted("no-colon-here"));
        assertFalse(crypto.isEncrypted(":v1:abc"));
        assertTrue(crypto.isEncrypted("v1:abc"), "ring key id");
        assertTrue(crypto.isEncrypted("v2:abc"));
        assertTrue(crypto.isEncrypted("v123:abc"), "version-shaped id accepted for rotation");
        assertFalse(crypto.isEncrypted("v1234:abc"), "more than 3 digits is not version-shaped");
        assertFalse(crypto.isEncrypted("zz:abc"));
        assertTrue(crypto.isEncrypted(crypto.encrypt("x")));
    }

    @Test
    void searchTokensNormalizePerField() {
        PiiCrypto crypto = ring();
        assertEquals(java.util.List.of(), crypto.searchTokens("w1", "vin", null));
        assertTrue(crypto.searchTokens("w1", "vin", "  ").isEmpty());
        assertNull(crypto.searchToken("w1", "vin", null));
        assertNull(crypto.searchToken("w1", "vin", " "));

        // Ring of two keys yields one token per key.
        assertEquals(2, crypto.searchTokens("w1", "vin", "ABC123").size());

        // VIN/plate strip separators and case-fold.
        assertEquals(crypto.searchToken("w1", "vin", "AB-12 3"),
                crypto.searchToken("w1", "vin", "ab123"));
        assertEquals(crypto.searchToken("w1", "plate", "DXB-1"),
                crypto.searchToken("w1", "plate", "dxb 1"));

        // Phone keeps digits only.
        assertEquals(crypto.searchToken("w1", "phone", "+971 (50) 123-4567"),
                crypto.searchToken("w1", "phone", "971501234567"));

        // Free text collapses whitespace runs and trims.
        assertEquals(crypto.searchToken("w1", "name", "  John   Doe "),
                crypto.searchToken("w1", "name", "john doe"));
        assertEquals(crypto.searchToken("w1", "email", " A@B.Test "),
                crypto.searchToken("w1", "email", "a@b.test"));

        // Tokens are separated by workshop, field and key.
        assertNotEquals(crypto.searchToken("w1", "vin", "AB123"),
                crypto.searchToken("w2", "vin", "AB123"));
        assertNotEquals(crypto.searchToken("w1", "vin", "AB123"),
                crypto.searchToken("w1", "plate", "AB123"));
        PiiCrypto otherRing = new PiiCrypto("v1", Map.of("v1", keyB64(9)));
        assertNotEquals(otherRing.searchToken("w1", "vin", "AB123"),
                crypto.searchToken("w1", "vin", "AB123"));

        assertThrows(IllegalArgumentException.class, () -> crypto.searchToken("w1", "ssn", "x"));
        assertThrows(IllegalArgumentException.class, () -> crypto.searchTokens("w1", "ssn", "x"));

        // Token is a stable lowercase hex digest, never the plaintext.
        String token = crypto.searchToken("w1", "vin", "SECRET-VIN");
        assertTrue(token.matches("[0-9a-f]{64}"));
        assertFalse(token.contains("secret"));
        assertEquals("v2", crypto.activeKeyId());
    }

    @Test
    void utf8RoundTrip() {
        PiiCrypto crypto = ring();
        String value = "سيارة 🚗 Café";
        assertEquals(value, crypto.decrypt(crypto.encrypt(value)));
        assertEquals(value.getBytes(StandardCharsets.UTF_8).length > 0,
                crypto.encrypt(value).length() > 0);
    }
}
