package com.truereport.jobs;

import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.PlatformJobStore.JobRow;
import com.truereport.shared.error.ApiException;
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
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * JC-01 rate limit: per user per rolling hour, default 20, overridable through
 * {@code truereport.jobs.create-rate-per-user-per-hour} (env
 * JOB_CREATE_RATE_PER_USER_PER_HOUR). This context uses 2 so the third create
 * is rejected with 429 JOB_CREATE_RATE_LIMITED. One test method only: the
 * limiter state is per Spring context and shared across methods.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.jobs.create-rate-per-user-per-hour=2",
})
class JobCreationRateLimitTest {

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
                    jdbc.update("DELETE FROM platform_job_assignments WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_job_status_history WHERE job_id = ?", jobId);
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

    private CreateJobRequest request() {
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
        String vin = ("JT2" + UUID.randomUUID().toString().replace("-", ""))
                .toUpperCase(Locale.ROOT).substring(0, 17);
        return new CreateJobRequest(
                templateVersionId, "Rate Limited", "+971500000013", null, vin,
                "Toyota", "Corolla", 2022, "JC01RATE", 12000, "KM", "AUTOMATIC", "PETROL",
                "en", null, null, true, null, null);
    }

    @Test
    void thirdCreateWithinTheConfiguredWindowIsRejected() {
        CurrentUser tech = technician();
        jobIds.add(creation.createTechnicianJob(tech, request()).id());
        jobIds.add(creation.createTechnicianJob(tech, request()).id());

        ApiException error = assertThrows(ApiException.class,
                () -> creation.createTechnicianJob(tech, request()));
        assertEquals(429, error.status().value());
        assertEquals("JOB_CREATE_RATE_LIMITED", error.code());
    }
}
