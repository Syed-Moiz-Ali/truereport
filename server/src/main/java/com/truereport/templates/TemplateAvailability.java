package com.truereport.templates;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.uuid.UuidBinaryConverter;

import java.util.UUID;

/**
 * TPL2-01: the single server-side availability predicate for templates
 * ({@code templates-redesign.md} §C.1/§C.2, §G.1).
 *
 * <p>Ownership is a three-scope matrix over {@code platform_templates}:</p>
 * <ul>
 *   <li>{@code PLATFORM} - global, readable by every caller, read-only to
 *       tenants;</li>
 *   <li>{@code ORGANISATION} - owned by one organisation, visible to all of
 *       its branches, writable only by its ORG_OWNER/ORG_ADMIN
 *       ({@code OrgPermission.ORG_TEMPLATES});</li>
 *   <li>{@code WORKSHOP} - private to one branch, visible only to that
 *       branch.</li>
 * </ul>
 *
 * <p>Every query that reads templates reuses the fragments below instead of
 * repeating the rule: {@link #OWNER_SQL} is read visibility,
 * {@link #PUBLISHED_VERSION_SQL} is the version-axis availability rule, and
 * {@link #AVAILABLE_SQL} is their conjunction for consumption paths
 * (technician picker, job template pin, published-version pickers). Platform
 * callers see every scope (oversight only - write rules stay in the owning
 * service); a caller with no organisation never sees ORGANISATION rows and a
 * caller with no branch never sees WORKSHOP rows.</p>
 *
 * <p>The SQL fragments expect {@code platform_templates} aliased as {@code t}
 * and (for the version rule) {@code platform_template_versions} as
 * {@code v}. Bind {@link #ownerArgs(UUID, UUID)} in order.</p>
 */
public final class TemplateAvailability {

    public static final String PLATFORM = "PLATFORM";
    public static final String ORGANISATION = "ORGANISATION";
    public static final String WORKSHOP = "WORKSHOP";

    /**
     * Read visibility by ownership. Args: caller organisation (BINARY(16)),
     * caller branch id (VARCHAR).
     */
    public static final String OWNER_SQL =
            "(t.scope = 'PLATFORM'"
                    + " OR (t.scope = 'ORGANISATION' AND t.organisation_id = ?)"
                    + " OR (t.scope = 'WORKSHOP' AND t.workshop_id = ?))";

    /**
     * Version-axis rule (TPL0-AUDIT A3): the template is ACTIVE and the joined
     * version is its current PUBLISHED one. The NULL current pointer keeps
     * legacy rows that predate the pointer readable.
     */
    public static final String PUBLISHED_VERSION_SQL =
            "(t.status = 'ACTIVE' AND v.status = 'PUBLISHED'"
                    + " AND (t.current_published_version_id IS NULL"
                    + " OR t.current_published_version_id = v.id))";

    /** Consumption availability: visible ownership AND a published current version. */
    public static final String AVAILABLE_SQL = OWNER_SQL + " AND " + PUBLISHED_VERSION_SQL;

    /**
     * Template-level version of {@link #PUBLISHED_VERSION_SQL} for queries that
     * do not join a version row.
     */
    public static final String AVAILABLE_TEMPLATE_SQL =
            "(t.status = 'ACTIVE' AND t.current_published_version_id IS NOT NULL)";

    /**
     * The nil UUID can never own a template ({@code organisation_id} is an FK to
     * a real organisation and ids are UUIDv7), so it is the "no organisation"
     * bind that keeps the predicate a single SQL string.
     */
    private static final byte[] NO_ORGANISATION = new byte[16];

    private TemplateAvailability() {
    }

    /** Binds for {@link #OWNER_SQL} / {@link #AVAILABLE_SQL} in order. */
    public static Object[] ownerArgs(UUID organisationId, UUID workshopId) {
        return new Object[] {orgArg(organisationId), workshopArg(workshopId)};
    }

    /** Organisation bind for {@link #OWNER_SQL}: nil UUID when the caller has none. */
    public static Object orgArg(UUID organisationId) {
        return organisationId == null ? NO_ORGANISATION
                : UuidBinaryConverter.toBytes(organisationId);
    }

    /** Branch bind for {@link #OWNER_SQL}: empty string when the caller has none. */
    public static Object workshopArg(UUID workshopId) {
        return workshopId == null ? "" : workshopId.toString();
    }

    /** Branch bind for call sites that already hold the id as a string. */
    public static Object workshopArg(String workshopId) {
        return workshopId == null ? "" : workshopId;
    }

    /**
     * Java twin of {@link #OWNER_SQL} for service-level checks: platform
     * callers see every scope, a tenant sees global plus its own organisation,
     * and branch rows only for its own branch.
     */
    public static boolean isVisible(String scope, UUID templateOrganisationId,
                                    UUID templateWorkshopId, CurrentUser caller) {
        if (caller == null) {
            return false;
        }
        if (caller.platformRole() != null) {
            return true;
        }
        return switch (scope == null ? "" : scope) {
            case PLATFORM -> true;
            case ORGANISATION -> caller.organisationId() != null
                    && caller.organisationId().equals(templateOrganisationId);
            case WORKSHOP -> caller.workshopId() != null
                    && caller.workshopId().equals(templateWorkshopId);
            default -> false;
        };
    }

    /** Neutral 404 for an invisible scope (never reveals another tenant's row). */
    public static void requireVisible(String scope, UUID templateOrganisationId,
                                      UUID templateWorkshopId, CurrentUser caller) {
        if (!isVisible(scope, templateOrganisationId, templateWorkshopId, caller)) {
            throw ApiException.notFound();
        }
    }
}
