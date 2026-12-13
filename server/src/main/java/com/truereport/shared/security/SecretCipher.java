package com.truereport.shared.security;

import org.springframework.stereotype.Component;

import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;

/**
 * AES-GCM cipher for stored secrets (public-link tokens, TOTP secrets).
 * Encryption always uses the active key; decryption tries the active key
 * first and then any previous keys (FIX.1 key rotation, A-FF-10), so rows
 * encrypted before rotation stay readable without re-encrypting them.
 * The previous key must be removed from configuration once legacy rows
 * have been re-encrypted or expired.
 */
@Component
public class SecretCipher {

    private static final int IV_BYTES = 12;
    private static final int TAG_BITS = 128;

    private final SecureRandom random = new SecureRandom();
    private final SecretKeySpec key;
    private final List<SecretKeySpec> decryptKeys;

    public SecretCipher(EncryptionProperties properties) {
        this.key = parseKey(properties.key(), "APP_ENCRYPTION_KEY");
        List<SecretKeySpec> keys = new ArrayList<>();
        keys.add(this.key);
        if (properties.previousKey() != null && !properties.previousKey().isBlank()) {
            for (String previous : properties.previousKey().split(",")) {
                if (!previous.isBlank()) {
                    keys.add(parseKey(previous.trim(), "APP_ENCRYPTION_KEY_PREVIOUS"));
                }
            }
        }
        this.decryptKeys = List.copyOf(keys);
    }

    private static SecretKeySpec parseKey(String value, String name) {
        if (value == null || value.isBlank()) {
            throw new IllegalArgumentException(name + " must be a base64-encoded 32-byte key");
        }
        byte[] keyBytes = Base64.getDecoder().decode(value.trim());
        if (keyBytes.length != 32) {
            throw new IllegalArgumentException("APP_ENCRYPTION_KEY must be a base64-encoded 32-byte key");
        }
        return new SecretKeySpec(keyBytes, "AES");
    }

    public byte[] encrypt(String plaintext) {
        try {
            byte[] iv = new byte[IV_BYTES];
            random.nextBytes(iv);
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE, key, new GCMParameterSpec(TAG_BITS, iv));
            byte[] ciphertext = cipher.doFinal(plaintext.getBytes(StandardCharsets.UTF_8));
            return ByteBuffer.allocate(iv.length + ciphertext.length).put(iv).put(ciphertext).array();
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("Unable to encrypt secret", e);
        }
    }

    public String decrypt(byte[] payload) {
        if (payload == null || payload.length <= IV_BYTES) {
            throw new IllegalArgumentException("Invalid encrypted secret");
        }
        GeneralSecurityException lastFailure = null;
        for (SecretKeySpec candidate : decryptKeys) {
            try {
                ByteBuffer buffer = ByteBuffer.wrap(payload);
                byte[] iv = new byte[IV_BYTES];
                buffer.get(iv);
                byte[] ciphertext = new byte[buffer.remaining()];
                buffer.get(ciphertext);
                Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
                cipher.init(Cipher.DECRYPT_MODE, candidate, new GCMParameterSpec(TAG_BITS, iv));
                return new String(cipher.doFinal(ciphertext), StandardCharsets.UTF_8);
            } catch (GeneralSecurityException e) {
                lastFailure = e;
            }
        }
        throw new IllegalStateException("Unable to decrypt secret", lastFailure);
    }
}
