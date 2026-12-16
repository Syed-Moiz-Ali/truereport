package com.truereport.reports;

import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.shared.security.PiiCipher;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FIX.3 / A-FF-01 follow-up: unknown public tokens answer 404; tokens that
 * identify a known link which was revoked, rotated away or expired answer
 * 410 (branded gone page for HTML, empty body for PDF). A fresh token on
 * the same job renders 200 again.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PublicLinkGoneTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private PlatformJobStore jobs;
    @Autowired
    private PlatformJobTokenService tokens;
    @Autowired
    private PiiCipher pii;

    @LocalServerPort
    private int port;

    private String jobId;
    private final List<String> linkIds = new ArrayList<>();

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private record HttpResult(int status, String body) {
    }

    private HttpResult getRaw(String path) {
        try {
            ResponseEntity<String> resp = client().get().uri(path)
                    .retrieve().toEntity(String.class);
            return new HttpResult(resp.getStatusCode().value(), resp.getBody());
        } catch (HttpStatusCodeException e) {
            return new HttpResult(e.getStatusCode().value(), e.getResponseBodyAsString());
        }
    }

    private String insertPublishedJob(String snapshotJson) {
        String templateVersion = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String workshopId = UUID.randomUUID().toString();
        String job = UUID.randomUUID().toString();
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
                workshopId,
                "GONE-" + job.substring(0, 8),
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("FX3 Owner"),
                pii.encrypt("+971500000099"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString());
        jobs.insertReportVersion(job, 1, snapshotJson, tokens.hash(snapshotJson),
                UUID.randomUUID().toString());
        return job;
    }

    private String latestReportVersionId(String job) {
        return jobs.latestReportVersion(job).orElseThrow().id();
    }

    // Minimal renderable snapshot (CI fresh DBs have no seeded report versions).
    private static final String MINIMAL_SNAPSHOT = """
            {"reportNumber":"FX3-1","reportVersion":1,"language":"en",
             "finalizedAt":"2026-01-01T00:00:00Z","publishedAt":"2026-01-01T00:00:00Z",
             "vehicle":{"make":"Toyota","model":"Yaris","year":2022,"vinMasked":"****3456",
                        "odometerValue":100,"odometerUnit":"KM","vehicleType":"CAR",
                        "transmission":"AUTOMATIC","fuelType":"PETROL"},
             "inspection":{"scope":"FULL","templateVersionNo":1,"dateTime":"2026-01-01T00:00:00Z"},
             "workshop":{"name":"FX3 Workshop","branch":null},
             "technician":{"displayName":"FX3 Technician"},
             "coverage":{"total":0,"applicable":0,"completed":0,"notApplicable":0,
                         "notChecked":0,"couldNotVerify":0},
             "summary":{"findingsCount":0,"safetyCriticalCount":0,"passedCount":0,"coveragePercent":100.0},
             "keyFindings":[],"categories":[],"notChecked":[],"limitations":[]}
            """;

    @Test
    void unknownIs404RevokedAndExpiredAre410NewTokenRenders() {
        String snapshot = MINIMAL_SNAPSHOT;
        jobId = insertPublishedJob(snapshot);
        String versionId = latestReportVersionId(jobId);

        String token1 = tokens.newToken();
        String link1 = jobs.insertLink(jobId, versionId, tokens.hash(token1),
                tokens.encrypt(token1), true);
        linkIds.add(link1);

        HttpResult active = getRaw("/r/" + token1);
        assertEquals(200, active.status(), active.body());

        HttpResult pdf = getRaw("/r/" + token1 + "/pdf");
        assertEquals(200, pdf.status(), pdf.body());

        HttpResult unknown = getRaw("/r/fx3-unknown-token-that-does-not-exist");
        assertEquals(404, unknown.status(), unknown.body());
        assertTrue(unknown.body() != null && unknown.body().contains("This link is unavailable"),
                unknown.body());

        // Revoked: known link -> 410 branded page; pdf stays bodyless.
        jdbc.update("UPDATE platform_public_links SET status = 'REVOKED' WHERE id = ?", link1);
        HttpResult revoked = getRaw("/r/" + token1);
        assertEquals(410, revoked.status(), revoked.body());
        assertTrue(revoked.body() != null
                        && revoked.body().contains("This report is no longer available")
                        && revoked.body().contains("Ask the workshop for a new link"),
                revoked.body());
        HttpResult revokedPdf = getRaw("/r/" + token1 + "/pdf");
        assertEquals(410, revokedPdf.status(), revokedPdf.body());
        assertTrue(revokedPdf.body() == null || revokedPdf.body().isBlank(),
                "410 pdf must be bodyless, got: " + revokedPdf.body());

        // Rotated: a fresh token on the same job renders again.
        String token2 = tokens.newToken();
        String link2 = jobs.insertLink(jobId, versionId, tokens.hash(token2),
                tokens.encrypt(token2), true);
        linkIds.add(link2);
        HttpResult rotated = getRaw("/r/" + token2);
        assertEquals(200, rotated.status(), rotated.body());

        // Expired: known token past expiry -> 410.
        jdbc.update("UPDATE platform_public_links "
                + "SET expires_at = DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 1 SECOND) WHERE id = ?", link2);
        HttpResult expired = getRaw("/r/" + token2);
        assertEquals(410, expired.status(), expired.body());
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                if (jobId != null) {
                    jdbc.update("DELETE FROM platform_public_links WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_report_versions WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
