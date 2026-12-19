package com.truereport.jobs;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.billing.EntitlementService;
import com.truereport.billing.EntitlementService.JobCreateContext;
import com.truereport.billing.EntitlementService.JobCreateDecision;
import com.truereport.billing.UsageService;
import com.truereport.jobs.PlatformJobStore.JobRow;
import com.truereport.jobs.PlatformJobStore.TemplateVersionRow;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.push.PushSender;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.i18n.LanguageCatalog;
import com.truereport.shared.outbox.OutboxWriter;
import com.truereport.shared.ratelimit.RateLimitStore;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.time.InstantTimes;
import com.truereport.shared.uuid.UuidV7;
import com.truereport.technician.JobSnapshotPinService;
import com.truereport.webhook.WebhookEventType;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopMembership;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import com.truereport.tenancy.WorkshopRole;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.Duration;
import java.time.LocalDateTime;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

/**
 * JC-01 shared job-creation core, extracted from
 * {@code WorkshopJobAdminService.create}. Both actor kinds run the same
 * validation order, template gate and store insert; the admin path keeps its
 * exact semantics (optional assignee, INVITED assignment init, assignee
 * notification) and the technician path forces assignee = caller with an
 * ACCEPTED assignment init.
 *
 * <p>The technician HTTP endpoint (POST /api/v1/technician/jobs) is JC-02:
 * this card only exposes {@link #createTechnicianJob} as the internal seam.
 *
 * <p>M3 extension points (JC-08 / M3-billing) are filled here: the suspension
 * and job-meter check run at the top of {@link #create}, before any validation,
 * for both actor kinds, and the job meter is incremented in the same
 * transaction as the insert (see {@link #context} for the ONLINE/REPLAY split).
 */
@Service
public class JobCreationService {

    /** Who is creating the job; drives authorisation, assignment and the stored source. */
    public enum ActorKind {
        ADMIN,
        TECHNICIAN
    }

    private static final Duration RATE_WINDOW = Duration.ofHours(1);

    private final PlatformJobStore store;
    private final WorkshopMembershipRepository memberships;
    private final WorkshopRepository workshops;
    private final FieldAuditService audit;
    private final ObjectMapper objectMapper;
    private final LanguageCatalog languageCatalog;
    private final Clock clock;
    private final int ratePerUserPerHour;
    private final EntitlementService entitlements;
    private final UsageService usage;
    private final OutboxWriter outbox;
    private final PushSender push;
    private final RateLimitStore rateLimitStore;
    private final MeterRegistry meterRegistry;
    private final JobSnapshotPinService pin;

    public JobCreationService(
            PlatformJobStore store,
            WorkshopMembershipRepository memberships,
            WorkshopRepository workshops,
            FieldAuditService audit,
            ObjectMapper objectMapper,
            LanguageCatalog languageCatalog,
            Clock clock,
            @Value("${truereport.jobs.create-rate-per-user-per-hour:20}")
            int ratePerUserPerHour,
            EntitlementService entitlements,
            UsageService usage,
            OutboxWriter outbox,
            PushSender push,
            RateLimitStore rateLimitStore,
            MeterRegistry meterRegistry,
            JobSnapshotPinService pin) {
        this.store = store;
        this.memberships = memberships;
        this.workshops = workshops;
        this.audit = audit;
        this.objectMapper = objectMapper;
        this.languageCatalog = languageCatalog;
        this.clock = clock;
        this.ratePerUserPerHour = ratePerUserPerHour;
        this.entitlements = entitlements;
        this.usage = usage;
        this.outbox = outbox;
        this.push = push;
        this.rateLimitStore = rateLimitStore;
        this.meterRegistry = meterRegistry;
        this.pin = pin;
    }

    /** JC-02 seam: technician self-created job (no HTTP endpoint in JC-01). */
    @Transactional
    public JobRow createTechnicianJob(CurrentUser caller, CreateJobRequest request) {
        return create(caller, request, ActorKind.TECHNICIAN);
    }

    /**
     * JC-04: technician job-creation gate. The branch switch
     * ({@code workshops.technician_create_jobs}) applies unless the caller's
     * membership carries an explicit override
     * ({@code workshop_memberships.can_create_jobs}), which wins when set.
     * Shared by the create endpoint and the self-service template list so both
     * report the same 403 JOB_CREATE_DISABLED.
     */
    @Transactional(readOnly = true)
    public void assertTechnicianCreateAllowed(CurrentUser caller) {
        String workshopId = requireCreateWorkshop(caller, ActorKind.TECHNICIAN);
        requireTechnicianCreateAllowed(UUID.fromString(workshopId), caller.userId());
    }

    @Transactional
    public JobRow create(CurrentUser caller, CreateJobRequest request, ActorKind actorKind) {
        String workshopId = requireCreateWorkshop(caller, actorKind);
        String actorId = caller.userId().toString();
        if (actorKind == ActorKind.TECHNICIAN) {
            requireTechnicianCreateAllowed(UUID.fromString(workshopId), caller.userId());
        }
        UUID organisationId = organisationId(workshopId);
        JobCreateDecision meter = organisationId == null
                ? new JobCreateDecision(false, 0, Integer.MAX_VALUE, null)
                : entitlements.checkJobCreate(organisationId, context(actorKind, request));
        if (actorKind == ActorKind.TECHNICIAN) {
            checkCreateRateLimit(actorId);
        }
        if (request == null) {
            throw ApiException.validation("JOB_VALIDATION_FAILED", "Job validation failed",
                    List.of(field("request", "REQUEST_REQUIRED")));
        }
        List<FieldIssue> issues = validateVehicle(request.customerName(), request.customerPhone(),
                request.customerEmail(), request.vehicleVin(), request.vehicleMake(),
                request.vehicleModel(), request.vehicleYear(), request.vehiclePlate(),
                request.odometerValue(), request.odometerUnit(), request.transmission(),
                request.fuelType(), request.preferredLanguage());
        if (actorKind == ActorKind.TECHNICIAN && !Boolean.TRUE.equals(request.consentGranted())) {
            issues.add(field("consentGranted", "REQUIRED"));
        }
        if (issues.size() > 0) {
            throw ApiException.validation("JOB_VALIDATION_FAILED", "Job validation failed", issues);
        }
        TemplateVersionRow template = requirePublishedTemplate(workshopId,
                request.templateVersionId(),
                actorKind == ActorKind.TECHNICIAN
                        && Boolean.TRUE.equals(request.offlineReplay()));
        if (actorKind == ActorKind.TECHNICIAN
                && !Boolean.TRUE.equals(request.offlineReplay())
                && !store.isSelfServiceEnabled(template.versionId())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TEMPLATE_NOT_SELF_SERVICE",
                    "error.job.templateNotSelfService",
                    "This template is not enabled for technician self-service");
        }
        String technicianId;
        if (actorKind == ActorKind.ADMIN) {
            technicianId = trimToNull(request.assignedTechnicianId());
            if (technicianId != null) {
                requireActiveTechnician(workshopId, technicianId);
            }
        } else {
            String requestedAssignee = trimToNull(request.assignedTechnicianId());
            if (requestedAssignee != null && !requestedAssignee.equals(actorId)) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "ASSIGNEE_FORCED",
                        "error.job.assigneeForced",
                        "Technician-created jobs are always assigned to their creator");
            }
            technicianId = requireActiveTechnician(workshopId, actorId);
        }
        LocalDateTime scheduledAt = parseDateTime(request.scheduledAt());
        validateDuration(scheduledAt, request.durationMinutes());
        if (technicianId != null) {
            assertAvailable(workshopId, technicianId, null, scheduledAt,
                    request.durationMinutes());
        }
        boolean consent = Boolean.TRUE.equals(request.consentGranted());
        String status = technicianId != null ? "ASSIGNED"
                : (scheduledAt != null ? "SCHEDULED" : "DRAFT");
        // M7-08 activation: "first job" is decided before the insert by one
        // EXISTS on the org index (demo tenant excluded); the counter fires
        // after everything else succeeded (same in-transaction convention as
        // the other business counters - a rollback can over-count by one,
        // billing meters stay the transactional rows).
        boolean firstJob = organisationId != null
                && store.isFirstJobForOrganisation(organisationId);
        String reference = reference(workshopId);
        String source = actorKind.name();
        String jobId =
                store.insertJob(
                        new JobRow(
                                null,
                                workshopId,
                                reference,
                                status,
                                "NOT_SUBMITTED",
                                "UNPUBLISHED",
                                template.versionId(),
                                technicianId,
                                request.customerName().trim(),
                                request.customerPhone().trim(),
                                trimToNull(request.customerEmail()),
                                request.vehicleVin().trim().toUpperCase(Locale.ROOT),
                                request.vehicleMake().trim(),
                                request.vehicleModel().trim(),
                                request.vehicleYear(),
                                request.vehiclePlate().trim().toUpperCase(Locale.ROOT),
                                request.odometerValue(),
                                request.odometerUnit().trim().toUpperCase(Locale.ROOT),
                                request.transmission().trim().toUpperCase(Locale.ROOT),
                                request.fuelType().trim().toUpperCase(Locale.ROOT),
                                normalizeLanguage(request.preferredLanguage()),
                                scheduledAt,
                                null,
                                null,
                                null,
                                null,
                                null,
                                null,
                                null,
                                null,
                                null,
                                null,
                                false,
                                null,
                                consent,
                                false,
                                actorId,
                                null,
                                null,
                                0,
                                request.durationMinutes(),
                                null,
                                null,
                                source));
        store.copyTemplateContext(jobId, template.versionId());
        // M1-12: the snapshot is pinned in the same transaction as the job row,
        // from the validated published version captured at creation. The
        // offline replay path is this same create (frozen templateVersionId),
        // so replay pins server-side from the captured version.
        pin.pinAtCreation(jobId, template.versionId());
        if (actorKind == ActorKind.TECHNICIAN) {
            store.initializeAcceptedAssignmentStatus(jobId);
            store.insertAssignment(jobId, technicianId, actorId, "Self-created job", "ACCEPTED");
            notifyBranchAdminsOfTechnicianJob(workshopId, jobId, reference, actorId);
        } else {
            store.initializeAssignmentStatus(jobId, technicianId != null);
            if (technicianId != null) {
                store.insertAssignment(jobId, technicianId, actorId, "Created with assignment");
                notify(workshopId, technicianId, "JOB_ASSIGNED", Map.of(
                        "jobId", jobId, "reference", reference));
            }
        }
        store.insertHistory(jobId, null, status, actorId, "Job created");
        JobRow created = store.findJob(workshopId, jobId).orElseThrow();
        Map<String, Object> auditAfter = new LinkedHashMap<>();
        auditAfter.put("reference", reference);
        auditAfter.put("status", status);
        auditAfter.put("templateVersionId", template.versionId());
        auditAfter.put("source", source);
        if (meter.overLimit()) {
            // §C: replayed overage is flagged in the audit payload (billed next period).
            auditAfter.put("meterOverLimit", true);
            auditAfter.put("meterUsed", meter.used());
            auditAfter.put("meterLimit", meter.limit());
        }
        audit.record(caller, "JOB_CREATED", "JOB", jobId, null, auditAfter, null, null);
        if (organisationId != null) {
            usage.incrementJobs(organisationId);
            // M5-04 outbox writer: same transaction as the job row, so a
            // rollback leaves neither the job nor the webhook event.
            outbox.publish("JOB", jobId, WebhookEventType.JOB_CREATED, organisationId,
                    Map.of("jobId", jobId, "reference", reference, "status", status,
                            "workshopId", workshopId));
        }
        if (firstJob) {
            meterRegistry.counter("truereport.first.job.created", "source", source).increment();
        }
        return created;
    }

    /**
     * M3-02/JC-08: the offline replay is the only context allowed to exceed the
     * hard job meter, and only the technician path can be a replay. The admin
     * path ignores the marker so online admin creates always enforce §G.
     */
    private static JobCreateContext context(ActorKind actorKind, CreateJobRequest request) {
        return actorKind == ActorKind.TECHNICIAN && request != null
                && Boolean.TRUE.equals(request.offlineReplay())
                ? JobCreateContext.REPLAY
                : JobCreateContext.ONLINE;
    }

    private UUID organisationId(String workshopId) {
        return workshops.findById(UUID.fromString(workshopId))
                .map(Workshop::getOrganisationId)
                .orElse(null);
    }

    // ---------------------------------------------------------------- guards

    private String requireCreateWorkshop(CurrentUser caller, ActorKind actorKind) {
        boolean roleOk = actorKind == ActorKind.ADMIN
                ? caller.isWorkshopAdmin()
                : caller.isTechnician();
        if (!roleOk || caller.workshopId() == null) {
            throw ApiException.forbidden();
        }
        return caller.workshopId().toString();
    }

    private void requireTechnicianCreateAllowed(UUID workshopId, UUID userId) {
        Workshop workshop = workshops.findById(workshopId).orElseThrow(ApiException::forbidden);
        Boolean override = memberships.findByWorkshopIdAndUserId(workshopId, userId)
                .map(WorkshopMembership::getCanCreateJobs)
                .orElse(null);
        boolean allowed = override != null ? override : workshop.isTechnicianCreateJobs();
        if (!allowed) {
            throw new ApiException(HttpStatus.FORBIDDEN, "JOB_CREATE_DISABLED",
                    "error.job.createDisabled",
                    "Technician job creation is disabled for this branch or technician");
        }
    }

    private void checkCreateRateLimit(String userId) {
        RateLimitStore.Decision decision = rateLimitStore.hit(
                "job-create:" + userId, RATE_WINDOW, ratePerUserPerHour);
        if (!decision.allowed()) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "JOB_CREATE_RATE_LIMITED",
                    "error.job.createRateLimited",
                    "Too many jobs created in the last hour; try again later");
        }
    }

    TemplateVersionRow requirePublishedTemplate(String workshopId, String versionId,
                                                boolean offlineReplay) {
        if (isBlank(versionId)) {
            throw ApiException.validation("TEMPLATE_REQUIRED", "Template is required",
                    List.of(field("templateVersionId", "REQUIRED")));
        }
        UUID organisationId = organisationId(workshopId);
        if (offlineReplay) {
            // Q140 documented default (founder-open): an offline-created job
            // replays its retained configuration even when the template was
            // retired in the meantime - versions are immutable, so the pin is
            // still safe. New online jobs on a retired template stay blocked.
            return store.templateVersionForReplay(versionId, workshopId, organisationId)
                    .orElseThrow(() -> notFound("TEMPLATE_NOT_FOUND", "error.template.notFound",
                            "Template not found"));
        }
        TemplateVersionRow template = store.templateVersion(versionId, workshopId,
                        organisationId)
                .orElseThrow(() -> notFound("TEMPLATE_NOT_FOUND", "error.template.notFound",
                        "Template not found"));
        if (!"PUBLISHED".equals(template.status()) || !"ACTIVE".equals(template.templateStatus())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TEMPLATE_NOT_PUBLISHED",
                    "error.job.templateNotPublished", "The template must be published");
        }
        if (store.hasRetiredTemplateItems(versionId)) {
            throw ApiException.unprocessable(
                    "TEMPLATE_CONTAINS_RETIRED_ITEMS",
                    "The selected template contains retired inspection items and cannot start new jobs");
        }
        return template;
    }

    String requireActiveTechnician(String workshopId, String technicianId) {
        UUID userId;
        try {
            userId = UUID.fromString(technicianId);
        } catch (IllegalArgumentException exception) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TECHNICIAN_NOT_FOUND",
                    "error.job.technicianNotActive", "Technician is not active in this workshop");
        }
        WorkshopMembership membership = memberships.lockForScheduling(
                        UUID.fromString(workshopId), userId)
                .filter(value -> "ACTIVE".equals(value.getStatus()))
                .filter(value -> value.getRole() == WorkshopRole.TECHNICIAN)
                .orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                        "TECHNICIAN_NOT_FOUND", "error.job.technicianNotActive",
                        "Technician is not active in this workshop"));
        return membership.getUserId().toString();
    }

    void validateDuration(LocalDateTime start, Integer duration) {
        if ((start != null && duration == null)
                || (duration != null && duration <= 0)
                || (start != null && start.plusMinutes(duration).getYear() > 9999)) {
            throw ApiException.unprocessable(
                    "DURATION_INVALID", "A scheduled job needs a positive duration in minutes");
        }
    }

    void assertAvailable(
            String workshopId,
            String technicianId,
            String jobId,
            LocalDateTime start,
            Integer duration) {
        if (store.hasScheduleConflict(workshopId, technicianId, jobId, start, duration)) {
            throw ApiException.conflict(
                    "TECHNICIAN_SCHEDULE_CONFLICT",
                    "This technician already has a booking during the selected interval");
        }
    }

    List<FieldIssue> validateVehicle(String customerName, String customerPhone,
                                     String customerEmail, String vin, String make,
                                     String model, Integer year, String plate,
                                     Integer odometer, String odometerUnit,
                                     String transmission, String fuel,
                                     String preferredLanguage) {
        List<FieldIssue> issues = new ArrayList<>();
        required(issues, "customerName", customerName);
        required(issues, "customerPhone", customerPhone);
        if (!isBlank(customerEmail)
                && !customerEmail.trim().matches("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")) {
            issues.add(field("customerEmail", "EMAIL_INVALID"));
        }
        required(issues, "vehicleVin", vin);
        if (!isBlank(vin) && !vin.trim().toUpperCase(Locale.ROOT).matches("[A-HJ-NPR-Z0-9]{17}")) {
            issues.add(field("vehicleVin", "VIN_INVALID"));
        }
        required(issues, "vehicleMake", make);
        required(issues, "vehicleModel", model);
        if (year == null || year < 1900 || year > 2100) {
            issues.add(field("vehicleYear", "YEAR_INVALID"));
        }
        required(issues, "vehiclePlate", plate);
        if (odometer == null || odometer < 0) {
            issues.add(field("odometerValue", "ODOMETER_INVALID"));
        }
        required(issues, "odometerUnit", odometerUnit);
        required(issues, "transmission", transmission);
        required(issues, "fuelType", fuel);
        String language = normalizeLanguage(preferredLanguage);
        if (!languageCatalog.isSupported(language)) {
            issues.add(field("preferredLanguage", "LANGUAGE_INVALID"));
        }
        return issues;
    }

    String normalizeLanguage(String value) {
        return isBlank(value) ? languageCatalog.defaultLanguage()
                : languageCatalog.normalize(value);
    }

    LocalDateTime parseDateTime(String value) {
        if (isBlank(value)) {
            return null;
        }
        try {
            return InstantTimes.parseStoredUtc(value);
        } catch (DateTimeParseException exception) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "SCHEDULE_INVALID",
                    "error.job.scheduleInvalid", "Scheduled time is invalid");
        }
    }

    // --------------------------------------------------------------- helpers

    private String reference(String workshopId) {
        for (int attempt = 0; attempt < 20; attempt++) {
            String candidate = "JOB-" + UuidV7.generate().toString()
                    .replace("-", "").substring(24, 32).toUpperCase(Locale.ROOT);
            if (!store.referenceExists(workshopId, candidate)) {
                return candidate;
            }
        }
        throw new IllegalStateException("Unable to allocate a unique job reference");
    }

    private void notify(String workshopId, String userId, String type, Map<String, ?> payload) {
        if (userId == null) {
            return;
        }
        try {
            store.insertNotification(workshopId, userId, type,
                    objectMapper.writeValueAsString(payload));
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("Unable to serialize payload", exception);
        }
        // M5-07: the same notification also nudges the recipient's devices
        // (after commit, best-effort - never part of this transaction).
        push.sendToUser(userId, workshopId, type, payload);
    }

    /**
     * JC-07 / FIXES.4: a technician-created job notifies the ACTIVE branch
     * admins of that branch only. Org owners/admins are deliberately not
     * recipients unless they also hold a branch-admin membership, and the
     * creating technician is never notified.
     */
    private void notifyBranchAdminsOfTechnicianJob(
            String workshopId, String jobId, String reference, String creatorId) {
        for (WorkshopMembership member :
                memberships.findByWorkshopIdAndStatusOrderByRoleAsc(
                        UUID.fromString(workshopId), "ACTIVE")) {
            if (member.getRole() != WorkshopRole.WORKSHOP_ADMIN) {
                continue;
            }
            String recipientId = member.getUserId().toString();
            if (recipientId.equals(creatorId)) {
                continue;
            }
            notify(workshopId, recipientId, "JOB_CREATED_BY_TECHNICIAN",
                    Map.of("jobId", jobId, "reference", reference));
        }
    }

    private static void required(List<FieldIssue> issues, String field, String value) {
        if (isBlank(value)) {
            issues.add(field(field, "REQUIRED"));
        }
    }

    private static FieldIssue field(String field, String code) {
        return FieldIssue.of(field, code, "error.field.invalid");
    }

    private static String trimToNull(String value) {
        return isBlank(value) ? null : value.trim();
    }

    private static boolean isBlank(String value) {
        return value == null || value.isBlank();
    }

    private static ApiException notFound(String code, String messageKey, String message) {
        return new ApiException(HttpStatus.NOT_FOUND, code, messageKey, message);
    }
}
