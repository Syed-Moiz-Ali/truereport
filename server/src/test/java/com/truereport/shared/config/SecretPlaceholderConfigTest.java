package com.truereport.shared.config;

import org.junit.jupiter.api.Test;

import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M0-09 (placeholder-secret guard tests, complementing M0-03's
 * ProductionSafetyGuard tests): production secret placeholders must
 * never carry a non-empty default in application.yml — an unset
 * variable must fail placeholder resolution (or trip the guard), not
 * silently boot with a known value. The one sanctioned empty default
 * is DELIVERY_WEBHOOK_SECRET, whose blank/placeholder values the
 * prod guard rejects (M0-03); APP_PII_KEYS may stay empty because
 * PiiCipher requires it or APP_ENCRYPTION_KEY to be set.
 */
class SecretPlaceholderConfigTest {

    private static final String[] NO_DEFAULT_ALLOWED = {
            "JWT_SECRET", "APP_ENCRYPTION_KEY", "DB_PASSWORD", "DB_USER"
    };

    private String applicationYml() throws Exception {
        try (InputStream in = getClass().getResourceAsStream("/application.yml")) {
            assertNotNull(in, "application.yml must be on the test classpath");
            return new String(in.readAllBytes(), StandardCharsets.UTF_8);
        }
    }

    @Test
    void coreSecretsHaveNoNonEmptyDefaults() throws Exception {
        String yml = applicationYml();
        for (String name : NO_DEFAULT_ALLOWED) {
            Matcher matcher = Pattern.compile("\\$\\{" + name + ":([^}]*)\\}").matcher(yml);
            while (matcher.find()) {
                assertTrue(matcher.group(1).isBlank(),
                        name + " must not define a default secret value: ${" + name + ":"
                                + matcher.group(1) + "}");
            }
        }
    }

    @Test
    void webhookSecretOnlyEmptyDefaultIsAllowed() throws Exception {
        String yml = applicationYml();
        Matcher matcher = Pattern.compile("\\$\\{DELIVERY_WEBHOOK_SECRET:([^}]*)\\}").matcher(yml);
        boolean found = false;
        while (matcher.find()) {
            found = true;
            assertTrue(matcher.group(1).isBlank(),
                    "DELIVERY_WEBHOOK_SECRET may only default to empty (prod guard rejects blank/placeholder)");
        }
        assertTrue(found, "DELIVERY_WEBHOOK_SECRET placeholder must exist in application.yml");
    }
}
