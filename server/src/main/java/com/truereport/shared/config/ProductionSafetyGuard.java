package com.truereport.shared.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Locale;

/**
 * Fails production startup when an unsafe development/storage setting is used.
 * Owner decision: self-hosted filesystem storage, no cloud object storage.
 * Also M0-03: fails fast when DELIVERY_WEBHOOK_SECRET is blank or a
 * placeholder. (No TOTP requirement — NO-2FA decision 2026-12-10.)
 */
@Component
public class ProductionSafetyGuard {

    public ProductionSafetyGuard(
            @Value("${spring.profiles.active:}") String activeProfiles,
            @Value("${truereport.storage.provider:local}") String storageProvider,
            @Value("${truereport.storage.root:}") String storageRoot,
            @Value("${truereport.storage.filesystem.persistent-volume:false}")
            boolean persistentVolume,
            @Value("${truereport.storage.filesystem.web-root:}") String webRoot,
            @Value("${truereport.storage.filesystem.min-free-bytes:1073741824}")
            long minFreeBytes,
            @Value("${truereport.delivery.fake-enabled:true}") boolean fakeDelivery,
            @Value("${truereport.delivery.email-provider:smtp}") String emailProvider,
            @Value("${truereport.delivery.real-recipients-enabled:false}")
            boolean realRecipientsEnabled,
            @Value("${truereport.dev.seed-enabled:false}") boolean seedEnabled,
            @Value("${springdoc.api-docs.enabled:true}") boolean apiDocsEnabled,
            @Value("${springdoc.swagger-ui.enabled:true}") boolean swaggerEnabled,
            @Value("${truereport.delivery.webhook-secret:}") String webhookSecret,
            @Value("${truereport.billing.webhook-secret:}") String billingWebhookSecret,
            @Value("${truereport.sms.provider:}") String smsProvider,
            @Value("${truereport.sms.url:}") String smsUrl,
            @Value("${truereport.sms.api-key:}") String smsApiKey,
            @Value("${truereport.sms.sender-id:}") String smsSenderId,
            @Value("${truereport.whatsapp.provider:}") String whatsappProvider,
            @Value("${truereport.whatsapp.url:}") String whatsappUrl,
            @Value("${truereport.whatsapp.access-token:}") String whatsappAccessToken,
            @Value("${truereport.whatsapp.phone-number-id:}") String whatsappPhoneNumberId,
            @Value("${truereport.push.provider:}") String pushProvider,
            @Value("${truereport.push.url:}") String pushUrl,
            @Value("${truereport.push.access-token:}") String pushAccessToken,
            @Value("${truereport.push.project-id:}") String pushProjectId) {
        if (!activeProfiles.contains("prod")) {
            return;
        }
        // Secret checks first: a placeholder webhook secret must fail the boot
        // with this message regardless of storage/DB state (M0-03).
        require(!isPlaceholderSecret(webhookSecret),
                "DELIVERY_WEBHOOK_SECRET must be set to a real, non-placeholder value in production");
        // M3-08: manual invoicing ships without a payment gateway, so a blank
        // billing webhook secret stays allowed until a gateway provider is
        // configured (M5-08); a value that IS set must be real (same M0-03 rule).
        if (!billingWebhookSecret.isBlank()) {
            require(!isPlaceholderSecret(billingWebhookSecret),
                    "BILLING_WEBHOOK_SECRET must be a real, non-placeholder value when set in production");
        }
        // M5-05: SMS is optional until a vendor is selected (Q88). Once the
        // HTTP gateway is the configured transport, every gateway value is
        // checked with the same M0-03 rule (the sender id is not secret but a
        // placeholder there would address the wrong sender).
        if ("http".equalsIgnoreCase(smsProvider == null ? "" : smsProvider.trim())) {
            require(!isPlaceholderSecret(smsUrl),
                    "SMS_PROVIDER_URL must be set to a real, non-placeholder value in production");
            require(!isPlaceholderSecret(smsApiKey),
                    "SMS_PROVIDER_KEY must be set to a real, non-placeholder value in production");
            require(smsSenderId != null && !smsSenderId.isBlank()
                            && !isPlaceholderSecret(smsSenderId),
                    "SMS_SENDER_ID must be set to a real, non-placeholder value in production");
        }
        // M5-06: WhatsApp is optional until the Business account and templates
        // are approved. Once the HTTP gateway is the configured transport,
        // every gateway value follows the same M0-03 rule (the phone number id
        // is not secret but a placeholder would address the wrong sender).
        if ("http".equalsIgnoreCase(
                whatsappProvider == null ? "" : whatsappProvider.trim())) {
            require(!isPlaceholderSecret(whatsappUrl),
                    "WHATSAPP_PROVIDER_URL must be set to a real, non-placeholder value in production");
            require(!isPlaceholderSecret(whatsappAccessToken),
                    "WHATSAPP_ACCESS_TOKEN must be set to a real, non-placeholder value in production");
            require(!isPlaceholderSecret(whatsappPhoneNumberId),
                    "WHATSAPP_PHONE_NUMBER_ID must be set to a real, non-placeholder value in production");
        }
        // M5-07: push is optional until FCM/APNs credentials exist. Once the
        // HTTP gateway is the configured transport, its URL and bearer token
        // follow the same M0-03 rule; the project id is not secret but a
        // placeholder would address the wrong Firebase project.
        if ("http".equalsIgnoreCase(
                pushProvider == null ? "" : pushProvider.trim())) {
            require(!isPlaceholderSecret(pushUrl),
                    "PUSH_PROVIDER_URL must be set to a real, non-placeholder value in production");
            require(!isPlaceholderSecret(pushAccessToken),
                    "PUSH_ACCESS_TOKEN must be set to a real, non-placeholder value in production");
            require(pushProjectId == null || pushProjectId.isBlank()
                            || !isPlaceholderSecret(pushProjectId),
                    "PUSH_PROJECT_ID must be a real value when set in production");
        }
        require(storageProvider.equalsIgnoreCase("filesystem"),
                "Production requires STORAGE_PROVIDER=filesystem; local and cloud modes are disabled");
        require(persistentVolume,
                "Production filesystem storage must be on a configured persistent volume");
        Path root = safePath(storageRoot);
        require(root != null, "Production storage root is missing");
        require(Files.isDirectory(root), "Production storage root is not a directory");
        require(Files.isReadable(root) && Files.isWritable(root),
                "Production storage root is not readable/writable");
        String normalized = root.toString().replace('\\', '/').toLowerCase(Locale.ROOT);
        require(!normalized.startsWith("/tmp/") && !normalized.equals("/tmp")
                        && !normalized.startsWith("/run/"),
                "Production storage root cannot be on an ephemeral tmpfs layer");
        require(!containsWebSegment(normalized),
                "Production storage root cannot be inside a web/static root");
        if (webRoot != null && !webRoot.isBlank()) {
            Path web = safePath(webRoot);
            require(web == null || !root.startsWith(web),
                    "Production storage root cannot be inside the configured web root");
        }
        require(freeBytes(root) >= Math.max(0, minFreeBytes),
                "Production storage root has insufficient free space");
        require(!fakeDelivery, "Production must not use fake delivery providers");
        require(!emailProvider.equalsIgnoreCase("fake"),
                "Production must not use the fake email provider");
        require(realRecipientsEnabled,
                "Production must explicitly enable real recipients after D8 approval");
        require(!seedEnabled, "Production must not enable development seed data");
        require(!apiDocsEnabled && !swaggerEnabled,
                "Production must disable OpenAPI/Swagger exposure");
    }

    // Placeholder markers for secret values (M0-03). Matching is substring-based
    // on the normalised value (trimmed, lower-cased, '_' -> '-') because every
    // documented placeholder is compound (CHANGE_ME_*, change-me-strong-password,
    // the previous well-known local default): an equality-only rule would miss
    // them all. Substring matching is deliberately fail-closed — a false
    // positive only forces generating a new random secret, while a miss would
    // silently boot production with a known placeholder. Real secrets are
    // random strings, so marker collisions are negligible.
    private static final java.util.List<String> PLACEHOLDER_MARKERS = java.util.List.of(
            "change-me", "changeme", "secret", "test", "local", "dev", "example",
            "placeholder", "your-");

    private boolean isPlaceholderSecret(String value) {
        if (value == null || value.isBlank()) {
            return true;
        }
        String normalized = value.trim().toLowerCase(Locale.ROOT).replace('_', '-');
        return PLACEHOLDER_MARKERS.stream().anyMatch(normalized::contains);
    }

    private boolean containsWebSegment(String path) {
        return path.contains("/static/") || path.contains("/public/")
                || path.contains("/resources/") || path.contains("/www/")
                || path.contains("/html/") || path.contains("/webapps/")
                || path.endsWith("/static") || path.endsWith("/public")
                || path.endsWith("/www") || path.endsWith("/html");
    }

    private Path safePath(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return Path.of(value).toAbsolutePath().normalize();
        } catch (RuntimeException exception) {
            return null;
        }
    }

    private long freeBytes(Path root) {
        try {
            return Files.getFileStore(root).getUsableSpace();
        } catch (IOException exception) {
            return 0;
        }
    }

    private void require(boolean condition, String message) {
        if (!condition) {
            throw new IllegalStateException("Unsafe production configuration: " + message);
        }
    }
}
