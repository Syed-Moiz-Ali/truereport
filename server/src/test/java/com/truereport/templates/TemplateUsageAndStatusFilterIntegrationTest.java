package com.truereport.templates;

import com.truereport.shared.error.ApiException;
import com.truereport.templates.config.PlatformTemplateService;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateSummaryDto;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * TPL3-02 against the real schema: the platform template status filter spans
 * both axes (template DRAFT/ACTIVE/RETIRED and version
 * DRAFT/PENDING_APPROVAL/PUBLISHED/RETIRED, with PENDING_APPROVAL keeping its
 * original version-axis meaning) and the list/detail usage aggregate counts
 * the jobs pinned to the template's versions in one query.
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.review.gate=off",
})
class TemplateUsageAndStatusFilterIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private PlatformTemplateService templates;

    private final String templateId = UUID.randomUUID().toString();
    private final String versionId = UUID.randomUUID().toString();
    private final List<String> jobIds = new ArrayList<>();

    @AfterEach
    void cleanup() {
        for (String jobId : jobIds) {
            jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
        }
        jdbc.update("DELETE FROM platform_template_items WHERE template_version_id = ?", versionId);
        jdbc.update("DELETE FROM platform_template_categories WHERE template_version_id = ?", versionId);
        jdbc.update("UPDATE platform_templates SET current_published_version_id = NULL WHERE id = ?",
                templateId);
        jdbc.update("DELETE FROM platform_template_versions WHERE id = ?", versionId);
        jdbc.update("DELETE FROM platform_templates WHERE id = ?", templateId);
    }

    @Test
    void statusFilterSpansBothAxesAndUsageCountsPinnedJobs() {
        jdbc.update("""
                INSERT INTO platform_templates
                    (id, code, name, description, status, scope,
                     current_published_version_id, created_at, updated_at, version)
                VALUES (?, ?, ?, 'usage test', 'DRAFT', 'PLATFORM', NULL,
                        CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, templateId, "TPL3-" + RUN, "TPL3-02 Usage " + RUN);
        jdbc.update("""
                INSERT INTO platform_template_versions
                    (id, template_id, version_no, status, published_at, published_by,
                     created_at, updated_at)
                VALUES (?, ?, 1, 'DRAFT', NULL, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                """, versionId, templateId);

        // Template axis DRAFT and version axis DRAFT both match the draft row.
        assertTrue(ids(templates.list(false, "DRAFT")).contains(templateId));
        assertFalse(ids(templates.list(false, "PENDING_APPROVAL")).contains(templateId));

        // Version axis: PENDING_APPROVAL keeps its original meaning exactly.
        setVersionStatus("PENDING_APPROVAL");
        assertTrue(ids(templates.list(false, "PENDING_APPROVAL")).contains(templateId),
                "backward compatibility: status=PENDING_APPROVAL still filters the version axis");
        assertFalse(ids(templates.list(false, "PUBLISHED")).contains(templateId));

        // Template axis: ACTIVE is the template row's own status.
        jdbc.update("UPDATE platform_templates SET status = 'ACTIVE', current_published_version_id = ? WHERE id = ?",
                versionId, templateId);
        assertTrue(ids(templates.list(false, "ACTIVE")).contains(templateId));

        // Version axis: PUBLISHED (the pending filter stops matching now).
        setVersionStatus("PUBLISHED");
        assertFalse(ids(templates.list(false, "PENDING_APPROVAL")).contains(templateId),
                "the pending filter is gone once no version is pending");
        assertTrue(ids(templates.list(false, "PUBLISHED")).contains(templateId));
        assertTrue(ids(templates.list(true, "ACTIVE")).contains(templateId),
                "publishedOnly and the status filter compose");

        // Usage: no jobs yet -> explicit zero usage, never null.
        TemplateSummaryDto unused = templates.detail(templateId);
        assertEquals(0, unused.usage().jobCount());
        assertEquals(0, unused.usage().activeJobCount());
        assertFalse(unused.usage().inUse());
        assertNull(unused.usage().lastUsedAt());

        // Two pinned jobs -> two, both open -> in use.
        insertJob("DRAFT");
        insertJob("IN_PROGRESS");
        TemplateSummaryDto used = templates.detail(templateId);
        assertEquals(2, used.usage().jobCount(), "2 jobs pinned -> 2");
        assertEquals(2, used.usage().activeJobCount());
        assertTrue(used.usage().inUse());
        assertNotNull(used.usage().lastUsedAt());
        TemplateSummaryDto listed = templates.list(false, "PUBLISHED").stream()
                .filter(row -> templateId.equals(row.id())).findFirst().orElseThrow();
        assertEquals(2, listed.usage().jobCount(), "the list carries the same aggregate");

        // A decided job still counts as pinned but no longer as in use.
        insertJob("APPROVED");
        TemplateSummaryDto decided = templates.detail(templateId);
        assertEquals(3, decided.usage().jobCount());
        assertEquals(2, decided.usage().activeJobCount());
        assertTrue(decided.usage().inUse());

        jdbc.update("UPDATE platform_jobs SET status = 'CLOSED' WHERE template_version_id = ?", versionId);
        TemplateSummaryDto closed = templates.detail(templateId);
        assertEquals(3, closed.usage().jobCount());
        assertEquals(0, closed.usage().activeJobCount());
        assertFalse(closed.usage().inUse(), "no open job -> not in use");

        // Template axis RETIRED.
        jdbc.update("UPDATE platform_templates SET status = 'RETIRED' WHERE id = ?", templateId);
        jdbc.update("UPDATE platform_template_versions SET status = 'RETIRED' WHERE id = ?", versionId);
        assertTrue(ids(templates.list(false, "RETIRED")).contains(templateId));

        // Unknown value -> 400 listing the allowed set.
        ApiException invalid = assertThrows(ApiException.class,
                () -> templates.list(false, "NOT_A_STATUS"));
        assertEquals(400, invalid.status().value());
        assertEquals("INVALID_STATUS_FILTER", invalid.code());
        assertTrue(invalid.getMessage().contains("PENDING_APPROVAL"), invalid.getMessage());
    }

    private void setVersionStatus(String status) {
        jdbc.update("UPDATE platform_template_versions SET status = ? WHERE id = ?", status, versionId);
    }

    private List<String> ids(List<TemplateSummaryDto> rows) {
        return rows.stream().map(TemplateSummaryDto::id).toList();
    }

    private void insertJob(String status) {
        String jobId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                    (id, workshop_id, reference, status, review_status, publication_status,
                     template_version_id, customer_name, customer_phone, vehicle_vin,
                     vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                     odometer_value, odometer_unit, transmission, fuel_type, created_by,
                     organisation_id, created_at, updated_at)
                VALUES (?, ?, ?, ?, 'NOT_SUBMITTED', 'UNPUBLISHED', ?, 'Owner', '+971500000000',
                        '9BWZZZ377VT123456', 'Toyota', 'Yaris', 2022, 'TEST',
                        100, 'KM', 'AUTOMATIC', 'PETROL', ?, ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))
                """, jobId, UUID.randomUUID().toString(), "TPL3-" + RUN + "-" + jobId.substring(0, 8),
                status, versionId, UUID.randomUUID().toString(), UUID.randomUUID().toString());
        jobIds.add(jobId);
    }
}
