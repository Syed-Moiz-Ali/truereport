package com.truereport.templates.config;

import java.util.UUID;

/**
 * TPL1-01: one ownership rule for item versions included in any template
 * scope (brief §13/§14; {@code templates-redesign.md} §G.2).
 *
 * <ul>
 *   <li>PLATFORM template: platform-global item versions only - a global
 *       template must never reference tenant-private content, because every
 *       tenant executes it and would otherwise see another tenant's item.</li>
 *   <li>ORG / WORKSHOP template: platform-global item versions plus item
 *       versions owned by the template's own organisation (a branch template
 *       inherits its tenant through the workshop's organisation). Another
 *       tenant's item version is never eligible, and a tenant scope with no
 *       resolved organisation gets no tenant content at all.</li>
 * </ul>
 *
 * <p>Published-version eligibility (a PUBLISHED version of a PUBLISHED item)
 * stays with {@code MasterContentService.publishedItem}; this class decides
 * only the ownership dimension, so both checks together are the full
 * inclusion rule. TPL2-01 reuses it for ORGANISATION templates
 * ({@code WorkshopTemplateService} maps the stored scope to {@link #ORG}).</p>
 */
public final class TemplateItemEligibility {

    public static final String PLATFORM = "PLATFORM";
    public static final String ORG = "ORG";
    public static final String WORKSHOP = "WORKSHOP";

    private TemplateItemEligibility() {
    }

    public static boolean permits(String templateScope, UUID templateOrganisationId,
                                  UUID itemOrganisationId) {
        if (itemOrganisationId == null) {
            return true; // platform-global content is shared with every scope
        }
        if (templateOrganisationId == null) {
            return false;
        }
        return switch (templateScope == null ? "" : templateScope) {
            case ORG, WORKSHOP -> templateOrganisationId.equals(itemOrganisationId);
            default -> false; // PLATFORM and unknown scopes never take tenant content
        };
    }
}
