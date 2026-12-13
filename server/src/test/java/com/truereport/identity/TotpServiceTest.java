package com.truereport.identity;

import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (identity): TotpService against the RFC 4226 HOTP test
 * vectors (secret "12345678901234567890"), the +/-1 step verification
 * window, replay rejection via lastAcceptedStep, malformed codes, base32
 * round-trip/padding tolerance, secret generation shape and the
 * otpauth URI format.
 */
class TotpServiceTest {

    private static final String SECRET = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"; // base32 of the RFC ASCII secret
    private static final String[] RFC_CODES = {
            "755224", "287082", "359152", "969429", "338314",
            "254676", "287922", "162583", "399871", "520489"};

    private final TotpService totp = new TotpService();

    private static Instant atStep(long step) {
        return Instant.ofEpochSecond(step * 30);
    }

    @Test
    void rfc4226Vectors() {
        for (int step = 0; step < RFC_CODES.length; step++) {
            assertEquals(RFC_CODES[step], totp.currentCode(SECRET, atStep(step)),
                    "step " + step);
        }
        // Mid-step instants map to the same step.
        assertEquals("755224", totp.currentCode(SECRET, Instant.ofEpochSecond(29)));
        assertEquals("287082", totp.currentCode(SECRET, Instant.ofEpochSecond(30)));

        String eightDigits = totp.code(SECRET, atStep(0), 8);
        assertEquals(8, eightDigits.length());
        assertTrue(eightDigits.endsWith("755224"), eightDigits);
    }

    @Test
    void verifyWindowAndReplayProtection() {
        long step = 100;
        String current = totp.currentCode(SECRET, atStep(step));
        assertEquals(step, totp.verify(SECRET, current, atStep(step), null));
        assertEquals(step, totp.verify(SECRET, current, atStep(step), step - 1));

        String previous = totp.currentCode(SECRET, atStep(step - 1));
        assertEquals(step - 1, totp.verify(SECRET, previous, atStep(step), null),
                "previous step accepted within the window");

        String next = totp.currentCode(SECRET, atStep(step + 1));
        assertEquals(step + 1, totp.verify(SECRET, next, atStep(step), null),
                "next step accepted within the window");

        String twoAhead = totp.currentCode(SECRET, atStep(step + 2));
        assertEquals(-1, totp.verify(SECRET, twoAhead, atStep(step), null),
                "outside the window is rejected");

        // Replay: a step at or below the last accepted step never verifies again.
        assertEquals(-1, totp.verify(SECRET, current, atStep(step), step));
        assertEquals(-1, totp.verify(SECRET, previous, atStep(step), step - 1));

        assertEquals(-1, totp.verify(SECRET, "000000", atStep(step), null),
                "wrong code rejected");
    }

    @Test
    void malformedCodesRejected() {
        Instant now = atStep(7);
        assertEquals(-1, totp.verify(SECRET, null, now, null));
        assertEquals(-1, totp.verify(SECRET, "", now, null));
        assertEquals(-1, totp.verify(SECRET, "12345", now, null));
        assertEquals(-1, totp.verify(SECRET, "1234567", now, null));
        assertEquals(-1, totp.verify(SECRET, "abcdef", now, null));
        assertEquals(-1, totp.verify(SECRET, "12 456", now, null));
    }

    @Test
    void base32RoundTripPaddingAndValidation() {
        byte[] data = "12345678901234567890".getBytes(StandardCharsets.US_ASCII);
        assertEquals(SECRET, TotpService.base32Encode(data));
        assertArrayEquals(data, TotpService.base32Decode(SECRET));
        assertArrayEquals(data, TotpService.base32Decode(SECRET.toLowerCase()));
        assertArrayEquals(data, TotpService.base32Decode(SECRET + "======"));
        assertArrayEquals("hi".getBytes(StandardCharsets.US_ASCII),
                TotpService.base32Decode("NBUQ===="));
        assertThrows(IllegalArgumentException.class, () -> TotpService.base32Decode("BAD!CHARS"));
        assertThrows(IllegalArgumentException.class, () -> TotpService.base32Decode("018"));
    }

    @Test
    void generatedSecretsAreWellFormedAndVerifiable() {
        Set<String> seen = new java.util.HashSet<>();
        for (int i = 0; i < 20; i++) {
            String secret = totp.generateSecret();
            assertEquals(32, secret.length(), secret);
            assertTrue(secret.chars().allMatch(c ->
                    (c >= 'A' && c <= 'Z') || (c >= '2' && c <= '7')), secret);
            seen.add(secret);
            Instant now = Instant.now();
            String code = totp.currentCode(secret, now);
            assertEquals(6, code.length());
            assertTrue(totp.verify(secret, code, now, null) >= 0,
                    "freshly generated secret verifies its own code");
        }
        assertEquals(20, seen.size(), "secrets are unique per generation");
        assertNotEquals(totp.generateSecret(), totp.generateSecret());
    }

    @Test
    void otpauthUriEncodesIssuerAndAccount() {
        String uri = totp.otpauthUri("True Report", "user@example.test", SECRET);
        assertTrue(uri.startsWith("otpauth://totp/True%20Report:user%40example.test?"), uri);
        assertTrue(uri.contains("secret=" + SECRET), uri);
        assertTrue(uri.contains("issuer=True%20Report"), uri);
        assertTrue(uri.endsWith("&digits=6&period=30"), uri);
    }
}
