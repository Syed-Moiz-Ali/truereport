package com.truereport.tenancy;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.PasswordPolicy;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.idempotency.IdempotencyService;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import com.truereport.tenancy.api.CreateOrganisationRequest;
import com.truereport.tenancy.api.OrganisationDtos.BranchDto;
import com.truereport.tenancy.api.OrganisationDtos.OrganisationCreatedDto;
import com.truereport.tenancy.api.OrganisationDtos.OrganisationDto;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.DateTimeException;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;

/**
 * M1-05: atomic organisation + first branch + owner creation (spec §E/§F).
 *
 * <p>One transaction creates the organisation, its first branch (workshop row)
 * and the owner: either an existing eligible user (memberships only, password
 * never touched) or a brand-new ACTIVE user with a hashed temporary password.
 * Any failure rolls back every step. Idempotency reuses the shared
 * {@link IdempotencyService} (same table/mechanism as the jobs create path);
 * a replay returns the stored 201 body.
 *
 * <p>The owner is a manager, never a technician: this endpoint only ever
 * grants ORG_OWNER (org) and WORKSHOP_ADMIN (branch).
 */
@Service
public class OrganisationService {

    /** Same endpoint key the jobs path uses per route; also the idempotency row key. */
    public static final String IDEMPOTENCY_ENDPOINT = "POST /api/v1/platform/organisations";

    private static final Pattern SLUG = Pattern.compile("^[a-z0-9]+(?:-[a-z0-9]+)*$");

    private final OrganisationRepository organisations;
    private final OrganisationMembershipRepository orgMemberships;
    private final WorkshopRepository workshops;
    private final WorkshopMembershipRepository workshopMemberships;
    private final UserRepository users;
    private final PasswordEncoder passwordEncoder;
    private final FieldAuditService audit;
    private final IdempotencyService idempotency;
    private final ObjectMapper objectMapper;
    private final ApplicationEventPublisher events;

    public OrganisationService(OrganisationRepository organisations,
                               OrganisationMembershipRepository orgMemberships,
                               WorkshopRepository workshops,
                               WorkshopMembershipRepository workshopMemberships,
                               UserRepository users,
                               PasswordEncoder passwordEncoder,
                               FieldAuditService audit,
                               IdempotencyService idempotency,
                               ObjectMapper objectMapper,
                               ApplicationEventPublisher events) {
        this.organisations = organisations;
        this.orgMemberships = orgMemberships;
        this.workshops = workshops;
        this.workshopMemberships = workshopMemberships;
        this.users = users;
        this.passwordEncoder = passwordEncoder;
        this.audit = audit;
        this.idempotency = idempotency;
        this.objectMapper = objectMapper;
        this.events = events;
    }

    @Transactional
    public OrganisationCreatedDto create(CurrentUser actor, CreateOrganisationRequest request,
                                         String idempotencyKey, HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.ORG_MANAGE);
        String key = requireIdempotencyKey(idempotencyKey);
        String actorId = actor.userId().toString();
        Optional<IdempotencyService.StoredResponse> replay =
                idempotency.find(actorId, IDEMPOTENCY_ENDPOINT, key);
        if (replay.isPresent()) {
            return readStored(replay.get());
        }

        CreateOrganisationRequest.OrganisationInput orgInput = request.organisation();
        CreateOrganisationRequest.OwnerInput ownerInput = request.owner();
        String name = orgInput.name().trim();
        String requestedSlug = trimToNull(orgInput.slug());
        String ownerEmail = ownerInput.email().trim();
        String temporaryPassword = ownerInput.temporaryPassword();

        List<FieldIssue> issues = new ArrayList<>();
        String timezone = validatedTimezone(orgInput.timezone(), issues);
        if (requestedSlug != null && !SLUG.matcher(requestedSlug).matches()) {
            issues.add(new FieldIssue("organisation.slug", "SLUG_INVALID", "error.slug.invalid",
                    "Slug must be lowercase letters, digits and single hyphens", null));
        }
        User owner = users.findByEmailNormalized(User.normalizeEmail(ownerEmail)).orElse(null);
        if (owner == null && !PasswordPolicy.isValid(temporaryPassword)) {
            issues.add(new FieldIssue("owner.temporaryPassword", "PASSWORD_POLICY_VIOLATION",
                    "error.password.policy", null, null));
        }
        if (!issues.isEmpty()) {
            throw validation(issues);
        }

        if (requestedSlug != null && organisations.existsBySlug(requestedSlug)) {
            throw validation(List.of(new FieldIssue("organisation.slug", "SLUG_TAKEN",
                    "error.slug.taken", null,
                    OrganisationSlugs.suggestion(requestedSlug, organisations::existsBySlug))));
        }
        if (owner != null && (owner.isPlatformAdmin() || owner.getStatus() != UserStatus.ACTIVE)) {
            // Platform admins never carry org memberships (§G.8) and an inactive
            // account cannot own an org; the email is taken for this purpose.
            throw ApiException.conflict("USER_EMAIL_EXISTS",
                    "An account with this email cannot own an organisation");
        }

        OrganisationCreatedDto response = provision(new ProvisionInput(name, requestedSlug,
                timezone, trimToNull(orgInput.contactEmail()), trimToNull(orgInput.billingEmail()),
                request.branch().name().trim(), ownerEmail, ownerInput.displayName().trim(),
                temporaryPassword), actor, http);
        idempotency.store(actorId, IDEMPOTENCY_ENDPOINT, key, 201, response);
        return response;
    }

    /**
     * M7-01: the provisioning core shared by the platform create path and
     * public signup - organisation + first branch + owner (memberships only
     * when the email already belongs to an eligible user, otherwise a new
     * ACTIVE user with the given password) + the M3-01 trial hook, all in the
     * caller's transaction. Callers own authorization, idempotency and their
     * own request validation; nothing here trusts client-supplied ids.
     * A null {@code requestedSlug} derives a unique slug from the name.
     */
    @Transactional
    public OrganisationCreatedDto provision(ProvisionInput input, CurrentUser auditActor,
                                            HttpServletRequest http) {
        String name = input.name().trim();
        String requestedSlug = trimToNull(input.requestedSlug());
        String branchName = input.branchName().trim();
        String ownerEmail = input.ownerEmail().trim();
        String displayName = input.ownerDisplayName().trim();
        String temporaryPassword = input.ownerPassword();

        if (requestedSlug != null && organisations.existsBySlug(requestedSlug)) {
            throw validation(List.of(new FieldIssue("organisation.slug", "SLUG_TAKEN",
                    "error.slug.taken", null,
                    OrganisationSlugs.suggestion(requestedSlug, organisations::existsBySlug))));
        }
        User owner = users.findByEmailNormalized(User.normalizeEmail(ownerEmail)).orElse(null);
        if (owner != null && (owner.isPlatformAdmin() || owner.getStatus() != UserStatus.ACTIVE)) {
            throw ApiException.conflict("USER_EMAIL_EXISTS",
                    "An account with this email cannot own an organisation");
        }

        String slug = requestedSlug != null
                ? requestedSlug
                : OrganisationSlugs.unique(name, organisations::existsBySlug);
        Organisation organisation = new Organisation(name, slug);
        if (input.timezone() != null) {
            organisation.setTimezone(input.timezone());
        }
        String contactEmail = trimToNull(input.contactEmail());
        String billingEmail = trimToNull(input.billingEmail());
        if (contactEmail != null) {
            organisation.setContactEmail(contactEmail);
        }
        if (billingEmail != null) {
            organisation.setBillingEmail(billingEmail);
        }
        try {
            organisation = organisations.saveAndFlush(organisation);
        } catch (DataIntegrityViolationException e) {
            // Race only: the pre-check above already reported collisions. The
            // failed flush poisons the session, so no further slug lookup here.
            throw validation(List.of(new FieldIssue("organisation.slug", "SLUG_TAKEN",
                    "error.slug.taken", null, null)));
        }
        // M3-01: billing starts the trial subscription in this same transaction.
        events.publishEvent(new OrganisationCreatedEvent(organisation.getId()));

        Workshop branch = new Workshop(branchName);
        branch.setOrganisationId(organisation.getId());
        branch.setTimezone(organisation.getTimezone());
        branch = workshops.save(branch);

        if (owner == null) {
            User created = new User(ownerEmail, passwordEncoder.encode(temporaryPassword), displayName);
            created.setStatus(UserStatus.ACTIVE);
            try {
                owner = users.saveAndFlush(created);
            } catch (DataIntegrityViolationException e) {
                throw ApiException.conflict("USER_EMAIL_EXISTS",
                        "An account with this email already exists");
            }
        }
        OrganisationMembership ownerMembership = orgMemberships.save(new OrganisationMembership(
                organisation.getId(), owner.getId(), "ORG_OWNER", true));
        workshopMemberships.save(new WorkshopMembership(
                branch.getId(), owner.getId(), WorkshopRole.WORKSHOP_ADMIN, true));

        Map<String, Object> after = new LinkedHashMap<>();
        after.put("name", organisation.getName());
        after.put("slug", organisation.getSlug());
        after.put("status", organisation.getStatus());
        after.put("timezone", organisation.getTimezone());
        if (contactEmail != null) {
            after.put("contactEmail", contactEmail);
        }
        if (billingEmail != null) {
            after.put("billingEmail", billingEmail);
        }
        after.put("branchId", branch.getId().toString());
        after.put("branchName", branch.getName());
        after.put("ownerUserId", owner.getId().toString());
        after.put("ownerMembershipId", ownerMembership.getId().toString());
        audit.record(auditActor, "ORG_CREATED", "ORGANISATION", organisation.getId().toString(),
                null, after, null, http, organisation.getId(), branch.getId());

        return new OrganisationCreatedDto(toDto(organisation), toDto(branch),
                ownerMembership.getId());
    }

    /** Plain-value inputs for {@link #provision}; platform-only fields may be null. */
    public record ProvisionInput(String name, String requestedSlug, String timezone,
                                 String contactEmail, String billingEmail, String branchName,
                                 String ownerEmail, String ownerDisplayName, String ownerPassword) {
    }

    @Transactional(readOnly = true)
    public List<OrganisationDto> list(CurrentUser caller) {
        requirePlatform(caller);
        return organisations.findAll().stream()
                .sorted(Comparator.comparing(Organisation::getName, String.CASE_INSENSITIVE_ORDER)
                        .thenComparing(o -> o.getId().toString()))
                .map(this::toDto)
                .toList();
    }

    @Transactional(readOnly = true)
    public OrganisationDto get(CurrentUser caller, UUID organisationId) {
        requirePlatform(caller);
        return toDto(organisations.findById(organisationId).orElseThrow(ApiException::notFound));
    }

    @Transactional(readOnly = true)
    public List<BranchDto> branches(CurrentUser caller, UUID organisationId) {
        requirePlatform(caller);
        if (!organisations.existsById(organisationId)) {
            throw ApiException.notFound();
        }
        return workshops.findByOrganisationId(organisationId).stream()
                .sorted(Comparator.comparing(Workshop::getName, String.CASE_INSENSITIVE_ORDER)
                        .thenComparing(w -> w.getId().toString()))
                .map(this::toDto)
                .toList();
    }

    /**
     * M2-06: branches a manager may act on (the transfer target picker).
     * Organisation from the session only; ORG_OWNER/ORG_ADMIN see every
     * branch, AREA_MANAGER only the assigned ones, WORKSHOP_ADMIN the branches
     * of its organisation (the transfer source stays limited to its own
     * branch in the transfer service).
     */
    @Transactional(readOnly = true)
    public List<BranchDto> managementBranches(CurrentUser caller) {
        UUID organisationId = caller.requireOrg();
        String orgRole = caller.effectiveOrgRole();
        boolean branchManager = caller.isWorkshopAdmin() && caller.workshopId() != null;
        if (orgRole == null && !branchManager) {
            throw ApiException.forbidden();
        }
        return workshops.findByOrganisationId(organisationId).stream()
                .filter(workshop -> "ACTIVE".equals(workshop.getStatus()))
                .filter(workshop -> !"AREA_MANAGER".equals(orgRole)
                        || caller.authorisedBranchIds().contains(workshop.getId()))
                .sorted(Comparator.comparing(Workshop::getName, String.CASE_INSENSITIVE_ORDER)
                        .thenComparing(w -> w.getId().toString()))
                .map(this::toDto)
                .toList();
    }

    private void requirePlatform(CurrentUser caller) {
        if (caller == null || !caller.isPlatformAdmin()) {
            throw ApiException.forbidden();
        }
    }

    private String requireIdempotencyKey(String idempotencyKey) {
        if (idempotencyKey == null || idempotencyKey.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "IDEMPOTENCY_KEY_REQUIRED",
                    "error.idempotency.required", "Idempotency-Key is required");
        }
        return idempotencyKey.trim();
    }

    private OrganisationCreatedDto readStored(IdempotencyService.StoredResponse stored) {
        try {
            return objectMapper.readValue(stored.json(), OrganisationCreatedDto.class);
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("Cannot read stored organisation response", e);
        }
    }

    private ApiException validation(List<FieldIssue> issues) {
        return ApiException.validation("ORGANISATION_VALIDATION_FAILED",
                "Organisation validation failed", issues);
    }

    /**
     * null/blank means "use the default"; a non-blank value must parse as an
     * IANA zone. Mirrors the workshop timezone rule (M0-05) with the 422
     * contract of this endpoint.
     */
    private String validatedTimezone(String raw, List<FieldIssue> issues) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            return ZoneId.of(raw.trim()).getId();
        } catch (DateTimeException exception) {
            issues.add(new FieldIssue("organisation.timezone", "TIMEZONE_INVALID",
                    "error.field.invalid", null, null));
            return null;
        }
    }

    private OrganisationDto toDto(Organisation organisation) {
        return new OrganisationDto(organisation.getId(), organisation.getName(),
                organisation.getSlug(), organisation.getStatus(), organisation.getTimezone(),
                organisation.getContactEmail(), organisation.getBillingEmail());
    }

    private BranchDto toDto(Workshop workshop) {
        return new BranchDto(workshop.getId(), workshop.getName(), workshop.getStatus(),
                workshop.getTimezone());
    }

    private static String trimToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}
