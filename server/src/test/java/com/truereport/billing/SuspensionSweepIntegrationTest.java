package com.truereport.billing;

import com.truereport.billing.api.BillingDtos.CreateInvoiceRequest;
import com.truereport.billing.api.BillingDtos.InvoiceDetailDto;
import com.truereport.billing.api.BillingDtos.RecordPaymentRequest;
import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M3-04 suspension sweep against the real schema: trial expiry starts grace,
 * grace expiry suspends (decision #9 becomes live in EntitlementService), a
 * re-run writes no duplicate events/audits, CANCELLED is terminal, and a
 * settling payment reactivates while a partial one does not.
 *
 * <p>The sweep is global, so assertions are scoped to this test's
 * subscription (the shared test database may hold other deadline-passed rows).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class SuspensionSweepIntegrationTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private SubscriptionRepository subscriptions;
    @Autowired
    private SubscriptionEventRepository events;
    @Autowired
    private SubscriptionService subscriptionService;
    @Autowired
    private InvoiceService invoiceService;
    @Autowired
    private SuspensionSweep sweep;
    @Autowired
    private EntitlementService entitlements;

    private final CurrentUser billingActor =
            new CurrentUser(UUID.randomUUID(), "billing@truereport.test", "PLATFORM_BILLING",
                    null, null);

    private UUID organisationId;
    private UUID subscriptionId;

    @BeforeEach
    void setUp() {
        Organisation organisation = organisations.save(new Organisation(
                "M304 Sweep Org " + UUID.randomUUID(), "m304-sweep-" + UUID.randomUUID()));
        organisationId = organisation.getId();
        subscriptionId = subscriptionService.startTrial(organisationId).getId();
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                String org = organisationId.toString();
                jdbc.update("DELETE FROM payment_records WHERE invoice_id IN"
                        + " (SELECT id FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0))", org);
                jdbc.update("DELETE FROM invoice_lines WHERE invoice_id IN"
                        + " (SELECT id FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0))", org);
                jdbc.update("DELETE FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0)", org);
                jdbc.update("DELETE FROM usage_counters WHERE organisation_id = UUID_TO_BIN(?, 0)",
                        org);
                jdbc.update("DELETE FROM platform_audit_events WHERE organisation_id = ?"
                        + " AND entity_type IN ('INVOICE', 'SUBSCRIPTION')", org);
                jdbc.update("DELETE FROM subscription_events"
                        + " WHERE subscription_id = UUID_TO_BIN(?, 0)", subscriptionId.toString());
                jdbc.update("DELETE FROM subscriptions WHERE id = UUID_TO_BIN(?, 0)",
                        subscriptionId.toString());
                jdbc.update("DELETE FROM organisations WHERE id = UUID_TO_BIN(?, 0)", org);
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
            // Best-effort cleanup mirrors the other billing suites.
        }
    }

    private static LocalDateTime now() {
        return LocalDateTime.now(ZoneOffset.UTC);
    }

    private void setDeadlines(LocalDateTime trialEndsAt, LocalDateTime graceEndsAt) {
        jdbc.update("UPDATE subscriptions SET trial_ends_at = ?, grace_ends_at = ?"
                + " WHERE id = UUID_TO_BIN(?, 0)", trialEndsAt, graceEndsAt,
                subscriptionId.toString());
    }

    private Subscription subscription() {
        return subscriptions.findById(subscriptionId).orElseThrow();
    }

    private List<String> eventTypes() {
        return events.findBySubscriptionIdOrderByOccurredAtAsc(subscriptionId).stream()
                .map(SubscriptionEvent::getEventType).toList();
    }

    private int auditCount(String action) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE entity_type = 'SUBSCRIPTION'"
                        + " AND action_code = ? AND entity_id = ?",
                Integer.class, action, subscriptionId.toString());
        return count == null ? 0 : count;
    }

    private InvoiceDetailDto issueCurrentPeriodInvoice() {
        LocalDate today = LocalDate.now(ZoneOffset.UTC);
        InvoiceDetailDto draft = invoiceService.generate(billingActor,
                new CreateInvoiceRequest(organisationId, today.withDayOfMonth(1),
                        today.withDayOfMonth(today.lengthOfMonth()), null, null), null);
        return invoiceService.issue(billingActor, draft.invoice().id(), null);
    }

    // ------------------------------------------------------------------

    @Test
    void trialExpiryStartsGraceThenSuspendsAndReRunsAreIdempotent() {
        setDeadlines(now().minusDays(1), null);

        SuspensionSweep.SweepResult first = sweep.runOnce();

        assertTrue(first.movedToPastDue() >= 1, "this subscription's trial expired");
        assertEquals(SubscriptionStatus.PAST_DUE, subscription().getStatus());
        assertNotNull(subscription().getGraceEndsAt());
        assertTrue(subscription().getGraceEndsAt().isAfter(now().plusDays(12)),
                "grace ends 14 days after the trial end");
        assertEquals(List.of(SubscriptionEvent.SUBSCRIPTION_STARTED, SubscriptionEvent.PAST_DUE),
                eventTypes());
        assertEquals(1, auditCount("SUBSCRIPTION_PAST_DUE"));

        sweep.runOnce();
        assertEquals(List.of(SubscriptionEvent.SUBSCRIPTION_STARTED, SubscriptionEvent.PAST_DUE),
                eventTypes(), "a second pass writes no duplicate transition");
        assertEquals(1, auditCount("SUBSCRIPTION_PAST_DUE"));

        // Raw-SQL deadline vs Hibernate read: hibernate.jdbc.time_zone=UTC
        // shifts the read by the JVM offset, so use a margin larger than any
        // zone offset (never 1 minute) to stay deterministic on any host.
        jdbc.update("UPDATE subscriptions SET grace_ends_at ="
                + " DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 2 DAY) WHERE id = UUID_TO_BIN(?, 0)",
                subscriptionId.toString());
        SuspensionSweep.SweepResult third = sweep.runOnce();

        assertTrue(third.suspended() >= 1, "status=" + subscription().getStatus()
                + " grace=" + subscription().getGraceEndsAt() + " events=" + eventTypes());
        assertEquals(SubscriptionStatus.SUSPENDED, subscription().getStatus());
        assertTrue(entitlements.isSuspended(organisationId),
                "decision #9 enforcement reads the swept status");
        assertEquals(List.of(SubscriptionEvent.SUBSCRIPTION_STARTED, SubscriptionEvent.PAST_DUE,
                SubscriptionEvent.SUSPENDED), eventTypes());
        assertEquals(1, auditCount("SUBSCRIPTION_SUSPENDED"));

        sweep.runOnce();
        assertEquals(3, eventTypes().size());
    }

    @Test
    void aSettlingPaymentReactivatesASuspendedSubscription() {
        setDeadlines(now().minusDays(30), null);
        sweep.runOnce();
        assertEquals(SubscriptionStatus.SUSPENDED, subscription().getStatus());
        assertTrue(entitlements.isSuspended(organisationId));

        InvoiceDetailDto issued = issueCurrentPeriodInvoice();
        invoiceService.recordPayment(billingActor, issued.invoice().id(),
                new RecordPaymentRequest(issued.invoice().totalMinor(), "MANUAL_TRANSFER",
                        "M304-REF-1"), null);

        assertEquals(SubscriptionStatus.ACTIVE, subscription().getStatus());
        assertNull(subscription().getGraceEndsAt());
        assertTrue(eventTypes().contains(SubscriptionEvent.REACTIVATED));
        assertEquals(1, auditCount("SUBSCRIPTION_REACTIVATED"));
        assertFalse(entitlements.isSuspended(organisationId),
                "reactivation on payment resumes publishing, jobs and users");
    }

    @Test
    void aPartialPaymentKeepsTheSuspension() {
        setDeadlines(now().minusDays(30), null);
        sweep.runOnce();
        assertEquals(SubscriptionStatus.SUSPENDED, subscription().getStatus());

        InvoiceDetailDto issued = issueCurrentPeriodInvoice();
        invoiceService.recordPayment(billingActor, issued.invoice().id(),
                new RecordPaymentRequest(issued.invoice().totalMinor() - 1, "MANUAL_TRANSFER",
                        "M304-REF-2"), null);

        assertEquals(SubscriptionStatus.SUSPENDED, subscription().getStatus());
        assertFalse(eventTypes().contains(SubscriptionEvent.REACTIVATED));
        assertEquals(0, auditCount("SUBSCRIPTION_REACTIVATED"));
    }

    @Test
    void cancelledIsTerminalAndNeverSwept() {
        jdbc.update("UPDATE subscriptions SET status = 'CANCELLED',"
                + " trial_ends_at = DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 30 DAY),"
                + " grace_ends_at = DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 10 DAY)"
                + " WHERE id = UUID_TO_BIN(?, 0)", subscriptionId.toString());

        sweep.runOnce();

        assertEquals(SubscriptionStatus.CANCELLED, subscription().getStatus());
        assertEquals(List.of(SubscriptionEvent.SUBSCRIPTION_STARTED), eventTypes());
    }

    @Test
    void aLiveTrialIsNotTouched() {
        sweep.runOnce();

        assertEquals(SubscriptionStatus.TRIALING, subscription().getStatus());
        assertEquals(List.of(SubscriptionEvent.SUBSCRIPTION_STARTED), eventTypes());
    }
}
