package com.truereport.reports;

import com.truereport.jobs.InspectionJob;
import com.truereport.jobs.InspectionJobRepository;
import com.truereport.media.VehiclePhotoStore;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.tenancy.BrandResolver;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

@Service
public class PublicReportService {

    private static final Logger log = LoggerFactory.getLogger(PublicReportService.class);

    public enum Status {
        ACTIVE, TEMPORARY, UNAVAILABLE, GONE
    }

    public record Resolution(Status status, Resolved resolved) {
        static Resolution unavailable() {
            return new Resolution(Status.UNAVAILABLE, null);
        }

        static Resolution temporary() {
            return new Resolution(Status.TEMPORARY, null);
        }

        /** Known link (revoked/rotated/expired) — distinct from unknown (404). */
        static Resolution gone() {
            return new Resolution(Status.GONE, null);
        }
    }

    public record Resolved(PublicShareLink link, Report report, ReportVersion version,
                           Map<String, Object> page, String customerName, String jobId) {
    }

    public record Photo(byte[] bytes, String mime) {
    }

    /** One signed, customer-shared document served by the public report. */
    public record DocumentContent(byte[] bytes, String mime, String filename) {
    }

    private final PublicShareLinkRepository links;
    private final ReportRepository reports;
    private final ReportVersionRepository versions;
    private final ReportGenerationJobRepository jobs;
    private final EvidenceDerivativeRepository derivatives;
    private final ReportViewMapper viewMapper;
    private final ObjectStorage storage;
    private final ReportTokenService tokenService;
    private final ReportPdfService pdfService;
    private final CleanPublicReportReader cleanReports;
    private final InspectionJobRepository inspectionJobs;
    private final VehiclePhotoStore vehiclePhotos;
    private final BrandResolver brands;
    private final DocumentLinkSigner documentSigner;

    public PublicReportService(PublicShareLinkRepository links,
                               ReportRepository reports,
                               ReportVersionRepository versions,
                               ReportGenerationJobRepository jobs,
                               EvidenceDerivativeRepository derivatives,
                               ReportViewMapper viewMapper,
                               ObjectStorage storage,
                               ReportTokenService tokenService,
                               ReportPdfService pdfService,
                               CleanPublicReportReader cleanReports,
                               InspectionJobRepository inspectionJobs,
                               VehiclePhotoStore vehiclePhotos,
                               BrandResolver brands,
                               DocumentLinkSigner documentSigner) {
        this.links = links;
        this.reports = reports;
        this.versions = versions;
        this.jobs = jobs;
        this.derivatives = derivatives;
        this.viewMapper = viewMapper;
        this.storage = storage;
        this.tokenService = tokenService;
        this.pdfService = pdfService;
        this.cleanReports = cleanReports;
        this.inspectionJobs = inspectionJobs;
        this.vehiclePhotos = vehiclePhotos;
        this.brands = brands;
        this.documentSigner = documentSigner;
    }

    @Transactional(readOnly = true)
    public Resolution resolve(String token, String language) {
        if (token == null || token.isBlank() || token.length() > 200) {
            return Resolution.unavailable();
        }
        // Clean-first: platform_public_links is the live model; the legacy
        // tables are only consulted when no clean row exists for the token.
        Optional<CleanPublicReportReader.Row> clean = cleanReports.findByToken(token);
        if (clean.isPresent()) {
            return resolveClean(clean.get(), token, language);
        }
        return resolveLegacy(token, language);
    }

    /**
     * Legacy path: public_share_links -> report_versions -> reports. Reached
     * only when the clean reader has no row for the token.
     */
    private Resolution resolveLegacy(String token, String language) {
        Optional<PublicShareLink> link = links.findByTokenHash(tokenService.hash(token));
        if (link.isPresent() && !link.get().getStatus().equals("ACTIVE")) {
            // FIX.3/A-FF-01 follow-up: a known but revoked/rotated legacy link
            // is GONE (410), not indistinguishable from an unknown token.
            return Resolution.gone();
        }
        if (link.isEmpty()) {
            return Resolution.unavailable();
        }
        PublicShareLink active = link.get();
        ReportVersion version = versions.findById(active.getReportVersionId()).orElse(null);
        if (version == null) {
            return Resolution.unavailable();
        }
        Report report = reports.findById(version.getReportId()).orElse(null);
        if (report == null) {
            return Resolution.unavailable();
        }
        ReportGenerationJob generation = jobs.findByReportVersionId(version.getId()).orElse(null);
        if (generation == null || !generation.getStatus().equals("READY")) {
            return Resolution.temporary();
        }
        try {
            List<EvidenceDerivative> publicDerivatives =
                    derivatives.findByReportVersionIdOrderByCreatedAtAsc(version.getId());
            InspectionJob job = report.getJobId() == null ? null
                    : inspectionJobs.findById(report.getJobId()).orElse(null);
            String customerName = job == null ? null : job.getCustomerName();
            String jobId = report.getJobId() == null ? null : report.getJobId().toString();
            Map<String, Object> page = viewMapper.publicPage(version, publicDerivatives,
                    language, language, active.isPdfDownloadEnabled(), token, customerName,
                    heroPhotoUrl(token, jobId));
            page.put("brand", brands.forWorkshop(job == null ? null : job.getWorkshopId())
                    .templateModel());
            return new Resolution(Status.ACTIVE,
                    new Resolved(active, report, version, page, customerName, jobId));
        } catch (Exception exception) {
            return Resolution.unavailable();
        }
    }

    /**
     * Clean report path: platform_public_links -> platform_report_versions.
     * There is no separate generation job; an ACTIVE link with a stored version
     * is renderable immediately.
     */
    private Resolution resolveClean(CleanPublicReportReader.Row row, String token,
                                    String language) {
        if (!"ACTIVE".equals(row.status())) {
            // Known clean link, no longer live (revoked/rotated/expired or the
            // job stopped being published/approved) -> GONE (410); a merely
            // pending generation stays TEMPORARY (503). Unknown tokens never
            // reach here (the reader returns no row) and stay 404.
            return "PENDING".equals(row.status()) ? Resolution.temporary() : Resolution.gone();
        }
        try {
            UUID workshopId;
            try {
                workshopId = UUID.fromString(row.workshopId());
            } catch (RuntimeException ignored) {
                workshopId = UUID.nameUUIDFromBytes(row.workshopId().getBytes());
            }
            byte[] hash = row.snapshotHash() == null ? new byte[0] : hexToBytes(row.snapshotHash());
            java.time.LocalDateTime finalized = row.finalizedAt() != null
                    ? row.finalizedAt()
                    : (row.publishedAt() != null ? row.publishedAt() : java.time.LocalDateTime.now());
            ReportVersion version = new ReportVersion(
                    UUID.nameUUIDFromBytes(("report:" + row.reportVersionId()).getBytes()),
                    workshopId,
                    row.versionNo(),
                    row.reportNumber(),
                    hash,
                    row.snapshotJson(),
                    hash,
                    finalized);
            List<EvidenceDerivative> publicEvidence = cleanReports.publicEvidence(
                    row.jobId(), UUID.fromString(row.reportVersionId()), workshopId);
            Map<String, Object> page = viewMapper.publicPage(version, publicEvidence, language,
                    language, row.pdfDownloadEnabled(), token, row.customerName(),
                    heroPhotoUrl(token, row.jobId()));
            page.put("brand", brands.forWorkshop(workshopId).templateModel());
            addSupportingDocuments(page, token, row.jobId());
            page.put("publishedAt", row.publishedAt() == null ? "" :
                    ReportViewMapper.formatDate(
                            com.truereport.shared.time.InstantTimes.formatUtc(row.publishedAt()),
                            String.valueOf(page.get("lang"))));
            return new Resolution(Status.ACTIVE,
                    new Resolved(PublicShareLink.cleanActive(row.pdfDownloadEnabled()), null,
                            version, page, row.customerName(), row.jobId()));
        } catch (Exception exception) {
            log.warn(
                    "Clean public report resolution failed for link {}: {}",
                    row.linkId(),
                    exception.getMessage(),
                    exception);
            return Resolution.unavailable();
        }
    }

    /**
     * R2-02: the customer-facing document list. Only evidence the workshop
     * explicitly shared is listed, and every entry carries its own signed,
     * short-lived link (the public token alone never opens a document).
     */
    private void addSupportingDocuments(Map<String, Object> page, String token, String jobId) {
        String language = String.valueOf(page.get("lang"));
        boolean arabic = language.startsWith("ar");
        Map<?, ?> labels = page.get("labels") instanceof Map<?, ?> map ? map : Map.of();
        List<Map<String, Object>> documents = new java.util.ArrayList<>();
        for (CleanPublicReportReader.DocumentRow document : cleanReports.publicDocuments(jobId)) {
            Map<String, Object> entry = new java.util.LinkedHashMap<>();
            entry.put("id", document.id());
            String caption = arabic && notBlank(document.captionAr())
                    ? document.captionAr() : document.captionEn();
            Object fallback = labels.get("supportingDocument");
            entry.put("label", notBlank(caption)
                    ? caption : String.valueOf(fallback == null ? "" : fallback));
            entry.put("mime", safeMime(document.mime()));
            entry.put("url", documentSigner.path(token, document.id()));
            documents.add(entry);
        }
        page.put("supportingDocuments", documents);
    }

    /**
     * Fetches one customer-shared document. The signature is scoped to this
     * public token, this evidence id and an expiry, and the row must still be
     * shared and belong to the token's job - a valid signature for another
     * job's document resolves to nothing.
     */
    @Transactional(readOnly = true)
    public Optional<DocumentContent> document(String token, UUID documentId, String expires,
                                              String signature) {
        if (documentId == null) {
            return Optional.empty();
        }
        Resolution resolution = resolve(token, "en");
        if (resolution.status() != Status.ACTIVE) {
            return Optional.empty();
        }
        String jobId = resolution.resolved().jobId();
        if (jobId == null || jobId.isBlank()
                || !documentSigner.verify(token, documentId.toString(), expires, signature)) {
            return Optional.empty();
        }
        return cleanReports.document(jobId, documentId)
                .map(document -> new DocumentContent(
                        storage.get(document.storageKey()),
                        safeMime(document.mime()),
                        filename(document.id(), document.mime())));
    }

    /** Only renderable images and PDFs keep their type; everything else downloads as bytes. */
    private static String safeMime(String mime) {
        String value = mime == null ? "" : mime.toLowerCase(java.util.Locale.ROOT).trim();
        if (value.startsWith("image/") && !"image/svg+xml".equals(value)) {
            return value;
        }
        return "application/pdf".equals(value) ? value : "application/octet-stream";
    }

    private static String filename(String id, String mime) {
        String extension = switch (safeMime(mime)) {
            case "application/pdf" -> ".pdf";
            case "image/jpeg" -> ".jpg";
            case "image/png" -> ".png";
            case "image/webp" -> ".webp";
            case "image/heic" -> ".heic";
            case "image/heif" -> ".heif";
            default -> ".bin";
        };
        return "document-" + id.substring(0, Math.min(8, id.length())) + extension;
    }

    private static boolean notBlank(String value) {
        return value != null && !value.isBlank();
    }

    private static byte[] hexToBytes(String hex) {
        if (hex == null || hex.isBlank()) {
            return new byte[0];
        }
        int length = hex.length();
        byte[] bytes = new byte[length / 2];
        for (int i = 0; i < length; i += 2) {
            bytes[i / 2] = (byte) Integer.parseInt(hex.substring(i, i + 2), 16);
        }
        return bytes;
    }

    @Transactional(readOnly = true)
    public Optional<Photo> photo(String token, UUID derivativeId) {
        Resolution resolution = resolve(token, "en");
        if (resolution.status() != Status.ACTIVE) {
            return Optional.empty();
        }
        if (resolution.resolved().report() == null) {
            return cleanReports.photo(token, derivativeId)
                    .map(photo -> new Photo(photo.bytes(), photo.mime()));
        }
        EvidenceDerivative derivative = derivatives.findByIdAndReportVersionId(
                derivativeId, resolution.resolved().version().getId()).orElse(null);
        if (derivative == null) {
            return Optional.empty();
        }
        byte[] bytes = storage.get(derivative.getStorageKey());
        return Optional.of(new Photo(bytes, derivative.getMime()));
    }

    @Transactional(readOnly = true)
    public Optional<Photo> video(String token, UUID derivativeId) {
        Resolution resolution = resolve(token, "en");
        if (resolution.status() != Status.ACTIVE || resolution.resolved().report() != null) {
            return Optional.empty();
        }
        return cleanReports.video(token, derivativeId)
                .map(video -> new Photo(video.bytes(), video.mime()));
    }

    @Transactional(readOnly = true)
    public Optional<byte[]> pdf(String token, String language) {
        Resolution resolution = resolve(token, language);
        if (resolution.status() != Status.ACTIVE || !resolution.resolved().link().isPdfDownloadEnabled()) {
            return Optional.empty();
        }
        return renderPdf(resolution, token);
    }

    @Transactional(readOnly = true)
    public Optional<byte[]> pdf(String token) {
        return pdf(token, null);
    }

    /**
     * Renders the PDF for an already-authorized caller without applying the
     * public {@code pdf_download_enabled} flag. Workshop Admin PDF actions and
     * email attachments use this path; the flag only gates {@code /r/{token}/pdf}.
     */
    @Transactional(readOnly = true)
    public Optional<byte[]> renderForToken(String token) {
        Resolution resolution = resolve(token, "en");
        if (resolution.status() != Status.ACTIVE) {
            return Optional.empty();
        }
        return renderPdf(resolution, token);
    }

    private Optional<byte[]> renderPdf(Resolution resolution, String token) {
        UUID versionId = resolution.resolved().version().getId();
        try {
            List<EvidenceDerivative> publicDerivatives;
            if (resolution.resolved().report() == null) {
                Optional<CleanPublicReportReader.Row> row = cleanReports.findByToken(token);
                publicDerivatives = row.isEmpty() ? List.of()
                        : cleanReports.publicEvidence(row.get().jobId(),
                        UUID.fromString(row.get().reportVersionId()),
                        UUID.fromString(row.get().workshopId()));
            } else {
                publicDerivatives = derivatives.findByReportVersionIdOrderByCreatedAtAsc(versionId);
            }
            VehiclePhotoStore.Row hero = resolution.resolved().jobId() == null ? null
                    : vehiclePhotos.findReady(resolution.resolved().jobId()).orElse(null);
            byte[] heroBytes = hero == null || hero.storageKey() == null
                    ? null : storage.get(hero.storageKey());
            return Optional.of(pdfService.renderPublicPage(
                    resolution.resolved().page(), token, publicDerivatives,
                    heroBytes, hero == null ? null : hero.mime()));
        } catch (Exception e) {
            log.warn("On-demand public report PDF render failed for version {}: {}",
                    versionId, e.getMessage(), e);
            return Optional.empty();
        }
    }

    /** The pre-inspection vehicle photo for an ACTIVE public link. */
    @Transactional(readOnly = true)
    public Optional<Photo> vehiclePhoto(String token) {
        Resolution resolution = resolve(token, "en");
        if (resolution.status() != Status.ACTIVE) {
            return Optional.empty();
        }
        String jobId = resolution.resolved().jobId();
        if (jobId == null || jobId.isBlank()) {
            return Optional.empty();
        }
        VehiclePhotoStore.Row row = vehiclePhotos.findReady(jobId).orElse(null);
        if (row == null || row.storageKey() == null || row.storageKey().isBlank()) {
            return Optional.empty();
        }
        return Optional.of(new Photo(storage.get(row.storageKey()), row.mime()));
    }

    private String heroPhotoUrl(String token, String jobId) {
        if (jobId == null || jobId.isBlank()) {
            return null;
        }
        return vehiclePhotos.findReady(jobId).isPresent()
                ? "/r/" + token + "/vehicle-photo" : null;
    }

    public static HttpStatus statusFor(Status status) {
        return switch (status) {
            case ACTIVE -> HttpStatus.OK;
            case TEMPORARY -> HttpStatus.SERVICE_UNAVAILABLE;
            case UNAVAILABLE -> HttpStatus.NOT_FOUND;
            case GONE -> HttpStatus.GONE;
        };
    }
}
