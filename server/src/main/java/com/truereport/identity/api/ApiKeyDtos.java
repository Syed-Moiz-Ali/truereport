package com.truereport.identity.api;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;

import java.util.List;
import java.util.UUID;

/**
 * M5-02 organisation API key JSON shapes (M5-enterprise §D/§F/§J).
 *
 * <p>The raw secret appears exactly once, in {@link CreatedApiKeyDto#secret()}
 * on creation. Every read shape carries only the display prefix
 * ({@code tr_xxxxxxxxx}) - never the secret, never the hash.
 */
public final class ApiKeyDtos {

    private ApiKeyDtos() {
    }

    /**
     * POST body. {@code scopes} come from the v1 catalogue ({@code jobs:read},
     * {@code jobs:create}, {@code reports:read}); {@code workshopId} binds the
     * key to one branch (required for write scopes, Q89); {@code expiresAt} is
     * an ISO-8601 instant (null = no expiry).
     */
    public record CreateApiKeyRequest(
            @NotBlank @Size(max = 120) String name,
            @NotEmpty List<String> scopes,
            UUID workshopId,
            String expiresAt) {
    }

    /** List/read shape: metadata only, masked to the prefix. */
    public record ApiKeyDto(UUID id,
                            String name,
                            String prefix,
                            List<String> scopes,
                            UUID workshopId,
                            String expiresAt,
                            String revokedAt,
                            String lastUsedAt,
                            String createdAt) {
    }

    /** Creation response: the metadata plus the raw key, shown once. */
    public record CreatedApiKeyDto(ApiKeyDto apiKey, String secret) {
    }
}
