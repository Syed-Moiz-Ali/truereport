package com.truereport.reports;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.jobs.PlatformJobDocumentService;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobStore.DocumentRow;
import com.truereport.jobs.PlatformJobStore.JobRow;
import com.truereport.jobs.PlatformJobStore.LinkRow;
import com.truereport.jobs.PlatformJobStore.ReportVersionRow;
import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.PublicLinkDto;
import com.truereport.reports.api.ReportAdminDto;
import com.truereport.reports.api.ReportLinkResponse;
import com.truereport.reports.api.ReportStatusDto;
import com.truereport.reports.api.RevokeLinkRequest;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.time.InstantTimes;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * Workshop report facade. Hybrid dispatch is clean-first in every method: the
 * platform tables are consulted first and the frozen
 * {@link LegacyReportService} only serves rows that exist solely in the legacy
 * tables.
 */
@Service
public class ReportService {

    static final Set<String> REVOCATION_REASONS = Set.of(
            "PRIVACY", "SECURITY", "LEGAL", "CUSTOMER_REQUEST", "OTHER");

    private final PlatformJobStore platformJobs;
    private final PlatformJobDocumentService platformDocuments;
    private final PlatformReportPdfRenderer platformPdf;
    private final WorkshopJobAdminService workshopJobs;
    private final ReportLanguageCatalog languages;
    private final ObjectMapper objectMapper;
    private final LegacyReportService legacy;

    public ReportService(PlatformJobStore platformJobs,
                         PlatformJobDocumentService platformDocuments,
                         PlatformReportPdfRenderer platformPdf,
                         WorkshopJobAdminService workshopJobs,
                         ReportLanguageCatalog languages,
                         ObjectMapper objectMapper,
                         LegacyReportService legacy) {
        this.platformJobs = platformJobs;
        this.platformDocuments = platformDocuments;
        this.platformPdf = platformPdf;
        this.workshopJobs = workshopJobs;
        this.languages = languages;
        this.objectMapper = objectMapper;
        this.legacy = legacy;
    }

    @Transactional
    public ReportAdminDto adminForJob(CurrentUser caller, UUID jobId) {
        JobRow platform = platformJob(caller, jobId);
        if (platform != null) {
            return requirePlatformAdmin(platform, jobId);
        }
        return legacy.adminForJob(caller, jobId);
    }

    private ReportAdminDto requirePlatformAdmin(JobRow job, UUID jobId) {
        ReportAdminDto dto = platformAdminForJob(job, jobId);
        if (dto == null) {
            throw new ApiException(HttpStatus.CONFLICT, "REPORT_NOT_READY",
                    "error.report.notReady", "The report is not ready");
        }
        return dto;
    }

    /**
     * Admin report for a job created through the clean workshop tables. The
     * public report already reads {@code platform_report_versions}; the admin
     * screen must see the same stored snapshot, including its server-computed
     * {@code summary}.
     */
    private ReportAdminDto platformAdminForJob(JobRow job, UUID jobId) {
        String jobKey = job.id();
        ReportVersionRow version = platformJobs.latestReportVersion(jobKey).orElse(null);
        if (version == null) {
            return null;
        }
        List<DocumentRow> documents = platformJobs.documents(version.id());
        String generationStatus = generationStatus(documents);
        String generationError = documents.stream()
                .map(DocumentRow::error)
                .filter(error -> error != null && !error.isBlank())
                .findFirst().orElse(null);
        LinkRow link = platformJobs.latestLink(jobKey).orElse(null);
        LinkRow active = platformJobs.activeLink(jobKey).orElse(null);
        String linkState = link == null
                ? "PENDING_CONSENT"
                : ("PENDING".equals(link.status()) ? "PENDING_CONSENT" : link.status());
        String finalizedAt = job.completedAt() != null
                ? InstantTimes.formatUtc(job.completedAt())
                : InstantTimes.formatUtc(version.createdAt());
        ReportSnapshot content = withLanguage(
                ReportSnapshotSupport.parse(objectMapper, version.snapshotJson()),
                job.preferredLanguage());
        // REP-01: never advertise a PDF the endpoint would 409 on - a stored
        // version with an empty/absent snapshot is not renderable even when a
        // public link exists.
        String snapshotJson = version.snapshotJson() == null ? "" : version.snapshotJson().trim();
        boolean renderable = !snapshotJson.isEmpty() && !snapshotJson.equals("{}");
        boolean pdfReady = renderable && active != null;
        return new ReportAdminDto(
                uuid(version.id()), jobId, job.reference(), version.versionNo(),
                generationStatus, generationError, 0, true, pdfReady,
                link != null && link.pdfDownloadEnabled(), linkState,
                job.consentGranted() ? "GRANTED" : "MISSING_OR_NOT_GRANTED",
                null, finalizedAt, version.snapshotHash(),
                active != null ? 1 : 0, content);
    }

    /** The caller's platform job, or {@code null} when it is not a platform job. */
    private JobRow platformJob(CurrentUser caller, UUID jobId) {
        if (!caller.isWorkshopAdmin() || caller.workshopId() == null) {
            return null;
        }
        return platformJobs.findJob(caller.workshopId().toString(), jobId.toString()).orElse(null);
    }

    private static String generationStatus(List<DocumentRow> documents) {
        if (documents.isEmpty()) {
            return "READY";
        }
        if (documents.stream().anyMatch(document -> "FAILED".equals(document.status()))) {
            return "FAILED";
        }
        if (documents.stream().anyMatch(document -> !"READY".equals(document.status()))) {
            return "GENERATING";
        }
        return "READY";
    }

    private static UUID uuid(String value) {
        try {
            return UUID.fromString(value);
        } catch (RuntimeException ignored) {
            return UUID.nameUUIDFromBytes(value.getBytes(StandardCharsets.UTF_8));
        }
    }

    @Transactional
    public ReportAdminDto retry(CurrentUser caller, UUID jobId) {
        return retry(caller, jobId, null);
    }

    /**
     * Retries report generation. Without a language this is the historical
     * behaviour (failed document rows regenerate in place). With a language
     * (REC-12) a new report version is created in that language; see
     * {@link #retryPlatform}.
     */
    @Transactional
    public ReportAdminDto retry(CurrentUser caller, UUID jobId, String requestedLanguage) {
        JobRow platform = platformJob(caller, jobId);
        if (platform != null) {
            return retryPlatform(caller, platform, jobId, requestedLanguage);
        }
        if (requestedLanguage != null && !requestedLanguage.isBlank()) {
            // Language regeneration exists only on the current report pipeline.
            // A job outside the caller's workshop stays the same neutral 404 as
            // an unknown one, so scoping never leaks through this branch.
            throw ApiException.notFound();
        }
        return legacy.retry(caller, jobId);
    }

    /**
     * Regenerates a platform job's report.
     *
     * <p>Without a language: only the failed document rows are regenerated.
     * Rendering is synchronous, so the caller gets the refreshed admin DTO in
     * the same request.</p>
     *
     * <p>With a language (REC-12): the language must be LIVE in the report
     * catalog (422 otherwise). When the latest version already has a ready
     * document in that language - or no document yet and the snapshot is
     * already in it - nothing is regenerated (no-op). Otherwise a NEW report
     * version is created from the same snapshot with the labels resolved for
     * the language, its own document and PDF key are generated, and the
     * active public link follows it. Historical versions and their PDFs are
     * never overwritten.</p>
     */
    private ReportAdminDto retryPlatform(CurrentUser caller, JobRow job, UUID jobId,
                                         String requestedLanguage) {
        ReportVersionRow version = platformJobs.latestReportVersion(job.id())
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "REPORT_NOT_READY",
                        "error.report.notReady", "The report is not ready"));
        if (requestedLanguage == null || requestedLanguage.isBlank()) {
            Set<String> failedTypes = new HashSet<>();
            for (DocumentRow document : platformJobs.documents(version.id())) {
                if ("FAILED".equals(document.status())) {
                    failedTypes.add(document.documentTypeCode());
                }
            }
            for (String type : failedTypes) {
                platformDocuments.retry(job, version.id(), type);
            }
            return requirePlatformAdmin(job, jobId);
        }
        String language = languages.resolve(requestedLanguage);
        if (language == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                    "REPORT_LANGUAGE_INVALID", "error.report.languageInvalid",
                    "The report language is not available");
        }
        List<DocumentRow> documents = platformJobs.documents(version.id());
        boolean readyInLanguage = documents.stream()
                .anyMatch(document -> "READY".equals(document.status())
                        && language.equals(document.language()));
        boolean snapshotInLanguage = language.equals(snapshotLanguage(version));
        if (readyInLanguage || (documents.isEmpty() && snapshotInLanguage)) {
            // Already generated in this language: report it, never duplicate it.
            return requirePlatformAdmin(job, jobId);
        }
        workshopJobs.regenerateReportLanguage(caller, job.id(), language);
        return requirePlatformAdmin(job, jobId);
    }

    /** The snapshot's recorded report language, or the empty string. */
    private String snapshotLanguage(ReportVersionRow version) {
        try {
            return objectMapper.readTree(version.snapshotJson()).path("language").asText("")
                    .trim().toLowerCase(java.util.Locale.ROOT);
        } catch (Exception unreadable) {
            return "";
        }
    }

    @Transactional
    public ReportLinkResponse activate(CurrentUser caller, UUID jobId) {
        JobRow platform = platformJob(caller, jobId);
        if (platform != null) {
            return activatePlatform(caller, platform);
        }
        return legacy.activate(caller, jobId);
    }

    private ReportLinkResponse activatePlatform(CurrentUser caller, JobRow job) {
        PublicLinkDto link = workshopJobs.publish(caller, job.id(), null, null);
        return new ReportLinkResponse(link.status(), link.publicUrl(), link.pdfDownloadEnabled());
    }

    @Transactional
    public ReportLinkResponse revoke(CurrentUser caller, UUID jobId, RevokeLinkRequest request) {
        JobRow platform = platformJob(caller, jobId);
        if (platform != null) {
            if (!REVOCATION_REASONS.contains(request.reasonCode())) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "REVOCATION_REASON_INVALID",
                        "error.revocation.reason", "Revocation reason is invalid");
            }
            PublicLinkDto revoked = workshopJobs.revoke(caller, platform.id(),
                    request.reasonCode());
            return new ReportLinkResponse(revoked.status(), null,
                    revoked.pdfDownloadEnabled());
        }
        return legacy.revoke(caller, jobId, request);
    }

    @Transactional
    public ReportLinkResponse setPdfDownload(CurrentUser caller, UUID jobId, boolean enabled) {
        JobRow platform = platformJob(caller, jobId);
        if (platform != null) {
            return setCleanPdfDownload(platform, enabled);
        }
        return legacy.setPdfDownload(caller, jobId, enabled);
    }

    private ReportLinkResponse setCleanPdfDownload(JobRow job, boolean enabled) {
        LinkRow link = platformJobs.latestLink(job.id())
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "LINK_NOT_CREATED",
                        "error.link.notCreated", "No public link exists"));
        platformJobs.setPdfDownload(link.id(), enabled);
        LinkRow updated = platformJobs.latestLink(job.id()).orElse(link);
        return new ReportLinkResponse(updated.status(), null, updated.pdfDownloadEnabled());
    }

    @Transactional
    public byte[] pdfForAdmin(CurrentUser caller, UUID jobId) {
        JobRow platform = platformJob(caller, jobId);
        if (platform != null) {
            LinkRow link = platformJobs.activeLink(platform.id())
                    .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT,
                            "REPORT_NOT_READY", "error.report.notReady",
                            "The report PDF is not ready"));
            return platformPdf.render(link)
                    .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT,
                            "REPORT_NOT_READY", "error.report.notReady",
                            "The report PDF is not ready"));
        }
        return legacy.pdfForAdmin(caller, jobId);
    }

    /** Legacy-only technician status; kept on the same public surface. */
    @Transactional(readOnly = true)
    public ReportStatusDto technicianStatus(CurrentUser caller, UUID jobId) {
        return legacy.technicianStatus(caller, jobId);
    }

    /** Legacy-only report context, retained for API compatibility (frozen service). */
    public ReportContext contextForAdmin(CurrentUser caller, UUID jobId) {
        return legacy.contextForAdmin(caller, jobId);
    }

    /** Legacy-only consent lookup, retained for API compatibility (frozen service). */
    public boolean consentGranted(UUID jobId) {
        return legacy.consentGranted(jobId);
    }

    /**
     * Older platform snapshots may omit {@code language}. The admin screen must
     * still report the job's chosen language rather than a blank value.
     */
    private ReportSnapshot withLanguage(ReportSnapshot snapshot, String language) {
        if (snapshot == null || language == null || language.isBlank()
                || (snapshot.language() != null && !snapshot.language().isBlank())) {
            return snapshot;
        }
        return new ReportSnapshot(
                snapshot.reportNumber(), snapshot.reportVersion(), snapshot.finalizedAt(),
                snapshot.publishedAt(), snapshot.vehicle(), snapshot.inspection(),
                snapshot.workshop(), snapshot.technician(), snapshot.customerName(),
                snapshot.coverage(), snapshot.summary(), snapshot.score(), snapshot.gradeCode(),
                snapshot.safetyCapApplied(), snapshot.safetyCapReason(),
                snapshot.keyFindings(), snapshot.categories(),
                snapshot.notChecked(), snapshot.limitations(), snapshot.disclaimer(),
                snapshot.verificationHash(), language.trim(), snapshot.stages());
    }

    public record ReportContext(Report report, ReportVersion version,
                                ReportGenerationJob generationJob, PublicShareLink link) {
    }
}
