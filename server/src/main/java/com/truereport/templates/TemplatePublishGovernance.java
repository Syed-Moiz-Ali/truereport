package com.truereport.templates;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.OrgPermission;

/**
 * TPL1-02 decision record for Q139 (founder blanket approval of the enterprise
 * plans, 2026-12-16): who may publish a template, per scope. The prose decision
 * lives in {@code docs/enterprise-plan/00-decisions.md} and
 * {@code templates-redesign.md} §C.7; this class is its executable copy.
 *
 * <ul>
 *   <li><b>PLATFORM</b> (global templates): {@code PLATFORM_OWNER} publishes
 *       directly - a single owner is enough, no second checker. {@code
 *       PLATFORM_BILLING} / {@code PLATFORM_SUPPORT_RO} never publish: they are
 *       not content roles (M2 §J grants them neither {@code MASTER_WRITE} nor
 *       {@code GOVERNANCE_WRITE}), so there is no request-approval route they
 *       could use. The retained change-request tables/endpoints serve rows
 *       created before this decision (legacy {@code PENDING_APPROVAL} versions
 *       stay approvable/rejectable); {@code publish} no longer creates them.</li>
 *   <li><b>ORGANISATION</b>: {@code ORG_OWNER} / {@code ORG_ADMIN} publish via
 *       {@link OrgPermission#ORG_TEMPLATES}; {@code AREA_MANAGER} never (Q142
 *       default read-only). No ORG template scope exists yet (V146 CHECK is
 *       PLATFORM/WORKSHOP, TPL2-01 adds it), so this row is encoded and tested
 *       here but has no endpoint to guard until TPL2-01 wires it.</li>
 *   <li><b>BRANCH</b>: {@code WORKSHOP_ADMIN} publishes (already enforced by
 *       {@code WorkshopTemplateController}'s {@code hasRole('WORKSHOP_ADMIN')}
 *       matcher and {@code WorkshopTemplateService.requireWorkshopAdmin});
 *       technicians never.</li>
 * </ul>
 *
 * <p>Two status axes stay separate (TPL0-AUDIT A3): template status
 * ({@code DRAFT/ACTIVE/RETIRED}) is not version status
 * ({@code DRAFT/PENDING_APPROVAL/PUBLISHED/RETIRED}). Publishing acts on the
 * version axis and then sets the template axis ACTIVE - it never merges the
 * two lists.
 */
public final class TemplatePublishGovernance {

    /** Ownership scope of the template being published (templates-redesign §C.1). */
    public enum Scope {
        PLATFORM,
        ORGANISATION,
        BRANCH
    }

    /**
     * Q139 matrix: may {@code actor} publish a template of {@code scope}
     * directly? Denied rows are 403, never a silent downgrade.
     */
    public static boolean permits(Scope scope, CurrentUser actor) {
        if (scope == null || actor == null) {
            return false;
        }
        return switch (scope) {
            case PLATFORM -> "OWNER".equals(actor.platformRole());
            case ORGANISATION -> actor.hasOrgPermission(OrgPermission.ORG_TEMPLATES);
            case BRANCH -> actor.isWorkshopAdmin() && actor.workshopId() != null;
        };
    }

    /** Throws the standard 403 problem when the Q139 matrix denies the actor. */
    public static void require(Scope scope, CurrentUser actor) {
        if (!permits(scope, actor)) {
            throw ApiException.forbidden();
        }
    }

    private TemplatePublishGovernance() {
    }
}
