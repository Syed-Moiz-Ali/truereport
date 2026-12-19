package com.truereport.compat;

import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobStore.ReportVersionRow;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.ReportDocumentDto;
import com.truereport.reports.api.PublicReportController;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.storage.ObjectStorage;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.servlet.ModelAndView;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * R5-01: historical regression pack for reports and documents. Rows written
 * before R1-01 (one PDF per document type), report snapshots written before
 * stages, and checklist pins written before v3 (translations/scoring) or
 * field roles still resolve through the current code.
 *
 * <h2>Matrix - step -&gt; test</h2>
 * <table border="1">
 *   <tr><th>§</th><th>Step</th><th>Where</th></tr>
 *   <tr><td>a</td><td>Old multi-type document rows still list and download; the per-type
 *       retry endpoint still serves historical rows</td>
 *       <td>{@link #oldMultiTypeDocumentRowsStillListDownloadAndRetry()}</td></tr>
 *   <tr><td>b</td><td>An old public report link still resolves 200 with content</td>
 *       <td>{@link #oldPublicReportLinkStillResolvesWithContent()}</td></tr>
 *   <tr><td>c</td><td>An old PDF regenerates from the stored snapshot (the pre-stage
 *       snapshot renders; the deterministic content hash is pinned in
 *       {@code HistoricalSnapshotFixtureTest})</td>
 *       <td>{@link #oldPublicReportLinkStillResolvesWithContent()} (real Chromium
 *       render) + {@code reports.HistoricalSnapshotFixtureTest} (stable HTML hash)</td></tr>
 *   <tr><td>d</td><td>A retired document type keeps its historical display name; a stored
 *       row whose type row is gone keeps serving by code (the workshop app falls back
 *       name -&gt; code, {@code report_previous_documents.dart})</td>
 *       <td>{@link #retiredOrMissingDocumentTypeNeverBreaksHistoricalRows()}</td></tr>
 * </table>
 *
 * <p>Runs on the real schema; every DB mutation is rolled back with the test
 * transaction. Stored objects are written under run-unique keys and deleted
 * afterwards.</p>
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
class HistoricalReportRegressionTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String TYPE_A = "R5A_" + RUN;
    private static final String TYPE_B = "R5B_" + RUN;
    private static final String TYPE_C = "R5C_" + RUN;
    private static final String MISSING_TYPE = "R5GONE_" + RUN;
    private static final String NAME_A = "Historical Diagnostics " + RUN;
    private static final String NAME_B = "Historical Battery Test " + RUN;
    private static final String NAME_C = "Historical Road Test " + RUN;

    private static final byte[] PDF_A = "%PDF-1.4 historical diagnostics".getBytes(StandardCharsets.US_ASCII);
    private static final byte[] PDF_B = "%PDF-1.4 historical battery".getBytes(StandardCharsets.US_ASCII);
    private static final byte[] PDF_C = "%PDF-1.4 historical road test".getBytes(StandardCharsets.US_ASCII);

    @Autowired private JdbcTemplate jdbc;
    @Autowired private WorkshopJobAdminService admin;
    @Autowired private PublicReportController publicController;
    @Autowired private PlatformJobStore jobs;
    @Autowired private PlatformJobTokenService tokens;
    @Autowired private PiiCipher pii;
    @Autowired private ObjectStorage storage;

    private final List<String> storageKeys = new ArrayList<>();

    private record Fixture(String jobId, String workshopId, String versionId, String token,
                           String snapshotJson) {
    }

    private Fixture seedHistoricalReport() {
        String templateVersionId = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String jobId = UUID.randomUUID().toString();
        String workshopId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_phone,
                 vehicle_vin, vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                 odometer_value, odometer_unit, transmission, fuel_type, consent_granted,
                 created_by, created_at, updated_at, organisation_id, approved_at, published_at)
                VALUES (?, ?, ?, 'PUBLISHED', 'APPROVED', 'PUBLISHED', ?, ?, ?, ?,
                        ?, 'Toyota', 'Land Cruiser', 2019, ?, 84500, 'KM', 'AUTOMATIC', 'PETROL',
                        TRUE, ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation',
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))
                """, jobId, workshopId, "R5-" + jobId.substring(0, 8), templateVersionId,
                UUID.randomUUID().toString(), pii.encrypt("Historical Customer"),
                pii.encrypt("+971500000096"), pii.encrypt("9BWZZZ377VT123458"),
                pii.encrypt("TEST"), UUID.randomUUID().toString());
        String snapshotJson = fixture("report-snapshot-pre-stage.json");
        String versionId = jobs.insertReportVersion(jobId, 1, snapshotJson,
                tokens.hash(snapshotJson), UUID.randomUUID().toString());
        String token = tokens.newToken();
        jobs.insertLink(jobId, versionId, tokens.hash(token), tokens.encrypt(token), true);
        return new Fixture(jobId, workshopId, versionId, token, snapshotJson);
    }

    private void insertType(String code, String name, int sortOrder, String status) {
        jdbc.update("""
                INSERT INTO platform_document_types
                    (id, code, name, status, is_required, sort_order, created_at, updated_at,
                     version)
                VALUES (?, ?, ?, ?, FALSE, ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """, UUID.randomUUID().toString(), code, name, status, sortOrder);
    }

    private String insertDocument(String versionId, String typeCode, byte[] bytes, String status) {
        String id = UUID.randomUUID().toString();
        String key = "r5-01-historical/" + RUN + "/" + typeCode + "-en.pdf";
        storage.put(key, bytes, "application/pdf");
        storageKeys.add(key);
        jdbc.update("""
                INSERT INTO platform_report_documents
                    (id, report_version_id, document_type_code, language, storage_key, mime,
                     bytes, status, generated_at, error, created_at, updated_at, version)
                VALUES (?, ?, ?, 'en', ?, 'application/pdf', ?, ?, UTC_TIMESTAMP(6), ?, 
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """, id, versionId, typeCode, key, bytes.length, status,
                "READY".equals(status) ? null : "historical render failed");
        return id;
    }

    private CurrentUser workshopAdmin(String workshopId) {
        return new CurrentUser(UUID.randomUUID(), "r5.admin@test", "WORKSHOP_ADMIN",
                UUID.fromString(workshopId), null);
    }

    private static ReportDocumentDto document(List<ReportDocumentDto> rows, String typeCode) {
        return rows.stream().filter(row -> typeCode.equals(row.documentTypeCode()))
                .findFirst().orElseThrow();
    }

    private String fixture(String name) {
        try (InputStream in = getClass().getResourceAsStream("/snapshots/" + name)) {
            assertNotNull(in, "missing fixture " + name);
            return new String(in.readAllBytes(), StandardCharsets.UTF_8);
        } catch (IOException exception) {
            throw new IllegalStateException(exception);
        }
    }

    @AfterEach
    void cleanupObjects() {
        for (String key : storageKeys) {
            try {
                storage.delete(key);
            } catch (RuntimeException ignored) {
                // Best effort: the DB transaction already rolled back.
            }
        }
    }

    // ------------------------------------------------------------------ a

    @Test
    void oldMultiTypeDocumentRowsStillListDownloadAndRetry() {
        Fixture fx = seedHistoricalReport();
        insertType(TYPE_A, NAME_A, 1, "ACTIVE");
        insertType(TYPE_B, NAME_B, 2, "ACTIVE");
        insertType(TYPE_C, NAME_C, 3, "RETIRED");
        String docA = insertDocument(fx.versionId(), TYPE_A, PDF_A, "READY");
        String docB = insertDocument(fx.versionId(), TYPE_B, PDF_B, "FAILED");
        String docC = insertDocument(fx.versionId(), TYPE_C, PDF_C, "READY");
        CurrentUser caller = workshopAdmin(fx.workshopId());

        List<ReportDocumentDto> rows = admin.documents(caller, fx.jobId());
        assertEquals(3, rows.size(), "every pre-R1-01 multi-type row is still listed");
        assertEquals(NAME_A, document(rows, TYPE_A).nameEn());
        assertEquals(NAME_B, document(rows, TYPE_B).nameEn());
        assertEquals(NAME_C, document(rows, TYPE_C).nameEn(),
                "a retired type keeps its historical display name");
        assertEquals("FAILED", document(rows, TYPE_B).status());

        assertArrayEquals(PDF_A, admin.documentContent(caller, fx.jobId(), docA).bytes());
        assertArrayEquals(PDF_B, admin.documentContent(caller, fx.jobId(), docB).bytes());
        assertArrayEquals(PDF_C, admin.documentContent(caller, fx.jobId(), docC).bytes());

        List<ReportDocumentDto> retried = admin.retryDocument(caller, fx.jobId(), TYPE_B);
        storageKeys.add("platform-reports/" + fx.jobId() + "/" + fx.versionId()
                + "/" + TYPE_B + "-en.pdf");
        assertEquals(1, retried.size());
        assertEquals(TYPE_B, retried.getFirst().documentTypeCode());
        assertEquals("READY", retried.getFirst().status(),
                "the per-type retry endpoint still serves historical rows");
        assertArrayEquals(PDF_A,
                admin.documentContent(caller, fx.jobId(), retried.getFirst().id()).bytes(),
                "regeneration from the same snapshot serves identical content");

        assertEquals(fx.snapshotJson(),
                jobs.latestReportVersion(fx.jobId()).orElseThrow().snapshotJson(),
                "regeneration never rewrites the stored snapshot");
    }

    // ------------------------------------------------------------------ b/c

    @Test
    void oldPublicReportLinkStillResolvesWithContent() {
        Fixture fx = seedHistoricalReport();

        MockHttpServletResponse response = new MockHttpServletResponse();
        ModelAndView view = publicController.page(fx.token(), null, response);

        assertEquals(200, response.getStatus(), "an old public link still resolves");
        assertEquals("report/public-report", view.getViewName());
        Map<?, ?> page = (Map<?, ?>) view.getModel().get("r");
        assertNotNull(page);
        assertEquals("R5-HIST-001", page.get("reportNumber"));
        assertTrue(page.get("categories").toString().contains("Brake pads"),
                "the stored categories are served");
        assertTrue(page.get("keyFindings").toString().contains("Brake pads"),
                "the stored key findings are served");

        ResponseEntity<byte[]> pdf = publicController.pdf(fx.token(), "en");
        assertEquals(200, pdf.getStatusCode().value(),
                "the old snapshot renders to a PDF");
        byte[] bytes = pdf.getBody();
        assertNotNull(bytes);
        assertTrue(bytes.length > 1000, "a real rendered PDF, not an empty body");
        assertEquals("%PDF-", new String(bytes, 0, 5, StandardCharsets.ISO_8859_1),
                "the renderer produced a PDF from the stored snapshot");

        ReportVersionRow version = jobs.latestReportVersion(fx.jobId()).orElseThrow();
        assertEquals(fx.snapshotJson(), version.snapshotJson(),
                "serving the old report never rewrites the stored snapshot");
        assertEquals(tokens.hash(fx.snapshotJson()), version.snapshotHash(),
                "the stored hash still matches the stored content");
    }

    // ------------------------------------------------------------------ d

    @Test
    void retiredOrMissingDocumentTypeNeverBreaksHistoricalRows() {
        Fixture fx = seedHistoricalReport();
        insertType(TYPE_A, NAME_A, 1, "RETIRED");
        insertType(TYPE_C, NAME_C, 3, "ACTIVE");
        insertDocument(fx.versionId(), TYPE_A, PDF_A, "READY");
        String goneId = insertDocument(fx.versionId(), MISSING_TYPE, PDF_C, "READY");
        CurrentUser caller = workshopAdmin(fx.workshopId());

        List<ReportDocumentDto> rows = admin.documents(caller, fx.jobId());
        assertEquals(NAME_A, document(rows, TYPE_A).nameEn(),
                "retiring the type (R4-01) keeps the historical name");
        ReportDocumentDto gone = document(rows, MISSING_TYPE);
        assertEquals(MISSING_TYPE, gone.documentTypeCode(),
                "the stored type code survives even without a type row");
        assertNull(gone.nameEn(),
                "no type row -> no name; the workshop app falls back to the code");
        assertArrayEquals(PDF_C, admin.documentContent(caller, fx.jobId(), goneId).bytes(),
                "content resolves by stored key, not by the type table");
    }
}
