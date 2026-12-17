package com.truereport.push;

import java.util.Map;

/**
 * M5-07: low-level push transport (M5-enterprise §C.4/§E).
 *
 * <p>One implementation talks to the configured FCM/APNs style HTTP gateway
 * ({@link HttpPushProvider}); the other is the dev no-op that only logs
 * ({@link LoggingPushProvider}). The vendor credentials are the founder's
 * external item (FCM project / APNs key), so this seam is vendor-agnostic and
 * configured by env names only ({@code PUSH_PROVIDER_URL},
 * {@code PUSH_ACCESS_TOKEN}, {@code PUSH_PROJECT_ID}).
 *
 * <p>A result is either accepted (with a provider message id), a plain
 * failure, or an INVALID TOKEN failure: the provider said the token is no
 * longer registered (FCM 404/410), so the caller deactivates the row. A
 * failure is never reported as success.
 */
public interface PushProvider {

    String name();

    PushResult send(PushMessage message);

    /**
     * One push payload. {@code data} is a flat string map for the client's
     * deep link (notification type, job id, reference) - the OS banner shows
     * {@code title}/{@code body}.
     */
    record PushMessage(String token, String platform, String title, String body,
                       Map<String, String> data) {
    }

    record PushResult(boolean accepted, String providerMessageId, String errorCode,
                      String errorMessage, boolean invalidToken) {

        public static PushResult accepted(String providerMessageId) {
            return new PushResult(true, providerMessageId, null, null, false);
        }

        public static PushResult failed(String errorCode, String errorMessage) {
            return new PushResult(false, null, errorCode, errorMessage, false);
        }

        /** The token is dead (unregistered): the caller must deactivate it. */
        public static PushResult invalidToken(String errorCode, String errorMessage) {
            return new PushResult(false, null, errorCode, errorMessage, true);
        }
    }
}
