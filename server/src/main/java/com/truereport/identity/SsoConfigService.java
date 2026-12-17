package com.truereport.identity;

import com.truereport.identity.api.SsoConfigDtos.SsoConfigDto;
import com.truereport.identity.api.SsoConfigDtos.UpsertSsoConfigRequest;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import com.truereport.shared.security.SecretCipher;
import com.truereport.shared.time.InstantTimes;
import com.truereport.tenancy.OrganisationRepository;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.net.URI;
import java.net.URISyntaxException;
import java.time.Clock;
import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Pattern;

import static com.truereport.identity.api.SsoConfigDtos.MASKED_SECRET;

/**
 * M5-01: platform-managed SSO configuration storage, validation and audit
 * (M5-enterprise §D/§E/§J). The OIDC login flow itself is M5-09 and reads
 * this config; nothing here starts an authentication.
 *
 * <p>Authorization: reads require a platform sub-role (the HTTP matcher plus
 * the SUPPORT_READ permission); every write requires platform OWNER, matching
 * §J ("SSO config write: PLATFORM_OWNER only") - the SecurityConfig matcher
 * already blocks non-GET {@code /platform/**} for BILLING/SUPPORT_RO and the
 * service re-checks the sub-role for defence in depth.
 *
 * <p>Secret handling: the client secret is encrypted with {@link SecretCipher}
 * before it ever reaches the database, is never included in a DTO, an audit
 * payload or a log line, and a blank request value keeps the stored one
 * (write-only field). A config cannot be enabled without a stored secret.
 */
@Service
public class SsoConfigService {

    /** Space-delimited OIDC scopes used when the stored value is NULL. */
    public static final String DEFAULT_SCOPES = "openid email profile";

    private static final Pattern SCOPE = Pattern.compile("[A-Za-z0-9._-]+");

    private final OrganisationSsoConfigRepository configs;
    private final OrganisationRepository organisations;
    private final SecretCipher cipher;
    private final FieldAuditService audit;
    private final Clock clock;

    public SsoConfigService(OrganisationSsoConfigRepository configs,
                            OrganisationRepository organisations,
                            SecretCipher cipher,
                            FieldAuditService audit,
                            Clock clock) {
        this.configs = configs;
        this.organisations = organisations;
        this.cipher = cipher;
        this.audit = audit;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public SsoConfigDto get(CurrentUser caller, UUID organisationId) {
        requireRead(caller);
        return toDto(configs.findById(organisationId).orElseThrow(ApiException::notFound));
    }

    @Transactional
    public SsoConfigDto upsert(CurrentUser caller, UUID organisationId,
                               UpsertSsoConfigRequest request, HttpServletRequest http) {
        requireWrite(caller);
        if (!organisations.existsById(organisationId)) {
            throw ApiException.notFound();
        }
        String issuerUrl = validatedIssuer(request.issuerUrl());
        String scopes = normalizedScopes(request.scopes());
        String secret = trimToNull(request.clientSecret());

        OrganisationSsoConfig config = configs.findById(organisationId).orElse(null);
        Map<String, Object> before = config == null ? null : auditView(config);
        if (config == null) {
            config = new OrganisationSsoConfig(organisationId, caller.userId());
        }
        config.setIssuerUrl(issuerUrl);
        config.setClientId(request.clientId().trim());
        if (secret != null) {
            config.setClientSecretEnc(cipher.encrypt(secret));
        }
        if (request.enabled() && config.getClientSecretEnc() == null) {
            throw validation("SSO_SECRET_REQUIRED", "error.sso.secretRequired",
                    new FieldIssue("clientSecret", "SSO_SECRET_REQUIRED",
                            "error.sso.secretRequired", null, null));
        }
        config.setScopes(scopes);
        config.setEnabled(request.enabled());
        if (request.enabled()) {
            config.setDisabledAt(null);
        } else if (config.getDisabledAt() == null) {
            config.setDisabledAt(LocalDateTime.now(clock));
        }
        config = configs.save(config);

        Map<String, Object> after = auditView(config);
        after.put("clientSecretChanged", secret != null);
        audit.record(caller, "SSO_CONFIG_UPDATED", "ORGANISATION_SSO_CONFIG",
                organisationId.toString(), before, after, null, http, organisationId, null);
        return toDto(config);
    }

    /**
     * DELETE: disables the config and stamps {@code disabled_at}; the row and
     * the encrypted secret are kept so the OWNER can re-enable without
     * re-entering the secret. Idempotent: an already-disabled config is a
     * no-op (no second audit row).
     */
    @Transactional
    public void disable(CurrentUser caller, UUID organisationId, HttpServletRequest http) {
        requireWrite(caller);
        OrganisationSsoConfig config = configs.findById(organisationId)
                .orElseThrow(ApiException::notFound);
        if (!config.isEnabled() && config.getDisabledAt() != null) {
            return;
        }
        Map<String, Object> before = auditView(config);
        config.setEnabled(false);
        config.setDisabledAt(LocalDateTime.now(clock));
        config = configs.save(config);
        audit.record(caller, "SSO_CONFIG_DISABLED", "ORGANISATION_SSO_CONFIG",
                organisationId.toString(), before, auditView(config), null, http,
                organisationId, null);
    }

    private static void requireRead(CurrentUser caller) {
        caller.requirePlatformPermission(PlatformPermission.SUPPORT_READ);
    }

    private static void requireWrite(CurrentUser caller) {
        if (!"OWNER".equals(caller.platformRole())) {
            throw ApiException.forbidden();
        }
    }

    /**
     * OIDC issuer identifiers are https URLs with a host and no userinfo,
     * query or fragment (OpenID Connect Discovery 1.0 §4). http is rejected
     * even for localhost: no dev bypass is stored in tenant data.
     */
    static String validatedIssuer(String raw) {
        String value = raw == null ? "" : raw.trim();
        if (value.isEmpty() || value.length() > 255) {
            throw invalidIssuer();
        }
        URI uri;
        try {
            uri = new URI(value);
        } catch (URISyntaxException exception) {
            throw invalidIssuer();
        }
        if (!"https".equalsIgnoreCase(uri.getScheme())
                || uri.getHost() == null || uri.getHost().isBlank()
                || uri.getUserInfo() != null
                || uri.getQuery() != null
                || uri.getFragment() != null) {
            throw invalidIssuer();
        }
        return value;
    }

    private static ApiException invalidIssuer() {
        return validation("SSO_ISSUER_INVALID", "error.sso.issuer.invalid",
                new FieldIssue("issuerUrl", "SSO_ISSUER_INVALID",
                        "error.sso.issuer.invalid", null, null));
    }

    /** Blank resets to the default (stored NULL); otherwise space-delimited tokens. */
    static String normalizedScopes(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String value = String.join(" ", raw.trim().split("[,\\s]+"));
        for (String scope : value.split(" ")) {
            if (!SCOPE.matcher(scope).matches()) {
                throw validation("SSO_SCOPES_INVALID", "error.sso.scopes.invalid",
                        new FieldIssue("scopes", "SSO_SCOPES_INVALID",
                                "error.sso.scopes.invalid", null, null));
            }
        }
        return value;
    }

    private static ApiException validation(String code, String messageKey, FieldIssue issue) {
        return ApiException.validation(code, "SSO configuration is invalid", List.of(issue));
    }

    private SsoConfigDto toDto(OrganisationSsoConfig config) {
        return new SsoConfigDto(
                config.getOrganisationId(),
                config.getProviderType(),
                config.getIssuerUrl(),
                config.getClientId(),
                config.getClientSecretEnc() == null ? null : MASKED_SECRET,
                config.getScopes() == null ? DEFAULT_SCOPES : config.getScopes(),
                config.isEnabled(),
                config.isJitProvisioning(),
                InstantTimes.formatUtc(config.getDisabledAt()),
                InstantTimes.formatUtc(config.getCreatedAt()),
                InstantTimes.formatUtc(config.getUpdatedAt()));
    }

    /** Audit payload: configuration metadata only - never the secret. */
    private static Map<String, Object> auditView(OrganisationSsoConfig config) {
        Map<String, Object> view = new LinkedHashMap<>();
        view.put("organisationId", config.getOrganisationId().toString());
        view.put("providerType", config.getProviderType());
        view.put("issuerUrl", config.getIssuerUrl());
        view.put("clientId", config.getClientId());
        view.put("clientSecretConfigured", config.getClientSecretEnc() != null);
        view.put("scopes", config.getScopes());
        view.put("enabled", config.isEnabled());
        view.put("jitProvisioning", config.isJitProvisioning());
        view.put("disabledAt", InstantTimes.formatUtc(config.getDisabledAt()));
        return view;
    }

    private static String trimToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}
