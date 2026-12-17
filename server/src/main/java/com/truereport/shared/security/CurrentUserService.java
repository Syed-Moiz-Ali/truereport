package com.truereport.shared.security;

import com.truereport.identity.RefreshToken;
import com.truereport.identity.RefreshTokenRepository;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.identity.ApiKeyPrincipal;
import com.truereport.shared.error.ApiException;
import com.truereport.tenancy.OrganisationMembership;
import com.truereport.tenancy.OrganisationMembershipBranchRepository;
import com.truereport.tenancy.OrganisationMembershipRepository;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * M1-03 per-request scope resolution. Order: user ACTIVE → session ACTIVE →
 * scope resolution (PLATFORM | ORG | WORKSHOP; legacy wid-only tokens derive
 * WORKSHOP with oid = workshop.organisation_id). New tokens must also match
 * the selection stored on the refresh-token row, else 401
 * (AUTH_SESSION_INACTIVE). Suspended (DISABLED) organisations fail every
 * scope (public links are unaffected — they never pass through here).
 *
 * Role-claim rule: WORKSHOP → branch role when a branch membership exists,
 * else the covering org role; ORG → org role for the selected org (oid=null
 * multi-org → highest-privilege org role). Matcher widening for org roles
 * on branch routes (@PreAuthorize / SecurityConfig) is M2 scope — unchanged
 * here, so ORG tokens are rejected on branch routes (§G.2 strictness).
 */
@Service
public class CurrentUserService {

    public record AccessibleBranch(UUID workshopId, UUID organisationId, String branchRole, String orgRole) {
    }

    private static final Set<String> SCOPES = Set.of("PLATFORM", "ORG", "WORKSHOP");

    private final UserRepository users;
    private final WorkshopMembershipRepository memberships;
    private final WorkshopRepository workshops;
    private final RefreshTokenRepository sessions;
    private final JwtProperties properties;
    private final OrganisationRepository organisations;
    private final OrganisationMembershipRepository orgMemberships;
    private final OrganisationMembershipBranchRepository orgBranches;

    public CurrentUserService(
            UserRepository users,
            WorkshopMembershipRepository memberships,
            WorkshopRepository workshops,
            RefreshTokenRepository sessions,
            JwtProperties properties,
            OrganisationRepository organisations,
            OrganisationMembershipRepository orgMemberships,
            OrganisationMembershipBranchRepository orgBranches) {
        this.users = users;
        this.memberships = memberships;
        this.workshops = workshops;
        this.sessions = sessions;
        this.properties = properties;
        this.organisations = organisations;
        this.orgMemberships = orgMemberships;
        this.orgBranches = orgBranches;
    }

    @Transactional(readOnly = true)
    public CurrentUser require(JwtAuthenticationToken authentication) {
        var jwt = authentication.getToken();
        if (!"access".equals(jwt.getClaimAsString("purpose"))
                || !jwt.getAudience().contains(properties.audience())) throw invalid();
        try {
            UUID userId = UUID.fromString(jwt.getClaimAsString("uid"));
            String role = jwt.getClaimAsString("role");
            String wid = jwt.getClaimAsString("wid");
            UUID workshopId = wid == null ? null : UUID.fromString(wid);
            String oidClaim = jwt.getClaimAsString("oid");
            UUID organisationId = oidClaim == null ? null : UUID.fromString(oidClaim);
            String scopeClaim = jwt.getClaimAsString("scope");
            UUID sessionId = UUID.fromString(jwt.getClaimAsString("sid"));
            User user =
                    users.findById(userId)
                            .filter(value -> value.getStatus() == UserStatus.ACTIVE)
                            .orElseThrow(CurrentUserService::invalid);
            RefreshToken session = sessions.findById(sessionId)
                    .filter(value ->
                            value.getUserId().equals(userId)
                                    && value.isActive(
                                            java.time.LocalDateTime.now(java.time.ZoneOffset.UTC)))
                    .orElseThrow(CurrentUserService::invalid);

            boolean legacy = scopeClaim == null;
            String scope;
            if (legacy) {
                // M2-01: legacy tokens carry PLATFORM_ADMIN (or a sub-role claim
                // issued via the 5-arg shim); any PLATFORM_* claim is platform.
                if (CurrentUser.platformRoleOf(role) != null && workshopId == null) {
                    scope = "PLATFORM";
                } else if (workshopId != null && CurrentUser.platformRoleOf(role) == null) {
                    scope = "WORKSHOP";
                } else {
                    throw invalid();
                }
            } else {
                if (!SCOPES.contains(scopeClaim)) throw invalid();
                scope = scopeClaim;
                // Claim-shape consistency per scope (§G.1–3).
                if ("PLATFORM".equals(scope) && (workshopId != null || organisationId != null)) throw invalid();
                if ("ORG".equals(scope) && workshopId != null) throw invalid();
                if ("WORKSHOP".equals(scope) && (workshopId == null || organisationId == null)) throw invalid();
                // Stored-selection consistency for v2 tokens.
                if (session.getScope() != null) {
                    if (!session.getScope().equals(scope)) throw invalid();
                    if ("WORKSHOP".equals(scope)
                            && (!workshopId.equals(session.getWorkshopId())
                            || !Objects.equals(organisationId, session.getOrganisationId()))) throw invalid();
                    if ("ORG".equals(scope)
                            && (session.getWorkshopId() != null
                            || !Objects.equals(organisationId, session.getOrganisationId()))) throw invalid();
                    if ("PLATFORM".equals(scope)
                            && (session.getWorkshopId() != null || session.getOrganisationId() != null)) throw invalid();
                }
            }

            if ("PLATFORM".equals(scope)) {
                // M2-01: claim must match the user's EFFECTIVE sub-role; the
                // legacy PLATFORM_ADMIN claim is accepted only for OWNER
                // (grace) and normalized below so downstream sees OWNER.
                String effective = user.effectivePlatformRole();
                if (effective == null || !effective.equals(CurrentUser.platformRoleOf(role))) {
                    throw invalid();
                }
                return new CurrentUser(userId, jwt.getSubject(), "PLATFORM_" + effective,
                        null, sessionId, null, "PLATFORM", null, Set.of());
            }

            List<AccessibleBranch> accessible = accessibleBranches(userId);
            Set<UUID> authorised = accessible.stream()
                    .map(AccessibleBranch::workshopId).collect(Collectors.toSet());

            if ("ORG".equals(scope)) {
                if (workshopId != null || user.effectivePlatformRole() != null) throw invalid();
                List<OrganisationMembership> activeOrgs = activeOrgMemberships(userId);
                Set<UUID> accessibleOrgs = new java.util.LinkedHashSet<>();
                accessible.forEach(branch -> {
                    if (branch.organisationId() != null) accessibleOrgs.add(branch.organisationId());
                });
                activeOrgs.forEach(m -> accessibleOrgs.add(m.getOrganisationId()));
                String orgRole;
                String expectedRole;
                if (organisationId != null) {
                    if (!accessibleOrgs.contains(organisationId)) throw invalid();
                    orgRole = activeOrgs.stream()
                            .filter(m -> organisationId.equals(m.getOrganisationId()))
                            .map(OrganisationMembership::getOrgRole).findFirst().orElse(null);
                    expectedRole = orgRole != null ? orgRole : highestBranchRole(accessible.stream()
                            .filter(b -> organisationId.equals(b.organisationId()))
                            .map(AccessibleBranch::branchRole).filter(Objects::nonNull).toList());
                } else {
                    if (accessibleOrgs.isEmpty()) throw invalid();
                    orgRole = highestOrgRole(activeOrgs.stream()
                            .map(OrganisationMembership::getOrgRole).toList());
                    expectedRole = orgRole != null ? orgRole : highestBranchRole(accessible.stream()
                            .map(AccessibleBranch::branchRole).filter(Objects::nonNull).toList());
                }
                if (expectedRole == null || !expectedRole.equals(role)) throw invalid();
                return new CurrentUser(userId, jwt.getSubject(), role, null, sessionId,
                        organisationId, "ORG", orgRole, authorised);
            }

            // WORKSHOP scope (explicit or legacy-derived).
            if (workshopId == null) throw invalid();
            AccessibleBranch branch = accessible.stream()
                    .filter(b -> workshopId.equals(b.workshopId()))
                    .findFirst().orElseThrow(CurrentUserService::invalid);
            if (!legacy && !Objects.equals(branch.organisationId(), organisationId)) throw invalid();
            String expectedRole = branch.branchRole() != null ? branch.branchRole() : branch.orgRole();
            if (expectedRole == null || !expectedRole.equals(role)) throw invalid();
            return new CurrentUser(userId, jwt.getSubject(), role, workshopId, sessionId,
                    branch.organisationId(), "WORKSHOP", branch.orgRole(), authorised);
        } catch (IllegalArgumentException | NullPointerException exception) {
            throw invalid();
        }
    }

    /**
     * M5-02: resolves an API-key principal (X-API-Key) into a CurrentUser.
     * There is no user or session: the key row supplies the organisation and
     * the branch binding, and the caller's access is exactly that one branch
     * (never platform or org-wide authority). Org-wide keys have no branch
     * context in v1, so branch endpoints refuse them (403).
     */
    public CurrentUser requireApiKey(Authentication authentication) {
        if (!(authentication instanceof ApiKeyAuthentication keyAuthentication)) {
            throw invalid();
        }
        ApiKeyPrincipal key = keyAuthentication.getPrincipal();
        if (key.workshopId() == null) {
            throw ApiException.forbidden();
        }
        return new CurrentUser(null, "api-key:" + key.prefix(), CurrentUser.API_KEY_ROLE,
                key.workshopId(), null, key.organisationId(), "WORKSHOP", null,
                Set.of(key.workshopId()));
    }

    /**
     * Branches the user may enter in WORKSHOP scope: ACTIVE branch memberships
     * in ACTIVE workshops (of ACTIVE organisations) UNION org coverage
     * (OWNER/ADMIN: every ACTIVE workshop of the org; AREA_MANAGER: assigned
     * workshops only). Platform admins get none (PLATFORM is their only scope).
     */
    @Transactional(readOnly = true)
    public List<AccessibleBranch> accessibleBranches(UUID userId) {
        if (users.findById(userId).map(u -> u.effectivePlatformRole() != null).orElse(false)) {
            return List.of();
        }
        Map<UUID, boolean[]> orgActiveCache = new HashMap<>();
        Map<UUID, AccessibleBranch> byWorkshop = new LinkedHashMap<>();

        for (var membership : memberships.findByUserIdAndStatus(userId, "ACTIVE")) {
            workshops.findById(membership.getWorkshopId())
                    .filter(w -> "ACTIVE".equals(w.getStatus()))
                    .filter(w -> w.getOrganisationId() == null
                            || orgActive(orgActiveCache, w.getOrganisationId()))
                    .ifPresent(w -> byWorkshop.merge(w.getId(),
                            new AccessibleBranch(w.getId(), w.getOrganisationId(),
                                    membership.getRole().name(), null),
                            (existing, added) -> new AccessibleBranch(existing.workshopId(),
                                    existing.organisationId(), added.branchRole(), existing.orgRole())));
        }
        for (OrganisationMembership orgMembership : activeOrgMemberships(userId)) {
            List<Workshop> covered;
            if ("AREA_MANAGER".equals(orgMembership.getOrgRole())) {
                List<UUID> assigned = orgBranches
                        .findByOrganisationMembershipId(orgMembership.getId()).stream()
                        .map(branch -> branch.getWorkshopId()).toList();
                covered = assigned.stream()
                        .flatMap(id -> workshops.findById(id).stream())
                        .filter(w -> orgMembership.getOrganisationId().equals(w.getOrganisationId()))
                        .toList();
            } else {
                covered = workshops.findByOrganisationId(orgMembership.getOrganisationId());
            }
            for (Workshop workshop : covered) {
                if (!"ACTIVE".equals(workshop.getStatus())) continue;
                byWorkshop.merge(workshop.getId(),
                        new AccessibleBranch(workshop.getId(), workshop.getOrganisationId(),
                                null, orgMembership.getOrgRole()),
                        (existing, added) -> new AccessibleBranch(existing.workshopId(),
                                existing.organisationId(), existing.branchRole(),
                                existing.orgRole() != null ? existing.orgRole() : added.orgRole()));
            }
        }
        return byWorkshop.values().stream()
                .sorted(Comparator.comparing(b -> b.workshopId().toString()))
                .toList();
    }

    /** ACTIVE org memberships in ACTIVE organisations (none for platform admins). */
    @Transactional(readOnly = true)
    public List<OrganisationMembership> activeOrgMemberships(UUID userId) {
        if (users.findById(userId).map(u -> u.effectivePlatformRole() != null).orElse(false)) {
            return List.of();
        }
        Map<UUID, boolean[]> orgActiveCache = new HashMap<>();
        return orgMemberships.findByUserIdAndStatus(userId, "ACTIVE").stream()
                .filter(m -> orgActive(orgActiveCache, m.getOrganisationId()))
                .toList();
    }

    /**
     * Raw org access ignoring org status — used by select endpoints to tell
     * "no access" (neutral 404) apart from "access but suspended" (403).
     */
    @Transactional(readOnly = true)
    public boolean rawOrgAccess(UUID userId, UUID organisationId) {
        if (users.findById(userId).map(u -> u.effectivePlatformRole() != null).orElse(false)) {
            return false;
        }
        if (orgMemberships.findByOrganisationIdAndUserId(organisationId, userId)
                .filter(m -> "ACTIVE".equals(m.getStatus())).isPresent()) {
            return true;
        }
        return memberships.findByUserIdAndStatus(userId, "ACTIVE").stream()
                .anyMatch(m -> workshops.findById(m.getWorkshopId())
                        .filter(w -> "ACTIVE".equals(w.getStatus()))
                        .map(w -> organisationId.equals(w.getOrganisationId()))
                        .orElse(false));
    }

    /** Raw branch coverage ignoring org status (select-endpoint 404 vs 403 split). */
    @Transactional(readOnly = true)
    public boolean rawBranchAccess(UUID userId, UUID workshopId) {
        if (users.findById(userId).map(u -> u.effectivePlatformRole() != null).orElse(false)) {
            return false;
        }
        Workshop workshop = workshops.findById(workshopId).orElse(null);
        if (workshop == null || !"ACTIVE".equals(workshop.getStatus())) {
            return false;
        }
        if (memberships.findByWorkshopIdAndUserId(workshopId, userId)
                .filter(m -> "ACTIVE".equals(m.getStatus())).isPresent()) {
            return true;
        }
        if (workshop.getOrganisationId() == null) {
            return false;
        }
        return orgMemberships.findByOrganisationIdAndUserId(workshop.getOrganisationId(), userId)
                .filter(m -> "ACTIVE".equals(m.getStatus()))
                .map(m -> coveringOrgRole(m, workshopId) != null)
                .orElse(false);
    }

    private String coveringOrgRole(OrganisationMembership membership, UUID workshopId) {
        if (!"AREA_MANAGER".equals(membership.getOrgRole())) {
            return membership.getOrgRole();
        }
        boolean assigned = orgBranches.findByOrganisationMembershipId(membership.getId()).stream()
                .anyMatch(b -> workshopId.equals(b.getWorkshopId()));
        return assigned ? membership.getOrgRole() : null;
    }

    private boolean orgActive(Map<UUID, boolean[]> cache, UUID organisationId) {
        return cache.computeIfAbsent(organisationId, id -> new boolean[]{
                organisations.findById(id).map(o -> "ACTIVE".equals(o.getStatus())).orElse(false)
        })[0];
    }

    public static String highestOrgRole(Collection<String> roles) {
        if (roles.contains("ORG_OWNER")) return "ORG_OWNER";
        if (roles.contains("ORG_ADMIN")) return "ORG_ADMIN";
        if (roles.contains("AREA_MANAGER")) return "AREA_MANAGER";
        return null;
    }

    public static String highestBranchRole(Collection<String> roles) {
        if (roles.contains("WORKSHOP_ADMIN")) return "WORKSHOP_ADMIN";
        if (roles.contains("TECHNICIAN")) return "TECHNICIAN";
        return null;
    }

    private static ApiException invalid() {
        return ApiException.unauthorized(
                "AUTH_SESSION_INACTIVE", "This session or workshop access is no longer active");
    }
}
