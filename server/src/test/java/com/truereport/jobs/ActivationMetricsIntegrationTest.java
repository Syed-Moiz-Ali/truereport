package com.truereport.jobs;

import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.OrganisationService;
import com.truereport.tenancy.OrganisationService.ProvisionInput;
import io.micrometer.core.instrument.MeterRegistry;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.annotation.Transactional;

import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * M7-08 activation funnel counters at their real service points: the first
 * job of an organisation counts once (a fresh organisation is provisioned per
 * run, so the assertion is deterministic on the shared DB), and the first
 * published report counts once while a re-publication does not.
 *
 * <p>Rolled back after the test. The report-document renderer and the public
 * evidence copier are mocked because this test is about the counters, not the
 * PDF pipeline (their real paths are covered by JobSecurityIntegrationTest).
 * Micrometer counters are not transactional, so assertions compare deltas
 * around each action rather than absolute values.
 */
@SpringBootTest
@Transactional
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class ActivationMetricsIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = "Activation#Strong123";

    @MockitoBean
    private PlatformJobDocumentService documents;
    @MockitoBean
    private CleanEvidencePublicationService publicEvidence;

    @Autowired
    private OrganisationService organisations;
    @Autowired
    private WorkshopJobAdminService admin;
    @Autowired
    private PlatformJobStore store;
    @Autowired
    private PlatformJobTokenService tokens;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private MeterRegistry meters;

    private double count(String name, String... tags) {
        return meters.counter(name, tags).count();
    }

    private CreateJobRequest jobRequest(String templateId, String vin, String plate) {
        return new CreateJobRequest(templateId, "M708 Customer " + RUN, "+971501000099", null,
                vin, "Toyota", "Corolla", 2024, plate, 12000, "KM", "AUTOMATIC", "PETROL", "en",
                null, null, true, null, null);
    }

    private void markApproved(String jobId) {
        jdbc.update("UPDATE platform_jobs SET status='APPROVED', review_status='APPROVED', "
                + "consent_granted=TRUE WHERE id=?", jobId);
    }

    @Test
    void firstJobAndFirstPublicationCountOncePerOrganisation() {
        String email = "m708.owner." + RUN + "@truereport.test";
        var created = organisations.provision(new ProvisionInput(
                        "M708 Activation " + RUN, null, null, null, null,
                        "M708 Branch " + RUN, email, "M708 Owner", PASSWORD),
                null, null);
        UUID organisationId = created.organisation().id();
        UUID branchId = created.branch().id();
        byte[] ownerBytes = jdbc.queryForObject(
                "SELECT id FROM users WHERE email_normalized = ?", byte[].class, email);
        java.nio.ByteBuffer ownerBuffer = java.nio.ByteBuffer.wrap(ownerBytes);
        UUID ownerId = new UUID(ownerBuffer.getLong(), ownerBuffer.getLong());
        CurrentUser actor = new CurrentUser(ownerId, email, "WORKSHOP_ADMIN", branchId, null,
                organisationId, "WORKSHOP", "ORG_OWNER", Set.of(branchId));
        String templateId = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions WHERE status = 'PUBLISHED' LIMIT 1",
                String.class);

        double firstJobs = count("truereport.first.job.created", "source", "ADMIN");
        var job1 = admin.create(actor, jobRequest(templateId, "1HGBH41JXMN119191", "DXB-A7081"),
                null);
        assertEquals(firstJobs + 1, count("truereport.first.job.created", "source", "ADMIN"),
                "the first job of an organisation is counted");
        var job2 = admin.create(actor, jobRequest(templateId, "1HGBH41JXMN119192", "DXB-A7082"),
                null);
        assertEquals(firstJobs + 1, count("truereport.first.job.created", "source", "ADMIN"),
                "later jobs of the same organisation are not first jobs");

        double firstPublications = count("truereport.first.report.published");
        markApproved(job1.id());
        store.insertReportVersion(job1.id(), 1, "{}", tokens.hash("{}"), ownerId.toString());
        admin.publish(actor, job1.id(), null, null);
        assertEquals(firstPublications + 1, count("truereport.first.report.published"),
                "the first published report of an organisation is counted");

        markApproved(job2.id());
        store.insertReportVersion(job2.id(), 1, "{}", tokens.hash("{}"), ownerId.toString());
        admin.publish(actor, job2.id(), null, null);
        assertEquals(firstPublications + 1, count("truereport.first.report.published"),
                "a second published report is not a first publication");
    }
}
