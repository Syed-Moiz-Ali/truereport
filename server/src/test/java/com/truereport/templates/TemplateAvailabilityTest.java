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
 * TPL2-01 availability matrix (Java twin of the single SQL predicate): platform
 * templates are visible to every branch, organisation templates to every
 * branch of that organisation only, branch templates to their own branch only,
 * and a platform caller sees every scope for oversight.
 */
class TemplateAvailabilityTest {

    private static final UUID ORG_A = UUID.fromString("0198f0a0-0000-7000-8000-00000000000a");
    private static final UUID ORG_B = UUID.fromString("0198f0a0-0000-7000-8000-00000000000b");
    private static final UUID BRANCH_A = UUID.fromString("0198f0a0-0000-7000-8000-0000000000a1");
    private static final UUID BRANCH_B = UUID.fromString("0198f0a0-0000-7000-8000-0000000000b1");

    private static final CurrentUser BRANCH_A_ADMIN = new CurrentUser(
            UUID.randomUUID(), "branch.a@test", "WORKSHOP_ADMIN", BRANCH_A, null,
            ORG_A, "WORKSHOP", null, Set.of(BRANCH_A));
    private static final CurrentUser BRANCH_B_ADMIN = new CurrentUser(
            UUID.randomUUID(), "branch.b@test", "WORKSHOP_ADMIN", BRANCH_B, null,
            ORG_B, "WORKSHOP", null, Set.of(BRANCH_B));
    private static final CurrentUser ORG_A_ADMIN = new CurrentUser(
            UUID.randomUUID(), "org.a@test", "ORG_ADMIN", null, null,
            ORG_A, "ORG", "ORG_ADMIN", Set.of());
    private static final CurrentUser ORG_B_ADMIN = new CurrentUser(
            UUID.randomUUID(), "org.b@test", "ORG_ADMIN", null, null,
            ORG_B, "ORG", "ORG_ADMIN", Set.of());
    private static final CurrentUser PLATFORM_OWNER = new CurrentUser(
            UUID.randomUUID(), "owner@test", "PLATFORM_OWNER", null, null);

    @Test
    void platformTemplateIsVisibleToEveryScope() {
        assertTrue(TemplateAvailability.isVisible(
                TemplateAvailability.PLATFORM, null, null, BRANCH_A_ADMIN));
        assertTrue(TemplateAvailability.isVisible(
                TemplateAvailability.PLATFORM, null, null, ORG_B_ADMIN));
        assertTrue(TemplateAvailability.isVisible(
                TemplateAvailability.PLATFORM, null, null, PLATFORM_OWNER));
    }

    @Test
    void organisationTemplateIsVisibleToItsOrganisationOnly() {
        assertTrue(TemplateAvailability.isVisible(
                TemplateAvailability.ORGANISATION, ORG_A, null, ORG_A_ADMIN));
        assertTrue(TemplateAvailability.isVisible(
                TemplateAvailability.ORGANISATION, ORG_A, null, BRANCH_A_ADMIN),
                "every branch of the owning organisation sees it");
        assertFalse(TemplateAvailability.isVisible(
                TemplateAvailability.ORGANISATION, ORG_A, null, ORG_B_ADMIN));
        assertFalse(TemplateAvailability.isVisible(
                TemplateAvailability.ORGANISATION, ORG_A, null, BRANCH_B_ADMIN),
                "another organisation's branch never sees it");
    }

    @Test
    void branchTemplateIsVisibleOnlyToItsBranch() {
        assertTrue(TemplateAvailability.isVisible(
                TemplateAvailability.WORKSHOP, ORG_A, BRANCH_A, BRANCH_A_ADMIN));
        assertFalse(TemplateAvailability.isVisible(
                TemplateAvailability.WORKSHOP, ORG_A, BRANCH_A, BRANCH_B_ADMIN));
        assertFalse(TemplateAvailability.isVisible(
                TemplateAvailability.WORKSHOP, ORG_A, BRANCH_A, ORG_A_ADMIN),
                "an org caller has no branch context");
    }

    @Test
    void platformCallerSeesEveryScope() {
        assertTrue(TemplateAvailability.isVisible(
                TemplateAvailability.WORKSHOP, ORG_A, BRANCH_A, PLATFORM_OWNER));
        assertTrue(TemplateAvailability.isVisible(
                TemplateAvailability.ORGANISATION, ORG_B, null, PLATFORM_OWNER));
    }

    @Test
    void unknownScopeAndAnonymousCallerAreHidden() {
        assertFalse(TemplateAvailability.isVisible("SOMETHING", ORG_A, BRANCH_A, ORG_A_ADMIN));
        assertFalse(TemplateAvailability.isVisible(
                TemplateAvailability.PLATFORM, null, null, null));
    }

    @Test
    void invisibleScopeIsANeutralNotFound() {
        assertEquals(404, assertThrows(ApiException.class,
                () -> TemplateAvailability.requireVisible(
                        TemplateAvailability.ORGANISATION, ORG_A, null, ORG_B_ADMIN))
                .status().value());
    }
}
