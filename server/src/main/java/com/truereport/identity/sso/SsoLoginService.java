package com.truereport.identity.sso;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.identity.AuthService;
import com.truereport.identity.OrganisationSsoConfig;
import com.truereport.identity.OrganisationSsoConfigRepository;
import com.truereport.identity.SsoConfigService;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.api.AuthResponse;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.SecretCipher;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationMembership;
import com.truereport.tenancy.OrganisationMembershipRepository;
import com.truereport.tenancy.OrganisationRepository;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.servlet.support.ServletUriComponentsBuilder;
import org.springframework.web.util.UriComponentsBuilder;

import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;

/**
 * M5-09: server-side OIDC SSO login for one organisation's IdP
 * (M5-enterprise §C/§E/§F/§G).
 *
 * <p><b>Flow.</b> {@link #begin} resolves the organisation by slug, requires an
 * ACTIVE organisation and an enabled SSO config with a stored secret, reads
 * (or caches) the issuer discovery document and redirects to the IdP's
 * authorization endpoint with a random single-use {@code state} (only its hash
 * stored) and a {@code nonce}. {@link #callback} consumes the state atomically,
 * exchanges the code at the token endpoint, validates the ID token signature,
 * issuer, audience, expiry and nonce against the issuer's JWKS, then resolves
 * the user in one transaction and mints the ordinary TrueReport session
 * (same {@link AuthResponse} shape and M1-03 scope resolution as password
 * login).
 *
 * <p><b>User resolution</b> (§G.2, "prefer sub over email when linked"): an
 * existing {@code (organisation, sub)} identity wins; otherwise the verified
 * email is matched; an existing user is linked to the subject (a different
 * subject for an already-linked user is a conflict, never an overwrite);
 * an unknown email is provisioned just-in-time only when the config enables
 * it, with the least-privileged organisation role and no branch membership.
 * Password login is untouched and remains the fallback (§G.1).
 *
 * <p><b>Audit/metrics</b> (§K): {@code SSO_LOGIN} / {@code SSO_LOGIN_FAILED}
 * with metadata only (ids and reason codes - never tokens, codes, nonces or
 * emails) and the {@code truereport.sso.login{result}} counter.
 */
@Service
public class SsoLoginService {

    /** Least-privileged org role for a JIT-provisioned member (no branch access). */
    static final String JIT_ORG_ROLE = "AREA_MANAGER";

    private static final SecureRandom RANDOM = new SecureRandom();

    private final OrganisationRepository organisations;
    private final OrganisationSsoConfigRepository configs;
    private final OrgSsoIdentityRepository identities;
    private final SsoLoginStateRepository states;
    private final UserRepository users;
    private final OrganisationMembershipRepository orgMemberships;
    private final OidcProviderClient provider;
    private final IdTokenVerifier verifier;
    private final AuthService authService;
    private final PasswordEncoder passwordEncoder;
    private final SecretCipher cipher;
    private final FieldAuditService audit;
    private final MeterRegistry meterRegistry;
    private final Clock clock;
    private final SsoProperties properties;
    private final TransactionTemplate transactions;

    public SsoLoginService(OrganisationRepository organisations,
                           OrganisationSsoConfigRepository configs,
                           OrgSsoIdentityRepository identities,
                           SsoLoginStateRepository states,
                           UserRepository users,
                           OrganisationMembershipRepository orgMemberships,
                           OidcProviderClient provider,
                           IdTokenVerifier verifier,
                           AuthService authService,
                           PasswordEncoder passwordEncoder,
                           SecretCipher cipher,
                           FieldAuditService audit,
                           MeterRegistry meterRegistry,
                           Clock clock,
                           SsoProperties properties,
                           PlatformTransactionManager transactionManager) {
        this.organisations = organisations;
        this.configs = configs;
        this.identities = identities;
        this.states = states;
        this.users = users;
        this.orgMemberships = orgMemberships;
        this.provider = provider;
        this.verifier = verifier;
        this.authService = authService;
        this.passwordEncoder = passwordEncoder;
        this.cipher = cipher;
        this.audit = audit;
        this.meterRegistry = meterRegistry;
        this.clock = clock;
        this.properties = properties;
        this.transactions = new TransactionTemplate(transactionManager);
    }

    /**
     * Starts the browser flow: 302 target for the organisation's IdP.
     * Neutral 404 for an unknown slug or a missing/disabled config (no public
     * probe of SSO state), 403 for a suspended organisation (§G.1).
     */
    public URI begin(String orgSlug, HttpServletRequest request) {
        Organisation organisation = organisations.findBySlug(orgSlug)
                .orElseThrow(SsoLoginService::organisationNotFound);
        if (!"ACTIVE".equals(organisation.getStatus())) {
            failure(organisation.getId(), "ORG_SUSPENDED");
            throw orgSuspended();
        }
        OrganisationSsoConfig config = configs.findById(organisation.getId())
                .filter(SsoLoginService::usable)
                .orElseThrow(SsoLoginService::notConfigured);
        OidcDiscovery discovery;
        try {
            discovery = provider.discovery(config.getIssuerUrl());
        } catch (SsoProviderException exception) {
            failure(organisation.getId(), "PROVIDER_UNAVAILABLE");
            throw providerUnavailable();
        }
        String redirectUri = redirectUri(request);
        String state = randomToken(32);
        String nonce = randomToken(16);
        LocalDateTime now = LocalDateTime.now(clock);
        states.deleteExpired(now);
        states.save(new SsoLoginState(hash(state), organisation.getId(), nonce, redirectUri,
                now.plus(properties.stateTtl())));
        meterRegistry.counter("truereport.sso.login", "result", "started").increment();
        String scopes = config.getScopes() == null || config.getScopes().isBlank()
                ? SsoConfigService.DEFAULT_SCOPES : config.getScopes();
        return UriComponentsBuilder.fromUriString(discovery.authorizationEndpoint())
                .queryParam("response_type", "code")
                .queryParam("client_id", config.getClientId())
                .queryParam("redirect_uri", redirectUri)
                .queryParam("scope", scopes)
                .queryParam("state", state)
                .queryParam("nonce", nonce)
                .build().encode().toUri();
    }

    /**
     * IdP redirect target: validates state/nonce, exchanges the code and issues
     * the internal session. Every failure is audited; provider- or
     * token-supplied text never reaches the client or the audit trail.
     */
    public AuthResponse callback(String code, String state, String error) {
        if (state == null || state.isBlank()) {
            failure(null, "STATE_INVALID");
            throw stateInvalid();
        }
        LocalDateTime now = LocalDateTime.now(clock);
        byte[] stateHash = hash(state);
        SsoLoginState stateRow = states.consume(stateHash, now) == 0
                ? null : states.findByStateHash(stateHash).orElse(null);
        if (stateRow == null) {
            failure(null, "STATE_INVALID");
            throw stateInvalid();
        }
        Organisation organisation = organisations.findById(stateRow.getOrganisationId())
                .orElseThrow(SsoLoginService::organisationNotFound);
        if (!"ACTIVE".equals(organisation.getStatus())) {
            failure(organisation.getId(), "ORG_SUSPENDED");
            throw orgSuspended();
        }
        OrganisationSsoConfig config = configs.findById(organisation.getId())
                .filter(SsoLoginService::usable)
                .orElse(null);
        if (config == null) {
            failure(organisation.getId(), "CONFIG_DISABLED");
            throw failed();
        }
        if (error != null && !error.isBlank()) {
            failure(organisation.getId(), "IDP_ERROR");
            throw failed();
        }
        if (code == null || code.isBlank()) {
            failure(organisation.getId(), "CODE_MISSING");
            throw failed();
        }
        OidcDiscovery discovery;
        try {
            discovery = provider.discovery(config.getIssuerUrl());
        } catch (SsoProviderException exception) {
            failure(organisation.getId(), "PROVIDER_UNAVAILABLE");
            throw providerUnavailable();
        }
        JsonNode tokenResponse;
        try {
            tokenResponse = provider.exchangeCode(discovery, code, stateRow.getRedirectUri(),
                    config.getClientId(), cipher.decrypt(config.getClientSecretEnc()));
        } catch (SsoProviderException exception) {
            failure(organisation.getId(), "TOKEN_EXCHANGE_FAILED");
            throw failed();
        }
        JsonNode idTokenNode = tokenResponse.get("id_token");
        if (idTokenNode == null || !idTokenNode.isTextual()) {
            failure(organisation.getId(), "ID_TOKEN_MISSING");
            throw failed();
        }
        IdTokenVerifier.OidcClaims claims;
        try {
            claims = verifier.verify(idTokenNode.asText(), discovery, config.getClientId(),
                    stateRow.getNonce());
        } catch (SsoTokenException exception) {
            failure(organisation.getId(), "TOKEN_INVALID");
            throw failed();
        }
        try {
            return transactions.execute(status -> resolveAndLogin(organisation, config, claims));
        } catch (ApiException exception) {
            failure(organisation.getId(), exception.code());
            throw exception;
        }
    }

    /**
     * The single write transaction: identity/subject resolution, optional JIT
     * user + org membership, link insert, then the normal session mint. The
     * success audit commits with the session; a failure rolls the whole unit
     * back (no orphan user or link) and is audited by the caller afterwards.
     */
    private AuthResponse resolveAndLogin(Organisation organisation, OrganisationSsoConfig config,
                                         IdTokenVerifier.OidcClaims claims) {
        UUID organisationId = organisation.getId();
        User user;
        boolean jitProvisioned = false;
        boolean linked = false;
        OrgSsoIdentity identity = identities
                .findByOrganisationIdAndProviderSubject(organisationId, claims.subject())
                .orElse(null);
        if (identity != null) {
            user = users.findById(identity.getUserId())
                    .orElseThrow(SsoLoginService::accountDisabled);
        } else {
            user = users.findByEmailNormalized(User.normalizeEmail(claims.email())).orElse(null);
            if (user == null) {
                if (!config.isJitProvisioning()) {
                    throw new ApiException(HttpStatus.FORBIDDEN, "SSO_JIT_DISABLED", "error.forbidden",
                            "Just-in-time provisioning is disabled for this organisation");
                }
                user = users.saveAndFlush(new User(claims.email(),
                        passwordEncoder.encode(randomToken(32)), displayName(claims)));
                orgMemberships.saveAndFlush(new OrganisationMembership(organisationId,
                        user.getId(), JIT_ORG_ROLE, false));
                jitProvisioned = true;
            } else if (identities.findByOrganisationIdAndUserId(organisationId, user.getId())
                    .isPresent()) {
                throw new ApiException(HttpStatus.FORBIDDEN, "SSO_IDENTITY_CONFLICT",
                        "error.forbidden",
                        "This account is already linked to a different SSO identity");
            }
            identities.save(new OrgSsoIdentity(organisationId, user.getId(), claims.subject()));
            linked = true;
        }
        AuthResponse response = authService.loginAfterSso(user);
        Map<String, Object> metadata = new LinkedHashMap<>();
        metadata.put("organisationId", organisationId.toString());
        metadata.put("jitProvisioned", jitProvisioned);
        metadata.put("identityLinked", linked);
        metadata.put("twoFactorRequired", response.requiresTwoFactor());
        audit.recordActor(user.getId(), null, "SSO_LOGIN", "USER", user.getId(), metadata, null,
                organisationId, null);
        meterRegistry.counter("truereport.sso.login", "result", "succeeded").increment();
        return response;
    }

    private String redirectUri(HttpServletRequest request) {
        if (!properties.redirectUri().isEmpty()) {
            return properties.redirectUri();
        }
        return ServletUriComponentsBuilder.fromCurrentContextPath()
                .path("/api/v1/auth/sso/callback").toUriString();
    }

    /** Enabled, not disabled and with a stored secret - anything else is inert. */
    private static boolean usable(OrganisationSsoConfig config) {
        return config.isEnabled() && config.getDisabledAt() == null
                && config.getClientSecretEnc() != null;
    }

    private void failure(UUID organisationId, String reason) {
        meterRegistry.counter("truereport.sso.login", "result", "failed").increment();
        Map<String, Object> metadata = new LinkedHashMap<>();
        metadata.put("reason", reason);
        if (organisationId != null) {
            metadata.put("organisationId", organisationId.toString());
        }
        audit.recordActor(null, null, "SSO_LOGIN_FAILED", "AUTH", null, metadata, reason,
                organisationId, null);
    }

    private static String displayName(IdTokenVerifier.OidcClaims claims) {
        String name = claims.displayName();
        if (name != null && !name.isBlank()) {
            return name.length() > 200 ? name.substring(0, 200) : name;
        }
        String email = claims.email();
        String local = email.contains("@") ? email.substring(0, email.indexOf('@')) : email;
        return local.length() > 200 ? local.substring(0, 200) : local;
    }

    private static String randomToken(int bytes) {
        byte[] value = new byte[bytes];
        RANDOM.nextBytes(value);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(value);
    }

    private static byte[] hash(String raw) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(raw.getBytes(StandardCharsets.UTF_8));
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 unavailable", exception);
        }
    }

    private static ApiException organisationNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "ORGANISATION_NOT_FOUND", "error.notFound",
                "Organisation not found");
    }

    private static ApiException notConfigured() {
        return new ApiException(HttpStatus.NOT_FOUND, "SSO_NOT_CONFIGURED", "error.notFound",
                "SSO is not enabled for this organisation");
    }

    private static ApiException orgSuspended() {
        return new ApiException(HttpStatus.FORBIDDEN, "ORG_SUSPENDED", "error.forbidden",
                "Organisation is suspended");
    }

    private static ApiException stateInvalid() {
        return ApiException.unauthorized("AUTH_SSO_STATE_INVALID",
                "The SSO login state is invalid or expired");
    }

    private static ApiException failed() {
        return ApiException.unauthorized("AUTH_SSO_FAILED", "SSO sign-in failed");
    }

    private static ApiException providerUnavailable() {
        return new ApiException(HttpStatus.BAD_GATEWAY, "SSO_PROVIDER_UNAVAILABLE",
                "error.unauthorized", "The identity provider is unavailable");
    }

    private static ApiException accountDisabled() {
        return ApiException.unauthorized("ACCOUNT_DISABLED", "Account is not active");
    }
}
