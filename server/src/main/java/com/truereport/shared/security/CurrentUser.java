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

    public CurrentUser {
        authorisedBranchIds = authorisedBranchIds == null
                ? Set.of()
                : Set.copyOf(authorisedBranchIds);
    }

    /** Legacy constructor: scope derived from role/wid, no org context. */
    public CurrentUser(UUID userId, String email, String role, UUID workshopId, UUID sessionId) {
        this(userId, email, role, workshopId, sessionId, null,
                "PLATFORM_ADMIN".equals(role) ? "PLATFORM" : (workshopId != null ? "WORKSHOP" : null),
                null,
                workshopId != null ? Set.of(workshopId) : Set.of());
    }

    public boolean isPlatformAdmin() {
        return "PLATFORM_ADMIN".equals(role);
    }

    public boolean isWorkshopAdmin() {
        return "WORKSHOP_ADMIN".equals(role);
    }

    public boolean isTechnician() {
        return "TECHNICIAN".equals(role);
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
