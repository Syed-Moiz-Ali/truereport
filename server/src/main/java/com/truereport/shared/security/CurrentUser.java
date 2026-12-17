package com.truereport.shared.security;

import com.truereport.shared.error.ApiException;

import java.util.Set;
import java.util.UUID;

/**
 * M1-03 CurrentUser v2. {@code workshopId} keeps its legacy meaning (active
 * branch, null outside WORKSHOP scope); {@code organisationId}/{@code scope}/
 * {@code orgRole} are additive. {@code authorisedBranchIds} is resolved
 * per-request by {@code CurrentUserService} (branch memberships UNION org
 * coverage); the legacy 5-arg constructor derives scope/authorised set so
 * existing call sites and tests keep compiling and behaving unchanged.
 *
 * Matcher note (M1-03): SecurityConfig/@PreAuthorize role matchers are
 * unchanged until M2 — an ORG-scope user is rejected on branch routes here
 * via workshopId()==null + authorisedBranchIds semantics, and org-role
 * WORKSHOP-scope tokens keep their role claim without gaining workshop/**
 * admission (M2 widens matchers per cross-cutting-maps Future table).
 */
public record CurrentUser(UUID userId, String email, String role, UUID workshopId, UUID sessionId,
                          UUID organisationId, String scope, String orgRole,
                          Set<UUID> authorisedBranchIds) {

    /** M5-02: role marker for an API-key principal (no user, no session). */
    public static final String API_KEY_ROLE = "API_KEY";

    public CurrentUser {
        authorisedBranchIds = authorisedBranchIds == null
                ? Set.of()
                : Set.copyOf(authorisedBranchIds);
    }

    /** Legacy constructor: scope derived from role/wid, no org context. */
    public CurrentUser(UUID userId, String email, String role, UUID workshopId, UUID sessionId) {
        this(userId, email, role, workshopId, sessionId, null,
                platformRoleOf(role) != null ? "PLATFORM" : (workshopId != null ? "WORKSHOP" : null),
                null,
                workshopId != null ? Set.of(workshopId) : Set.of());
    }

    /**
     * M2-01 effective platform sub-role (OWNER | BILLING | SUPPORT_RO) or null
     * for non-platform callers. The legacy {@code PLATFORM_ADMIN} claim maps
     * to OWNER (grace window; CurrentUserService normalizes it on resolution).
     */
    public String platformRole() {
        return platformRoleOf(role);
    }

    public static String platformRoleOf(String roleClaim) {
        if (roleClaim == null) {
            return null;
        }
        return switch (roleClaim) {
            case "PLATFORM_OWNER", "PLATFORM_ADMIN" -> "OWNER";
            case "PLATFORM_BILLING" -> "BILLING";
            case "PLATFORM_SUPPORT_RO" -> "SUPPORT_RO";
            default -> null;
        };
    }

    /** Compat shim for read paths: any platform sub-role counts as platform admin. */
    public boolean isPlatformAdmin() {
        return platformRole() != null;
    }

    /**
     * M2-01 fine-grained write gate (defence in depth behind the HTTP
     * matcher). Throws the existing forbidden shape on denial.
     */
    public void requirePlatformPermission(PlatformPermission permission) {
        if (!PlatformPermission.forRole(platformRole()).contains(permission)) {
            throw ApiException.forbidden();
        }
    }

    /**
     * M2-02 effective org role (ORG_OWNER | ORG_ADMIN | AREA_MANAGER) or
     * null. The resolved {@code orgRole} wins; legacy-constructed users
     * (5-arg constructor) carry only the role claim, so an org-role claim
     * is honoured as fallback. Branch and PLATFORM_* claims never count.
     */
    public String effectiveOrgRole() {
        if (orgRole != null) {
            return orgRole;
        }
        if ("ORG_OWNER".equals(role) || "ORG_ADMIN".equals(role) || "AREA_MANAGER".equals(role)) {
            return role;
        }
        return null;
    }

    public boolean hasOrgPermission(OrgPermission permission) {
        return OrgPermission.forRole(effectiveOrgRole()).contains(permission);
    }

    /**
     * M2-02 fine-grained org gate. Throws the existing forbidden shape on
     * denial. Note this is an org-role check only: branch scoping for
     * AREA_MANAGER stays with {@link #requireBranch} / M1-03 resolution.
     */
    public void requireOrgPermission(OrgPermission permission) {
        if (!hasOrgPermission(permission)) {
            throw ApiException.forbidden();
        }
    }

    public boolean isWorkshopAdmin() {
        return "WORKSHOP_ADMIN".equals(role);
    }

    public boolean isTechnician() {
        return "TECHNICIAN".equals(role);
    }

    /**
     * M5-02: true for a service principal authenticated by an API key. Such a
     * caller has no user or session; its access is limited by the key's
     * scopes and branch binding, never by user roles.
     */
    public boolean isApiKey() {
        return API_KEY_ROLE.equals(role);
    }

    /**
     * Branch-access check for future org-aware call sites (M1-03 adds the
     * helper; existing services keep their workshopId() checks until M2).
     * Platform admins pass (platform oversight is gated by role matchers on
     * platform endpoints, not here); everyone else must cover the branch via
     * branch membership or org coverage. Neutral 404 on denial.
     */
    public void requireBranch(UUID branchId) {
        if (isPlatformAdmin()) {
            return;
        }
        if (branchId == null || !authorisedBranchIds.contains(branchId)) {
            throw ApiException.notFound();
        }
    }

    /** Active organisation for ORG/WORKSHOP scopes; 403 when there is none. */
    public UUID requireOrg() {
        if (organisationId == null) {
            throw ApiException.forbidden();
        }
        return organisationId;
    }
}
