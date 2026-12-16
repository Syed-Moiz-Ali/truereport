package com.truereport.shared.security;

import java.util.Set;

/**
 * M2-01 platform permission catalogue (module §J matrix, normative). No DB
 * permission tables: roles are few and change means a release. The HTTP
 * matcher in {@code SecurityConfig} is the coarse gate; services call
 * {@link CurrentUser#requirePlatformPermission} for fine grain (defence in
 * depth, same 403 shape).
 *
 * <p>Role keys are the sub-role strings carried by the JWT role claim suffix
 * / {@code users.platform_role} (OWNER | BILLING | SUPPORT_RO). BILLING's
 * ORG_MANAGE covers suspend/reactivate scope only (M3 endpoints); the
 * SecurityConfig matcher still blocks every non-GET {@code /platform/**}
 * request for BILLING until those endpoints exist under
 * {@code /platform/billing/**}.
 */
public enum PlatformPermission {
    ORG_MANAGE,
    MASTER_WRITE,
    GOVERNANCE_WRITE,
    TRANSLATION_WRITE,
    REFERENCE_WRITE,
    AUDIT_READ,
    BILLING_WRITE,
    SUPPORT_READ;

    private static final Set<PlatformPermission> OWNER_PERMISSIONS = Set.of(values());

    private static final Set<PlatformPermission> BILLING_PERMISSIONS = Set.of(
            ORG_MANAGE, AUDIT_READ, BILLING_WRITE, SUPPORT_READ);

    private static final Set<PlatformPermission> SUPPORT_RO_PERMISSIONS = Set.of(
            AUDIT_READ, SUPPORT_READ);

    public static Set<PlatformPermission> forRole(String platformRole) {
        if (platformRole == null) {
            return Set.of();
        }
        return switch (platformRole) {
            case "OWNER" -> OWNER_PERMISSIONS;
            case "BILLING" -> BILLING_PERMISSIONS;
            case "SUPPORT_RO" -> SUPPORT_RO_PERMISSIONS;
            default -> Set.of();
        };
    }
}
