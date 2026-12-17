package com.truereport.delivery.whatsapp;

import java.util.List;

/**
 * M5-06: low-level WhatsApp transport (M5-enterprise §E/§M).
 *
 * <p>One implementation talks to the configured WhatsApp Cloud API style
 * gateway ({@link HttpWhatsAppProvider}); the other is the dev no-op that only
 * logs ({@link LoggingWhatsAppProvider}). The vendor account and the approved
 * templates are external (WhatsApp Business verification), so this seam is
 * configured by env names only ({@code WHATSAPP_PROVIDER_URL},
 * {@code WHATSAPP_ACCESS_TOKEN}, {@code WHATSAPP_PHONE_NUMBER_ID}).
 *
 * <p>WhatsApp only delivers approved <em>template</em> messages, never free
 * text: {@code templateKey} is the logical template (mapped to the approved
 * template name by configuration) and {@code params} are its positional body
 * parameters. {@code to} must already be E.164.
 */
public interface WhatsAppProvider {

    String name();

    WhatsAppResult send(String to, String templateKey, List<String> params);

    record WhatsAppResult(boolean accepted, String providerMessageId, String errorCode,
                          String errorMessage) {

        public static WhatsAppResult accepted(String providerMessageId) {
            return new WhatsAppResult(true, providerMessageId, null, null);
        }

        public static WhatsAppResult failed(String errorCode, String errorMessage) {
            return new WhatsAppResult(false, null, errorCode, errorMessage);
        }
    }
}
