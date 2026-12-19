package com.truereport.shared.security;

import java.util.Set;

/**
 * M2-02 org permission catalogue (module §J matrix + FIXES.1, normative).
 * No DB permission tables: roles are few and change means a release.
 * Services call {@link CurrentUser#requireOrgPermission} for fine grain;
 * permission alone never widens branch access — AREA_MANAGER coverage is
 * still limited to assigned branches by the M1-03 resolution in
 * {@code CurrentUserService} / {@code CurrentUser#requireBranch}.
 *
 * <p>Role keys are org-role strings ({@code ORG_OWNER | ORG_ADMIN |
 * AREA_MANAGER}). Branch roles (TECHNICIAN, WORKSHOP_ADMIN) and every
 * {@code PLATFORM_*} role get no org permissions — platform authority
 * goes through {@link PlatformPermission} instead.
 */
public enum OrgPermission {
    BRANCH_OPERATE,
    ORG_USERS,
    ORG_TEMPLATES,
    ORG_REPORTS,
    BILLING_VIEW,
    /**
     * M4-02: read the organisation brand profile (M4-white-label §F: OWNER and
     * ADMIN read; AREA_MANAGER sees the inherited values read-only).
     */
    BRANDING_VIEW,
    /**
     * M4-02: edit the brand profile and logo. §F limits writes to ORG_OWNER
     * and ORG_ADMIN, so AREA_MANAGER (and branch roles) never hold it.
     */
    BRANDING_MANAGE,
    /**
     * M5-02: manage organisation API keys (create/list/revoke).
     * M5-enterprise §J grants it to ORG_OWNER and ORG_ADMIN only.
     */
    API_KEYS_MANAGE,
    /**
     * M5-04: manage organisation outbound webhook subscriptions
     * (create/list/deactivate/test ping, delivery log).
     * M5-enterprise §J grants it to ORG_OWNER and ORG_ADMIN only.
     */
    WEBHOOKS_MANAGE,
    /**
     * O5-01: manage the organisation's own option sets (create, edit,
     * retire, values). Platform-global sets stay platform-only, so this
     * never widens to them. ORG_OWNER and ORG_ADMIN only (§18 ownership).
     */
    ORG_OPTION_SETS,
    /**
     * C6-01: manage the organisation's own master-content categories and
     * items (create, edit, duplicate-to-customize, publish). Platform-global
     * content stays platform-only, so this never widens to it. ORG_OWNER and
     * ORG_ADMIN only, mirroring O5's option-set ownership.
     */
    ORG_MASTER_CONTENT;

    private static final Set<OrgPermission> OWNER_ADMIN_PERMISSIONS = Set.of(values());

    private static final Set<OrgPermission> AREA_MANAGER_PERMISSIONS = Set.of(
            BRANCH_OPERATE, ORG_REPORTS, BRANDING_VIEW);

    public static Set<OrgPermission> forRole(String orgRole) {
        if (orgRole == null) {
            return Set.of();
        }
        return switch (orgRole) {
            case "ORG_OWNER", "ORG_ADMIN" -> OWNER_ADMIN_PERMISSIONS;
            case "AREA_MANAGER" -> AREA_MANAGER_PERMISSIONS;
            default -> Set.of();
        };
    }
}
