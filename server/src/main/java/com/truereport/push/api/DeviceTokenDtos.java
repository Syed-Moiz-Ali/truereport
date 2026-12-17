package com.truereport.push.api;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.UUID;

/**
 * M5-07 push device-token JSON shapes (M5-enterprise §D/§F).
 *
 * <p>The raw provider token travels IN only: every response carries metadata
 * (row id, platform, client, liveness) and never the token or its hash.
 */
public final class DeviceTokenDtos {

    private DeviceTokenDtos() {
    }

    /**
     * POST body. {@code platform} is ANDROID | IOS | WEB (case-insensitive);
     * {@code token} is the FCM/APNs registration token. There is deliberately
     * no app-client field: the endpoint is the technician app's, so the server
     * records it.
     */
    public record RegisterDeviceTokenRequest(
            @NotBlank @Size(min = 8, max = 512) String token,
            @NotBlank @Size(max = 16) String platform) {
    }

    /** Registration shape: metadata only, never the token. */
    public record DeviceTokenDto(UUID id,
                                 String platform,
                                 String appClient,
                                 boolean active,
                                 String lastSeenAt,
                                 String createdAt) {
    }
}
