package com.truereport.identity;

import com.truereport.identity.api.ApiKeyDtos.ApiKeyDto;
import com.truereport.identity.api.ApiKeyDtos.CreateApiKeyRequest;
import com.truereport.identity.api.ApiKeyDtos.CreatedApiKeyDto;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.http.HttpStatus;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * M5-02: API key lifecycle, hashing, scope/expiry validation and the §J
 * role matrix. Hermetic: repositories and audit are mocks, the clock is
 * controlled.
 */
class ApiKeyServiceTest {

    private static final UUID ORG = UUID.randomUUID();
    private static final UUID BRANCH = UUID.randomUUID();
    private static final UUID USER = UUID.randomUUID();

    private ApiKeyRepository keys;
    private OrganisationRepository organisations;
    private WorkshopRepository workshops;
    private FieldAuditService audit;
    private MutableClock clock;
    private ApiKeyService service;

    /** Test clock that can be advanced. */
    static final class MutableClock extends Clock {
        private Instant instant = Instant.parse("2026-12-17T10:00:00Z");

        void advance(Duration duration) {
            instant = instant.plus(duration);
        }

        @Override
        public ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            return this;
        }

        @Override
        public Instant instant() {
            return instant;
        }
    }

    @BeforeEach
    void setUp() {
        keys = Mockito.mock(ApiKeyRepository.class);
        organisations = Mockito.mock(OrganisationRepository.class);
        workshops = Mockito.mock(WorkshopRepository.class);
        audit = Mockito.mock(FieldAuditService.class);
        clock = new MutableClock();
        service = new ApiKeyService(keys, organisations, workshops, audit, clock);
        when(keys.save(any())).thenAnswer(call -> call.getArgument(0));
    }

    private static CurrentUser caller(String orgRole) {
        return new CurrentUser(USER, "admin@test", orgRole, null, null, ORG, "ORG",
                orgRole, Set.of());
    }

    private static CreateApiKeyRequest request(String name, List<String> scopes,
                                               UUID workshopId, String expiresAt) {
        return new CreateApiKeyRequest(name, scopes, workshopId, expiresAt);
    }

    private void bindBranch() {
        Workshop workshop = new Workshop("Branch one");
        workshop.setOrganisationId(ORG);
        when(workshops.findById(BRANCH)).thenReturn(Optional.of(workshop));
    }

    private ApiKey stored(UUID workshopId) {
        ApiKey key = new ApiKey(ORG, workshopId, "Integration",
                "tr_abcdefghi", ApiKeyService.hash("tr_abcdefghi" + "x".repeat(34)),
                "jobs:read", null, USER);
        when(keys.findByKeyHash(any())).thenReturn(Optional.of(key));
        return key;
    }

    private static ApiException failure(Runnable call) {
        return assertThrows(ApiException.class, call::run);
    }

    // ------------------------------------------------------------ lifecycle

    @Test
    void createReturnsTheRawKeyOnceAndStoresOnlyItsHash() {
        bindBranch();
        CreatedApiKeyDto created = service.create(caller("ORG_ADMIN"),
                request("Kiosk key", List.of("jobs:read", "jobs:create"), BRANCH, null), null);
        String raw = created.secret();

        ArgumentCaptor<ApiKey> saved = ArgumentCaptor.forClass(ApiKey.class);
        verify(keys).save(saved.capture());
        ApiKey key = saved.getValue();
        assertTrue(raw.startsWith(ApiKeyService.KEY_PREFIX), raw);
        assertEquals(46, raw.length());
        assertEquals(raw.substring(0, 12), key.getKeyPrefix());
        assertArrayEquals(ApiKeyService.hash(raw), key.getKeyHash());
        assertNotEquals(raw, new String(key.getKeyHash(),
                java.nio.charset.StandardCharsets.UTF_8));
        assertEquals("jobs:read,jobs:create", key.getScopes());
        assertEquals(BRANCH, key.getWorkshopId());
        assertEquals(USER, key.getCreatedBy());
        assertNull(key.getRevokedAt());

        // The DTO carries the secret exactly once and the prefix otherwise.
        assertEquals(raw, created.secret());
        assertEquals(raw.substring(0, 12), created.apiKey().prefix());
        assertEquals("Kiosk key", created.apiKey().name());
        assertFalse(created.apiKey().toString().contains(raw));
    }

    @Test
    void createAuditPayloadNeverContainsTheSecretOrHash() {
        bindBranch();
        CreatedApiKeyDto created = service.create(caller("ORG_OWNER"),
                request("Kiosk key", List.of("jobs:read"), BRANCH, null), null);
        @SuppressWarnings("unchecked")
        ArgumentCaptor<Object> after = ArgumentCaptor.forClass(Object.class);
        verify(audit).record(any(), eq("API_KEY_CREATED"), eq("API_KEY"),
                eq(created.apiKey().id().toString()), isNull(), after.capture(), isNull(),
                isNull(), eq(ORG), isNull());
        String payload = String.valueOf(after.getValue());
        assertFalse(payload.contains(created.secret()), payload);
        assertFalse(payload.contains(java.util.HexFormat.of().formatHex(
                ApiKeyService.hash(created.secret()))), payload);
        assertTrue(payload.contains(created.apiKey().prefix()), payload);
    }

    @Test
    void createRejectsBadInput() {
        assertEquals(HttpStatus.UNPROCESSABLE_ENTITY,
                failure(() -> service.create(caller("ORG_ADMIN"),
                        request("  ", List.of("jobs:read"), null, null), null)).status());
        assertEquals("API_KEY_SCOPES_REQUIRED", failure(() -> service.create(
                caller("ORG_ADMIN"), request("k", List.of(), null, null), null)).code());
        assertEquals("API_KEY_SCOPE_UNKNOWN", failure(() -> service.create(
                caller("ORG_ADMIN"), request("k", List.of("jobs:delete"), null, null),
                null)).code());
        // Q89: a write scope requires a branch-bound key.
        assertEquals("API_KEY_BRANCH_REQUIRED", failure(() -> service.create(
                caller("ORG_ADMIN"), request("k", List.of("jobs:create"), null, null),
                null)).code());
        // Branch must belong to the caller's organisation.
        Workshop foreign = new Workshop("Foreign branch");
        foreign.setOrganisationId(UUID.randomUUID());
        when(workshops.findById(BRANCH)).thenReturn(Optional.of(foreign));
        assertEquals("API_KEY_WORKSHOP_INVALID", failure(() -> service.create(
                caller("ORG_ADMIN"), request("k", List.of("jobs:read"), BRANCH, null),
                null)).code());
        // Past expiry is refused; malformed expiry too.
        assertEquals("API_KEY_EXPIRY_PAST", failure(() -> service.create(
                caller("ORG_ADMIN"), request("k", List.of("jobs:read"), null,
                        "2020-01-01T00:00:00Z"), null)).code());
        assertEquals("API_KEY_EXPIRY_INVALID", failure(() -> service.create(
                caller("ORG_ADMIN"), request("k", List.of("jobs:read"), null,
                        "not-a-date"), null)).code());
        verify(keys, never()).save(any());
    }

    @Test
    void roleMatrixOnlyOrgOwnerAndAdminManageKeys() {
        for (String role : List.of("ORG_OWNER", "ORG_ADMIN")) {
            service.create(caller(role), request("k", List.of("jobs:read"), null, null), null);
        }
        for (String role : List.of("AREA_MANAGER", "WORKSHOP_ADMIN", "TECHNICIAN")) {
            assertEquals(HttpStatus.FORBIDDEN, failure(() -> service.create(caller(role),
                    request("k", List.of("jobs:read"), null, null), null)).status());
            assertEquals(HttpStatus.FORBIDDEN,
                    failure(() -> service.list(caller(role))).status());
            assertEquals(HttpStatus.FORBIDDEN,
                    failure(() -> service.revoke(caller(role), UUID.randomUUID(), null)).status());
        }
        // A platform role has no organisation scope at all.
        CurrentUser platform = new CurrentUser(USER, "p@test", "PLATFORM_OWNER", null, null);
        assertEquals(HttpStatus.FORBIDDEN,
                failure(() -> service.list(platform)).status());
    }

    @Test
    void listReturnsPrefixMetadataOnly() {
        ApiKey key = stored(BRANCH);
        when(keys.findByOrganisationIdOrderByCreatedAtDesc(ORG)).thenReturn(List.of(key));
        List<ApiKeyDto> listed = service.list(caller("ORG_OWNER"));
        assertEquals(1, listed.size());
        assertEquals("tr_abcdefghi", listed.get(0).prefix());
        assertEquals(List.of("jobs:read"), listed.get(0).scopes());
        assertFalse(listed.get(0).toString().contains("tr_abcdefghix"));
    }

    @Test
    void revokeIsScopedToTheOrganisationAndIdempotent() {
        ApiKey key = stored(BRANCH);
        UUID id = key.getId();
        when(keys.findByIdAndOrganisationId(id, ORG)).thenReturn(Optional.of(key));
        when(keys.findByIdAndOrganisationId(UUID.randomUUID(), ORG)).thenReturn(Optional.empty());

        ApiKeyDto revoked = service.revoke(caller("ORG_ADMIN"), id, null);
        assertTrue(revoked.revokedAt() != null);
        verify(keys).save(key);
        // Second revoke: no second save or audit row.
        Mockito.clearInvocations(keys, audit);
        service.revoke(caller("ORG_ADMIN"), id, null);
        verify(keys, never()).save(any());
        verify(audit, never()).record(any(), eq("API_KEY_REVOKED"), any(), any(), any(),
                any(), any(), any(), any(), any());
        // Foreign id is a neutral 404.
        assertEquals(HttpStatus.NOT_FOUND, failure(() ->
                service.revoke(caller("ORG_ADMIN"), UUID.randomUUID(), null)).status());
    }

    // ----------------------------------------------------------- validation

    @Test
    void validateAcceptsActiveKeysOnly() {
        ApiKey key = stored(BRANCH);
        Organisation organisation = new Organisation("QA org", "qa-org");
        when(organisations.findById(ORG)).thenReturn(Optional.of(organisation));
        Workshop workshop = new Workshop("Branch one");
        workshop.setOrganisationId(ORG);
        when(workshops.findById(BRANCH)).thenReturn(Optional.of(workshop));

        ApiKeyPrincipal principal = service.validate("tr_raw").orElseThrow();
        assertEquals(key.getId(), principal.keyId());
        assertEquals(ORG, principal.organisationId());
        assertEquals(BRANCH, principal.workshopId());
        assertEquals("tr_abcdefghi", principal.prefix());
        assertTrue(principal.hasScope("jobs:read"));

        // Revoked and expired keys fail.
        key.revoke(LocalDateTime.now(clock));
        assertTrue(service.validate("tr_raw").isEmpty());

        ApiKey expired = stored(BRANCH);
        expired = new ApiKey(ORG, BRANCH, "Old", "tr_expired00", ApiKeyService.hash("tr_old"),
                "jobs:read", LocalDateTime.now(clock).minusMinutes(1), USER);
        ApiKey finalExpired = expired;
        when(keys.findByKeyHash(any())).thenReturn(Optional.of(finalExpired));
        assertTrue(service.validate("tr_old").isEmpty());

        // Unknown key and blank input fail without touching the DB further.
        when(keys.findByKeyHash(any())).thenReturn(Optional.empty());
        assertTrue(service.validate("tr_unknown").isEmpty());
        assertTrue(service.validate(" ").isEmpty());
        assertTrue(service.validate(null).isEmpty());
    }

    @Test
    void validateRejectsSuspendedOrganisationAndDisabledBranch() {
        stored(BRANCH);
        Organisation suspended = new Organisation("QA org", "qa-org");
        suspended.setStatus("SUSPENDED");
        when(organisations.findById(ORG)).thenReturn(Optional.of(suspended));
        assertTrue(service.validate("tr_raw").isEmpty());

        Organisation active = new Organisation("QA org", "qa-org");
        when(organisations.findById(ORG)).thenReturn(Optional.of(active));
        Workshop disabled = new Workshop("Branch one");
        disabled.setOrganisationId(ORG);
        disabled.setStatus("DISABLED");
        when(workshops.findById(BRANCH)).thenReturn(Optional.of(disabled));
        assertTrue(service.validate("tr_raw").isEmpty());

        Workshop activeBranch = new Workshop("Branch one");
        activeBranch.setOrganisationId(ORG);
        when(workshops.findById(BRANCH)).thenReturn(Optional.of(activeBranch));
        assertTrue(service.validate("tr_raw").isPresent());
    }

    // -------------------------------------------------------- last-used stamp

    @Test
    void touchUsageWritesAtMostOncePerMinutePerKey() {
        ApiKey key = stored(BRANCH);
        UUID id = key.getId();
        when(keys.findById(id)).thenReturn(Optional.of(key));

        service.touchUsage(id, "203.0.113.7");
        verify(keys).save(key);
        assertFalse(new String(key.getLastUsedIpHash(),
                java.nio.charset.StandardCharsets.UTF_8).contains("203.0.113.7"));
        assertArrayEquals(ApiKeyService.hash("203.0.113.7"), key.getLastUsedIpHash());

        Mockito.clearInvocations(keys);
        clock.advance(Duration.ofSeconds(30));
        service.touchUsage(id, "203.0.113.7");
        verify(keys, never()).save(any());

        clock.advance(Duration.ofSeconds(31));
        service.touchUsage(id, "203.0.113.7");
        verify(keys).save(key);
    }

    // ---------------------------------------------------------------- crypto

    @Test
    void rawKeysAreRandomAndHashToTheStoredForm() {
        String one = ApiKeyService.generateRawKey(new java.security.SecureRandom());
        String two = ApiKeyService.generateRawKey(new java.security.SecureRandom());
        assertNotEquals(one, two);
        assertTrue(one.startsWith(ApiKeyService.KEY_PREFIX));
        assertEquals(46, one.length());
        assertEquals(32, ApiKeyService.hash(one).length);
        assertArrayEquals(ApiKeyService.hash(one), ApiKeyService.hash(one));
    }
}
