package com.truereport.ops;

import com.truereport.support.BackupCrypto;
import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.Random;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-02 unit checks for the backup encryption format: OpenSSL interop,
 * roundtrip, fresh salt and rejection of wrong keys / tampered files.
 */
class BackupCryptoTest {

    // Generated once with the real openssl the scripts use (OpenSSL 3.5.7):
    //   printf 'TrueReport backup drill vector\n' |
    //   openssl enc -aes-256-cbc -pbkdf2 -iter 10000 -md sha256 -salt \
    //     -pass env:BACKUP_ENCRYPTION_KEY
    // with BACKUP_ENCRYPTION_KEY=drill-test-passphrase. Pins the exact
    // container format the shell tooling produces.
    private static final String OPENSSL_VECTOR_BASE64 =
            "U2FsdGVkX1+rWcKtf/mtGL4AlRaG+Xq+VXw3oe4eIeTiyfSIsGkFyurfkzvHV64J";
    private static final char[] VECTOR_PASSWORD = "drill-test-passphrase".toCharArray();
    private static final byte[] VECTOR_PLAINTEXT =
            "TrueReport backup drill vector\n".getBytes(StandardCharsets.UTF_8);

    private static byte[] payload() {
        byte[] payload = new byte[4096];
        new Random(42).nextBytes(payload);
        return payload;
    }

    @Test
    void decryptsARealOpensslContainer() {
        byte[] decrypted = BackupCrypto.decrypt(
                Base64.getDecoder().decode(OPENSSL_VECTOR_BASE64), VECTOR_PASSWORD);
        assertArrayEquals(VECTOR_PLAINTEXT, decrypted);
    }

    @Test
    void roundTripsArbitraryBytes() {
        char[] password = "roundtrip passphrase".toCharArray();
        byte[] plaintext = payload();
        byte[] container = BackupCrypto.encrypt(plaintext, password);
        assertArrayEquals(plaintext, BackupCrypto.decrypt(container, password));
    }

    @Test
    void writesTheOpensslHeaderAndAFreshSaltPerEncryption() {
        char[] password = "salt passphrase".toCharArray();
        byte[] first = BackupCrypto.encrypt(VECTOR_PLAINTEXT, password);
        byte[] second = BackupCrypto.encrypt(VECTOR_PLAINTEXT, password);
        assertArrayEquals(BackupCrypto.MAGIC, java.util.Arrays.copyOf(first, BackupCrypto.MAGIC.length));
        assertFalse(java.util.Arrays.equals(first, second), "salt must be random per encryption");
        assertTrue(first.length > BackupCrypto.MAGIC.length + BackupCrypto.SALT_LENGTH);
    }

    @Test
    void rejectsAWrongKey() {
        byte[] container = BackupCrypto.encrypt(payload(), "right key".toCharArray());
        assertThrows(IllegalStateException.class,
                () -> BackupCrypto.decrypt(container, "wrong key".toCharArray()));
    }

    @Test
    void rejectsTamperedCiphertext() {
        byte[] container = BackupCrypto.encrypt(payload(), "tamper key".toCharArray());
        container[container.length - 1] ^= 0x01;
        assertThrows(IllegalStateException.class,
                () -> BackupCrypto.decrypt(container, "tamper key".toCharArray()));
    }

    @Test
    void rejectsAFileThatIsNotAnOpensslContainer() {
        assertThrows(IllegalArgumentException.class,
                () -> BackupCrypto.decrypt("plain file".getBytes(StandardCharsets.UTF_8),
                        "any key".toCharArray()));
    }
}
