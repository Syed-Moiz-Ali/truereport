package com.truereport.jobs;

import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.PlatformJobStore.JobRow;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.security.CurrentUser;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * JC-01 technician branch of the shared creation core: called directly on
 * {@link JobCreationService} (the POST /technician/jobs endpoint is JC-02).
 * Asserts source=TECHNICIAN, forced self-assignment with an ACCEPTED init,
 * required consent, and the audit payload source field.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class JobCreationTechnicianCoreTest {

    @Autowired
    private JobCreationService creation;
    @Autowired
    private JdbcTemplate jdbc;

    private final List<String> jobIds = new ArrayList<>();
    private String templateVersionId;
    private Boolean templateSelfServiceOriginal;

    @AfterEach
    void cleanUp() {
        if (templateVersionId != null) {
            jdbc.update(
                    "UPDATE platform_template_versions SET self_service_enabled = ? WHERE id = ?",
                    templateSelfServiceOriginal, templateVersionId);
        }
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    for (String table : List.of(
                            "platform_job_assignments", "platform_job_status_history",
                            "platform_notifications")) {
                        try {
                            jdbc.update("DELETE FROM " + table + " WHERE job_id = ?", jobId);
                        } catch (RuntimeException ignored) {
                        }
                    }
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }

    private static UUID toUuid(Object value) {
        if (value instanceof byte[] bytes) {
            java.nio.ByteBuffer bb = java.nio.ByteBuffer.wrap(bytes);
            return new UUID(bb.getLong(), bb.getLong());
        }
        return UUID.fromString(String.valueOf(value));
    }

    private CurrentUser technician() {
        Object wid = jdbc.queryForObject(
                "SELECT id FROM workshops WHERE name = 'Workshop A'", Object.class);
        Object uid = jdbc.queryForObject(
                "SELECT id FROM users WHERE email_normalized = 'tech.a@truereport.test'",
                Object.class);
        Object oid = jdbc.queryForObject(
                "SELECT organisation_id FROM workshops WHERE id = ?", Object.class, wid);
        String email = jdbc.queryForObject(
                "SELECT email FROM users WHERE id = ?", String.class, uid);
        UUID workshopId = toUuid(wid);
        return new CurrentUser(toUuid(uid), email, "TECHNICIAN", workshopId, UUID.randomUUID(),
                toUuid(oid), "WORKSHOP", null, Set.of(workshopId));
    }

    private String templateVersionId() {
        if (templateVersionId == null) {
            templateVersionId = jdbc.queryForObject(
                    "SELECT id FROM platform_template_versions WHERE status = 'PUBLISHED' LIMIT 1",
                    String.class);
            templateSelfServiceOriginal = jdbc.queryForObject(
                    "SELECT self_service_enabled FROM platform_template_versions WHERE id = ?",
                    Boolean.class, templateVersionId);
            jdbc.update(
                    "UPDATE platform_template_versions SET self_service_enabled = TRUE WHERE id = ?",
                    templateVersionId);
        }
        return templateVersionId;
    }

    private static String uniqueVin() {
        return ("JT2" + UUID.randomUUID().toString().replace("-", ""))
                .toUpperCase(Locale.ROOT).substring(0, 17);
    }

    private CreateJobRequest validRequest() {
        return new CreateJobRequest(
                templateVersionId(), "Tech Created", "+971500000010", "tech-created@truereport.test",
                uniqueVin(), "Toyota", "Corolla", 2022, "JC01PLATE", 32100, "KM",
                "AUTOMATIC", "PETROL", "en", null, null, true, null, null);
    }

    @Test
    void technicianCreateIsSelfAssignedAcceptedAndSourced() {
        CurrentUser tech = technician();
        JobRow row = creation.createTechnicianJob(tech, validRequest());
        jobIds.add(row.id());

        assertEquals("TECHNICIAN", row.source());
        assertEquals(tech.userId().toString(), row.assignedTechnicianId());
        assertEquals(tech.userId().toString(), row.createdBy());
        assertEquals("ASSIGNED", row.status());
        assertEquals("ACCEPTED", jdbc.queryForObject(
                "SELECT assignment_status FROM platform_jobs WHERE id = ?", String.class, row.id()));
        assertEquals("ACCEPTED", jdbc.queryForObject(
                "SELECT status FROM platform_job_assignments WHERE job_id = ?", String.class,
                row.id()));
        assertNotNull(jdbc.queryForObject(
                "SELECT id FROM platform_job_status_history WHERE job_id = ?", String.class,
                row.id()));
        String audit = jdbc.queryForObject(
                "SELECT after_json FROM platform_audit_events WHERE entity_type = 'JOB'"
                        + " AND entity_id = ? AND action_code = 'JOB_CREATED'",
                String.class, row.id());
        assertTrue(audit.contains("\"source\":\"TECHNICIAN\""), audit);
    }

    @Test
    void technicianCreateWithoutConsentIsRejected() {
        CreateJobRequest request = new CreateJobRequest(
                templateVersionId(), "No Consent", "+971500000011", null, uniqueVin(),
                "Toyota", "Yaris", 2021, "JC01NOCONSENT", 1000, "KM", "MANUAL", "PETROL",
                "en", null, null, false, null, null);
        ApiException error = assertThrows(ApiException.class,
                () -> creation.createTechnicianJob(technician(), request));
        assertEquals(422, error.status().value());
        assertEquals("JOB_VALIDATION_FAILED", error.code());
        assertTrue(error.issues().stream().map(FieldIssue::field)
                .anyMatch("consentGranted"::equals), error.issues().toString());
    }

    @Test
    void technicianCannotSpoofTheAssignee() {
        CreateJobRequest request = new CreateJobRequest(
                templateVersionId(), "Spoof", "+971500000012", null, uniqueVin(),
                "Toyota", "Yaris", 2021, "JC01SPOOF", 1000, "KM", "MANUAL", "PETROL",
                "en", null, UUID.randomUUID().toString(), true, null, null);
        ApiException error = assertThrows(ApiException.class,
                () -> creation.createTechnicianJob(technician(), request));
        assertEquals(400, error.status().value());
        assertEquals("ASSIGNEE_FORCED", error.code());
    }
}
