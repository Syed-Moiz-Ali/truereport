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
 *
 * M0-03 / E-04 (plan): prod webhook-secret rule — blank or placeholder
 * DELIVERY_WEBHOOK_SECRET values fail fast; a real value passes. The
 * guard deliberately has NO TOTP requirement (NO-2FA decision
 * 2026-12-10): a valid prod config needs no totp flag at all.
 */
class ProductionSafetyGuardTest {

    // Obviously fake, test-only value with no placeholder markers.
    private static final String VALID_WEBHOOK_SECRET = "W7kX2pQ9mB4vN6rT8yZ3sD5fG1hJ0aKq=";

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
                                        boolean apiDocs, boolean swagger,
                                        String webhookSecret) {
        return guard(profiles, provider, root, persistent, webRoot, minFree,
                fakeDelivery, emailProvider, realRecipients, seed, apiDocs, swagger,
                webhookSecret, "");
    }

    private ProductionSafetyGuard guard(String profiles, String provider, String root,
                                        boolean persistent, String webRoot, long minFree,
                                        boolean fakeDelivery, String emailProvider,
                                        boolean realRecipients, boolean seed,
                                        boolean apiDocs, boolean swagger,
                                        String webhookSecret, String billingWebhookSecret) {
        return guard(profiles, provider, root, persistent, webRoot, minFree,
                fakeDelivery, emailProvider, realRecipients, seed, apiDocs, swagger,
                webhookSecret, billingWebhookSecret, "", "", "", "");
    }

    private ProductionSafetyGuard guard(String profiles, String provider, String root,
                                        boolean persistent, String webRoot, long minFree,
                                        boolean fakeDelivery, String emailProvider,
                                        boolean realRecipients, boolean seed,
                                        boolean apiDocs, boolean swagger,
                                        String webhookSecret, String billingWebhookSecret,
                                        String smsProvider, String smsUrl, String smsKey,
                                        String smsSenderId) {
        return guard(profiles, provider, root, persistent, webRoot, minFree,
                fakeDelivery, emailProvider, realRecipients, seed, apiDocs, swagger,
                webhookSecret, billingWebhookSecret, smsProvider, smsUrl, smsKey, smsSenderId,
                "", "", "", "");
    }

    private ProductionSafetyGuard guard(String profiles, String provider, String root,
                                        boolean persistent, String webRoot, long minFree,
                                        boolean fakeDelivery, String emailProvider,
                                        boolean realRecipients, boolean seed,
                                        boolean apiDocs, boolean swagger,
                                        String webhookSecret, String billingWebhookSecret,
                                        String smsProvider, String smsUrl, String smsKey,
                                        String smsSenderId, String whatsappProvider,
                                        String whatsappUrl, String whatsappToken,
                                        String whatsappPhoneNumberId) {
        return guard(profiles, provider, root, persistent, webRoot, minFree,
                fakeDelivery, emailProvider, realRecipients, seed, apiDocs, swagger,
                webhookSecret, billingWebhookSecret, smsProvider, smsUrl, smsKey, smsSenderId,
                whatsappProvider, whatsappUrl, whatsappToken, whatsappPhoneNumberId,
                "", "", "", "");
    }

    private ProductionSafetyGuard guard(String profiles, String provider, String root,
                                        boolean persistent, String webRoot, long minFree,
                                        boolean fakeDelivery, String emailProvider,
                                        boolean realRecipients, boolean seed,
                                        boolean apiDocs, boolean swagger,
                                        String webhookSecret, String billingWebhookSecret,
                                        String smsProvider, String smsUrl, String smsKey,
                                        String smsSenderId, String whatsappProvider,
                                        String whatsappUrl, String whatsappToken,
                                        String whatsappPhoneNumberId, String pushProvider,
                                        String pushUrl, String pushToken, String pushProjectId) {
        return new ProductionSafetyGuard(profiles, provider, root, persistent, webRoot, minFree,
                fakeDelivery, emailProvider, realRecipients, seed, apiDocs, swagger,
                webhookSecret, billingWebhookSecret, smsProvider, smsUrl, smsKey, smsSenderId,
                whatsappProvider, whatsappUrl, whatsappToken, whatsappPhoneNumberId,
                pushProvider, pushUrl, pushToken, pushProjectId);
    }

    /** A valid prod config except the SMS gateway values under test. */
    private ProductionSafetyGuard smsGuard(String smsProvider, String smsUrl, String smsKey,
                                           String smsSenderId) {
        return guard("prod", "filesystem", temp.toString(), true, "", 0,
                false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET, "",
                smsProvider, smsUrl, smsKey, smsSenderId);
    }

    /** A valid prod config except the WhatsApp gateway values under test. */
    private ProductionSafetyGuard whatsappGuard(String provider, String url, String token,
                                                String phoneNumberId) {
        return guard("prod", "filesystem", temp.toString(), true, "", 0,
                false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET, "",
                "", "", "", "", provider, url, token, phoneNumberId);
    }

    /** A valid prod config except the push gateway values under test. */
    private ProductionSafetyGuard pushGuard(String provider, String url, String token,
                                            String projectId) {
        return guard("prod", "filesystem", temp.toString(), true, "", 0,
                false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET, "",
                "", "", "", "", "", "", "", "", provider, url, token, projectId);
    }

    private ProductionSafetyGuard safeProd(Path root) {
        return guard("prod", "filesystem", root.toString(), true, "", 0,
                false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET);
    }

    @Test
    void nonProdProfilesBypassEveryRule() {
        assertDoesNotThrow(() -> guard("dev", "local", "", false, "", 0,
                true, "fake", false, true, true, true, ""));
        assertDoesNotThrow(() -> guard("", "s3", "/tmp", false, "", Long.MAX_VALUE,
                true, "fake", false, true, true, true, "change-me-local-only"));
    }

    @Test
    void prodProviderAndPersistenceRules() {
        IllegalStateException provider = assertThrows(IllegalStateException.class,
                () -> guard("prod", "local", temp.toString(), true, "", 0,
                        false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(provider.getMessage().contains("STORAGE_PROVIDER"), provider.getMessage());

        IllegalStateException volume = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), false, "", 0,
                        false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(volume.getMessage().contains("persistent volume"), volume.getMessage());
    }

    @Test
    void prodStorageRootPlacementRules() throws Exception {
        Path base = temp;
        IllegalStateException missing = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", " ", true, "", 0,
                        false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(missing.getMessage().contains("storage root is missing"), missing.getMessage());

        IllegalStateException notDir = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", base.resolve("nope").toString(), true, "", 0,
                        false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(notDir.getMessage().contains("not a directory"), notDir.getMessage());

        Path staticRoot = Files.createDirectories(base.resolve("static"));
        IllegalStateException webSegment = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", staticRoot.toString(), true, "", 0,
                        false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(webSegment.getMessage().contains("web/static"), webSegment.getMessage());

        Path inner = Files.createDirectories(base.resolve("data"));
        IllegalStateException insideWeb = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", inner.toString(), true, base.toString(), 0,
                        false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(insideWeb.getMessage().contains("web root"), insideWeb.getMessage());

        IllegalStateException space = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", base.toString(), true, "", Long.MAX_VALUE,
                        false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(space.getMessage().contains("insufficient free space"), space.getMessage());
    }

    @Test
    void prodDeliverySeedAndDocsGates() {
        IllegalStateException fake = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                        true, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(fake.getMessage().contains("fake delivery"), fake.getMessage());

        IllegalStateException fakeEmail = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                        false, "fake", true, false, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(fakeEmail.getMessage().contains("fake email"), fakeEmail.getMessage());

        IllegalStateException recipients = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                        false, "smtp", false, false, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(recipients.getMessage().contains("real recipients"), recipients.getMessage());

        IllegalStateException seed = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                        false, "smtp", true, true, false, false, VALID_WEBHOOK_SECRET));
        assertTrue(seed.getMessage().contains("seed data"), seed.getMessage());

        IllegalStateException docs = assertThrows(IllegalStateException.class,
                () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                        false, "smtp", true, false, true, false, VALID_WEBHOOK_SECRET));
        assertTrue(docs.getMessage().contains("OpenAPI"), docs.getMessage());

        assertDoesNotThrow(() -> safeProd(temp));
    }

    // M0-03: prod must fail fast on blank/placeholder webhook secrets.
    @Test
    void prodWebhookSecretMustBePresentAndNotPlaceholder() {
        for (String placeholder : new String[] {
                "", " ", "change-me-local-only", "CHANGE_ME_STRONG_PASSWORD",
                "changeme", "my-SECRET-value", "test-whsec", "local-whsec",
                "dev-whsec", "example-whsec", "your-webhook-secret-placeholder"}) {
            IllegalStateException error = assertThrows(IllegalStateException.class,
                    () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                            false, "smtp", true, false, false, false, placeholder),
                    "placeholder accepted: <" + placeholder + ">");
            assertTrue(error.getMessage().contains("DELIVERY_WEBHOOK_SECRET"),
                    error.getMessage());
        }
        assertDoesNotThrow(() -> safeProd(temp));
    }

    // M3-08: the billing webhook secret is optional while manual invoicing
    // ships (no gateway provider); once set, the M0-03 placeholder rule applies.
    @Test
    void prodBillingWebhookSecretIsPlaceholderCheckedOnlyWhenSet() {
        assertDoesNotThrow(() -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET, ""));
        for (String placeholder : new String[] {
                "change-me", "my-SECRET-value", "test-whsec", "dev-whsec",
                "your-webhook-secret-placeholder"}) {
            IllegalStateException error = assertThrows(IllegalStateException.class,
                    () -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                            false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET,
                            placeholder),
                    "placeholder accepted: <" + placeholder + ">");
            assertTrue(error.getMessage().contains("BILLING_WEBHOOK_SECRET"), error.getMessage());
        }
        assertDoesNotThrow(() -> guard("prod", "filesystem", temp.toString(), true, "", 0,
                false, "smtp", true, false, false, false, VALID_WEBHOOK_SECRET,
                "Rq8Zn4vK2mT7xP1sL9wH3bC6dF0gJ5aY"));
    }

    // NO-2FA decision (2026-12-10): the guard takes no totp input at all;
    // a fully valid prod config passes with no totp flag anywhere.
    @Test
    void prodValidConfigNeedsNoTotpFlag() {
        assertDoesNotThrow(() -> safeProd(temp));
    }

    // M5-05: SMS gateway values follow the M0-03 rule only when the HTTP
    // provider is actually selected (SMS is optional until Q88 is answered).
    @Test
    void prodSmsGatewayValuesArePlaceholderCheckedWhenHttpIsSelected() {
        assertDoesNotThrow(() -> smsGuard("", "", "", ""),
                "no SMS provider selected: nothing to validate");
        assertDoesNotThrow(() -> smsGuard("logging", "http://localhost:9/x", "k", "s"),
                "the logging provider is not registered in prod anyway");
        for (String placeholder : new String[]{
                "", " ", "change-me", "https://example.com/sms", "http://localhost/sms"}) {
            IllegalStateException url = assertThrows(IllegalStateException.class,
                    () -> smsGuard("http", placeholder, "Rq8Zn4vK2mT7xP1sL9wH3bC6dF0gJ5aY",
                            "TRUERPT"),
                    "placeholder URL accepted: <" + placeholder + ">");
            assertTrue(url.getMessage().contains("SMS_PROVIDER_URL"), url.getMessage());
        }
        IllegalStateException key = assertThrows(IllegalStateException.class,
                () -> smsGuard("http", "https://gw.smscarrier.ae/send", "test-key", "TRUERPT"));
        assertTrue(key.getMessage().contains("SMS_PROVIDER_KEY"), key.getMessage());
        IllegalStateException sender = assertThrows(IllegalStateException.class,
                () -> smsGuard("http", "https://gw.smscarrier.ae/send",
                        "Rq8Zn4vK2mT7xP1sL9wH3bC6dF0gJ5aY", " "));
        assertTrue(sender.getMessage().contains("SMS_SENDER_ID"), sender.getMessage());
        assertDoesNotThrow(() -> smsGuard("http", "https://gw.smscarrier.ae/send",
                "Rq8Zn4vK2mT7xP1sL9wH3bC6dF0gJ5aY", "TRUERPT"));
    }

    // M5-06: WhatsApp gateway values follow the M0-03 rule only when the HTTP
    // provider is actually selected (the Business account is approved externally).
    @Test
    void prodWhatsAppGatewayValuesArePlaceholderCheckedWhenHttpIsSelected() {
        assertDoesNotThrow(() -> whatsappGuard("", "", "", ""),
                "no WhatsApp provider selected: nothing to validate");
        assertDoesNotThrow(() -> whatsappGuard("logging", "http://localhost:9/x", "k", "1"),
                "the logging provider is not registered in prod anyway");
        for (String placeholder : new String[]{
                "", " ", "change-me", "https://example.com/whatsapp", "http://localhost/wa"}) {
            IllegalStateException url = assertThrows(IllegalStateException.class,
                    () -> whatsappGuard("http", placeholder,
                            "Rq8Zn4vK2mT7xP1sL9wH3bC6dF0gJ5aY", "1234567890"),
                    "placeholder URL accepted: <" + placeholder + ">");
            assertTrue(url.getMessage().contains("WHATSAPP_PROVIDER_URL"), url.getMessage());
        }
        IllegalStateException token = assertThrows(IllegalStateException.class,
                () -> whatsappGuard("http", "https://graph.facebook.com/v20.0",
                        "test-token", "1234567890"));
        assertTrue(token.getMessage().contains("WHATSAPP_ACCESS_TOKEN"), token.getMessage());
        IllegalStateException phone = assertThrows(IllegalStateException.class,
                () -> whatsappGuard("http", "https://graph.facebook.com/v20.0",
                        "Rq8Zn4vK2mT7xP1sL9wH3bC6dF0gJ5aY", " "));
        assertTrue(phone.getMessage().contains("WHATSAPP_PHONE_NUMBER_ID"), phone.getMessage());
        assertDoesNotThrow(() -> whatsappGuard("http", "https://graph.facebook.com/v20.0",
                "Rq8Zn4vK2mT7xP1sL9wH3bC6dF0gJ5aY", "1234567890"));
    }

    // M5-07: push gateway values follow the M0-03 rule only when the HTTP
    // provider is actually selected (FCM/APNs credentials are external items).
    @Test
    void prodPushGatewayValuesArePlaceholderCheckedWhenHttpIsSelected() {
        assertDoesNotThrow(() -> pushGuard("", "", "", ""),
                "no push provider selected: nothing to validate");
        assertDoesNotThrow(() -> pushGuard("logging", "http://localhost:9/x", "k", "p"),
                "the logging provider is not registered in prod anyway");
        for (String placeholder : new String[]{
                "", " ", "change-me", "https://example.com/push", "http://localhost/push"}) {
            IllegalStateException url = assertThrows(IllegalStateException.class,
                    () -> pushGuard("http", placeholder,
                            "Rq8Zn4vK2mT7xP1sL9wH3bC6dF0gJ5aY", "truereport-test"),
                    "placeholder URL accepted: <" + placeholder + ">");
            assertTrue(url.getMessage().contains("PUSH_PROVIDER_URL"), url.getMessage());
        }
        IllegalStateException token = assertThrows(IllegalStateException.class,
                () -> pushGuard("http", "https://fcm.googleapis.com", "test-token",
                        "truereport-test"));
        assertTrue(token.getMessage().contains("PUSH_ACCESS_TOKEN"), token.getMessage());
        IllegalStateException project = assertThrows(IllegalStateException.class,
                () -> pushGuard("http", "https://fcm.googleapis.com",
                        "Rq8Zn4vK2mT7xP1sL9wH3bC6dF0gJ5aY", "change-me"));
        assertTrue(project.getMessage().contains("PUSH_PROJECT_ID"), project.getMessage());
        assertDoesNotThrow(() -> pushGuard("http", "https://fcm.googleapis.com",
                "Rq8Zn4vK2mT7xP1sL9wH3bC6dF0gJ5aY", "truereport-prod"));
    }
}
