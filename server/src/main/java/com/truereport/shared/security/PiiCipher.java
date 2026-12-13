package com.truereport.shared.security;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
public class PiiCipher {

    private final PiiCrypto crypto;
    private final PiiCrypto customerIdentityCrypto;

    public PiiCipher(@Value("${truereport.pii.keys:}") String keys,
                     @Value("${truereport.pii.active-key-id:v1}") String activeKeyId,
                     @Value("${truereport.encryption.key:}") String fallbackKey,
                     @Value("${truereport.encryption.previous-key:}") String previousKey) {
        this.crypto = PiiCrypto.fromStrings(keys, fallbackKey, activeKeyId);
        if (this.crypto == null) {
            throw new IllegalStateException("APP_PII_KEYS or APP_ENCRYPTION_KEY is required");
        }
        // Customer-identity HMACs are computed with the previous root key when
        // one is configured so existing identity tokens/search values stay
        // stable across APP_ENCRYPTION_KEY rotation (FIX.1/A-FF-10). Rotating
        // the identity root itself requires a reindex of stored tokens.
        String identityKey = previousKey != null && !previousKey.isBlank() ? previousKey : fallbackKey;
        this.customerIdentityCrypto = PiiCrypto.fromStrings(null, identityKey, "identity");
        if (this.customerIdentityCrypto == null)
            throw new IllegalStateException(
                    "APP_ENCRYPTION_KEY is required for stable private customer grouping");
        PiiStringConverter.register(this);
    }

    public String encrypt(String value) {
        return crypto.encrypt(value);
    }

    public String decrypt(String value) {
        return crypto.decrypt(value);
    }

    public String searchToken(String workshopId, String field, String value) {
        return crypto.searchToken(workshopId, field, value);
    }

    public java.util.List<String> searchTokens(String workshopId, String field, String value) {
        return crypto.searchTokens(workshopId, field, value);
    }

    /** Stable across PII data-key rotations; the application's root key rotation requires reindexing. */
    public String customerNameIdentity(String workshopId, String name) {
        return customerIdentityCrypto.searchToken(workshopId, "name", name);
    }

    public String activeKeyId() {
        return crypto.activeKeyId();
    }
}
