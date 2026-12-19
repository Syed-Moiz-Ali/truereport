package com.truereport.reports;

import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.storage.ObjectStorage;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpHeaders;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * R2-02: the public report only lists DOCUMENT evidence the workshop shared,
 * and each listed document is fetched through its own short-lived signed link.
 * A valid signature can never widen to another job's document, a hidden
 * document, a tampered id or an expired window; a revoked public token answers
 * 410 like the other binary endpoints.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PublicDocumentSharingTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private PlatformJobStore jobs;
    @Autowired
    private PlatformJobTokenService tokens;
    @Autowired
    private PiiCipher pii;
    @Autowired
    private ObjectStorage storage;
    @Autowired
    private DocumentLinkSigner signer;

    @LocalServerPort
    private int port;

    private final List<String> jobIds = new ArrayList<>();
    private final List<String> linkIds = new ArrayList<>();
    private String itemVersionId;

    @BeforeEach
    void fixture() {
        itemVersionId = jdbc.queryForObject(
                "SELECT id FROM platform_item_versions LIMIT 1", String.class);
    }

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private record HttpResult(int status, String body) {
    }

    private record Binary(int status, String contentType, String disposition, byte[] body) {
    }

    private HttpResult getRaw(String path) {
        try {
            ResponseEntity<String> response = client().get().uri(path)
                    .retrieve().toEntity(String.class);
            return new HttpResult(response.getStatusCode().value(), response.getBody());
        } catch (HttpStatusCodeException exception) {
            return new HttpResult(exception.getStatusCode().value(),
                    exception.getResponseBodyAsString());
        }
    }

    private Binary getBinary(String path) {
        try {
            ResponseEntity<byte[]> response = client().get().uri(path)
                    .retrieve().toEntity(byte[].class);
            return new Binary(response.getStatusCode().value(),
                    response.getHeaders().getContentType() == null
                            ? null : response.getHeaders().getContentType().toString(),
                    response.getHeaders().getFirst(HttpHeaders.CONTENT_DISPOSITION),
                    response.getBody());
        } catch (HttpStatusCodeException exception) {
            return new Binary(exception.getStatusCode().value(), null, null, null);
        }
    }

    private String insertPublishedJob() {
        String templateVersion = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String job = UUID.randomUUID().toString();
        jobIds.add(job);
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_phone,
                 vehicle_vin, vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                 odometer_value, odometer_unit, transmission, fuel_type, consent_granted,
                 created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'PUBLISHED', 'APPROVED', 'PUBLISHED', ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', TRUE,
                        ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """,
                job,
                UUID.randomUUID().toString(),
                "R2-" + job.substring(0, 8),
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("R2 Owner"),
                pii.encrypt("+971500000098"),
                pii.encrypt("9BWZZZ377VT654321"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString());
        jobs.insertReportVersion(job, 1, MINIMAL_SNAPSHOT, tokens.hash(MINIMAL_SNAPSHOT),
                UUID.randomUUID().toString());
        return job;
    }

    private String insertDocument(String job, String mime, byte[] bytes, boolean visible) {
        String id = UUID.randomUUID().toString();
        String key = "test/r2-02/" + id;
        storage.put(key, bytes, mime);
        jdbc.update("""
                INSERT INTO platform_evidence_assets
                (id, job_id, item_version_id, item_code, type, status, storage_key, mime,
                 bytes, sha256, captured_at, capture_source, quality_status, created_at,
                 updated_at, customer_visible)
                VALUES (?, ?, ?, 'TEST', 'DOCUMENT', 'VERIFIED', ?, ?, ?, ?, UTC_TIMESTAMP(6),
                        'FILE', 'PENDING', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), ?)
                """,
                id, job, itemVersionId, key, mime, bytes.length, "d".repeat(64), visible);
        return id;
    }

    private String link(String job, String token) {
        String id = jobs.insertLink(job, jobs.latestReportVersion(job).orElseThrow().id(),
                tokens.hash(token), tokens.encrypt(token), true);
        linkIds.add(id);
        return id;
    }

    private static String signedUrl(String html, String documentId) {
        Matcher matcher = Pattern.compile(
                        "/r/[^\"]*?/documents/" + Pattern.quote(documentId)
                                + "\\?expires=\\d+&amp;sig=[A-Za-z0-9_-]+")
                .matcher(html);
        assertTrue(matcher.find(), "no signed link for " + documentId);
        return matcher.group().replace("&amp;", "&");
    }

    @Test
    void onlySharedDocumentsAreListedAndTheirSignedLinksServeTheRightBytes() {
        String job = insertPublishedJob();
        String token = tokens.newToken();
        String linkId = link(job, token);

        byte[] imageBytes = {1, 2, 3};
        byte[] pdfBytes = "%PDF-1.4 shared document".getBytes(StandardCharsets.US_ASCII);
        String image = insertDocument(job, "image/jpeg", imageBytes, true);
        String pdf = insertDocument(job, "application/pdf", pdfBytes, true);
        String hidden = insertDocument(job, "image/jpeg", new byte[]{9}, false);
        String otherJob = insertPublishedJob();
        String foreign = insertDocument(otherJob, "application/pdf", new byte[]{7}, true);

        HttpResult page = getRaw("/r/" + token);
        assertEquals(200, page.status(), page.body());
        assertTrue(page.body().contains("Supporting documents"), "shared documents surface");
        assertTrue(page.body().contains(image), "shared image is listed");
        assertTrue(page.body().contains(pdf), "shared pdf is listed");
        assertFalse(page.body().contains(hidden), "unshared documents are never listed");
        assertFalse(page.body().contains(foreign), "another job's documents are never listed");

        Binary imageGet = getBinary(signedUrl(page.body(), image));
        assertEquals(200, imageGet.status());
        assertEquals("image/jpeg", imageGet.contentType());
        assertNotNull(imageGet.disposition());
        assertTrue(imageGet.disposition().startsWith("inline"), imageGet.disposition());
        assertArrayEquals(imageBytes, imageGet.body());

        Binary pdfGet = getBinary(signedUrl(page.body(), pdf));
        assertEquals(200, pdfGet.status());
        assertEquals("application/pdf", pdfGet.contentType());
        assertTrue(pdfGet.disposition().startsWith("attachment"), pdfGet.disposition());
        assertArrayEquals(pdfBytes, pdfGet.body());

        String valid = signedUrl(page.body(), image);
        String tampered = valid.substring(0, valid.length() - 1)
                + (valid.endsWith("A") ? "B" : "A");
        assertEquals(404, getBinary(tampered).status(), "tampered signature");

        long past = Instant.now().minusSeconds(60).getEpochSecond();
        assertEquals(
                404,
                getBinary("/r/" + token + "/documents/" + image + "?expires=" + past
                        + "&sig=" + signer.sign(token, image, past)).status(),
                "expired window even with a mathematically valid signature");

        assertEquals(404, getBinary(signer.path(token, hidden)).status(),
                "a valid signature cannot reveal an unshared document");
        assertEquals(404, getBinary(signer.path(token, foreign)).status(),
                "a valid signature cannot cross into another job's document");
        assertEquals(404, getBinary("/r/" + token + "/documents/" + image
                + "?expires=nope&sig=nope").status(), "malformed query");

        jdbc.update("UPDATE platform_public_links SET status = 'REVOKED' WHERE id = ?", linkId);
        assertEquals(410, getBinary(signer.path(token, image)).status(),
                "a revoked public token answers 410 before any document is read");
    }

    // Minimal renderable snapshot (CI fresh DBs have no seeded report versions).
    private static final String MINIMAL_SNAPSHOT = """
            {"reportNumber":"R2-02-1","reportVersion":1,"language":"en",
             "finalizedAt":"2026-01-01T00:00:00Z","publishedAt":"2026-01-01T00:00:00Z",
             "vehicle":{"make":"Toyota","model":"Yaris","year":2022,"vinMasked":"****4321",
                        "odometerValue":100,"odometerUnit":"KM","vehicleType":"CAR",
                        "transmission":"AUTOMATIC","fuelType":"PETROL"},
             "inspection":{"scope":"FULL","templateVersionNo":1,"dateTime":"2026-01-01T00:00:00Z"},
             "workshop":{"name":"R2 Workshop","branch":null},
             "technician":{"displayName":"R2 Technician"},
             "coverage":{"total":0,"applicable":0,"completed":0,"notApplicable":0,
                         "notChecked":0,"couldNotVerify":0},
             "summary":{"findingsCount":0,"safetyCriticalCount":0,"passedCount":0,"coveragePercent":100.0},
             "keyFindings":[],"categories":[],"notChecked":[],"limitations":[]}
            """;

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String job : jobIds) {
                    jdbc.update("DELETE FROM platform_evidence_assets WHERE job_id = ?", job);
                    jdbc.update("DELETE FROM platform_public_links WHERE job_id = ?", job);
                    jdbc.update("DELETE FROM platform_report_versions WHERE job_id = ?", job);
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", job);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
