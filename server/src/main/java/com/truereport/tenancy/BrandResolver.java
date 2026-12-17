package com.truereport.tenancy;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

/**
 * M4-05: resolves the organisation brand behind any public artefact
 * (M4-white-label §C: brand comes from the job's organisation at render
 * time).
 *
 * <p>The organisation is always derived server-side - from the job's
 * workshop, the delivery request's workshop or the organisation owning a
 * public link - never from a request parameter. Missing organisations, a
 * workshop without an organisation, invalid stored colours or an unreadable
 * logo all resolve to the platform defaults instead of failing: a public
 * report must never break because of branding (§G.2, decision #9).
 */
@Service
public class BrandResolver {

    private final OrganisationRepository organisations;
    private final WorkshopRepository workshops;
    private final BrandAssetService logos;

    public BrandResolver(OrganisationRepository organisations, WorkshopRepository workshops,
                         BrandAssetService logos) {
        this.organisations = organisations;
        this.workshops = workshops;
        this.logos = logos;
    }

    @Transactional(readOnly = true)
    public BrandProfile forOrganisation(UUID organisationId) {
        if (organisationId == null) {
            return BrandProfile.platformDefault();
        }
        return organisations.findById(organisationId)
                .map(this::profile)
                .orElseGet(BrandProfile::platformDefault);
    }

    @Transactional(readOnly = true)
    public BrandProfile forWorkshop(UUID workshopId) {
        if (workshopId == null) {
            return BrandProfile.platformDefault();
        }
        UUID organisationId = workshops.findById(workshopId)
                .map(Workshop::getOrganisationId)
                .orElse(null);
        return forOrganisation(organisationId);
    }

    /** Platform job rows carry the workshop id as a string. */
    public BrandProfile forWorkshop(String workshopId) {
        if (workshopId == null || workshopId.isBlank()) {
            return BrandProfile.platformDefault();
        }
        try {
            return forWorkshop(UUID.fromString(workshopId.trim()));
        } catch (IllegalArgumentException notAnId) {
            return BrandProfile.platformDefault();
        }
    }

    /**
     * Public pre-login resolution by organisation slug (§F). Unknown, blank
     * or malformed slugs return the platform defaults, never an error - the
     * endpoint must not leak whether an organisation exists.
     */
    @Transactional(readOnly = true)
    public BrandProfile forSlug(String slug) {
        if (slug == null || slug.isBlank()) {
            return BrandProfile.platformDefault();
        }
        return organisations.findBySlug(slug.trim())
                .map(this::profile)
                .orElseGet(BrandProfile::platformDefault);
    }

    private BrandProfile profile(Organisation organisation) {
        byte[] logoBytes = null;
        String logoMime = null;
        if (organisation.getLogoKey() != null && !organisation.getLogoKey().isBlank()) {
            try {
                BrandAssetService.BrandLogo logo =
                        logos.readLogo(organisation.getId()).orElse(null);
                if (logo != null) {
                    logoBytes = logo.content();
                    logoMime = logo.contentType();
                }
            } catch (RuntimeException unreadable) {
                // A missing or corrupt logo degrades to "no logo", never to a
                // failed public report.
            }
        }
        return new BrandProfile(
                BrandProfile.name(organisation.getBrandName()),
                BrandProfile.color(organisation.getPrimaryColor(),
                        OrgBrandingService.DEFAULT_PRIMARY_COLOR),
                BrandProfile.color(organisation.getAccentColor(),
                        OrgBrandingService.DEFAULT_ACCENT_COLOR),
                organisation.getSupportEmail(),
                organisation.getSlug(),
                logoBytes,
                logoMime);
    }
}
