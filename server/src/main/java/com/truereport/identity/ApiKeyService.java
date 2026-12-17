package com.truereport.identity;

import com.truereport.identity.api.ApiKeyDtos.ApiKeyDto;
import com.truereport.identity.api.ApiKeyDtos.CreateApiKeyRequest;
import com.truereport.identity.api.ApiKeyDtos.CreatedApiKeyDto;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.OrgPermission;
import com.truereport.shared.time.InstantTimes;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.WorkshopRepository;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.format.DateTimeParseException;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/**
 * M5-02: API key lifecycle and validation (M5-enterprise §C.2/§E/§G.3-4/§J).
 *
 * <p>Secrets: the raw key is generated from {@link SecureRandom}, returned
 * once by {@link #create} and only ever persisted as its SHA-256 hash - the
 * refresh-token pattern. {@code key_prefix} (first 12 chars) is the only
 * displayable part; the hash and the raw key never appear in a DTO, an audit
 * payload or a log line.
 *
 * <p>Validation is a per-request database check (no cache: revocation is
 * immediate, §G.3) that also requires the owning organisation - and the bound
 * branch, when there is one - to be ACTIVE. Last-used writes are throttled to
 * one write per key per minute (§C.2).
 */
@Service
public class ApiKeyService {

    public static final String SCOPE_JOBS_READ = "jobs:read";
    public static final String SCOPE_JOBS_CREATE = "jobs:create";
    public static final String SCOPE_REPORTS_READ = "reports:read";

    /** v1 scope catalogue (§D csv example; kept as a LinkedHashSet for order). */
    public static final Set<String> SCOPES = new LinkedHashSet<>(
            List.of(SCOPE_JOBS_READ, SCOPE_JOBS_CREATE, SCOPE_REPORTS_READ));

    /** Scopes that can mutate data; Q89: these need a branch-bound key. */
    public static final Set<String> WRITE_SCOPES = Set.of(SCOPE_JOBS_CREATE);

    public static final String KEY_PREFIX = "tr_";
    private static final int SECRET_BYTES = 32;
    private static final int DISPLAY_PREFIX_LENGTH = 12;
    /** §C.2: last_used_at + ip_hash written at most once per minute per key. */
    static final Duration USAGE_WRITE_INTERVAL = Duration.ofMinutes(1);
    private static final int MAX_TRACKED_USAGE_KEYS = 10_000;

    private final ApiKeyRepository keys;
    private final OrganisationRepository organisations;
    private final WorkshopRepository workshops;
    private final FieldAuditService audit;
    private final Clock clock;
    private final SecureRandom random = new SecureRandom();
    private final Map<UUID, Instant> lastUsageWrite = new ConcurrentHashMap<>();

    public ApiKeyService(ApiKeyRepository keys, OrganisationRepository organisations,
                         WorkshopRepository workshops, FieldAuditService audit, Clock clock) {
        this.keys = keys;
        this.organisations = organisations;
        this.workshops = workshops;
        this.audit = audit;
        this.clock = clock;
    }

    // ------------------------------------------------------------- lifecycle

    @Transactional
    public CreatedApiKeyDto create(CurrentUser caller, CreateApiKeyRequest request,
                                   HttpServletRequest http) {
        caller.requireOrgPermission(OrgPermission.API_KEYS_MANAGE);
        UUID organisationId = caller.requireOrg();
        String name = requireName(request.name());
        List<String> scopes = requireScopes(request.scopes());
        UUID workshopId = request.workshopId();
        if (workshopId != null) {
            workshops.findById(workshopId)
                    .filter(workshop -> organisationId.equals(workshop.getOrganisationId()))
                    .orElseThrow(() -> validation("API_KEY_WORKSHOP_INVALID",
                            "error.apiKey.workshopInvalid",
                            new FieldIssue("workshopId", "API_KEY_WORKSHOP_INVALID",
                                    "error.apiKey.workshopInvalid", null, null)));
        }
        if (workshopId == null && scopes.stream().anyMatch(WRITE_SCOPES::contains)) {
            // Q89 (architect, spec default stands): org-wide keys are read-only.
            throw validation("API_KEY_BRANCH_REQUIRED", "error.apiKey.branchRequired",
                    new FieldIssue("workshopId", "API_KEY_BRANCH_REQUIRED",
                            "error.apiKey.branchRequired", null, null));
        }
        LocalDateTime expiresAt = requireExpiry(request.expiresAt());

        String raw = generateRawKey(random);
        ApiKey key = keys.save(new ApiKey(organisationId, workshopId, name,
                raw.substring(0, DISPLAY_PREFIX_LENGTH), hash(raw), String.join(",", scopes),
                expiresAt, caller.userId()));
        audit.record(caller, "API_KEY_CREATED", "API_KEY", key.getId().toString(),
                null, auditView(key), null, http, organisationId, null);
        return new CreatedApiKeyDto(toDto(key), raw);
    }

    @Transactional(readOnly = true)
    public List<ApiKeyDto> list(CurrentUser caller) {
        caller.requireOrgPermission(OrgPermission.API_KEYS_MANAGE);
        return keys.findByOrganisationIdOrderByCreatedAtDesc(caller.requireOrg()).stream()
                .map(ApiKeyService::toDto)
                .toList();
    }

    /**
     * Revokes a key (immediate: authentication re-reads the row per request).
     * Idempotent - an already-revoked key is returned unchanged with no second
     * audit row.
     */
    @Transactional
    public ApiKeyDto revoke(CurrentUser caller, UUID id, HttpServletRequest http) {
        caller.requireOrgPermission(OrgPermission.API_KEYS_MANAGE);
        UUID organisationId = caller.requireOrg();
        ApiKey key = keys.findByIdAndOrganisationId(id, organisationId)
                .orElseThrow(ApiException::notFound);
        if (key.getRevokedAt() != null) {
            return toDto(key);
        }
        Map<String, Object> before = auditView(key);
        key.revoke(LocalDateTime.now(clock));
        key = keys.save(key);
        audit.record(caller, "API_KEY_REVOKED", "API_KEY", key.getId().toString(),
                before, auditView(key), null, http, organisationId, null);
        return toDto(key);
    }

    // ------------------------------------------------------------ validation

    /**
     * Resolves a raw key presented on a request. Empty when the key is
     * unknown, revoked, expired, or its organisation/branch is not ACTIVE.
     * Constant work for every key (full SHA-256 lookup, no prefix shortcut),
     * so timing does not reveal whether a prefix exists.
     */
    @Transactional(readOnly = true)
    public Optional<ApiKeyPrincipal> validate(String raw) {
        if (raw == null || raw.isBlank() || raw.length() > 200) {
            return Optional.empty();
        }
        LocalDateTime now = LocalDateTime.now(clock);
        return keys.findByKeyHash(hash(raw))
                .filter(key -> key.isActive(now))
                .filter(key -> organisations.findById(key.getOrganisationId())
                        .map(organisation -> "ACTIVE".equals(organisation.getStatus()))
                        .orElse(false))
                .filter(key -> key.getWorkshopId() == null
                        || workshops.findById(key.getWorkshopId())
                        .map(workshop -> "ACTIVE".equals(workshop.getStatus()))
                        .orElse(false))
                .map(key -> new ApiKeyPrincipal(key.getId(), key.getOrganisationId(),
                        key.getWorkshopId(), key.getKeyPrefix(), key.getName(),
                        new LinkedHashSet<>(key.scopeList())));
    }

    /**
     * Best-effort last-used stamp, throttled to one write per key per minute
     * (§C.2). Raw IPs are never stored - only their SHA-256.
     */
    @Transactional
    public void touchUsage(UUID keyId, String clientIp) {
        Instant now = clock.instant();
        Instant previous = lastUsageWrite.get(keyId);
        if (previous != null && previous.plus(USAGE_WRITE_INTERVAL).isAfter(now)) {
            return;
        }
        lastUsageWrite.put(keyId, now);
        if (lastUsageWrite.size() > MAX_TRACKED_USAGE_KEYS) {
            Instant cutoff = now.minus(USAGE_WRITE_INTERVAL);
            lastUsageWrite.entrySet().removeIf(entry -> entry.getValue().isBefore(cutoff));
        }
        keys.findById(keyId).ifPresent(key -> {
            key.markUsed(LocalDateTime.now(clock), sha256(clientIp));
            keys.save(key);
        });
    }

    // ---------------------------------------------------------------- crypto

    static String generateRawKey(SecureRandom random) {
        byte[] secret = new byte[SECRET_BYTES];
        random.nextBytes(secret);
        return KEY_PREFIX + Base64.getUrlEncoder().withoutPadding().encodeToString(secret);
    }

    /** SHA-256 of the raw key - the only form that ever reaches the database. */
    public static byte[] hash(String raw) {
        return sha256(raw);
    }

    static byte[] sha256(String value) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(String.valueOf(value).getBytes(StandardCharsets.UTF_8));
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }

    // -------------------------------------------------------------- mapping

    static List<String> parseScopes(String csv) {
        if (csv == null || csv.isBlank()) {
            return List.of();
        }
        return java.util.Arrays.stream(csv.split(","))
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .toList();
    }

    private static ApiKeyDto toDto(ApiKey key) {
        return new ApiKeyDto(key.getId(), key.getName(), key.getKeyPrefix(), key.scopeList(),
                key.getWorkshopId(), InstantTimes.formatUtc(key.getExpiresAt()),
                InstantTimes.formatUtc(key.getRevokedAt()),
                InstantTimes.formatUtc(key.getLastUsedAt()),
                InstantTimes.formatUtc(key.getCreatedAt()));
    }

    /** Audit payload: metadata only - never the raw key or the hash. */
    private static Map<String, Object> auditView(ApiKey key) {
        Map<String, Object> view = new LinkedHashMap<>();
        view.put("prefix", key.getKeyPrefix());
        view.put("name", key.getName());
        view.put("scopes", key.scopeList());
        view.put("workshopId", key.getWorkshopId() == null ? null : key.getWorkshopId().toString());
        view.put("expiresAt", InstantTimes.formatUtc(key.getExpiresAt()));
        view.put("revokedAt", InstantTimes.formatUtc(key.getRevokedAt()));
        return view;
    }

    // ----------------------------------------------------------- validation

    private static String requireName(String raw) {
        String value = raw == null ? "" : raw.trim();
        if (value.isEmpty() || value.length() > 120) {
            throw validation("API_KEY_NAME_INVALID", "error.apiKey.nameInvalid",
                    new FieldIssue("name", "API_KEY_NAME_INVALID",
                            "error.apiKey.nameInvalid", null, null));
        }
        return value;
    }

    private static List<String> requireScopes(List<String> raw) {
        if (raw == null || raw.isEmpty()) {
            throw validation("API_KEY_SCOPES_REQUIRED", "error.apiKey.scopesRequired",
                    new FieldIssue("scopes", "API_KEY_SCOPES_REQUIRED",
                            "error.apiKey.scopesRequired", null, null));
        }
        LinkedHashSet<String> unique = new LinkedHashSet<>();
        for (String scope : raw) {
            String value = scope == null ? "" : scope.trim();
            if (!SCOPES.contains(value)) {
                throw validation("API_KEY_SCOPE_UNKNOWN", "error.apiKey.scopeUnknown",
                        new FieldIssue("scopes", "API_KEY_SCOPE_UNKNOWN",
                                "error.apiKey.scopeUnknown", null, null));
            }
            unique.add(value);
        }
        return List.copyOf(unique);
    }

    private LocalDateTime requireExpiry(String raw) {
        LocalDateTime value;
        try {
            value = InstantTimes.parseStoredUtc(raw);
        } catch (DateTimeParseException exception) {
            throw validation("API_KEY_EXPIRY_INVALID", "error.apiKey.expiryInvalid",
                    new FieldIssue("expiresAt", "API_KEY_EXPIRY_INVALID",
                            "error.apiKey.expiryInvalid", null, null));
        }
        if (value != null && !value.isAfter(LocalDateTime.now(clock))) {
            throw validation("API_KEY_EXPIRY_PAST", "error.apiKey.expiryPast",
                    new FieldIssue("expiresAt", "API_KEY_EXPIRY_PAST",
                            "error.apiKey.expiryPast", null, null));
        }
        return value;
    }

    private static ApiException validation(String code, String messageKey, FieldIssue issue) {
        return ApiException.validation(code, "API key request is invalid", List.of(issue));
    }
}
