package com.truereport.support;

import javax.crypto.Cipher;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.IvParameterSpec;
import javax.crypto.spec.PBEKeySpec;
import javax.crypto.spec.SecretKeySpec;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.util.Arrays;

/**
 * OpenSSL-compatible backup container used by the M6-02 restore drill.
 *
 * <p>Mirrors exactly what {@code deploy/backup/backup-lib.sh} runs:
 * {@code openssl enc -aes-256-cbc -pbkdf2 -iter 10000 -md sha256 -salt} - the
 * {@code Salted__} magic, an 8-byte random salt, PBKDF2-HMAC-SHA256 (10000
 * iterations) deriving a 32-byte key and 16-byte IV, then AES-256-CBC with
 * PKCS#5 padding. Test support only: production encryption stays openssl
 * (there is no application code for backups).
 */
public final class BackupCrypto {

    public static final byte[] MAGIC = "Salted__".getBytes(StandardCharsets.US_ASCII);
    public static final int SALT_LENGTH = 8;
    public static final int ITERATIONS = 10_000;
    private static final int KEY_BITS = 256;
    private static final int IV_BITS = 128;

    private BackupCrypto() {}

    public static byte[] encrypt(byte[] plaintext, char[] password) {
        try {
            byte[] salt = new byte[SALT_LENGTH];
            new SecureRandom().nextBytes(salt);
            byte[] ciphertext = cipher(Cipher.ENCRYPT_MODE, salt, password).doFinal(plaintext);
            ByteArrayOutputStream container = new ByteArrayOutputStream();
            container.writeBytes(MAGIC);
            container.writeBytes(salt);
            container.writeBytes(ciphertext);
            return container.toByteArray();
        } catch (GeneralSecurityException failure) {
            throw new IllegalStateException("backup encryption failed", failure);
        }
    }

    public static byte[] decrypt(byte[] container, char[] password) {
        if (container.length <= MAGIC.length + SALT_LENGTH
                || !Arrays.equals(MAGIC, Arrays.copyOf(container, MAGIC.length))) {
            throw new IllegalArgumentException("not an OpenSSL Salted__ backup container");
        }
        byte[] salt = Arrays.copyOfRange(container, MAGIC.length, MAGIC.length + SALT_LENGTH);
        byte[] ciphertext = Arrays.copyOfRange(container, MAGIC.length + SALT_LENGTH, container.length);
        try {
            return cipher(Cipher.DECRYPT_MODE, salt, password).doFinal(ciphertext);
        } catch (GeneralSecurityException failure) {
            throw new IllegalStateException("backup decryption failed (wrong key or corrupted file)", failure);
        }
    }

    private static Cipher cipher(int mode, byte[] salt, char[] password) throws GeneralSecurityException {
        PBEKeySpec spec = new PBEKeySpec(password, salt, ITERATIONS, KEY_BITS + IV_BITS);
        byte[] derived = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                .generateSecret(spec)
                .getEncoded();
        try {
            Cipher cipher = Cipher.getInstance("AES/CBC/PKCS5Padding");
            cipher.init(
                    mode,
                    new SecretKeySpec(derived, 0, KEY_BITS / 8, "AES"),
                    new IvParameterSpec(derived, KEY_BITS / 8, IV_BITS / 8));
            return cipher;
        } finally {
            Arrays.fill(derived, (byte) 0);
        }
    }
}
