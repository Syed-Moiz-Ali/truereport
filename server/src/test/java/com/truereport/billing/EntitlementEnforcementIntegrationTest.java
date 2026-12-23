package com.truereport.billing;

import com.truereport.identity.HierarchyService;
import com.truereport.jobs.JobCreationService;
import com.truereport.jobs.PlatformJobStore.JobRow;
import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M3-02 enforcement against the real schema, on the dev-seeded Workshop A:
 * the job meter increments in the create transaction, online creates block at
 * the limit while replays are accepted+flagged (D-J4), suspension blocks
 * create/publish (decision #9), the seat meter blocks at its boundary, and a
 * new month is a fresh counter key. Every mutation rolls back with the test tx.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.billing.enforcement.enabled=true",
})
@Transactional
class EntitlementEnforcementIntegrationTest {

    @Autowired
    private JobCreationService creation;
    @Autowired
    private WorkshopJobAdminService admin;
    @Autowired
    private HierarchyService hierarchy;
    @Autowired
    private UsageService usage;
    @Autowired
    private EntitlementService entitlements;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private jakarta.persistence.EntityManager entityManager;

    private String templateVersionId;
    private Boolean templateSelfServiceOriginal;
    private boolean planCaptured;
    private Integer planSeatsOriginal;
    private Integer planJobsOriginal;
    private boolean subscriptionCaptured;
    private String subscriptionStatusOriginal;

    @BeforeEach
    void ensureJobMeterHeadroom() {
        // REC-23: the shared dev-seeded org accumulates job usage across runs,
        // so a create could hit the monthly limit before any assertion ran.
        // Raise the limit above current usage for this class only; the
        // assertions are unchanged and restoreTemplate() restores the plan.
        capturePlan();
        int used = usage.jobsCreated(organisationId());
        setPlanLimits(null, Math.max(planJobsOriginal == null ? 0 : planJobsOriginal, used + 5));
    }

    @AfterEach
    void restoreTemplate() {
        if (templateVersionId != null) {
            jdbc.update("UPDATE platform_template_versions SET self_service_enabled = ? WHERE id = ?",
                    templateSelfServiceOriginal, templateVersionId);
        }
        // TI-01: the class mutates the shared dev-seeded plan and subscription;
        // restore them so the next method (or run) starts clean.
        if (planCaptured) {
            jdbc.update("UPDATE plans SET included_seats = ?, included_jobs_monthly = ? WHERE id ="
                            + " (SELECT plan_id FROM subscriptions WHERE organisation_id = UUID_TO_BIN(?, 0))",
                    planSeatsOriginal, planJobsOriginal, organisationId().toString());
        }
        if (subscriptionCaptured) {
            jdbc.update("UPDATE subscriptions SET status = ? WHERE organisation_id = UUID_TO_BIN(?, 0)",
                    subscriptionStatusOriginal, organisationId().toString());
        }
        entityManager.clear();
    }

    // ------------------------------------------------------------- fixtures

    private static UUID toUuid(Object value) {
        if (value instanceof byte[] bytes) {
            java.nio.ByteBuffer bb = java.nio.ByteBuffer.wrap(bytes);
            return new UUID(bb.getLong(), bb.getLong());
        }
        return UUID.fromString(String.valueOf(value));
    }

    private UUID workshopId() {
        Object raw = jdbc.queryForObject(
                "SELECT id FROM workshops WHERE name = 'Workshop A'", Object.class);
        return toUuid(raw);
    }

    private UUID organisationId() {
        Object rawWorkshop = jdbc.queryForObject(
                "SELECT id FROM workshops WHERE name = 'Workshop A'", Object.class);
        return toUuid(jdbc.queryForObject(
                "SELECT organisation_id FROM workshops WHERE id = ?", Object.class, rawWorkshop));
    }

    private CurrentUser technician() {
        Object uid = jdbc.queryForObject(
                "SELECT id FROM users WHERE email_normalized = 'tech.a@truereport.test'",
                Object.class);
        String email = jdbc.queryForObject(
                "SELECT email FROM users WHERE id = ?", String.class, uid);
        UUID workshop = workshopId();
        return new CurrentUser(toUuid(uid), email, "TECHNICIAN", workshop, UUID.randomUUID(),
                organisationId(), "WORKSHOP", null, Set.of(workshop));
    }

    private CurrentUser workshopAdmin() {
        UUID workshop = workshopId();
        return new CurrentUser(UUID.randomUUID(), "admin.m302@truereport.test", "WORKSHOP_ADMIN",
                workshop, UUID.randomUUID(), organisationId(), "WORKSHOP", null, Set.of(workshop));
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

    private CreateJobRequest request(Boolean offlineReplay) {
        return new CreateJobRequest(
                templateVersionId(), "M302 Customer", "+971500000010", null, uniqueVin(),
                "Toyota", "Corolla", 2022, "M302PLATE", 32100, "KM",
                "AUTOMATIC", "PETROL", "en", null, null, true, null, offlineReplay);
    }

    private void setPlanLimits(Integer seats, Integer jobs) {
        if (seats != null || jobs != null) {
            capturePlan();
        }
        if (seats != null) {
            jdbc.update("UPDATE plans SET included_seats = ? WHERE id ="
                    + " (SELECT plan_id FROM subscriptions WHERE organisation_id = UUID_TO_BIN(?, 0))",
                    seats, organisationId().toString());
        }
        if (jobs != null) {
            jdbc.update("UPDATE plans SET included_jobs_monthly = ? WHERE id ="
                    + " (SELECT plan_id FROM subscriptions WHERE organisation_id = UUID_TO_BIN(?, 0))",
                    jobs, organisationId().toString());
        }
        // Raw JDBC bypasses the persistence context; drop cached plans so the
        // next entitlement read sees the new limits.
        entityManager.clear();
    }

    private void suspendSubscription() {
        if (!subscriptionCaptured) {
            subscriptionStatusOriginal = jdbc.queryForObject(
                    "SELECT status FROM subscriptions WHERE organisation_id = UUID_TO_BIN(?, 0)",
                    String.class, organisationId().toString());
            subscriptionCaptured = true;
        }
        jdbc.update("UPDATE subscriptions SET status = 'SUSPENDED'"
                + " WHERE organisation_id = UUID_TO_BIN(?, 0)", organisationId().toString());
    }

    private void capturePlan() {
        if (planCaptured) {
            return;
        }
        Map<String, Object> row = jdbc.queryForMap(
                "SELECT included_seats, included_jobs_monthly FROM plans WHERE id ="
                        + " (SELECT plan_id FROM subscriptions WHERE organisation_id = UUID_TO_BIN(?, 0))",
                organisationId().toString());
        planSeatsOriginal = ((Number) row.get("included_seats")).intValue();
        planJobsOriginal = ((Number) row.get("included_jobs_monthly")).intValue();
        planCaptured = true;
    }

    private int overLimitFlags() {
        return jdbc.queryForObject(
                "SELECT COUNT(*) FROM subscription_events WHERE event_type = 'USAGE_OVER_LIMIT'"
                        + " AND subscription_id = (SELECT id FROM subscriptions"
                        + " WHERE organisation_id = UUID_TO_BIN(?, 0))",
                Integer.class, organisationId().toString());
    }

    // ---------------------------------------------------------------- tests

    @Test
    void jobMeterIncrementsWithTheCreateAndNotWithARejectedOne() {
        UUID organisation = organisationId();
        int before = usage.jobsCreated(organisation);

        JobRow created = creation.createTechnicianJob(technician(), request(null));
        assertNotNull(created);
        assertEquals(before + 1, usage.jobsCreated(organisation));

        ApiException rejected = assertThrows(ApiException.class,
                () -> creation.createTechnicianJob(technician(), new CreateJobRequest(
                        templateVersionId(), "No Consent", "+971500000011", null, uniqueVin(),
                        "Toyota", "Yaris", 2021, "M302NOCONSENT", 1000, "KM", "MANUAL",
                        "PETROL", "en", null, null, false, null, null)));
        assertEquals(422, rejected.status().value());
        assertEquals(before + 1, usage.jobsCreated(organisation),
                "a rejected create must not consume the meter");
    }

    @Test
    void onlineCreateAtTheLimitIsBlockedWith402AndReplayIsAcceptedFlagged() {
        UUID organisation = organisationId();
        int used = usage.jobsCreated(organisation);
        setPlanLimits(null, used);

        ApiException blocked = assertThrows(ApiException.class,
                () -> creation.createTechnicianJob(technician(), request(null)));
        assertEquals(402, blocked.status().value());
        assertEquals("JOB_LIMIT_EXCEEDED", blocked.code());
        assertTrue(blocked.properties().containsKey("usage"));
        assertEquals(used, usage.jobsCreated(organisation),
                "a blocked create must not consume the meter");

        JobRow replayed = creation.createTechnicianJob(technician(), request(true));
        assertNotNull(replayed);
        assertEquals(1, overLimitFlags(), "replayed overage is flagged once");
        assertEquals(used + 1, usage.jobsCreated(organisation),
                "a replayed create still counts (billed as overage)");

        creation.createTechnicianJob(technician(), request(true));
        assertEquals(1, overLimitFlags(), "the flag is once per period");
    }

    @Test
    void suspendedSubscriptionBlocksTechnicianCreateAdminCreateAndPublish() {
        suspendSubscription();

        ApiException technicianCreate = assertThrows(ApiException.class,
                () -> creation.createTechnicianJob(technician(), request(null)));
        assertEquals(403, technicianCreate.status().value());
        assertEquals("SUBSCRIPTION_SUSPENDED", technicianCreate.code());

        ApiException adminCreate = assertThrows(ApiException.class,
                () -> admin.create(workshopAdmin(), request(null), "m302-admin-" + UUID.randomUUID()));
        assertEquals(403, adminCreate.status().value());
        assertEquals("SUBSCRIPTION_SUSPENDED", adminCreate.code());

        ApiException publish = assertThrows(ApiException.class,
                () -> admin.publish(workshopAdmin(), UUID.randomUUID().toString(), null,
                        "m302-publish-" + UUID.randomUUID()));
        assertEquals(403, publish.status().value());
        assertEquals("SUBSCRIPTION_SUSPENDED", publish.code());
    }

    @Test
    void seatMeterBlocksTheNextUserAtTheBoundary() {
        UUID organisation = organisationId();
        long activeSeats = jdbc.queryForObject(
                "SELECT COUNT(*) FROM (" 
                        + " SELECT user_id FROM organisation_memberships"
                        + "  WHERE organisation_id = UUID_TO_BIN(?, 0) AND status = 'ACTIVE' UNION"
                        + " SELECT m.user_id FROM workshop_memberships m"
                        + "  JOIN workshops w ON w.id = m.workshop_id"
                        + "  WHERE w.organisation_id = UUID_TO_BIN(?, 0) AND m.status = 'ACTIVE') seats",
                Long.class, organisation.toString(), organisation.toString());
        setPlanLimits((int) activeSeats, null);

        ApiException blocked = assertThrows(ApiException.class,
                () -> hierarchy.createTechnician(workshopAdmin(),
                        "seat.blocked." + UUID.randomUUID() + "@truereport.test",
                        "Seat Blocked", "TempPass123!x", "seat-blocked-" + UUID.randomUUID()));
        assertEquals(402, blocked.status().value());
        assertEquals("SEAT_LIMIT_EXCEEDED", blocked.code());

        setPlanLimits((int) activeSeats + 1, null);
        assertNotNull(hierarchy.createTechnician(workshopAdmin(),
                "seat.allowed." + UUID.randomUUID() + "@truereport.test",
                "Seat Allowed", "TempPass123!x", "seat-allowed-" + UUID.randomUUID()));
    }

    @Test
    void aNewMonthIsAFreshCounterKey() {
        com.truereport.tenancy.Organisation fresh = organisations.saveAndFlush(
                new com.truereport.tenancy.Organisation(
                        "M302 Period Org " + UUID.randomUUID(),
                        "m302-period-" + UUID.randomUUID()));
        LocalDate current = usage.currentPeriodStart();
        LocalDate previous = current.minusMonths(1);
        jdbc.update("INSERT INTO usage_counters (organisation_id, period_start, jobs_created,"
                        + " deliveries_sent, storage_bytes_snapshot, updated_at)"
                        + " VALUES (UUID_TO_BIN(?, 0), ?, 50, 0, 0, UTC_TIMESTAMP(6))",
                fresh.getId().toString(), previous);

        assertEquals(0, usage.jobsCreated(fresh.getId()), "the old period is not read");
        usage.incrementJobs(fresh.getId());
        assertEquals(1, usage.jobsCreated(fresh.getId()));
        assertEquals(50, jdbc.queryForObject(
                "SELECT jobs_created FROM usage_counters WHERE organisation_id = UUID_TO_BIN(?, 0)"
                        + " AND period_start = ?", Integer.class, fresh.getId().toString(), previous),
                "the previous period row is untouched");
    }
}
