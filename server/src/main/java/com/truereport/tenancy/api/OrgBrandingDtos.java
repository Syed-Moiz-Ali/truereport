package com.truereport.tenancy.api;

import java.util.UUID;

/**
 * M4-02 organisation branding JSON shapes (M4-white-label §F).
 *
 * <p>Additive only: the stored profile fields are nullable and mean
 * "inherit", matching the {@code organisations} columns (M4-01). The
 * {@code effective} block always carries the values a UI should render, with
 * platform defaults filled in, so clients never need the default table.
 */
public final class OrgBrandingDtos {

    private OrgBrandingDtos() {
    }

    /**
     * The organisation's stored brand profile plus resolved effective values.
     * {@code logoUrl} is the authenticated org-scoped logo path and is present
     * only when a logo is configured.
     */
    public record OrgBrandingDto(UUID organisationId,
                                 String brandName,
                                 String primaryColor,
                                 String accentColor,
                                 String supportEmail,
                                 boolean hasLogo,
                                 String logoUrl,
                                 EffectiveBrandingDto effective) {
    }

    /** Values to render: the stored value or the platform default. */
    public record EffectiveBrandingDto(String brandName,
                                       String primaryColor,
                                       String accentColor,
                                       String supportEmail) {
    }

    /**
     * PUT body. A null/absent field is unchanged; a blank string clears the
     * field back to inherit. Colours are {@code #RRGGBB}; supportEmail must be
     * an email address.
     */
    public record UpdateBrandingRequest(String brandName,
                                        String primaryColor,
                                        String accentColor,
                                        String supportEmail) {
    }
}
