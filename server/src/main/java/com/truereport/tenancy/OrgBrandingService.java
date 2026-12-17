package com.truereport.tenancy;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.OrgPermission;
import com.truereport.tenancy.api.OrgBrandingDtos.EffectiveBrandingDto;
import com.truereport.tenancy.api.OrgBrandingDtos.OrgBrandingDto;
import com.truereport.tenancy.api.OrgBrandingDtos.UpdateBrandingRequest;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.regex.Pattern;

/**
 * M4-02: organisation brand profile read/write (M4-white-label §E/§F/§G).
 *
 * <p>The organisation is always the session's ({@link CurrentUser#requireOrg}),
 * never a request parameter. Reads need {@link OrgPermission#BRANDING_VIEW}
 * (OWNER, ADMIN and AREA_MANAGER - the area manager sees inherited values
 * read-only); writes and logo changes need
 * {@link OrgPermission#BRANDING_MANAGE} (OWNER and ADMIN only per §F).
 *
 * <p>Validation is server-side: colours must be {@code #RRGGBB} and pass the
 * WCAG AA contrast minimums of §E, the support email must be an email address,
 * and the logo keeps the M4-01 {@link BrandAssetService} rules (png/jpeg,
 * 2 MB, 1024x1024). Rejections are one 422 listing every field issue plus the
 * computed contrast ratios as a problem extension.
 */
@Service
public class OrgBrandingService {

    /** §C: unbranded organisations render today's TrueReport look. */
    public static final String DEFAULT_BRAND_NAME = "TrueReport";
    public static final String DEFAULT_PRIMARY_COLOR = "#006C49";
    public static final String DEFAULT_ACCENT_COLOR = "#006C49";

    /** §E: primary is a fill under white text - body-text AA. */
    public static final double MIN_TEXT_CONTRAST = 4.5;
    /** §E: accent is large/UI use - AA large-text / non-text minimum. */
    public static final double MIN_UI_CONTRAST = 3.0;

    /** Authenticated org-scoped logo path returned in the DTO. */
    public static final String LOGO_URL = "/api/v1/org/branding/logo";

    static final int MAX_BRAND_NAME = 120;
    static final int MAX_SUPPORT_EMAIL = 320;

    private static final Pattern HEX_COLOR = Pattern.compile("^#[0-9A-Fa-f]{6}$");
    private static final Pattern EMAIL =
            Pattern.compile("^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$");

    private final OrganisationRepository organisations;
    private final BrandAssetService logos;
    private final FieldAuditService audit;
    private final MeterRegistry meterRegistry;

    public OrgBrandingService(OrganisationRepository organisations, BrandAssetService logos,
                              FieldAuditService audit, MeterRegistry meterRegistry) {
        this.organisations = organisations;
        this.logos = logos;
        this.audit = audit;
        this.meterRegistry = meterRegistry;
    }

    @Transactional(readOnly = true)
    public OrgBrandingDto branding(CurrentUser actor) {
        actor.requireOrgPermission(OrgPermission.BRANDING_VIEW);
        return toDto(require(actor.requireOrg()));
    }

    /**
     * Partial update: null/absent fields are unchanged, blank strings clear a
     * field back to inherit. Every supplied field is validated before any is
     * applied, so a rejected request never half-writes the profile.
     */
    @Transactional
    public OrgBrandingDto update(CurrentUser actor, UpdateBrandingRequest request,
                                 HttpServletRequest http) {
        actor.requireOrgPermission(OrgPermission.BRANDING_MANAGE);
        Organisation organisation = require(actor.requireOrg());
        UpdateBrandingRequest body = request == null
                ? new UpdateBrandingRequest(null, null, null, null)
                : request;

        List<FieldIssue> issues = new ArrayList<>();
        Map<String, Map<String, Double>> contrastRatios = new LinkedHashMap<>();

        String brandName = organisation.getBrandName();
        if (body.brandName() != null) {
            brandName = blankToNull(body.brandName());
            if (brandName != null && brandName.length() > MAX_BRAND_NAME) {
                issues.add(issue("brandName", "BRAND_NAME_INVALID", "error.brand.nameInvalid",
                        "Brand name must be at most " + MAX_BRAND_NAME + " characters"));
            }
        }

        String primaryColor = organisation.getPrimaryColor();
        if (body.primaryColor() != null) {
            primaryColor = blankToNull(body.primaryColor());
            if (primaryColor != null) {
                primaryColor = validateColor("primaryColor", primaryColor, issues, contrastRatios);
            }
        }

        String accentColor = organisation.getAccentColor();
        if (body.accentColor() != null) {
            accentColor = blankToNull(body.accentColor());
            if (accentColor != null) {
                accentColor = validateColor("accentColor", accentColor, issues, contrastRatios);
            }
        }

        String supportEmail = organisation.getSupportEmail();
        if (body.supportEmail() != null) {
            supportEmail = blankToNull(body.supportEmail());
            if (supportEmail != null
                    && (supportEmail.length() > MAX_SUPPORT_EMAIL
                    || !EMAIL.matcher(supportEmail).matches())) {
                issues.add(issue("supportEmail", "BRAND_EMAIL_INVALID", "error.brand.emailInvalid",
                        "Support email must be a valid email address"));
            }
        }

        if (!issues.isEmpty()) {
            ApiException failure = ApiException.validation("BRAND_INVALID",
                    "Invalid brand profile", issues);
            if (!contrastRatios.isEmpty()) {
                failure.property("contrastRatios", contrastRatios);
            }
            throw failure;
        }

        Map<String, Object> before = snapshot(organisation);
        organisation.setBrandName(brandName);
        organisation.setPrimaryColor(primaryColor);
        organisation.setAccentColor(accentColor);
        organisation.setSupportEmail(supportEmail);
        Map<String, Object> after = snapshot(organisation);
        if (!before.equals(after)) {
            organisations.save(organisation);
            audit.record(actor, "BRAND_UPDATED", "ORGANISATION", organisation.getId().toString(),
                    before, after, null, http);
            after.forEach((field, value) -> {
                if (!Objects.equals(before.get(field), value)) {
                    meterRegistry.counter("truereport.branding.updated", "field", field)
                            .increment();
                }
            });
        }
        return toDto(organisation);
    }

    @Transactional
    public OrgBrandingDto uploadLogo(CurrentUser actor, String declaredContentType,
                                     byte[] content, HttpServletRequest http) {
        actor.requireOrgPermission(OrgPermission.BRANDING_MANAGE);
        UUID organisationId = actor.requireOrg();
        Organisation organisation = require(organisationId);
        String previousKey = organisation.getLogoKey();
        String mime = declaredContentType == null
                ? null : declaredContentType.split(";", 2)[0].trim();
        String key;
        try {
            key = logos.saveLogo(organisationId, mime, content);
        } catch (ApiException exception) {
            if ("LOGO_INVALID".equals(exception.code())) {
                meterRegistry.counter("truereport.branding.logo_rejected",
                        "reason", "LOGO_INVALID").increment();
            }
            throw exception;
        }
        audit.record(actor, "BRAND_LOGO_CHANGED", "ORGANISATION", organisationId.toString(),
                logoSnapshot(previousKey), logoSnapshot(key), null, http);
        return toDto(require(organisationId));
    }

    @Transactional
    public void deleteLogo(CurrentUser actor, HttpServletRequest http) {
        actor.requireOrgPermission(OrgPermission.BRANDING_MANAGE);
        UUID organisationId = actor.requireOrg();
        Organisation organisation = require(organisationId);
        String key = organisation.getLogoKey();
        if (key == null || key.isBlank()) {
            // §F: neutral 404 when there is nothing to delete.
            throw ApiException.notFound();
        }
        logos.deleteLogo(organisationId);
        audit.record(actor, "BRAND_LOGO_CHANGED", "ORGANISATION", organisationId.toString(),
                logoSnapshot(key), logoSnapshot(null), null, http);
    }

    @Transactional(readOnly = true)
    public BrandAssetService.BrandLogo logo(CurrentUser actor) {
        actor.requireOrgPermission(OrgPermission.BRANDING_VIEW);
        return logos.readLogo(actor.requireOrg()).orElseThrow(ApiException::notFound);
    }

    // ------------------------------------------------------------ validation

    private static String validateColor(String field, String color, List<FieldIssue> issues,
                                        Map<String, Map<String, Double>> contrastRatios) {
        if (!HEX_COLOR.matcher(color).matches()) {
            issues.add(issue(field, "BRAND_COLOR_INVALID", "error.brand.colorInvalid",
                    "Use a #RRGGBB hex colour"));
            return color;
        }
        String normalised = color.toUpperCase(Locale.ROOT);
        Map<String, Double> ratios = new LinkedHashMap<>();
        double onWhite = round(BrandContrast.ratio(normalised, "#FFFFFF"));
        ratios.put("#FFFFFF", onWhite);
        boolean primary = "primaryColor".equals(field);
        double minimum = primary ? MIN_TEXT_CONTRAST : MIN_UI_CONTRAST;
        if (onWhite < minimum) {
            issues.add(issue(field, "BRAND_CONTRAST_INSUFFICIENT",
                    "error.brand.contrastInsufficient",
                    "Contrast against #FFFFFF is " + onWhite + ":1, below the "
                            + minimum + ":1 minimum"));
        }
        if (!primary) {
            double onBlack = round(BrandContrast.ratio(normalised, "#000000"));
            ratios.put("#000000", onBlack);
            if (onBlack < minimum) {
                issues.add(issue(field, "BRAND_CONTRAST_INSUFFICIENT",
                        "error.brand.contrastInsufficient",
                        "Contrast against #000000 is " + onBlack + ":1, below the "
                                + minimum + ":1 minimum"));
            }
        }
        contrastRatios.put(field, ratios);
        return normalised;
    }

    private static FieldIssue issue(String field, String code, String messageKey, String message) {
        return new FieldIssue(field, code, messageKey, message, null);
    }

    private static double round(double ratio) {
        return Math.round(ratio * 100) / 100.0;
    }

    private static String blankToNull(String value) {
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    // ------------------------------------------------------------- plumbing

    private Organisation require(UUID organisationId) {
        return organisations.findById(organisationId).orElseThrow(ApiException::notFound);
    }

    private OrgBrandingDto toDto(Organisation organisation) {
        boolean hasLogo = organisation.getLogoKey() != null
                && !organisation.getLogoKey().isBlank();
        EffectiveBrandingDto effective = new EffectiveBrandingDto(
                firstNonNull(organisation.getBrandName(), DEFAULT_BRAND_NAME),
                firstNonNull(organisation.getPrimaryColor(), DEFAULT_PRIMARY_COLOR),
                firstNonNull(organisation.getAccentColor(), DEFAULT_ACCENT_COLOR),
                organisation.getSupportEmail());
        return new OrgBrandingDto(organisation.getId(),
                organisation.getBrandName(), organisation.getPrimaryColor(),
                organisation.getAccentColor(), organisation.getSupportEmail(),
                hasLogo, hasLogo ? LOGO_URL : null, effective);
    }

    private static Map<String, Object> snapshot(Organisation organisation) {
        Map<String, Object> fields = new LinkedHashMap<>();
        fields.put("brandName", organisation.getBrandName());
        fields.put("primaryColor", organisation.getPrimaryColor());
        fields.put("accentColor", organisation.getAccentColor());
        fields.put("supportEmail", organisation.getSupportEmail());
        return fields;
    }

    private static Map<String, Object> logoSnapshot(String logoKey) {
        Map<String, Object> fields = new LinkedHashMap<>();
        fields.put("hasLogo", logoKey != null && !logoKey.isBlank());
        if (logoKey != null && !logoKey.isBlank()) {
            fields.put("logoKey", logoKey);
        }
        return fields;
    }

    private static String firstNonNull(String value, String fallback) {
        return value == null ? fallback : value;
    }
}
