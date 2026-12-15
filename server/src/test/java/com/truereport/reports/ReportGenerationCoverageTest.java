package com.truereport.reports;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.inspections.EvidenceAsset;
import com.truereport.inspections.EvidenceAssetRepository;
import com.truereport.shared.storage.ObjectStorage;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import javax.imageio.ImageIO;
import javax.sql.DataSource;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (reports): ReportGenerationService.poll/generate against the
 * real job/version/artifact tables and filesystem storage — PDF artifact
 * creation + replace on retry, PUBLIC_FULL evidence derivatives (resize +
 * JPEG encode), malformed evidence ids ignored, missing/undecodable/
 * non-public-safe evidence failing the job with the error recorded, and
 * FAILED -> retry -> READY recovery.
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class ReportGenerationCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private DataSource dataSource;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private ReportRepository reports;
    @Autowired
    private ReportVersionRepository versions;
    @Autowired
    private ReportGenerationJobRepository generationJobs;
    @Autowired
    private ReportArtifactRepository artifacts;
    @Autowired
    private EvidenceDerivativeRepository derivatives;
    @Autowired
    private EvidenceAssetRepository evidenceAssets;
    @Autowired
    private ReportGenerationService generationService;
    @Autowired
    private ObjectStorage storage;

    private final List<UUID> reportIds = new ArrayList<>();
    private final List<UUID> versionIds = new ArrayList<>();
    private final List<UUID> jobIds = new ArrayList<>();
    private final List<UUID> assetIds = new ArrayList<>();
    private final List<String> storageKeys = new ArrayList<>();
    private UUID workshopId;
    private UUID seededJobId;
    private final List<UUID> extraInspectionJobIds = new ArrayList<>();

    /**
     * reports.job_id references the legacy inspection_jobs table, which the
     * dev seed does not populate. Insert one minimal parent row (FK checks
     * off on a dedicated connection; the row is cleanup-deleted last).
     */
    private UUID seededJobId() {
        // reports.job_id is unique: every report needs its own parent job row.
        return freshInspectionJobId();
    }

    private UUID freshInspectionJobId() {
        UUID jobId = UUID.randomUUID();
        extraInspectionJobIds.add(jobId);
        executeForeignKeysOff("""
                INSERT INTO inspection_jobs
                    (id, workshop_id, reference, status, template_version_id, created_by,
                     customer_name, vehicle_make, vehicle_model, scope,
                     created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), ?,
                        'DRAFT', UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        'FX4 Owner', 'Toyota', 'Yaris', 'FULL',
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                jobId.toString(), workshopId().toString(),
                "FX4GEN" + RUN + jobId.toString().substring(0, 8).toUpperCase(),
                UUID.randomUUID().toString(), UUID.randomUUID().toString());
        return jobId;
    }

    private void executeForeignKeysOff(String sql, Object... params) {
        try (Connection connection = dataSource.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            try (var toggle = connection.createStatement()) {
                toggle.execute("SET FOREIGN_KEY_CHECKS=0");
            }
            try {
                for (int i = 0; i < params.length; i++) {
                    statement.setObject(i + 1, params[i]);
                }
                statement.executeUpdate();
            } finally {
                try (var toggle = connection.createStatement()) {
                    toggle.execute("SET FOREIGN_KEY_CHECKS=1");
                }
            }
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private UUID workshopId() {
        if (workshopId == null) {
            String hex = jdbc.queryForObject(
                    "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class);
            workshopId = UUID.fromString(hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-"
                    + hex.substring(12, 16) + "-" + hex.substring(16, 20) + "-" + hex.substring(20));
        }
        return workshopId;
    }

    private static byte[] sha256(byte[] data) {
        try {
            return MessageDigest.getInstance("SHA-256").digest(data);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private String snapshotJson(List<String> evidenceIds) throws Exception {
        ReportSnapshot.ItemSnapshot item = new ReportSnapshot.ItemSnapshot(
                "ITM-01", "Brake pedal", "", "Press pedal", "", "Brake pedal", "Press pedal",
                "Min 10mm", "NO_ISSUE_OBSERVED", "", "", "", "", "",
                evidenceIds, List.of(), null, "");
        ReportSnapshot snapshot = new ReportSnapshot(
                "RPT-FX4-" + RUN, 1, "2026-12-13T09:50:00", "2026-12-13T09:50:00",
                new ReportSnapshot.Vehicle("Toyota", "Yaris", 2022, "****3456", 100, "KM",
                        "SEDAN", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 1, "2026-12-13T09:50:00"),
                new ReportSnapshot.Workshop("Workshop A", "Main"),
                new ReportSnapshot.Technician("QA Technician"),
                null,
                new ReportSnapshot.Coverage(1, 1, 1, 0, 0, 0),
                new ReportSnapshot.Summary(0, 0, 1, 100.0),
                100, "A", false, null,
                List.of(),
                List.of(new ReportSnapshot.Category("Brakes", "فرامل", "Brakes", List.of(item))),
                List.of(),
                List.of("limitation"), "disclaimer", "hash", "en");
        return objectMapper.writeValueAsString(snapshot);
    }

    private ReportVersion makeVersion(UUID jobId, List<String> evidenceIds) throws Exception {
        Report report = reports.save(new Report(workshopId(), jobId));
        reportIds.add(report.getId());
        String snapshotJson = snapshotJson(evidenceIds);
        ReportVersion version = versions.save(new ReportVersion(
                report.getId(), workshopId(), 1, "RPT-FX4-" + RUN,
                sha256(snapshotJson.getBytes(StandardCharsets.UTF_8)), snapshotJson,
                sha256(snapshotJson.getBytes(StandardCharsets.UTF_8)), LocalDateTime.now()));
        versionIds.add(version.getId());
        return version;
    }

    private ReportGenerationJob makeJob(ReportVersion version) {
        ReportGenerationJob job = generationJobs.save(new ReportGenerationJob(version.getId()));
        jobIds.add(job.getId());
        return job;
    }

    private ReportGenerationJob reloadJob(UUID id) {
        return generationJobs.findById(id).orElseThrow();
    }

    private byte[] pngBytes(int width, int height) throws Exception {
        BufferedImage image = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(image, "png", out);
        return out.toByteArray();
    }

    private EvidenceAsset makeAsset(UUID jobId, byte[] storedBytes, boolean verified) {
        UUID assetId = UUID.randomUUID();
        String key = "fx4-gen-" + RUN + "/" + assetId + ".png";
        storage.put(key, storedBytes, "image/png");
        storageKeys.add(key);
        EvidenceAsset asset = new EvidenceAsset(assetId, workshopId(), jobId, UUID.randomUUID(),
                UUID.randomUUID(), key, sha256(storedBytes), "image/png", storedBytes.length,
                LocalDateTime.now(), UUID.randomUUID());
        if (verified) {
            asset.markVerified(key, sha256(storedBytes), storedBytes.length, "image/png", 10, 10);
        }
        EvidenceAsset saved = evidenceAssets.save(asset);
        assetIds.add(saved.getId());
        return saved;
    }

    @Test
    void happyPathWithoutEvidenceCreatesPdfArtifact() throws Exception {
        UUID jobId = seededJobId();
        ReportVersion version = makeVersion(jobId, List.of());
        ReportGenerationJob job = makeJob(version);

        generationService.poll();

        ReportGenerationJob done = reloadJob(job.getId());
        assertEquals("READY", done.getStatus());
        assertEquals(1, done.getAttempts());
        ReportArtifact artifact = artifacts
                .findByReportVersionIdAndKind(version.getId(), "PDF").orElseThrow();
        storageKeys.add(artifact.getStorageKey());
        byte[] pdf = storage.get(artifact.getStorageKey());
        assertTrue(pdf.length > 4 && pdf[0] == '%' && pdf[1] == 'P' && pdf[2] == 'D' && pdf[3] == 'F',
                "stored artifact is a PDF");
        assertEquals(sha256(pdf).length, artifact.getContentHash().length);
    }

    @Test
    void evidenceDerivativeIsResizedAndJpegEncoded() throws Exception {
        UUID jobId = seededJobId();
        byte[] png = pngBytes(2000, 1000);
        EvidenceAsset asset = makeAsset(jobId, png, true);
        ReportVersion version = makeVersion(jobId, List.of(asset.getId().toString()));
        ReportGenerationJob job = makeJob(version);

        generationService.poll();

        assertEquals("READY", reloadJob(job.getId()).getStatus());
        List<EvidenceDerivative> made = derivatives.findByReportVersionIdOrderByCreatedAtAsc(version.getId());
        assertEquals(1, made.size());
        EvidenceDerivative derivative = made.get(0);
        assertEquals("PUBLIC_FULL", derivative.getPurpose());
        assertTrue(derivative.isExifStripped(), "re-encoded JPEG derivatives strip EXIF");
        assertEquals("image/jpeg", derivative.getMime());
        assertTrue(derivative.getWidth() <= 1400 && derivative.getHeight() <= 700,
                derivative.getWidth() + "x" + derivative.getHeight());
        storageKeys.add(derivative.getStorageKey());
        byte[] jpeg = storage.get(derivative.getStorageKey());
        assertTrue(jpeg.length > 2 && (jpeg[0] & 0xFF) == 0xFF && (jpeg[1] & 0xFF) == 0xD8,
                "derivative bytes are JPEG");
    }

    @Test
    void malformedEvidenceIdsAreIgnored() throws Exception {
        UUID jobId = seededJobId();
        ReportVersion version = makeVersion(jobId, List.of("not-a-uuid", ""));
        ReportGenerationJob job = makeJob(version);

        generationService.poll();

        assertEquals("READY", reloadJob(job.getId()).getStatus());
        assertTrue(derivatives.findByReportVersionIdOrderByCreatedAtAsc(version.getId()).isEmpty());
    }

    @Test
    void missingEvidenceFailsJobThenRetrySucceedsAfterAssetAppears() throws Exception {
        UUID jobId = seededJobId();
        UUID assetId = UUID.randomUUID();
        ReportVersion version = makeVersion(jobId, List.of(assetId.toString()));
        ReportGenerationJob job = makeJob(version);

        generationService.poll();

        ReportGenerationJob failed = reloadJob(job.getId());
        assertEquals("FAILED", failed.getStatus());
        assertTrue(failed.getLastError().contains("Evidence is missing"), failed.getLastError());
        assertTrue(artifacts.findByReportVersionIdAndKind(version.getId(), "PDF").isEmpty());

        // Asset appears (verified), retry via entity backoff reset -> poll recovers.
        EvidenceAsset asset = new EvidenceAsset(assetId, workshopId(), jobId, UUID.randomUUID(),
                UUID.randomUUID(), "fx4-gen-" + RUN + "/late.png", sha256(pngBytes(10, 10)),
                "image/png", 10, LocalDateTime.now(), UUID.randomUUID());
        byte[] png = pngBytes(10, 10);
        String key = "fx4-gen-" + RUN + "/late.png";
        storage.put(key, png, "image/png");
        storageKeys.add(key);
        asset.markVerified(key, sha256(png), png.length, "image/png", 10, 10);
        evidenceAssets.save(asset);
        assetIds.add(assetId);

        ReportGenerationJob retry = reloadJob(job.getId());
        retry.retry();
        generationJobs.save(retry);
        generationService.poll();
        assertEquals("READY", reloadJob(job.getId()).getStatus());
    }

    @Test
    void undecodableAndNonPublicSafeEvidenceFailJobs() throws Exception {
        // Undecodable bytes.
        UUID jobA = seededJobId();
        EvidenceAsset badImage = makeAsset(jobA,
                "definitely not an image".getBytes(StandardCharsets.UTF_8), true);
        ReportVersion versionA = makeVersion(jobA, List.of(badImage.getId().toString()));
        ReportGenerationJob genA = makeJob(versionA);

        // Asset belongs to a different job.
        UUID jobB = seededJobId();
        EvidenceAsset foreign = makeAsset(freshInspectionJobId(), pngBytes(10, 10), true);
        ReportVersion versionB = makeVersion(jobB, List.of(foreign.getId().toString()));
        ReportGenerationJob genB = makeJob(versionB);

        // Asset never verified.
        UUID jobC = seededJobId();
        EvidenceAsset pending = makeAsset(jobC, pngBytes(10, 10), false);
        ReportVersion versionC = makeVersion(jobC, List.of(pending.getId().toString()));
        ReportGenerationJob genC = makeJob(versionC);

        generationService.poll();

        ReportGenerationJob failedA = reloadJob(genA.getId());
        assertEquals("FAILED", failedA.getStatus());
        assertTrue(failedA.getLastError().contains("cannot be decoded"), failedA.getLastError());
        assertTrue(reloadJob(genB.getId()).getLastError().contains("not public-safe"),
                reloadJob(genB.getId()).getLastError());
        assertTrue(reloadJob(genC.getId()).getLastError().contains("not public-safe"),
                reloadJob(genC.getId()).getLastError());
    }

    @Test
    void missingVersionFailsAndExistingDerivativeSkipsLookup() throws Exception {
        UUID orphanId = UUID.randomUUID();
        executeForeignKeysOff(
                "INSERT INTO report_generation_jobs "
                        + "(id, report_version_id, status, attempts, available_at, created_at, updated_at, version) "
                        + "VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), 'QUEUED', 0, "
                        + "DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 6 HOUR), UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)",
                orphanId.toString(), UUID.randomUUID().toString());
        jobIds.add(orphanId);

        UUID jobId = seededJobId();
        EvidenceAsset foreignAsset = makeAsset(freshInspectionJobId(), pngBytes(10, 10), true);
        UUID assetId = foreignAsset.getId();
        ReportVersion version = makeVersion(jobId, List.of(assetId.toString()));
        String preexistingKey = "fx4-gen-" + RUN + "/preexisting.jpg";
        ByteArrayOutputStream jpegOut = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(10, 10, BufferedImage.TYPE_INT_RGB), "jpg", jpegOut);
        byte[] jpegBytes = jpegOut.toByteArray();
        storage.put(preexistingKey, jpegBytes, "image/jpeg");
        storageKeys.add(preexistingKey);
        derivatives.save(new EvidenceDerivative(workshopId(), version.getId(), assetId,
                "PUBLIC_FULL", preexistingKey, sha256(jpegBytes),
                "image/jpeg", jpegBytes.length, 10, 10));
        ReportGenerationJob job = makeJob(version);

        generationService.poll();

        ReportGenerationJob failedOrphan = reloadJob(orphanId);
        assertEquals("FAILED", failedOrphan.getStatus());
        assertTrue(failedOrphan.getLastError().contains("Report version is missing"),
                failedOrphan.getLastError());

        assertEquals("READY", reloadJob(job.getId()).getStatus(),
                "pre-existing derivative short-circuits the asset lookup");
        assertEquals(1, derivatives.findByReportVersionIdOrderByCreatedAtAsc(version.getId()).size());
    }

    @Test
    void missingReportFailsJob() throws Exception {
        // Reports are immutable (delete trigger); insert an orphan version
        // pointing at a non-existent report instead.
        UUID versionId = UUID.randomUUID();
        String zeros = "0".repeat(64);
        executeForeignKeysOff("""
                INSERT INTO report_versions
                    (id, report_id, workshop_id, version_no, report_number,
                     final_snapshot_hash, snapshot_json, snapshot_hash, finalized_at,
                     created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), 1, ?, UNHEX(?), ?, UNHEX(?),
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                versionId.toString(), UUID.randomUUID().toString(), workshopId().toString(),
                "RPT-FX4-" + RUN + "-ORPHAN", zeros, snapshotJson(List.of()), zeros);
        versionIds.add(versionId);
        ReportGenerationJob job = generationJobs.save(new ReportGenerationJob(versionId));
        jobIds.add(job.getId());

        generationService.poll();

        ReportGenerationJob failed = reloadJob(job.getId());
        assertEquals("FAILED", failed.getStatus());
        assertTrue(failed.getLastError().contains("Report is missing"), failed.getLastError());
    }

    @Test
    void retryReplacesExistingPdfArtifact() throws Exception {
        UUID jobId = seededJobId();
        ReportVersion version = makeVersion(jobId, List.of());
        ReportGenerationJob job = makeJob(version);
        generationService.poll();
        ReportArtifact first = artifacts.findByReportVersionIdAndKind(version.getId(), "PDF").orElseThrow();
        UUID artifactId = first.getId();
        storageKeys.add(first.getStorageKey());

        ReportGenerationJob retry = reloadJob(job.getId());
        retry.retry();
        generationJobs.save(retry);
        generationService.poll();

        ReportArtifact second = artifacts.findByReportVersionIdAndKind(version.getId(), "PDF").orElseThrow();
        assertEquals(artifactId, second.getId(), "second generation replaces the existing artifact");
        assertEquals(2, reloadJob(job.getId()).getAttempts());
    }

    private void deleteQuietly(String sql, String param) {
        try {
            executeForeignKeysOff(sql, param);
        } catch (RuntimeException ignored) {
        }
    }

    @AfterEach
    void cleanup() {
        for (String key : storageKeys) {
            try {
                storage.delete(key);
            } catch (RuntimeException ignored) {
            }
        }
        for (UUID id : jobIds) {
            deleteQuietly(
                    "DELETE FROM report_generation_jobs WHERE id = UNHEX(REPLACE(?, '-', ''))",
                    id.toString());
        }
        for (UUID id : versionIds) {
            deleteQuietly(
                    "DELETE FROM evidence_derivatives WHERE report_version_id = UNHEX(REPLACE(?, '-', ''))",
                    id.toString());
            deleteQuietly(
                    "DELETE FROM report_artifacts WHERE report_version_id = UNHEX(REPLACE(?, '-', ''))",
                    id.toString());
            deleteQuietly(
                    "DELETE FROM report_versions WHERE id = UNHEX(REPLACE(?, '-', ''))",
                    id.toString());
        }
        for (UUID id : reportIds) {
            deleteQuietly(
                    "DELETE FROM reports WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
        }
        for (UUID id : assetIds) {
            deleteQuietly(
                    "DELETE FROM evidence_assets WHERE id = UNHEX(REPLACE(?, '-', ''))",
                    id.toString());
        }
        for (UUID id : extraInspectionJobIds) {
            deleteQuietly(
                    "DELETE FROM inspection_jobs WHERE id = UNHEX(REPLACE(?, '-', ''))",
                    id.toString());
        }
        extraInspectionJobIds.clear();
        seededJobId = null;
    }
}
