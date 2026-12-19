package com.truereport.masterdata.config;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.OrgPermission;
import com.truereport.shared.security.PlatformPermission;

import java.util.UUID;

/**
 * C6-01 ownership rules for master content (categories/items), mirroring
 * O5-01 option sets (§18 of the O redesign, §23 of the C redesign):
 *
 * <ul>
 *   <li>{@code organisation_id NULL} = platform-global content, writable by
 *       platform admins with MASTER_WRITE;</li>
 *   <li>a tenant sees global content plus its own organisation's content
 *       (another organisation's id is a neutral 404);</li>
 *   <li>tenant-owned content is writable only by that organisation's
 *       OWNER/ADMIN ({@link OrgPermission#ORG_MASTER_CONTENT}) - platform
 *       admins can read it for oversight but never edit it;</li>
 *   <li>the owning organisation always comes from the session, never from a
 *       request body.</li>
 * </ul>
 */
public final class MasterContentOwnership {

    private MasterContentOwnership() {
    }

    public static boolean isPlatformCaller(CurrentUser actor) {
        return actor != null && actor.platformRole() != null;
    }

    /** Platform sees every scope; a tenant sees global plus its own organisation. */
    public static boolean isVisible(UUID ownerOrganisationId, CurrentUser actor) {
        if (ownerOrganisationId == null) {
            return true;
        }
        if (isPlatformCaller(actor)) {
            return true;
        }
        return actor != null && ownerOrganisationId.equals(actor.organisationId());
    }

    public static boolean isVisible(String ownerOrganisationId, CurrentUser actor) {
        return isVisible(owner(ownerOrganisationId), actor);
    }

    public static void requireVisible(UUID ownerOrganisationId, CurrentUser actor) {
        if (!isVisible(ownerOrganisationId, actor)) {
            throw ApiException.notFound();
        }
    }

    public static void requireVisible(String ownerOrganisationId, CurrentUser actor) {
        requireVisible(owner(ownerOrganisationId), actor);
    }

    /**
     * Write rule: global content stays platform-OWNER only; tenant content is
     * writable only by its organisation's OWNER/ADMIN. Visibility is checked
     * first, so a cross-tenant id is a neutral 404 and a tenant touching
     * global content gets the plain 403.
     */
    public static void requireWrite(CurrentUser actor, UUID ownerOrganisationId) {
        requireVisible(ownerOrganisationId, actor);
        if (ownerOrganisationId == null) {
            actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
            return;
        }
        if (actor == null || !ownerOrganisationId.equals(actor.organisationId())) {
            throw ApiException.forbidden();
        }
        actor.requireOrgPermission(OrgPermission.ORG_MASTER_CONTENT);
    }

    /** Create owner: the session organisation for tenants, NULL for platform. */
    public static UUID createOwner(CurrentUser actor) {
        if (isPlatformCaller(actor)) {
            actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
            return null;
        }
        actor.requireOrgPermission(OrgPermission.ORG_MASTER_CONTENT);
        return actor.requireOrg();
    }

    public static UUID owner(String organisationId) {
        return organisationId == null || organisationId.isBlank()
                ? null : UUID.fromString(organisationId);
    }
}
