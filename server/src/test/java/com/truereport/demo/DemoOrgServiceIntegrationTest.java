package com.truereport.demo;

import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.AuthService;
import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.OrganisationService;
import com.truereport.tenancy.OrganisationService.ProvisionInput;
import io.micrometer.core.instrument.MeterRegistry;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;

import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M7-04 end-to-end on real MySQL: the demo tenant is provisioned with the
 * is_demo flag, users, template and jobs across states (including an approved
 * report version), refresh is idempotent, it wipes only demo rows (a second
 * organisation keeps its job), the demo tenant is meter-exempt and the demo
 * credentials are the configured password. Rolled back after each test.
 */
@SpringBootTest
@Transactional
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class DemoOrgServiceIntegrationTest {

    /** Test-only fixture; the shipped demo password is env-only (DEMO_SEED_PASSWORD). */
    private static final String DEMO_PASSWORD = "Truereport#Demo123";
    private static final String OTHER_PASSWORD = "Truereport#Test123";
    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @DynamicPropertySource
    static void demoProperties(DynamicPropertyRegistry registry) {
        registry.add("truereport.demo.slug", () -> "demo-qa-" + RUN);
        registry.add("truereport.demo.password", () -> DEMO_PASSWORD);
        registry.add("truereport.demo.admin-email", () -> "demo.qa.admin." + RUN + "@demo.test");
        registry.add("truereport.demo.technician-email", () -> "demo.qa.tech." + RUN + "@demo.test");
    }

    @Autowired
    private DemoOrgService demo;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private UserRepository users;
    @Autowired
    private OrganisationService organisationService;
    @Autowired
    private WorkshopJobAdminService jobAdmin;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private PasswordEncoder passwordEncoder;
    @Autowired
    private AuthService authService;
    @Autowired
    private MeterRegistry meterRegistry;

    @Test
    void refreshProvisionsTheDemoTenantWithContentAcrossStates() {
        double firstJobsBefore = meterRegistry
                .counter("truereport.first.job.created", "source", "ADMIN").count();
        var result = demo.refresh();

        Organisation organisation = organisations.findById(UUID.fromString(result.organisationId()))
                .orElseThrow();
        assertTrue(organisation.isDemo(), "the demo org carries the is_demo flag");
        assertEquals("demo-qa-" + RUN, organisation.getSlug());

        assertTrue(result.templates() >= 1, "the default checklist template is available");
        assertEquals(3, result.jobs(), "draft + scheduled + assigned-and-inspected");
        assertEquals(1, result.reportVersions(), "the approved job has a report version");

        User admin = users.findByEmailNormalized("demo.qa.admin." + RUN + "@demo.test").orElseThrow();
        User tech = users.findByEmailNormalized("demo.qa.tech." + RUN + "@demo.test").orElseThrow();
        assertTrue(passwordEncoder.matches(DEMO_PASSWORD, admin.getPasswordHash()),
                "demo admin logs in with the configured demo password");
        assertTrue(passwordEncoder.matches(DEMO_PASSWORD, tech.getPasswordHash()));

        // Meter-exempt (§G.5): four jobs created, no usage counter row.
        Integer meters = jdbc.queryForObject(
                "SELECT COUNT(*) FROM usage_counters WHERE organisation_id = "
                        + "UNHEX(REPLACE(?, '-', ''))",
                Integer.class, result.organisationId());
        assertEquals(0, meters, "demo jobs never reach billing meters");

        // M7-08 activation: the demo tenant is excluded from the funnel too -
        // its jobs are not an organisation's "first job" and a demo sign-in
        // has its own counter.
        assertEquals(firstJobsBefore, meterRegistry
                        .counter("truereport.first.job.created", "source", "ADMIN").count(),
                "demo jobs never enter the activation funnel");
        double demoLoginsBefore = meterRegistry.counter("truereport.demo.login").count();
        authService.login("demo.qa.admin." + RUN + "@demo.test", DEMO_PASSWORD);
        assertEquals(demoLoginsBefore + 1,
                meterRegistry.counter("truereport.demo.login").count(),
                "a demo sign-in is counted");
    }

    @Test
    void refreshIsIdempotentAndOnlyTouchesDemoRows() {
        double firstJobsBefore = meterRegistry
                .counter("truereport.first.job.created", "source", "ADMIN").count();
        var first = demo.refresh();
        assertEquals(firstJobsBefore, meterRegistry
                        .counter("truereport.first.job.created", "source", "ADMIN").count(),
                "demo jobs never count as a first job");

        // A second, ordinary organisation with its own branch and job.
        var other = organisationService.provision(new ProvisionInput(
                        "Other QA " + RUN, "other-qa-" + RUN, "Asia/Dubai", null, null,
                        "Other Branch", "other.owner." + RUN + "@truereport.test",
                        "Other Owner", OTHER_PASSWORD),
                null, null);
        Organisation otherOrg = organisations.findById(other.organisation().id()).orElseThrow();
        assertFalse(otherOrg.isDemo());
        UUID otherBranchId = other.branch().id();
        UUID otherOrgId = otherOrg.getId();
        User otherOwner = users.findByEmailNormalized(
                "other.owner." + RUN + "@truereport.test").orElseThrow();
        CurrentUser otherActor = new CurrentUser(otherOwner.getId(), otherOwner.getEmail(),
                "WORKSHOP_ADMIN", otherBranchId, null, otherOrgId, "WORKSHOP", "ORG_OWNER",
                Set.of(otherBranchId));
        String templateId = jobAdmin.availableTemplates(otherActor).get(0).versionId();
        String otherJob = jobAdmin.create(otherActor, new CreateJobRequest(templateId,
                "Other customer", "+971501000099", null, "1HGBH41JXMN109189", "Honda",
                "Accord", 2021, "DXB-OT01", 88000, "KM", "AUTOMATIC", "PETROL", "en",
                null, null, true), null).id();
        assertNotNull(otherJob);
        assertEquals(firstJobsBefore + 1, meterRegistry
                        .counter("truereport.first.job.created", "source", "ADMIN").count(),
                "the first job of a real organisation is counted");
        jobAdmin.create(otherActor, new CreateJobRequest(templateId,
                "Other customer 2", "+971501000098", null, "1HGBH41JXMN109190", "Honda",
                "Accord", 2021, "DXB-OT02", 88000, "KM", "AUTOMATIC", "PETROL", "en",
                null, null, true), null);
        assertEquals(firstJobsBefore + 1, meterRegistry
                        .counter("truereport.first.job.created", "source", "ADMIN").count(),
                "only the first job per organisation is counted");

        // Refresh twice: the demo counts are identical and the other org is intact.
        var second = demo.refresh();
        var third = demo.refresh();
        assertEquals(firstJobsBefore + 1, meterRegistry
                        .counter("truereport.first.job.created", "source", "ADMIN").count(),
                "demo refresh never adds to the funnel");

        assertEquals(second.jobs(), third.jobs());
        assertEquals(second.reportVersions(), third.reportVersions());
        assertEquals(second.organisationId(), third.organisationId(),
                "refresh reuses the same demo tenant");
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_jobs WHERE id = ?", Integer.class, otherJob));
        assertEquals(2, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_jobs WHERE workshop_id = ?", Integer.class,
                otherBranchId.toString()));
        // The ordinary org still meters both jobs.
        assertEquals(2, jdbc.queryForObject(
                "SELECT jobs_created FROM usage_counters WHERE organisation_id = "
                        + "UNHEX(REPLACE(?, '-', ''))",
                Integer.class, otherOrgId.toString()));
        assertEquals(first.organisationId(), second.organisationId());
    }
}
