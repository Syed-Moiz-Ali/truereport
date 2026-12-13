package com.truereport.shared.config;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.nio.file.Files;
import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (config): ProductionSafetyGuard startup rules — non-prod
 * bypass, filesystem/persistent-volume/root requirements, tmpfs and
 * web-root placement bans, free-space floor, and the delivery/seed/
 * docs exposure gates.
 */
class ProductionSafetyGuardTest {

    private Path temp;

    @BeforeEach
    void createRoot() throws Exception {
        // Under target/ (not java.io.tmpdir): Linux CI temp dirs live in
        // /tmp, which the guard rightly rejects as ephemeral tmpfs.
        temp = Files.createDirectories(
                Path.of("target", "fx4-guard-" + java.util.UUID.randomUUID()));
    }

    @AfterEach
    void deleteRoot() throws Exception {
        if (temp != null && Files.exists(temp)) {
            try (var walk = Files.walk(temp)) {
                walk.sorted(java.util.Comparator.reverseOrder())
                        .forEach(path -> {
                            try {
                                Files.deleteIfExists(path);
                            } catch (Exception ignored) {
                            }
                        });
            }
        }
    }

    private ProductionSafetyGuard guard(String profiles, String provider, String root,
                                        boolean persistent, String webRoot, long minFree,
                                        boolean fakeDelivery, String emailProvider,
                                        boolean realRecipients, boolean seed,
                                        boolean apiDocs, boolean swagger) {
        return new ProductionSafetyGuard(profiles, provider, root, persistent, webRoot, minFree,
                fakeDelivery, emailProvider, realRecipients, seed, apiDocs, swagger);
    }

    private ProductionSafetyGuard safeProd(Path root) {
        return guard("prod", "filesystem", root.toString(), true, "", 0,
                false, "smtp", true, false, false, false);
    }

    @Test
    void nonProdProfilesBypassEveryRule() {
        assertDoesNotThrow(() -> guard("dev", "local", "", false, "", 0,
                true, "fake", false, true, true, true));
        assertDoesNotThrow(() -> guard("", "s3", "/tmp", false, "", Long.MAX_VALUE,
                true, "fake", false, true, true, true));
    }

    @Test
    void prodProviderAndPersistenceRules() {
        IllegalStateException provider = assertThrows(IllegalStateException.class,
                () -> guard("prod", "local", temp.toString(), true, "", 0,
                        false, "smtp", true, false, false, false));
        assertTrue(provider.getMessage().contains("STORAGE_PROVIDER"), provider.getMessage());

        IllegalStateException volume = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), false, "", 0,
                        false, "smtp", true, false, false, false));
        assertTrue(volume.getMessage().contains("persistent volume"), volume.getMessage());
    }

    @Test
    void prodStorageRootPlacementRules() throws Exception {
        Path base = temp;
        IllegalStateException missing = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", " ", true, "", 0,
                        false, "smtp", true, false, false, false));
        assertTrue(missing.getMessage().contains("storage root is missing"), missing.getMessage());

        IllegalStateException notDir = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", base.resolve("nope").toString(), true, "", 0,
                        false, "smtp", true, false, false, false));
        assertTrue(notDir.getMessage().contains("not a directory"), notDir.getMessage());

        Path staticRoot = Files.createDirectories(base.resolve("static"));
        IllegalStateException webSegment = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", staticRoot.toString(), true, "", 0,
                        false, "smtp", true, false, false, false));
        assertTrue(webSegment.getMessage().contains("web/static"), webSegment.getMessage());

        Path inner = Files.createDirectories(base.resolve("data"));
        IllegalStateException insideWeb = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", inner.toString(), true, base.toString(), 0,
                        false, "smtp", true, false, false, false));
        assertTrue(insideWeb.getMessage().contains("web root"), insideWeb.getMessage());

        IllegalStateException space = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", base.toString(), true, "", Long.MAX_VALUE,
                        false, "smtp", true, false, false, false));
        assertTrue(space.getMessage().contains("insufficient free space"), space.getMessage());
    }

    @Test
    void prodDeliverySeedAndDocsGates() {
        IllegalStateException fake = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                        true, "smtp", true, false, false, false));
        assertTrue(fake.getMessage().contains("fake delivery"), fake.getMessage());

        IllegalStateException fakeEmail = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                        false, "fake", true, false, false, false));
        assertTrue(fakeEmail.getMessage().contains("fake email"), fakeEmail.getMessage());

        IllegalStateException recipients = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                        false, "smtp", false, false, false, false));
        assertTrue(recipients.getMessage().contains("real recipients"), recipients.getMessage());

        IllegalStateException seed = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                        false, "smtp", true, true, false, false));
        assertTrue(seed.getMessage().contains("seed data"), seed.getMessage());

        IllegalStateException docs = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                        false, "smtp", true, false, true, false));
        assertTrue(docs.getMessage().contains("OpenAPI"), docs.getMessage());

        assertDoesNotThrow(() -> safeProd(temp));
    }
}
