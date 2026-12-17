package com.truereport.identity;

import com.truereport.identity.api.SsoConfigDtos.SsoConfigDto;
import com.truereport.identity.api.SsoConfigDtos.UpsertSsoConfigRequest;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.EncryptionProperties;
import com.truereport.shared.security.SecretCipher;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.http.HttpStatus;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.Optional;
import java.util.UUID;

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
 * M5-01: SSO config validation, secret handling and §J gates. Hermetic:
 * repositories and audit are mocks, the cipher is real (deterministic test
 * key), the clock is fixed.
 */
class SsoConfigServiceTest {

    private static final UUID ORG = UUID.randomUUID();
    private static final String SECRET = "idp-client-secret-value";

    private OrganisationSsoConfigRepository configs;
    private OrganisationRepository organisations;
    private FieldAuditService audit;
    private SecretCipher cipher;
    private SsoConfigService service;

    @BeforeEach
    void setUp() {
        configs = Mockito.mock(OrganisationSsoConfigRepository.class);
        organisations = Mockito.mock(OrganisationRepository.class);
        audit = Mockito.mock(FieldAuditService.class);
        cipher = new SecretCipher(new EncryptionProperties(
                Base64.getEncoder().encodeToString("0123456789abcdef0123456789abcdef"
                        .getBytes(java.nio.charset.StandardCharsets.UTF_8)), null));
        service = new SsoConfigService(configs, organisations, cipher, audit,
                Clock.fixed(Instant.parse("2026-12-17T10:00:00Z"), ZoneOffset.UTC));
        when(organisations.existsById(ORG)).thenReturn(true);
        when(configs.save(any())).thenAnswer(call -> call.getArgument(0));
    }

    private static CurrentUser platform(String role) {
        return new CurrentUser(UUID.randomUUID(), "platform@test", role, null, null);
    }

    private static CurrentUser owner() {
        return platform("PLATFORM_OWNER");
    }

    private static UpsertSsoConfigRequest request(String issuer, String secret, String scopes,
                                                  boolean enabled) {
        return new UpsertSsoConfigRequest(issuer, "tr-client-id", secret, scopes, enabled);
    }

    private static ApiException failure(Runnable call) {
        return assertThrows(ApiException.class, call::run);
    }

    @Test
    void upsertEncryptsSecretAtRestAndMasksItInTheDto() {
        SsoConfigDto dto = service.upsert(owner(), ORG,
                request("https://idp.example.com/tenant", SECRET, "openid,email", false), null);

        ArgumentCaptor<OrganisationSsoConfig> saved = ArgumentCaptor.forClass(OrganisationSsoConfig.class);
        verify(configs).save(saved.capture());
        byte[] stored = saved.getValue().getClientSecretEnc();
        assertNotEquals(SECRET, new String(stored, java.nio.charset.StandardCharsets.UTF_8));
        assertEquals(SECRET, cipher.decrypt(stored));

        assertEquals("********", dto.clientSecretMasked());
        assertFalse(dto.toString().contains(SECRET), "DTO must never carry the secret");
        assertEquals("openid email", dto.scopes());
        assertEquals("OIDC", dto.providerType());
        assertFalse(dto.enabled());
        assertFalse(dto.jitProvisioning());
    }

    @Test
    void auditPayloadNeverContainsTheSecret() {
        service.upsert(owner(), ORG,
                request("https://idp.example.com", SECRET, null, true), null);
        @SuppressWarnings("unchecked")
        ArgumentCaptor<Object> after = ArgumentCaptor.forClass(Object.class);
        verify(audit).record(any(), eq("SSO_CONFIG_UPDATED"),
                eq("ORGANISATION_SSO_CONFIG"), eq(ORG.toString()), isNull(), after.capture(),
                isNull(), isNull(), eq(ORG), isNull());
        String payload = String.valueOf(after.getValue());
        assertFalse(payload.contains(SECRET), payload);
        assertTrue(payload.contains("clientSecretConfigured=true"), payload);
    }

    @Test
    void blankSecretKeepsTheStoredOne() {
        OrganisationSsoConfig existing = new OrganisationSsoConfig(ORG, UUID.randomUUID());
        existing.setIssuerUrl("https://idp.example.com");
        existing.setClientId("old-client");
        existing.setClientSecretEnc(cipher.encrypt(SECRET));
        when(configs.findById(ORG)).thenReturn(Optional.of(existing));

        SsoConfigDto dto = service.upsert(owner(), ORG,
                request("https://idp.example.com/v2", "  ", null, false), null);

        assertEquals(SECRET, cipher.decrypt(existing.getClientSecretEnc()));
        assertEquals("https://idp.example.com/v2", dto.issuerUrl());
        assertEquals("********", dto.clientSecretMasked());
    }

    @Test
    void enablingRequiresAStoredSecret() {
        ApiException failure = failure(() -> service.upsert(owner(), ORG,
                request("https://idp.example.com", null, null, true), null));
        assertEquals(HttpStatus.UNPROCESSABLE_ENTITY, failure.status());
        assertEquals("SSO_SECRET_REQUIRED", failure.code());
        assertEquals("clientSecret", failure.issues().get(0).field());
        verify(configs, never()).save(any());
    }

    @Test
    void issuerMustBeHttpsAndWellFormed() {
        for (String invalid : new String[]{
                "http://idp.example.com",
                "idp.example.com",
                "https://",
                "https://idp.example.com?x=1",
                "https://idp.example.com/#frag",
                "https://user@idp.example.com",
                "not a url"}) {
            ApiException failure = failure(() -> SsoConfigService.validatedIssuer(invalid));
            assertEquals("SSO_ISSUER_INVALID", failure.code(), invalid);
            assertEquals("issuerUrl", failure.issues().get(0).field());
        }
        assertEquals("https://idp.example.com/tenant",
                SsoConfigService.validatedIssuer(" https://idp.example.com/tenant "));
    }

    @Test
    void scopesAreNormalizedAndValidated() {
        assertEquals("openid email profile",
                SsoConfigService.normalizedScopes("openid,email  profile"));
        assertNull(SsoConfigService.normalizedScopes("  "));
        ApiException failure = failure(() -> SsoConfigService.normalizedScopes("openid ba d!"));
        assertEquals("SSO_SCOPES_INVALID", failure.code());
        assertEquals("scopes", failure.issues().get(0).field());
    }

    @Test
    void writesRequirePlatformOwnerButReadsAllowEveryPlatformSubRole() {
        OrganisationSsoConfig existing = new OrganisationSsoConfig(ORG, UUID.randomUUID());
        existing.setIssuerUrl("https://idp.example.com");
        existing.setClientId("client");
        existing.setEnabled(true);
        when(configs.findById(ORG)).thenReturn(Optional.of(existing));

        for (String role : new String[]{"PLATFORM_BILLING", "PLATFORM_SUPPORT_RO"}) {
            assertEquals(HttpStatus.FORBIDDEN,
                    failure(() -> service.upsert(platform(role), ORG,
                            request("https://idp.example.com", null, null, false), null)).status());
            assertEquals(HttpStatus.FORBIDDEN,
                    failure(() -> service.disable(platform(role), ORG, null)).status());
            assertEquals("client", service.get(platform(role), ORG).clientId());
        }
        assertEquals("client", service.get(owner(), ORG).clientId());
        verify(configs, never()).save(any());
    }

    @Test
    void disableIsIdempotentAndAuditsOnlyOnce() {
        OrganisationSsoConfig existing = new OrganisationSsoConfig(ORG, UUID.randomUUID());
        existing.setIssuerUrl("https://idp.example.com");
        existing.setClientId("client");
        existing.setClientSecretEnc(cipher.encrypt(SECRET));
        existing.setEnabled(true);
        when(configs.findById(ORG)).thenReturn(Optional.of(existing));

        service.disable(owner(), ORG, null);
        assertFalse(existing.isEnabled());
        assertTrue(existing.getDisabledAt() != null);
        verify(audit).record(any(), eq("SSO_CONFIG_DISABLED"), eq("ORGANISATION_SSO_CONFIG"),
                eq(ORG.toString()), any(), any(), isNull(), isNull(), eq(ORG), isNull());

        service.disable(owner(), ORG, null);
        verify(configs, Mockito.times(1)).save(existing);
        verify(audit, Mockito.times(1)).record(any(), eq("SSO_CONFIG_DISABLED"), any(),
                any(), any(), any(), any(), any(), any(), any());
    }

    @Test
    void upsertIsIdempotentForTheSamePayload() {
        UpsertSsoConfigRequest payload =
                request("https://idp.example.com", SECRET, "openid", false);
        SsoConfigDto first = service.upsert(owner(), ORG, payload, null);
        when(configs.findById(ORG)).thenReturn(Optional.of(
                captureSaved(payload)));
        SsoConfigDto second = service.upsert(owner(), ORG, payload, null);
        assertEquals(first.organisationId(), second.organisationId());
        assertEquals(first.issuerUrl(), second.issuerUrl());
        assertEquals(first.clientId(), second.clientId());
        assertEquals(first.clientSecretMasked(), second.clientSecretMasked());
        assertEquals(first.enabled(), second.enabled());
    }

    private OrganisationSsoConfig captureSaved(UpsertSsoConfigRequest payload) {
        OrganisationSsoConfig config = new OrganisationSsoConfig(ORG, UUID.randomUUID());
        config.setIssuerUrl(payload.issuerUrl());
        config.setClientId(payload.clientId());
        config.setClientSecretEnc(cipher.encrypt(payload.clientSecret()));
        config.setScopes(payload.scopes());
        config.setEnabled(payload.enabled());
        return config;
    }
}
