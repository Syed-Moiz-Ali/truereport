package com.truereport.billing;

import com.truereport.billing.api.BillingDtos.CreateInvoiceRequest;
import com.truereport.billing.api.BillingDtos.InvoiceDetailDto;
import com.truereport.billing.api.BillingDtos.InvoicePageDto;
import com.truereport.billing.api.BillingDtos.RecordPaymentRequest;
import com.truereport.billing.api.BillingDtos.VoidInvoiceRequest;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import java.time.LocalDate;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M3-03 invoicing against the real schema: plan + overage pricing, VAT in
 * minor units, sequence allocation, the issue/pay/void state machine, the
 * payment ledger and the role gate. The PDF stack is covered separately
 * (InvoicePdfTemplateTest + the API test stub).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class InvoicingIntegrationTest {

    private static final LocalDate PERIOD_START = LocalDate.of(2026, 12, 1);
    private static final LocalDate PERIOD_END = LocalDate.of(2026, 12, 31);

    @Autowired
    private InvoiceService invoices;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private SubscriptionService subscriptions;
    @Autowired
    private JdbcTemplate jdbc;

    private final CurrentUser billingActor =
            new CurrentUser(UUID.randomUUID(), "billing@truereport.test", "PLATFORM_BILLING",
                    null, null);
    private final CurrentUser supportActor =
            new CurrentUser(UUID.randomUUID(), "support@truereport.test",
                    "PLATFORM_SUPPORT_RO", null, null);

    private UUID organisationId;
    private UUID subscriptionId;
    private String organisationName;

    @BeforeEach
    void setUp() {
        Organisation organisation = organisations.save(new Organisation(
                "M303 Invoice Org " + UUID.randomUUID(), "m303-invoice-" + UUID.randomUUID()));
        organisationId = organisation.getId();
        organisationName = organisation.getName();
        subscriptionId = subscriptions.startTrial(organisationId).getId();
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
                jdbc.update("DELETE FROM usage_counters WHERE organisation_id = UUID_TO_BIN(?, 0)", org);
                jdbc.update("DELETE FROM platform_audit_events WHERE entity_type = 'INVOICE'"
                        + " AND organisation_id = ?", org);
                jdbc.update("DELETE FROM subscription_events WHERE subscription_id = UUID_TO_BIN(?, 0)",
                        subscriptionId.toString());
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

    private CreateInvoiceRequest request() {
        return new CreateInvoiceRequest(organisationId, PERIOD_START, PERIOD_END, null, null);
    }

    private InvoiceDetailDto generate() {
        return invoices.generate(billingActor, request(), null);
    }

    private InvoiceDetailDto issue() {
        InvoiceDetailDto draft = generate();
        return invoices.issue(billingActor, draft.invoice().id(), null);
    }

    private static ApiException failure(org.junit.jupiter.api.function.Executable call) {
        return assertThrows(ApiException.class, call);
    }

    // ------------------------------------------------------------------

    @Test
    void generateBuildsThePlanLineAndVatInMinorUnits() {
        InvoiceDetailDto detail = generate();

        assertEquals("DRAFT", detail.invoice().status());
        assertNull(detail.invoice().number(), "a draft has no number yet");
        assertNull(detail.invoice().issuedAt());
        assertEquals(organisationId, detail.invoice().organisationId());
        assertEquals(subscriptionId, detail.invoice().subscriptionId());
        assertEquals(organisationName, detail.invoice().buyerName(), "buyer name snapshot");
        assertEquals("TrueReport", detail.sellerName());
        assertEquals("AED", detail.invoice().currency());
        assertEquals(PERIOD_START, detail.invoice().periodStart());
        assertEquals(PERIOD_END, detail.invoice().periodEnd());
        assertEquals(14900, detail.invoice().subtotalMinor(), "Starter is AED 149.00");
        assertEquals(500, detail.invoice().vatRateBps());
        assertEquals(745, detail.invoice().vatMinor(), "5% of 14900 fils");
        assertEquals(15645, detail.invoice().totalMinor());
        assertEquals(1, detail.lines().size());
        assertEquals("PLAN", detail.lines().get(0).kind());
        assertEquals(1, detail.lines().get(0).quantity());
        assertEquals(14900, detail.lines().get(0).lineTotalMinor());
        assertTrue(detail.lines().get(0).description().contains("Starter plan"));
        assertEquals(0, detail.paidMinor());
        assertEquals(15645, detail.balanceMinor());
    }

    @Test
    void generateAddsJobOverageLinesFromTheUsageCounter() {
        jdbc.update("INSERT INTO usage_counters (organisation_id, period_start, jobs_created,"
                        + " deliveries_sent, storage_bytes_snapshot, updated_at)"
                        + " VALUES (UUID_TO_BIN(?, 0), ?, 205, 0, 0, UTC_TIMESTAMP(6))",
                organisationId.toString(), PERIOD_START);

        InvoiceDetailDto detail = generate();

        assertEquals(2, detail.lines().size());
        // UuidV7 ids are only millisecond-ordered (random suffix within a
        // millisecond), so lines written in the same millisecond can sort
        // either way - find the line by kind, never by position.
        var overage = detail.lines().stream()
                .filter(line -> "OVERAGE".equals(line.kind()))
                .findFirst().orElseThrow(() -> new AssertionError(
                        "no OVERAGE line in " + detail.lines().stream().map(line -> line.kind()).toList()));
        assertEquals(5, overage.quantity(), "205 jobs - 200 included");
        assertEquals(InvoiceService.OVERAGE_JOB_PRICE_MINOR, overage.unitAmountMinor());
        assertEquals(500, overage.lineTotalMinor());
        assertEquals(15400, detail.invoice().subtotalMinor());
        assertEquals(770, detail.invoice().vatMinor());
        assertEquals(16170, detail.invoice().totalMinor());
    }

    @Test
    void issueAllocatesSequentialUniqueNumbers() {
        InvoiceDetailDto first = issue();
        InvoiceDetailDto second = issue();

        String numberFormat = "INV-\\d{4}-\\d{6}";
        assertTrue(first.invoice().number().matches(numberFormat), first.invoice().number());
        assertTrue(second.invoice().number().matches(numberFormat), second.invoice().number());
        assertTrue(!first.invoice().number().equals(second.invoice().number()),
                "numbers are unique");
        String firstYear = first.invoice().number().substring(4, 8);
        if (firstYear.equals(second.invoice().number().substring(4, 8))) {
            assertEquals(Integer.parseInt(first.invoice().number().substring(9)) + 1,
                    Integer.parseInt(second.invoice().number().substring(9)),
                    "same-year numbers are gapless");
        }
        assertEquals("ISSUED", second.invoice().status());
        assertNotNull(second.invoice().issuedAt());
        assertEquals(second.invoice().issuedAt().plusDays(InvoiceService.DUE_DAYS),
                second.invoice().dueAt());
    }

    @Test
    void issueRejectsNonDraftAndUnknownInvoices() {
        InvoiceDetailDto issued = issue();
        ApiException again = failure(() -> invoices.issue(billingActor, issued.invoice().id(), null));
        assertEquals(HttpStatus.CONFLICT, again.status());
        assertEquals("INVOICE_NOT_DRAFT", again.code());

        ApiException missing = failure(() -> invoices.issue(billingActor, UUID.randomUUID(), null));
        assertEquals(HttpStatus.NOT_FOUND, missing.status());
    }

    @Test
    void partialPaymentStaysIssuedThenFullPaymentMarksPaid() {
        InvoiceDetailDto issued = issue();
        UUID id = issued.invoice().id();

        InvoiceDetailDto partial = invoices.recordPayment(billingActor, id,
                new RecordPaymentRequest(5000L, "MANUAL_TRANSFER", "BANK-REF-1"), null);
        assertEquals("ISSUED", partial.invoice().status(), "partial payment keeps ISSUED");
        assertEquals(5000, partial.paidMinor());
        assertEquals(10645, partial.balanceMinor());
        assertEquals(1, partial.payments().size());

        InvoiceDetailDto full = invoices.recordPayment(billingActor, id,
                new RecordPaymentRequest(10645L, "CASH", "CASH-1"), null);
        assertEquals("PAID", full.invoice().status());
        assertNotNull(full.invoice().paidAt());
        assertEquals(15645, full.paidMinor());
        assertEquals(0, full.balanceMinor());
        assertEquals(2, full.payments().size());

        // The ledger rows and the event trail are really in the database.
        assertEquals(2, jdbc.queryForObject(
                "SELECT COUNT(*) FROM payment_records WHERE invoice_id = UUID_TO_BIN(?, 0)",
                Integer.class, id.toString()));
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM subscription_events WHERE subscription_id = UUID_TO_BIN(?, 0)"
                        + " AND event_type = 'INVOICE_PAID'",
                Integer.class, subscriptionId.toString()));

        ApiException paid = failure(() -> invoices.recordPayment(billingActor, id,
                new RecordPaymentRequest(100L, "CASH", "CASH-2"), null));
        assertEquals("INVOICE_NOT_PAYABLE", paid.code());
    }

    @Test
    void overpaymentIsCreditedAndStillMarksPaid() {
        InvoiceDetailDto issued = issue();
        InvoiceDetailDto paid = invoices.recordPayment(billingActor, issued.invoice().id(),
                new RecordPaymentRequest(16000L, "MANUAL_TRANSFER", "BANK-OVR"), null);

        assertEquals("PAID", paid.invoice().status());
        assertEquals(16000, paid.paidMinor());
        assertEquals(-355, paid.balanceMinor(), "overpayment shows as a credit balance");
        String payload = jdbc.queryForObject(
                "SELECT payload_json FROM subscription_events WHERE subscription_id = UUID_TO_BIN(?, 0)"
                        + " AND event_type = 'INVOICE_PAID'", String.class,
                subscriptionId.toString());
        assertTrue(payload.contains("\"creditMinor\":355"), payload);
    }

    @Test
    void paymentValidationAndStateGuards() {
        InvoiceDetailDto draft = generate();
        UUID id = draft.invoice().id();

        assertEquals("INVALID_AMOUNT", failure(() -> invoices.recordPayment(billingActor, id,
                new RecordPaymentRequest(0L, "CASH", "R"), null)).code());
        assertEquals("INVALID_AMOUNT", failure(() -> invoices.recordPayment(billingActor, id,
                new RecordPaymentRequest(null, "CASH", "R"), null)).code());
        assertEquals("INVALID_PAYMENT_METHOD", failure(() -> invoices.recordPayment(billingActor,
                id, new RecordPaymentRequest(100L, "BITCOIN", "R"), null)).code());
        assertEquals("INVOICE_NOT_PAYABLE", failure(() -> invoices.recordPayment(billingActor,
                id, new RecordPaymentRequest(100L, "CASH", "R"), null)).code(),
                "draft invoices cannot take payments");

        invoices.issue(billingActor, id, null);
        assertEquals("REFERENCE_REQUIRED", failure(() -> invoices.recordPayment(billingActor,
                id, new RecordPaymentRequest(100L, "MANUAL_TRANSFER", " "), null)).code());
    }

    @Test
    void voidRulesAndNumberRetention() {
        InvoiceDetailDto draft = generate();
        UUID draftId = draft.invoice().id();

        assertEquals("REASON_REQUIRED", failure(() -> invoices.voidInvoice(billingActor,
                draftId, new VoidInvoiceRequest("  "), null)).code());
        InvoiceDetailDto voided = invoices.voidInvoice(billingActor, draftId,
                new VoidInvoiceRequest("Generated in error"), null);
        assertEquals("VOID", voided.invoice().status());
        assertEquals("Generated in error", voided.voidReason());
        assertNotNull(voided.voidedAt());
        assertEquals("INVOICE_NOT_VOIDABLE", failure(() -> invoices.voidInvoice(billingActor,
                draftId, new VoidInvoiceRequest("again"), null)).code());

        // An issued invoice keeps its number after void (§G.7: no reuse).
        InvoiceDetailDto issued = issue();
        String number = issued.invoice().number();
        InvoiceDetailDto voidedIssued = invoices.voidInvoice(billingActor, issued.invoice().id(),
                new VoidInvoiceRequest("Wrong period"), null);
        assertEquals("VOID", voidedIssued.invoice().status());
        assertEquals(number, voidedIssued.invoice().number());

        // A paid invoice cannot be voided, and neither can one with payments.
        InvoiceDetailDto paid = issue();
        UUID paidId = paid.invoice().id();
        invoices.recordPayment(billingActor, paidId,
                new RecordPaymentRequest(100L, "CASH", "C1"), null);
        assertEquals("INVOICE_HAS_PAYMENTS", failure(() -> invoices.voidInvoice(billingActor,
                paidId, new VoidInvoiceRequest("has money"), null)).code());
        invoices.recordPayment(billingActor, paidId,
                new RecordPaymentRequest(15545L, "CASH", "C2"), null);
        assertEquals("INVOICE_NOT_VOIDABLE", failure(() -> invoices.voidInvoice(billingActor,
                paidId, new VoidInvoiceRequest("paid"), null)).code());
    }

    @Test
    void supportRoIsDeniedAtTheServiceGate() {
        ApiException denied = failure(() -> invoices.generate(supportActor, request(), null));
        assertEquals(HttpStatus.FORBIDDEN, denied.status());
    }

    @Test
    void listFiltersPagesAndDetailIsNeutral() {
        generate();
        generate();

        InvoicePageDto page = invoices.list(organisationId, 0, 10);
        assertEquals(2, page.total());
        assertEquals(2, page.items().size());
        assertEquals(0, page.page());
        assertEquals(10, page.size());
        assertEquals(1, invoices.list(organisationId, 1, 1).items().size());
        assertEquals("DRAFT", page.items().get(0).status());

        assertEquals("INVALID_PAGINATION", failure(() -> invoices.list(organisationId, -1, 10)).code());
        assertEquals("INVALID_PAGINATION", failure(() -> invoices.list(organisationId, 0, 0)).code());

        ApiException missing = failure(() -> invoices.detail(UUID.randomUUID()));
        assertEquals(HttpStatus.NOT_FOUND, missing.status());
    }
}
