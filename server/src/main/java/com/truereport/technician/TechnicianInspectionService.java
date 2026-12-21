package com.truereport.technician;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.billing.EntitlementService;
import com.truereport.billing.UsageService;
import com.truereport.jobs.JobCreationService;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.TemplateItemDto;
import com.truereport.media.EvidenceContentInspector;
import com.truereport.reports.FindingNoteComposer;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.idempotency.IdempotencyService;
import com.truereport.shared.outbox.OutboxWriter;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.shared.taxonomy.FieldRole;
import com.truereport.shared.taxonomy.JobStatuses;
import com.truereport.shared.time.InstantTimes;
import com.truereport.shared.time.WallClockTimes;
import com.truereport.shared.web.PageValidator;
import com.truereport.shared.uuid.UuidV7;
import com.truereport.technician.JobSnapshotPinService.ItemConfig;
import com.truereport.technician.JobSnapshotPinService.IssueFieldDef;
import com.truereport.technician.JobSnapshotPinService.PinnedChecklist;
import com.truereport.technician.TechnicianStore.AssessmentRow;
import com.truereport.technician.TechnicianStore.ConflictRow;
import com.truereport.technician.TechnicianStore.EvidenceRow;
import com.truereport.technician.TechnicianStore.EvidenceRuleRow;
import com.truereport.technician.TechnicianStore.GradeBoundaryRow;
import com.truereport.technician.TechnicianStore.IssueFieldRow;
import com.truereport.technician.TechnicianStore.IssueValueRow;
import com.truereport.technician.TechnicianStore.ItemRow;
import com.truereport.technician.TechnicianStore.JobRow;
import com.truereport.technician.TechnicianStore.MeasureBandRow;
import com.truereport.technician.TechnicianStore.MeasurementRow;
import com.truereport.technician.TechnicianStore.OptionRow;
import com.truereport.technician.TechnicianStore.ScoreBandRow;
import com.truereport.technician.TechnicianStore.ScoringRuleRow;
import com.truereport.technician.TechnicianStore.StageRow;
import com.truereport.technician.TechnicianStore.TemplateRow;
import com.truereport.technician.api.TechnicianDtos.AssessmentDto;
import com.truereport.technician.api.TechnicianDtos.AssessmentRequest;
import com.truereport.technician.api.TechnicianDtos.BlockerDto;
import com.truereport.technician.api.TechnicianDtos.CategoryDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistItemDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistStageDto;
import com.truereport.technician.api.TechnicianDtos.CompleteDto;
import com.truereport.technician.api.TechnicianDtos.CompleteRequest;
import com.truereport.technician.api.TechnicianDtos.ConflictDetailDto;
import com.truereport.technician.api.TechnicianDtos.ConflictDto;
import com.truereport.technician.api.TechnicianDtos.EvidenceCompleteRequest;
import com.truereport.technician.api.TechnicianDtos.EvidenceDto;
import com.truereport.technician.api.TechnicianDtos.EvidenceInitRequest;
import com.truereport.technician.api.TechnicianDtos.EvidenceRuleDto;
import com.truereport.technician.api.TechnicianDtos.IssueFieldDto;
import com.truereport.technician.api.TechnicianDtos.IssueValueDto;
import com.truereport.technician.api.TechnicianDtos.JobPageDto;
import com.truereport.technician.api.TechnicianDtos.JobSummaryDto;
import com.truereport.technician.api.TechnicianDtos.MeasurementBandDto;
import com.truereport.technician.api.TechnicianDtos.MeasurementDto;
import com.truereport.technician.api.TechnicianDtos.OptionDto;
import com.truereport.technician.api.TechnicianDtos.PinnedDto;
import com.truereport.technician.api.TechnicianDtos.ProgressDto;
import com.truereport.technician.api.TechnicianDtos.ResolveConflictRequest;
import com.truereport.technician.api.TechnicianDtos.ReviewDto;
import com.truereport.technician.api.TechnicianDtos.ScoreBandDto;
import com.truereport.technician.api.TechnicianDtos.SelfServiceTemplateDto;
import com.truereport.technician.api.TechnicianDtos.SignatureDto;
import com.truereport.technician.api.TechnicianDtos.SignatureRequest;
import com.truereport.technician.api.TechnicianDtos.SummaryDto;
import com.truereport.technician.api.TechnicianDtos.SyncMutation;
import com.truereport.technician.api.TechnicianDtos.SyncRequest;
import com.truereport.technician.api.TechnicianDtos.SyncResult;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Base64;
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

import javax.imageio.ImageIO;

@Service
public class TechnicianInspectionService {

    static final Set<String> CANONICAL_RESULTS = new LinkedHashSet<>(List.of(
            "NO_ISSUE_OBSERVED", "ATTENTION_RECOMMENDED", "DEFECT_FOUND", "NOT_CHECKED",
            "NOT_APPLICABLE", "COULD_NOT_VERIFY"));

    /** T-01: skip/N-A/unable states carried as existing canonical results. */
    static final Set<String> NON_INSPECTION_RESULTS = Set.of(
            "NOT_CHECKED", "NOT_APPLICABLE", "COULD_NOT_VERIFY");

    /** T-01: non-inspection states that block sign-off (N/A is final). */
    static final Set<String> BLOCKING_NON_INSPECTION_RESULTS = Set.of(
            "NOT_CHECKED", "COULD_NOT_VERIFY");

    private static final Map<String, Integer> RESULT_RANK = Map.of(
            "NO_ISSUE_OBSERVED", 0,
            "NOT_APPLICABLE", 1,
            "NOT_CHECKED", 2,
            "COULD_NOT_VERIFY", 3,
            "ATTENTION_RECOMMENDED", 4,
            "DEFECT_FOUND", 5);

    private static final Set<String> JOB_STATUSES = Set.copyOf(JobStatuses.ALL);
    private static final Set<String> EDITABLE_STATUSES = Set.of("ASSIGNED", "IN_PROGRESS");

    /**
     * TCH-01: allowed drift between a submitted item score and the score the
     * server resolves from the item's configured band, measurement band or
     * approved per-result default. Scores are integers end to end (DTO, band
     * config, DB column), so there is no floating-point rounding to absorb:
     * the tolerance is exact match (0 points). A wider tolerance would let a
     * stale client slip past the consistency check with a different band's
     * number and is not justified by anything in the pipeline.
     */
    static final int SCORE_TOLERANCE = 0;
    private static final Set<String> PHOTO_MIMES = Set.of(
            "image/jpeg", "image/heic", "image/heif", "image/webp");
    private static final Set<String> VIDEO_MIMES = Set.of(
            "video/mp4", "video/webm", "video/quicktime");
    private static final Set<String> DOCUMENT_MIMES = Set.of(
            "application/pdf", "image/jpeg", "image/png", "image/heic", "image/heif",
            "image/webp");
    private static final Set<String> SIGNATURE_METHODS = Set.of(
            "DRAWN", "TYPED", "PIN", "DEVICE");
    private static final Set<String> PHOTO_VIDEO_SOURCES = Set.of("CAMERA", "FILE", "IMPORT");
    private static final Set<String> DOCUMENT_SOURCES = Set.of("CAMERA", "FILE", "SCANNER", "IMPORT");
    private static final List<String> GRADE_ORDER = List.of("A", "B", "C", "D");
    private static final long MAX_PHOTO_BYTES = 20L * 1024 * 1024;
    private static final long MAX_VIDEO_BYTES = 50L * 1024 * 1024;
    private static final long MAX_DOCUMENT_BYTES = 20L * 1024 * 1024;

    private final TechnicianStore store;
    private final PlatformJobStore jobStore;
    private final JobSnapshotPinService pin;
    private final FieldAuditService audit;
    private final com.truereport.media.VehiclePhotoStore vehiclePhotos;

    private final IdempotencyService idempotency;
    private final ObjectStorage storage;
    private final ObjectMapper objectMapper;
    private final boolean allowFileSource;
    private final com.truereport.shared.i18n.ContentTranslationService contentTranslations;
    private final com.truereport.shared.i18n.RequestLanguageContext languageContext;
    private final JobCreationService jobCreation;
    private final UsageService usage;
    private final EntitlementService entitlements;
    private final com.truereport.tenancy.WorkshopRepository workshops;
    private final OutboxWriter outbox;
    private final com.truereport.push.PushSender push;

    public TechnicianInspectionService(
            TechnicianStore store,
            PlatformJobStore jobStore,
            JobSnapshotPinService pin,
            FieldAuditService audit,
            IdempotencyService idempotency,
            ObjectStorage storage,
            ObjectMapper objectMapper,
            @Value("${truereport.evidence.allow-file-source:true}") boolean allowFileSource,
            com.truereport.shared.i18n.ContentTranslationService contentTranslations,
            com.truereport.shared.i18n.RequestLanguageContext languageContext,
            com.truereport.media.VehiclePhotoStore vehiclePhotos,
            JobCreationService jobCreation,
            UsageService usage,
            EntitlementService entitlements,
            com.truereport.tenancy.WorkshopRepository workshops,
            OutboxWriter outbox,
            com.truereport.push.PushSender push) {
        this.store = store;
        this.jobStore = jobStore;
        this.pin = pin;
        this.audit = audit;

        this.idempotency = idempotency;
        this.storage = storage;
        this.objectMapper = objectMapper;
        this.allowFileSource = allowFileSource;
        this.contentTranslations = contentTranslations;
        this.languageContext = languageContext;
        this.vehiclePhotos = vehiclePhotos;
        this.jobCreation = jobCreation;
        this.usage = usage;
        this.entitlements = entitlements;
        this.workshops = workshops;
        this.outbox = outbox;
        this.push = push;
    }

    // ------------------------------------------------------------------ jobs

    @Transactional(readOnly = true)
    public JobPageDto listJobs(CurrentUser caller, int page, int size, String status) {
        String workshopId = requireWorkshop(caller);
        String filter = status == null ? "" : status.trim().toUpperCase(Locale.ROOT);
        if (!filter.isEmpty() && !JOB_STATUSES.contains(filter)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_FILTER",
                    "error.status.invalid", "Invalid job status filter");
        }
        PageValidator.ValidatedPage paging = PageValidator.validate(page, size);
        int safePage = paging.page();
        int safeSize = paging.size();
        List<JobRow> rows = store.listJobs(workshopId, caller.userId().toString(), filter,
                safePage * safeSize, safeSize);
        long total = store.countJobs(workshopId, caller.userId().toString(), filter);
        int totalPages = (int) Math.ceil((double) total / safeSize);
        return new JobPageDto(rows.stream().map(this::jobSummary).toList(), safePage, safeSize,
                total, totalPages);
    }

    @Transactional(readOnly = true)
    public JobSummaryDto job(CurrentUser caller, String jobId) {
        return jobSummary(requireJob(caller, jobId));
    }

    // ------------------------------------------------------------ templates

    /**
     * JC-03: self-service templates available to the caller's branch - the
     * same branch/platform published-version scoping as the workshop list,
     * narrowed to the admin opt-in flag. Each entry carries its item count and
     * the detail payload (workshop template-detail item shape) so the app can
     * prefetch it for offline checklists. JC-04: the branch switch and the
     * per-technician override gate this list with 403 JOB_CREATE_DISABLED,
     * exactly like the create endpoint.
     */
    @Transactional(readOnly = true)
    public List<SelfServiceTemplateDto> availableSelfServiceTemplates(CurrentUser caller) {
        String workshopId = requireWorkshop(caller);
        jobCreation.assertTechnicianCreateAllowed(caller);
        String lang = languageContext.activeLanguage();
        return jobStore.availableSelfServiceTemplates(workshopId, caller.organisationId()).stream()
                .map(version -> new SelfServiceTemplateDto(
                        version.versionId(),
                        version.templateId(),
                        version.code(),
                        version.scope(),
                        contentTranslations.resolve("TEMPLATE", version.templateId(),
                                "name", lang, version.name()),
                        version.versionNo(),
                        jobStore.templateItemCount(version.versionId()),
                        jobStore.templateItems(version.versionId()).stream()
                                .map(item -> new TemplateItemDto(
                                        item.itemVersionId(),
                                        item.stableCode(),
                                        contentTranslations.resolve("ITEM",
                                                item.itemVersionId(), "label", lang,
                                                item.label()),
                                        item.categoryId(),
                                        contentTranslations.resolve("CATEGORY",
                                                item.categoryId(), "name", lang,
                                                item.categoryName()),
                                        item.safetyCritical(),
                                        item.measurementUnit(),
                                        item.sortOrder()))
                                .toList()))
                .toList();
    }

    /**
     * JC-02: technician self-created job over HTTP. Tenant context comes from
     * the authenticated caller only ({@link #requireWorkshop}); the shared
     * creation core forces the assignee to the caller, initialises the job and
     * assignment as ACCEPTED, requires consent and applies the per-user rate
     * limit (429 JOB_CREATE_RATE_LIMITED). Template gating is the published
     * gate of JC-01; the self-service opt-in check is JC-03; the branch
     * switch / per-technician override is JC-04 (403 JOB_CREATE_DISABLED,
     * enforced in the shared creation core before the rate limit).
     */
    @Transactional
    public JobSummaryDto createJob(CurrentUser caller, CreateJobRequest request,
                                   String idempotencyKey) {
        String workshopId = requireWorkshop(caller);
        String actorId = caller.userId().toString();
        String endpoint = "POST /api/v1/technician/jobs";
        Optional<JobSummaryDto> replay = replay(actorId, endpoint, idempotencyKey,
                JobSummaryDto.class);
        if (replay.isPresent()) {
            return replay.get();
        }
        com.truereport.jobs.PlatformJobStore.JobRow created =
                jobCreation.createTechnicianJob(caller, request);
        JobSummaryDto dto = jobSummary(store.findJob(workshopId, actorId, created.id())
                .orElseThrow()).withSource("TECHNICIAN");
        idempotency.store(actorId, endpoint, idempotencyKey, 201, dto);
        return dto;
    }

    @Transactional
    public ChecklistDto checklist(CurrentUser caller, String jobId) {
        JobRow job = requireJob(caller, jobId);
        if (store.checklist(job.id()).isEmpty()) {
            job = requireLockedJob(caller, jobId);
        }
        PinnedChecklist pinned = pin.require(job);
        List<ItemRow> items = pinned.items();
        Map<String, ItemConfig> configs = pinned.configs();
        Map<String, AssessmentRow> assessments = assessmentsByItem(job.id());
        TemplateRow template = store.template(job.templateVersionId()).orElse(null);
        String lang = languageContext.activeLanguage();
        List<CategoryDto> categories = localizeCategories(pinned, lang);
        ChecklistLocalization localization =
                checklistLocalization(pinned, lang);
        Map<String, StageAssignment> stageByItemCode =
                stageAssignments(pinned.stages(), lang);
        List<ChecklistItemDto> checklistItems = new ArrayList<>();
        for (ItemRow item : items) {
            checklistItems.add(checklistItem(item, assessments.get(item.itemCode()),
                    configs.get(item.itemCode()), lang, localization,
                    stageByItemCode.get(item.itemCode())));
        }
        int completed = (int) assessments.values().stream()
                .filter(value -> value.resultCode() != null)
                .count();
        return new ChecklistDto(
                jobSummary(job, items.size()),
                new PinnedDto(
                        job.templateVersionId(),
                        template == null ? null : template.versionNo(),
                        pinned.snapshotHash()),
                categories,
                checklistItems,
                new ProgressDto(completed, items.size()),
                (long) job.version(),
                store.reviewComments(job.id()).stream()
                        .map(row ->
                                new com.truereport.technician.api.TechnicianDtos.ReviewCommentDto(
                                        row.itemCode(),
                                        row.comment(),
                                        row.revision(),
                                        InstantTimes.formatUtc(row.createdAt())))
                        .toList(),
                checklistStages(pinned.stages()));
    }

    /** TPL4-01: stage fields for one item, resolved from the frozen pin. */
    private record StageAssignment(String code, String name, int order) {
    }

    private static List<ChecklistStageDto> checklistStages(List<StageRow> stages) {
        return stages.stream().map(stage -> new ChecklistStageDto(
                stage.code(), stage.nameEn(), stage.nameAr(), stage.sortOrder(),
                stage.itemCodes(), stage.prerequisiteStageCode())).toList();
    }

    private static Map<String, StageAssignment> stageAssignments(List<StageRow> stages,
                                                                 String lang) {
        Map<String, StageAssignment> byItemCode = new LinkedHashMap<>();
        for (StageRow stage : stages) {
            String name = stageName(stage.nameEn(), stage.nameAr(), lang);
            for (String itemCode : stage.itemCodes()) {
                byItemCode.putIfAbsent(itemCode,
                        new StageAssignment(stage.code(), name, stage.sortOrder()));
            }
        }
        return byItemCode;
    }

    private static String stageName(String nameEn, String nameAr, String lang) {
        if ("ar".equals(lang) && nameAr != null && !nameAr.isBlank()) {
            return nameAr;
        }
        return nameEn == null ? "" : nameEn;
    }

    /** TPL4-02: the pinned stage an item belongs to (null when there are no stages). */
    private static StageRow stageOf(List<StageRow> stages, String itemCode) {
        for (StageRow stage : stages) {
            if (stage.itemCodes().contains(itemCode)) {
                return stage;
            }
        }
        return null;
    }

    /**
     * TPL4-02: a stage is complete when every item assigned to it has a final
     * assessment - a skipped or unverifiable item is not done (T-01). An empty
     * stage is complete: there is nothing left to execute.
     */
    private static boolean stageComplete(StageRow stage, Map<String, AssessmentRow> assessments) {
        for (String itemCode : stage.itemCodes()) {
            AssessmentRow assessment = assessments.get(itemCode);
            if (assessment == null
                    || BLOCKING_NON_INSPECTION_RESULTS.contains(assessment.resultCode())) {
                return false;
            }
        }
        return true;
    }

    /**
     * TPL4-02 §G.10: true when the stage has a prerequisite stage that is not
     * complete. An unknown prerequisite code can never be completed, so it
     * blocks - it never silently passes.
     */
    private static boolean prerequisiteIncomplete(StageRow stage, List<StageRow> stages,
                                                  Map<String, AssessmentRow> assessments) {
        String prerequisite = stage == null ? null : stage.prerequisiteStageCode();
        if (prerequisite == null || prerequisite.isBlank()) {
            return false;
        }
        for (StageRow candidate : stages) {
            if (candidate.code().equals(prerequisite)) {
                return !stageComplete(candidate, assessments);
            }
        }
        return true;
    }

    /**
     * TPL4-02 §H: audit the moment a stage entry becomes a recorded block
     * (blocking non-inspection result with a stored reason). Re-saving the
     * same state does not duplicate the event.
     */
    private void recordStageBlock(CurrentUser caller, String jobId, PinnedChecklist pinned,
                                  AssessmentRow saved, String previousResultCode) {
        StageRow stage = stageOf(pinned.stages(), saved.itemCode());
        if (stage == null || isBlank(saved.reasonCode())
                || !BLOCKING_NON_INSPECTION_RESULTS.contains(saved.resultCode())
                || saved.resultCode().equals(previousResultCode)) {
            return;
        }
        audit.record(caller, "STAGE_BLOCKED_RECORDED", "JOB", jobId, null,
                Map.of("stageCode", stage.code(), "resultCode", saved.resultCode(),
                        "reasonCode", saved.reasonCode()), null, null);
    }

    /**
     * TPL4-02: shared state handling for the summary/review/complete loops.
     * Returns true when the item was in a non-inspection state (the caller
     * skips it exactly like T-01). A staged unable item with a recorded
     * reason is an authorised block - reported as a warning when the caller
     * has a warning list - while a missing reason stays an explicit blocker.
     */
    private boolean stageStateHandled(AssessmentRow assessment, List<StageRow> stages,
                                      List<BlockerDto> blockers, List<BlockerDto> warnings) {
        BlockerDto stateBlocker = nonInspectionBlocker(assessment);
        if (stateBlocker == null) {
            return false;
        }
        StageRow stage = stageOf(stages, assessment.itemCode());
        if (stage != null && "COULD_NOT_VERIFY".equals(assessment.resultCode())) {
            if (isBlank(assessment.reasonCode())) {
                blockers.add(new BlockerDto("STAGE_BLOCK_REASON_REQUIRED",
                        assessment.itemCode(),
                        "The blocked stage entry has no recorded reason"));
            } else if (warnings != null) {
                warnings.add(new BlockerDto("STAGE_BLOCKED_RECORDED", assessment.itemCode(),
                        "The stage entry is blocked with a recorded reason"));
            }
            return true;
        }
        blockers.add(stateBlocker);
        return true;
    }

    /**
     * TPL4-02 §G.10: a stage whose prerequisite is not complete can only be
     * finished as a recorded block (every one of its items unable, with a
     * stored reason). Anything else is refused at completion.
     */
    private static List<BlockerDto> stagePrerequisiteBlockers(
            List<StageRow> stages, Map<String, AssessmentRow> assessments) {
        List<BlockerDto> blockers = new ArrayList<>();
        for (StageRow stage : stages) {
            if (stage.itemCodes().isEmpty()
                    || !prerequisiteIncomplete(stage, stages, assessments)) {
                continue;
            }
            boolean recordedBlock = stage.itemCodes().stream().allMatch(code -> {
                AssessmentRow row = assessments.get(code);
                return row != null && "COULD_NOT_VERIFY".equals(row.resultCode())
                        && !isBlank(row.reasonCode());
            });
            if (!recordedBlock) {
                blockers.add(new BlockerDto("STAGE_PREREQUISITE_INCOMPLETE", null,
                        "Stage '" + stage.code() + "' requires stage '"
                                + stage.prerequisiteStageCode() + "' to be complete"));
            }
        }
        return blockers;
    }

    // ----------------------------------------------------------- assessments

    @Transactional(noRollbackFor = ApiException.class)
    public AssessmentDto saveAssessment(CurrentUser caller, String jobId, String itemCode,
                                        AssessmentRequest request, String idempotencyKey) {
        JobRow job = requireLockedJob(caller, jobId);
        requireEditable(job);
        PinnedChecklist pinned = pin.require(job);
        ItemConfig config = requirePinnedConfig(pinned, itemCode);
        ItemRow item = config.item();
        String endpoint = "PUT /api/v1/technician/jobs/" + jobId + "/items/" + itemCode;
        Optional<AssessmentDto> replay = replay(caller.userId().toString(), endpoint,
                idempotencyKey, AssessmentDto.class);
        if (replay.isPresent()) {
            return replay.get();
        }
        Validation validation = validate(job, item, config, request, pinned);

        AssessmentRow existing = store.assessment(jobId, itemCode).orElse(null);
        int expectedVersion = existing == null ? 0 : existing.version();
        Integer baseVersion = request.baseVersion();
        if (baseVersion != null && baseVersion != expectedVersion) {
            String serverJson = existing == null ? null : json(assessmentDto(job, existing, config, pinned));
            String clientJson = json(request);
            store.insertConflict(jobId, itemCode, request.clientRevision(),
                    existing == null ? 0L : existing.serverRevision(), serverJson, clientJson);
            throw conflict(itemCode, existing);
        }

        store.startJob(jobId);
        String assessmentId;
        if (existing == null) {
            try {
                assessmentId = store.insertAssessment(jobId, item.itemVersionId(), itemCode,
                        validation.resultCode(), request.severityCode(),
                        validation.suggestedResultCode(), validation.suggestedScore(),
                        validation.score(), trimToNull(request.notesEn()),
                        trimToNull(request.notesAr()), trimToNull(request.reasonCode()),
                        validation.scoreOverrideReason(), request.clientRevision(),
                        caller.userId().toString());
            } catch (DataIntegrityViolationException duplicate) {
                // FIX.1/A2-NEW-01: the uq_platform_assessment_item unique
                // constraint caught a create-vs-create race that the
                // application-level version check could not see (both writers
                // read existing==null). Surface it as a recorded sync
                // conflict instead of silently overwriting the winner.
                AssessmentRow winner = store.assessment(jobId, itemCode).orElse(null);
                try {
                    store.insertConflict(jobId, itemCode, request.clientRevision(),
                            winner == null ? 0L : winner.serverRevision(),
                            winner == null ? null : json(assessmentDto(job, winner, config, pinned)),
                            json(request));
                } catch (RuntimeException conflictRecordingFailed) {
                    // The 409 below is the contract; conflict-row recording is
                    // best-effort if the transaction can no longer write.
                }
                throw conflict(itemCode, winner);
            }
        } else {
            assessmentId = existing.id();
            store.updateAssessment(assessmentId, validation.resultCode(), request.severityCode(),
                    validation.suggestedResultCode(), validation.suggestedScore(),
                    validation.score(), trimToNull(request.notesEn()),
                    trimToNull(request.notesAr()), trimToNull(request.reasonCode()),
                    validation.scoreOverrideReason(), request.clientRevision(),
                    caller.userId().toString());
        }
        store.deleteIssueValues(assessmentId);
        int sort = 0;
        for (IssueValueDto value : safeList(request.issueValues())) {
            store.insertIssueValue(assessmentId, value.fieldCode(), value.valueIndex(),
                    value.optionValueCode(), value.numericValue(), value.unitCode(),
                    value.textValue(), sort++);
        }
        store.deleteMeasurements(assessmentId);
        for (MeasurementWithBand measurement : validation.measurements()) {
            store.insertMeasurement(assessmentId, measurement.fieldCode(), measurement.valueIndex(),
                    measurement.numericValue(), measurement.unitCode(), measurement.bandId(),
                    measurement.resultCode(), measurement.score());
        }
        store.resolveConflicts(jobId, itemCode);
        AssessmentRow saved = store.assessment(jobId, itemCode).orElseThrow();
        recordStageBlock(caller, jobId, pinned, saved,
                existing == null ? null : existing.resultCode());
        AssessmentDto dto = assessmentDto(job, saved, config, pinned);
        idempotency.store(caller.userId().toString(), endpoint, idempotencyKey, 200, dto);
        return dto;
    }

    @Transactional
    public SyncResult sync(CurrentUser caller, String jobId, SyncRequest request) {
        JobRow job = requireLockedJob(caller, jobId);
        requireEditable(job);
        PinnedChecklist pinned = pin.require(job);
        List<AssessmentDto> applied = new ArrayList<>();
        List<ConflictDto> conflicts = new ArrayList<>();
        if (request != null && request.mutations() != null) {
            for (SyncMutation mutation : request.mutations()) {
                if (mutation == null || isBlank(mutation.itemCode())) {
                    continue;
                }
                // M1-12: an op produced against another snapshot is never applied to
                // this job's config - it is recorded as a conflict and stays local.
                if (mutation.snapshotHash() != null
                        && !mutation.snapshotHash().equals(pinned.snapshotHash())) {
                    conflicts.add(recordSnapshotConflict(job, pinned, mutation));
                    continue;
                }
                AssessmentRequest assessment = new AssessmentRequest(mutation.baseVersion(),
                        mutation.clientRevision(), mutation.resultCode(), mutation.score(),
                        mutation.severityCode(), mutation.notesEn(), mutation.notesAr(),
                        mutation.reasonCode(), mutation.issueValues(), mutation.measurements(),
                        mutation.scoreOverrideReason());
                try {
                    applied.add(saveAssessment(caller, jobId, mutation.itemCode(), assessment,
                            mutation.idempotencyKey()));
                } catch (ApiException exception) {
                    if (exception.status() == HttpStatus.CONFLICT
                            && "SYNC_CONFLICT".equals(exception.code())) {
                        ConflictRow row = store.conflicts(jobId, true).stream()
                                .filter(value -> value.itemCode().equals(mutation.itemCode()))
                                .reduce((first, second) -> second)
                                .orElse(null);
                        conflicts.add(row == null
                                ? new ConflictDto(mutation.itemCode(), mutation.clientRevision(),
                                        null, null, json(assessment))
                                : new ConflictDto(row.itemCode(), row.clientRevision(),
                                        row.serverRevision(), row.serverPayloadJson(),
                                        row.clientPayloadJson()));
                    } else {
                        throw exception;
                    }
                }
            }
        }
        return new SyncResult(applied, conflicts, store.jobVersion(jobId));
    }

    /**
     * M1-12: records a sync op produced against a different pinned snapshot.
     * The op is never applied; the conflict row keeps both payloads so the
     * technician resolves it (a KEEP_LOCAL resolution re-validates against
     * the current pin before it is saved).
     */
    private ConflictDto recordSnapshotConflict(JobRow job, PinnedChecklist pinned,
                                               SyncMutation mutation) {
        AssessmentRow existing = store.assessment(job.id(), mutation.itemCode()).orElse(null);
        Map<String, Object> server = new LinkedHashMap<>();
        server.put("reason", "SNAPSHOT_PIN_MISMATCH");
        server.put("snapshotHash", pinned.snapshotHash());
        server.put("mutationSnapshotHash", mutation.snapshotHash());
        String serverJson = json(server);
        String clientJson = json(mutation);
        try {
            store.insertConflict(job.id(), mutation.itemCode(), mutation.clientRevision(),
                    existing == null ? 0L : existing.serverRevision(), serverJson, clientJson);
        } catch (RuntimeException conflictRecordingFailed) {
            // The in-band conflict is the contract; recording is best-effort.
        }
        return new ConflictDto(mutation.itemCode(), mutation.clientRevision(),
                existing == null ? null : existing.serverRevision(), serverJson, clientJson);
    }

    @Transactional(readOnly = true)
    public List<ConflictDetailDto> syncConflicts(CurrentUser caller, String jobId) {
        JobRow job = requireJob(caller, jobId);
        return store.conflicts(job.id(), true).stream().map(this::conflictDetail).toList();
    }

    @Transactional(readOnly = true)
    public ConflictDetailDto syncConflict(CurrentUser caller, String jobId, String itemCode) {
        JobRow job = requireJob(caller, jobId);
        return store.conflicts(job.id(), true).stream()
                .filter(row -> row.itemCode().equals(itemCode))
                .findFirst().map(this::conflictDetail)
                .orElseThrow(ApiException::notFound);
    }

    @Transactional(noRollbackFor = ApiException.class)
    public AssessmentDto resolveConflict(CurrentUser caller, String jobId, String itemCode,
                                         ResolveConflictRequest request) {
        JobRow job = requireLockedJob(caller, jobId);
        requireEditable(job);
        String resolution = request == null || request.resolution() == null
                ? "" : request.resolution().trim();
        if (!"KEEP_LOCAL".equals(resolution) && !"USE_SERVER".equals(resolution)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED",
                    "error.common.validationFailed",
                    "resolution must be KEEP_LOCAL or USE_SERVER");
        }
        PinnedChecklist pinned = pin.require(job);
        ItemConfig config = requirePinnedConfig(pinned, itemCode);
        if ("USE_SERVER".equals(resolution)) {
            store.resolveConflicts(jobId, itemCode);
            return store.assessment(jobId, itemCode)
                    .map(row -> assessmentDto(job, row, config, pinned))
                    .orElse(null);
        }

        ConflictRow open = store.conflicts(jobId, true).stream()
                .filter(row -> row.itemCode().equals(itemCode))
                .findFirst()
                .orElseThrow(ApiException::notFound);
        AssessmentRow existing = store.assessment(jobId, itemCode).orElse(null);
        long currentRev = existing == null ? 0L : existing.serverRevision();
        if (open.serverRevision() != null && open.serverRevision() != currentRev) {
            String serverJson = existing == null ? null : json(assessmentDto(job, existing, config, pinned));
            store.insertConflict(jobId, itemCode, open.clientRevision(), currentRev,
                    serverJson, open.clientPayloadJson());
            throw conflict(itemCode, existing);
        }
        AssessmentRequest local;
        try {
            local = objectMapper.readValue(open.clientPayloadJson(), AssessmentRequest.class);
        } catch (JsonProcessingException exception) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED",
                    "error.common.validationFailed", "Unable to parse local conflict payload");
        }
        int expectedVersion = existing == null ? 0 : existing.version();
        AssessmentRequest reapplied = new AssessmentRequest(
                expectedVersion,
                System.currentTimeMillis(),
                local.resultCode(),
                local.score(),
                local.severityCode(),
                local.notesEn(),
                local.notesAr(),
                local.reasonCode(),
                local.issueValues(),
                local.measurements(),
                local.scoreOverrideReason());
        return saveAssessment(caller, jobId, itemCode, reapplied, "resolve-keep-" + open.id());
    }

    private ConflictDetailDto conflictDetail(ConflictRow row) {
        return new ConflictDetailDto(row.itemCode(), row.clientRevision(),
                row.serverRevision(), row.state(),
                InstantTimes.formatUtc(row.createdAt()));
    }

    @Transactional
    public SummaryDto summary(CurrentUser caller, String jobId) {
        JobRow job = requireJob(caller, jobId);
        PinnedChecklist pinned = pin.require(job);
        List<ItemRow> items = pinned.items();
        Map<String, AssessmentRow> assessments = assessmentsByItem(job.id());
        List<BlockerDto> blockers = new ArrayList<>();
        List<BlockerDto> warnings = new ArrayList<>();
        int assessed = 0;
        for (ItemRow item : items) {
            AssessmentRow assessment = assessments.get(item.itemCode());
            if (assessment == null) {
                blockers.add(new BlockerDto("ITEM_NOT_ASSESSED", item.itemCode(),
                        "The item has not been assessed"));
                continue;
            }
            if (stageStateHandled(assessment, pinned.stages(), blockers, warnings)) {
                continue;
            }
            assessed++;
            if (!"NOT_APPLICABLE".equals(assessment.resultCode())) {
                blockers.addAll(evidenceBlockers(job, item,
                        pinned.configs().get(item.itemCode()), assessment));
            }
        }
        blockers.addAll(stagePrerequisiteBlockers(pinned.stages(), assessments));
        if (!job.signaturePresent()) {
            blockers.add(new BlockerDto("SIGNATURE_MISSING", null,
                    "Technician signature is missing"));
        }
        List<ConflictRow> conflictRows = store.conflicts(job.id(), true);
        for (ConflictRow conflict : conflictRows) {
            blockers.add(new BlockerDto("SYNC_CONFLICT", conflict.itemCode(),
                    "The item has an unresolved sync conflict"));
        }
        ScoreResult score = computeScore(items, assessments, pinned);
        if (score.capApplied()) {
            warnings.add(new BlockerDto("SAFETY_CAP_APPLIED", null,
                    String.valueOf(score.capReason())));
        }
        return new SummaryDto(job.id(), job.status(), assessed, items.size(), score.score(),
                score.grade(), score.capApplied(), score.capReason(), blockers, warnings,
                conflictRows.stream().map(this::conflictDto).toList(),
                vehiclePhotos.findReady(job.id()).isPresent());
    }

    @Transactional
    public ReviewDto review(CurrentUser caller, String jobId) {
        JobRow job = requireJob(caller, jobId);
        PinnedChecklist pinned = pin.require(job);
        List<ItemRow> items = pinned.items();
        Map<String, AssessmentRow> assessments = assessmentsByItem(job.id());
        List<AssessmentDto> findings = new ArrayList<>();
        List<BlockerDto> blockers = new ArrayList<>();
        for (ItemRow item : items) {
            AssessmentRow assessment = assessments.get(item.itemCode());
            if (assessment == null) {
                blockers.add(new BlockerDto("ITEM_NOT_ASSESSED", item.itemCode(),
                        "The item has not been assessed"));
                continue;
            }
            ItemConfig config = pinned.configs().get(item.itemCode());
            findings.add(assessmentDto(job, assessment, config, pinned));
            if (stageStateHandled(assessment, pinned.stages(), blockers, null)) {
                continue;
            }
            if (!"NOT_APPLICABLE".equals(assessment.resultCode())) {
                blockers.addAll(evidenceBlockers(job, item, config, assessment));
            }
        }
        if (!job.signaturePresent()) {
            blockers.add(new BlockerDto("SIGNATURE_MISSING", null,
                    "Technician signature is missing"));
        }
        blockers.addAll(stagePrerequisiteBlockers(pinned.stages(), assessments));
        List<ConflictRow> conflictRows = store.conflicts(job.id(), true);
        for (ConflictRow conflict : conflictRows) {
            blockers.add(new BlockerDto("SYNC_CONFLICT", conflict.itemCode(),
                    "The item has an unresolved sync conflict"));
        }
        return new ReviewDto(job.id(), job.status(), blockers, List.of(), findings,
                conflictRows.stream().map(this::conflictDto).toList());
    }

    /**
     * T-08: explicit Start. The former client gate becomes a server transition:
     * IN_PROGRESS + started_at are set once, idempotently, after the assignment
     * is accepted. The first saved assessment keeps calling the same store step.
     */
    @Transactional
    public JobSummaryDto startJob(CurrentUser caller, String jobId) {
        JobRow job = requireLockedJob(caller, jobId);
        if (job.startedAt() != null) {
            return jobSummary(job);
        }
        if (!EDITABLE_STATUSES.contains(job.status())) {
            throw notEditable();
        }
        if (!"ACCEPTED".equals(job.assignmentStatus())) {
            throw ApiException.conflict("ASSIGNMENT_NOT_ACCEPTED",
                    "Accept the assignment before starting the inspection");
        }
        store.startJob(jobId);
        store.insertHistory(jobId, job.status(), "IN_PROGRESS", caller.userId().toString(), null);
        audit.record(caller, "JOB_STARTED", "JOB", jobId, null,
                Map.of("status", "IN_PROGRESS"), null, null);
        return jobSummary(requireLockedJob(caller, jobId));
    }

    @Transactional
    public JobSummaryDto decideAssignment(
            CurrentUser caller,
            String jobId,
            com.truereport.technician.api.TechnicianDtos.AssignmentDecisionRequest request,
            boolean accept) {
        JobRow job = requireLockedJob(caller, jobId);
        if (!EDITABLE_STATUSES.contains(job.status())) throw notEditable();
        if (accept && "ACCEPTED".equals(job.assignmentStatus())) return jobSummary(job);
        if (!"INVITED".equals(job.assignmentStatus())) {
            throw ApiException.conflict(
                    "ASSIGNMENT_NOT_INVITED",
                    "Only an assignment invitation can be accepted or declined");
        }
        if (request == null || request.version() == null || request.version() != job.version()) {
            throw ApiException.versionConflict("Refresh the assignment before responding");
        }
        String reason = request.reason() == null ? "" : request.reason().trim();
        if (!accept && (reason.isBlank() || reason.length() > 255)) {
            throw ApiException.unprocessable(
                    "DECLINE_REASON_REQUIRED",
                    "A decline reason of at most 255 characters is required");
        }
        if (accept) store.acceptAssignment(jobId);
        else store.declineAssignment(jobId, reason);
        String action = accept ? "ASSIGNMENT_ACCEPTED" : "ASSIGNMENT_DECLINED";
        store.insertHistory(
                jobId,
                job.status(),
                accept
                        ? job.status()
                        : job.startedAt() != null
                                ? "IN_PROGRESS"
                                : job.scheduledAt() == null ? "DRAFT" : "SCHEDULED",
                caller.userId().toString(),
                reason);
        audit.record(
                caller,
                action,
                "JOB",
                jobId,
                Map.of("assignmentStatus", job.assignmentStatus()),
                Map.of("assignmentStatus", accept ? "ACCEPTED" : "DECLINED"),
                reason,
                null);
        store.insertNotification(
                job.workshopId(),
                job.createdBy(),
                action,
                json(Map.of("jobId", jobId, "reference", job.reference(), "reason", reason)));
        // M5-07: the admin inbox row also pushes to their devices (after commit).
        push.sendToUser(job.createdBy(), job.workshopId(), action,
                Map.of("jobId", jobId, "reference", job.reference(), "reason", reason));
        // A declined job is no longer readable by this technician; return only the already
        // authorized summary.
        return accept ? jobSummary(requireLockedJob(caller, jobId)) : jobSummary(job);
    }

    // ------------------------------------------------------------- signature

    @Transactional
    public SignatureDto signature(CurrentUser caller, String jobId, SignatureRequest request) {
        return signature(caller, jobId, request, null);
    }

    @Transactional
    public SignatureDto signature(
            CurrentUser caller, String jobId, SignatureRequest request, String idempotencyKey) {
        JobRow job = requireLockedJob(caller, jobId);
        String endpoint = "POST /api/v1/technician/jobs/" + jobId + "/signature";
        var replay =
                replay(caller.userId().toString(), endpoint, idempotencyKey, SignatureDto.class);
        if (replay.isPresent()) return replay.get();
        requireEditable(job);
        List<FieldIssue> issues = new ArrayList<>();
        for (SignatureRules.Violation violation : SignatureRules.checkRequest(
                request == null ? null : request.signerName(),
                request == null ? null : request.deviceId(),
                request == null ? null : request.mime(),
                request == null ? null : request.signatureBase64())) {
            issues.add(issue(violation.field(), violation.code(),
                    "error.technician.signatureInvalid"));
        }
        if (!issues.isEmpty()) {
            throw ApiException.validation("SIGNATURE_INVALID", "Signature is invalid", issues);
        }
        byte[] bytes = switch (SignatureRules.decode(request.signatureBase64())) {
            case SignatureRules.Decoded.Ok ok -> ok.bytes();
            case SignatureRules.Decoded.Rejected rejected -> throw ApiException.validation(
                    "SIGNATURE_INVALID", "Signature is invalid",
                    List.of(issue("signatureBase64", rejected.code(),
                            "error.technician.signatureInvalid")));
        };
        try {
            if (ImageIO.read(new ByteArrayInputStream(bytes)) == null) {
                throw ApiException.validation("SIGNATURE_INVALID", "Signature is invalid",
                        List.of(issue("signatureBase64", "IMAGE_INVALID",
                                "error.technician.signatureInvalid")));
            }
        } catch (IOException exception) {
            throw ApiException.validation("SIGNATURE_INVALID", "Signature is invalid",
                    List.of(issue("signatureBase64", "IMAGE_INVALID",
                            "error.technician.signatureInvalid")));
        }
        String method = isBlank(request.method()) ? "DRAWN"
                : request.method().trim().toUpperCase(Locale.ROOT);
        if (!SIGNATURE_METHODS.contains(method)) {
            throw ApiException.validation("SIGNATURE_INVALID", "Signature is invalid",
                    List.of(issue("method", "METHOD_INVALID",
                            "error.technician.signatureInvalid")));
        }
        String hash = sha256(bytes);
        String storageKey = "platform-signatures/" + jobId + "/" + hash + ".png";
        storage.put(storageKey, bytes, "image/png");
        LocalDateTime signedAt = LocalDateTime.now(ZoneOffset.UTC);
        store.upsertSignature(jobId, caller.userId().toString(), request.signerName().trim(),
                signedAt, request.deviceId().trim(), method, storageKey, hash);
        store.updateSignaturePresent(jobId);
        audit.record(caller, "JOB_SIGNED", "JOB", jobId, null,
                Map.of("signatureHash", hash, "method", method), null, null);
        var dto =
                new SignatureDto(
                        jobId,
                        request.signerName().trim(),
                        InstantTimes.formatUtc(signedAt),
                        request.deviceId().trim(),
                        method,
                        hash);
        idempotency.store(caller.userId().toString(), endpoint, idempotencyKey, 200, dto);
        return dto;
    }

    // -------------------------------------------------------------- complete

    @Transactional
    public CompleteDto complete(CurrentUser caller, String jobId, CompleteRequest request,
                                String idempotencyKey) {
        JobRow job = requireLockedJob(caller, jobId);
        String endpoint = "POST /api/v1/technician/jobs/" + jobId + "/complete";
        Optional<CompleteDto> replay = replay(caller.userId().toString(), endpoint,
                idempotencyKey, CompleteDto.class);
        if (replay.isPresent()) {
            return replay.get();
        }
        if (!EDITABLE_STATUSES.contains(job.status())
                || !"ACCEPTED".equals(job.assignmentStatus())) {
            throw notEditable();
        }
        PinnedChecklist pinned = pin.require(job);
        List<ItemRow> items = pinned.items();
        Map<String, AssessmentRow> assessments = assessmentsByItem(job.id());
        List<BlockerDto> blockers = new ArrayList<>();
        for (ItemRow item : items) {
            AssessmentRow assessment = assessments.get(item.itemCode());
            if (assessment == null) {
                blockers.add(new BlockerDto("ITEM_NOT_ASSESSED", item.itemCode(),
                        "The item has not been assessed"));
                continue;
            }
            if (stageStateHandled(assessment, pinned.stages(), blockers, null)) {
                continue;
            }
            if (!"NOT_APPLICABLE".equals(assessment.resultCode())) {
                blockers.addAll(evidenceBlockers(job, item,
                        pinned.configs().get(item.itemCode()), assessment));
            }
        }
        blockers.addAll(stagePrerequisiteBlockers(pinned.stages(), assessments));
        if (!job.signaturePresent()) {
            blockers.add(new BlockerDto("SIGNATURE_MISSING", null,
                    "Technician signature is missing"));
        }
        for (ConflictRow conflict : store.conflicts(job.id(), true)) {
            blockers.add(new BlockerDto("SYNC_CONFLICT", conflict.itemCode(),
                    "The item has an unresolved sync conflict"));
        }
        ScoreResult score = computeScore(items, assessments, pinned);
        if (score.score() == null || score.grade() == null) {
            blockers.add(new BlockerDto("SCORE_NOT_COMPUTABLE", null,
                    "The inspection score is not computable"));
        }
        if (!blockers.isEmpty()) {
            List<FieldIssue> issues = blockers.stream()
                    .map(value -> new FieldIssue(
                            value.itemCode() == null ? value.code() : value.itemCode(),
                            value.code(), "error.technician.completionBlocked",
                            value.messageEn(), null))
                    .toList();
            throw ApiException.validation("COMPLETION_BLOCKED", "Completion is blocked", issues);
        }

        LocalDateTime completedAt = LocalDateTime.now(ZoneOffset.UTC);
        store.deleteResults(jobId);
        for (ItemRow item : items) {
            AssessmentRow assessment = assessments.get(item.itemCode());
            int photos = store.evidenceCount(jobId, item.itemCode(), "PHOTO");
            int videos = store.evidenceCount(jobId, item.itemCode(), "VIDEO");
            int documents = store.evidenceCount(jobId, item.itemCode(), "DOCUMENT");
            store.insertResult(jobId, item.itemVersionId(), item.itemCode(), assessment.id(),
                    assessment.resultCode(), assessment.score(), assessment.suggestedScore(),
                    photos, videos, documents, job.signaturePresent(),
                    json(issueValues(assessment.id())));
            audit.record(caller, "JOB_RESULT_PROJECTED", "JOB", jobId, null,
                    Map.of("itemCode", item.itemCode(), "resultCode", assessment.resultCode()),
                    null, null);
        }
        Long clientRevision = request == null ? job.lastClientRevision() : request.clientRevision();
        Map<String, Object> submission = new LinkedHashMap<>();
        submission.put("schemaVersion", 1);
        submission.put("templateVersionId", job.templateVersionId());
        submission.put("checklist", pinned);
        submission.put(
                "findings",
                assessments.values().stream()
                        .map(row -> assessmentDto(job, row, pinned.configs().get(row.itemCode()), pinned))
                        .toList());
        submission.put(
                "evidence",
                items.stream()
                        .flatMap(item -> store.evidence(jobId, item.itemCode()).stream())
                        .filter(row -> "VERIFIED".equals(row.status()))
                        .toList());
        submission.put("signature", store.signature(jobId).orElse(null));
        submission.put("score", score);
        // M1-12: the submission records the pinned scoring inputs, never the live rows.
        Map<String, BigDecimal> weights = new LinkedHashMap<>();
        if (pinned.scoring() != null && pinned.scoring().categoryWeights() != null) {
            weights.putAll(pinned.scoring().categoryWeights());
        } else {
            for (ItemRow item : items) {
                weights.computeIfAbsent(item.categoryId(), store::categoryWeight);
            }
        }
        submission.put("categoryWeights", weights);
        ScoringRuleRow scoringRule = scoringRule(pinned);
        submission.put("scoringRule", scoringRule);
        submission.put(
                "gradeBoundaries",
                pinned.scoring() != null && pinned.scoring().gradeBoundaries() != null
                        ? pinned.scoring().gradeBoundaries()
                        : scoringRule == null ? List.of()
                                : store.gradeBoundaries(scoringRule.id()));
        String submissionJson = json(submission);
        store.insertSubmission(
                jobId, submissionJson, sha256(submissionJson), caller.userId().toString());
        store.completeJob(jobId, score.score(), score.grade(), score.capApplied(),
                score.capReason(), clientRevision);
        store.insertHistory(jobId, job.status(), "PENDING_REVIEW", caller.userId().toString(),
                "Inspection completed");
        audit.record(caller, "JOB_COMPLETED", "JOB", jobId,
                Map.of("status", job.status()),
                Map.of("status", "PENDING_REVIEW", "score", score.score(),
                        "grade", score.grade()), null, null);
        store.insertNotification(job.workshopId(), job.createdBy(), "JOB_COMPLETED",
                json(Map.of("jobId", jobId, "reference", job.reference())));
        // M5-07: the admin inbox row also pushes to their devices (after commit).
        push.sendToUser(job.createdBy(), job.workshopId(), "JOB_COMPLETED",
                Map.of("jobId", jobId, "reference", job.reference()));
        // M5-04 outbox writer: the completion, its score and the webhook
        // event commit in one transaction.
        UUID completedOrg = workshops.findById(UUID.fromString(job.workshopId()))
                .map(com.truereport.tenancy.Workshop::getOrganisationId).orElse(null);
        if (completedOrg != null) {
            outbox.publish("JOB", jobId, com.truereport.webhook.WebhookEventType.JOB_COMPLETED,
                    completedOrg,
                    Map.of("jobId", jobId, "reference", job.reference(),
                            "status", "PENDING_REVIEW",
                            "score", String.valueOf(score.score()),
                            "grade", String.valueOf(score.grade())));
        }
        CompleteDto dto = new CompleteDto(jobId, "PENDING_REVIEW", str(completedAt),
                score.score(), score.grade(), score.capApplied(), List.of());
        idempotency.store(caller.userId().toString(), endpoint, idempotencyKey, 200, dto);
        return dto;
    }

    // -------------------------------------------------------------- evidence

    @Transactional
    public EvidenceDto initEvidence(CurrentUser caller, String jobId, String itemCode,
                                    EvidenceInitRequest request) {
        JobRow job = requireJob(caller, jobId);
        requireEditable(job);
        PinnedChecklist pinned = pin.require(job);
        if (request != null && !isBlank(request.snapshotHash())
                && !request.snapshotHash().equals(pinned.snapshotHash())) {
            throw new ApiException(HttpStatus.CONFLICT, JobSnapshotPinService.CONFLICT_CODE,
                    "error.technician.syncConflict",
                    "The evidence was captured against a different checklist snapshot");
        }
        ItemConfig config = requirePinnedConfig(pinned, itemCode);
        ItemRow item = config.item();
        String type = request == null || isBlank(request.type()) ? ""
                : request.type().trim().toUpperCase(Locale.ROOT);
        List<FieldIssue> issues = new ArrayList<>();
        if (!Set.of("PHOTO", "VIDEO", "DOCUMENT").contains(type)) {
            issues.add(issue("type", "EVIDENCE_TYPE_INVALID", "error.technician.evidenceInvalid"));
        }
        String mime = request == null || isBlank(request.mime()) ? ""
                : request.mime().trim().toLowerCase(Locale.ROOT);
        Set<String> allowedMimes = switch (type) {
            case "PHOTO" -> PHOTO_MIMES;
            case "VIDEO" -> VIDEO_MIMES;
            case "DOCUMENT" -> DOCUMENT_MIMES;
            default -> Set.of();
        };
        if (!allowedMimes.contains(mime)) {
            issues.add(issue("mime", "MIME_NOT_ALLOWED", "error.technician.evidenceInvalid"));
        }
        long bytes = request == null || request.bytes() == null ? -1 : request.bytes();
        long maxBytes = switch (type) {
            case "VIDEO" -> MAX_VIDEO_BYTES;
            case "DOCUMENT" -> MAX_DOCUMENT_BYTES;
            default -> MAX_PHOTO_BYTES;
        };
        if (bytes <= 0 || bytes > maxBytes) {
            issues.add(issue("bytes", "BYTES_INVALID", "error.technician.evidenceInvalid"));
        }
        String sha = request == null || isBlank(request.sha256()) ? ""
                : request.sha256().trim().toLowerCase(Locale.ROOT);
        if (!sha.matches("[0-9a-f]{64}")) {
            issues.add(issue("sha256", "SHA_INVALID", "error.technician.evidenceInvalid"));
        }
        String source = request == null || isBlank(request.captureSource()) ? ""
                : request.captureSource().trim().toUpperCase(Locale.ROOT);
        String sourceError = captureSourceError(type, source, allowFileSource);
        if ("CAMERA_REQUIRED".equals(sourceError)) {
            issues.add(issue("captureSource", "CAMERA_REQUIRED",
                    "error.technician.cameraRequired"));
        } else if (sourceError != null) {
            issues.add(issue("captureSource", "SOURCE_INVALID",
                    "error.technician.evidenceInvalid"));
        }
        LocalDateTime capturedAt = parseDateTime(request == null ? null : request.capturedAt());
        if (capturedAt == null) {
            issues.add(issue("capturedAt", "CAPTURED_AT_REQUIRED",
                    "error.technician.evidenceInvalid"));
        } else if (job.createdAt() != null
                && (capturedAt.isBefore(job.createdAt().minusHours(24))
                || capturedAt.isAfter(WallClockTimes.dubaiNow().plusMinutes(10)))) {
            issues.add(issue("capturedAt", "CAPTURED_AT_OUT_OF_WINDOW",
                    "error.technician.capturedAtWindow"));
        }
        if ("PHOTO".equals(type)) {
            Integer width = request.width();
            Integer height = request.height();
            if (width == null || height == null || width < 640 || height < 480) {
                issues.add(issue("width", "RESOLUTION_TOO_LOW",
                        "error.technician.evidenceInvalid"));
            }
        }
        if ("VIDEO".equals(type)) {
            Long duration = request.durationMs();
            // Allow 1s muxer-rounding tolerance for 10s camera clips.
            if (duration == null || duration < 5_000 || duration > 11_000) {
                issues.add(issue("durationMs", "DURATION_INVALID",
                        "error.technician.videoDuration"));
            }
        }
        if (!issues.isEmpty()) {
            throw ApiException.validation("EVIDENCE_INVALID", "Evidence is invalid", issues);
        }
        EvidenceRow sameItemExisting = store.evidence(jobId, itemCode).stream()
                .filter(row -> sha.equals(row.sha256()))
                .findFirst()
                .orElse(null);
        if (sameItemExisting != null) {
            if ("PENDING".equals(sameItemExisting.status())
                    || "UPLOADED".equals(sameItemExisting.status())) {
                return evidenceDto(sameItemExisting);
            }
            throw new ApiException(HttpStatus.CONFLICT, "DUPLICATE_EVIDENCE",
                    "error.technician.evidenceDuplicate",
                    "The evidence file was already uploaded");
        }
        if (store.duplicateSha(jobId, sha)) {
            throw new ApiException(HttpStatus.CONFLICT, "DUPLICATE_EVIDENCE",
                    "error.technician.evidenceDuplicate",
                    "The evidence file was already uploaded");
        }
        String id = UuidV7.generate().toString();
        String storageKey = "platform-evidence/" + jobId + "/" + id;
        String assessmentId = store.assessment(jobId, itemCode)
                .map(AssessmentRow::id).orElse(null);
        store.insertEvidence(id, jobId, item.itemVersionId(), itemCode, assessmentId, type,
                storageKey, mime, bytes, sha, capturedAt, source,
                trimToNull(request.deviceId()), request.width(), request.height(),
                request.durationMs(), trimToNull(request.captionEn()),
                trimToNull(request.captionAr()), caller.userId().toString());
        EvidenceRow row = store.evidence(jobId, itemCode, id).orElseThrow();
        return evidenceDto(row);
    }

    @Transactional
    public EvidenceDto uploadEvidence(CurrentUser caller, String jobId, String itemCode,
                                      String evidenceId, byte[] content) {
        JobRow job = requireJob(caller, jobId);
        requireEditable(job);
        EvidenceRow evidence = store.evidence(jobId, itemCode, evidenceId)
                .orElseThrow(() -> evidenceNotFound());
        if (!"PENDING".equals(evidence.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "EVIDENCE_NOT_UPLOADABLE",
                    "error.technician.evidenceInvalid",
                    "Evidence is not awaiting an upload");
        }
        byte[] bytes = content == null ? new byte[0] : content;
        if (bytes.length != evidence.bytes()) {
            throw ApiException.validation("EVIDENCE_SIZE_MISMATCH", "Evidence size mismatch",
                    List.of(issue("content", "SIZE_MISMATCH",
                            "error.technician.evidenceInvalid")));
        }
        if (!sha256(bytes).equals(evidence.sha256())) {
            throw ApiException.validation("EVIDENCE_HASH_MISMATCH", "Evidence hash mismatch",
                    List.of(issue("content", "HASH_MISMATCH",
                            "error.technician.evidenceInvalid")));
        }
        EvidenceContentInspector.Kind kind = switch (evidence.type()) {
            case "VIDEO" -> EvidenceContentInspector.Kind.VIDEO;
            case "DOCUMENT" -> EvidenceContentInspector.Kind.DOCUMENT;
            default -> EvidenceContentInspector.Kind.PHOTO;
        };
        List<String> contentProblems =
                EvidenceContentInspector.inspect(kind, evidence.mime(), bytes);
        if (!contentProblems.isEmpty()) {
            throw ApiException.validation("EVIDENCE_CONTENT_REJECTED",
                    "Evidence content does not match its declared type",
                    contentProblems.stream()
                            .map(problem -> issue("content", "CONTENT_NOT_ALLOWED",
                                    "error.technician.evidenceInvalid"))
                            .toList());
        }
        storage.put(evidence.storageKey(), bytes, evidence.mime());
        store.markEvidenceUploaded(evidenceId);
        recordStorageMeter(job.workshopId(), bytes.length);
        return evidenceDto(store.evidence(jobId, itemCode, evidenceId).orElseThrow());
    }

    @Transactional
    public EvidenceDto completeEvidence(CurrentUser caller, String jobId, String itemCode,
                                        String evidenceId, EvidenceCompleteRequest request) {
        requireEditable(requireJob(caller, jobId));
        EvidenceRow evidence = store.evidence(jobId, itemCode, evidenceId)
                .orElseThrow(() -> evidenceNotFound());
        if (!Set.of("UPLOADED", "VERIFIED").contains(evidence.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "EVIDENCE_NOT_COMPLETABLE",
                    "error.technician.evidenceInvalid",
                    "Evidence must be uploaded before it can be completed");
        }
        String captionEn = request == null || isBlank(request.captionEn())
                ? evidence.captionEn() : request.captionEn().trim();
        String captionAr = request == null || isBlank(request.captionAr())
                ? evidence.captionAr() : request.captionAr().trim();
        String posterKey = evidence.posterKey();
        if (request != null && !isBlank(request.posterBase64())) {
            byte[] poster;
            try {
                poster = Base64.getDecoder().decode(request.posterBase64());
            } catch (IllegalArgumentException exception) {
                throw ApiException.validation("EVIDENCE_INVALID", "Evidence is invalid",
                        List.of(issue("posterBase64", "BASE64_INVALID",
                                "error.technician.evidenceInvalid")));
            }
            // Sibling of the evidence file, not a child: the evidence object
            // itself lives at platform-evidence/{job}/{evidence}, so nesting
            // the poster beneath it collides with that file on local storage.
            posterKey = "platform-evidence/" + jobId + "/" + evidenceId + "-poster.png";
            storage.put(posterKey, poster, "image/png");
            store.insertDerivative(evidenceId, "POSTER", posterKey, "image/png",
                    poster.length, sha256(poster));
        }
        store.completeEvidence(evidenceId, captionEn, captionAr, posterKey);
        return evidenceDto(store.evidence(jobId, itemCode, evidenceId).orElseThrow());
    }

    @Transactional(readOnly = true)
    public List<EvidenceDto> listEvidence(CurrentUser caller, String jobId, String itemCode) {
        requireJob(caller, jobId);
        return store.evidence(jobId, itemCode).stream().map(this::evidenceDto).toList();
    }

    @Transactional(readOnly = true)
    public EvidenceContent evidenceContent(CurrentUser caller, String jobId, String itemCode,
                                           String evidenceId) {
        requireJob(caller, jobId);
        EvidenceRow evidence = store.evidence(jobId, itemCode, evidenceId)
                .orElseThrow(() -> evidenceNotFound());
        if (evidence.storageKey() == null
                || !Set.of("UPLOADED", "VERIFIED").contains(evidence.status())) {
            throw evidenceNotFound();
        }
        return new EvidenceContent(storage.get(evidence.storageKey()), evidence.mime());
    }

    @Transactional
    public void deleteEvidence(CurrentUser caller, String jobId, String itemCode,
                               String evidenceId) {
        requireEditable(requireJob(caller, jobId));
        EvidenceRow evidence = store.evidence(jobId, itemCode, evidenceId)
                .orElseThrow(() -> evidenceNotFound());
        store.softDeleteEvidence(evidence.id(), caller.userId().toString());
        audit.record(caller, "JOB_EVIDENCE_DELETED", "JOB", jobId,
                Map.of("evidenceId", evidenceId, "type", evidence.type()), null, null, null);
    }

    // ------------------------------------------------------------- internals

    public record EvidenceContent(byte[] bytes, String mime) {
    }

    private record MeasurementWithBand(String fieldCode, String valueIndex,
                                       BigDecimal numericValue, String unitCode, String bandId,
                                       String resultCode, Integer score) {
    }

    private record Validation(String resultCode, String suggestedResultCode, Integer suggestedScore,
                              Integer score, String scoreOverrideReason,
                              List<MeasurementWithBand> measurements) {
    }

    private record ScoreResult(Integer score, String grade, boolean capApplied, String capReason) {
    }

    private record Requirements(int photos, int videos, int notes, String requiredType) {
    }

    private String requireWorkshop(CurrentUser caller) {
        if (caller == null || !caller.isTechnician() || caller.workshopId() == null) {
            throw ApiException.forbidden();
        }
        return caller.workshopId().toString();
    }

    private JobRow requireJob(CurrentUser caller, String jobId) {
        String workshopId = requireWorkshop(caller);
        return store.findJob(workshopId, caller.userId().toString(), jobId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "JOB_NOT_FOUND",
                        "error.job.notFound", "Job not found"));
    }

    private JobRow requireLockedJob(CurrentUser caller, String jobId) {
        String workshopId = requireWorkshop(caller);
        return store.lockJob(workshopId, caller.userId().toString(), jobId)
                .orElseThrow(() ->
                        new ApiException(
                                HttpStatus.NOT_FOUND,
                                "JOB_NOT_FOUND",
                                "error.job.notFound",
                                "Job not found"));
    }

    private ItemConfig requirePinnedConfig(PinnedChecklist pinned, String itemCode) {
        ItemConfig config = pinned.configs().get(itemCode);
        if (config == null) {
            throw new ApiException(HttpStatus.NOT_FOUND, "ITEM_NOT_FOUND",
                    "error.technician.itemNotFound", "Item not found");
        }
        return config;
    }

    private void requireEditable(JobRow job) {
        if (!EDITABLE_STATUSES.contains(job.status())
                || !"ACCEPTED".equals(job.assignmentStatus())) {
            throw notEditable();
        }
    }

    private static String safe(String value) {
        return value == null ? "" : value;
    }

    private static ApiException notEditable() {
        return new ApiException(HttpStatus.CONFLICT, "JOB_NOT_EDITABLE",
                "error.job.statusInvalid",
                "The job cannot be changed in its current state");
    }

    private static ApiException evidenceNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "EVIDENCE_NOT_FOUND",
                "error.technician.evidenceNotFound", "Evidence not found");
    }

    private Map<String, AssessmentRow> assessmentsByItem(String jobId) {
        Map<String, AssessmentRow> result = new LinkedHashMap<>();
        for (AssessmentRow row : store.assessments(jobId)) {
            result.put(row.itemCode(), row);
        }
        return result;
    }

    private record ChecklistLocalization(boolean active, Map<String, String> itemLabels,
                                         Map<String, String> itemInstructions,
                                         Map<String, String> itemStandardSpecs,
                                         Map<String, String> optionLabels) {
        String label(String versionId, String fallback) {
            return active ? itemLabels.getOrDefault(versionId, fallback) : null;
        }

        String instruction(String versionId, String fallback) {
            return active ? itemInstructions.getOrDefault(versionId, fallback) : null;
        }

        String standardSpec(String versionId, String fallback) {
            return active ? itemStandardSpecs.getOrDefault(versionId, fallback) : null;
        }

        String optionLabel(String optionId, String fallback) {
            return active ? optionLabels.getOrDefault(optionId, fallback) : null;
        }
    }

    private static final ChecklistLocalization NO_LOCALIZATION =
            new ChecklistLocalization(false, Map.of(), Map.of(), Map.of(), Map.of());

    private List<CategoryDto> localizeCategories(PinnedChecklist pinned, String lang) {
        List<CategoryDto> categories = pinned.categories();
        if (lang.equals(contentTranslations.defaultLanguage())) {
            return categories;
        }
        Map<String, String> categoryIdsByCode = new LinkedHashMap<>();
        for (ItemRow item : pinned.items()) {
            categoryIdsByCode.putIfAbsent(item.categoryCode(), item.categoryId());
        }
        if (!pinned.hasTranslations()) {
            // Pre-M1-12 pin (no frozen translation set): documented live fallback.
            return liveLocalizeCategories(categories, categoryIdsByCode, lang);
        }
        return categories.stream().map(category -> {
            String categoryId = categoryIdsByCode.get(category.code());
            String name = categoryId == null ? null
                    : pinned.translation(lang, "CATEGORY", categoryId, "name");
            if (name == null || name.isBlank()) {
                return category;
            }
            return new CategoryDto(category.code(), name,
                    "ar".equals(lang) ? name : category.nameAr(),
                    category.iconCode(), category.sortOrder());
        }).toList();
    }

    private List<CategoryDto> liveLocalizeCategories(List<CategoryDto> categories,
                                                     Map<String, String> categoryIdsByCode,
                                                     String lang) {
        Map<String, Map<String, String>> catEnglish = new LinkedHashMap<>();
        for (CategoryDto category : categories) {
            String categoryId = categoryIdsByCode.get(category.code());
            if (categoryId != null) {
                catEnglish.put(categoryId, Map.of("name", safe(category.nameEn())));
            }
        }
        if (catEnglish.isEmpty()) {
            return categories;
        }
        Map<String, Map<String, String>> localized =
                contentTranslations.resolveMany("CATEGORY", catEnglish, lang);
        return categories.stream().map(category -> {
            String categoryId = categoryIdsByCode.get(category.code());
            String name = categoryId == null ? null
                    : localized.getOrDefault(categoryId, Map.of()).get("name");
            if (name == null || name.isBlank()) {
                return category;
            }
            return new CategoryDto(category.code(), name,
                    "ar".equals(lang) ? name : category.nameAr(),
                    category.iconCode(), category.sortOrder());
        }).toList();
    }

    private ChecklistLocalization checklistLocalization(PinnedChecklist pinned, String lang) {
        if (lang.equals(contentTranslations.defaultLanguage())) {
            return NO_LOCALIZATION;
        }
        if (!pinned.hasTranslations()) {
            // Pre-M1-12 pin (no frozen translation set): documented live fallback.
            return liveChecklistLocalization(pinned.items(), pinned.configs(), lang);
        }
        Map<String, String> itemLabels = new LinkedHashMap<>();
        Map<String, String> itemInstructions = new LinkedHashMap<>();
        Map<String, String> itemStandardSpecs = new LinkedHashMap<>();
        for (ItemRow item : pinned.items()) {
            putResolved(itemLabels, pinned, lang, "ITEM", item.itemVersionId(), "label");
            putResolved(itemInstructions, pinned, lang, "ITEM", item.itemVersionId(),
                    "instruction");
            putResolved(itemStandardSpecs, pinned, lang, "ITEM", item.itemVersionId(),
                    "standardSpec");
        }
        Map<String, String> optionLabels = new LinkedHashMap<>();
        for (ItemConfig config : pinned.configs().values()) {
            for (IssueFieldDef field : config.issueFields()) {
                for (OptionRow option : field.options()) {
                    putResolved(optionLabels, pinned, lang, "OPTION_VALUE", option.id(), "label");
                }
            }
        }
        return new ChecklistLocalization(true, itemLabels, itemInstructions, itemStandardSpecs,
                optionLabels);
    }

    private static void putResolved(Map<String, String> target, PinnedChecklist pinned,
                                    String lang, String entityType, String entityId,
                                    String field) {
        String value = pinned.translation(lang, entityType, entityId, field);
        if (value != null) {
            target.put(entityId, value);
        }
    }

    private ChecklistLocalization liveChecklistLocalization(List<ItemRow> items,
                                                            Map<String, ItemConfig> configs,
                                                            String lang) {
        Map<String, Map<String, String>> itemEnglish = new LinkedHashMap<>();
        for (ItemRow item : items) {
            itemEnglish.put(item.itemVersionId(), Map.of(
                    "label", safe(item.labelEn()),
                    "instruction", safe(item.instructionEn()),
                    "standardSpec", safe(item.standardSpecEn())));
        }
        Map<String, Map<String, String>> optionEnglish = new LinkedHashMap<>();
        for (ItemConfig config : configs.values()) {
            for (IssueFieldDef field : config.issueFields()) {
                for (OptionRow option : field.options()) {
                    optionEnglish.put(option.id(), Map.of("label", safe(option.labelEn())));
                }
            }
        }
        Map<String, Map<String, String>> localizedItems =
                contentTranslations.resolveMany("ITEM", itemEnglish, lang);
        Map<String, Map<String, String>> localizedOptions =
                contentTranslations.resolveMany("OPTION_VALUE", optionEnglish, lang);
        return new ChecklistLocalization(true,
                extract(localizedItems, "label"),
                extract(localizedItems, "instruction"),
                extract(localizedItems, "standardSpec"),
                extract(localizedOptions, "label"));
    }

    private static Map<String, String> extract(Map<String, Map<String, String>> localized,
                                               String field) {
        Map<String, String> result = new LinkedHashMap<>();
        localized.forEach((id, values) -> {
            String value = values.get(field);
            if (value != null) {
                result.put(id, value);
            }
        });
        return result;
    }

    private ChecklistItemDto checklistItem(ItemRow item, AssessmentRow assessment,
                                           ItemConfig config, String language,
                                           ChecklistLocalization localization,
                                           StageAssignment stage) {
        List<String> resultOptions = resultOptions(item.resultOptionsJson());
        List<ScoreBandDto> scoreBands = config.scoreBands().stream()
                .map(band -> new ScoreBandDto(band.resultCode(), band.minScore(),
                        band.maxScore(), band.defaultScore(), band.criteriaEn(),
                        band.criteriaAr()))
                .toList();
        List<EvidenceRuleDto> evidenceRules = config.evidenceRules().stream()
                .map(rule -> new EvidenceRuleDto(rule.resultCode(), rule.minPhotos(),
                        rule.minVideos(), rule.minNotesChars(), rule.requiredEvidenceType()))
                .toList();
        List<IssueFieldDto> issueFields = config.issueFields().stream()
                .map(field -> issueFieldDto(field, localization)).toList();
        List<MeasurementBandDto> bands = config.measurementBands().stream()
                .map(band -> new MeasurementBandDto(band.fieldCode(), band.unitCode(),
                        band.direction(), band.minValue(), band.maxValue(), band.resultCode(),
                        band.defaultScore(), band.labelEn(), band.labelAr()))
                .toList();
        List<String> multiPointIndexes = multiPointIndexes(item, config, assessment);
        return new ChecklistItemDto(item.itemCode(), item.itemVersionId(), item.categoryCode(),
                item.itemSortOrder(), item.labelEn(), item.labelAr(), item.instructionEn(),
                item.instructionAr(), item.standardSpecEn(), item.standardSpecAr(),
                item.measurementUnit(), item.sensorTool(), item.safetyCritical(),
                item.multiPoint(), multiPointIndexes, item.allowFreeTextNote(),
                item.noteRequirement(), resultOptions, scoreBands, evidenceRules, issueFields,
                bands, assessment == null ? null
                        : assessmentDtoForItem(item, assessment, config, language, localization),
                localization.label(item.itemVersionId(), item.labelEn()),
                localization.instruction(item.itemVersionId(), item.instructionEn()),
                localization.standardSpec(item.itemVersionId(), item.standardSpecEn()),
                stage == null ? null : stage.code(),
                stage == null ? null : stage.name(),
                stage == null ? 0 : stage.order(),
                item.reasonCodes());
    }

    private IssueFieldDto issueFieldDto(IssueFieldDef definition,
                                        ChecklistLocalization localization) {
        IssueFieldRow row = definition.row();
        List<OptionDto> options = definition.options().stream()
                .map(option -> new OptionDto(option.code(), option.labelEn(), option.labelAr(),
                        option.sortOrder(), option.labelKey(),
                        localization.optionLabel(option.id(), option.labelEn())))
                .toList();
        return new IssueFieldDto(row.fieldCode(), row.fieldRole(), row.labelEn(),
                row.labelAr(), row.inputType(),
                row.optionSetCode(), options, options.stream().map(OptionDto::code).toList(),
                row.required(), stringList(row.requiredForStatusesJson()), row.minValue(),
                row.maxValue(), row.decimalPlaces(), row.unitSetCode(), row.dependsOnFieldCode(),
                row.dependsOnValueCode(), row.allowMultiple(), row.allowFreeText(), row.sortOrder());
    }

    private List<String> multiPointIndexes(ItemRow item, ItemConfig config,
                                           AssessmentRow assessment) {
        if (!item.multiPoint()) {
            return List.of();
        }
        // REC-05: the configured point labels (frozen in the pin), not code.
        LinkedHashSet<String> indexes = new LinkedHashSet<>(item.resolvedMultiPointLabels());
        if (assessment != null) {
            for (MeasurementRow measurement : store.measurements(assessment.id())) {
                if (measurement.valueIndex() != null && !measurement.valueIndex().isBlank()) {
                    indexes.add(measurement.valueIndex());
                }
            }
        }
        return new ArrayList<>(indexes);
    }

    private AssessmentDto assessmentDtoForItem(ItemRow item, AssessmentRow assessment,
                                               ItemConfig config, String language,
                                               ChecklistLocalization localization) {
        List<IssueValueRow> ivRows = store.issueValues(assessment.id());
        List<IssueValueDto> ivDtos = ivRows.stream().map(this::issueValueDto).toList();
        String reportLine = composeReportLine(
                language, assessment.resultCode(), config, localization, ivRows);
        return new AssessmentDto(assessment.id(), assessment.itemCode(),
                assessment.itemVersionId(), assessment.resultCode(), assessment.severityCode(),
                assessment.score(), assessment.suggestedResultCode(), assessment.suggestedScore(),
                assessment.suggestedResultCode(), assessment.state(), assessment.clientRevision(),
                assessment.serverRevision(), assessment.notesEn(), assessment.notesAr(),
                assessment.reasonCode(), assessment.version(),
                ivDtos,
                store.measurements(assessment.id()).stream().map(this::measurementDto).toList(),
                store.evidence(assessment.jobId(), item.itemCode()).stream()
                        .map(this::evidenceDto).toList(),
                reportLine, assessment.scoreOverrideReason());
    }

    private AssessmentDto assessmentDto(JobRow job, AssessmentRow assessment, ItemConfig config,
                                        PinnedChecklist pinned) {
        String lang = languageContext.activeLanguage();
        ChecklistLocalization localization = checklistLocalization(pinned, lang);
        return assessmentDtoForItem(config.item(), assessment, config, lang, localization);
    }

    private String composeReportLine(String language, String resultCode, ItemConfig config,
                                     ChecklistLocalization localization,
                                     List<IssueValueRow> ivRows) {
        if (ivRows.isEmpty()) {
            return "";
        }
        Map<String, IssueFieldDef> fieldsByCode = new LinkedHashMap<>();
        for (IssueFieldDef def : config.issueFields()) {
            fieldsByCode.put(def.row().fieldCode(), def);
        }
        List<FindingNoteComposer.NoteValue> noteValues = new ArrayList<>();
        for (IssueValueRow iv : ivRows) {
            IssueFieldDef def = fieldsByCode.get(iv.fieldCode());
            String fieldLabel = def == null ? iv.fieldCode() : def.row().labelEn();
            int sortOrder = def == null ? iv.sortOrder() : def.row().sortOrder();
            String optionLabel = null;
            if (def != null && iv.optionValueCode() != null) {
                for (OptionRow opt : def.options()) {
                    if (iv.optionValueCode().equals(opt.code())) {
                        String localized = localization.optionLabel(opt.id(), opt.labelEn());
                        optionLabel = (localized == null || localized.isBlank())
                                ? opt.labelEn()
                                : localized;
                        break;
                    }
                }
            }
            noteValues.add(new FindingNoteComposer.NoteValue(
                    iv.fieldCode(),
                    fieldLabel,
                    iv.valueIndex(),
                    iv.optionValueCode(),
                    optionLabel,
                    iv.numericValue(),
                    iv.unitCode(),
                    iv.textValue(),
                    sortOrder));
        }
        return FindingNoteComposer.compose(language, resultCode, noteValues);
    }

    private List<IssueValueDto> issueValues(String assessmentId) {
        return store.issueValues(assessmentId).stream().map(this::issueValueDto).toList();
    }

    private IssueValueDto issueValueDto(IssueValueRow row) {
        return new IssueValueDto(row.fieldCode(), row.valueIndex(), row.optionValueCode(),
                row.numericValue(), row.unitCode(), row.textValue());
    }

    private MeasurementDto measurementDto(MeasurementRow row) {
        return new MeasurementDto(row.fieldCode(), row.valueIndex(), row.numericValue(),
                row.unitCode());
    }

    private EvidenceDto evidenceDto(EvidenceRow row) {
        return new EvidenceDto(row.id(), row.jobId(), row.itemCode(), row.type(), row.status(),
                row.mime(), row.bytes(), row.sha256(),
                row.capturedAt() == null ? null : row.capturedAt().toString(),
                row.captureSource(), row.deviceId(), row.width(), row.height(), row.durationMs(),
                row.captionEn(), row.captionAr(), row.posterKey() != null, row.qualityStatus(),
                "/api/v1/technician/jobs/" + row.jobId() + "/items/" + row.itemCode()
                        + "/evidence/" + row.id() + "/content",
                row.createdAt() == null ? null : row.createdAt().toString());
    }

    private ConflictDto conflictDto(ConflictRow row) {
        return new ConflictDto(row.itemCode(), row.clientRevision(), row.serverRevision(),
                row.serverPayloadJson(), row.clientPayloadJson());
    }

    private JobSummaryDto jobSummary(JobRow job) {
        return jobSummary(job, pin.itemCount(job));
    }

    private JobSummaryDto jobSummary(JobRow job, int totalItems) {
        TemplateRow template = store.template(job.templateVersionId()).orElse(null);
        String templateName = null;
        if (template != null && template.name() != null) {
            String lang = languageContext.activeLanguage();
            Map<String, Map<String, String>> resolved = contentTranslations.resolveMany(
                    "TEMPLATE",
                    Map.of(template.templateId(), Map.of("name", template.name())),
                    lang);
            templateName = resolved
                    .getOrDefault(template.templateId(), Map.of())
                    .getOrDefault("name", template.name());
        }
        Map<String, AssessmentRow> assessments = assessmentsByItem(job.id());
        int completed = (int) assessments.values().stream()
                .filter(value -> value.resultCode() != null).count();
        return new JobSummaryDto(
                job.id(),
                job.reference(),
                job.status(),
                job.reviewStatus(),
                job.templateVersionId(),
                templateName,
                template == null ? null : template.versionNo(),
                job.assignedTechnicianId(),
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
                job.vehicleType(),
                job.preferredLanguage(),
                str(job.scheduledAt()),
                str(job.startedAt()),
                job.assessmentState(),
                completed,
                totalItems,
                job.version(),
                job.assignmentStatus(),
                null);
    }

    private Validation validate(JobRow job, ItemRow item, ItemConfig config,
                                AssessmentRequest request, PinnedChecklist pinned) {
        if (request == null) {
            throw ApiException.validation("ITEM_VALIDATION_FAILED", "Item validation failed",
                    List.of(issue("request", "REQUEST_REQUIRED", "error.technician.validation")));
        }
        List<FieldIssue> issues = new ArrayList<>();
        List<String> allowedResults = resultOptions(item.resultOptionsJson());
        String result = trimToNull(request.resultCode());
        boolean nonInspection = result != null && NON_INSPECTION_RESULTS.contains(result);
        if (result == null) {
            issues.add(issue("resultCode", "RESULT_REQUIRED", "error.technician.resultRequired"));
        } else if (!allowedResults.contains(result) && !nonInspection) {
            issues.add(issue("resultCode", "RESULT_NOT_ALLOWED",
                    "error.technician.resultNotAllowed"));
        }
        // TPL4-02: road-test safety. A staged item is a stage entry, so its
        // non-inspection states are recorded blocks (reason always stored) and
        // a stage whose prerequisite is not complete is not executable - only
        // the recorded block is accepted as the authorised exception (§G.10).
        StageRow stage = stageOf(pinned.stages(), item.itemCode());
        boolean prerequisiteIncomplete = stage != null && prerequisiteIncomplete(stage,
                pinned.stages(), assessmentsByItem(job.id()));
        if (nonInspection) {
            if (stage != null && isBlank(request.reasonCode())) {
                issues.add(issue("reasonCode", "STAGE_BLOCK_REASON_REQUIRED",
                        "error.technician.stageBlockReasonRequired"));
            }
            if (prerequisiteIncomplete
                    && !BLOCKING_NON_INSPECTION_RESULTS.contains(result)) {
                issues.add(issue("resultCode", "STAGE_PREREQUISITE_INCOMPLETE",
                        "error.technician.stagePrerequisiteIncomplete"));
            }
            // T-01 config gate: safety-critical items cannot skip/unable -
            // except a recorded block while the prerequisite stage is not
            // complete, which is the documented exception path.
            if (!prerequisiteIncomplete && item.safetyCritical()
                    && !"NOT_APPLICABLE".equals(result)) {
                issues.add(issue("resultCode", "SAFETY_ITEM_CANNOT_SKIP",
                        "error.technician.safetyItemCannotSkip"));
            }
            if ("COULD_NOT_VERIFY".equals(result) && isBlank(request.reasonCode())) {
                issues.add(issue("reasonCode", "SKIP_REASON_REQUIRED",
                        "error.technician.skipReasonRequired"));
            }
        } else if (prerequisiteIncomplete) {
            issues.add(issue("resultCode", "STAGE_PREREQUISITE_INCOMPLETE",
                    "error.technician.stagePrerequisiteIncomplete"));
        }

        // T-01: a skip/N-A/unable state carries no readings, issue values or
        // evidence - only the reason rules above apply.
        if (nonInspection) {
            failItemValidation(issues);
            return new Validation(result, result, null, null, null, List.of());
        }

        List<MeasurementWithBand> measurements = new ArrayList<>();
        String suggestedResult = result;
        Integer suggestedScore = null;
        Integer score = request.score();

        if (!config.measurementBands().isEmpty()) {
            List<MeasurementDto> submitted = safeList(request.measurements());
            int required = item.multiPoint() ? 2 : 1;
            if (submitted.size() < required) {
                issues.add(issue("measurements", "MEASUREMENT_REQUIRED",
                        "error.technician.measurementRequired"));
            }
            String worstResult = null;
            Integer worstScore = null;
            for (MeasurementDto measurement : submitted) {
                if (measurement == null || isBlank(measurement.fieldCode())
                        || measurement.numericValue() == null) {
                    issues.add(issue("measurements", "MEASUREMENT_INVALID",
                            "error.technician.measurementRequired"));
                    continue;
                }
                MeasureBandRow band = bandFor(config.measurementBands(), measurement);
                if (band == null) {
                    issues.add(issue("measurements", "MEASUREMENT_BAND_MISMATCH",
                            "error.technician.measurementBandMismatch"));
                    continue;
                }
                measurements.add(new MeasurementWithBand(measurement.fieldCode(),
                        measurement.valueIndex(), measurement.numericValue(),
                        measurement.unitCode() == null ? band.unitCode() : measurement.unitCode(),
                        band.id(), band.resultCode(), band.defaultScore()));
                if (worstResult == null
                        || rank(band.resultCode()) > rank(worstResult)) {
                    worstResult = band.resultCode();
                }
                if (worstScore == null || band.defaultScore() < worstScore) {
                    worstScore = band.defaultScore();
                }
            }
            if (worstResult != null) {
                suggestedResult = worstResult;
                suggestedScore = worstScore;
                if (result != null && !result.equals(worstResult)) {
                    issues.add(issue("resultCode", "MEASUREMENT_BAND_MISMATCH",
                            "error.technician.measurementBandMismatch"));
                }
            }
        }

        // TCH-01: the band/measurement/default score is a suggestion. A
        // submitted score equal to the resolved one (within SCORE_TOLERANCE)
        // is accepted; any other in-range value is a manual override and must
        // carry a reason, which is stored with the assessment. A null score is
        // still resolved server-side exactly as before (the client mirrors it).
        ScoreBandRow scoreBand = scoreBand(config.scoreBands(), result);
        Integer resolvedScore;
        if (scoreBand != null) {
            suggestedScore = scoreBand.defaultScore();
            resolvedScore = scoreBand.defaultScore();
        } else if (suggestedScore != null) {
            resolvedScore = suggestedScore;
        } else {
            // Items without score bands or measurements still need a score for
            // the category/overall calculation. These are the approved defaults
            // used by the report (100 pass / 70 attention / 40 defect).
            resolvedScore = defaultScore(result);
            if (suggestedScore == null) {
                suggestedScore = resolvedScore;
            }
        }
        String scoreOverrideReason = null;
        if (score == null) {
            score = resolvedScore;
        } else if (score < 0 || score > 100
                || (scoreBand != null
                        && (score < scoreBand.minScore() || score > scoreBand.maxScore()))) {
            issues.add(issue("score", "SCORE_OUT_OF_BAND", "error.technician.scoreOutOfBand"));
        } else if (resolvedScore != null
                && Math.abs(score - resolvedScore) > SCORE_TOLERANCE) {
            String reason = trimToNull(request.scoreOverrideReason());
            if (reason == null) {
                issues.add(issue("score", "SCORE_OVERRIDE_REASON_REQUIRED",
                        "error.technician.scoreOverrideReasonRequired"));
            } else {
                scoreOverrideReason = reason;
            }
        }

        validateIssueValues(item, config, request, result, issues);

        if ((!isBlank(request.notesEn()) || !isBlank(request.notesAr()))
                && !item.allowFreeTextNote()) {
            issues.add(issue("notes", "NOTES_NOT_ALLOWED", "error.technician.notesNotAllowed"));
        }

        Requirements requirements = requirements(config, result);
        int photos = store.evidenceCount(job.id(), item.itemCode(), "PHOTO");
        int videos = store.evidenceCount(job.id(), item.itemCode(), "VIDEO");
        int documents = store.evidenceCount(job.id(), item.itemCode(), "DOCUMENT");
        if (photos < requirements.photos()) {
            issues.add(issue("photos", "EVIDENCE_RULE_NOT_MET",
                    "error.technician.evidencePhotosRequired"));
        }
        if (videos < requirements.videos()) {
            issues.add(issue("videos", "EVIDENCE_RULE_NOT_MET",
                    "error.technician.evidenceVideosRequired"));
        }
        if (requirements.requiredType() != null
                && countByType(requirements.requiredType(), photos, videos, documents) == 0) {
            issues.add(issue("evidence", "EVIDENCE_TYPE_REQUIRED",
                    "error.technician.evidenceRuleNotMet"));
        }
        int noteLength = noteLength(request.notesEn()) + noteLength(request.notesAr());
        if (requirements.notes() > 0 && noteLength < requirements.notes()) {
            issues.add(issue("notes", "NOTES_MIN_LENGTH", "error.technician.notesMinLength"));
        }

        if (!issues.isEmpty()) {
            boolean evidenceOnly = issues.stream().allMatch(value ->
                    "EVIDENCE_RULE_NOT_MET".equals(value.code())
                            || "EVIDENCE_TYPE_REQUIRED".equals(value.code())
                            || "NOTES_MIN_LENGTH".equals(value.code()));
            String code = evidenceOnly ? "EVIDENCE_RULE_NOT_MET" : "ITEM_VALIDATION_FAILED";
            throw ApiException.validation(code, "Item validation failed", issues);
        }
        return new Validation(result, suggestedResult, suggestedScore, score,
                scoreOverrideReason, measurements);
    }

    private void failItemValidation(List<FieldIssue> issues) {
        if (issues.isEmpty()) {
            return;
        }
        boolean evidenceOnly = issues.stream().allMatch(value ->
                "EVIDENCE_RULE_NOT_MET".equals(value.code())
                        || "EVIDENCE_TYPE_REQUIRED".equals(value.code())
                        || "NOTES_MIN_LENGTH".equals(value.code()));
        String code = evidenceOnly ? "EVIDENCE_RULE_NOT_MET" : "ITEM_VALIDATION_FAILED";
        throw ApiException.validation(code, "Item validation failed", issues);
    }

    private void validateIssueValues(ItemRow item, ItemConfig config, AssessmentRequest request,
                                     String result, List<FieldIssue> issues) {
        Map<String, IssueFieldDef> fields = new LinkedHashMap<>();
        for (IssueFieldDef definition : config.issueFields()) {
            fields.put(definition.row().fieldCode(), definition);
        }
        Map<String, List<IssueValueDto>> provided = new LinkedHashMap<>();
        for (IssueValueDto value : safeList(request.issueValues())) {
            if (value == null || isBlank(value.fieldCode())) {
                issues.add(issue("issueValues", "FIELD_CODE_REQUIRED",
                        "error.technician.issueFieldUnknown"));
                continue;
            }
            if (!fields.containsKey(value.fieldCode())) {
                issues.add(issue(value.fieldCode(), "ISSUE_FIELD_UNKNOWN",
                        "error.technician.issueFieldUnknown"));
                continue;
            }
            provided.computeIfAbsent(value.fieldCode(), code -> new ArrayList<>()).add(value);
        }
        for (IssueFieldDef definition : config.issueFields()) {
            IssueFieldRow field = definition.row();
            List<IssueValueDto> values = provided.getOrDefault(field.fieldCode(), List.of());
            if (FieldRole.MEASUREMENT == FieldRole.resolve(field.fieldRole(), field.fieldCode())
                    || ("TEXT".equals(field.inputType()) && !field.allowFreeText())) {
                if (values.isEmpty()) {
                    continue;
                }
            }
            boolean depSatisfied = field.dependsOnFieldCode() == null
                    || dependencySatisfied(field, provided);
            if (!depSatisfied) {
                if (!values.isEmpty()) {
                    issues.add(issue(field.fieldCode(), "DEPENDENCY_UNSATISFIED",
                            "error.technician.dependencyUnsatisfied"));
                }
                continue;
            }
            // A field with an explicit result-status list is conditional: it is required
            // only for those results. `required=true` alone means required for every result.
            List<String> requiredFor = stringList(field.requiredForStatusesJson());
            boolean required = requiredFor.isEmpty()
                    ? field.required()
                    : requiredFor.contains(result);
            if (required && values.isEmpty()) {
                issues.add(issue(field.fieldCode(), "REQUIRED", "error.technician.requiredField"));
                continue;
            }
            if (values.isEmpty()) {
                continue;
            }
            if (!field.allowMultiple() && values.size() > 1) {
                issues.add(issue(field.fieldCode(), "MULTIPLE_NOT_ALLOWED",
                        "error.technician.validation"));
            }
            for (IssueValueDto value : values) {
                validateIssueValue(field, definition, value, issues);
            }
        }
    }

    private void validateIssueValue(IssueFieldRow field, IssueFieldDef definition,
                                    IssueValueDto value, List<FieldIssue> issues) {
        String inputType = field.inputType();
        switch (inputType) {
            case "SELECT", "MULTI_SELECT", "BOOLEAN" -> {
                String option = value.optionValueCode();
                if (isBlank(option)) {
                    issues.add(issue(field.fieldCode(), "OPTION_REQUIRED",
                            "error.technician.requiredField"));
                    return;
                }
                boolean allowed = "BOOLEAN".equals(inputType)
                        ? Set.of("YES", "NO").contains(option)
                        : definition.options().stream()
                                .anyMatch(candidate -> candidate.code().equals(option));
                if (!allowed) {
                    issues.add(issue(field.fieldCode(), "OPTION_NOT_ALLOWED",
                            "error.technician.optionNotAllowed"));
                }
            }
            case "NUMBER" -> {
                if (value.numericValue() == null) {
                    issues.add(issue(field.fieldCode(), "NUMBER_REQUIRED",
                            "error.technician.requiredField"));
                    return;
                }
                BigDecimal number = value.numericValue();
                if (field.minValue() != null && number.compareTo(field.minValue()) < 0) {
                    issues.add(issue(field.fieldCode(), "NUMBER_MIN",
                            "error.technician.numberRange"));
                }
                if (field.maxValue() != null && number.compareTo(field.maxValue()) > 0) {
                    issues.add(issue(field.fieldCode(), "NUMBER_MAX",
                            "error.technician.numberRange"));
                }
                if (number.scale() > field.decimalPlaces()) {
                    issues.add(issue(field.fieldCode(), "DECIMAL_PLACES",
                            "error.technician.decimalPlaces"));
                }
                if (!definition.unitCodes().isEmpty() && !isBlank(value.unitCode())
                        && !definition.unitCodes().contains(value.unitCode())) {
                    issues.add(issue(field.fieldCode(), "UNIT_INVALID",
                            "error.technician.unitInvalid"));
                }
            }
            case "TEXT" -> {
                if (!field.allowFreeText()) {
                    issues.add(issue(field.fieldCode(), "FREE_TEXT_NOT_ALLOWED",
                            "error.technician.freeTextNotAllowed"));
                } else if (isBlank(value.textValue())) {
                    issues.add(issue(field.fieldCode(), "TEXT_REQUIRED",
                            "error.technician.requiredField"));
                }
            }
            default -> issues.add(issue(field.fieldCode(), "INPUT_TYPE_INVALID",
                    "error.technician.validation"));
        }
        if (!isBlank(value.textValue()) && !field.allowFreeText()) {
            issues.add(issue(field.fieldCode(), "FREE_TEXT_NOT_ALLOWED",
                    "error.technician.freeTextNotAllowed"));
        }
    }

    private boolean dependencySatisfied(IssueFieldRow field,
                                        Map<String, List<IssueValueDto>> provided) {
        List<IssueValueDto> dependencies = provided.getOrDefault(
                field.dependsOnFieldCode(), List.of());
        return dependencies.stream().anyMatch(value -> field.dependsOnValueCode() == null
                || field.dependsOnValueCode().equals(value.optionValueCode()));
    }

    /**
     * T-01: a skipped or unverifiable item is not done even though an
     * assessment row exists. N/A is a final answer and returns null.
     */
    private BlockerDto nonInspectionBlocker(AssessmentRow assessment) {
        if (!BLOCKING_NON_INSPECTION_RESULTS.contains(assessment.resultCode())) {
            return null;
        }
        return "NOT_CHECKED".equals(assessment.resultCode())
                ? new BlockerDto("ITEM_SKIPPED", assessment.itemCode(),
                        "The item was skipped and must be inspected")
                : new BlockerDto("ITEM_UNABLE_TO_INSPECT", assessment.itemCode(),
                        "The item could not be inspected");
    }

    private List<BlockerDto> evidenceBlockers(JobRow job, ItemRow item, ItemConfig config,
                                              AssessmentRow assessment) {
        List<BlockerDto> blockers = new ArrayList<>();
        Requirements requirements = requirements(config, assessment.resultCode());
        int photos = store.evidenceCount(job.id(), item.itemCode(), "PHOTO");
        int videos = store.evidenceCount(job.id(), item.itemCode(), "VIDEO");
        int documents = store.evidenceCount(job.id(), item.itemCode(), "DOCUMENT");
        if (photos < requirements.photos()) {
            blockers.add(new BlockerDto("EVIDENCE_RULE_NOT_MET", item.itemCode(),
                    "More photo evidence is required"));
        }
        if (videos < requirements.videos()) {
            blockers.add(new BlockerDto("EVIDENCE_RULE_NOT_MET", item.itemCode(),
                    "More video evidence is required"));
        }
        if (requirements.requiredType() != null
                && countByType(requirements.requiredType(), photos, videos, documents) == 0) {
            blockers.add(new BlockerDto("EVIDENCE_TYPE_REQUIRED", item.itemCode(),
                    "The required document evidence is missing"));
        }
        int noteLength = noteLength(assessment.notesEn()) + noteLength(assessment.notesAr());
        if (requirements.notes() > 0 && noteLength < requirements.notes()) {
            blockers.add(new BlockerDto("NOTES_MIN_LENGTH", item.itemCode(),
                    "The note is shorter than the configured minimum"));
        }
        return blockers;
    }

    private Requirements requirements(ItemConfig config, String result) {
        int photos = 0;
        int videos = 0;
        int notes = 0;
        String requiredType = null;
        boolean explicit = false;
        for (EvidenceRuleRow rule : config.evidenceRules()) {
            if (rule.resultCode().equals(result)) {
                // FIX.3/D-FF-03: a published rule is enforced exactly as
                // written — including zero minimums. (Previously a floor of
                // 1 video / 1-2 photos was max'ed in, so minVideos=0 still
                // demanded a video.)
                explicit = true;
                photos = Math.max(photos, rule.minPhotos());
                videos = Math.max(videos, rule.minVideos());
                notes = rule.minNotesChars();
                requiredType = rule.requiredEvidenceType();
            }
        }
        if (!explicit) {
            // Default rule, applied only when no rule is published for this
            // result: DEFECT_FOUND needs two photos, every other result one
            // photo, and no video is ever demanded by default.
            photos = "DEFECT_FOUND".equals(result) ? 2 : 1;
        }
        return new Requirements(photos, videos, notes, requiredType);
    }

    private static int countByType(String type, int photos, int videos, int documents) {
        return switch (type) {
            case "PHOTO" -> photos;
            case "VIDEO" -> videos;
            case "DOCUMENT" -> documents;
            default -> 0;
        };
    }

    private static MeasureBandRow bandFor(List<MeasureBandRow> bands, MeasurementDto measurement) {
        for (MeasureBandRow band : bands) {
            if (!band.fieldCode().equals(measurement.fieldCode())) {
                continue;
            }
            BigDecimal value = measurement.numericValue();
            if (value.compareTo(band.minValue()) >= 0 && value.compareTo(band.maxValue()) <= 0) {
                return band;
            }
        }
        return null;
    }

    private static ScoreBandRow scoreBand(List<ScoreBandRow> bands, String result) {
        if (result == null) {
            return null;
        }
        return bands.stream().filter(band -> band.resultCode().equals(result))
                .findFirst().orElse(null);
    }

    private ScoreResult computeScore(List<ItemRow> items, Map<String, AssessmentRow> assessments,
                                     PinnedChecklist pinned) {
        if (items.isEmpty()) {
            return new ScoreResult(null, null, false, null);
        }
        Map<String, List<Integer>> categoryScores = new LinkedHashMap<>();
        Map<String, BigDecimal> categoryWeights = new LinkedHashMap<>();
        List<String> safetyFailures = new ArrayList<>();
        for (ItemRow item : items) {
            AssessmentRow assessment = assessments.get(item.itemCode());
            if (assessment == null) {
                return new ScoreResult(null, null, false, null);
            }
            // T-01: non-inspection states neither score nor block the
            // average (skip/unable are already completion blockers).
            if (NON_INSPECTION_RESULTS.contains(assessment.resultCode())) {
                continue;
            }
            if (assessment.score() == null) {
                return new ScoreResult(null, null, false, null);
            }
            categoryScores.computeIfAbsent(item.categoryId(), key -> new ArrayList<>())
                    .add(assessment.score());
            categoryWeights.putIfAbsent(item.categoryId(),
                    categoryWeight(pinned, item.categoryId()));
            if (item.safetyCritical() && "DEFECT_FOUND".equals(assessment.resultCode())) {
                safetyFailures.add(item.itemCode());
            }
        }
        if (categoryScores.isEmpty()) {
            return new ScoreResult(null, null, false, null);
        }
        BigDecimal weightTotal = categoryWeights.values().stream()
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        double overall = 0;
        for (Map.Entry<String, List<Integer>> entry : categoryScores.entrySet()) {
            double average = entry.getValue().stream().mapToInt(Integer::intValue).average()
                    .orElse(0);
            double weight = weightTotal.signum() == 0
                    ? 1.0 / categoryScores.size()
                    : categoryWeights.get(entry.getKey()).doubleValue()
                            / weightTotal.doubleValue();
            overall += average * weight;
        }
        int score = (int) Math.round(overall);
        String grade = gradeFor(score, pinned);
        boolean capApplied = false;
        String capReason = null;
        if (!safetyFailures.isEmpty()) {
            capApplied = true;
            capReason = "Safety-critical item failed: " + String.join(", ", safetyFailures);
            ScoringRuleRow rule = scoringRule(pinned);
            if (rule != null && rule.hardFailCapEnabled()) {
                String capGrade = rule.hardFailCapGrade();
                if (capGrade != null && grade != null
                        && gradeRank(grade) < gradeRank(capGrade)) {
                    grade = capGrade;
                }
            }
        }
        return new ScoreResult(score, grade, capApplied, capReason);
    }

    /**
     * M1-12: the category weight frozen in the pin. A pre-M1-12 pin (no
     * scoring section) keeps the documented live fallback.
     */
    private BigDecimal categoryWeight(PinnedChecklist pinned, String categoryId) {
        if (pinned.scoring() != null) {
            Map<String, BigDecimal> weights = pinned.scoring().categoryWeights();
            BigDecimal weight = weights == null ? null : weights.get(categoryId);
            return weight == null ? BigDecimal.ZERO : weight;
        }
        return store.categoryWeight(categoryId);
    }

    /** M1-12: the scoring rule frozen in the pin (legacy pins read it live). */
    private ScoringRuleRow scoringRule(PinnedChecklist pinned) {
        if (pinned.scoring() != null) {
            return pinned.scoring().scoringRule();
        }
        return store.activeScoringRule().orElse(null);
    }

    private String gradeFor(int score, PinnedChecklist pinned) {
        ScoringRuleRow rule = scoringRule(pinned);
        if (rule == null) {
            return defaultGrade(score);
        }
        List<GradeBoundaryRow> boundaries = pinned.scoring() != null
                ? pinned.scoring().gradeBoundaries() : store.gradeBoundaries(rule.id());
        if (boundaries == null) {
            return defaultGrade(score);
        }
        return boundaries.stream()
                .filter(boundary -> score >= boundary.minScore() && score <= boundary.maxScore())
                .min(Comparator.comparingInt(GradeBoundaryRow::sortOrder))
                .map(GradeBoundaryRow::gradeCode)
                .orElseGet(() -> defaultGrade(score));
    }

    /**
     * The approved product thresholds (A >= 90, B >= 80, C >= 65, D < 65) apply
     * when the platform has not configured a scoring rule. A fresh install seeds
     * the checklist but no rule, and completion must still be possible.
     */
    private String defaultGrade(int score) {
        if (score >= 90) {
            return "A";
        }
        if (score >= 80) {
            return "B";
        }
        return score >= 65 ? "C" : "D";
    }

    private static int gradeRank(String grade) {
        int index = GRADE_ORDER.indexOf(grade);
        return index < 0 ? GRADE_ORDER.size() : index;
    }

    private static Integer defaultScore(String result) {
        if (result == null) {
            return null;
        }
        return switch (result) {
            case "NO_ISSUE_OBSERVED" -> 100;
            case "ATTENTION_RECOMMENDED" -> 70;
            case "DEFECT_FOUND" -> 40;
            default -> null;
        };
    }

    private static int rank(String result) {
        return RESULT_RANK.getOrDefault(result, 0);
    }

    private List<String> resultOptions(String json) {
        List<String> values = stringList(json);
        return values.isEmpty() ? new ArrayList<>(CANONICAL_RESULTS) : values;
    }

    private List<String> stringList(String json) {
        if (isBlank(json)) {
            return List.of();
        }
        try {
            JsonNode node = objectMapper.readTree(json);
            if (!node.isArray()) {
                return List.of();
            }
            List<String> values = new ArrayList<>();
            for (JsonNode element : node) {
                if (element.isTextual() && !element.asText().isBlank()) {
                    values.add(element.asText());
                }
            }
            return values;
        } catch (JsonProcessingException exception) {
            return List.of();
        }
    }

    private ApiException conflict(String itemCode, AssessmentRow existing) {
        String message = existing == null
                ? "The item was modified by another request"
                : "The item was modified by another request; server revision "
                        + existing.serverRevision() + " is current";
        return new ApiException(HttpStatus.CONFLICT, "SYNC_CONFLICT",
                "error.technician.syncConflict", message,
                List.of(issue(itemCode, "SYNC_CONFLICT", "error.technician.syncConflict")));
    }

    static String captureSourceError(String type, String source, boolean allowFileSource) {
        if ("PHOTO".equals(type) || "VIDEO".equals(type)) {
            if (!PHOTO_VIDEO_SOURCES.contains(source)) {
                return "SOURCE_INVALID";
            }
            return !allowFileSource && !"CAMERA".equals(source) ? "CAMERA_REQUIRED" : null;
        }
        return DOCUMENT_SOURCES.contains(source) ? null : "SOURCE_INVALID";
    }

    private static FieldIssue issue(String field, String code, String messageKey) {
        return new FieldIssue(field, code, messageKey, null, null);
    }

    private static <T> List<T> safeList(List<T> values) {
        return values == null ? List.of() : values;
    }

    private static int noteLength(String value) {
        return value == null ? 0 : value.trim().length();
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

    private static LocalDateTime parseDateTime(String value) {
        try {
            return WallClockTimes.parse(value);
        } catch (DateTimeParseException exception) {
            return null;
        }
    }

    private String json(Object value) {
        try {
            return objectMapper.writeValueAsString(value);
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("Unable to serialize payload", exception);
        }
    }

    /**
     * M3-02: evidence bytes feed the soft storage meter (§G.11) in this
     * upload transaction; the meter never blocks an upload.
     */
    private void recordStorageMeter(String workshopId, long bytes) {
        UUID organisationId = workshops.findById(UUID.fromString(workshopId))
                .map(com.truereport.tenancy.Workshop::getOrganisationId).orElse(null);
        if (organisationId == null) {
            return;
        }
        usage.addStorageBytes(organisationId, bytes);
        entitlements.checkSoftMeter(organisationId, EntitlementService.Meter.STORAGE);
    }

    private static String sha256(String value) {
        return sha256(value.getBytes(StandardCharsets.UTF_8));
    }

    private static String sha256(byte[] value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value));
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
}
