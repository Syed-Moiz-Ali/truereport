package com.truereport.jobs;

import com.truereport.reports.ReportPdfService;
import com.truereport.reports.ReportVersion;
import com.truereport.reports.CleanPublicReportReader;
import com.truereport.media.VehiclePhotoStore;
import com.truereport.jobs.PlatformJobStore.DocumentRow;
import com.truereport.jobs.PlatformJobStore.DocumentTypeRow;
import com.truereport.jobs.PlatformJobStore.JobRow;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.storage.ObjectStorage;
import io.micrometer.core.instrument.MeterRegistry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Generates the report documents after publish in the job's preferred language.
 * Generation uses the same immutable report snapshot and Chromium print renderer
 * as public downloads. Publication requires all configured documents to be ready.
 */
@Service
public class PlatformJobDocumentService {

    private static final Logger log = LoggerFactory.getLogger(PlatformJobDocumentService.class);
    private static final String DEFAULT_LANGUAGE = "en";

    private final PlatformJobStore store;
    private final ObjectStorage storage;
    private final ReportPdfService pdf;
    private final CleanPublicReportReader reports;
    private final VehiclePhotoStore vehiclePhotos;
    private final MeterRegistry meters;

    public PlatformJobDocumentService(
            PlatformJobStore store,
            ObjectStorage storage,
            ReportPdfService pdf,
            CleanPublicReportReader reports,
            VehiclePhotoStore vehiclePhotos,
            MeterRegistry meters) {
        this.store = store;
        this.storage = storage;
        this.pdf = pdf;
        this.reports = reports;
        this.vehiclePhotos = vehiclePhotos;
        this.meters = meters;
    }

    @Transactional
    public void generateForVersion(JobRow job, String reportVersionId) {
        String language = jobLanguage(job);
        List<DocumentRow> existing = store.documents(reportVersionId);
        List<DocumentTypeRow> types = store.activeDocumentTypes();
        for (DocumentTypeRow type : types) {
            // One document per type in the job language. Re-publishing finds the
            // existing row and regenerates it instead of inserting a duplicate.
            DocumentRow row = existing.stream()
                    .filter(document -> document.documentTypeCode().equals(type.code())
                            && language.equals(document.language()))
                    .findFirst()
                    .orElse(null);
            if (row == null) {
                String id = store.insertDocument(reportVersionId, type.code(), language);
                row = store.document(id).orElse(null);
            }
            boolean ready = row != null && generateOne(job, row, type, language);
            meters.counter("truereport.report.generation",
                    "status", ready ? "ready" : "failed").increment();
        }
        // One snapshot is rendered once per document type; this records how many
        // duplicate renders the frozen type set produced for that snapshot.
        meters.counter("truereport.report.generation.documents",
                "documents", Integer.toString(types.size())).increment();
    }

    public void assertReady(String reportVersionId) {
        var types = store.activeDocumentTypes();
        var generated = store.documents(reportVersionId);
        if (types.isEmpty()
                || types.stream()
                        .anyMatch(type ->
                                generated.stream()
                                        .noneMatch(row ->
                                                row.documentTypeCode().equals(type.code())
                                                        && "READY".equals(row.status())))) {
            throw ApiException.conflict(
                    "DOCUMENT_GENERATION_FAILED",
                    "The report documents could not be generated; publication was rolled back. Retry after correcting the document error.");
        }
    }

    @Transactional
    public List<DocumentRow> retry(JobRow job, String reportVersionId, String documentTypeCode) {
        DocumentTypeRow type = store.documentType(documentTypeCode)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND,
                        "DOCUMENT_TYPE_NOT_FOUND", "error.job.documentNotFound",
                        "Document type not found"));
        List<DocumentRow> rows = store.documents(reportVersionId, documentTypeCode);
        if (rows.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "DOCUMENT_NOT_FOUND",
                    "error.job.documentNotFound", "No generated document exists for this type");
        }
        List<DocumentRow> updated = new ArrayList<>();
        for (DocumentRow row : rows) {
            generateOne(job, row, type, rowLanguage(row));
            store.document(row.id()).ifPresent(updated::add);
        }
        return updated;
    }

    public byte[] content(DocumentRow document) {
        if (document.storageKey() == null || document.storageKey().isBlank()) {
            throw new ApiException(HttpStatus.CONFLICT, "DOCUMENT_NOT_READY",
                    "error.job.documentNotReady", "The document has not been generated yet");
        }
        return storage.get(document.storageKey());
    }

    /** The job's chosen language, defaulting to English when unset. */
    private static String jobLanguage(JobRow job) {
        return normalize(job.preferredLanguage());
    }

    /** Existing rows may predate language tracking; treat them as English. */
    private static String rowLanguage(DocumentRow row) {
        return normalize(row.language());
    }

    private static String normalize(String value) {
        String normalized = value == null ? "" : value.trim().toLowerCase(Locale.ROOT);
        return normalized.isBlank() ? DEFAULT_LANGUAGE : normalized;
    }

    private boolean generateOne(JobRow job, DocumentRow document, DocumentTypeRow type,
                                String language) {
        String storageKey = null;
        try {
            var version =
                    store.findReportVersion(document.reportVersionId())
                            .orElseThrow(ApiException::notFound);
            byte[] hash = java.util.HexFormat.of().parseHex(version.snapshotHash());
            java.util.UUID workshopId = java.util.UUID.fromString(job.workshopId());
            ReportVersion report =
                    new ReportVersion(
                            java.util.UUID.nameUUIDFromBytes(
                                    ("report:" + version.id())
                                            .getBytes(java.nio.charset.StandardCharsets.UTF_8)),
                            workshopId,
                            version.versionNo(),
                            job.reference(),
                            hash,
                            version.snapshotJson(),
                            hash,
                            version.createdAt());
            var derivatives =
                    reports.publicEvidence(
                            job.id(), java.util.UUID.fromString(version.id()), workshopId);
            var hero = vehiclePhotos.findReady(job.id()).orElse(null);
            byte[] heroBytes =
                    hero == null || hero.storageKey() == null
                            ? null
                            : storage.get(hero.storageKey());
            byte[] bytes = null;
            var ready =
                    store.documents(version.id()).stream()
                            .filter(row ->
                                    "READY".equals(row.status())
                                            && language.equals(row.language())
                                            && row.storageKey() != null)
                            .findFirst();
            if (ready.isPresent()) {
                try {
                    bytes = storage.get(ready.get().storageKey());
                } catch (RuntimeException missingArtifact) {
                    /* Regenerate an unavailable immutable artifact. */
                }
            }
            if (bytes == null)
                bytes =
                        pdf.render(
                                report,
                                derivatives,
                                job.customerName(),
                                heroBytes,
                                hero == null ? null : hero.mime());
            storageKey = "platform-reports/" + job.id() + "/" + document.reportVersionId()
                    + "/" + document.documentTypeCode() + "-" + language + ".pdf";
            storage.put(storageKey, bytes, "application/pdf");
            store.markDocumentReady(document.id(), storageKey, "application/pdf", bytes.length);
            return true;
        } catch (Exception exception) {
            log.error("Could not generate document {} (key {}) for job {}: {}",
                    document.id(), storageKey, job.id(), exception.getMessage(), exception);
            store.markDocumentFailed(document.id(), exception.getMessage());
            return false;
        }
    }
}
