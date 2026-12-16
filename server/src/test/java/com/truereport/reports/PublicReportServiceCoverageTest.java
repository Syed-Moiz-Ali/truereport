package com.truereport.reports;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.inspections.EvidenceAsset;
import com.truereport.inspections.EvidenceAssetRepository;
import com.truereport.inspections.InspectionFinalSnapshot;
import com.truereport.inspections.InspectionFinalSnapshotRepository;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.media.VehiclePhotoStore;
import com.truereport.reports.PublicReportService.Photo;
import com.truereport.reports.PublicReportService.Resolution;
import com.truereport.reports.PublicReportService.Status;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.RestClient;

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
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (reports): PublicReportService resolution states across the
 * modern (JPA) and clean (platform) link paths — blank/overlong/unknown
 * tokens, known non-ACTIVE modern links (GONE), generation-not-ready
 * (TEMPORARY), missing version/report fallbacks to the clean reader,
 * corrupt snapshots (UNAVAILABLE), derivative photo serving vs video
 * rejection on the modern path, the pdf-download flag vs renderForToken
 * bypass, vehicle hero photo serving, clean PENDING links, and the
 * Status -> HTTP mapping.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PublicReportServiceCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private DataSource dataSource;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private InspectionFinalSnapshotRepository finalSnapshots;
    @Autowired
    private PublicShareLinkRepository links;
    @Autowired
    private ReportRepository reports;
    @Autowired
    private ReportGenerationJobRepository generationJobs;
    @Autowired
    private EvidenceDerivativeRepository derivatives;
    @Autowired
    private EvidenceAssetRepository evidenceAssets;
    @Autowired
    private ReportGenerationService generationService;
    @Autowired
    private PublicReportService publicReports;
    @Autowired
    private ReportTokenService reportTokens;
    @Autowired
    private PlatformJobStore platformJobs;
    @Autowired
    private PlatformJobTokenService platformTokens;
    @Autowired
    private VehiclePhotoStore vehiclePhotos;
    @Autowired
    private PiiCipher pii;
    @Autowired
    private ObjectStorage storage;

    @LocalServerPort
    private int port;

    private final List<UUID> jobIds = new ArrayList<>();
    private final List<String> platformJobIds = new ArrayList<>();
    private final List<String> storageKeys = new ArrayList<>();
    private final List<String> vehiclePhotoIds = new ArrayList<>();

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private JsonNode read(String body) {
        try {
            return objectMapper.readTree(body);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private ResponseEntity<String> raw(String method, String path, String token, Object body) {
        var req = switch (method) {
            case "GET" -> client().get().uri(path);
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
            default -> throw new IllegalArgumentException(method);
        };
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        var spec = body == null ? req : ((RestClient.RequestBodySpec) req).body(body);
        return spec.retrieve().toEntity(String.class);
    }

    private JsonNode json(String method, String path, String token, Object body) {
        return read(raw(method, path, token, body).getBody());
    }

    private String tokenOf(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()))
                .get("accessToken").asText();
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

    private void deleteQuietly(String sql, String param) {
        try {
            executeForeignKeysOff(sql, param);
        } catch (RuntimeException ignored) {
        }
    }

    private static String dashed(String hex) {
        return hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-"
                + hex.substring(12, 16) + "-" + hex.substring(16, 20) + "-" + hex.substring(20);
    }

    private UUID workshopAId() {
        return UUID.fromString(dashed(jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class)));
    }

    private UUID userId(String email) {
        return UUID.fromString(dashed(jdbc.queryForObject(
                "SELECT HEX(id) FROM users WHERE email = ?", String.class, email)));
    }

    private static byte[] sha256(String text) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(text.getBytes(StandardCharsets.UTF_8));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private String finalSnapshotJson() {
        return """
                {"reference":"RPT-FX4P-%s","language":"en","finalizedAt":"2026-12-13T10:00:00Z",
                 "vehicleMake":"Toyota","vehicleModel":"Yaris","vehicleYear":2022,
                 "vehicleVin":"9BWZZZ377VT123456","odometerValue":100,"odometerUnit":"KM",
                 "vehicleType":"SEDAN","transmission":"AUTOMATIC","fuelType":"PETROL",
                 "scope":"FULL","templateVersionNo":1,"workshopName":"Workshop A",
                 "technicianName":"Tech A",
                 "items":[{"item":{"stableCode":"ITM-01","labelEn":"Brake pedal",
                                   "categoryLabelEn":"Brakes","safetyCritical":false},
                           "assessment":{"resultCode":"NO_ISSUE_OBSERVED"},"evidence":[]}]}
                """.formatted(RUN);
    }

    private UUID insertLegacyJob() {
        UUID jobId = UUID.randomUUID();
        jobIds.add(jobId);
        executeForeignKeysOff("""
                INSERT INTO inspection_jobs
                    (id, workshop_id, reference, status, template_version_id,
                     assigned_technician_id, created_by, customer_name,
                     vehicle_make, vehicle_model, scope, created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), ?, 'FINALIZED',
                        UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), ?, 'Toyota', 'Yaris', 'FULL',
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                jobId.toString(), workshopAId().toString(),
                "FX4P" + RUN + jobId.toString().substring(0, 6).toUpperCase(),
                UUID.randomUUID().toString(), userId("tech.a@truereport.test").toString(),
                userId("admin.a@truereport.test").toString(), pii.encrypt("FX4 Owner"));
        String json = finalSnapshotJson();
        finalSnapshots.save(new InspectionFinalSnapshot(workshopAId(), jobId, json, sha256(json)));
        return jobId;
    }

    /** Creates report+version+generation job+pending link via the admin read. */
    private UUID createModernReport(String wsA, UUID jobId) {
        json("GET", "/api/v1/workshop/jobs/" + jobId + "/report", wsA, null);
        String hex = jdbc.queryForObject("""
                SELECT HEX(v.id) FROM report_versions v
                JOIN reports r ON r.id = v.report_id WHERE r.job_id = UNHEX(REPLACE(?, '-', ''))
                """, String.class, jobId.toString());
        return UUID.fromString(dashed(hex));
    }

    private PublicShareLink activateLink(UUID versionId, String plainToken) {
        PublicShareLink link = links.findFirstByReportVersionIdOrderByCreatedAtDesc(versionId)
                .orElseThrow();
        link.activate(reportTokens.hash(plainToken), LocalDateTime.now());
        return links.save(link);
    }

    private byte[] jpegBytes() throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(12, 8, BufferedImage.TYPE_INT_RGB), "jpg", out);
        return out.toByteArray();
    }

    @Test
    void tokenValidationAndStatusMapping() {
        assertEquals(Status.UNAVAILABLE, publicReports.resolve(null, "en").status());
        assertEquals(Status.UNAVAILABLE, publicReports.resolve("", "en").status());
        assertEquals(Status.UNAVAILABLE, publicReports.resolve("  ", "en").status());
        assertEquals(Status.UNAVAILABLE, publicReports.resolve("x".repeat(201), "en").status());
        assertEquals(Status.UNAVAILABLE,
                publicReports.resolve("fx4-unknown-" + RUN, "en").status());
        assertEquals(HttpStatus.OK, PublicReportService.statusFor(Status.ACTIVE));
        assertEquals(HttpStatus.SERVICE_UNAVAILABLE, PublicReportService.statusFor(Status.TEMPORARY));
        assertEquals(HttpStatus.NOT_FOUND, PublicReportService.statusFor(Status.UNAVAILABLE));
        assertEquals(HttpStatus.GONE, PublicReportService.statusFor(Status.GONE));
        assertTrue(publicReports.photo("fx4-unknown-" + RUN, UUID.randomUUID()).isEmpty());
        assertTrue(publicReports.video("fx4-unknown-" + RUN, UUID.randomUUID()).isEmpty());
        assertTrue(publicReports.vehiclePhoto("fx4-unknown-" + RUN).isEmpty());
        assertTrue(publicReports.pdf("fx4-unknown-" + RUN).isEmpty());
        assertTrue(publicReports.renderForToken("fx4-unknown-" + RUN).isEmpty());
    }

    @Test
    void modernLinkStatesPhotoPdfAndVehicleHero() throws Exception {
        String wsA = tokenOf("admin.a@truereport.test");
        UUID jobId = insertLegacyJob();
        UUID versionId = createModernReport(wsA, jobId);
        String token = "fx4-modern-" + RUN;

        // Unbound (PENDING_CONSENT, no token hash yet) resolves UNAVAILABLE.
        assertEquals(Status.UNAVAILABLE, publicReports.resolve(token, "en").status());

        PublicShareLink link = activateLink(versionId, token);

        // Generation not READY yet -> TEMPORARY.
        assertEquals(Status.TEMPORARY, publicReports.resolve(token, "en").status());

        generationService.poll();
        Resolution active = publicReports.resolve(token, "en");
        assertEquals(Status.ACTIVE, active.status());
        assertEquals("FX4 Owner", active.resolved().customerName());
        assertEquals(jobId.toString(), active.resolved().jobId());
        assertTrue(publicReports.vehiclePhoto(token).isEmpty(), "no hero photo stored yet");

        // Derivative photo serving (modern) + video rejection.
        byte[] jpeg = jpegBytes();
        String derivativeKey = "fx4-pub-" + RUN + "/derivative.jpg";
        storage.put(derivativeKey, jpeg, "image/jpeg");
        storageKeys.add(derivativeKey);
        EvidenceAsset asset = evidenceAssets.save(new EvidenceAsset(
                UUID.randomUUID(), workshopAId(), jobId, UUID.randomUUID(), UUID.randomUUID(),
                derivativeKey, sha256(derivativeKey), "image/jpeg", jpeg.length,
                LocalDateTime.now(), userId("tech.a@truereport.test")));
        EvidenceDerivative derivative = derivatives.save(new EvidenceDerivative(
                workshopAId(), versionId, asset.getId(), "PUBLIC_FULL", derivativeKey,
                sha256(derivativeKey), "image/jpeg", jpeg.length, 12, 8));
        Optional<Photo> photo = publicReports.photo(token, derivative.getId());
        assertTrue(photo.isPresent());
        assertArrayEquals(jpeg, photo.get().bytes());
        assertEquals("image/jpeg", photo.get().mime());
        assertTrue(publicReports.photo(token, UUID.randomUUID()).isEmpty(), "unknown derivative");
        assertTrue(publicReports.video(token, derivative.getId()).isEmpty(),
                "video serving is clean-path only");

        // PDF flag gates /pdf but renderForToken bypasses it.
        assertTrue(publicReports.pdf(token, "en").isEmpty(), "pdf downloads disabled by default");
        Optional<byte[]> rendered = publicReports.renderForToken(token);
        assertTrue(rendered.isPresent() && rendered.get()[0] == '%', "renderForToken bypasses flag");
        link.setPdfDownloadEnabled(true);
        links.save(link);
        Optional<byte[]> pdf = publicReports.pdf(token);
        assertTrue(pdf.isPresent() && pdf.get().length > 4 && pdf.get()[0] == '%', "public pdf renders");

        // Vehicle hero photo: store + mark ready -> served + linked from page.
        byte[] hero = jpegBytes();
        String heroKey = "fx4-pub-" + RUN + "/hero.jpg";
        storage.put(heroKey, hero, "image/jpeg");
        storageKeys.add(heroKey);
        String photoId = UUID.randomUUID().toString();
        vehiclePhotoIds.add(photoId);
        insertPlatformJobWithId(jobId);
        vehiclePhotos.insert(photoId, jobId.toString(), "image/jpeg", hero.length,
                HexFormat.of().formatHex(sha256(heroKey)), LocalDateTime.now(), "TEST",
                userId("tech.a@truereport.test").toString(), heroKey);
        vehiclePhotos.markReady(photoId);
        Optional<Photo> heroPhoto = publicReports.vehiclePhoto(token);
        assertTrue(heroPhoto.isPresent());
        assertArrayEquals(hero, heroPhoto.get().bytes());
        Resolution withHero = publicReports.resolve(token, "en");
        assertTrue(withHero.resolved().page().toString().contains("/vehicle-photo"),
                "hero photo url advertised once a ready photo exists");
    }

    @Test
    void modernFallbacksMissingVersionReportAndCorruptSnapshot() throws Exception {
        String wsA = tokenOf("admin.a@truereport.test");

        // Corrupt snapshot -> UNAVAILABLE via the guarded build. Versions are
        // trigger-immutable, so the corrupt row is inserted directly.
        UUID corruptJob = insertLegacyJob();
        Report corruptReport = reports.save(new Report(workshopAId(), corruptJob));
        UUID corruptVersion = UUID.randomUUID();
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
                corruptVersion.toString(), corruptReport.getId().toString(),
                workshopAId().toString(), "RPT-FX4-C" + RUN, zeros, "not json", zeros);
        generationJobs.save(new ReportGenerationJob(corruptVersion));
        executeForeignKeysOff("UPDATE report_generation_jobs SET status = 'READY' "
                        + "WHERE report_version_id = UNHEX(REPLACE(?, '-', ''))",
                corruptVersion.toString());
        String corruptToken = "fx4-corrupt-" + RUN;
        PublicShareLink corruptLink = links.save(new PublicShareLink(workshopAId(), corruptVersion));
        corruptLink.activate(reportTokens.hash(corruptToken), LocalDateTime.now());
        corruptLink = links.save(corruptLink);
        assertEquals(Status.UNAVAILABLE, publicReports.resolve(corruptToken, "en").status());

        // Known-but-revoked modern link is GONE, distinct from unknown tokens.
        corruptLink.revoke(userId("admin.a@truereport.test"), "PRIVACY", "fx4", LocalDateTime.now());
        links.save(corruptLink);
        assertEquals(Status.GONE, publicReports.resolve(corruptToken, "en").status());

        // Link points at a version that does not exist -> clean fallback -> UNAVAILABLE.
        UUID ghostVersion = UUID.randomUUID();
        jobIds.add(ghostVersion); // cleanup deletes the link by version id
        executeForeignKeysOff("""
                INSERT INTO public_share_links
                    (id, workshop_id, report_version_id, status, token_hash, activated_at,
                     pdf_download_enabled, created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), 'ACTIVE', UNHEX(?), UTC_TIMESTAMP(6),
                        FALSE, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                UUID.randomUUID().toString(), workshopAId().toString(), ghostVersion.toString(),
                HexFormat.of().formatHex(reportTokens.hash("fx4-ghost-" + RUN)));
        assertEquals(Status.UNAVAILABLE,
                publicReports.resolve("fx4-ghost-" + RUN, "en").status());

        // Link -> version whose report row does not exist -> same fallback.
        UUID missingReportVersion = UUID.randomUUID();
        executeForeignKeysOff("""
                INSERT INTO report_versions
                    (id, report_id, workshop_id, version_no, report_number,
                     final_snapshot_hash, snapshot_json, snapshot_hash, finalized_at,
                     created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), 1, ?, UNHEX(?), ?, UNHEX(?),
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                missingReportVersion.toString(), UUID.randomUUID().toString(),
                workshopAId().toString(), "RPT-FX4-O" + RUN, zeros, finalSnapshotJson(), zeros);
        PublicShareLink orphanLink = links.save(new PublicShareLink(workshopAId(), missingReportVersion));
        orphanLink.activate(reportTokens.hash("fx4-noreport-" + RUN), LocalDateTime.now());
        links.save(orphanLink);
        jobIds.add(missingReportVersion); // cleanup deletes by version id below
        assertEquals(Status.UNAVAILABLE,
                publicReports.resolve("fx4-noreport-" + RUN, "en").status());
    }

    private String platformSnapshotJson() throws Exception {
        ReportSnapshot.ItemSnapshot item = new ReportSnapshot.ItemSnapshot(
                "ITM-01", "Brake pedal", "", "Press pedal", "", "Brake pedal", "Press pedal",
                "Min 10mm", "NO_ISSUE_OBSERVED", "", "", "", "", "",
                List.of(), List.of(), null, "");
        ReportSnapshot snapshot = new ReportSnapshot(
                "RPT-FX4P-" + RUN, 1, "2026-12-13T10:00:00Z", "2026-12-13T10:00:00Z",
                new ReportSnapshot.Vehicle("Toyota", "Yaris", 2022, "****3456", 100, "KM",
                        "SEDAN", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 1, "2026-12-13T10:00:00Z"),
                new ReportSnapshot.Workshop("Workshop A", "Main"),
                new ReportSnapshot.Technician("Tech A"),
                null,
                new ReportSnapshot.Coverage(1, 1, 1, 0, 0, 0),
                new ReportSnapshot.Summary(0, 0, 1, 100.0),
                100, "A", false, null,
                List.of(),
                List.of(new ReportSnapshot.Category("Brakes", "", "Brakes", List.of(item))),
                List.of(),
                List.of("limitation"), "disclaimer", "hash", "en");
        return objectMapper.writeValueAsString(snapshot);
    }

    private void insertPlatformJobWithId(UUID jobId) {
        String templateVersion = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_email,
                 customer_phone, vehicle_vin, vehicle_make, vehicle_model, vehicle_year,
                 vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type,
                 consent_granted, created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'PUBLISHED', 'APPROVED', 'PUBLISHED', ?, ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', TRUE,
                        ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """,
                jobId.toString(),
                workshopAId().toString(),
                "FX4HERO" + RUN,
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("Public Owner"),
                pii.encrypt("allowed@truereport.test"),
                pii.encrypt("+971500000001"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString());
        platformJobIds.add(jobId.toString());
    }

    private String insertPlatformJob(String suffix) {
        String workshopHex = jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class);
        String workshopUuid = dashed(workshopHex);
        String templateVersion = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String job = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_email,
                 customer_phone, vehicle_vin, vehicle_make, vehicle_model, vehicle_year,
                 vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type,
                 consent_granted, created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'PUBLISHED', 'APPROVED', 'PUBLISHED', ?, ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', TRUE,
                        ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """,
                job,
                workshopUuid,
                "FX4PUB" + suffix + RUN,
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("Public Owner"),
                pii.encrypt("allowed@truereport.test"),
                pii.encrypt("+971500000001"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString());
        platformJobIds.add(job);
        return job;
    }

    @Test
    void cleanPendingLinkIsTemporaryAndCorruptCleanSnapshotUnavailable() throws Exception {
        // PENDING clean link -> TEMPORARY (503), distinct from GONE.
        String pendingJob = insertPlatformJob("-PEND");
        String versionJson = platformSnapshotJson();
        String pendingVersion = platformJobs.insertReportVersion(
                pendingJob, 1, versionJson, platformTokens.hash(versionJson),
                UUID.randomUUID().toString());
        String pendingToken = platformTokens.newToken();
        platformJobs.insertLink(pendingJob, pendingVersion, platformTokens.hash(pendingToken),
                platformTokens.encrypt(pendingToken), true);
        jdbc.update("UPDATE platform_public_links SET status = 'PENDING' WHERE job_id = ?",
                pendingJob);
        assertEquals(Status.TEMPORARY, publicReports.resolve(pendingToken, "en").status());

        // ACTIVE clean link whose stored snapshot cannot become a page -> UNAVAILABLE.
        String corruptJob = insertPlatformJob("-CORR");
        String corruptJson = "{\"bogus\":true}";
        String corruptVersion = platformJobs.insertReportVersion(
                corruptJob, 1, corruptJson, platformTokens.hash(corruptJson),
                UUID.randomUUID().toString());
        String corruptToken = platformTokens.newToken();
        platformJobs.insertLink(corruptJob, corruptVersion, platformTokens.hash(corruptToken),
                platformTokens.encrypt(corruptToken), true);
        assertEquals(Status.UNAVAILABLE, publicReports.resolve(corruptToken, "en").status());
    }

    @AfterEach
    void cleanup() {
        for (String key : storageKeys) {
            try {
                storage.delete(key);
            } catch (RuntimeException ignored) {
            }
        }
        for (String photoId : vehiclePhotoIds) {
            try {
                vehiclePhotos.delete(photoId);
            } catch (RuntimeException ignored) {
            }
        }
        for (UUID jobId : jobIds) {
            String key = jobId.toString();
            String[] statements = {
                    "DELETE FROM report_artifacts WHERE report_version_id IN "
                            + "(SELECT v.id FROM report_versions v JOIN reports r ON r.id = v.report_id "
                            + "WHERE r.job_id = UNHEX(REPLACE(?, '-', '')))",
                    "DELETE FROM evidence_derivatives WHERE report_version_id IN "
                            + "(SELECT v.id FROM report_versions v JOIN reports r ON r.id = v.report_id "
                            + "WHERE r.job_id = UNHEX(REPLACE(?, '-', '')))",
                    "DELETE FROM public_share_links WHERE report_version_id IN "
                            + "(SELECT v.id FROM report_versions v JOIN reports r ON r.id = v.report_id "
                            + "WHERE r.job_id = UNHEX(REPLACE(?, '-', '')))",
                    "DELETE FROM report_generation_jobs WHERE report_version_id IN "
                            + "(SELECT v.id FROM report_versions v JOIN reports r ON r.id = v.report_id "
                            + "WHERE r.job_id = UNHEX(REPLACE(?, '-', '')))",
                    "DELETE FROM report_versions WHERE report_id IN "
                            + "(SELECT id FROM reports WHERE job_id = UNHEX(REPLACE(?, '-', '')))",
                    "DELETE FROM reports WHERE job_id = UNHEX(REPLACE(?, '-', ''))",
                    "DELETE FROM inspection_final_snapshots WHERE job_id = UNHEX(REPLACE(?, '-', ''))",
                    "DELETE FROM inspection_jobs WHERE id = UNHEX(REPLACE(?, '-', ''))",
                    "DELETE FROM evidence_assets WHERE job_id = UNHEX(REPLACE(?, '-', ''))",
                    "DELETE FROM public_share_links WHERE report_version_id = UNHEX(REPLACE(?, '-', ''))",
                    "DELETE FROM report_versions WHERE id = UNHEX(REPLACE(?, '-', ''))",
            };
            for (String sql : statements) {
                deleteQuietly(sql, key);
            }
        }
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String pid : platformJobIds) {
                    jdbc.update("DELETE FROM platform_public_links WHERE job_id = ?", pid);
                    jdbc.update("DELETE FROM platform_report_versions WHERE job_id = ?", pid);
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", pid);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
