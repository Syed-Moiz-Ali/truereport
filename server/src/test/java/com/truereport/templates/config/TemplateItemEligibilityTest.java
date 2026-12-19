package com.truereport.templates.config;

import org.junit.jupiter.api.Test;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * TPL1-01: the scope x item-owner matrix for template inclusion. The rule
 * must never widen tenant access: a global template only pins global item
 * versions, and a tenant template only pins global + its own organisation's.
 */
class TemplateItemEligibilityTest {

    private static final UUID ORG_A = UUID.fromString("0198f0a0-0000-7000-8000-00000000000a");
    private static final UUID ORG_B = UUID.fromString("0198f0a0-0000-7000-8000-00000000000b");

    @Test
    void platformTemplateAcceptsOnlyGlobalItems() {
        assertTrue(TemplateItemEligibility.permits(
                TemplateItemEligibility.PLATFORM, null, null));
        assertFalse(TemplateItemEligibility.permits(
                TemplateItemEligibility.PLATFORM, null, ORG_A),
                "a global template must never reference tenant-private content");
        assertFalse(TemplateItemEligibility.permits(
                TemplateItemEligibility.PLATFORM, ORG_A, ORG_A),
                "even with an organisation in context, PLATFORM scope stays global-only");
    }

    @Test
    void orgTemplateAcceptsGlobalAndOwnItemsOnly() {
        assertTrue(TemplateItemEligibility.permits(TemplateItemEligibility.ORG, ORG_A, null));
        assertTrue(TemplateItemEligibility.permits(TemplateItemEligibility.ORG, ORG_A, ORG_A));
        assertFalse(TemplateItemEligibility.permits(TemplateItemEligibility.ORG, ORG_A, ORG_B),
                "cross-tenant item version is never eligible");
        assertFalse(TemplateItemEligibility.permits(TemplateItemEligibility.ORG, null, ORG_A),
                "no resolved organisation means no tenant content");
    }

    @Test
    void workshopTemplateUsesTheBranchOrganisation() {
        assertTrue(TemplateItemEligibility.permits(TemplateItemEligibility.WORKSHOP, ORG_A, null));
        assertTrue(TemplateItemEligibility.permits(TemplateItemEligibility.WORKSHOP, ORG_A, ORG_A));
        assertFalse(TemplateItemEligibility.permits(TemplateItemEligibility.WORKSHOP, ORG_A, ORG_B));
        assertFalse(TemplateItemEligibility.permits(TemplateItemEligibility.WORKSHOP, null, ORG_A));
    }

    @Test
    void unknownScopeNeverWidensTenantAccess() {
        assertTrue(TemplateItemEligibility.permits("UNKNOWN", ORG_A, null));
        assertFalse(TemplateItemEligibility.permits("UNKNOWN", ORG_A, ORG_A));
    }
}
