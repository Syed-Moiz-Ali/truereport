package com.truereport.billing;

import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.shared.security.PiiCipher;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopRepository;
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

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Decision #9 (M3-02): while an organisation's subscription is SUSPENDED,
 * an already-published public report link keeps rendering 200. The public
 * resolve path never consults billing - this test pins that by keeping the
 * suspension state live during the HTTP read.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.billing.enforcement.enabled=true",
})
class SuspensionPublicLinkTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private PlatformJobStore jobs;
    @Autowired
    private PlatformJobTokenService tokens;
    @Autowired
    private PiiCipher pii;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private WorkshopRepository workshops;
    @Autowired
    private SubscriptionService subscriptions;
    @Autowired
    private EntitlementService entitlements;

    @LocalServerPort
    private int port;

    private UUID organisationId;
    private UUID workshopId;
    private UUID subscriptionId;
    private String jobId;

    private record HttpResult(int status, String body) {
    }

    private HttpResult get(String path) {
        RestClient client = RestClient.builder().baseUrl("http://localhost:" + port).build();
        try {
            ResponseEntity<String> response =
                    client.get().uri(path).retrieve().toEntity(String.class);
            return new HttpResult(response.getStatusCode().value(), response.getBody());
        } catch (HttpStatusCodeException exception) {
            return new HttpResult(exception.getStatusCode().value(),
                    exception.getResponseBodyAsString());
        }
    }

    // Minimal renderable snapshot (same shape as PublicLinkGoneTest).
    private static final String MINIMAL_SNAPSHOT = """
            {"reportNumber":"M302-1","reportVersion":1,"language":"en",
             "finalizedAt":"2026-01-01T00:00:00Z","publishedAt":"2026-01-01T00:00:00Z",
             "vehicle":{"make":"Toyota","model":"Yaris","year":2022,"vinMasked":"****3456",
                        "odometerValue":100,"odometerUnit":"KM","vehicleType":"CAR",
                        "transmission":"AUTOMATIC","fuelType":"PETROL"},
             "inspection":{"scope":"FULL","templateVersionNo":1,"dateTime":"2026-01-01T00:00:00Z"},
             "workshop":{"name":"M302 Workshop","branch":null},
             "technician":{"displayName":"M302 Technician"},
             "coverage":{"total":0,"applicable":0,"completed":0,"notApplicable":0,
                         "notChecked":0,"couldNotVerify":0},
             "summary":{"findingsCount":0,"safetyCriticalCount":0,"passedCount":0,"coveragePercent":100.0},
             "keyFindings":[],"categories":[],"notChecked":[],"limitations":[]}
            """;

    @Test
    void suspendedSubscriptionKeepsTheExistingPublicLinkReadable() {
        Organisation organisation = organisations.save(new Organisation(
                "M302 Suspension Org " + UUID.randomUUID(),
                "m302-suspension-" + UUID.randomUUID()));
        organisationId = organisation.getId();
        Workshop workshop = new Workshop("M302 Suspension Branch");
        workshop.setOrganisationId(organisationId);
        workshopId = workshops.save(workshop).getId();
        Subscription subscription = subscriptions.startTrial(organisationId);
        subscriptionId = subscription.getId();
        jdbc.update("UPDATE subscriptions SET status = 'SUSPENDED' WHERE id = UUID_TO_BIN(?, 0)",
                subscriptionId.toString());
        assertTrue(entitlements.isSuspended(organisationId),
                "the fixture must really be suspended");

        String templateVersion = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        jobId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_phone,
                 vehicle_vin, vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                 odometer_value, odometer_unit, transmission, fuel_type, consent_granted,
                 created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'PUBLISHED', 'APPROVED', 'PUBLISHED', ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', TRUE,
                        ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), ?)
                """,
                jobId,
                workshopId.toString(),
                "M302-" + jobId.substring(0, 8),
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("M302 Owner"),
                pii.encrypt("+971500000099"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString(),
                organisationId.toString());
        String versionId = jobs.insertReportVersion(jobId, 1, MINIMAL_SNAPSHOT,
                tokens.hash(MINIMAL_SNAPSHOT), UUID.randomUUID().toString());
        String token = tokens.newToken();
        jobs.insertLink(jobId, versionId, tokens.hash(token), tokens.encrypt(token), true);

        HttpResult page = get("/r/" + token);
        assertEquals(200, page.status(), page.body());
        assertTrue(entitlements.isSuspended(organisationId),
                "suspension stays live during the public read");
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
                if (subscriptionId != null) {
                    jdbc.update("DELETE FROM subscription_events"
                            + " WHERE subscription_id = UUID_TO_BIN(?, 0)", subscriptionId.toString());
                    jdbc.update("DELETE FROM subscriptions WHERE id = UUID_TO_BIN(?, 0)",
                            subscriptionId.toString());
                }
                if (workshopId != null) {
                    jdbc.update("DELETE FROM workshops WHERE id = UUID_TO_BIN(?, 0)",
                            workshopId.toString());
                }
                if (organisationId != null) {
                    jdbc.update("DELETE FROM organisations WHERE id = UUID_TO_BIN(?, 0)",
                            organisationId.toString());
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
