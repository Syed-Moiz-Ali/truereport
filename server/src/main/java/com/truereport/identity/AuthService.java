package com.truereport.identity;

import com.truereport.identity.api.AuthResponse;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.identity.api.MeResponse;
import com.truereport.identity.api.MembershipDto;
import com.truereport.identity.api.OrganisationDto;
import com.truereport.identity.api.RecoveryCodesResponse;
import com.truereport.identity.api.TotpEnrollmentResponse;
import com.truereport.identity.api.UserDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.CurrentUserService;
import com.truereport.shared.security.JwtProperties;
import com.truereport.shared.security.JwtService;
import com.truereport.shared.security.SecretCipher;
import com.truereport.shared.uuid.UuidV7;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationMembership;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopMembership;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import com.truereport.tenancy.WorkshopRole;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
public class AuthService {

    /** DEC-02: stable code when a technician attempts organisation/branch selection. */
    public static final String TECHNICIAN_MANAGED_ASSIGNMENT = "TECHNICIAN_MANAGED_ASSIGNMENT";

    private final UserRepository users;
    private final RefreshTokenRepository refreshTokens;
    private final TotpRecoveryCodeRepository recoveryCodes;
    private final WorkshopMembershipRepository memberships;
    private final WorkshopRepository workshops;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final JwtProperties jwtProperties;
    private final TotpService totpService;
    private final SecretCipher secretCipher;
    private final FieldAuditService auditService;
    private final RefreshTokenRevoker refreshTokenRevoker;
    private final LoginFailureRecorder failureRecorder;
    private final CurrentUserService currentUserService;
    private final OrganisationRepository organisations;
    private final MeterRegistry meterRegistry;
    private final boolean adminTotpRequired;
    private final SecureRandom random = new SecureRandom();

    public AuthService(UserRepository users,
                       RefreshTokenRepository refreshTokens,
                       TotpRecoveryCodeRepository recoveryCodes,
                       WorkshopMembershipRepository memberships,
                       WorkshopRepository workshops,
                       PasswordEncoder passwordEncoder,
                       JwtService jwtService,
                       JwtProperties jwtProperties,
                       TotpService totpService,
                       SecretCipher secretCipher,
                       FieldAuditService auditService,
                       RefreshTokenRevoker refreshTokenRevoker,
                       LoginFailureRecorder failureRecorder,
                       CurrentUserService currentUserService,
                       OrganisationRepository organisations,
                       MeterRegistry meterRegistry,
                       @org.springframework.beans.factory.annotation.Value(
                               "${truereport.auth.admin-totp.required:false}")
                       boolean adminTotpRequired) {
        this.users = users;
        this.refreshTokens = refreshTokens;
        this.recoveryCodes = recoveryCodes;
        this.memberships = memberships;
        this.workshops = workshops;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.jwtProperties = jwtProperties;
        this.totpService = totpService;
        this.secretCipher = secretCipher;
        this.auditService = auditService;
        this.refreshTokenRevoker = refreshTokenRevoker;
        this.failureRecorder = failureRecorder;
        this.currentUserService = currentUserService;
        this.organisations = organisations;
        this.meterRegistry = meterRegistry;
        this.adminTotpRequired = adminTotpRequired;
    }

    @Transactional
    public AuthResponse login(String email, String password) {
        User user = users.findByEmailNormalized(User.normalizeEmail(email))
                .orElseThrow(() -> ApiException.unauthorized("AUTH_INVALID_CREDENTIALS", "Invalid credentials"));
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        if (user.isLocked(now)) {
            auditService.recordAuth(user.getId(), "LOGIN_LOCKED", "LOCKED");
            throw ApiException.unauthorized("AUTH_INVALID_CREDENTIALS", "Invalid credentials");
        }
        if (user.getStatus() != UserStatus.ACTIVE || !passwordEncoder.matches(password, user.getPasswordHash())) {
            failureRecorder.recordPasswordFailure(user.getId(), now);
            auditService.recordAuth(user.getId(), "LOGIN_FAILED", "INVALID_CREDENTIALS");
            throw ApiException.unauthorized("AUTH_INVALID_CREDENTIALS", "Invalid credentials");
        }
        user.clearLoginFailures();
        users.save(user);
        if (adminTotpRequired && user.isTotpEnabled()) {
            auditService.recordAuth(user.getId(), "LOGIN_2FA_REQUIRED", null);
            return AuthResponse.challenge(jwtService.issueChallenge(user.getId()));
        }
        return completeLogin(user);
    }

    /**
     * M5-09: mint the normal session after a successful OIDC SSO login. The
     * IdP already authenticated the user, so the password lockout counter
     * does not apply - but the account status does, and the dormant admin
     * TOTP challenge is preserved exactly like password login (SSO must never
     * bypass it). Selection, refresh family and response shape are identical
     * to {@link #login}.
     */
    @Transactional
    public AuthResponse loginAfterSso(User user) {
        requireActive(user);
        if (adminTotpRequired && user.isTotpEnabled()) {
            auditService.recordAuth(user.getId(), "LOGIN_2FA_REQUIRED", null);
            return AuthResponse.challenge(jwtService.issueChallenge(user.getId()));
        }
        return completeLogin(user);
    }

    @Transactional
    public AuthResponse verifyTwoFactor(String challengeToken, String code) {
        Jwt jwt;
        try {
            jwt = jwtService.decode(challengeToken);
        } catch (RuntimeException e) {
            throw ApiException.unauthorized("AUTH_2FA_INVALID", "Invalid or expired challenge");
        }
        if (!"2fa".equals(jwt.getClaimAsString("purpose")) || !adminTotpRequired) {
            throw ApiException.unauthorized("AUTH_2FA_INVALID", "Invalid challenge");
        }
        UUID userId = UUID.fromString(jwt.getClaimAsString("uid"));
        User user = users.findById(userId).orElseThrow(() -> ApiException.unauthorized("AUTH_2FA_INVALID", "Invalid challenge"));
        requireActive(user);
        if (!user.isTotpEnabled() || user.getTotpSecretEnc() == null) {
            throw ApiException.unauthorized("AUTH_2FA_INVALID", "Two-factor authentication is not enabled");
        }
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        if (user.isLocked(now)) {
            auditService.recordAuth(user.getId(), "TOTP_LOCKED", "LOCKED");
            throw ApiException.unauthorized("AUTH_2FA_INVALID", "Invalid authentication code");
        }
        String secret = secretCipher.decrypt(user.getTotpSecretEnc());
        long step = code.matches("\\d{6}")
                ? totpService.verify(secret, code, Instant.now(), user.getTotpLastStep())
                : -1;
        if (step >= 0) {
            user.setTotpLastStep(step);
            user.clearTotpFailures();
            users.save(user);
            auditService.recordAuth(user.getId(), "TOTP_SUCCEEDED", null);
            return completeLogin(user);
        }
        if (consumeRecoveryCode(user.getId(), code, now)) {
            user.clearTotpFailures();
            users.save(user);
            auditService.recordAuth(user.getId(), "TOTP_RECOVERY_SUCCEEDED", null);
            return completeLogin(user);
        }
        failureRecorder.recordTotpFailure(user.getId(), now);
        auditService.recordAuth(user.getId(), "TOTP_FAILED", "INVALID_CODE");
        throw ApiException.unauthorized("AUTH_2FA_INVALID", "Invalid authentication code");
    }

    @Transactional
    public AuthResponse refresh(String rawRefreshToken) {
        byte[] hash = hash(rawRefreshToken);
        RefreshToken stored = refreshTokens.findByTokenHash(hash)
                .orElseThrow(() -> ApiException.unauthorized("AUTH_TOKEN_INVALID", "Invalid refresh token"));
        if (stored.getRevokedAt() != null) {
            refreshTokenRevoker.revokeFamilyAndAudit(stored.getFamilyId(), stored.getUserId());
            throw ApiException.unauthorized("AUTH_REFRESH_REUSED", "Refresh token reuse detected");
        }
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        if (!stored.isActive(now)) {
            throw ApiException.unauthorized("AUTH_TOKEN_EXPIRED", "Refresh token expired");
        }
        User user = users.findById(stored.getUserId())
                .orElseThrow(() -> ApiException.unauthorized("AUTH_TOKEN_INVALID", "Invalid refresh token"));
        requireActive(user);
        Selection selection = resolveStoredSelection(user, stored);
        IssuedRefreshToken next = newRefreshToken(user, stored.getFamilyId(), selection);
        stored.revoke(now, next.token().getId());
        refreshTokens.save(stored);
        String access = issueAccess(user, selection, next.token().getId());
        return authResponse(access, next.rawToken(), user, selection);
    }

    @Transactional
    public void logout(UUID userId, UUID sessionId) {
        if (sessionId == null) {
            return;
        }
        refreshTokens.findById(sessionId).ifPresent(token -> {
            if (token.getUserId().equals(userId) && token.getRevokedAt() == null) {
                token.revoke(LocalDateTime.now(ZoneOffset.UTC), null);
                refreshTokens.save(token);
                auditService.recordAuth(userId, "LOGOUT", null);
            }
        });
    }

    @Transactional
    public void logoutAll(UUID userId) {
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        refreshTokens.findByUserIdAndRevokedAtIsNull(userId)
                .forEach(token -> {
                    token.revoke(now, null);
                    refreshTokens.save(token);
                });
        auditService.recordAuth(userId, "LOGOUT_ALL", null);
    }

    /**
     * Self-service password change for any signed-in admin. The current
     * password is re-checked so a borrowed session cannot silently take over
     * the account; every other session is revoked after the change.
     */
    @Transactional
    public void changePassword(UUID userId, UUID keepSessionId, String currentPassword,
                               String newPassword) {
        User user = users.findById(userId).orElseThrow(ApiException::notFound);
        if (!passwordEncoder.matches(currentPassword, user.getPasswordHash())) {
            auditService.recordAuth(userId, "PASSWORD_CHANGE_REJECTED", "CURRENT_PASSWORD_INVALID");
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "PASSWORD_CURRENT_INVALID",
                    "error.password.currentInvalid", "Current password is incorrect");
        }
        if (passwordEncoder.matches(newPassword, user.getPasswordHash())) {
            throw new ApiException(HttpStatus.CONFLICT, "PASSWORD_UNCHANGED",
                    "error.password.unchanged", "Choose a password different from the current one");
        }
        PasswordPolicy.requireValid(newPassword);
        user.setPasswordHash(passwordEncoder.encode(newPassword));
        users.save(user);
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        for (RefreshToken token : refreshTokens.findByUserIdAndRevokedAtIsNull(userId)) {
            if (keepSessionId != null && keepSessionId.equals(token.getId())) {
                continue;
            }
            token.revoke(now, null);
            refreshTokens.save(token);
        }
        auditService.recordAuth(userId, "PASSWORD_CHANGED", null);
    }

    @Transactional(readOnly = true)
    public UserDto me(UUID userId) {
        return users.findById(userId).map(this::toDto)
                .orElseThrow(() -> ApiException.unauthorized("AUTH_TOKEN_INVALID", "User not found"));
    }

    @Transactional(readOnly = true)
    public List<MembershipDto> memberships(UUID userId) {
        Map<UUID, String> orgRoles = currentUserService.activeOrgMemberships(userId).stream()
                .collect(Collectors.toMap(OrganisationMembership::getOrganisationId,
                        OrganisationMembership::getOrgRole, (first, ignored) -> first));
        return memberships.findByUserIdAndStatus(userId, "ACTIVE").stream()
                .map(membership -> {
                    Workshop workshop = workshops.findById(membership.getWorkshopId()).orElse(null);
                    String workshopName = workshop == null ? "Unknown workshop" : workshop.getName();
                    UUID organisationId = workshop == null ? null : workshop.getOrganisationId();
                    String organisationName = organisationId == null ? null
                            : organisations.findById(organisationId).map(Organisation::getName).orElse(null);
                    return new MembershipDto(membership.getWorkshopId(), workshopName,
                            membership.getRole().name(), organisationId, organisationName,
                            organisationId == null ? null : orgRoles.get(organisationId),
                            workshop == null ? null : workshop.getTimezone());
                })
                .toList();
    }

    /** M1-03 scope-aware /me: legacy fields plus organisations/active selection. */
    @Transactional(readOnly = true)
    public MeResponse meResponse(CurrentUser caller) {
        User user = users.findById(caller.userId())
                .orElseThrow(() -> ApiException.unauthorized("AUTH_TOKEN_INVALID", "User not found"));
        return new MeResponse(toDto(user), memberships(user.getId()), organisations(user.getId()),
                caller.organisationId(), caller.workshopId(), caller.scope());
    }

    /**
     * M1-03: switch this session to ORG scope for one organisation. No access
     * (or platform caller) → neutral 404; suspended org → 403. Updates the
     * stored selection on the current refresh-token row (same family).
     */
    @Transactional
    public AuthResponse selectOrganisation(CurrentUser caller, UUID organisationId) {
        rejectManagementSelectForTechnician(caller);
        Organisation organisation = organisations.findById(organisationId)
                .orElseThrow(AuthService::organisationNotFound);
        if (!currentUserService.rawOrgAccess(caller.userId(), organisationId)) {
            throw organisationNotFound();
        }
        if (!"ACTIVE".equals(organisation.getStatus())) {
            throw orgSuspended();
        }
        User user = users.findById(caller.userId()).orElseThrow(AuthService::sessionInactive);
        String orgRole = currentUserService.activeOrgMemberships(user.getId()).stream()
                .filter(m -> organisationId.equals(m.getOrganisationId()))
                .map(OrganisationMembership::getOrgRole).findFirst().orElse(null);
        String role = orgRole != null ? orgRole
                : CurrentUserService.highestBranchRole(currentUserService.accessibleBranches(user.getId())
                        .stream().filter(b -> organisationId.equals(b.organisationId()))
                        .map(CurrentUserService.AccessibleBranch::branchRole)
                        .filter(Objects::nonNull).toList());
        return rotateSelection(user, caller, new Selection("ORG", organisationId, null, role, orgRole));
    }

    /**
     * M1-03: switch this session to WORKSHOP scope for one branch. Org
     * mismatch / unassigned / inactive → neutral 404; covered branch in a
     * suspended org → 403.
     */
    @Transactional
    public AuthResponse selectWorkshop(CurrentUser caller, UUID workshopId, UUID organisationId) {
        rejectManagementSelectForTechnician(caller);
        Workshop workshop = workshops.findById(workshopId).orElseThrow(AuthService::workshopNotFound);
        if (organisationId != null && !organisationId.equals(workshop.getOrganisationId())) {
            throw workshopNotFound();
        }
        if (!"ACTIVE".equals(workshop.getStatus())
                || !currentUserService.rawBranchAccess(caller.userId(), workshopId)) {
            throw workshopNotFound();
        }
        UUID orgId = workshop.getOrganisationId();
        if (orgId != null) {
            Organisation organisation = organisations.findById(orgId)
                    .orElseThrow(AuthService::workshopNotFound);
            if (!"ACTIVE".equals(organisation.getStatus())) {
                throw orgSuspended();
            }
        }
        User user = users.findById(caller.userId()).orElseThrow(AuthService::sessionInactive);
        CurrentUserService.AccessibleBranch branch = currentUserService.accessibleBranches(user.getId())
                .stream().filter(b -> workshopId.equals(b.workshopId())).findFirst()
                .orElseThrow(AuthService::workshopNotFound);
        String role = branch.branchRole() != null ? branch.branchRole() : branch.orgRole();
        return rotateSelection(user, caller,
                new Selection("WORKSHOP", orgId, workshopId, role, branch.orgRole()));
    }

    /**
     * Persists the new selection on the CURRENT refresh-token row (same
     * session id/family — spec §E) and issues a fresh access token against
     * it. Prior access tokens then fail stored-selection consistency (401).
     * The raw refresh token is hash-only at rest and stays with the client,
     * so the select response carries refreshToken=null.
     */
    private AuthResponse rotateSelection(User user, CurrentUser caller, Selection selection) {
        RefreshToken current = refreshTokens.findById(caller.sessionId())
                .orElseThrow(AuthService::sessionInactive);
        current.setSelection(selection.organisationId(), selection.workshopId(), selection.scope());
        refreshTokens.save(current);
        String access = issueAccess(user, selection, current.getId());
        meterRegistry.counter("truereport.auth.scope_selected", "scope", selection.scope()).increment();
        Map<String, Object> scopeMetadata = new java.util.LinkedHashMap<>();
        scopeMetadata.put("organisationId", selection.organisationId());
        scopeMetadata.put("workshopId", selection.workshopId());
        scopeMetadata.put("scope", selection.scope());
        auditService.recordActor(user.getId(), selection.role(),
                "AUTH_SCOPE_SELECTED", "USER", user.getId(), scopeMetadata, null,
                selection.organisationId(), selection.workshopId());
        return authResponse(access, null, user, selection);
    }

    private List<OrganisationDto> organisations(UUID userId) {
        Map<UUID, String> orgRoles = currentUserService.activeOrgMemberships(userId).stream()
                .collect(Collectors.toMap(OrganisationMembership::getOrganisationId,
                        OrganisationMembership::getOrgRole, (first, ignored) -> first));
        Map<UUID, List<String>> branchRolesByOrg = new java.util.LinkedHashMap<>();
        currentUserService.accessibleBranches(userId).forEach(branch -> {
            if (branch.organisationId() != null && branch.branchRole() != null) {
                branchRolesByOrg.computeIfAbsent(branch.organisationId(), ignored -> new ArrayList<>())
                        .add(branch.branchRole());
            }
        });
        Set<UUID> orgIds = new LinkedHashSet<>();
        orgIds.addAll(orgRoles.keySet());
        orgIds.addAll(branchRolesByOrg.keySet());
        List<OrganisationDto> result = new ArrayList<>();
        for (UUID orgId : orgIds) {
            organisations.findById(orgId).ifPresent(org -> {
                String role = orgRoles.get(orgId);
                if (role == null) {
                    role = CurrentUserService.highestBranchRole(
                            branchRolesByOrg.getOrDefault(orgId, List.of()));
                }
                if (role != null) {
                    result.add(new OrganisationDto(org.getId(), org.getName(), org.getSlug(), role));
                }
            });
        }
        result.sort(Comparator.comparing(OrganisationDto::name)
                .thenComparing(org -> org.id().toString()));
        return result;
    }

    @Transactional
    public TotpEnrollmentResponse enrollTotp(UUID userId) {
        requireTotpEnabled();
        User user = users.findById(userId).orElseThrow(ApiException::notFound);
        if (!user.isPlatformAdmin() && !hasRole(userId, "WORKSHOP_ADMIN")) {
            throw ApiException.forbidden();
        }
        if (user.isTotpEnabled()) {
            throw ApiException.conflict("TOTP_ALREADY_ENABLED", "Two-factor authentication is already enabled");
        }
        String secret = totpService.generateSecret();
        user.setTotpSecretEnc(secretCipher.encrypt(secret));
        users.save(user);
        auditService.recordAuth(userId, "TOTP_ENROLLMENT_STARTED", null);
        return new TotpEnrollmentResponse(secret,
                totpService.otpauthUri("TrueReport", user.getEmail(), secret));
    }

    @Transactional
    public RecoveryCodesResponse confirmTotp(UUID userId, String code) {
        requireTotpEnabled();
        User user = users.findById(userId).orElseThrow(ApiException::notFound);
        if (user.getTotpSecretEnc() == null) {
            throw ApiException.conflict("TOTP_NOT_ENROLLED", "Start enrollment first");
        }
        String secret = secretCipher.decrypt(user.getTotpSecretEnc());
        long step = totpService.verify(secret, code, Instant.now(), null);
        if (step < 0) {
            auditService.recordAuth(userId, "TOTP_CONFIRM_FAILED", "INVALID_CODE");
            throw ApiException.unauthorized("AUTH_2FA_INVALID", "Invalid authentication code");
        }
        user.setTotpEnabled(true);
        user.setTotpLastStep(step);
        user.clearLoginFailures();
        user.clearTotpFailures();
        users.save(user);
        RecoveryCodesResponse codes = regenerateRecoveryCodes(userId);
        auditService.recordAuth(userId, "TOTP_ENABLED", null);
        return codes;
    }

    @Transactional
    public RecoveryCodesResponse regenerateRecoveryCodes(UUID userId) {
        requireTotpEnabled();
        User user = users.findById(userId).orElseThrow(ApiException::notFound);
        if (!user.isTotpEnabled()) {
            throw ApiException.conflict("TOTP_NOT_ENABLED", "Enable two-factor authentication first");
        }
        recoveryCodes.deleteByUserId(userId);
        List<String> plaintext = new ArrayList<>();
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        for (int i = 0; i < 10; i++) {
            String code = recoveryCode();
            plaintext.add(code);
            recoveryCodes.save(new TotpRecoveryCode(userId, hash(code), now));
        }
        auditService.recordAuth(userId, "TOTP_RECOVERY_CODES_REGENERATED", null);
        return new RecoveryCodesResponse(List.copyOf(plaintext));
    }

    private boolean consumeRecoveryCode(UUID userId, String code, LocalDateTime now) {
        if (code == null || code.isBlank()) {
            return false;
        }
        return recoveryCodes.findByUserIdAndCodeHashAndUsedAtIsNull(userId, hash(code.trim().toUpperCase()))
                .map(found -> {
                    found.markUsed(now);
                    recoveryCodes.save(found);
                    return true;
                })
                .orElse(false);
    }

    private String recoveryCode() {
        String alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
        StringBuilder value = new StringBuilder(11);
        for (int i = 0; i < 10; i++) {
            if (i == 5) {
                value.append('-');
            }
            value.append(alphabet.charAt(random.nextInt(alphabet.length())));
        }
        return value.toString();
    }

    private void requireTotpEnabled() {
        if (!adminTotpRequired) {
            throw ApiException.conflict("TOTP_DISABLED",
                    "Admin TOTP is disabled by configuration");
        }
    }

    private AuthResponse completeLogin(User user) {
        Selection selection = resolveLoginSelection(user);
        // M7-08 activation: a successful sign-in into the demo tenant, so the
        // sales funnel can tell demo interest from real signups (the demo is
        // excluded from every other business metric).
        if (selection.organisationId() != null && organisations.findById(selection.organisationId())
                .map(Organisation::isDemo).orElse(false)) {
            meterRegistry.counter("truereport.demo.login").increment();
        }
        IssuedRefreshToken refresh = newRefreshToken(user, UuidV7.generate(), selection);
        String access = issueAccess(user, selection, refresh.token().getId());
        auditService.recordActor(user.getId(), selection.role(),
                "LOGIN_SUCCEEDED", "USER", user.getId(), null, null,
                selection.organisationId(), selection.workshopId());
        return authResponse(access, refresh.rawToken(), user, selection);
    }

    private IssuedRefreshToken newRefreshToken(User user, UUID familyId, Selection selection) {
        String raw = randomToken();
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        RefreshToken token = new RefreshToken(user.getId(), familyId, hash(raw), now,
                now.plus(jwtProperties.refreshTtl()),
                selection.organisationId(), selection.workshopId(), selection.scope());
        RefreshToken saved = refreshTokens.save(token);
        return new IssuedRefreshToken(saved, raw);
    }

    private String issueAccess(User user, Selection selection, UUID sessionId) {
        return jwtService.issueAccess(user.getId(), user.getEmail(), selection.role(),
                selection.workshopId(), selection.organisationId(), selection.scope(), sessionId);
    }

    private AuthResponse authResponse(String access, String rawRefreshToken, User user, Selection selection) {
        return new AuthResponse(access, rawRefreshToken, "Bearer",
                jwtProperties.accessTtl().toSeconds(), toDto(user), memberships(user.getId()),
                false, null, organisations(user.getId()),
                selection.organisationId(), selection.workshopId(), selection.scope());
    }

    /**
     * DEC-02 (founder 2026-12-16): technicians are bound to the one workshop
     * assignment set by management. They never select an organisation or a
     * branch themselves - not in the UI (no switcher exists) and not through
     * the API. Management roles keep the selection flow.
     */
    private void rejectManagementSelectForTechnician(CurrentUser caller) {
        if (caller.isTechnician()) {
            throw new ApiException(HttpStatus.FORBIDDEN, TECHNICIAN_MANAGED_ASSIGNMENT,
                    "error.technicianAssignmentManaged",
                    "Workshop assignment is managed by your administrator");
        }
    }

    /**
     * DEC-02: a technician-only account has no active organisation membership
     * and every active branch membership is the TECHNICIAN role. Managers are
     * never treated as technician-only.
     */
    private List<WorkshopMembership> technicianOnlyMemberships(User user) {
        if (user.isPlatformAdmin()
                || !currentUserService.activeOrgMemberships(user.getId()).isEmpty()) {
            return List.of();
        }
        List<WorkshopMembership> active =
                memberships.findByUserIdAndStatus(user.getId(), "ACTIVE");
        if (active.isEmpty()
                || !active.stream().allMatch(m -> m.getRole() == WorkshopRole.TECHNICIAN)) {
            return List.of();
        }
        return active;
    }

    /**
     * M1-03 login auto-select: platform → PLATFORM; exactly one accessible
     * branch → WORKSHOP; otherwise ORG (oid pinned only when a single
     * distinct organisation exists across accessible branches and ACTIVE org
     * memberships). The legacy errors are preserved when nothing is
     * accessible (no memberships → NO_WORKSHOP_MEMBERSHIP; memberships exist
     * but every workshop/org is inactive → WORKSHOP_DISABLED, FIX.1).
     */
    private Selection resolveLoginSelection(User user) {
        if (user.isPlatformAdmin()) {
            // M2-01: emit the effective sub-role claim (defensive NULL+true -> OWNER).
            return new Selection("PLATFORM", null, null,
                    "PLATFORM_" + user.effectivePlatformRole(), null);
        }
        if (!technicianOnlyMemberships(user).isEmpty()) {
            // DEC-02 (founder 2026-12-16): a technician is bound to the ONE
            // workshop assignment set by management. Never fall back to another
            // membership: exactly one active assignment is required.
            List<CurrentUserService.AccessibleBranch> assigned =
                    currentUserService.accessibleBranches(user.getId());
            if (assigned.size() == 1) {
                var branch = assigned.get(0);
                return new Selection("WORKSHOP", branch.organisationId(), branch.workshopId(),
                        branch.branchRole() != null ? branch.branchRole() : "TECHNICIAN", null);
            }
            if (assigned.isEmpty()) {
                throw new ApiException(HttpStatus.FORBIDDEN, "TECHNICIAN_ASSIGNMENT_MISSING",
                        "error.technicianAssignmentMissing",
                        "No active workshop assignment. Contact your manager.");
            }
            throw new ApiException(HttpStatus.CONFLICT, "TECHNICIAN_ASSIGNMENT_CONFLICT",
                    "error.technicianAssignmentConflict",
                    "More than one workshop assignment found. Contact your manager.");
        }
        List<CurrentUserService.AccessibleBranch> accessible =
                currentUserService.accessibleBranches(user.getId());
        if (accessible.size() == 1) {
            var branch = accessible.get(0);
            String role = branch.branchRole() != null ? branch.branchRole() : branch.orgRole();
            return new Selection("WORKSHOP", branch.organisationId(), branch.workshopId(),
                    role, branch.orgRole());
        }
        List<OrganisationMembership> orgs = currentUserService.activeOrgMemberships(user.getId());
        if (!accessible.isEmpty() || !orgs.isEmpty()) {
            Set<UUID> distinctOrgs = new LinkedHashSet<>();
            accessible.forEach(branch -> {
                if (branch.organisationId() != null) distinctOrgs.add(branch.organisationId());
            });
            orgs.forEach(m -> distinctOrgs.add(m.getOrganisationId()));
            UUID oid = distinctOrgs.size() == 1 ? distinctOrgs.iterator().next() : null;
            String orgRole;
            String role;
            if (oid != null) {
                UUID selected = oid;
                orgRole = orgs.stream().filter(m -> selected.equals(m.getOrganisationId()))
                        .map(OrganisationMembership::getOrgRole).findFirst().orElse(null);
                role = orgRole != null ? orgRole
                        : CurrentUserService.highestBranchRole(accessible.stream()
                                .filter(b -> selected.equals(b.organisationId()))
                                .map(CurrentUserService.AccessibleBranch::branchRole)
                                .filter(Objects::nonNull).toList());
            } else {
                orgRole = CurrentUserService.highestOrgRole(orgs.stream()
                        .map(OrganisationMembership::getOrgRole).toList());
                role = orgRole != null ? orgRole
                        : CurrentUserService.highestBranchRole(accessible.stream()
                                .map(CurrentUserService.AccessibleBranch::branchRole)
                                .filter(Objects::nonNull).toList());
            }
            return new Selection("ORG", oid, null, role, orgRole);
        }
        if (memberships.findByUserIdAndStatus(user.getId(), "ACTIVE").isEmpty()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "NO_WORKSHOP_MEMBERSHIP",
                    "error.noMembership", "No active workshop membership");
        }
        throw new ApiException(HttpStatus.FORBIDDEN, "WORKSHOP_DISABLED",
                "error.workshopDisabled", "Your workshop has been disabled. Contact platform support.");
    }

    /**
     * Refresh re-resolves the stored selection (fail-closed when access was
     * revoked or the org suspended). Rows issued before M1-03 (scope null)
     * derive the login selection and carry it onto the rotated row.
     */
    private Selection resolveStoredSelection(User user, RefreshToken stored) {
        if (stored.getScope() == null) {
            return resolveLoginSelection(user);
        }
        if ("PLATFORM".equals(stored.getScope())) {
            if (!user.isPlatformAdmin()) throw sessionInactive();
            return new Selection("PLATFORM", null, null,
                    "PLATFORM_" + user.effectivePlatformRole(), null);
        }
        if (!technicianOnlyMemberships(user).isEmpty()) {
            // DEC-02: a technician's session must match the management-assigned
            // branch. A pre-fix ORG-scope row, or one pointing at a branch the
            // technician no longer holds, is dead - force a fresh sign-in.
            Selection assigned = resolveLoginSelection(user);
            if (!"WORKSHOP".equals(stored.getScope())
                    || !Objects.equals(stored.getWorkshopId(), assigned.workshopId())) {
                throw sessionInactive();
            }
            return assigned;
        }
        List<CurrentUserService.AccessibleBranch> accessible =
                currentUserService.accessibleBranches(user.getId());
        List<OrganisationMembership> orgs = currentUserService.activeOrgMemberships(user.getId());
        if ("WORKSHOP".equals(stored.getScope())) {
            var branch = accessible.stream()
                    .filter(b -> stored.getWorkshopId() != null
                            && stored.getWorkshopId().equals(b.workshopId()))
                    .findFirst().orElseThrow(AuthService::sessionInactive);
            if (stored.getOrganisationId() != null
                    && !Objects.equals(stored.getOrganisationId(), branch.organisationId())) {
                throw sessionInactive();
            }
            String role = branch.branchRole() != null ? branch.branchRole() : branch.orgRole();
            return new Selection("WORKSHOP", branch.organisationId(), branch.workshopId(),
                    role, branch.orgRole());
        }
        if ("ORG".equals(stored.getScope())) {
            Set<UUID> accessibleOrgs = new LinkedHashSet<>();
            accessible.forEach(b -> {
                if (b.organisationId() != null) accessibleOrgs.add(b.organisationId());
            });
            orgs.forEach(m -> accessibleOrgs.add(m.getOrganisationId()));
            String orgRole;
            String role;
            if (stored.getOrganisationId() != null) {
                if (!accessibleOrgs.contains(stored.getOrganisationId())) throw sessionInactive();
                UUID oid = stored.getOrganisationId();
                orgRole = orgs.stream().filter(m -> oid.equals(m.getOrganisationId()))
                        .map(OrganisationMembership::getOrgRole).findFirst().orElse(null);
                role = orgRole != null ? orgRole
                        : CurrentUserService.highestBranchRole(accessible.stream()
                                .filter(b -> oid.equals(b.organisationId()))
                                .map(CurrentUserService.AccessibleBranch::branchRole)
                                .filter(Objects::nonNull).toList());
            } else {
                if (accessibleOrgs.isEmpty()) throw sessionInactive();
                orgRole = CurrentUserService.highestOrgRole(orgs.stream()
                        .map(OrganisationMembership::getOrgRole).toList());
                role = orgRole != null ? orgRole
                        : CurrentUserService.highestBranchRole(accessible.stream()
                                .map(CurrentUserService.AccessibleBranch::branchRole)
                                .filter(Objects::nonNull).toList());
            }
            return new Selection("ORG", stored.getOrganisationId(), null, role, orgRole);
        }
        throw sessionInactive();
    }

    private static ApiException organisationNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "ORGANISATION_NOT_FOUND",
                "error.notFound", "Organisation not found");
    }

    private static ApiException workshopNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "WORKSHOP_NOT_FOUND",
                "error.notFound", "Workshop not found");
    }

    private static ApiException orgSuspended() {
        return new ApiException(HttpStatus.FORBIDDEN, "ORG_SUSPENDED",
                "error.forbidden", "Organisation is suspended");
    }

    private static ApiException sessionInactive() {
        return ApiException.unauthorized(
                "AUTH_SESSION_INACTIVE", "This session or workshop access is no longer active");
    }

    private boolean hasRole(UUID userId, String role) {
        return memberships.findByUserIdAndStatus(userId, "ACTIVE").stream()
                .anyMatch(m -> m.getRole().name().equals(role));
    }

    private void requireActive(User user) {
        if (user.getStatus() != UserStatus.ACTIVE) {
            throw ApiException.unauthorized("ACCOUNT_DISABLED", "Account is not active");
        }
    }

    private UserDto toDto(User user) {
        return new UserDto(user.getId(), user.getEmail(), user.getDisplayName(),
                user.isPlatformAdmin(), user.isTotpEnabled());
    }

    private String randomToken() {
        byte[] bytes = new byte[32];
        random.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    private byte[] hash(String raw) {
        try {
            return MessageDigest.getInstance("SHA-256").digest(raw.getBytes(java.nio.charset.StandardCharsets.UTF_8));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 unavailable", e);
        }
    }

    private record Selection(String scope, UUID organisationId, UUID workshopId, String role, String orgRole) {
    }

    private record IssuedRefreshToken(RefreshToken token, String rawToken) {
    }
}
