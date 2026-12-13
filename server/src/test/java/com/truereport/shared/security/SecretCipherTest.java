package com.truereport.shared.security;

import org.junit.jupiter.api.Test;

import java.util.Base64;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * FIX.1 (A-FF-10): key rotation must keep legacy ciphertext readable.
 * Encryption uses the active key only; decryption falls back to previous keys.
 */
class SecretCipherTest {

    private static String key(int seed) {
        byte[] bytes = new byte[32];
        for (int i = 0; i < bytes.length; i++) {
            bytes[i] = (byte) (seed + i);
        }
        return Base64.getEncoder().encodeToString(bytes);
    }

    private static final String OLD_KEY = key(11);
    private static final String NEW_KEY = key(77);

    @Test
    void decryptsCiphertextMadeWithPreviousKey() {
        SecretCipher oldOnly = new SecretCipher(new EncryptionProperties(OLD_KEY, null));
        byte[] legacy = oldOnly.encrypt("tok_legacy");

        SecretCipher rotated = new SecretCipher(new EncryptionProperties(NEW_KEY, OLD_KEY));
        assertEquals("tok_legacy", rotated.decrypt(legacy));
    }

    @Test
    void newCiphertextUsesActiveKeyOnly() {
        SecretCipher rotated = new SecretCipher(new EncryptionProperties(NEW_KEY, OLD_KEY));
        byte[] fresh = rotated.encrypt("tok_new");

        SecretCipher oldOnly = new SecretCipher(new EncryptionProperties(OLD_KEY, null));
        assertThrows(IllegalStateException.class, () -> oldOnly.decrypt(fresh));
        assertEquals("tok_new", rotated.decrypt(fresh));
    }

    @Test
    void undecryptableCiphertextStillFails() {
        SecretCipher rotated = new SecretCipher(new EncryptionProperties(NEW_KEY, OLD_KEY));
        byte[] tampered = rotated.encrypt("tok_new");
        tampered[tampered.length - 1] ^= 1;
        assertThrows(IllegalStateException.class, () -> rotated.decrypt(tampered));
    }

    @Test
    void blankPreviousKeyIsIgnored() {
        SecretCipher cipher = new SecretCipher(new EncryptionProperties(NEW_KEY, " "));
        assertEquals("x", cipher.decrypt(cipher.encrypt("x")));
    }

    @Test
    void roundTripIsUtf8() {
        SecretCipher cipher = new SecretCipher(new EncryptionProperties(NEW_KEY, OLD_KEY));
        String value = "sëcret-✓";
        assertEquals(value, cipher.decrypt(cipher.encrypt(value)));
    }
}
