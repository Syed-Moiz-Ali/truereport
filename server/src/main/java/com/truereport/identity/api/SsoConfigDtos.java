package com.truereport.identity.api;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.UUID;

/**
 * M5-01 platform SSO configuration JSON shapes (M5-enterprise §D/§F/§J).
 *
 * <p>The client secret is write-only: the request may carry it, the response
 * never does - only a fixed mask when one is stored. Reads are open to every
 * platform sub-role (the mask makes them safe); writes are platform OWNER
 * only, enforced by the SecurityConfig matcher and re-checked in the service.
 */
public final class SsoConfigDtos {

    /** Fixed placeholder; never derived from the stored secret. */
    public static final String MASKED_SECRET = "********";

    private SsoConfigDtos() {
    }

    public record SsoConfigDto(UUID organisationId,
                               String providerType,
                               String issuerUrl,
                               String clientId,
                               String clientSecretMasked,
                               String scopes,
                               boolean enabled,
                               boolean jitProvisioning,
                               String disabledAt,
                               String createdAt,
                               String updatedAt) {
    }

    /**
     * PUT body (upsert). {@code clientSecret} blank/absent keeps the stored
     * secret; {@code scopes} blank resets to the service default;
     * {@code enabled} is the full desired state (a config cannot be enabled
     * without a stored secret).
     */
    public record UpsertSsoConfigRequest(
            @NotBlank @Size(max = 255) String issuerUrl,
            @NotBlank @Size(max = 190) String clientId,
            @Size(max = 400) String clientSecret,
            @Size(max = 255) String scopes,
            boolean enabled) {
    }
}
