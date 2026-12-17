package com.truereport.push;

import com.truereport.push.api.DeviceTokenDtos.DeviceTokenDto;
import com.truereport.push.api.DeviceTokenDtos.RegisterDeviceTokenRequest;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.SecretCipher;
import com.truereport.shared.time.InstantTimes;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.LocalDateTime;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

/**
 * M5-07: device-token registration lifecycle (M5-enterprise §D/§F/§G.7).
 *
 * <p>The raw token is never stored: the row keeps only its SecretCipher
 * ciphertext and SHA-256 hash. Registration is an idempotent upsert on
 * (user, platform, token) - a re-login refreshes last_seen instead of
 * duplicating (§G.7) - and also deactivates the same token under OTHER users,
 * because a token identifies one app install: the latest account wins and a
 * handed-over device never receives the previous user's pushes (tokens are
 * user-scoped, never tenant-scoped).
 *
 * <p>Unregistration is a soft deactivation (the row stays auditable) and is
 * idempotent; another user's row id is a neutral 404.
 */
@Service
public class DeviceTokenService {

    /** §D platform CHECK values. */
    public static final Set<String> PLATFORMS = Set.of("ANDROID", "IOS", "WEB");

    private final DeviceTokenRepository tokens;
    private final SecretCipher cipher;
    private final Clock clock;

    public DeviceTokenService(DeviceTokenRepository tokens, SecretCipher cipher, Clock clock) {
        this.tokens = tokens;
        this.cipher = cipher;
        this.clock = clock;
    }

    @Transactional
    public DeviceTokenDto register(CurrentUser caller, RegisterDeviceTokenRequest request) {
        UUID userId = requireTechnician(caller);
        String platform = requirePlatform(request == null ? null : request.platform());
        String raw = requireToken(request == null ? null : request.token());
        byte[] hash = sha256(raw);
        LocalDateTime now = LocalDateTime.now(clock);
        byte[] encrypted = cipher.encrypt(raw);
        UUID organisationId = caller.organisationId();

        // A token belongs to one app install: any other account holding it is
        // stale the moment this user registers it.
        for (DeviceToken other : tokens.findByTokenHashAndActiveTrue(hash)) {
            if (!other.getUserId().equals(userId)) {
                other.deactivate(now);
                tokens.save(other);
            }
        }

        DeviceToken row = tokens.findByUserIdAndPlatformAndTokenHash(userId, platform, hash)
                .map(existing -> {
                    existing.refresh(organisationId, encrypted, now);
                    return existing;
                })
                .orElseGet(() -> new DeviceToken(userId, organisationId,
                        DeviceToken.APP_CLIENT_TECHNICIAN, platform, encrypted, hash, now));
        return toDto(tokens.save(row));
    }

    @Transactional
    public void unregister(CurrentUser caller, UUID id) {
        UUID userId = requireTechnician(caller);
        DeviceToken row = tokens.findByIdAndUserId(id, userId).orElseThrow(ApiException::notFound);
        if (row.isActive()) {
            row.deactivate(LocalDateTime.now(clock));
            tokens.save(row);
        }
    }

    // -------------------------------------------------------------- helpers

    private static UUID requireTechnician(CurrentUser caller) {
        if (caller == null || caller.userId() == null || !caller.isTechnician()) {
            throw ApiException.forbidden();
        }
        return caller.userId();
    }

    private static String requirePlatform(String raw) {
        String value = raw == null ? "" : raw.trim().toUpperCase(Locale.ROOT);
        if (!PLATFORMS.contains(value)) {
            throw validation("DEVICE_PLATFORM_INVALID", "error.device.platformInvalid",
                    new FieldIssue("platform", "DEVICE_PLATFORM_INVALID",
                            "error.device.platformInvalid", null, null));
        }
        return value;
    }

    private static String requireToken(String raw) {
        String value = raw == null ? "" : raw.trim();
        if (value.length() < 8 || value.length() > 512) {
            throw validation("DEVICE_TOKEN_INVALID", "error.device.tokenInvalid",
                    new FieldIssue("token", "DEVICE_TOKEN_INVALID",
                            "error.device.tokenInvalid", null, null));
        }
        return value;
    }

    static byte[] sha256(String value) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8));
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }

    private static DeviceTokenDto toDto(DeviceToken token) {
        return new DeviceTokenDto(token.getId(), token.getPlatform(), token.getAppClient(),
                token.isActive(), InstantTimes.formatUtc(token.getLastSeenAt()),
                InstantTimes.formatUtc(token.getCreatedAt()));
    }

    private static ApiException validation(String code, String messageKey, FieldIssue issue) {
        return ApiException.validation(code, "Device token request is invalid", java.util.List.of(issue));
    }
}
