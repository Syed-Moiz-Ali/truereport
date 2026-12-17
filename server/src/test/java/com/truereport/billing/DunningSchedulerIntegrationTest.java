package com.truereport.billing;

import com.truereport.billing.api.BillingDtos.CreateInvoiceRequest;
import com.truereport.billing.api.BillingDtos.InvoiceDetailDto;
import com.truereport.billing.api.BillingDtos.RecordPaymentRequest;
import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import jakarta.mail.Address;
import jakarta.mail.MessagingException;
import jakarta.mail.Session;
import jakarta.mail.internet.MimeMessage;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Properties;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;

/**
 * M3-05 against the real schema: an ended ACTIVE period advances once, mints
 * exactly one next-period DRAFT, seeds the new meter key and writes the event
 * + audit; a past-due ISSUED invoice moves the subscription to PAST_DUE (the
 * M3-04 sweep's handoff) and each offset reminds exactly once; a paid invoice
 * goes silent.
 *
 * <p>The scheduler is global, so assertions are scoped to this test's
 * subscription, invoice and billing email (the shared database holds other
 * rows). Mail is captured from the mocked {@link JavaMailSender}.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "management.health.mail.enabled=false",
})
class DunningSchedulerIntegrationTest {

    @MockitoBean
    private JavaMailSender mailSender;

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
    private DunningScheduler scheduler;

    private final CurrentUser billingActor =
            new CurrentUser(UUID.randomUUID(), "billing@truereport.test", "PLATFORM_BILLING",
                    null, null);
    private final List<MimeMessage> sentMails = new ArrayList<>();

    private UUID organisationId;
    private UUID subscriptionId;
    private String billingEmail;

    @BeforeEach
    void setUp() {
        Organisation organisation = organisations.save(new Organisation(
                "M305 Dunning Org " + UUID.randomUUID(), "m305-dunning-" + UUID.randomUUID()));
        organisationId = organisation.getId();
        subscriptionId = subscriptionService.startTrial(organisationId).getId();
        billingEmail = "billing-" + UUID.randomUUID() + "@m305.test";
        jdbc.update("UPDATE organisations SET billing_email = ? WHERE id = UUID_TO_BIN(?, 0)",
                billingEmail, organisationId.toString());
        sentMails.clear();
        Mockito.when(mailSender.createMimeMessage())
                .thenAnswer(invocation -> new MimeMessage(Session.getInstance(new Properties())));
        Mockito.doAnswer(invocation -> {
            sentMails.add(invocation.getArgument(0));
            return null;
        }).when(mailSender).send(any(MimeMessage.class));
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

    private Subscription subscription() {
        return subscriptions.findById(subscriptionId).orElseThrow();
    }

    private List<String> eventTypes() {
        return events.findBySubscriptionIdOrderByOccurredAtAsc(subscriptionId).stream()
                .map(SubscriptionEvent::getEventType).toList();
    }

    private int invoiceCount() {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0)",
                Integer.class, organisationId.toString());
        return count == null ? 0 : count;
    }

    private int auditCount(String entityType, String action, String entityId) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE entity_type = ?"
                        + " AND action_code = ? AND entity_id = ?",
                Integer.class, entityType, action, entityId);
        return count == null ? 0 : count;
    }

    private long remindersToBillingEmail() {
        return sentMails.stream().filter(this::addressedToBilling).count();
    }

    private boolean addressedToBilling(MimeMessage mime) {
        try {
            Address[] recipients = mime.getAllRecipients();
            if (recipients == null) {
                return false;
            }
            for (Address address : recipients) {
                if (billingEmail.equalsIgnoreCase(address.toString())) {
                    return true;
                }
            }
            return false;
        } catch (MessagingException exception) {
            throw new IllegalStateException(exception);
        }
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
    void anEndedActivePeriodRollsOverExactlyOnce() {
        jdbc.update("UPDATE subscriptions SET status = 'ACTIVE',"
                + " current_period_start = DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 1 MONTH),"
                + " current_period_end = DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 2 DAY)"
                + " WHERE id = UUID_TO_BIN(?, 0)", subscriptionId.toString());

        DunningScheduler.RolloverResult first = scheduler.runRolloverOnce();

        assertTrue(first.rolledOver() >= 1, "this subscription's period ended");
        Subscription rolled = subscription();
        assertEquals(SubscriptionStatus.ACTIVE, rolled.getStatus());
        assertTrue(rolled.getCurrentPeriodEnd().isAfter(now()),
                "one monthly period per tick: end=" + rolled.getCurrentPeriodEnd());
        assertEquals(1, invoiceCount(), "exactly one next-period DRAFT");
        Map<String, Object> invoice = jdbc.queryForMap(
                "SELECT status, period_start, period_end FROM invoices"
                        + " WHERE organisation_id = UUID_TO_BIN(?, 0)", organisationId.toString());
        assertEquals("DRAFT", invoice.get("status"));
        assertEquals(rolled.getCurrentPeriodStart().toLocalDate().toString(),
                invoice.get("period_start").toString());
        assertEquals(rolled.getCurrentPeriodEnd().minusDays(1).toLocalDate().toString(),
                invoice.get("period_end").toString());
        LocalDate meterKey = YearMonth.from(rolled.getCurrentPeriodStart()).atDay(1);
        Integer meterRows = jdbc.queryForObject("SELECT COUNT(*) FROM usage_counters"
                + " WHERE organisation_id = UUID_TO_BIN(?, 0) AND period_start = ?",
                Integer.class, organisationId.toString(), meterKey);
        assertEquals(1, meterRows, "the new meter period is seeded");
        assertEquals(1, eventTypes().stream()
                .filter(SubscriptionEvent.PERIOD_ROLLED_OVER::equals).count());
        assertEquals(1, auditCount("SUBSCRIPTION", "SUBSCRIPTION_PERIOD_ROLLED_OVER",
                subscriptionId.toString()));

        scheduler.runRolloverOnce();

        assertEquals(1, invoiceCount(), "a re-run mints nothing");
        assertEquals(1, eventTypes().stream()
                .filter(SubscriptionEvent.PERIOD_ROLLED_OVER::equals).count());
    }

    @Test
    void aPastDueInvoiceMovesToPastDueAndRemindsOncePerOffset() {
        jdbc.update("UPDATE subscriptions SET status = 'ACTIVE' WHERE id = UUID_TO_BIN(?, 0)",
                subscriptionId.toString());
        InvoiceDetailDto issued = issueCurrentPeriodInvoice();
        String invoiceId = issued.invoice().id().toString();
        // Eight days overdue: offsets 1 and 7 are due, 13 is not.
        jdbc.update("UPDATE invoices SET due_at = DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 8 DAY)"
                + " WHERE id = UUID_TO_BIN(?, 0)", invoiceId);
        sentMails.clear();

        scheduler.runDunningOnce();

        assertEquals(SubscriptionStatus.PAST_DUE, subscription().getStatus());
        assertNotNull(subscription().getGraceEndsAt());
        assertEquals(2, remindersToBillingEmail(), "day-1 and day-7 notices");
        assertEquals(1, eventTypes().stream().filter(SubscriptionEvent.PAST_DUE::equals).count());
        assertEquals(2, eventTypes().stream()
                .filter(SubscriptionEvent.DUNNING_REMINDER::equals).count());
        assertEquals(2, auditCount("INVOICE", "DUNNING_REMINDER_SENT", invoiceId));

        scheduler.runDunningOnce();

        assertEquals(2, remindersToBillingEmail(), "a re-run sends nothing new");
        assertEquals(2, eventTypes().stream()
                .filter(SubscriptionEvent.DUNNING_REMINDER::equals).count());
    }

    @Test
    void aPaidInvoiceStopsDunning() {
        jdbc.update("UPDATE subscriptions SET status = 'ACTIVE' WHERE id = UUID_TO_BIN(?, 0)",
                subscriptionId.toString());
        InvoiceDetailDto issued = issueCurrentPeriodInvoice();
        jdbc.update("UPDATE invoices SET due_at = DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 2 DAY)"
                + " WHERE id = UUID_TO_BIN(?, 0)", issued.invoice().id().toString());
        scheduler.runDunningOnce();
        assertEquals(1, remindersToBillingEmail());

        invoiceService.recordPayment(billingActor, issued.invoice().id(),
                new RecordPaymentRequest(issued.invoice().totalMinor(), "MANUAL_TRANSFER",
                        "M305-REF-1"), null);
        sentMails.clear();

        scheduler.runDunningOnce();

        assertEquals(0, remindersToBillingEmail());
        assertFalse(eventTypes().contains(SubscriptionEvent.SUSPENDED));
    }

    @Test
    void aLiveSubscriptionWithAFuturePeriodIsNotRolled() {
        DunningScheduler.RolloverResult result = scheduler.runRolloverOnce();

        assertEquals(SubscriptionStatus.TRIALING, subscription().getStatus());
        assertEquals(0, invoiceCount());
        assertEquals(List.of(SubscriptionEvent.SUBSCRIPTION_STARTED), eventTypes());
        assertTrue(result.rolledOver() >= 0);
        assertNull(subscription().getGraceEndsAt());
    }
}
