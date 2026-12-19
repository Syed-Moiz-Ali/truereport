package com.truereport.templates;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import org.junit.jupiter.api.Test;

import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * TPL1-02: executable copy of the Q139 governance matrix, one row per scope.
 * The ORGANISATION row has no endpoint yet (TPL2-01 adds the ORG template
 * scope) - it is pinned here against the M2 permission catalogue so the
 * decision cannot silently drift before that card wires it.
 */
class TemplatePublishGovernanceTest {

    private static CurrentUser platform(String role) {
        return new CurrentUser(UUID.randomUUID(), "platform@truereport.test", role, null, null);
    }

    private static CurrentUser orgMember(String orgRole) {
        return new CurrentUser(UUID.randomUUID(), "org@truereport.test", orgRole, null, null,
                UUID.randomUUID(), "ORG", orgRole, Set.of());
    }

    private static CurrentUser branchMember(String role, UUID workshopId) {
        return new CurrentUser(UUID.randomUUID(), "branch@truereport.test", role,
                workshopId, null, UUID.randomUUID(), "WORKSHOP", null, Set.of());
    }

    @Test
    void platformOwnerMayPublishGlobalTemplatesDirectly() {
        assertTrue(TemplatePublishGovernance.permits(
                TemplatePublishGovernance.Scope.PLATFORM, platform("PLATFORM_OWNER")));
        assertTrue(TemplatePublishGovernance.permits(
                        TemplatePublishGovernance.Scope.PLATFORM, platform("PLATFORM_ADMIN")),
                "legacy PLATFORM_ADMIN claim maps to OWNER");
    }

    @Test
    void platformBillingAndSupportMayNeverPublish() {
        for (String role : Set.of("PLATFORM_BILLING", "PLATFORM_SUPPORT_RO")) {
            CurrentUser actor = platform(role);
            assertFalse(TemplatePublishGovernance.permits(
                    TemplatePublishGovernance.Scope.PLATFORM, actor), role);
            ApiException error = assertThrows(ApiException.class,
                    () -> TemplatePublishGovernance.require(
                            TemplatePublishGovernance.Scope.PLATFORM, actor));
            assertEquals(403, error.status().value(), role);
            assertEquals("FORBIDDEN", error.code(), role);
        }
    }

    @Test
    void platformScopeDoesNotAdmitTenantRoles() {
        UUID workshopId = UUID.randomUUID();
        for (CurrentUser actor : Set.of(
                orgMember("ORG_OWNER"),
                branchMember("WORKSHOP_ADMIN", workshopId),
                branchMember("TECHNICIAN", workshopId))) {
            assertFalse(TemplatePublishGovernance.permits(
                    TemplatePublishGovernance.Scope.PLATFORM, actor), actor.role());
        }
    }

    @Test
    void organisationOwnerAndAdminMayPublishOrgTemplates() {
        assertTrue(TemplatePublishGovernance.permits(
                TemplatePublishGovernance.Scope.ORGANISATION, orgMember("ORG_OWNER")));
        assertTrue(TemplatePublishGovernance.permits(
                TemplatePublishGovernance.Scope.ORGANISATION, orgMember("ORG_ADMIN")));
        assertFalse(TemplatePublishGovernance.permits(
                        TemplatePublishGovernance.Scope.ORGANISATION, orgMember("AREA_MANAGER")),
                "Q142 default: area manager is read-only");
        assertFalse(TemplatePublishGovernance.permits(
                        TemplatePublishGovernance.Scope.ORGANISATION,
                        branchMember("WORKSHOP_ADMIN", UUID.randomUUID())),
                "a branch admin is not an org template publisher");
        assertFalse(TemplatePublishGovernance.permits(
                        TemplatePublishGovernance.Scope.ORGANISATION, platform("PLATFORM_OWNER")),
                "platform authority goes through PlatformPermission, not OrgPermission");
    }

    @Test
    void branchAdminMayPublishBranchTemplatesButTechniciansNever() {
        UUID workshopId = UUID.randomUUID();
        assertTrue(TemplatePublishGovernance.permits(
                TemplatePublishGovernance.Scope.BRANCH,
                branchMember("WORKSHOP_ADMIN", workshopId)));
        assertFalse(TemplatePublishGovernance.permits(
                        TemplatePublishGovernance.Scope.BRANCH,
                        branchMember("WORKSHOP_ADMIN", null)),
                "a branch admin without an active branch cannot publish");
        assertFalse(TemplatePublishGovernance.permits(
                TemplatePublishGovernance.Scope.BRANCH,
                branchMember("TECHNICIAN", workshopId)));
        assertFalse(TemplatePublishGovernance.permits(
                TemplatePublishGovernance.Scope.BRANCH, orgMember("ORG_OWNER")));
    }

    @Test
    void nullInputsAreDeniedNotGuessed() {
        assertFalse(TemplatePublishGovernance.permits(null, platform("PLATFORM_OWNER")));
        assertFalse(TemplatePublishGovernance.permits(
                TemplatePublishGovernance.Scope.PLATFORM, null));
    }
}
