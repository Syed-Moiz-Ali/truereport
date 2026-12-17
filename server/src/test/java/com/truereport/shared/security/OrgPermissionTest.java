package com.truereport.shared.security;

import com.truereport.shared.error.ApiException;
import org.junit.jupiter.api.Test;

import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M2-02 org permission catalogue (module §J + FIXES.1): OWNER/ADMIN = every
 * permission (incl. BILLING_VIEW read; M4-02 adds BRANDING_VIEW +
 * BRANDING_MANAGE); AREA_MANAGER = BRANCH_OPERATE + ORG_REPORTS + the
 * read-only BRANDING_VIEW (assigned-branch scoping stays in M1-03
 * resolution); branch roles and PLATFORM_* get no org permissions.
 */
class OrgPermissionTest {

    private static CurrentUser orgUser(String roleClaim, String orgRole) {
        return new CurrentUser(UUID.randomUUID(), "org@test", roleClaim, null, null,
                UUID.randomUUID(), "ORG", orgRole, Set.of());
    }

    private static CurrentUser workshopUser(String roleClaim) {
        UUID workshop = UUID.randomUUID();
        return new CurrentUser(UUID.randomUUID(), "ws@test", roleClaim, workshop, null,
                UUID.randomUUID(), "WORKSHOP", null, Set.of(workshop));
    }

    @Test
    void ownerAndAdminGetEveryOrgPermission() {
        assertEquals(Set.of(OrgPermission.values()), OrgPermission.forRole("ORG_OWNER"));
        assertEquals(Set.of(OrgPermission.values()), OrgPermission.forRole("ORG_ADMIN"));
        assertTrue(OrgPermission.forRole("ORG_ADMIN").contains(OrgPermission.BILLING_VIEW));
        assertTrue(OrgPermission.forRole("ORG_ADMIN").contains(OrgPermission.BRANDING_MANAGE));
    }

    @Test
    void areaManagerGetsBranchOperateOrgReportsAndBrandingViewOnly() {
        assertEquals(
                Set.of(OrgPermission.BRANCH_OPERATE, OrgPermission.ORG_REPORTS,
                        OrgPermission.BRANDING_VIEW),
                OrgPermission.forRole("AREA_MANAGER"));
        assertFalse(OrgPermission.forRole("AREA_MANAGER").contains(OrgPermission.BILLING_VIEW));
        assertFalse(OrgPermission.forRole("AREA_MANAGER").contains(OrgPermission.ORG_USERS));
        assertFalse(OrgPermission.forRole("AREA_MANAGER").contains(OrgPermission.ORG_TEMPLATES));
        assertFalse(OrgPermission.forRole("AREA_MANAGER").contains(OrgPermission.BRANDING_MANAGE));
    }

    @Test
    void branchAndPlatformRolesGetNoOrgPermissions() {
        for (String role : new String[] {
                "TECHNICIAN", "WORKSHOP_ADMIN",
                "PLATFORM_OWNER", "PLATFORM_BILLING", "PLATFORM_SUPPORT_RO", "PLATFORM_ADMIN",
                null, "", "UNKNOWN"}) {
            assertEquals(Set.of(), OrgPermission.forRole(role), "role=" + role);
        }
    }

    @Test
    void currentUserRequireOrgPermissionUsesExistingForbiddenShape() {
        CurrentUser areaManager = orgUser("AREA_MANAGER", "AREA_MANAGER");
        assertTrue(areaManager.hasOrgPermission(OrgPermission.BRANCH_OPERATE));
        assertTrue(areaManager.hasOrgPermission(OrgPermission.ORG_REPORTS));
        assertFalse(areaManager.hasOrgPermission(OrgPermission.BILLING_VIEW));
        areaManager.requireOrgPermission(OrgPermission.ORG_REPORTS);
        ApiException denied = assertThrows(ApiException.class,
                () -> areaManager.requireOrgPermission(OrgPermission.BILLING_VIEW));
        assertEquals("FORBIDDEN", denied.code());
    }

    @Test
    void currentUserBranchRoleClaimAloneGrantsNoOrgPermissions() {
        assertFalse(workshopUser("WORKSHOP_ADMIN").hasOrgPermission(OrgPermission.BRANCH_OPERATE));
        assertFalse(workshopUser("TECHNICIAN").hasOrgPermission(OrgPermission.ORG_REPORTS));
        CurrentUser platform = new CurrentUser(UUID.randomUUID(), "p@test", "PLATFORM_OWNER", null, null);
        assertFalse(platform.hasOrgPermission(OrgPermission.BILLING_VIEW));
    }

    @Test
    void currentUserOrgRoleClaimFallsBackWhenOrgRoleFieldMissing() {
        // Legacy-constructed users carry the org role only in the role claim.
        CurrentUser legacy = new CurrentUser(UUID.randomUUID(), "o@test", "ORG_ADMIN", null, null);
        assertTrue(legacy.hasOrgPermission(OrgPermission.BILLING_VIEW));
        assertTrue(legacy.hasOrgPermission(OrgPermission.ORG_USERS));
    }
}
