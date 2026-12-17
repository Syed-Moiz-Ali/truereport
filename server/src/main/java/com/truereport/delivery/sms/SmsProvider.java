package com.truereport.delivery.sms;

/**
 * M5-05: low-level SMS transport (M5-enterprise §E/§M).
 *
 * <p>One implementation talks to the configured vendor HTTP gateway
 * ({@link HttpSmsProvider}); the other is the dev no-op that only logs
 * ({@link LoggingSmsProvider}). The vendor itself is the founder's Q88 choice:
 * this seam is vendor-agnostic and configured by env names only
 * ({@code SMS_PROVIDER_URL}, {@code SMS_PROVIDER_KEY}, {@code SMS_SENDER_ID}).
 *
 * <p>{@code templateKey} travels to the vendor as message metadata (which
 * approved template produced the text); {@code to} must already be E.164.
 */
public interface SmsProvider {

    String name();

    SmsResult send(String to, String message, String templateKey);

    record SmsResult(boolean accepted, String providerMessageId, String errorCode,
                     String errorMessage) {

        public static SmsResult accepted(String providerMessageId) {
            return new SmsResult(true, providerMessageId, null, null);
        }

        public static SmsResult failed(String errorCode, String errorMessage) {
            return new SmsResult(false, null, errorCode, errorMessage);
        }
    }
}
