package com.truereport.jobs;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.jobs.PlatformJobStore.AssignmentRow;
import com.truereport.jobs.PlatformJobStore.AssignedCountRow;
import com.truereport.jobs.PlatformJobStore.DailyCountRow;
import com.truereport.jobs.PlatformJobStore.DocumentRow;
import com.truereport.jobs.PlatformJobStore.JobRow;
import com.truereport.jobs.PlatformJobStore.LinkRow;
import com.truereport.jobs.PlatformJobStore.QualityRow;
import com.truereport.jobs.PlatformJobStore.ReportCountsRow;
import com.truereport.jobs.PlatformJobStore.ReportIssueValueRow;
import com.truereport.jobs.PlatformJobStore.ReportItemRow;
import com.truereport.jobs.PlatformJobStore.ReportVersionRow;
import com.truereport.reports.FindingNoteComposer;
import com.truereport.jobs.PlatformJobStore.ResultRow;
import com.truereport.jobs.PlatformJobStore.TemplateItemRow;
import com.truereport.jobs.PlatformJobStore.TemplateVersionRow;
import com.truereport.jobs.api.WorkshopDashboardDtos.ActivityDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.CustomerLoadDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.CustomerSummaryDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.DailyFlowDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.GradeCountDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.QualityDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.ReportSummaryDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.StaffLoadDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.StaffSummaryDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.TemplateUsageDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.TurnaroundDto;
import com.truereport.jobs.api.WorkshopDashboardDtos.WorkshopDashboardDto;
import com.truereport.jobs.api.WorkshopJobDtos.AllowedActionDto;
import com.truereport.jobs.api.WorkshopJobDtos.ApproveJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.AssignTechnicianRequest;
import com.truereport.jobs.api.WorkshopJobDtos.AssignmentDto;
import com.truereport.jobs.api.WorkshopJobDtos.AvailableTemplateDto;
import com.truereport.jobs.api.WorkshopJobDtos.CancelJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.ChecklistItemDto;
import com.truereport.shared.text.CustomerNames;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.JobConsentRequest;
import com.truereport.jobs.api.WorkshopJobDtos.JobDto;
import com.truereport.jobs.api.WorkshopJobDtos.JobPageDto;
import com.truereport.jobs.api.WorkshopJobDtos.JobStatusCountsDto;
import com.truereport.jobs.api.WorkshopJobDtos.NotificationDto;
import com.truereport.jobs.api.WorkshopJobDtos.PatchJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.PublishChecklistDto;
import com.truereport.jobs.api.WorkshopJobDtos.PublishJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.PublicLinkDto;
import com.truereport.jobs.api.WorkshopJobDtos.RejectJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.ReportDocumentDto;
import com.truereport.jobs.api.WorkshopJobDtos.ReviewDto;
import com.truereport.jobs.api.WorkshopJobDtos.ReviewFindingDto;
import com.truereport.jobs.api.WorkshopJobDtos.TemplateItemDto;
import com.truereport.jobs.api.WorkshopJobDtos.TemplateVersionDetailDto;
import com.truereport.jobs.api.WorkshopJobDtos.UpdateJobRequest;
import com.truereport.reference.ReferenceRepository;
import com.truereport.billing.EntitlementService;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.idempotency.IdempotencyService;
import com.truereport.shared.outbox.OutboxWriter;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.taxonomy.JobStatuses;
import com.truereport.shared.time.InstantTimes;
import com.truereport.shared.time.WallClockTimes;
import com.truereport.shared.web.PageValidator;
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

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

@Service
public class WorkshopJobAdminService {

    private static final Set<String> STATUSES = Set.copyOf(JobStatuses.ALL);
    private static final Set<String> EDITABLE_STATUSES = Set.of(
            "DRAFT", "SCHEDULED", "ASSIGNED", "IN_PROGRESS");
    private static final Set<String> ASSIGNABLE_STATUSES = Set.of(
            "DRAFT", "SCHEDULED", "ASSIGNED", "IN_PROGRESS");

    private static final List<String> GRADE_ORDER = List.of("A", "B", "C", "D");

    private static final List<String> ACTION_ORDER =
            List.of(
                    "EDIT",
                    "RESCHEDULE",
                    "ASSIGN",
                    "UNASSIGN",
                    "CONSENT",
                    "APPROVE",
                    "REJECT",
                    "REOPEN",
                    "PUBLISH",
                    "UNPUBLISH",
                    "ROTATE_TOKEN",
                    "REVOKE",
                    "ACKNOWLEDGE",
                    "CLOSE",
                    "CANCEL");

    private static final Map<String, AllowedActionDto> ACTION_DEFINITIONS =
            Map.ofEntries(
                    Map.entry(
                            "ACKNOWLEDGE",
                            new AllowedActionDto(
                                    "ACKNOWLEDGE", "jobsAcknowledge", "success", true, false)),
                    Map.entry(
                            "CLOSE",
                            new AllowedActionDto("CLOSE", "jobsClose", "neutral", true, false)),
                    Map.entry(
                            "EDIT",
                            new AllowedActionDto("EDIT", "jobsEdit", "neutral", false, false)),
                    Map.entry(
                            "RESCHEDULE",
                            new AllowedActionDto(
                                    "RESCHEDULE", "jobsReschedule", "neutral", false, false)),
                    Map.entry(
                            "UNASSIGN",
                            new AllowedActionDto(
                                    "UNASSIGN", "jobsUnassign", "warning", true, false)),
                    Map.entry(
                            "REOPEN",
                            new AllowedActionDto("REOPEN", "jobsReopen", "warning", true, false)),
                    Map.entry(
                            "ASSIGN",
                            new AllowedActionDto(
                                    "ASSIGN", "jobsAssignTechnician", "neutral", false, false)),
                    Map.entry(
                            "CONSENT",
                            new AllowedActionDto(
                                    "CONSENT", "consentPublicLink", "info", false, false)),
                    Map.entry(
                            "APPROVE",
                            new AllowedActionDto(
                                    "APPROVE", "jobsApprove", "success", false, false)),
                    Map.entry(
                            "REJECT",
                            new AllowedActionDto("REJECT", "jobsReject", "danger", true, false)),
                    Map.entry(
                            "PUBLISH",
                            new AllowedActionDto(
                                    "PUBLISH", "jobsPublishNow", "success", false, true)),
                    Map.entry(
                            "UNPUBLISH",
                            new AllowedActionDto(
                                    "UNPUBLISH", "jobsUnpublish", "warning", true, false)),
                    Map.entry(
                            "ROTATE_TOKEN",
                            new AllowedActionDto(
                                    "ROTATE_TOKEN", "jobsRotateToken", "info", false, false)),
                    Map.entry(
                            "REVOKE",
                            new AllowedActionDto("REVOKE", "jobsRevoke", "danger", true, false)),
                    Map.entry(
                            "CANCEL",
                            new AllowedActionDto("CANCEL", "cancelJob", "danger", true, false)));

    private final PlatformJobStore store;
    private final JobCreationService creation;
    private final JobNotificationInbox notificationInbox;
    private final com.truereport.shared.storage.ObjectStorage storage;
    private final WorkshopMembershipRepository memberships;
    private final WorkshopRepository workshops;
    private final UserRepository users;
    private final FieldAuditService audit;

    private final IdempotencyService idempotency;
    private final PlatformJobDocumentService documents;
    private final CleanEvidencePublicationService publicEvidence;
    private final PlatformJobTokenService tokens;
    private final ReferenceRepository reference;
    private final PlatformQrService qr;
    private final ObjectMapper objectMapper;
    private final String publicBaseUrl;
    private final com.truereport.shared.i18n.TranslationReviewGate reviewGate;
    private final com.truereport.shared.i18n.LanguageCatalog languageCatalog;
    private final com.truereport.shared.i18n.ContentTranslationService contentTranslations;
    private final com.truereport.shared.i18n.RequestLanguageContext languageContext;
    private final EntitlementService entitlements;
    private final OutboxWriter outbox;
    private final com.truereport.push.PushSender push;
    private final MeterRegistry meterRegistry;

    public WorkshopJobAdminService(
            PlatformJobStore store,
            JobCreationService creation,
            JobNotificationInbox notificationInbox,
            com.truereport.shared.storage.ObjectStorage storage,
            WorkshopMembershipRepository memberships,
            WorkshopRepository workshops,
            UserRepository users,
            FieldAuditService audit,
            IdempotencyService idempotency,
            PlatformJobDocumentService documents,
            CleanEvidencePublicationService publicEvidence,
            PlatformJobTokenService tokens,
            PlatformQrService qr,
            ReferenceRepository reference,
            ObjectMapper objectMapper,
            com.truereport.shared.i18n.TranslationReviewGate reviewGate,
            com.truereport.shared.i18n.LanguageCatalog languageCatalog,
            com.truereport.shared.i18n.ContentTranslationService contentTranslations,
            com.truereport.shared.i18n.RequestLanguageContext languageContext,
            @Value("${truereport.report.public-base-url:}") String publicBaseUrl,
            EntitlementService entitlements,
            OutboxWriter outbox,
            com.truereport.push.PushSender push,
            MeterRegistry meterRegistry) {
        this.store = store;
        this.creation = creation;
        this.notificationInbox = notificationInbox;
        this.storage = storage;
        this.memberships = memberships;
        this.workshops = workshops;
        this.users = users;
        this.audit = audit;

        this.idempotency = idempotency;
        this.documents = documents;
        this.publicEvidence = publicEvidence;
        this.tokens = tokens;
        this.qr = qr;
        this.reference = reference;
        this.objectMapper = objectMapper;
        this.reviewGate = reviewGate;
        this.languageCatalog = languageCatalog;
        this.contentTranslations = contentTranslations;
        this.languageContext = languageContext;
        this.publicBaseUrl = publicBaseUrl.endsWith("/")
                ? publicBaseUrl.substring(0, publicBaseUrl.length() - 1) : publicBaseUrl;
        this.entitlements = entitlements;
        this.outbox = outbox;
        this.push = push;
        this.meterRegistry = meterRegistry;
    }

    // ------------------------------------------------------------- templates

    @Transactional(readOnly = true)
    public List<AvailableTemplateDto> availableTemplates(CurrentUser caller) {
        String workshopId = requireWorkshop(caller);
        String lang = languageContext.activeLanguage();
        return store.availableTemplates(workshopId, caller.organisationId()).stream()
                .map(row ->
                        new AvailableTemplateDto(
                                row.versionId(),
                                row.templateId(),
                                row.code(),
                                row.scope(),
                                contentTranslations.resolve(
                                        "TEMPLATE", row.templateId(), "name", lang, row.name()),
                                row.versionNo(),
                                store.templateItemCount(row.versionId())))
                .toList();
    }

    @Transactional(readOnly = true)
    public TemplateVersionDetailDto templateVersion(CurrentUser caller, String versionId) {
        String workshopId = requireWorkshop(caller);
        String lang = languageContext.activeLanguage();
        TemplateVersionRow version = store.templateVersion(versionId, workshopId,
                        caller.organisationId())
                .orElseThrow(() -> notFound("TEMPLATE_NOT_FOUND", "error.template.notFound",
                        "Template not found"));
        List<TemplateItemDto> items = store.templateItems(versionId).stream()
                .map(item -> templateItemDto(item, lang))
                .toList();
        return new TemplateVersionDetailDto(
                version.versionId(),
                version.templateId(),
                version.code(),
                contentTranslations.resolve(
                        "TEMPLATE", version.templateId(), "name", lang, version.name()),
                version.versionNo(),
                version.status(),
                items);
    }

    // ------------------------------------------------------------------ jobs

    @Transactional(readOnly = true)
    public JobPageDto listJobs(CurrentUser caller, int page, int size, String status,
                               String search, String from, String to) {
        String workshopId = requireWorkshop(caller);
        String filter = validateStatus(status);
        PageValidator.ValidatedPage paging = PageValidator.validate(page, size);
        int safePage = paging.page();
        int safeSize = paging.size();
        LocalDateTime fromDate = parseDate(from, true);
        LocalDateTime toDate = parseDate(to, false);
        List<JobRow> rows = store.listJobs(workshopId, filter, search, fromDate, toDate,
                safePage * safeSize, safeSize);
        long total = store.countJobs(workshopId, filter, search, fromDate, toDate);
        int totalPages = safeSize == 0 ? 0 : (int) Math.ceil((double) total / safeSize);
        var templates =
                store.templateVersions(
                        rows.stream()
                                .map(JobRow::templateVersionId)
                                .collect(java.util.stream.Collectors.toSet()),
                        workshopId, caller.organisationId());
        var staffIds =
                rows.stream()
                        .flatMap(row -> java.util.stream.Stream.of(
                                row.assignedTechnicianId(), row.createdBy()))
                        .filter(java.util.Objects::nonNull)
                        .filter(WorkshopJobAdminService::isUuid)
                        .map(UUID::fromString)
                        .distinct()
                        .toList();
        var userNames =
                users.findAllById(staffIds).stream()
                        .collect(
                                java.util.stream.Collectors.toMap(
                                        user -> user.getId().toString(), User::getDisplayName));
        var warnings = store.duplicateVinWarnings(rows, workshopId);
        var sources = new java.util.LinkedHashMap<String, Map<String, String>>();
        for (var template : templates.values())
            sources.put(template.templateId(), Map.of("name", template.name()));
        var localized =
                contentTranslations.resolveMany(
                        "TEMPLATE", sources, languageContext.activeLanguage());
        var names = new java.util.HashMap<String, String>();
        for (var template : templates.values())
            names.put(template.versionId(), localized.get(template.templateId()).get("name"));
        var activeLinks =
                store.activeLinkJobIds(
                        workshopId,
                        rows.stream().map(JobRow::id).collect(java.util.stream.Collectors.toSet()));
        return new JobPageDto(
                rows.stream()
                        .map(row ->
                                jobDto(
                                        row,
                                        caller,
                                        templates.get(row.templateVersionId()),
                                        names.get(row.templateVersionId()),
                                        userNames.get(row.assignedTechnicianId()),
                                        userNames.get(row.createdBy()),
                                        warnings.getOrDefault(row.id(), List.of()),
                                        activeLinks.contains(row.id())))
                        .toList(),
                safePage,
                safeSize,
                total,
                totalPages);
    }

    @Transactional(readOnly = true)
    public JobStatusCountsDto counts(CurrentUser caller) {
        String workshopId = requireWorkshop(caller);
        Map<String, Long> counts = store.statusCounts(workshopId);
        long total = counts.values().stream().mapToLong(Long::longValue).sum();
        return new JobStatusCountsDto(
                counts.getOrDefault("DRAFT", 0L),
                counts.getOrDefault("SCHEDULED", 0L),
                counts.getOrDefault("ASSIGNED", 0L),
                counts.getOrDefault("IN_PROGRESS", 0L),
                counts.getOrDefault("PENDING_REVIEW", 0L),
                counts.getOrDefault("APPROVED", 0L),
                counts.getOrDefault("PUBLISHED", 0L),
                counts.getOrDefault("REJECTED", 0L),
                counts.getOrDefault("CANCELLED", 0L),
                total,
                counts.getOrDefault("CLOSED", 0L));
    }

    @Transactional(readOnly = true)
    public WorkshopDashboardDto dashboard(CurrentUser caller, int days) {
        String workshopId = requireWorkshop(caller);
        int window = Math.min(90, Math.max(1, days));
        LocalDate today = LocalDate.now(WallClockTimes.DUBAI);
        LocalDate fromDay = today.minusDays(window - 1L);
        LocalDateTime from = InstantTimes.dubaiDayBoundUtc(fromDay, true);

        Map<LocalDate, long[]> byDay = new LinkedHashMap<>();
        for (int index = 0; index < window; index++) {
            byDay.put(fromDay.plusDays(index), new long[2]);
        }
        for (DailyCountRow row : store.createdPerDay(workshopId, from)) {
            long[] cell = byDay.get(row.date());
            if (cell != null) {
                cell[0] = row.count();
            }
        }
        for (DailyCountRow row : store.publishedPerDay(workshopId, from)) {
            long[] cell = byDay.get(row.date());
            if (cell != null) {
                cell[1] = row.count();
            }
        }
        List<DailyFlowDto> trend = new ArrayList<>(window);
        for (Map.Entry<LocalDate, long[]> entry : byDay.entrySet()) {
            trend.add(new DailyFlowDto(entry.getKey().toString(),
                    entry.getValue()[0], entry.getValue()[1]));
        }
        DailyFlowDto todayFlow = trend.isEmpty()
                ? new DailyFlowDto(today.toString(), 0, 0)
                : trend.get(trend.size() - 1);

        var turnaround = store.turnaround(workshopId, from);
        Long averageMinutes = turnaround.averageMinutes();
        int turnarounds = turnaround.completedJobs();

        LocalDateTime previousFrom = InstantTimes.dubaiDayBoundUtc(fromDay.minusDays(window), true);
        long previousCreated = store.countCreatedBetween(workshopId, previousFrom, from);
        long previousPublished = store.countPublishedBetween(workshopId, previousFrom, from);

        QualityRow qualityRow = store.quality(workshopId, from);
        int safetyCappedJobs = store.safetyCapCount(workshopId, from);
        Map<String, Long> gradeMap = new LinkedHashMap<>();
        for (String grade : GRADE_ORDER) {
            gradeMap.put(grade, 0L);
        }
        for (PlatformJobStore.GradeCountRow row : store.gradeCounts(workshopId, from)) {
            if (row.grade() != null) {
                gradeMap.merge(row.grade().toUpperCase(Locale.ROOT), row.count(), Long::sum);
            }
        }
        List<GradeCountDto> grades = gradeMap.entrySet().stream()
                .map(entry -> new GradeCountDto(entry.getKey(), entry.getValue()))
                .toList();
        QualityDto quality = new QualityDto(
                qualityRow.averageScore() == null
                        ? null
                        : (int) Math.round(qualityRow.averageScore()),
                qualityRow.scoredJobs(),
                safetyCappedJobs,
                grades);

        List<WorkshopMembership> activeStaff =
                memberships.findByWorkshopIdAndStatusOrderByRoleAsc(
                        UUID.fromString(workshopId), "ACTIVE");
        int technicians = (int) activeStaff.stream()
                .filter(member -> member.getRole() == WorkshopRole.TECHNICIAN)
                .count();
        List<AssignedCountRow> openRows = new ArrayList<>(store.openJobsByTechnician(workshopId));
        openRows.sort(Comparator.comparingLong(AssignedCountRow::count).reversed());
        Map<String, Long> completedByTechnician = new LinkedHashMap<>();
        for (AssignedCountRow row : store.completedByTechnician(workshopId, from)) {
            completedByTechnician.put(row.technicianId(), row.count());
        }
        List<StaffLoadDto> topStaff = new ArrayList<>();
        for (AssignedCountRow row : openRows) {
            if (topStaff.size() >= 5) {
                break;
            }
            topStaff.add(new StaffLoadDto(row.technicianId(), displayName(row.technicianId()),
                    row.count(), completedByTechnician.getOrDefault(row.technicianId(), 0L)));
        }
        StaffSummaryDto staff = new StaffSummaryDto(technicians, openRows.size(), topStaff);

        var customerCounts = store.customerCounts(workshopId, from);
        List<CustomerLoadDto> topCustomers =
                store.topCustomers(workshopId, from).stream()
                        .map(row -> new CustomerLoadDto(row.name(), row.jobs()))
                        .toList();
        CustomerSummaryDto customers =
                new CustomerSummaryDto(
                        customerCounts.served(), customerCounts.repeat(), topCustomers);

        ReportCountsRow reportCounts = store.reportCounts(workshopId, from);
        ReportSummaryDto reports = new ReportSummaryDto(
                reportCounts.versions(), reportCounts.published(),
                reportCounts.documents(), reportCounts.readyDocuments(),
                reportCounts.failedDocuments(), reportCounts.exportBytes(),
                reportCounts.activeLinks(), reportCounts.revokedLinks());

        String lang = languageContext.activeLanguage();
        List<TemplateUsageDto> topTemplates =
                store.topTemplates(workshopId, from, 5).stream()
                        .map(row ->
                                new TemplateUsageDto(
                                        row.templateId(),
                                        contentTranslations.resolve(
                                                "TEMPLATE",
                                                row.templateId(),
                                                "name",
                                                lang,
                                                row.name()),
                                        row.jobs(),
                                        row.published()))
                        .toList();

        List<ActivityDto> activity = store.recentActivity(workshopId, 8).stream()
                .map(row -> new ActivityDto(row.jobId(), str(row.occurredAt()),
                        displayName(row.actorId()), row.fromStatus(), row.toStatus(),
                        row.reference()))
                .toList();

        return new WorkshopDashboardDto(window, InstantTimes.formatUtc(LocalDateTime.now(ZoneOffset.UTC)),
                todayFlow, previousCreated, previousPublished, trend,
                new TurnaroundDto(averageMinutes, turnarounds),
                quality, staff, customers, reports, topTemplates, activity);
    }

    @Transactional(readOnly = true)
    public JobDto job(CurrentUser caller, String jobId) {
        String workshopId = requireWorkshop(caller);
        return jobDto(store.findJob(workshopId, jobId)
                .orElseThrow(() -> notFound("JOB_NOT_FOUND", "error.job.notFound",
                        "Job not found")), caller);
    }

    @Transactional
    public JobDto create(CurrentUser caller, CreateJobRequest request, String idempotencyKey) {
        // Pre-replay guard kept in this exact position: the original create checked
        // the caller before touching the idempotency store, and that order is observable.
        requireWorkshop(caller);
        String endpoint = "POST /api/v1/workshop/jobs";
        String actorId = caller.userId().toString();
        Optional<JobDto> replay = replay(actorId, endpoint, idempotencyKey, JobDto.class);
        if (replay.isPresent()) {
            return replay.get();
        }
        JobRow created = creation.create(caller, request, JobCreationService.ActorKind.ADMIN);
        JobDto dto = jobDto(created, caller);
        storeIdempotent(actorId, endpoint, idempotencyKey, 201, dto);
        return dto;
    }

    @Transactional
    public JobDto patch(CurrentUser caller, String jobId, PatchJobRequest request) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!EDITABLE_STATUSES.contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "JOB_NOT_EDITABLE",
                    "error.job.statusInvalid",
                    "Customer and vehicle details can only be edited before finalization");
        }
        if (request == null) {
            throw ApiException.validation("JOB_VALIDATION_FAILED", "Job validation failed",
                    List.of(field("request", "REQUEST_REQUIRED")));
        }
        checkVersion(job, request.version());
        String customerName = orKeep(request.customerName(), job.customerName());
        String customerPhone = orKeep(request.customerPhone(), job.customerPhone());
        String customerEmail = orKeep(request.customerEmail(), job.customerEmail());
        String vehicleVin = orKeep(request.vehicleVin(), job.vehicleVin());
        String vehicleMake = orKeep(request.vehicleMake(), job.vehicleMake());
        String vehicleModel = orKeep(request.vehicleModel(), job.vehicleModel());
        Integer vehicleYear = request.vehicleYear() != null ? request.vehicleYear() : job.vehicleYear();
        String vehiclePlate = orKeep(request.vehiclePlate(), job.vehiclePlate());
        Integer odometerValue = request.odometerValue() != null ? request.odometerValue() : job.odometerValue();
        String odometerUnit = orKeep(request.odometerUnit(), job.odometerUnit());
        String transmission = orKeep(request.transmission(), job.transmission());
        String fuelType = orKeep(request.fuelType(), job.fuelType());
        String preferredLanguage = request.preferredLanguage() != null
                ? request.preferredLanguage() : job.preferredLanguage();
        List<FieldIssue> issues = creation.validateVehicle(customerName, customerPhone,
                customerEmail, vehicleVin, vehicleMake,
                vehicleModel, vehicleYear, vehiclePlate,
                odometerValue, odometerUnit, transmission,
                fuelType, preferredLanguage);
        if (issues.size() > 0) {
            throw ApiException.validation("JOB_VALIDATION_FAILED", "Job validation failed", issues);
        }
        int updated = store.updateCustomerVehicle(job, customerName.trim(),
                customerPhone.trim(), trimToNull(customerEmail),
                vehicleVin.trim().toUpperCase(Locale.ROOT),
                vehicleMake.trim(), vehicleModel.trim(),
                vehicleYear, vehiclePlate.trim().toUpperCase(Locale.ROOT),
                odometerValue, odometerUnit.trim().toUpperCase(Locale.ROOT),
                transmission.trim().toUpperCase(Locale.ROOT),
                fuelType.trim().toUpperCase(Locale.ROOT),
                creation.normalizeLanguage(preferredLanguage), job.version());
        if (updated == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        JobRow updatedRow = requireJob(workshopId, jobId);
        audit.record(
                caller,
                "JOB_UPDATED",
                "JOB",
                jobId,
                store.customerVehicleAudit(job),
                store.customerVehicleAudit(updatedRow),
                null,
                null);
        return jobDto(updatedRow, caller);
    }

    @Transactional
    public JobDto update(CurrentUser caller, String jobId, UpdateJobRequest request) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!EDITABLE_STATUSES.contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "JOB_NOT_EDITABLE",
                    "error.job.statusInvalid",
                    "Customer and vehicle details can only be edited before finalization");
        }
        if (request == null) {
            throw ApiException.validation("JOB_VALIDATION_FAILED", "Job validation failed",
                    List.of(field("request", "REQUEST_REQUIRED")));
        }
        checkVersion(job, request.version());
        List<FieldIssue> issues = creation.validateVehicle(request.customerName(), request.customerPhone(),
                request.customerEmail(), request.vehicleVin(), request.vehicleMake(),
                request.vehicleModel(), request.vehicleYear(), request.vehiclePlate(),
                request.odometerValue(), request.odometerUnit(), request.transmission(),
                request.fuelType(), request.preferredLanguage());
        if (issues.size() > 0) {
            throw ApiException.validation("JOB_VALIDATION_FAILED", "Job validation failed", issues);
        }
        int updated = store.updateCustomerVehicle(job, request.customerName().trim(),
                request.customerPhone().trim(), trimToNull(request.customerEmail()),
                request.vehicleVin().trim().toUpperCase(Locale.ROOT),
                request.vehicleMake().trim(), request.vehicleModel().trim(),
                request.vehicleYear(), request.vehiclePlate().trim().toUpperCase(Locale.ROOT),
                request.odometerValue(), request.odometerUnit().trim().toUpperCase(Locale.ROOT),
                request.transmission().trim().toUpperCase(Locale.ROOT),
                request.fuelType().trim().toUpperCase(Locale.ROOT),
                creation.normalizeLanguage(request.preferredLanguage()), job.version());
        if (updated == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        JobRow updatedRow = requireJob(workshopId, jobId);
        audit.record(
                caller,
                "JOB_UPDATED",
                "JOB",
                jobId,
                store.customerVehicleAudit(job),
                store.customerVehicleAudit(updatedRow),
                null,
                null);
        return jobDto(updatedRow, caller);
    }

    @Transactional
    public JobDto assign(CurrentUser caller, String jobId, AssignTechnicianRequest request) {
        String workshopId = requireWorkshop(caller);
        if (request == null || isBlank(request.technicianId())) {
            throw ApiException.validation(
                    "ASSIGNMENT_INVALID",
                    "Assignment is invalid",
                    List.of(field("technicianId", "REQUIRED")));
        }
        String technicianId = creation.requireActiveTechnician(workshopId, request.technicianId());
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!ASSIGNABLE_STATUSES.contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "JOB_NOT_ASSIGNABLE",
                    "error.job.statusInvalid", "Job cannot be assigned in its current state");
        }
        if (request == null || isBlank(request.technicianId())) {
            throw ApiException.validation("ASSIGNMENT_INVALID", "Assignment is invalid",
                    List.of(field("technicianId", "REQUIRED")));
        }
        checkVersion(job, request.version());
        if (technicianId.equals(job.assignedTechnicianId())) {
            throw ApiException.conflict("JOB_ALREADY_ASSIGNED",
                    "Job is already assigned to this technician");
        }
        creation.assertAvailable(workshopId, technicianId, jobId, job.scheduledAt(), job.durationMinutes());
        String reason = trimToNull(request.reason());
        store.closeAssignments(jobId, reason);
        if (job.assignedTechnicianId() != null) {
            notify(
                    workshopId,
                    job.assignedTechnicianId(),
                    "JOB_REASSIGNED",
                    Map.of("jobId", jobId, "reference", job.reference()));
        }
        store.insertAssignment(jobId, technicianId, caller.userId().toString(), reason);
        String nextStatus = "IN_PROGRESS".equals(job.status()) ? "IN_PROGRESS" : "ASSIGNED";
        int updated = store.assign(jobId, job.version(), technicianId, nextStatus);
        if (updated == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        store.insertHistory(jobId, job.status(), nextStatus, caller.userId().toString(), reason);
        audit.record(caller, "JOB_ASSIGNED", "JOB", jobId,
                Map.of("technicianId", String.valueOf(job.assignedTechnicianId())),
                Map.of("technicianId", technicianId), reason, null);
        notify(workshopId, technicianId, "JOB_ASSIGNED",
                Map.of("jobId", jobId, "reference", job.reference()));
        return jobDto(requireJob(workshopId, jobId), caller);
    }

    @Transactional
    public JobDto unassign(
            CurrentUser caller,
            String jobId,
            com.truereport.jobs.api.WorkshopJobDtos.UnassignJobRequest request) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!ASSIGNABLE_STATUSES.contains(job.status()) || job.assignedTechnicianId() == null) {
            throw ApiException.conflict(
                    "JOB_NOT_ASSIGNABLE", "This job has no editable assignment");
        }
        checkVersion(job, request == null ? null : request.version());
        String reason = requireReason(request == null ? null : request.reason());
        return unassignLocked(caller, job, reason);
    }

    private JobDto unassignLocked(CurrentUser caller, JobRow job, String reason) {
        String jobId = job.id(), workshopId = job.workshopId();
        if (store.unassign(jobId, job.version()) == 0)
            throw ApiException.versionConflict("Refresh the job");
        store.closeAssignments(jobId, reason);
        JobRow updated = requireJob(workshopId, jobId);
        store.insertHistory(
                jobId, job.status(), updated.status(), caller.userId().toString(), reason);
        audit.record(
                caller,
                "JOB_UNASSIGNED",
                "JOB",
                jobId,
                Map.of("technicianId", job.assignedTechnicianId(), "status", job.status()),
                Map.of("status", updated.status()),
                reason,
                null);
        notify(
                workshopId,
                job.assignedTechnicianId(),
                "JOB_UNASSIGNED",
                Map.of("jobId", jobId, "reference", job.reference(), "reason", reason));
        return jobDto(updated, caller);
    }

    @Transactional
    public void releaseDisabledAssignments(
            CurrentUser caller, String workshopId, String technicianId, String reason) {
        if (!caller.isPlatformAdmin()
                && (!caller.isWorkshopAdmin()
                        || caller.workshopId() == null
                        || !caller.workshopId().toString().equals(workshopId)))
            throw ApiException.forbidden();
        var membership =
                memberships
                        .lockForScheduling(
                                UUID.fromString(workshopId), UUID.fromString(technicianId))
                        .filter(value ->
                                value.getRole() == WorkshopRole.TECHNICIAN
                                        && "DISABLED".equals(value.getStatus()))
                        .orElseThrow(ApiException::forbidden);
        for (String id : store.openJobsForTechnician(workshopId, technicianId)) {
            unassignLocked(caller, requireLockedJob(workshopId, id), requireReason(reason));
        }
    }

    @Transactional
    public JobDto reschedule(
            CurrentUser caller,
            String jobId,
            com.truereport.jobs.api.WorkshopJobDtos.RescheduleJobRequest request) {
        String workshopId = requireWorkshop(caller);
        JobRow initial = requireJob(workshopId, jobId);
        if (initial.assignedTechnicianId() != null)
            creation.requireActiveTechnician(workshopId, initial.assignedTechnicianId());
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!java.util.Objects.equals(initial.assignedTechnicianId(), job.assignedTechnicianId())) {
            throw ApiException.versionConflict("The assignment changed; refresh the job");
        }
        if (!Set.of("DRAFT", "SCHEDULED", "ASSIGNED").contains(job.status())) {
            throw ApiException.conflict(
                    "JOB_NOT_SCHEDULABLE", "Only work that has not started can be rescheduled");
        }
        checkVersion(job, request == null ? null : request.version());
        String reason = requireReason(request == null ? null : request.reason());
        LocalDateTime scheduled = creation.parseDateTime(request.scheduledAt());
        if (scheduled != null && scheduled.isBefore(LocalDateTime.now(ZoneOffset.UTC))) {
            throw ApiException.unprocessable(
                    "SCHEDULE_IN_PAST", "Choose a future appointment time");
        }
        Integer duration =
                request.durationMinutes() == null
                        ? job.durationMinutes()
                        : request.durationMinutes();
        creation.validateDuration(scheduled, duration);
        if (job.assignedTechnicianId() != null) {
            creation.assertAvailable(workshopId, job.assignedTechnicianId(), jobId, scheduled, duration);
        }
        if (store.reschedule(jobId, job.version(), scheduled, duration) == 0)
            throw ApiException.versionConflict("Refresh the job");
        JobRow updated = requireJob(workshopId, jobId);
        store.insertHistory(
                jobId, job.status(), updated.status(), caller.userId().toString(), reason);
        audit.record(
                caller,
                "JOB_RESCHEDULED",
                "JOB",
                jobId,
                Map.of("scheduledAt", String.valueOf(job.scheduledAt())),
                Map.of("scheduledAt", String.valueOf(updated.scheduledAt())),
                reason,
                null);
        if (job.assignedTechnicianId() != null)
            notify(
                    workshopId,
                    job.assignedTechnicianId(),
                    "JOB_RESCHEDULED",
                    Map.of(
                            "jobId",
                            jobId,
                            "reference",
                            job.reference(),
                            "scheduledAt",
                            String.valueOf(scheduled)));
        return jobDto(updated, caller);
    }

    @Transactional
    public JobDto updateConsent(CurrentUser caller, String jobId, JobConsentRequest request) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if ("CANCELLED".equals(job.status())) {
            throw new ApiException(
                    HttpStatus.CONFLICT,
                    "JOB_CONSENT_NOT_EDITABLE",
                    "error.job.statusInvalid",
                    "Consent cannot be changed for a cancelled job");
        }
        if (request == null || request.consentGranted() == null) {
            throw ApiException.validation("CONSENT_INVALID", "Consent is invalid",
                    List.of(field("consentGranted", "REQUIRED")));
        }
        checkVersion(job, request.version());
        boolean granted = request.consentGranted();
        if (!granted) {
            store.revokeAllLinks(jobId, "Consent withdrawn");
            if ("PUBLISHED".equals(job.publicationStatus())) {
                if (store.updatePublication(
                                jobId,
                                job.version(),
                                "REVOKED",
                                "PUBLISHED".equals(job.status()) ? "APPROVED" : job.status())
                        == 0) throw ApiException.versionConflict("Refresh the job");
                job = requireJob(workshopId, jobId);
            }
        }
        int updated = store.setConsent(jobId, job.version(), granted);
        if (updated == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        String reason = trimToNull(request.reason());
        store.insertHistory(jobId, job.status(), job.status(), caller.userId().toString(),
                "Consent " + (granted ? "granted" : "withdrawn"));
        audit.record(caller, "JOB_CONSENT_UPDATED", "JOB", jobId,
                Map.of("consentGranted", job.consentGranted()),
                Map.of("consentGranted", granted), reason, null);
        return jobDto(requireJob(workshopId, jobId), caller);
    }

    @Transactional
    public JobDto cancel(CurrentUser caller, String jobId, CancelJobRequest request) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (job.status().equals("CANCELLED")) {
            throw ApiException.conflict("JOB_ALREADY_CANCELLED", "Job is already cancelled");
        }
        if (job.status().equals("PUBLISHED")
                || job.status().equals("APPROVED")
                || job.status().equals("REJECTED")
                || job.status().equals("CLOSED")) {
            throw new ApiException(HttpStatus.CONFLICT, "JOB_NOT_CANCELLABLE",
                    "error.job.statusInvalid", "Job cannot be cancelled in its current state");
        }
        if (request == null || isBlank(request.reason())) {
            throw ApiException.validation("CANCEL_REASON_REQUIRED", "Cancellation reason is required",
                    List.of(field("reason", "REQUIRED")));
        }
        checkVersion(job, request.version());
        String reason = request.reason().trim();
        int updated = store.cancel(jobId, job.version(), caller.userId().toString(), reason);
        if (updated == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        store.closeAssignments(jobId, "Cancelled: " + reason);
        if (job.assignedTechnicianId() != null) {
            notify(
                    workshopId,
                    job.assignedTechnicianId(),
                    "JOB_CANCELLED",
                    Map.of("jobId", jobId, "reference", job.reference(), "reason", reason));
        }
        store.insertHistory(jobId, job.status(), "CANCELLED", caller.userId().toString(), reason);
        audit.record(caller, "JOB_CANCELLED", "JOB", jobId,
                Map.of("status", job.status()), Map.of("status", "CANCELLED"), reason, null);
        return jobDto(requireJob(workshopId, jobId), caller);
    }

    @Transactional(readOnly = true)
    public List<AssignmentDto> assignments(CurrentUser caller, String jobId) {
        String workshopId = requireWorkshop(caller);
        requireJob(workshopId, jobId);
        return store.assignments(jobId).stream().map(this::assignmentDto).toList();
    }

    // ---------------------------------------------------------- review/approve

    @Transactional(readOnly = true)
    public List<com.truereport.jobs.api.WorkshopJobDtos.SubmissionDto> submissions(
            CurrentUser caller, String jobId) {
        requireJob(requireWorkshop(caller), jobId);
        return store.submissions(jobId).stream()
                .map(row -> {
                    if (!tokens.hash(row.snapshotJson()).equals(row.snapshotHash()))
                        throw ApiException.conflict(
                                "SUBMISSION_INTEGRITY_FAILED", "Submission integrity check failed");
                    try {
                        var snapshot = objectMapper.readTree(row.snapshotJson());
                        var findings =
                                new ArrayList<
                                        com.truereport.jobs.api.WorkshopJobDtos
                                                .SubmissionFindingDto>();
                        for (var finding : snapshot.path("findings")) {
                            var score = finding.path("score");
                            findings.add(
                                    new com.truereport.jobs.api.WorkshopJobDtos
                                            .SubmissionFindingDto(
                                            finding.path("itemCode").asText(),
                                            finding.path("resultCode").asText(),
                                            score.isNumber() ? score.intValue() : null,
                                            finding.path("notesEn").asText(null),
                                            finding.path("notesAr").asText(null),
                                            objectMapper.convertValue(finding.path("issueValues"), Object.class),
                                            objectMapper.convertValue(finding.path("measurements"), Object.class)));
                        }
                        return new com.truereport.jobs.api.WorkshopJobDtos.SubmissionDto(
                                row.revision(),
                                row.snapshotHash(),
                                row.submittedBy(),
                                InstantTimes.formatUtc(row.submittedAt()),
                                objectMapper.convertValue(snapshot.path("score"), Object.class),
                                findings);
                    } catch (JsonProcessingException exception) {
                        throw ApiException.conflict(
                                "SUBMISSION_INTEGRITY_FAILED", "Submission cannot be read");
                    }
                })
                .toList();
    }

    @Transactional(readOnly = true)
    public ReviewDto review(CurrentUser caller, String jobId) {
        String workshopId = requireWorkshop(caller);
        String lang = languageContext.activeLanguage();
        JobRow job = requireJob(workshopId, jobId);
        List<TemplateItemRow> items = store.templateItems(job.templateVersionId());
        Map<String, ResultRow> results = resultsByItem(jobId);
        List<ReviewFindingDto> findings = new ArrayList<>();
        var evidence = store.reviewEvidence(jobId);
        var annotations =
                store.reportItems(jobId).stream()
                        .collect(
                                java.util.stream.Collectors.toMap(
                                        ReportItemRow::itemVersionId,
                                        java.util.function.Function.identity()));
        for (TemplateItemRow item : items) {
            ResultRow result = results.get(item.itemVersionId());
            String label =
                    contentTranslations.resolve(
                            "ITEM", item.itemVersionId(), "label", lang, item.label());
            findings.add(
                    new ReviewFindingDto(
                            item.itemVersionId(),
                            item.stableCode(),
                            label,
                            result == null ? null : result.resultCode(),
                            result == null ? null : result.score(),
                            result == null ? 0 : result.evidencePhotoCount(),
                            result == null ? 0 : result.evidenceVideoCount(),
                            result == null ? 0 : result.evidenceDocumentCount(),
                            result != null && result.signaturePresent(),
                            result == null || result.completedAt() == null
                                    ? null
                                    : result.completedAt().toString(),
                            result == null ? null : result.issueValuesJson(),
                            evidence.stream()
                                    .filter(asset -> item.stableCode().equals(asset.itemCode()))
                                    .map(asset -> reviewEvidenceDto(jobId, asset))
                                    .toList(),
                            annotations.containsKey(item.itemVersionId())
                                    ? annotations.get(item.itemVersionId()).notesEn()
                                    : null,
                            annotations.containsKey(item.itemVersionId())
                                    ? annotations.get(item.itemVersionId()).notesAr()
                                    : null));
        }
        ScoreResult score = computeScore(job);
        return new ReviewDto(job.id(), job.status(), results.size(), items.size(),
                score.score(), score.grade(), score.capReason(), findings,
                allowedActions(job, caller));
    }

    private com.truereport.jobs.api.WorkshopJobDtos.ReviewEvidenceDto reviewEvidenceDto(
            String jobId, PlatformJobStore.ReviewEvidenceRow asset) {
        return new com.truereport.jobs.api.WorkshopJobDtos.ReviewEvidenceDto(
                asset.id(),
                asset.type(),
                asset.status(),
                asset.mime(),
                "/api/v1/workshop/jobs/" + jobId + "/evidence/" + asset.id() + "/content",
                asset.captionEn(),
                asset.captionAr(),
                "DOCUMENT".equals(asset.type()) ? asset.customerVisible() : null);
    }

    /**
     * R2-02: shares or hides one DOCUMENT evidence file on the customer public
     * report (Q135: hidden by default). Scoped to the caller's branch and job;
     * a foreign or non-document id is a neutral 404. The public page re-reads
     * the flag on every request, so hiding takes effect immediately and any
     * already-signed document link stops resolving.
     */
    @Transactional
    public com.truereport.jobs.api.WorkshopJobDtos.ReviewEvidenceDto
            setEvidenceCustomerVisibility(
                    CurrentUser caller, String jobId, String evidenceId,
                    com.truereport.jobs.api.WorkshopJobDtos.EvidenceVisibilityRequest request) {
        String workshopId = requireWorkshop(caller);
        requireJob(workshopId, jobId);
        if (request == null || request.customerVisible() == null) {
            throw ApiException.validation(
                    "CUSTOMER_VISIBILITY_REQUIRED",
                    "customerVisible is required",
                    List.of(field("customerVisible", "error.field.required")));
        }
        boolean visible = request.customerVisible();
        if (store.setEvidenceCustomerVisible(jobId, evidenceId, visible) == 0) {
            throw notFound("EVIDENCE_NOT_FOUND", "error.evidence.notFound", "Evidence not found");
        }
        audit.record(caller, "EVIDENCE_CUSTOMER_VISIBILITY_CHANGED", "JOB", jobId,
                Map.of("evidenceId", evidenceId),
                Map.of("evidenceId", evidenceId, "customerVisible", visible), null, null);
        return store.reviewEvidence(jobId).stream()
                .filter(row -> row.id().equals(evidenceId))
                .findFirst()
                .map(row -> reviewEvidenceDto(jobId, row))
                .orElseThrow(() ->
                        notFound("EVIDENCE_NOT_FOUND", "error.evidence.notFound",
                                "Evidence not found"));
    }

    public record ReviewContent(byte[] bytes, String mime) {}

    @Transactional(readOnly = true)
    public ReviewContent reviewEvidenceContent(
            CurrentUser caller, String jobId, String evidenceId) {
        requireJob(requireWorkshop(caller), jobId);
        var asset =
                store.reviewEvidence(jobId).stream()
                        .filter(row -> row.id().equals(evidenceId))
                        .findFirst()
                        .orElseThrow(ApiException::notFound);
        return new ReviewContent(storage.get(asset.storageKey()), asset.mime());
    }

    @Transactional(readOnly = true)
    public ReviewContent reviewSignatureContent(CurrentUser caller, String jobId) {
        requireJob(requireWorkshop(caller), jobId);
        String key = store.signatureKey(jobId).orElseThrow(ApiException::notFound);
        return new ReviewContent(storage.get(key), "image/png");
    }

    @Transactional(readOnly = true)
    public PublishChecklistDto checklist(CurrentUser caller, String jobId) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireJob(workshopId, jobId);
        Evaluation evaluation = evaluate(caller, job, job.safetyCapReason());
        return new PublishChecklistDto(
                job.id(),
                evaluation.ready(),
                evaluation.items(),
                evaluation.assessed(),
                evaluation.total(),
                evaluation.score().score(),
                evaluation.score().grade(),
                evaluation.score().capApplied(),
                evaluation.score().capReason(),
                job.consentGranted(),
                job.signaturePresent(),
                store.latestReportVersion(jobId)
                        .map(version -> {
                            var generated = store.documents(version.id());
                            return !generated.isEmpty()
                                    && generated.stream()
                                            .allMatch(row -> "READY".equals(row.status()));
                        })
                        .orElse(false),
                allowedActions(job, caller));
    }

    @Transactional
    public JobDto approve(CurrentUser caller, String jobId, ApproveJobRequest request,
                          String idempotencyKey) {
        String workshopId = requireWorkshop(caller);
        String endpoint = "POST /api/v1/workshop/jobs/" + jobId + "/approve";
        String actorId = caller.userId().toString();
        Optional<JobDto> replay = replay(actorId, endpoint, idempotencyKey, JobDto.class);
        if (replay.isPresent()) {
            return replay.get();
        }
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!"PENDING_REVIEW".equals(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "JOB_NOT_PENDING_REVIEW",
                    "error.job.statusInvalid", "Only a pending-review job can be approved");
        }
        if (actorId.equals(job.assignedTechnicianId())) {
            throw new ApiException(HttpStatus.CONFLICT, "APPROVER_IS_TECHNICIAN",
                    "error.job.approverIsTechnician",
                    "The approver must not be the assigned technician");
        }
        checkVersion(job, request == null ? null : request.version());
        if (request != null
                && !isBlank(request.safetyCapReason())
                && !java.util.Objects.equals(
                        job.safetyCapReason(), request.safetyCapReason().trim())) {
            throw ApiException.conflict(
                    "SCORE_SNAPSHOT_IMMUTABLE",
                    "The submitted safety-cap explanation is immutable; request changes instead");
        }
        String requestedCapReason = job.safetyCapReason();
        Evaluation evaluation = evaluate(caller, job, requestedCapReason);
        List<ChecklistItemDto> approvalItems =
                evaluation.items().stream()
                        .filter(item ->
                                !Set.of(
                                                "CONSENT_GRANTED",
                                                "DOCUMENTS_QUEUED",
                                                "TRANSLATIONS_REVIEWED")
                                        .contains(item.code()))
                        .toList();
        if (approvalItems.stream().anyMatch(item -> !item.passed())) {
            List<FieldIssue> issues =
                    approvalItems.stream()
                            .filter(item -> !item.passed())
                            .map(item ->
                                    new FieldIssue(
                                            item.code(),
                                            item.code(),
                                            item.code(),
                                            item.messageEn(),
                                            item.messageAr()))
                            .toList();
            throw ApiException.validation("APPROVAL_CHECKLIST_INCOMPLETE",
                    "Approval checklist is not complete", issues);
        }
        ScoreResult score = evaluation.score();
        int reportVersionNo = store.nextReportVersionNo(jobId);
        String snapshotJson = snapshot(job, evaluation, score, reportVersionNo);
        String snapshotHash = sha256(snapshotJson);
        store.insertReportVersion(jobId, reportVersionNo, snapshotJson, snapshotHash, actorId);
        int updated = store.approve(jobId, job.version(), actorId, score.score(), score.grade(),
                score.capApplied(), score.capReason());
        if (updated == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        store.insertApproval(jobId, actorId, "APPROVED",
                request == null ? null : trimToNull(request.reason()));
        store.insertHistory(jobId, job.status(), "APPROVED", actorId,
                request == null ? null : trimToNull(request.reason()));
        audit.record(caller, "JOB_APPROVED", "JOB", jobId,
                Map.of("status", job.status(), "score", String.valueOf(job.score())),
                Map.of("status", "APPROVED", "score", score.score(),
                        "grade", String.valueOf(score.grade())), null, null);
        notify(workshopId, job.createdBy(), "JOB_APPROVED",
                Map.of("jobId", jobId, "reference", job.reference()));
        UUID approvedOrg = organisationOf(workshopId);
        if (approvedOrg != null) {
            outbox.publish("JOB", jobId, WebhookEventType.JOB_APPROVED, approvedOrg,
                    Map.of("jobId", jobId, "reference", job.reference(),
                            "status", "APPROVED",
                            "score", String.valueOf(score.score()),
                            "grade", String.valueOf(score.grade())));
        }
        JobDto dto = jobDto(requireJob(workshopId, jobId), caller);
        storeIdempotent(actorId, endpoint, idempotencyKey, 200, dto);
        return dto;
    }

    @Transactional
    public JobDto reject(CurrentUser caller, String jobId, RejectJobRequest request) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!"PENDING_REVIEW".equals(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "JOB_NOT_PENDING_REVIEW",
                    "error.job.statusInvalid", "Only a pending-review job can be rejected");
        }
        if (request == null || isBlank(request.reason())) {
            throw ApiException.validation("REJECT_REASON_REQUIRED", "Rejection reason is required",
                    List.of(field("reason", "REQUIRED")));
        }
        checkVersion(job, request.version());
        String reason = requireReason(request.reason());
        var comments =
                request.itemComments() == null
                        ? List.<com.truereport.jobs.api.WorkshopJobDtos.ItemReviewComment>of()
                        : request.itemComments();
        var itemCodes =
                store.templateItems(job.templateVersionId()).stream()
                        .map(TemplateItemRow::stableCode)
                        .collect(java.util.stream.Collectors.toSet());
        var seenCodes = new LinkedHashSet<String>();
        for (var comment : comments) {
            if (comment == null
                    || !itemCodes.contains(comment.itemCode())
                    || isBlank(comment.comment())
                    || comment.comment().trim().length() > 2000
                    || !seenCodes.add(comment.itemCode()))
                throw ApiException.unprocessable(
                        "REVIEW_COMMENT_INVALID",
                        "Each item change request needs a valid item and a comment of at most 2000 characters");
        }
        int updated = store.reject(jobId, job.version(), caller.userId().toString());
        if (updated == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        store.insertReviewComment(jobId, "*", reason, caller.userId().toString());
        for (var comment : comments)
            store.insertReviewComment(
                    jobId,
                    comment.itemCode(),
                    comment.comment().trim(),
                    caller.userId().toString());
        store.insertApproval(jobId, caller.userId().toString(), "REJECTED", reason);
        store.insertHistory(jobId, job.status(), "REJECTED", caller.userId().toString(), reason);
        audit.record(caller, "JOB_REJECTED", "JOB", jobId,
                Map.of("status", job.status()), Map.of("status", "REJECTED"), reason, null);
        notify(
                workshopId,
                job.assignedTechnicianId(),
                "JOB_REJECTED",
                Map.of("jobId", jobId, "reference", job.reference(), "reason", reason));
        UUID rejectedOrg = organisationOf(workshopId);
        if (rejectedOrg != null) {
            outbox.publish("JOB", jobId, WebhookEventType.JOB_REJECTED, rejectedOrg,
                    Map.of("jobId", jobId, "reference", job.reference(),
                            "status", "REJECTED"));
        }
        return jobDto(requireJob(workshopId, jobId), caller);
    }

    @Transactional
    public JobDto reopen(CurrentUser caller, String jobId, RejectJobRequest request) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!"REJECTED".equals(job.status()) || job.assignedTechnicianId() == null) {
            throw ApiException.conflict(
                    "JOB_NOT_REOPENABLE", "Only rejected assigned work can be reopened");
        }
        checkVersion(job, request == null ? null : request.version());
        String reason = requireReason(request == null ? null : request.reason());
        if (store.reopen(jobId, job.version()) == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        store.insertHistory(jobId, "REJECTED", "IN_PROGRESS", caller.userId().toString(), reason);
        audit.record(
                caller,
                "JOB_REOPENED",
                "JOB",
                jobId,
                Map.of("status", "REJECTED"),
                Map.of("status", "IN_PROGRESS"),
                reason,
                null);
        notify(
                workshopId,
                job.assignedTechnicianId(),
                "JOB_REOPENED",
                Map.of("jobId", jobId, "reference", job.reference(), "reason", reason));
        return jobDto(requireJob(workshopId, jobId), caller);
    }

    @Transactional
    public JobDto acknowledge(CurrentUser caller, String jobId, RejectJobRequest request) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!Set.of("APPROVED", "PUBLISHED").contains(job.status()))
            throw ApiException.conflict(
                    "JOB_NOT_APPROVED", "Only an approved report can be acknowledged");
        checkVersion(job, request == null ? null : request.version());
        String reason = requireReason(request == null ? null : request.reason());
        if (job.acknowledgedAt() != null) return jobDto(job, caller);
        if (store.acknowledge(jobId, job.version(), caller.userId().toString()) == 0)
            throw ApiException.versionConflict("Refresh the job");
        store.insertHistory(
                jobId,
                job.status(),
                job.status(),
                caller.userId().toString(),
                "Receipt acknowledged: " + reason);
        audit.record(
                caller,
                "REPORT_RECEIPT_ACKNOWLEDGED",
                "JOB",
                jobId,
                null,
                Map.of("acknowledged", true),
                reason,
                null);
        return jobDto(requireJob(workshopId, jobId), caller);
    }

    @Transactional
    public JobDto close(CurrentUser caller, String jobId, RejectJobRequest request) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!Set.of("APPROVED", "PUBLISHED").contains(job.status()) || job.acknowledgedAt() == null)
            throw ApiException.conflict(
                    "ACKNOWLEDGEMENT_REQUIRED", "Record confirmed receipt before closing the job");
        checkVersion(job, request == null ? null : request.version());
        String reason = requireReason(request == null ? null : request.reason());
        if (store.close(jobId, job.version(), caller.userId().toString(), reason) == 0)
            throw ApiException.versionConflict("Refresh the job");
        store.closeAssignments(jobId, "Job closed");
        store.insertHistory(jobId, job.status(), "CLOSED", caller.userId().toString(), reason);
        audit.record(
                caller,
                "JOB_CLOSED",
                "JOB",
                jobId,
                Map.of("status", job.status()),
                Map.of("status", "CLOSED"),
                reason,
                null);
        notify(
                workshopId,
                job.assignedTechnicianId(),
                "JOB_CLOSED",
                Map.of("jobId", jobId, "reference", job.reference()));
        return jobDto(requireJob(workshopId, jobId), caller);
    }

    @Transactional(readOnly = true)
    public List<com.truereport.jobs.api.WorkshopJobDtos.HistoryEventDto> history(
            CurrentUser caller, String jobId, int page, int size) {
        requireJob(requireWorkshop(caller), jobId);
        var paging = PageValidator.validate(page, size);
        var rows = store.history(jobId, paging.page() * paging.size(), paging.size());
        var actorIds = new LinkedHashSet<UUID>();
        for (var row : rows) {
            try {
                if (row.actorId() != null) actorIds.add(UUID.fromString(row.actorId()));
            } catch (IllegalArgumentException ignored) {
            }
        }
        var names = new LinkedHashMap<String, String>();
        users.findAllById(actorIds)
                .forEach(user -> names.put(user.getId().toString(), user.getDisplayName()));
        return rows.stream()
                .map(row ->
                        new com.truereport.jobs.api.WorkshopJobDtos.HistoryEventDto(
                                row.fromStatus(),
                                row.toStatus(),
                                row.actorId(),
                                names.get(row.actorId()),
                                str(row.occurredAt()),
                                row.reason()))
                .toList();
    }

    // -------------------------------------------------------------- publish

    @Transactional
    public PublicLinkDto publish(CurrentUser caller, String jobId, PublishJobRequest request,
                                 String idempotencyKey) {
        String workshopId = requireWorkshop(caller);
        String endpoint = "POST /api/v1/workshop/jobs/" + jobId + "/publish";
        String actorId = caller.userId().toString();
        Optional<PublicLinkDto> replay = replay(actorId, endpoint, idempotencyKey,
                PublicLinkDto.class);
        if (replay.isPresent()) {
            return replay.get();
        }
        // M3-02/decision #9: a suspended subscription blocks NEW publishing;
        // already-published public links stay readable (public resolve path).
        UUID organisationId = workshops.findById(UUID.fromString(workshopId))
                .map(Workshop::getOrganisationId).orElse(null);
        if (organisationId != null) {
            entitlements.checkPublish(organisationId);
        }
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!"APPROVED".equals(job.reviewStatus())) {
            throw ApiException.conflict("JOB_NOT_APPROVED", "The inspection has not been approved");
        }

        if (Set.of("PUBLISHED", "CLOSED").contains(job.status())
                && store.activeLink(jobId).isPresent()) {
            LinkRow active = store.activeLink(jobId).orElseThrow();
            if (request != null && request.pdfDownloadEnabled() != null
                    && request.pdfDownloadEnabled() != active.pdfDownloadEnabled()) {
                store.setPdfDownload(active.id(), request.pdfDownloadEnabled());
                active = store.activeLink(jobId).orElse(active);
            }
            PublicLinkDto dto = linkDto(job, active, true);
            storeIdempotent(actorId, endpoint, idempotencyKey, 200, dto);
            return dto;
        }
        if (!Set.of("APPROVED", "PUBLISHED", "CLOSED").contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "JOB_NOT_APPROVED",
                    "error.job.publishState", "Only an approved job can be published");
        }
        if (!job.consentGranted()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "CONSENT_REQUIRED",
                    "error.job.consentRequired",
                    "Public-link consent must be granted before publishing");
        }
        // Report language follows the job. The gate is wired here so a localized
        // render enforces reviewed safety-critical copy; document generation
        // writes one row per type in that same language.
        String reportLanguage = reportLanguage(job);
        if (!reportLanguage.equals(languageCatalog.defaultLanguage())) {
            reviewGate.assertJobPublish(store.reportItems(job.id()).stream()
                    .map(ReportItemRow::itemVersionId)
                    .filter(id -> id != null && !id.isBlank())
                    .toList(), reportLanguage);
        }
        ReportVersionRow version = store.latestReportVersion(jobId)
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT,
                        "REPORT_VERSION_MISSING", "error.job.publishState",
                        "The approved report version is missing"));
        version = localizeApprovedVersion(job, version, reportLanguage, caller);
        // The report is the product's output: enable PDF download on first
        // publish unless the caller explicitly turns it off. Re-publishing an
        // already-published job keeps its current value unless the caller sends
        // an explicit flag.
        boolean pdfDownload = request == null || request.pdfDownloadEnabled() == null
                || request.pdfDownloadEnabled();
        // M7-08 activation: decided before the publish writes published_at
        // (one EXISTS on the org index, demo tenant excluded).
        boolean firstPublication = organisationId != null
                && store.isFirstPublicationForOrganisation(organisationId);
        store.revokeAllLinks(jobId, "Replaced by publication");
        String token = tokens.newToken();
        store.insertLink(jobId, version.id(), tokens.hash(token), tokens.encrypt(token),
                pdfDownload);
        int updated = store.publish(jobId, job.version());
        if (updated == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        store.insertHistory(
                jobId,
                job.status(),
                "CLOSED".equals(job.status()) ? "CLOSED" : "PUBLISHED",
                actorId,
                null);
        audit.record(caller, "JOB_PUBLISHED", "JOB", jobId,
                Map.of("status", job.status()),
                Map.of("status", "PUBLISHED", "reportVersionId", version.id()), null, null);
        notify(workshopId, job.createdBy(), "JOB_PUBLISHED",
                Map.of("jobId", jobId, "reference", job.reference()));
        if (!java.util.Objects.equals(job.createdBy(), job.assignedTechnicianId()))
            notify(workshopId, job.assignedTechnicianId(), "JOB_PUBLISHED",
                    Map.of("jobId", jobId, "reference", job.reference()));
        publicEvidence.prepare(jobId);
        documents.generateForVersion(job, version.id());
        documents.assertReady(version.id());
        if (organisationId != null) {
            // M5-04: the report documents are ready - emitted in the same
            // transaction as the publication.
            outbox.publish("REPORT", version.id(), WebhookEventType.REPORT_READY,
                    organisationId,
                    Map.of("jobId", jobId, "reference", job.reference(),
                            "reportVersionId", version.id(),
                            "reportVersionNo", String.valueOf(version.versionNo())));
        }
        PublicLinkDto dto = linkDto(job, store.activeLink(jobId).orElseThrow(), true);
        storeIdempotent(actorId, endpoint, idempotencyKey, 200, dto);
        if (firstPublication) {
            meterRegistry.counter("truereport.first.report.published").increment();
        }
        return dto;
    }

    private UUID organisationOf(String workshopId) {
        if (workshopId == null) {
            return null;
        }
        try {
            return workshops.findById(UUID.fromString(workshopId))
                    .map(Workshop::getOrganisationId).orElse(null);
        } catch (IllegalArgumentException exception) {
            return null;
        }
    }

    private String reportLanguage(JobRow job) {        String preferred = languageCatalog.normalize(job.preferredLanguage());
        return languageCatalog.isSupported(preferred)
                ? preferred : languageCatalog.defaultLanguage();
    }

    @Transactional
    public PublicLinkDto unpublish(CurrentUser caller, String jobId, String reason) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!Set.of("APPROVED", "PUBLISHED", "CLOSED").contains(job.status())
                && store.activeLink(jobId).isEmpty()) {
            throw new ApiException(
                    HttpStatus.CONFLICT,
                    "JOB_NOT_PUBLISHED",
                    "error.job.publishState",
                    "Job has no publication to revoke");
        }
        String value = requireReason(reason);
        store.revokeAllLinks(jobId, value);
        int updated =
                store.updatePublication(
                        jobId,
                        job.version(),
                        "UNPUBLISHED",
                        "PUBLISHED".equals(job.status()) ? "APPROVED" : job.status());
        if (updated == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        store.insertHistory(
                jobId,
                job.status(),
                "PUBLISHED".equals(job.status()) ? "APPROVED" : job.status(),
                caller.userId().toString(),
                "Unpublished: " + value);
        audit.record(caller, "JOB_UNPUBLISHED", "JOB", jobId,
                Map.of("publicationStatus", job.publicationStatus()),
                Map.of("publicationStatus", "UNPUBLISHED"), value, null);
        return linkDto(requireJob(workshopId, jobId), store.latestLink(jobId).orElse(null), false);
    }

    @Transactional
    public PublicLinkDto revoke(CurrentUser caller, String jobId, String reason) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!Set.of("APPROVED", "PUBLISHED", "CLOSED").contains(job.status())
                && store.activeLink(jobId).isEmpty()) {
            throw new ApiException(
                    HttpStatus.CONFLICT,
                    "JOB_NOT_PUBLISHED",
                    "error.job.publishState",
                    "Job has no publication to revoke");
        }
        String value = requireReason(reason);
        store.revokeAllLinks(jobId, value);
        int updated =
                store.updatePublication(
                        jobId,
                        job.version(),
                        "REVOKED",
                        "PUBLISHED".equals(job.status()) ? "APPROVED" : job.status());
        if (updated == 0) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
        store.insertHistory(
                jobId,
                job.status(),
                "PUBLISHED".equals(job.status()) ? "APPROVED" : job.status(),
                caller.userId().toString(),
                "Revoked: " + value);
        audit.record(caller, "PUBLIC_LINK_REVOKED", "JOB", jobId,
                Map.of("publicationStatus", job.publicationStatus()),
                Map.of("publicationStatus", "REVOKED"), value, null);
        return linkDto(requireJob(workshopId, jobId), store.latestLink(jobId).orElse(null), false);
    }

    @Transactional
    public PublicLinkDto rotateToken(CurrentUser caller, String jobId) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        if (!Set.of("PUBLISHED", "CLOSED").contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "JOB_NOT_PUBLISHED",
                    "error.job.publishState", "Job is not published");
        }
        LinkRow link = store.activeLink(jobId).orElseThrow(
                () -> new ApiException(HttpStatus.CONFLICT, "LINK_NOT_ACTIVE",
                        "error.job.linkNotActive", "The public link is not active"));
        String token = tokens.newToken();
        store.rotateLink(link.id(), tokens.hash(token), tokens.encrypt(token));
        audit.record(caller, "PUBLIC_LINK_ROTATED", "JOB", jobId, null, null, null, null);
        return linkDto(job, store.activeLink(jobId).orElseThrow(), true);
    }

    @Transactional(readOnly = true)
    public PublicLinkDto publicLink(CurrentUser caller, String jobId) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireJob(workshopId, jobId);
        LinkRow link = store.latestLink(jobId).orElse(null);
        return linkDto(job, link, link != null && "ACTIVE".equals(link.status()));
    }

    @Transactional(readOnly = true)
    public byte[] qr(CurrentUser caller, String jobId) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireJob(workshopId, jobId);
        LinkRow link = store.activeLink(jobId).orElseThrow(
                () -> new ApiException(HttpStatus.CONFLICT, "LINK_NOT_ACTIVE",
                        "error.job.linkNotActive", "The public link is not active"));
        String token = tokens.decrypt(link.tokenEncrypted());
        if (token == null) {
            throw new ApiException(HttpStatus.CONFLICT, "LINK_NOT_ACTIVE",
                    "error.job.linkNotActive", "The public link token is unavailable");
        }
        return qr.png(publicUrl(token), 360);
    }

    // ------------------------------------------------------------ documents

    @Transactional(readOnly = true)
    public List<ReportDocumentDto> documents(CurrentUser caller, String jobId) {
        String workshopId = requireWorkshop(caller);
        requireJob(workshopId, jobId);
        return store.latestReportVersion(jobId)
                .map(version -> store.documents(version.id()).stream()
                        .map(row -> documentDto(jobId, row)).toList())
                .orElseGet(List::of);
    }

    @Transactional
    public List<ReportDocumentDto> retryDocument(CurrentUser caller, String jobId, String type) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        ReportVersionRow version = store.latestReportVersion(jobId).orElseThrow(
                () -> new ApiException(HttpStatus.NOT_FOUND, "REPORT_VERSION_MISSING",
                        "error.job.documentNotFound", "The report has not been approved yet"));
        List<DocumentRow> rows = documents.retry(job, version.id(), type);
        audit.record(caller, "REPORT_DOCUMENT_RETRIED", "JOB", jobId, null,
                Map.of("documentType", type, "documents", rows.size()), null, null);
        return rows.stream().map(row -> documentDto(jobId, row)).toList();
    }

    @Transactional(readOnly = true)
    public DocumentContent documentContent(CurrentUser caller, String jobId, String documentId) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireJob(workshopId, jobId);
        DocumentRow row = store.document(documentId).orElseThrow(
                () -> new ApiException(HttpStatus.NOT_FOUND, "DOCUMENT_NOT_FOUND",
                        "error.job.documentNotFound", "Document not found"));
        ReportVersionRow version = store.latestReportVersion(jobId).orElseThrow(
                () -> new ApiException(HttpStatus.NOT_FOUND, "REPORT_VERSION_MISSING",
                        "error.job.documentNotFound", "The report has not been approved yet"));
        if (!version.id().equals(row.reportVersionId())) {
            throw new ApiException(HttpStatus.NOT_FOUND, "DOCUMENT_NOT_FOUND",
                    "error.job.documentNotFound", "Document not found");
        }
        String filename = row.documentTypeCode() + "-" + row.language() + ".pdf";
        return new DocumentContent(documents.content(row), filename);
    }

    // -------------------------------------------------------- notifications

    @Transactional(readOnly = true)
    public List<NotificationDto> notifications(CurrentUser caller, boolean unreadOnly) {
        requireWorkshop(caller);
        return notificationInbox.list(caller, unreadOnly);
    }

    @Transactional
    public NotificationDto markNotificationRead(CurrentUser caller, String notificationId) {
        requireWorkshop(caller);
        return notificationInbox.read(caller, notificationId);
    }

    public record DocumentContent(byte[] bytes, String filename) {
    }

    private record ScoreResult(Integer score, String grade, boolean capApplied, String capReason) {
    }

    private record Evaluation(List<ChecklistItemDto> items, boolean ready, int assessed, int total,
                              ScoreResult score) {
    }

    private String requireWorkshop(CurrentUser caller) {
        // M5-02: an API-key principal is a service caller for this branch; its
        // reach is limited by the APIKEY_* scope authorities on the endpoints,
        // never by a user role.
        if ((!caller.isWorkshopAdmin() && !caller.isApiKey()) || caller.workshopId() == null) {
            throw ApiException.forbidden();
        }
        return caller.workshopId().toString();
    }

    private JobRow requireLockedJob(String workshopId, String jobId) {
        return store.lockJob(workshopId, jobId)
                .orElseThrow(() ->
                        new ApiException(
                                HttpStatus.NOT_FOUND,
                                "JOB_NOT_FOUND",
                                "error.job.notFound",
                                "Job not found"));
    }

    private JobRow requireJob(String workshopId, String jobId) {
        return store.findJob(workshopId, jobId)
                .orElseThrow(() -> notFound("JOB_NOT_FOUND", "error.job.notFound", "Job not found"));
    }

    private static FieldIssue field(String field, String code) {
        return FieldIssue.of(field, code, "error.field.invalid");
    }

    private Evaluation evaluate(CurrentUser caller, JobRow job, String safetyCapReason) {
        List<TemplateItemRow> items = store.templateItems(job.templateVersionId());
        Map<String, ResultRow> results = resultsByItem(job.id());
        int assessed = 0;
        boolean evidenceOk = true;
        var verifiedEvidence = store.reviewEvidence(job.id());
        for (TemplateItemRow item : items) {
            ResultRow result = results.get(item.itemVersionId());
            if (result != null) {
                assessed++;
                if (!evidenceSatisfied(job, item, result, verifiedEvidence)) {
                    evidenceOk = false;
                }
            }
        }
        boolean allAssessed = !items.isEmpty() && assessed == items.size();
        ScoreResult score = computeScore(job);
        boolean signature = job.signaturePresent();
        boolean consent = job.consentGranted();
        boolean approverOk = caller.userId().toString().equals(job.assignedTechnicianId()) == false;
        boolean capOk = !score.capApplied() || !isBlank(safetyCapReason);
        List<ChecklistItemDto> checklist =
                List.of(
                        checklist(
                                "ALL_ITEMS_ASSESSED",
                                allAssessed,
                                "All configured items are assessed"),
                        checklist(
                                "EVIDENCE_RULES_MET",
                                evidenceOk,
                                "Every finding meets the photo/video evidence rules"),
                        checklist(
                                "SIGNATURE_PRESENT",
                                signature,
                                "Customer acknowledgement signature is present"),
                        checklist(
                                "SCORE_COMPUTED",
                                score.score() != null && score.grade() != null,
                                "Score and grade are computed"),
                        checklist(
                                "SAFETY_CAP_EXPLAINED",
                                capOk,
                                "Safety cap explanation is provided when required"),
                        checklist("CONSENT_GRANTED", consent, "Public-link consent is granted"),
                        checklist(
                                "APPROVER_NOT_TECHNICIAN",
                                approverOk,
                                "Approver is a Workshop Admin and not the technician"),
                        checklist(
                                "TRANSLATIONS_REVIEWED",
                                reviewGate
                                        .languageIssuesFor(
                                                "ITEM",
                                                items.stream()
                                                        .map(TemplateItemRow::itemVersionId)
                                                        .toList(),
                                                reportLanguage(job))
                                        .isEmpty(),
                                "Required translations are reviewed for the selected report language"),
                        checklist(
                                "DOCUMENTS_QUEUED",
                                true,
                                "Documents will be generated in the selected report language"));
        boolean ready = checklist.stream().allMatch(ChecklistItemDto::passed);
        return new Evaluation(checklist, ready, assessed, items.size(), score);
    }

    private boolean evidenceSatisfied(
            JobRow job,
            TemplateItemRow item,
            ResultRow result,
            List<PlatformJobStore.ReviewEvidenceRow> verifiedEvidence) {
        String code = result.resultCode();
        int defaultPhotos = "DEFECT_FOUND".equals(code) ? 2 : 1;
        int defaultVideos = 1;
        var rule = store.evidenceRule(job.templateVersionId(), item.itemVersionId(), code,
                job.workshopId());
        int requiredPhotos = rule.map(value -> Math.max(defaultPhotos, value.minPhotos()))
                .orElse(defaultPhotos);
        int requiredVideos = rule.map(value -> Math.max(defaultVideos, value.minVideos()))
                .orElse(defaultVideos);
        var verified =
                verifiedEvidence.stream()
                        .filter(asset -> item.stableCode().equals(asset.itemCode()))
                        .toList();
        return verified.stream().filter(asset -> "PHOTO".equals(asset.type())).count()
                        >= requiredPhotos
                && verified.stream().filter(asset -> "VIDEO".equals(asset.type())).count()
                        >= requiredVideos;
    }

    private ScoreResult computeScore(JobRow job) {
        return new ScoreResult(
                job.score(), job.gradeCode(), job.safetyCapApplied(), job.safetyCapReason());
    }

    private Map<String, ResultRow> resultsByItem(String jobId) {
        Map<String, ResultRow> result = new LinkedHashMap<>();
        for (ResultRow row : store.results(jobId)) {
            result.put(row.itemVersionId(), row);
        }
        return result;
    }

    private ChecklistItemDto checklist(String code, boolean passed, String en) {
        String ar =
                switch (code) {
                    case "ALL_ITEMS_ASSESSED" -> "تم تقييم جميع بنود الفحص";
                    case "EVIDENCE_RULES_MET" -> "تستوفي الأدلة المطلوبة قواعد الصور والفيديو";
                    case "SIGNATURE_PRESENT" -> "تم تسجيل توقيع العميل";
                    case "SCORE_COMPUTED" -> "تم احتساب الدرجة والتقييم";
                    case "SAFETY_CAP_EXPLAINED" ->
                            "تم تسجيل سبب تقييد التقييم لأسباب السلامة عند الحاجة";
                    case "CONSENT_GRANTED" -> "تم منح الموافقة على الرابط العام";
                    case "APPROVER_NOT_TECHNICIAN" ->
                            "المراجع مسؤول الورشة وليس الفني المكلف بالفحص";
                    case "TRANSLATIONS_REVIEWED" ->
                            "تمت مراجعة الترجمات المطلوبة للغة التقرير المحددة";
                    case "DOCUMENTS_QUEUED" -> "سيتم إنشاء المستندات بلغة التقرير المحددة";
                    default -> en;
                };
        return new ChecklistItemDto(code, passed, en, ar);
    }

    private List<AllowedActionDto> allowedActions(JobRow job, CurrentUser caller) {
        return allowedActions(
                job,
                caller,
                Set.of("PUBLISHED", "CLOSED").contains(job.status())
                        && store.activeLink(job.id()).isPresent());
    }

    private List<AllowedActionDto> allowedActions(
            JobRow job, CurrentUser caller, boolean hasActiveLink) {
        if (caller == null || !caller.isWorkshopAdmin()) {
            return List.of();
        }
        LinkedHashSet<String> codes = new LinkedHashSet<>();
        if ("PENDING_REVIEW".equals(job.status())) {
            codes.add("APPROVE");
            codes.add("REJECT");
        }
        if ("APPROVED".equals(job.status())
                || (Set.of("PUBLISHED", "CLOSED").contains(job.status()) && !hasActiveLink)) {
            codes.add("PUBLISH");
        }
        if (!Set.of("APPROVED", "PUBLISHED", "REJECTED", "CANCELLED", "CLOSED")
                .contains(job.status())) {
            codes.add("CANCEL");
        }
        if ("REJECTED".equals(job.status()) && job.assignedTechnicianId() != null) {
            codes.add("REOPEN");
        }
        if (Set.of("DRAFT", "SCHEDULED", "ASSIGNED").contains(job.status()))
            codes.add("RESCHEDULE");
        if (EDITABLE_STATUSES.contains(job.status())) codes.add("EDIT");
        if (ASSIGNABLE_STATUSES.contains(job.status())) {
            if (job.assignedTechnicianId() != null) codes.add("UNASSIGN");
            codes.add("ASSIGN");
        }
        if (!"CANCELLED".equals(job.status())) {
            codes.add("CONSENT");
        }
        if (Set.of("PUBLISHED", "CLOSED").contains(job.status()) && hasActiveLink) {
            codes.add("UNPUBLISH");
            codes.add("ROTATE_TOKEN");
            codes.add("REVOKE");
        }
        if (Set.of("APPROVED", "PUBLISHED").contains(job.status())) {
            codes.add(job.acknowledgedAt() == null ? "ACKNOWLEDGE" : "CLOSE");
        }
        List<AllowedActionDto> actions = new ArrayList<>();
        for (String code : ACTION_ORDER) {
            if (codes.contains(code)) {
                actions.add(ACTION_DEFINITIONS.get(code));
            }
        }
        return List.copyOf(actions);
    }

    private JobDto jobDto(JobRow job, CurrentUser caller) {
        TemplateVersionRow template = store.templateVersion(job.templateVersionId(),
                job.workshopId(), caller.organisationId()).orElse(null);
        String technicianName = displayName(job.assignedTechnicianId());
        String lang = languageContext.activeLanguage();
        String templateName =
                template == null
                        ? null
                        : contentTranslations.resolve(
                                "TEMPLATE", template.templateId(), "name", lang, template.name());
        return jobDto(
                job,
                caller,
                template,
                templateName,
                technicianName,
                displayName(job.createdBy()),
                duplicateVinWarnings(job),
                Set.of("PUBLISHED", "CLOSED").contains(job.status())
                        && store.activeLink(job.id()).isPresent());
    }

    private JobDto jobDto(
            JobRow job,
            CurrentUser caller,
            TemplateVersionRow template,
            String templateName,
            String technicianName,
            String creatorName,
            List<String> warnings,
            boolean hasActiveLink) {
        return new JobDto(
                job.id(),
                job.reference(),
                job.status(),
                job.reviewStatus(),
                job.publicationStatus(),
                job.templateVersionId(),
                templateName,
                template == null ? null : template.versionNo(),
                job.assignedTechnicianId(),
                technicianName,
                job.customerName(),
                job.customerPhone(),
                job.customerEmail(),
                job.vehicleVin(),
                job.vehicleMake(),
                job.vehicleModel(),
                job.vehicleYear(),
                job.vehiclePlate(),
                job.odometerValue(),
                job.odometerUnit(),
                job.transmission(),
                job.fuelType(),
                job.preferredLanguage(),
                str(job.scheduledAt()),
                str(job.startedAt()),
                str(job.completedAt()),
                str(job.approvedAt()),
                str(job.publishedAt()),
                str(job.cancelledAt()),
                job.approvedBy(),
                job.cancelledBy(),
                job.cancelReason(),
                job.score(),
                job.gradeCode(),
                job.safetyCapApplied(),
                job.safetyCapReason(),
                job.consentGranted(),
                job.signaturePresent(),
                str(job.createdAt()),
                str(job.updatedAt()),
                job.version(),
                allowedActions(job, caller, hasActiveLink),
                job.scheduledAt() != null && job.durationMinutes() == null
                        ? java.util.stream.Stream.concat(
                                        warnings.stream(),
                                        java.util.stream.Stream.of("SCHEDULE_DURATION_UNKNOWN"))
                                .toList()
                        : warnings,
                job.durationMinutes(),
                str(job.acknowledgedAt()),
                str(job.closedAt()),
                job.source(),
                creatorName);
    }

    private List<String> duplicateVinWarnings(JobRow job) {
        if (job.vehicleVin() == null || job.vehicleVin().isBlank()) {
            return List.of();
        }
        long others = store.countOtherJobsWithVin(job.workshopId(),
                job.vehicleVin().trim().toUpperCase(java.util.Locale.ROOT), job.id());
        return others > 0 ? List.of("DUPLICATE_VIN") : List.of();
    }

    private TemplateItemDto templateItemDto(TemplateItemRow item, String lang) {
        String label =
                contentTranslations.resolve(
                        "ITEM", item.itemVersionId(), "label", lang, item.label());
        String categoryName =
                contentTranslations.resolve(
                        "CATEGORY", item.categoryId(), "name", lang, item.categoryName());
        return new TemplateItemDto(item.itemVersionId(), item.stableCode(), label,
                item.categoryId(), categoryName,
                item.safetyCritical(), item.measurementUnit(), item.sortOrder());
    }

    private AssignmentDto assignmentDto(AssignmentRow row) {
        return new AssignmentDto(
                row.id(),
                row.technicianId(),
                displayName(row.technicianId()),
                row.assignedBy(),
                str(row.assignedAt()),
                str(row.unassignedAt()),
                row.reason(),
                row.endReason());
    }

    private PublicLinkDto linkDto(JobRow job, LinkRow link, boolean includeToken) {
        if (link == null) {
            return new PublicLinkDto(job.id(), "PENDING", null, null, qrPath(job.id()), false,
                    null, null, null);
        }
        String token = includeToken ? tokens.decrypt(link.tokenEncrypted()) : null;
        return new PublicLinkDto(job.id(), link.status(),
                token == null ? null : publicUrl(token), token, qrPath(job.id()),
                link.pdfDownloadEnabled(), str(link.activatedAt()), str(link.revokedAt()),
                link.revocationReason());
    }

    private ReportDocumentDto documentDto(String jobId, DocumentRow row) {
        return new ReportDocumentDto(row.id(), row.documentTypeCode(), row.nameEn(), row.nameAr(),
                row.language(), row.status(), row.bytes(), str(row.generatedAt()), row.error(),
                "/api/v1/workshop/jobs/" + jobId + "/documents/" + row.id() + "/content");
    }

    private String publicUrl(String token) {
        return publicBaseUrl + "/r/" + token;
    }

    private String qrPath(String jobId) {
        return "/api/v1/workshop/jobs/" + jobId + "/qr";
    }

    /**
     * Build the normalized {@code ReportSnapshot} shape that
     * {@code ReportViewMapper.publicPage} deserializes. The previous version
     * stored a job/findings summary, which produced an empty or failing public
     * report. Only allowlisted display data is stored; VIN is masked and customer
     * contact fields are not written.
     */
    /** Append a render revision when reviewed copy changes; never rewrite approval or findings. */
    private ReportVersionRow localizeApprovedVersion(
            JobRow job, ReportVersionRow version, String language, CurrentUser caller) {
        if (language.equals(languageCatalog.defaultLanguage())) return version;
        try {
            var root =
                    (com.fasterxml.jackson.databind.node.ObjectNode)
                            objectMapper.readTree(version.snapshotJson());
            var original = objectMapper.writeValueAsString(root);
            localizeSnapshotLabels(root, job, language);
            if (original.equals(objectMapper.writeValueAsString(root))) return version;
            int next = store.nextReportVersionNo(job.id());
            root.put("reportVersion", next);
            String json = objectMapper.writeValueAsString(root);
            store.insertReportVersion(
                    job.id(), next, json, sha256(json), caller.userId().toString());
            audit.record(
                    caller,
                    "REPORT_LOCALIZED_VERSION_CREATED",
                    "JOB",
                    job.id(),
                    Map.of("reportVersion", version.versionNo()),
                    Map.of("reportVersion", next, "language", language),
                    null,
                    null);
            return store.latestReportVersion(job.id()).orElseThrow();
        } catch (JsonProcessingException exception) {
            throw ApiException.conflict(
                    "REPORT_SNAPSHOT_INVALID", "The approved report cannot be read");
        }
    }

    /**
     * REC-12 language regeneration. Creates a new render revision of the
     * latest report version in {@code language}: the stored snapshot is
     * copied, its display labels are resolved for the language and its
     * recorded language is updated. The inspection data, results and evidence
     * are never re-evaluated, and historical versions and their PDFs are never
     * overwritten (a new version gets a new document row and storage key).
     * The active public link follows the new version when one exists.
     */
    @Transactional
    public ReportVersionRow regenerateReportLanguage(CurrentUser caller, String jobId,
                                                     String language) {
        String workshopId = requireWorkshop(caller);
        JobRow job = requireLockedJob(workshopId, jobId);
        ReportVersionRow version = store.latestReportVersion(jobId).orElseThrow(
                () -> new ApiException(HttpStatus.CONFLICT, "REPORT_NOT_READY",
                        "error.report.notReady", "The report is not ready"));
        String normalized = languageCatalog.normalize(language);
        // Same governance as publish: a non-default render language must not
        // bypass the safety-critical translation review gate.
        if (!normalized.equals(languageCatalog.defaultLanguage())) {
            reviewGate.assertJobPublish(store.reportItems(jobId).stream()
                    .map(ReportItemRow::itemVersionId)
                    .filter(id -> id != null && !id.isBlank())
                    .toList(), normalized);
        }
        var root = (com.fasterxml.jackson.databind.node.ObjectNode) readJson(
                version.snapshotJson(), "REPORT_SNAPSHOT_INVALID",
                "The approved report cannot be read");
        String previousLanguage = root.path("language").asText("");
        localizeSnapshotLabels(root, job, normalized);
        int next = store.nextReportVersionNo(jobId);
        root.put("reportVersion", next);
        root.put("language", normalized);
        String json = json(root);
        String newVersionId =
                store.insertReportVersion(jobId, next, json, sha256(json),
                        caller.userId().toString());
        documents.generateForVersion(job, newVersionId, normalized);
        LinkRow active = store.activeLink(jobId).orElse(null);
        if (active != null) {
            store.updateLinkReportVersion(active.id(), newVersionId);
        }
        audit.record(caller, "REPORT_GENERATED", "JOB", jobId,
                Map.of("reportVersion", version.versionNo(),
                        "language", previousLanguage),
                Map.of("reportVersion", next, "language", normalized), null, null);
        return store.findReportVersion(newVersionId).orElseThrow();
    }

    /** Resolves the snapshot's stored display labels for {@code language}, in place. */
    private void localizeSnapshotLabels(
            com.fasterxml.jackson.databind.node.ObjectNode root, JobRow job, String language) {
        var rows = store.reportItems(job.id());
        var byCode =
                rows.stream()
                        .collect(
                                java.util.stream.Collectors.toMap(
                                        ReportItemRow::itemCode,
                                        java.util.function.Function.identity()));
        for (var category : root.path("categories")) {
            String categoryId = category.path("categoryId").asText("");
            if (categoryId.isBlank()) {
                var first = category.path("items").path(0);
                var row = byCode.get(first.path("stableCode").asText());
                if (row != null) categoryId = row.categoryId();
            }
            if (!categoryId.isBlank())
                ((com.fasterxml.jackson.databind.node.ObjectNode) category)
                        .put(
                                "label",
                                contentTranslations.resolve(
                                        "CATEGORY",
                                        categoryId,
                                        "name",
                                        language,
                                        category.path("labelEn").asText()));
            for (var item : category.path("items")) localizeReportItem(item, byCode, language);
        }
        for (var item : root.path("keyFindings")) localizeReportItem(item, byCode, language);
        // TPL6-01: the stage section repeats item rows; localize them with
        // the rest of the report so the stage table never mixes languages.
        for (var stage : root.path("stages")) {
            for (var item : stage.path("items")) localizeReportItem(item, byCode, language);
        }
    }

    private void localizeReportItem(
            com.fasterxml.jackson.databind.JsonNode raw,
            Map<String, ReportItemRow> byCode,
            String language) {
        var row = byCode.get(raw.path("stableCode").asText());
        if (row == null) return;
        var item = (com.fasterxml.jackson.databind.node.ObjectNode) raw;
        item.put(
                "label",
                contentTranslations.resolve(
                        "ITEM",
                        row.itemVersionId(),
                        "label",
                        language,
                        item.path("labelEn").asText()));
        item.put(
                "instruction",
                contentTranslations.resolve(
                        "ITEM",
                        row.itemVersionId(),
                        "instruction",
                        language,
                        item.path("instructionEn").asText()));
        item.put(
                "standardSpec",
                contentTranslations.resolve(
                        "ITEM",
                        row.itemVersionId(),
                        "standardSpec",
                        language,
                        row.standardSpecEn()));
    }

    private String snapshot(
            JobRow job, Evaluation evaluation, ScoreResult score, int reportVersionNo) {
        String language = reportLanguage(job);
        List<ReportItemRow> rows = store.reportItems(job.id());
        List<ReportIssueValueRow> allIssueValues = store.reportIssueValues(job.id());
        Map<String, List<ReportIssueValueRow>> issueValuesByItem = new LinkedHashMap<>();
        Map<String, Map<String, String>> fieldEnglish = new LinkedHashMap<>();
        Map<String, Map<String, String>> optionEnglish = new LinkedHashMap<>();
        for (ReportIssueValueRow iv : allIssueValues) {
            issueValuesByItem.computeIfAbsent(iv.itemCode(), ignored -> new ArrayList<>()).add(iv);
            if (iv.fieldId() != null && iv.fieldLabelEn() != null) {
                fieldEnglish.put(iv.fieldId(), Map.of("label", iv.fieldLabelEn()));
            }
            if (iv.optionValueId() != null && iv.optionLabelEn() != null) {
                optionEnglish.put(iv.optionValueId(), Map.of("label", iv.optionLabelEn()));
            }
        }
        Map<String, Map<String, String>> localizedFields = fieldEnglish.isEmpty()
                ? Map.of()
                : contentTranslations.resolveMany("ISSUE_FIELD", fieldEnglish, language);
        Map<String, Map<String, String>> localizedOptions = optionEnglish.isEmpty()
                ? Map.of()
                : contentTranslations.resolveMany("OPTION_VALUE", optionEnglish, language);

        Map<String, List<ReportItemRow>> grouped = new LinkedHashMap<>();
        for (ReportItemRow row : rows) {
            grouped.computeIfAbsent(row.categoryEn(), ignored -> new ArrayList<>()).add(row);
        }
        List<Map<String, Object>> categories = new ArrayList<>();
        List<Map<String, Object>> keyFindings = new ArrayList<>();
        Map<String, Map<String, Object>> itemsByCode = new LinkedHashMap<>();
        for (Map.Entry<String, List<ReportItemRow>> entry : grouped.entrySet()) {
            List<Map<String, Object>> items = new ArrayList<>();
            for (ReportItemRow row : entry.getValue()) {
                Map<String, Object> item = new LinkedHashMap<>();
                item.put("stableCode", row.itemCode());
                item.put("labelEn", row.labelEn());
                item.put("label", contentTranslations.resolve("ITEM", row.itemVersionId(),
                        "label", language, row.labelEn()));
                item.put("instructionEn", row.instructionEn());
                item.put("instruction", contentTranslations.resolve("ITEM", row.itemVersionId(),
                        "instruction", language, row.instructionEn()));
                item.put("standardSpec", contentTranslations.resolve("ITEM",
                        row.itemVersionId(), "standardSpec", language, row.standardSpecEn()));
                item.put("resultCode", row.resultCode());
                item.put("score", row.score());
                item.put("labelAr", row.labelAr());
                item.put("instructionAr", row.instructionAr());
                item.put("severityCode", row.severityCode());
                boolean arabicNote = "ar".equals(language) && !isBlank(row.notesAr());
                String legacyNote = arabicNote ? row.notesAr() : row.notesEn() == null ? "" : row.notesEn();
                List<ReportIssueValueRow> rawIssueValues =
                        issueValuesByItem.getOrDefault(row.itemCode(), List.of());
                List<Map<String, Object>> issueValueMaps = new ArrayList<>();
                List<FindingNoteComposer.NoteValue> noteValues = new ArrayList<>();
                for (ReportIssueValueRow iv : rawIssueValues) {
                    Map<String, Object> ivMap = new LinkedHashMap<>();
                    ivMap.put("fieldCode", iv.fieldCode());
                    ivMap.put("valueIndex", iv.valueIndex());
                    ivMap.put("optionValueCode", iv.optionValueCode());
                    ivMap.put("numericValue", iv.numericValue());
                    ivMap.put("unitCode", iv.unitCode());
                    ivMap.put("textValue", iv.textValue());
                    issueValueMaps.add(ivMap);

                    String fieldLabel = iv.fieldId() == null ? iv.fieldLabelEn()
                            : localizedFields.getOrDefault(iv.fieldId(), Map.of())
                                    .getOrDefault("label", iv.fieldLabelEn());
                    String optionLabel = iv.optionValueId() == null ? iv.optionLabelEn()
                            : localizedOptions.getOrDefault(iv.optionValueId(), Map.of())
                                    .getOrDefault("label", iv.optionLabelEn());
                    noteValues.add(new FindingNoteComposer.NoteValue(
                            iv.fieldCode(),
                            fieldLabel,
                            iv.valueIndex(),
                            iv.optionValueCode(),
                            optionLabel,
                            iv.numericValue(),
                            iv.unitCode(),
                            iv.textValue(),
                            iv.sortOrder()));
                }
                String generatedNote = isBlank(legacyNote)
                        ? FindingNoteComposer.compose(language, row.resultCode(), noteValues)
                        : "";
                item.put("note", legacyNote);
                item.put("generatedNote", generatedNote);
                item.put(
                        "noteLanguage",
                        isBlank(legacyNote) && !generatedNote.isBlank()
                                ? language
                                : (arabicNote ? "ar" : "en"));
                item.put("issueValues", issueValueMaps);
                item.put("reasonCode", row.reasonCode() == null ? "" : row.reasonCode());
                item.put("reasonText", row.reasonCode() == null ? "" : row.reasonCode());
                item.put("evidenceIds", store.reportEvidenceIds(job.id(), row.itemCode()));
                item.put("measurements", store.reportMeasurements(job.id(), row.itemCode())
                        .stream().map(measurement -> {
                            Map<String, Object> value = new LinkedHashMap<>();
                            value.put("fieldCode", measurement.fieldCode());
                            value.put("valueIndex", measurement.valueIndex());
                            value.put("numericValue", measurement.numericValue());
                            value.put("unitCode", measurement.unitCode());
                            value.put("resultCode", measurement.resultCode());
                            value.put("score", measurement.score());
                            return value;
                        }).toList());
                items.add(item);
                itemsByCode.put(row.itemCode(), item);
                if ("DEFECT_FOUND".equals(row.resultCode())
                        || "ATTENTION_RECOMMENDED".equals(row.resultCode())) {
                    keyFindings.add(item);
                }
            }
            Map<String, Object> category = new LinkedHashMap<>();
            category.put("labelEn", entry.getKey());
            ReportItemRow first = entry.getValue().get(0);
            category.put("categoryId", first.categoryId());
            category.put("label", contentTranslations.resolve("CATEGORY", first.categoryId(),
                    "name", language, entry.getKey()));
            category.put("items", items);
            categories.add(category);
        }
        keyFindings.sort(Comparator.comparingInt(item ->
                severityRank((String) item.get("severityCode"))));

        Map<String, Object> vehicle = new LinkedHashMap<>();
        vehicle.put("make", job.vehicleMake());
        vehicle.put("model", job.vehicleModel());
        vehicle.put("year", job.vehicleYear());
        vehicle.put("vinMasked", maskVin(job.vehicleVin()));
        vehicle.put("odometerValue", job.odometerValue());
        vehicle.put("odometerUnit", job.odometerUnit());
        var jobContext = store.jobContext(job.id());
        vehicle.put("vehicleType", jobContext == null ? null : jobContext.vehicleType());
        vehicle.put("transmission", job.transmission());
        vehicle.put("fuelType", job.fuelType());

        Map<String, Object> inspection = new LinkedHashMap<>();
        inspection.put("scope", jobContext == null ? null : jobContext.scope());
        inspection.put("templateVersionNo", store.templateVersion(job.templateVersionId(),
                        job.workshopId(), organisationOf(job.workshopId()))
                .map(TemplateVersionRow::versionNo).orElse(null));
        inspection.put("dateTime", str(job.completedAt()));

        String workshopName = null;
        String workshopBranch = null;
        try {
            Workshop workshop = workshops.findById(UUID.fromString(job.workshopId())).orElse(null);
            if (workshop != null) {
                workshopName = workshop.getName();
                workshopBranch = workshop.getBranchName();
            }
        } catch (IllegalArgumentException ignored) {
            // Legacy/non-UUID workshop id: leave the display fields blank.
        }

        Map<String, Object> workshopMap = new LinkedHashMap<>();
        workshopMap.put("name", workshopName);
        workshopMap.put("branch", workshopBranch);

        Map<String, Object> technician = new LinkedHashMap<>();
        technician.put("displayName", displayName(job.assignedTechnicianId()));

        Map<String, Object> coverage = new LinkedHashMap<>();
        int total = evaluation.total();
        long notApplicable =
                rows.stream().filter(row -> "NOT_APPLICABLE".equals(row.resultCode())).count();
        long notChecked =
                rows.stream().filter(row -> "NOT_CHECKED".equals(row.resultCode())).count();
        long couldNotVerify =
                rows.stream().filter(row -> "COULD_NOT_VERIFY".equals(row.resultCode())).count();
        coverage.put("total", total);
        coverage.put("applicable", total - notApplicable);
        coverage.put("completed", rows.size() - notApplicable - notChecked - couldNotVerify);
        coverage.put("notApplicable", notApplicable);
        coverage.put("notChecked", notChecked);
        coverage.put("couldNotVerify", couldNotVerify);

        Map<String, Object> summary = summary(job, evaluation);

        Map<String, Object> snapshot = new LinkedHashMap<>();
        snapshot.put("reportNumber", job.reference());
        snapshot.put("reportVersion", reportVersionNo);
        snapshot.put("finalizedAt", str(LocalDateTime.now(ZoneOffset.UTC)));
        snapshot.put("publishedAt", "");
        snapshot.put("vehicle", vehicle);
        snapshot.put("inspection", inspection);
        snapshot.put("workshop", workshopMap);
        snapshot.put("technician", technician);
        store.reportSignature(job.id())
                .ifPresent(signature -> {
                    byte[] bytes = storage.get(signature.storageKey());
                    String actualHash;
                    try {
                        actualHash =
                                java.util.HexFormat.of()
                                        .formatHex(
                                                java.security.MessageDigest.getInstance("SHA-256")
                                                        .digest(bytes));
                    } catch (java.security.NoSuchAlgorithmException exception) {
                        throw new IllegalStateException(exception);
                    }
                    if (!actualHash.equals(signature.signatureHash()))
                        throw ApiException.conflict(
                                "SIGNATURE_INTEGRITY_FAILED", "Signature integrity check failed");
                    snapshot.put(
                            "signature",
                            Map.of(
                                    "signerName",
                                    signature.signerName(),
                                    "signedAt",
                                    InstantTimes.formatUtc(signature.signedAt()),
                                    "hash",
                                    signature.signatureHash(),
                                    "imageDataUri",
                                    "data:image/png;base64,"
                                            + java.util.Base64.getEncoder().encodeToString(bytes)));
                });
        snapshot.put("customerName", CustomerNames.mask(job.customerName()));
        snapshot.put("coverage", coverage);
        snapshot.put("summary", summary);
        snapshot.put("score", score.score());
        snapshot.put("gradeCode", score.grade());
        var submissions = store.submissions(job.id());
        if (!submissions.isEmpty()) {
            var submitted = submissions.getFirst();
            if (!sha256(submitted.snapshotJson()).equals(submitted.snapshotHash()))
                throw ApiException.conflict("SUBMISSION_INTEGRITY_FAILED", "Submission integrity check failed");
            try {
                var boundaries = objectMapper.readTree(submitted.snapshotJson()).path("gradeBoundaries");
                if (boundaries.isArray())
                    snapshot.put("gradeBoundaries", objectMapper.convertValue(boundaries, Object.class));
            } catch (JsonProcessingException exception) {
                throw ApiException.conflict("SUBMISSION_INTEGRITY_FAILED", "Submission cannot be read");
            }
        }
        snapshot.put("safetyCapApplied", score.capApplied());
        snapshot.put("safetyCapReason", score.capReason());
        snapshot.put("keyFindings", keyFindings);
        snapshot.put("categories", categories);
        snapshot.put("stages", stages(job, itemsByCode));
        snapshot.put("notChecked", List.of());
        snapshot.put("limitations", com.truereport.reports.ReportMessages.limitations(language));
        snapshot.put("disclaimer", com.truereport.reports.ReportMessages.disclaimer(language));
        snapshot.put("verificationHash", null);
        snapshot.put("language", language);
        return json(snapshot);
    }

    /**
     * TPL6-01: stage grouping for the report. The stages (names, order,
     * prerequisite, item membership) come from the pinned checklist of the
     * job, never from the live template rows, so a later template edit cannot
     * change a stored report. A pinned item without a report row is shown as
     * not checked - a blocked or missing entry is never reported as passed.
     */
    private List<Map<String, Object>> stages(JobRow job,
                                             Map<String, Map<String, Object>> itemsByCode) {
        Optional<String> pinned = store.pinnedChecklistSnapshot(job.id());
        if (pinned.isEmpty()) {
            return List.of();
        }
        var root = readJson(pinned.get(), "CHECKLIST_SNAPSHOT_INVALID",
                "The pinned checklist cannot be read");
        List<Map<String, Object>> stages = new ArrayList<>();
        for (var stage : root.path("stages")) {
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("code", stage.path("code").asText());
            row.put("nameEn", stage.path("nameEn").asText());
            row.put("nameAr", stage.path("nameAr").asText(""));
            row.put("sortOrder", stage.path("sortOrder").asInt());
            var prerequisite = stage.path("prerequisiteStageCode");
            row.put("prerequisiteStageCode",
                    prerequisite.isMissingNode() || prerequisite.isNull()
                            ? null : prerequisite.asText());
            List<Map<String, Object>> stageItems = new ArrayList<>();
            for (var code : stage.path("itemCodes")) {
                Map<String, Object> item = itemsByCode.get(code.asText());
                stageItems.add(item != null ? item : unassessedItem(code.asText()));
            }
            row.put("items", stageItems);
            stages.add(row);
        }
        return stages;
    }

    /** Honest placeholder: no assessment row means not checked, never passed. */
    private static Map<String, Object> unassessedItem(String itemCode) {
        Map<String, Object> item = new LinkedHashMap<>();
        item.put("stableCode", itemCode);
        item.put("labelEn", itemCode);
        item.put("resultCode", "NOT_CHECKED");
        item.put("reasonCode", "");
        item.put("reasonText", "");
        return item;
    }

    private JsonNode readJson(String json, String code, String message) {
        try {
            return objectMapper.readTree(json);
        } catch (JsonProcessingException exception) {
            throw ApiException.conflict(code, message);
        }
    }

    private static int severityRank(String severity) {
        return switch (severity == null ? "" : severity) {
            case "SAFETY_CRITICAL" -> 0;
            case "MAJOR" -> 1;
            case "MODERATE" -> 2;
            case "MINOR" -> 3;
            default -> 4;
        };
    }

    /**
     * Headline report figures, computed from the same item/result data the
     * score engine uses, so the report and the review endpoint cannot drift.
     */
    private Map<String, Object> summary(JobRow job, Evaluation evaluation) {
        List<TemplateItemRow> items = store.templateItems(job.templateVersionId());
        Map<String, ResultRow> results = resultsByItem(job.id());
        int findingsCount = 0;
        int safetyCriticalCount = 0;
        int passedCount = 0;
        for (TemplateItemRow item : items) {
            ResultRow result = results.get(item.itemVersionId());
            if (result == null) {
                continue;
            }
            String code = result.resultCode();
            if ("NO_ISSUE_OBSERVED".equals(code)) {
                passedCount++;
            }
            if ("DEFECT_FOUND".equals(code) || "ATTENTION_RECOMMENDED".equals(code)) {
                findingsCount++;
            }
            if (item.safetyCritical() && "DEFECT_FOUND".equals(code)) {
                safetyCriticalCount++;
            }
        }
        long notApplicable =
                results.values().stream()
                        .filter(row -> "NOT_APPLICABLE".equals(row.resultCode()))
                        .count();
        long completed =
                results.values().stream()
                        .filter(row ->
                                Set.of("NO_ISSUE_OBSERVED", "ATTENTION_RECOMMENDED", "DEFECT_FOUND")
                                        .contains(row.resultCode()))
                        .count();
        long applicable = items.size() - notApplicable;
        double coveragePercent =
                applicable <= 0 ? 0.0 : Math.round(completed * 1000.0 / applicable) / 10.0;
        Map<String, Object> summary = new LinkedHashMap<>();
        summary.put("findingsCount", findingsCount);
        summary.put("safetyCriticalCount", safetyCriticalCount);
        summary.put("passedCount", passedCount);
        summary.put("coveragePercent", coveragePercent);
        return summary;
    }

    private static String maskVin(String vin) {
        if (vin == null || vin.isBlank()) {
            return "";
        }
        String clean = vin.trim();
        return clean.length() <= 4 ? "****" : "****" + clean.substring(clean.length() - 4);
    }

    private void notify(String workshopId, String userId, String type, Map<String, ?> payload) {
        if (userId == null) {
            return;
        }
        store.insertNotification(workshopId, userId, type, json(payload));
        // M5-07: the same notification also nudges the recipient's devices
        // (after commit, best-effort - never part of this transaction).
        push.sendToUser(userId, workshopId, type, payload);
    }

    private String displayName(String userId) {
        if (isBlank(userId)) {
            return null;
        }
        try {
            return users.findById(UUID.fromString(userId)).map(User::getDisplayName).orElse(null);
        } catch (IllegalArgumentException exception) {
            return null;
        }
    }

    private static boolean isUuid(String value) {
        try {
            UUID.fromString(value);
            return true;
        } catch (IllegalArgumentException exception) {
            return false;
        }
    }

    private void checkVersion(JobRow job, Integer version) {
        if (version != null && version != job.version()) {
            throw ApiException.versionConflict("The job was modified by someone else");
        }
    }

    private static String requireReason(String reason) {
        if (isBlank(reason)) {
            throw ApiException.validation("REASON_REQUIRED", "A reason is required",
                    List.of(field("reason", "REQUIRED")));
        }
        if (reason.trim().length() > 255)
            throw ApiException.unprocessable(
                    "REASON_TOO_LONG", "A reason must be at most 255 characters");
        return reason.trim();
    }

    private String validateStatus(String status) {
        String value = status == null ? "" : status.trim().toUpperCase(Locale.ROOT);
        if (!value.isEmpty() && !STATUSES.contains(value)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_FILTER",
                    "error.status.invalid", "Invalid job status filter");
        }
        return value;
    }

    private LocalDateTime parseDate(String value, boolean startOfDay) {
        if (isBlank(value)) {
            return null;
        }
        try {
            if (value.trim().length() == 10) {
                LocalDate date = LocalDate.parse(value.trim());
                return InstantTimes.dubaiDayBoundUtc(date, startOfDay);
            }
            return creation.parseDateTime(value);
        } catch (DateTimeParseException exception) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "DATE_INVALID",
                    "error.badRequest", "Invalid date filter");
        }
    }

    private String orKeep(String incoming, String existing) {
        return incoming == null ? existing : incoming;
    }

    private static String str(LocalDateTime value) {
        return InstantTimes.formatUtc(value);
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

    private String json(Object value) {
        try {
            return objectMapper.writeValueAsString(value);
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("Unable to serialize payload", exception);
        }
    }

    private static String sha256(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }

    private <T> Optional<T> replay(String actorId, String endpoint, String key, Class<T> type) {
        return idempotency.find(actorId, endpoint, key).map(stored -> {
            try {
                return objectMapper.readValue(stored.json(), type);
            } catch (JsonProcessingException exception) {
                throw new IllegalStateException("Unable to read idempotent response", exception);
            }
        });
    }

    private void storeIdempotent(String actorId, String endpoint, String key, int status,
                                 Object response) {
        idempotency.store(actorId, endpoint, key, status, response);
    }
}
