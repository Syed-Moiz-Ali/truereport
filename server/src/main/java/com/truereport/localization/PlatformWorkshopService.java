package com.truereport.localization;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationCreatedEvent;
import com.truereport.tenancy.OrganisationLanguageService;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.OrganisationSlugs;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import com.truereport.localization.api.WorkshopDtos.WorkshopDto;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.DateTimeException;
import java.time.ZoneId;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Platform Admin workshop CRUD. Reuses the {@link WorkshopDto} shape served by
 * the existing workshop endpoints and records every mutation in the platform
 * audit trail.
 */
@Service
public class PlatformWorkshopService {

    public record WorkshopCreateRequest(String name, String location, String branchName,
                                        String contactEmail, String timezone) {
    }

    /**
     * L4-01: {@code enabledLanguages} (subset of the platform list; empty =
     * all) and {@code defaultLanguage} are optional org language config;
     * null keeps the stored value.
     */
    public record WorkshopUpdateRequest(String name, String location, String branchName,
                                        String contactEmail, String timezone,
                                        List<String> enabledLanguages,
                                        String defaultLanguage) {
        /** Legacy shape: no language config change. */
        public WorkshopUpdateRequest(String name, String location, String branchName,
                                     String contactEmail, String timezone) {
            this(name, location, branchName, contactEmail, timezone, null, null);
        }
    }

    public record WorkshopReasonRequest(String reason) {
    }

    private final WorkshopRepository workshops;
    private final WorkshopMembershipRepository memberships;
    private final OrganisationRepository organisations;
    private final OrganisationLanguageService organisationLanguages;
    private final FieldAuditService audit;
    private final ApplicationEventPublisher events;

    public PlatformWorkshopService(WorkshopRepository workshops,
                                   WorkshopMembershipRepository memberships,
                                   OrganisationRepository organisations,
                                   OrganisationLanguageService organisationLanguages,
                                   FieldAuditService audit,
                                   ApplicationEventPublisher events) {
        this.workshops = workshops;
        this.memberships = memberships;
        this.organisations = organisations;
        this.organisationLanguages = organisationLanguages;
        this.audit = audit;
        this.events = events;
    }

    @Transactional
    public WorkshopDto create(CurrentUser actor, WorkshopCreateRequest request,
                              HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.ORG_MANAGE);
        if (request == null || request.name() == null || request.name().isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "WORKSHOP_NAME_REQUIRED",
                    "error.workshop.nameRequired", "Workshop name is required");
        }
        // Validate before any mutation/persist (M0-05): blank keeps the entity
        // default (Asia/Dubai); invalid is a 400 with nothing saved.
        String timezone = validatedTimezone(request.timezone());
        Workshop workshop = new Workshop(request.name().trim());
        String branch = request.branchName() != null ? request.branchName() : request.location();
        if (branch != null && !branch.isBlank()) {
            workshop.setBranchName(branch.trim());
        }
        String contactEmail = request.contactEmail() == null
                ? null : request.contactEmail().trim();
        if (contactEmail != null && !contactEmail.isBlank()) {
            ensureContactEmailUnique(contactEmail, null);
            workshop.setContactEmail(contactEmail);
        }
        if (timezone != null) {
            workshop.setTimezone(timezone);
        }
        // M1-04b interim workshop-first path: every workshop gets its own
        // organisation in the same transaction. The atomic org+owner creation
        // is OrganisationService.create (M1-05, POST /platform/organisations);
        // this endpoint is kept for existing clients. No admin is created
        // here, so no ORG_OWNER yet.
        Organisation organisation = new Organisation(
                workshop.getName(), OrganisationSlugs.unique(workshop.getName(),
                        organisations::existsBySlug));
        organisation.setTimezone(workshop.getTimezone());
        if (contactEmail != null && !contactEmail.isBlank()) {
            organisation.setContactEmail(contactEmail);
        }
        organisations.save(organisation);
        // M3-01: every organisation gets its trial subscription (same tx).
        events.publishEvent(new OrganisationCreatedEvent(organisation.getId()));
        workshop.setOrganisationId(organisation.getId());
        workshops.save(workshop);
        Map<String, String> after = new LinkedHashMap<>();
        after.put("name", workshop.getName());
        after.put("status", workshop.getStatus());
        if (workshop.getBranchName() != null) {
            after.put("branchName", workshop.getBranchName());
        }
        if (contactEmail != null && !contactEmail.isBlank()) {
            after.put("contactEmail", contactEmail);
        }
        audit.record(actor, "WORKSHOP_REGISTERED", "WORKSHOP", workshop.getId().toString(),
                null, after, null, http);
        return toDto(workshop);
    }

    @Transactional
    public WorkshopDto update(CurrentUser actor, UUID workshopId, WorkshopUpdateRequest request,
                              HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.ORG_MANAGE);
        Workshop workshop = workshops.findById(workshopId).orElseThrow(ApiException::notFound);
        String before = workshop.getName() + "|" + workshop.getStatus();
        boolean changed = false;
        Map<String, String> after = new LinkedHashMap<>();
        after.put("name", workshop.getName());
        after.put("status", workshop.getStatus());
        if (request != null) {
            // Validate first (M0-05): an invalid zone or language config
            // rejects the whole update before any field mutates, so nothing
            // partially persists.
            String timezone = validatedTimezone(request.timezone());
            Organisation organisation = null;
            OrganisationLanguageService.OrgLanguageConfig languageScope = null;
            if (request.enabledLanguages() != null || request.defaultLanguage() != null) {
                // Tenant isolation: the organisation comes from the workshop row,
                // never from the request, so one org can never edit another.
                organisation = organisations.findById(workshop.getOrganisationId())
                        .orElseThrow(ApiException::notFound);
                languageScope = organisationLanguages.validateForUpdate(organisation,
                        request.enabledLanguages(), request.defaultLanguage());
            }
            if (request.name() != null && !request.name().isBlank()) {
                workshop.setName(request.name().trim());
                changed = true;
            }
            String branch = request.branchName() != null ? request.branchName() : request.location();
            if (branch != null && !branch.isBlank()) {
                workshop.setBranchName(branch.trim());
                changed = true;
            }
            if (timezone != null) {
                workshop.setTimezone(timezone);
                changed = true;
            }
            if (request.contactEmail() != null && !request.contactEmail().isBlank()) {
                ensureContactEmailUnique(request.contactEmail().trim(), workshop.getId());
                workshop.setContactEmail(request.contactEmail().trim());
                changed = true;
            }
            if (organisation != null) {
                organisation.setEnabledLanguages(organisationLanguages.toStoredCsv(
                        languageScope.allowedLanguages(),
                        organisationLanguages.platformLanguages()));
                organisation.setDefaultLanguage(languageScope.defaultLanguage());
                organisations.save(organisation);
                after.put("enabledLanguages", String.join(",", languageScope.allowedLanguages()));
                after.put("defaultLanguage", languageScope.defaultLanguage());
            }
        }
        if (changed) {
            workshops.save(workshop);
        }
        after.put("name", workshop.getName());
        audit.record(actor, "WORKSHOP_UPDATED", "WORKSHOP", workshopId.toString(),
                Map.of("before", before), after, null, http);
        return toDto(workshop);
    }

    @Transactional
    public WorkshopDto deactivate(CurrentUser actor, UUID workshopId,
                                  WorkshopReasonRequest request, HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.ORG_MANAGE);
        // FIX.1/A-FF-05: deactivation is destructive for every user in the
        // workshop; an empty body must never silently disable it.
        String reason = request == null ? null : request.reason();
        if (reason == null || reason.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_REQUIRED",
                    "error.field.invalid", "A reason is required to deactivate a workshop",
                    java.util.List.of(FieldIssue.of("reason", "REQUIRED", "error.field.invalid")));
        }
        Workshop workshop = workshops.findById(workshopId).orElseThrow(ApiException::notFound);
        workshop.setStatus("DISABLED");
        workshops.save(workshop);
        audit.record(actor, "WORKSHOP_DEACTIVATED", "WORKSHOP", workshopId.toString(),
                Map.of("status", "ACTIVE"), Map.of("status", "DISABLED"), reason, http);
        return toDto(workshop);
    }

    @Transactional
    public WorkshopDto reactivate(CurrentUser actor, UUID workshopId,
                                  WorkshopReasonRequest request, HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.ORG_MANAGE);
        Workshop workshop = workshops.findById(workshopId).orElseThrow(ApiException::notFound);
        workshop.setStatus("ACTIVE");
        workshops.save(workshop);
        String reason = request == null ? null : request.reason();
        audit.record(actor, "WORKSHOP_REACTIVATED", "WORKSHOP", workshopId.toString(),
                Map.of("status", "DISABLED"), Map.of("status", "ACTIVE"), reason, http);
        return toDto(workshop);
    }

    /**
     * D3: workshop contact email is unique (names may repeat). Existing
     * duplicates predate this rule and are grandfathered; new writes collide
     * with a 409 instead of silently duplicating.
     */
    private void ensureContactEmailUnique(String email, UUID selfId) {
        boolean taken = workshops.findByContactEmailIgnoreCase(email).stream()
                .anyMatch(existing -> selfId == null || !existing.getId().equals(selfId));
        if (taken) {
            throw ApiException.conflict("WORKSHOP_EMAIL_EXISTS",
                    "Another workshop already uses this contact email");
        }
    }

    private WorkshopDto toDto(Workshop workshop) {
        long count = memberships.countByWorkshopIdAndStatus(workshop.getId(), "ACTIVE");
        var languageScope = organisationLanguages.config(workshop.getOrganisationId());
        return new WorkshopDto(workshop.getId(), workshop.getName(), workshop.getStatus(),
                workshop.getContactEmail(), count, workshop.getTimezone(),
                languageScope.allowedLanguages(), languageScope.defaultLanguage());
    }

    /**
     * M0-05: null/blank means "omitted" (create: entity default Asia/Dubai;
     * update: keep stored zone). Non-blank must parse as a {@link ZoneId};
     * the canonical id is stored. Invalid values are a 400 validation
     * problem naming the field â€” callers validate before mutating anything.
     */
    private String validatedTimezone(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            return ZoneId.of(raw.trim()).getId();
        } catch (DateTimeException exception) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "WORKSHOP_TIMEZONE_INVALID",
                    "error.field.invalid", "Timezone must be a valid IANA time zone",
                    List.of(FieldIssue.of("timezone", "TIMEZONE_INVALID", "error.field.invalid")));
        }
    }
}
