package com.truereport.technician;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.taxonomy.FieldRole;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import com.truereport.technician.api.TechnicianDtos.IssueFieldDto;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * R5-01 snapshot fixture pack, checklist pin half: a stored pin written by an
 * older schema still parses through the current code and is served unchanged.
 *
 * <h2>Matrix - fixture -&gt; test</h2>
 * <table border="1">
 *   <tr><th>Fixture</th><th>Shape</th><th>Expected</th></tr>
 *   <tr><td>{@code pin-v2-pre-v3.json}</td>
 *       <td>schemaVersion 2: no stages, no frozen translations, no scoring</td>
 *       <td>{@link #preV3PinParsesAndServesUnchanged()}</td></tr>
 *   <tr><td>{@code pin-v3-pre-field-role.json}</td>
 *       <td>schemaVersion 3 but issue-field rows without {@code fieldRole} (V192 later)</td>
 *       <td>{@link #preFieldRolePinServesNullRoleAndResolvesLegacyMapping()}</td></tr>
 *   <tr><td>{@code pin-v1-defensive.json}</td>
 *       <td>schemaVersion 1 - never written by shipped code (the payload started at v2)</td>
 *       <td>{@link #v1PinIsRejectedAsUnreadableAndNeverFallsBackToLiveConfig()}</td></tr>
 * </table>
 *
 * <p>Every mutation runs inside the rolled-back test transaction.</p>
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.review.gate=off",
        "truereport.billing.enforcement.enabled=false",
})
@Transactional
class HistoricalPinFixtureTest {

    private static final String TEMPLATE_VERSION_PLACEHOLDER = "__TEMPLATE_VERSION__";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private TechnicianInspectionService inspections;
    @Autowired
    private TechnicianStore store;
    @Autowired
    private PiiCipher pii;

    private record Job(String jobId, String workshopId, String technicianId,
                       String templateVersionId) {
    }

    private Job insertJob() {
        String templateVersionId = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String jobId = UUID.randomUUID().toString();
        String workshopId = UUID.randomUUID().toString();
        String technicianId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_phone,
                 vehicle_vin, vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                 odometer_value, odometer_unit, transmission, fuel_type, created_by,
                 created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'IN_PROGRESS', 'NOT_SUBMITTED', 'UNPUBLISHED', ?, ?, ?, ?,
                        ?, 'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', ?,
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """, jobId, workshopId, "R5-" + jobId.substring(0, 8),
                templateVersionId, technicianId, pii.encrypt("Owner"),
                pii.encrypt("+971500000097"), pii.encrypt("9BWZZZ377VT123457"),
                pii.encrypt("TEST"), technicianId);
        return new Job(jobId, workshopId, technicianId, templateVersionId);
    }

    private static String fixture(String name) {
        try (InputStream in = HistoricalPinFixtureTest.class
                .getResourceAsStream("/snapshots/" + name)) {
            if (in == null) {
                throw new IllegalStateException("missing fixture " + name);
            }
            return new String(in.readAllBytes(), StandardCharsets.UTF_8);
        } catch (IOException exception) {
            throw new IllegalStateException("Cannot read fixture " + name, exception);
        }
    }

    private static String sha256(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    private String pin(Job job, String fixture) {
        String json = fixture(fixture).replace(TEMPLATE_VERSION_PLACEHOLDER,
                job.templateVersionId());
        store.insertChecklist(job.jobId(), job.templateVersionId(), json, sha256(json));
        return json;
    }

    private CurrentUser technician(Job job) {
        return new CurrentUser(UUID.fromString(job.technicianId()), "r5.tech@test", "TECHNICIAN",
                UUID.fromString(job.workshopId()), null);
    }

    private String storedPin(String jobId) {
        return jdbc.queryForObject(
                "SELECT snapshot_json FROM platform_job_checklists WHERE job_id = ?",
                String.class, jobId);
    }

    private static IssueFieldDto field(ChecklistDto checklist, String fieldCode) {
        return checklist.items().getFirst().issueFields().stream()
                .filter(candidate -> fieldCode.equals(candidate.fieldCode()))
                .findFirst().orElseThrow();
    }

    @Test
    void preV3PinParsesAndServesUnchanged() {
        Job job = insertJob();
        String json = pin(job, "pin-v2-pre-v3.json");
        assertFalse(json.contains("\"translations\""), "v2 pin has no frozen translation set");
        assertFalse(json.contains("\"scoring\""), "v2 pin has no scoring section");
        assertFalse(json.contains("\"stages\""), "v2 pin is also pre-stage");

        ChecklistDto served = inspections.checklist(technician(job), job.jobId());

        assertEquals(sha256(json),
                served.pinned().snapshotHash(),
                "the served hash is the historical content hash");
        assertEquals("Brake pad thickness", served.items().getFirst().labelEn());
        assertEquals(json, storedPin(job.jobId()), "the stored pin is never rewritten");
    }

    @Test
    void preFieldRolePinServesNullRoleAndResolvesLegacyMapping() {
        Job job = insertJob();
        String json = pin(job, "pin-v3-pre-field-role.json");
        assertTrue(json.contains("\"schemaVersion\": 3"));
        assertFalse(json.contains("\"fieldRole\""), "the fixture predates V192 field roles");

        ChecklistDto served = inspections.checklist(technician(job), job.jobId());

        assertEquals(sha256(json),
                served.pinned().snapshotHash());
        IssueFieldDto measurement = field(served, "MEASUREMENT");
        assertNull(measurement.fieldRole(), "a pre-field-role pin carries no explicit role");
        assertEquals(FieldRole.MEASUREMENT,
                FieldRole.resolve(measurement.fieldRole(), measurement.fieldCode()),
                "the documented legacy code mapping resolves the role");
        assertNull(FieldRole.resolve(null, "R5_CUSTOM_FIELD"),
                "an unknown code without a role stays custom content");
        assertEquals(json, storedPin(job.jobId()), "the stored pin is never rewritten");
    }

    @Test
    void v1PinIsRejectedAsUnreadableAndNeverFallsBackToLiveConfig() {
        Job job = insertJob();
        String json = pin(job, "pin-v1-defensive.json");

        ApiException conflict = assertThrows(ApiException.class,
                () -> inspections.checklist(technician(job), job.jobId()));

        assertEquals("SNAPSHOT_PIN_CONFLICT", conflict.code(),
                "schemaVersion 1 is the documented hard conflict (M1-12), not a live fallback");
        assertEquals(json, storedPin(job.jobId()), "the unreadable pin is never rewritten");
    }
}
