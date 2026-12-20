package com.truereport.identity;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import com.truereport.tenancy.OrganisationLanguageService;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopMembership;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import com.truereport.tenancy.WorkshopRole;
import com.truereport.identity.api.AuditEventDto;
import com.truereport.identity.api.HierarchyResponse;
import com.truereport.identity.api.HierarchyWorkshopDto;
import com.truereport.identity.api.PlatformAccountDto;
import com.truereport.identity.api.PlatformAdminDto;
import com.truereport.identity.api.TransferSummaryDto;
import com.truereport.shared.taxonomy.JobStatuses;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
public class HierarchyService {

    static final String IDEMPOTENCY_CREATE_WORKSHOP_ADMIN = "CREATE_WORKSHOP_ADMIN";
    static final String IDEMPOTENCY_CREATE_PLATFORM_ADMIN = "CREATE_PLATFORM_ADMIN";
    static final String IDEMPOTENCY_CREATE_TECHNICIAN = "CREATE_TECHNICIAN";
    static final String IDEMPOTENCY_RESET_PLATFORM = "RESET_PASSWORD_PLATFORM";
    static final String IDEMPOTENCY_RESET_WORKSHOP = "RESET_PASSWORD_WORKSHOP";

    private final WorkshopRepository workshops;
    private final WorkshopMembershipRepository memberships;
    private final UserRepository users;
    private final RefreshTokenRepository refreshTokens;
    private final AccountIdempotencyKeyRepository idempotencyKeys;
    private final FieldAuditService auditService;
    private final PasswordEncoder passwordEncoder;
    private final JdbcTemplate jdbc;
    private final com.truereport.jobs.WorkshopJobAdminService workshopJobs;
    private final OrganisationLanguageService organisationLanguages;
    private final com.truereport.billing.EntitlementService entitlements;

    public HierarchyService(
            WorkshopRepository workshops,
            WorkshopMembershipRepository memberships,
            UserRepository users,
            RefreshTokenRepository refreshTokens,
            AccountIdempotencyKeyRepository idempotencyKeys,
            FieldAuditService auditService,
            PasswordEncoder passwordEncoder,
            JdbcTemplate jdbc,
            com.truereport.jobs.WorkshopJobAdminService workshopJobs,
            OrganisationLanguageService organisationLanguages,
            com.truereport.billing.EntitlementService entitlements) {
        this.workshops = workshops;
        this.memberships = memberships;
        this.users = users;
        this.refreshTokens = refreshTokens;
        this.idempotencyKeys = idempotencyKeys;
        this.auditService = auditService;
        this.passwordEncoder = passwordEncoder;
        this.jdbc = jdbc;
        this.workshopJobs = workshopJobs;
        this.organisationLanguages = organisationLanguages;
        this.entitlements = entitlements;
    }

    @Transactional(readOnly = true)
    public HierarchyResponse hierarchy(String search, String status) {
        String query = search == null ? "" : search.trim().toLowerCase();
        String filter = status == null ? "" : status.trim().toUpperCase();
        if (!filter.isEmpty() && !List.of("ACTIVE", "DISABLED").contains(filter)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_FILTER", "error.filter.invalid", "Invalid status filter");
        }
        List<HierarchyWorkshopDto> result = new ArrayList<>();
        int totalAccounts = 0;
        for (Workshop workshop : workshops.findAllByOrderByNameAsc()) {
            HierarchyWorkshopDto dto = buildWorkshop(workshop, filter);
            boolean workshopMatches = query.isEmpty()
                    || contains(workshop.getName(), query)
                    || contains(workshop.getBranchName(), query);
            boolean accountMatches = workshopHasAccountMatch(workshop.getId(), filter, query);
            if (!query.isEmpty() && !workshopMatches && !accountMatches) {
                continue;
            }
            if (!filter.isEmpty() && dto.admins().isEmpty() && dto.technicians().isEmpty()) {
                continue;
            }
            result.add(dto);
            totalAccounts += dto.admins().size() + dto.technicians().size();
        }
        return new HierarchyResponse(result, result.size(), totalAccounts);
    }

    @Transactional(readOnly = true)
    public HierarchyWorkshopDto workshopDetail(UUID workshopId) {
        Workshop workshop = workshops.findById(workshopId).orElseThrow(ApiException::notFound);
        return buildWorkshop(workshop, "");
    }

    /**
     * Platform Admin creates a Workshop Admin (strict chain A1: Platform Admins
     * cannot create technicians).
     */
    @Transactional
    public PlatformAccountDto createUser(CurrentUser actor, String email, String displayName,
                                         String temporaryPassword, String role, UUID workshopId,
                                         String idempotencyKey) {
        requireOrgManage(actor);
        WorkshopRole workshopRole = parseRole(role);
        if (workshopRole != WorkshopRole.WORKSHOP_ADMIN) {
            throw new ApiException(HttpStatus.FORBIDDEN, "ROLE_NOT_PERMITTED",
                    "error.role.notPermitted", "Platform Admins can only create Workshop Admin accounts");
        }
        Workshop workshop = requireWorkshop(workshopId);
        PasswordPolicy.requireValid(temporaryPassword);
        String key = requireIdempotencyKey(idempotencyKey);
        String normalized = User.normalizeEmail(email);
        String canonical = "CREATE|WORKSHOP_ADMIN|" + normalized + "|"
                + displayName + "|" + workshop.getId();
        UUID replayed = checkIdempotency(key, actor.userId(), IDEMPOTENCY_CREATE_WORKSHOP_ADMIN, canonical);
        if (replayed != null) {
            return currentAccountState(replayed);
        }
        if (users.findByEmailNormalized(normalized).isPresent()) {
            throw ApiException.conflict("EMAIL_EXISTS", "Unable to create account with this email address");
        }
        requireSeatAvailable(workshop);
        User user = new User(email, passwordEncoder.encode(temporaryPassword), displayName);
        user.setStatus(UserStatus.ACTIVE);
        user = users.save(user);
        WorkshopMembership membership = memberships.save(
                new WorkshopMembership(workshop.getId(), user.getId(), WorkshopRole.WORKSHOP_ADMIN, true));
        audit(actor, workshop.getId(), user.getId(), "ACCOUNT_CREATED", null,
                Map.of("role", WorkshopRole.WORKSHOP_ADMIN.name(), "workshopId", workshop.getId().toString()));
        rememberIdempotency(key, actor.userId(), IDEMPOTENCY_CREATE_WORKSHOP_ADMIN, canonical, user.getId());
        return account(user, membership);
    }

    /**
     * Platform Admin creates another Platform Admin (FIX.2/D-FF-02). A second
     * admin is what makes the maker-checker template approval reachable: the
     * proposer can never approve their own submission, so approval needs a
     * distinct account. The temporary password is only hashed; it is never
     * returned or audited.
     */
    @Transactional
    public PlatformAdminDto createPlatformAdmin(CurrentUser actor, String email, String displayName,
                                                String temporaryPassword, String idempotencyKey) {
        return createPlatformAdmin(actor, email, displayName, temporaryPassword, idempotencyKey, null);
    }

    /**
     * M2-01: creates a platform account with an optional sub-role
     * (OWNER | BILLING | SUPPORT_RO, default OWNER). No role-change endpoint
     * exists; {@code platform_admin} is synced from the role.
     */
    @Transactional
    public PlatformAdminDto createPlatformAdmin(CurrentUser actor, String email, String displayName,
                                                String temporaryPassword, String idempotencyKey,
                                                String platformRole) {
        requireOrgManage(actor);
        String role = parsePlatformRole(platformRole);
        PasswordPolicy.requireValid(temporaryPassword);
        String normalized = User.normalizeEmail(email);
        String canonical = "CREATE|PLATFORM_ADMIN|" + role + "|" + normalized + "|" + displayName;
        String key = idempotencyKey == null || idempotencyKey.isBlank() ? null : idempotencyKey.trim();
        if (key != null) {
            UUID replayed = checkIdempotency(key, actor.userId(), IDEMPOTENCY_CREATE_PLATFORM_ADMIN, canonical);
            if (replayed != null) {
                return platformAdmin(requireUser(replayed));
            }
        }
        if (users.findByEmailNormalized(normalized).isPresent()) {
            throw ApiException.conflict("EMAIL_EXISTS", "Unable to create account with this email address");
        }
        User user = new User(email, passwordEncoder.encode(temporaryPassword), displayName);
        user.setPlatformRole(role);
        user.setStatus(UserStatus.ACTIVE);
        try {
            user = users.save(user);
        } catch (DataIntegrityViolationException e) {
            throw ApiException.conflict("EMAIL_EXISTS", "Unable to create account with this email address");
        }
        audit(actor, null, user.getId(), "PLATFORM_ADMIN_CREATED", null,
                Map.of("role", "PLATFORM_" + role, "platformRole", role));
        if (key != null) {
            rememberIdempotency(key, actor.userId(), IDEMPOTENCY_CREATE_PLATFORM_ADMIN, canonical, user.getId());
        }
        return platformAdmin(user);
    }

    private static String parsePlatformRole(String platformRole) {
        if (platformRole == null || platformRole.isBlank()) {
            return "OWNER";
        }
        String role = platformRole.trim().toUpperCase();
        if (!List.of("OWNER", "BILLING", "SUPPORT_RO").contains(role)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLATFORM_ROLE",
                    "error.role.invalid", "Invalid platform role");
        }
        return role;
    }

    @Transactional(readOnly = true)
    public List<PlatformAdminDto> platformAdmins(CurrentUser actor) {
        requirePlatformAdmin(actor);
        return users.findByPlatformAdminTrueOrderByDisplayNameAscEmailAsc().stream()
                .map(this::platformAdmin)
                .toList();
    }

    /**
     * Disables a Platform Admin. Delegates to {@link #disableUser}, which owns
     * the LAST_PLATFORM_ADMIN guard, session revocation and audit trail; a
     * non-platform-admin target is a 404 on this surface.
     */
    @Transactional
    public PlatformAdminDto disablePlatformAdmin(CurrentUser actor, UUID userId, String reason) {
        requireOrgManage(actor);
        User user = requireUser(userId);
        if (!user.isPlatformAdmin()) {
            throw ApiException.notFound();
        }
        PlatformAccountDto disabled = disableUser(actor, userId, reason);
        return platformAdmin(requireUser(disabled.userId()));
    }

    private PlatformAdminDto platformAdmin(User user) {
        String effective = user.effectivePlatformRole();
        return new PlatformAdminDto(user.getId(), user.getDisplayName(), user.getEmail(),
                maskEmail(user.getEmail()), "PLATFORM_" + effective, user.getStatus().name(),
                effective);
    }

    /**
     * Workshop Admin creates a Technician in their own workshop
     * (strict chain A2: workshop derived from the caller, never from the request).
     */
    @Transactional
    public PlatformAccountDto createTechnician(CurrentUser caller, String email, String displayName,
                                               String initialPassword, String idempotencyKey) {
        UUID workshopId = requireWorkshopAdmin(caller);
        Workshop workshop = requireWorkshop(workshopId);
        PasswordPolicy.requireValid(initialPassword);
        String key = requireIdempotencyKey(idempotencyKey);
        String normalized = User.normalizeEmail(email);
        String canonical = "CREATE|TECHNICIAN|" + normalized + "|"
                + displayName + "|" + workshop.getId();
        UUID replayed = checkIdempotency(key, caller.userId(), IDEMPOTENCY_CREATE_TECHNICIAN, canonical);
        if (replayed != null) {
            return currentAccountState(replayed);
        }
        if (users.findByEmailNormalized(normalized).isPresent()) {
            throw ApiException.conflict("EMAIL_EXISTS", "Unable to create account with this email address");
        }
        requireSeatAvailable(workshop);
        User user = new User(email, passwordEncoder.encode(initialPassword), displayName);
        user.setStatus(UserStatus.ACTIVE);
        user = users.save(user);
        WorkshopMembership membership = memberships.save(
                new WorkshopMembership(workshop.getId(), user.getId(), WorkshopRole.TECHNICIAN, true));
        audit(caller, workshop.getId(), user.getId(), "ACCOUNT_CREATED", null,
                Map.of("role", WorkshopRole.TECHNICIAN.name(), "workshopId", workshop.getId().toString()));
        rememberIdempotency(key, caller.userId(), IDEMPOTENCY_CREATE_TECHNICIAN, canonical, user.getId());
        return account(user, membership);
    }

    /**
     * M3-02 seat meter (decision #5, §G.2): a new ACTIVE user must fit the
     * organisation's plan, and a suspended subscription blocks new users
     * (decision #9) through the same check. The count is distinct ACTIVE users
     * across the organisation, so an existing person gaining a second branch
     * membership is not a new seat.
     */
    private void requireSeatAvailable(Workshop workshop) {
        UUID organisationId = workshop.getOrganisationId();
        if (organisationId != null) {
            entitlements.checkSeatCreate(organisationId);
        }
    }

    /**
     * Platform Admin resets a Workshop Admin (or Platform Admin) password.
     * Technicians are never reset through this endpoint (strict chain A1).
     */
    @Transactional
    public PlatformAccountDto resetPasswordByPlatform(CurrentUser actor, UUID userId,
                                                      String newPassword, String idempotencyKey) {
        requireOrgManage(actor);
        User user = requireUser(userId);
        PasswordPolicy.requireValid(newPassword);
        String key = requireIdempotencyKey(idempotencyKey);
        UUID scopeWorkshopId = resolveAdminScopeWorkshop(user);
        if (scopeWorkshopId == null && !user.isPlatformAdmin()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "ROLE_NOT_PERMITTED",
                    "error.role.notPermitted", "This account cannot be reset through this endpoint");
        }
        if (user.getStatus() != UserStatus.ACTIVE && user.getStatus() != UserStatus.DISABLED) {
            throw ApiException.conflict("ACCOUNT_NOT_ACTIVE", "Account is not active");
        }
        String canonical = "RESET|" + user.getId();
        UUID replayed = checkIdempotency(key, actor.userId(), IDEMPOTENCY_RESET_PLATFORM, canonical);
        if (replayed != null) {
            return currentAccountState(replayed);
        }
        user.setPasswordHash(passwordEncoder.encode(newPassword));
        users.save(user);
        revokeSessions(user.getId());
        audit(actor, scopeWorkshopId, user.getId(), "ACCOUNT_PASSWORD_RESET", null,
                Map.of("userId", user.getId().toString()));
        rememberIdempotency(key, actor.userId(), IDEMPOTENCY_RESET_PLATFORM, canonical, user.getId());
        WorkshopMembership primary = memberships.findFirstByUserIdAndStatusAndPrimaryTrue(userId, "ACTIVE")
                .orElse(null);
        return account(user, primary);
    }

    /**
     * Workshop Admin resets a Technician password in their own workshop.
     * Any other target (including cross-workshop technicians) yields a neutral 404.
     */
    @Transactional
    public PlatformAccountDto resetPasswordByWorkshopAdmin(CurrentUser caller, UUID userId,
                                                           String newPassword, String idempotencyKey) {
        UUID workshopId = requireWorkshopAdmin(caller);
        PasswordPolicy.requireValid(newPassword);
        String key = requireIdempotencyKey(idempotencyKey);
        WorkshopMembership membership = memberships.findByWorkshopIdAndUserId(workshopId, userId)
                .orElseThrow(ApiException::notFound);
        if (membership.getRole() != WorkshopRole.TECHNICIAN) {
            throw ApiException.notFound();
        }
        User user = requireUser(userId);
        if (user.getStatus() != UserStatus.ACTIVE && user.getStatus() != UserStatus.DISABLED) {
            throw ApiException.conflict("ACCOUNT_NOT_ACTIVE", "Account is not active");
        }
        String canonical = "RESET|" + user.getId();
        UUID replayed = checkIdempotency(key, caller.userId(), IDEMPOTENCY_RESET_WORKSHOP, canonical);
        if (replayed != null) {
            return currentAccountState(replayed);
        }
        user.setPasswordHash(passwordEncoder.encode(newPassword));
        users.save(user);
        revokeSessions(user.getId());
        audit(caller, workshopId, user.getId(), "ACCOUNT_PASSWORD_RESET", null,
                Map.of("userId", user.getId().toString()));
        rememberIdempotency(key, caller.userId(), IDEMPOTENCY_RESET_WORKSHOP, canonical, user.getId());
        return account(user, membership);
    }

    @Transactional
    public PlatformAccountDto disableUser(CurrentUser actor, UUID userId, String reason) {
        requireOrgManage(actor);
        User user = requireUser(userId);
        if (user.getStatus() != UserStatus.ACTIVE) {
            throw ApiException.conflict("ACCOUNT_NOT_ACTIVE", "Account is not active");
        }
        // M2-01: guard re-pointed to the last ACTIVE effective OWNER
        // (defensive NULL+true rows count as OWNER). Disabling a BILLING /
        // SUPPORT_RO account is allowed even when it is the last non-owner.
        if ("OWNER".equals(user.effectivePlatformRole())
                && users.countActiveEffectiveOwners(UserStatus.ACTIVE) <= 1) {
            throw ApiException.conflict("LAST_PLATFORM_ADMIN", "Cannot disable the last Platform Admin");
        }
        WorkshopMembership primary = memberships.findFirstByUserIdAndStatusAndPrimaryTrue(userId, "ACTIVE")
                .orElse(null);
        if (primary != null && primary.getRole() == WorkshopRole.WORKSHOP_ADMIN
                && memberships.countByWorkshopIdAndRoleAndStatus(primary.getWorkshopId(),
                WorkshopRole.WORKSHOP_ADMIN, "ACTIVE") <= 1) {
            throw ApiException.conflict("LAST_WORKSHOP_ADMIN", "Cannot disable the last Workshop Admin");
        }
        user.setStatus(UserStatus.DISABLED);
        users.save(user);
        memberships
                .findByUserIdAndStatus(userId, "ACTIVE")
                .forEach(membership -> {
                    var locked =
                            memberships
                                    .lockForScheduling(membership.getWorkshopId(), userId)
                                    .orElseThrow(ApiException::notFound);
                    locked.setStatus("DISABLED");
                    memberships.saveAndFlush(locked);
                    if (locked.getRole() == WorkshopRole.TECHNICIAN)
                        workshopJobs.releaseDisabledAssignments(
                                actor,
                                locked.getWorkshopId().toString(),
                                userId.toString(),
                                reason == null ? "Account disabled" : reason);
                });
        revokeSessions(userId);
        audit(actor, primary == null ? null : primary.getWorkshopId(), userId,
                "ACCOUNT_DISABLED", reason, Map.of("userId", userId.toString()));
        return account(user, primary);
    }

    @Transactional
    public PlatformAccountDto reactivateUser(CurrentUser actor, UUID userId, String reason) {
        User user = requireUser(userId);
        if (user.getStatus() != UserStatus.DISABLED) {
            throw ApiException.conflict("ACCOUNT_NOT_DISABLED", "Account is not disabled");
        }
        user.setStatus(UserStatus.ACTIVE);
        users.save(user);
        memberships.findByUserIdAndStatus(userId, "DISABLED").forEach(membership -> {
            membership.setStatus("ACTIVE");
            memberships.save(membership);
        });
        WorkshopMembership primary = memberships.findFirstByUserIdAndStatusAndPrimaryTrue(userId, "ACTIVE")
                .orElse(null);
        audit(actor, primary == null ? null : primary.getWorkshopId(), userId,
                "ACCOUNT_REACTIVATED", reason, Map.of("userId", userId.toString()));
        return account(user, primary);
    }

    /**
     * M2-06: pre-transfer review of the server-visible outstanding work of a
     * manageable account, scoped to the branch the account leaves. Unsynced
     * offline work is invisible to the server (M1-11), hence the always-true
     * {@code offlineWorkMayExist} flag; the client shows that warning and the
     * transfer is never blocked on it (Q137 default).
     */
    @Transactional(readOnly = true)
    public TransferSummaryDto transferSummary(CurrentUser actor, UUID userId) {
        User user = requireUser(userId);
        if (user.isPlatformAdmin()) {
            throw ApiException.conflict("PLATFORM_ADMIN_TRANSFER",
                    "Platform Admin accounts do not belong to a workshop");
        }
        WorkshopMembership membership = memberships
                .findFirstByUserIdAndStatusAndPrimaryTrue(userId, "ACTIVE")
                .orElseThrow(() -> ApiException.conflict("NO_ACTIVE_MEMBERSHIP",
                        "Account has no active workshop"));
        Workshop source = workshops.findById(membership.getWorkshopId())
                .orElseThrow(ApiException::notFound);
        authorizeTransferSource(actor, source);

        long open = 0;
        long inProgress = 0;
        long pendingReview = 0;
        LocalDateTime lastActivity = null;
        List<Map<String, Object>> rows = jdbc.queryForList("""
                SELECT status, COUNT(*) AS job_count, MAX(updated_at) AS last_activity
                FROM platform_jobs
                WHERE workshop_id = ? AND assigned_technician_id = ?
                GROUP BY status
                """, source.getId().toString(), userId.toString());
        for (Map<String, Object> row : rows) {
            String status = (String) row.get("status");
            long count = ((Number) row.get("job_count")).longValue();
            if (JobStatuses.OPEN.contains(status)) {
                open += count;
            }
            if (JobStatuses.IN_PROGRESS.equals(status)) {
                inProgress = count;
            }
            if (JobStatuses.PENDING_REVIEW.equals(status)) {
                pendingReview = count;
            }
            Object raw = row.get("last_activity");
            LocalDateTime at = raw instanceof java.sql.Timestamp timestamp
                    ? timestamp.toLocalDateTime()
                    : (LocalDateTime) raw;
            if (at != null && (lastActivity == null || at.isAfter(lastActivity))) {
                lastActivity = at;
            }
        }
        return new TransferSummaryDto(user.getId(), user.getDisplayName(),
                source.getOrganisationId(), source.getId(), source.getName(),
                open, inProgress, pendingReview,
                lastActivity == null ? null : lastActivity.toString(), true);
    }

    /**
     * M2-06 management transfer over the existing mechanism (no new transfer
     * path): in-organisation transfers by ORG_OWNER/ORG_ADMIN (any branch),
     * AREA_MANAGER (assigned branches only) or WORKSHOP_ADMIN (source branch
     * only); cross-organisation transfers stay Platform Admin-only (Q138
     * default - dual-tenant approval is an open founder decision).
     *
     * <p>Outstanding work never moves: jobs keep their branch and the
     * technician's unsynchronised offline work stays on the device bound to
     * the old user/org/workshop (M1-11). The transfer is therefore allowed
     * with a warning, not blocked (Q137 default), and the audit entry records
     * the outstanding-job count so management can run recovery.
     */
    @Transactional
    public PlatformAccountDto transferUser(CurrentUser actor, UUID userId, UUID targetWorkshopId, String reason) {
        String checkedReason = requireTransferReason(reason);
        User user = requireUser(userId);
        if (user.isPlatformAdmin()) {
            throw ApiException.conflict("PLATFORM_ADMIN_TRANSFER", "Platform Admin accounts do not belong to a workshop");
        }
        Workshop target = requireWorkshop(targetWorkshopId);
        WorkshopMembership membership = memberships.findFirstByUserIdAndStatusAndPrimaryTrue(userId, "ACTIVE")
                .orElseThrow(() -> ApiException.conflict("NO_ACTIVE_MEMBERSHIP", "Account has no active workshop"));
        UUID oldWorkshopId = membership.getWorkshopId();
        if (oldWorkshopId.equals(target.getId())) {
            throw ApiException.conflict("ALREADY_IN_WORKSHOP", "Account already belongs to this workshop");
        }
        Workshop source = workshops.findById(oldWorkshopId).orElseThrow(ApiException::notFound);
        authorizeTransferSource(actor, source);
        authorizeTransferTarget(actor, target);
        if (membership.getRole() == WorkshopRole.WORKSHOP_ADMIN
                && memberships.countByWorkshopIdAndRoleAndStatus(oldWorkshopId,
                WorkshopRole.WORKSHOP_ADMIN, "ACTIVE") <= 1) {
            throw ApiException.conflict("LAST_WORKSHOP_ADMIN", "Cannot transfer the last Workshop Admin");
        }
        if (memberships.findByWorkshopIdAndUserId(target.getId(), userId).isPresent()) {
            throw ApiException.conflict("MEMBERSHIP_EXISTS", "Account already has a membership in the target workshop");
        }
        Long outstanding = jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_jobs
                WHERE workshop_id = ? AND assigned_technician_id = ?
                  AND status IN ('DRAFT','SCHEDULED','ASSIGNED','IN_PROGRESS','PENDING_REVIEW')
                """, Long.class, source.getId().toString(), userId.toString());
        membership.setWorkshopId(target.getId());
        membership.setPrimary(true);
        memberships.save(membership);
        revokeSessions(userId);
        Map<String, String> after = new java.util.LinkedHashMap<>();
        after.put("fromWorkshopId", oldWorkshopId.toString());
        after.put("toWorkshopId", target.getId().toString());
        after.put("fromOrganisationId", String.valueOf(source.getOrganisationId()));
        after.put("toOrganisationId", String.valueOf(target.getOrganisationId()));
        after.put("role", membership.getRole().name());
        after.put("outstandingJobs", String.valueOf(outstanding));
        audit(actor, target.getId(), userId, "ACCOUNT_TRANSFERRED", checkedReason, after);
        return account(user, membership);
    }

    private String requireTransferReason(String reason) {
        if (reason == null || reason.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_REQUIRED",
                    null, "A reason is required");
        }
        String trimmed = reason.trim();
        if (trimmed.length() > 255) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_TOO_LONG",
                    null, "The reason must be at most 255 characters");
        }
        return trimmed;
    }

    /** Who may act on the source branch's membership. Neutral 404 on scope denial. */
    private void authorizeTransferSource(CurrentUser actor, Workshop source) {
        if (actor == null) {
            throw ApiException.forbidden();
        }
        if (actor.isPlatformAdmin()) {
            return;
        }
        if (actor.organisationId() == null
                || !actor.organisationId().equals(source.getOrganisationId())) {
            throw ApiException.notFound();
        }
        String orgRole = actor.effectiveOrgRole();
        if ("ORG_OWNER".equals(orgRole) || "ORG_ADMIN".equals(orgRole)) {
            return;
        }
        if ("AREA_MANAGER".equals(orgRole)) {
            actor.requireBranch(source.getId());
            return;
        }
        if (actor.isWorkshopAdmin() && actor.workshopId() != null) {
            if (!source.getId().equals(actor.workshopId())) {
                throw ApiException.notFound();
            }
            return;
        }
        throw ApiException.forbidden();
    }

    /** Target rules: same organisation for managers; Platform Admin crosses orgs. */
    private void authorizeTransferTarget(CurrentUser actor, Workshop target) {
        if (actor.isPlatformAdmin()) {
            return;
        }
        if (actor.organisationId() == null
                || !actor.organisationId().equals(target.getOrganisationId())) {
            throw ApiException.forbidden();
        }
        if ("AREA_MANAGER".equals(actor.effectiveOrgRole())) {
            actor.requireBranch(target.getId());
        }
    }

    @Transactional(readOnly = true)
    public List<AuditEventDto> auditEvents(int limit) {
        // M2-02: platform_audit_events only (legacy audit_events frozen).
        int bounded = Math.max(1, Math.min(limit, 200));
        List<AuditEventDto> events = new ArrayList<>(platformAuditEvents(bounded));
        events.sort((left, right) -> right.occurredAt().compareTo(left.occurredAt()));
        return events.stream().limit(bounded).toList();
    }

    private List<AuditEventDto> platformAuditEvents(int limit) {
        return jdbc.query("""
                SELECT id, actor_user_id, actor_role, action_code, entity_type, entity_id,
                       occurred_at, reason, after_json, workshop_id
                FROM platform_audit_events ORDER BY occurred_at DESC
                """, (rs, i) -> new AuditEventDto(
                UUID.fromString(rs.getString("id")),
                parseUuidOrNull(rs.getString("workshop_id")),
                parseUuidOrNull(rs.getString("actor_user_id")),
                rs.getString("actor_role"),
                rs.getString("action_code"),
                rs.getString("entity_type"),
                parseUuidOrNull(rs.getString("entity_id")),
                rs.getObject("occurred_at", LocalDateTime.class).toString(),
                rs.getString("reason"),
                rs.getString("after_json")));
    }

    private static UUID parseUuidOrNull(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return UUID.fromString(value);
        } catch (IllegalArgumentException error) {
            return null;
        }
    }

    private HierarchyWorkshopDto buildWorkshop(Workshop workshop, String filter) {
        List<WorkshopMembership> members = memberships.findByWorkshopIdOrderByRoleAsc(workshop.getId());
        List<PlatformAccountDto> admins = new ArrayList<>();
        List<PlatformAccountDto> technicians = new ArrayList<>();
        for (WorkshopMembership membership : members) {
            if (!filter.isEmpty() && !membership.getStatus().equals(filter)) {
                continue;
            }
            User user = users.findById(membership.getUserId()).orElse(null);
            if (user == null) {
                continue;
            }
            PlatformAccountDto dto = account(user, membership);
            if (membership.getRole() == WorkshopRole.WORKSHOP_ADMIN) {
                admins.add(dto);
            } else {
                technicians.add(dto);
            }
        }
        long memberCount = members.stream().filter(m -> m.getStatus().equals("ACTIVE")).count();
        var languageScope = organisationLanguages.config(workshop.getOrganisationId());
        return new HierarchyWorkshopDto(workshop.getId(), workshop.getName(), workshop.getBranchName(),
                workshop.getStatus(), workshop.getContactEmail(), memberCount, admins, technicians,
                workshop.getTimezone(), languageScope.allowedLanguages(),
                languageScope.defaultLanguage());
    }

    private PlatformAccountDto account(User user, WorkshopMembership membership) {
        return new PlatformAccountDto(user.getId(), user.getDisplayName(), user.getEmail(),
                maskEmail(user.getEmail()),
                membership == null ? "UNKNOWN" : membership.getRole().name(),
                membership == null ? user.getStatus().name() : membership.getStatus(),
                membership == null ? null : membership.getWorkshopId(),
                membership != null && membership.isPrimary());
    }

    private PlatformAccountDto currentAccountState(UUID userId) {
        User user = requireUser(userId);
        WorkshopMembership primary = memberships.findFirstByUserIdAndStatusAndPrimaryTrue(userId, "ACTIVE")
                .orElse(null);
        return account(user, primary);
    }

    private void audit(CurrentUser actor, UUID workshopId, UUID entityId, String action,
                       String reason, Map<String, String> metadata) {
        auditService.record(actor, action, "USER", entityId.toString(), null, metadata,
                reason, null, actor.organisationId(), workshopId);
    }

    private Workshop requireWorkshop(UUID workshopId) {
        Workshop workshop = workshops.findById(workshopId).orElseThrow(ApiException::notFound);
        if (!workshop.getStatus().equals("ACTIVE")) {
            throw ApiException.conflict("WORKSHOP_DISABLED", "Workshop is not active");
        }
        return workshop;
    }

    private User requireUser(UUID userId) {
        return users.findById(userId).orElseThrow(ApiException::notFound);
    }

    private WorkshopRole parseRole(String role) {
        try {
            return WorkshopRole.valueOf(role == null ? "" : role.trim().toUpperCase());
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_ROLE", "error.role.invalid", "Invalid role");
        }
    }

    /** Read paths only (e.g. admin list): any platform sub-role passes (shim). */
    private void requirePlatformAdmin(CurrentUser actor) {
        if (actor == null || !actor.isPlatformAdmin()) {
            throw ApiException.forbidden();
        }
    }

    /** Write paths (M2-01): fine-grained ORG_MANAGE permission. */
    private void requireOrgManage(CurrentUser actor) {
        if (actor == null) {
            throw ApiException.forbidden();
        }
        actor.requirePlatformPermission(PlatformPermission.ORG_MANAGE);
    }

    private UUID requireWorkshopAdmin(CurrentUser caller) {
        if (caller == null || !caller.isWorkshopAdmin() || caller.workshopId() == null) {
            throw ApiException.forbidden();
        }
        return caller.workshopId();
    }

    /**
     * Resolves the workshop scope for a platform password reset. Returns the
     * primary workshop for Workshop Admin targets, {@code null} for Platform
     * Admin targets, and throws for Technician targets (strict chain A1).
     */
    private UUID resolveAdminScopeWorkshop(User user) {
        if (user.isPlatformAdmin()) {
            return null;
        }
        WorkshopMembership primary = memberships.findFirstByUserIdAndStatusAndPrimaryTrue(user.getId(), "ACTIVE")
                .orElse(null);
        if (primary == null || primary.getRole() != WorkshopRole.WORKSHOP_ADMIN) {
            throw new ApiException(HttpStatus.FORBIDDEN, "ROLE_NOT_PERMITTED",
                    "error.role.notPermitted", "This account cannot be reset through this endpoint");
        }
        return primary.getWorkshopId();
    }

    private String requireIdempotencyKey(String idempotencyKey) {
        if (idempotencyKey == null || idempotencyKey.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "IDEMPOTENCY_KEY_REQUIRED",
                    "error.idempotency.required", "Idempotency-Key is required");
        }
        return idempotencyKey.trim();
    }

    private UUID checkIdempotency(String idempotencyKey, UUID actorUserId, String endpoint, String canonical) {
        byte[] keyHash = sha256(idempotencyKey);
        byte[] requestHash = sha256(canonical);
        return idempotencyKeys.findByKeyHashAndActorUserIdAndEndpoint(keyHash, actorUserId, endpoint)
                .map(existing -> {
                    if (!Arrays.equals(existing.getRequestHash(), requestHash)) {
                        throw ApiException.conflict("IDEMPOTENCY_KEY_REUSED",
                                "Idempotency key was reused with a different request");
                    }
                    return existing.getUserId();
                })
                .orElse(null);
    }

    private void rememberIdempotency(String idempotencyKey, UUID actorUserId, String endpoint,
                                     String canonical, UUID userId) {
        byte[] keyHash = sha256(idempotencyKey);
        byte[] requestHash = sha256(canonical);
        try {
            idempotencyKeys.save(new AccountIdempotencyKey(keyHash, actorUserId, endpoint, requestHash, userId));
        } catch (DataIntegrityViolationException e) {
            UUID replayed = checkIdempotency(idempotencyKey, actorUserId, endpoint, canonical);
            if (replayed == null || !replayed.equals(userId)) {
                throw ApiException.conflict("IDEMPOTENCY_KEY_REUSED",
                        "Idempotency key was reused with a different request");
            }
        }
    }

    private void revokeSessions(UUID userId) {
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        for (RefreshToken token : refreshTokens.findByUserIdAndRevokedAtIsNull(userId)) {
            token.revoke(now, null);
            refreshTokens.save(token);
        }
    }

    private boolean contains(String value, String query) {
        return value != null && value.toLowerCase().contains(query);
    }

    private boolean workshopHasAccountMatch(UUID workshopId, String filter, String query) {
        if (query.isEmpty()) {
            return true;
        }
        for (WorkshopMembership membership : memberships.findByWorkshopIdOrderByRoleAsc(workshopId)) {
            if (!filter.isEmpty() && !membership.getStatus().equals(filter)) {
                continue;
            }
            User user = users.findById(membership.getUserId()).orElse(null);
            if (user == null) {
                continue;
            }
            if (contains(user.getDisplayName(), query)
                    || contains(user.getEmail(), query)
                    || contains(membership.getRole().name(), query)) {
                return true;
            }
        }
        return false;
    }

    private boolean accountMatches(PlatformAccountDto account, String query) {
        return query.isEmpty()
                || contains(account.displayName(), query)
                || contains(account.emailMasked(), query)
                || contains(account.role(), query);
    }

    private byte[] sha256(String raw) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(raw.getBytes(java.nio.charset.StandardCharsets.UTF_8));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 unavailable", e);
        }
    }

    private String maskEmail(String email) {
        int at = email.indexOf('@');
        if (at <= 1) {
            return "***" + (at >= 0 ? email.substring(at) : "");
        }
        return email.charAt(0) + "***" + email.substring(at);
    }
}
