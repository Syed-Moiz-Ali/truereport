package com.truereport.billing;

import com.truereport.billing.api.BillingDtos.CreateInvoiceRequest;
import com.truereport.billing.api.BillingDtos.InvoiceDetailDto;
import com.truereport.billing.api.BillingDtos.InvoiceLineDto;
import com.truereport.billing.api.BillingDtos.InvoicePageDto;
import com.truereport.billing.api.BillingDtos.InvoiceSummaryDto;
import com.truereport.billing.api.BillingDtos.PaymentDto;
import com.truereport.billing.api.BillingDtos.RecordPaymentRequest;
import com.truereport.billing.api.BillingDtos.VoidInvoiceRequest;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.outbox.OutboxWriter;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import com.truereport.shared.web.PageValidator;
import com.truereport.webhook.WebhookEventType;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import jakarta.servlet.http.HttpServletRequest;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

/**
 * M3-03: manual invoicing lifecycle (spec M3-billing §E/§F/§G) - generate a
 * DRAFT from the subscription's plan and the period's usage, issue (sequence
 * number allocated under a row lock), record manual payments against the
 * ledger, and void. No gateway call exists here: {@link PaymentProvider} is
 * the seam (decision T6) and {@link ManualPaymentProvider} is the only
 * implementation.
 *
 * <p>VAT is computed in minor units (fils) with one documented rule,
 * {@link Money#vat} (HALF_UP). Buyer/seller names are snapshotted on the
 * invoice, so later renames never rewrite an issued document. Invoice events
 * are appended here; the one subscription transition this service triggers is
 * reactivation after a settling payment (M3-04, via
 * {@link SubscriptionService#reactivateIfSettled}) - trial/grace/suspension
 * transitions belong to the sweep (M3-04) and dunning (M3-05).
 */
@Service
public class InvoiceService {

    private static final Logger LOG = LoggerFactory.getLogger(InvoiceService.class);

    /**
     * §D overage price: AED 1 (100 fils) per job beyond the plan allowance
     * (PROPOSED, founder-confirmable - the same table as the plan prices).
     */
    public static final long OVERAGE_JOB_PRICE_MINOR = 100L;

    /** Days from issue to the payment due date (grace then follows, §G.5). */
    public static final int DUE_DAYS = 30;

    private static final DateTimeFormatter MONTH =
            DateTimeFormatter.ofPattern("MMMM yyyy", Locale.ENGLISH);

    private final InvoiceRepository invoices;
    private final InvoiceLineRepository lines;
    private final PaymentRecordRepository payments;
    private final SubscriptionRepository subscriptions;
    private final PlanRepository plans;
    private final OrganisationRepository organisations;
    private final UsageCounterRepository counters;
    private final SubscriptionEventRepository events;
    private final SubscriptionService subscriptionService;
    private final InvoiceNumberAllocator numbers;
    private final InvoicePdfService pdf;
    private final FieldAuditService audit;
    private final Clock clock;
    private final String sellerName;
    private final String sellerTrn;
    private final OutboxWriter outbox;

    public InvoiceService(InvoiceRepository invoices, InvoiceLineRepository lines,
                          PaymentRecordRepository payments, SubscriptionRepository subscriptions,
                          PlanRepository plans, OrganisationRepository organisations,
                          UsageCounterRepository counters, SubscriptionEventRepository events,
                          SubscriptionService subscriptionService,
                          InvoiceNumberAllocator numbers, InvoicePdfService pdf,
                          FieldAuditService audit, Clock clock,
                          @Value("${truereport.billing.seller-name:TrueReport}") String sellerName,
                          @Value("${truereport.billing.seller-trn:}") String sellerTrn,
                          OutboxWriter outbox) {
        this.invoices = invoices;
        this.lines = lines;
        this.payments = payments;
        this.subscriptions = subscriptions;
        this.plans = plans;
        this.organisations = organisations;
        this.counters = counters;
        this.events = events;
        this.subscriptionService = subscriptionService;
        this.numbers = numbers;
        this.pdf = pdf;
        this.audit = audit;
        this.clock = clock;
        this.sellerName = sellerName;
        this.sellerTrn = sellerTrn == null || sellerTrn.isBlank() ? null : sellerTrn.trim();
        this.outbox = outbox;
    }

    // ------------------------------------------------------------------
    // Generate
    // ------------------------------------------------------------------

    /** §F: DRAFT invoice for the organisation period with plan + overage lines. */
    @Transactional
    public InvoiceDetailDto generate(CurrentUser actor, CreateInvoiceRequest request,
                                     HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.BILLING_WRITE);
        if (request == null || request.organisationId() == null) {
            throw required("organisationId");
        }
        if (request.periodStart() == null) {
            throw required("periodStart");
        }
        if (request.periodEnd() == null) {
            throw required("periodEnd");
        }
        if (request.periodEnd().isBefore(request.periodStart())) {
            throw ApiException.validation("INVOICE_PERIOD_INVALID",
                    "periodEnd must not be before periodStart",
                    List.of(FieldIssue.of("periodEnd", "INVALID", "error.field.invalid")));
        }
        String buyerTrn = optionalText(request.buyerTrn(), 15, "buyerTrn");
        String notes = optionalText(request.notes(), 500, "notes");

        Invoice invoice = createDraft(request.organisationId(), request.periodStart(),
                request.periodEnd(), buyerTrn, notes, actor.userId());
        audit.record(actor, "INVOICE_CREATED", "INVOICE", invoice.getId().toString(), null,
                state(invoice), null, http, invoice.getOrganisationId(), null);
        return detail(invoice);
    }

    /**
     * M3-05 §H: scheduler-side DRAFT for the next subscription period. Same
     * lines, VAT and snapshots as the API path, but no actor or permission
     * check and a SYSTEM audit row; the rollover's period guard owns
     * idempotency, so this method mints exactly what it is asked to.
     */
    @Transactional
    public Invoice generateForPeriod(UUID organisationId, LocalDate periodStart,
                                     LocalDate periodEnd) {
        Invoice invoice = createDraft(organisationId, periodStart, periodEnd, null, null, null);
        audit.recordActor(null, "SYSTEM", "INVOICE_CREATED", "INVOICE", invoice.getId(),
                state(invoice), "period rollover", organisationId, null);
        return invoice;
    }

    /** Shared draft core: plan line + overage from the period's counter row. */
    private Invoice createDraft(UUID organisationId, LocalDate periodStart, LocalDate periodEnd,
                                String buyerTrn, String notes, UUID createdBy) {
        Organisation organisation = organisations.findById(organisationId)
                .orElseThrow(ApiException::notFound);
        Subscription subscription = subscriptions.findByOrganisationId(organisation.getId())
                .orElseThrow(ApiException::notFound);
        Plan plan = plans.findById(subscription.getPlanId())
                .orElseThrow(() -> new IllegalStateException(
                        "Subscription " + subscription.getId() + " references a missing plan"));

        // Meters are monthly rows keyed by the UTC month start (M3-02).
        LocalDate period = YearMonth.from(periodStart).atDay(1);
        List<InvoiceLine> invoiceLines = new ArrayList<>();
        invoiceLines.add(new InvoiceLine(plan.getName() + " plan - " + period.format(MONTH), 1,
                plan.getPriceMinor(), InvoiceLineKind.PLAN));
        int jobs = counters.findJobsCreated(organisation.getId(), period).orElse(0);
        int overage = Math.max(0, jobs - plan.getIncludedJobsMonthly());
        if (overage > 0) {
            invoiceLines.add(new InvoiceLine(
                    "Job overage - " + overage + " beyond " + plan.getIncludedJobsMonthly()
                            + " included", overage, OVERAGE_JOB_PRICE_MINOR,
                    InvoiceLineKind.OVERAGE));
        }

        long subtotal = invoiceLines.stream().mapToLong(InvoiceLine::getLineTotalMinor).sum();
        long vat = Money.vat(subtotal, plan.getVatRateBps());
        Invoice invoice = invoices.save(new Invoice(organisation.getId(), subscription.getId(),
                organisation.getName(), sellerName, periodStart, periodEnd,
                subtotal, plan.getVatRateBps(), vat, subtotal + vat, buyerTrn, sellerTrn,
                notes, createdBy));
        invoiceLines.forEach(line -> line.assignInvoice(invoice.getId()));
        lines.saveAll(invoiceLines);
        if (buyerTrn == null && "ENTERPRISE".equals(plan.getCode())) {
            // §G.8: buyer TRN is optional but expected for Enterprise invoices.
            LOG.warn("Enterprise invoice {} generated without a buyer TRN", invoice.getId());
        }
        return invoice;
    }

    // ------------------------------------------------------------------
    // Issue
    // ------------------------------------------------------------------

    /** §F/§G.7: DRAFT -> ISSUED with the next INV-YYYY-NNNNNN number. */
    @Transactional
    public InvoiceDetailDto issue(CurrentUser actor, UUID invoiceId, HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.BILLING_WRITE);
        Invoice invoice = invoices.findById(invoiceId).orElseThrow(ApiException::notFound);
        if (invoice.getStatus() != InvoiceStatus.DRAFT) {
            throw conflict("INVOICE_NOT_DRAFT", "Only DRAFT invoices can be issued");
        }
        LocalDateTime now = LocalDateTime.now(clock);
        Map<String, Object> before = state(invoice);
        invoice.issue(numbers.allocate(now.getYear()), now, now.plusDays(DUE_DAYS));
        invoices.save(invoice);
        events.save(new SubscriptionEvent(invoice.getSubscriptionId(),
                SubscriptionEvent.INVOICE_ISSUED, "{\"invoiceId\":\"" + invoice.getId()
                + "\",\"invoiceNumber\":\"" + invoice.getNumber() + "\",\"totalMinor\":"
                + invoice.getTotalMinor() + "}", now));

        audit.record(actor, "INVOICE_ISSUED", "INVOICE", invoice.getId().toString(), before,
                state(invoice), null, http, invoice.getOrganisationId(), null);
        outbox.publish("INVOICE", invoice.getId().toString(), WebhookEventType.INVOICE_ISSUED,
                invoice.getOrganisationId(),
                Map.of("invoiceId", invoice.getId().toString(),
                        "invoiceNumber", invoice.getNumber(),
                        "totalMinor", invoice.getTotalMinor()));
        return detail(invoice);
    }

    // ------------------------------------------------------------------
    // Payments (manual ledger)
    // ------------------------------------------------------------------

    /** §F/§G.9: record a manual payment; PAID when cumulative >= total. */
    @Transactional
    public InvoiceDetailDto recordPayment(CurrentUser actor, UUID invoiceId,
                                          RecordPaymentRequest request, HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.BILLING_WRITE);
        Invoice invoice = invoices.findById(invoiceId).orElseThrow(ApiException::notFound);
        if (request == null || request.amountMinor() == null || request.amountMinor() <= 0) {
            throw ApiException.validation("INVALID_AMOUNT", "amountMinor must be greater than 0",
                    List.of(FieldIssue.of("amountMinor", "MIN", "error.field.invalid")));
        }
        PaymentMethod method = parseMethod(request.method());
        String reference = optionalText(request.reference(), 120, "reference");
        if (method != PaymentMethod.CARD_GATEWAY && reference == null) {
            // §J: manual payment recording requires a reference.
            throw ApiException.validation("REFERENCE_REQUIRED",
                    "A reference is required for manual payments",
                    List.of(FieldIssue.of("reference", "REQUIRED", "error.field.invalid")));
        }
        return applyPayment(invoice, request.amountMinor(), method, reference, actor, http);
    }

    /**
     * M3-08: a signed gateway webhook credits the issued invoice with the same
     * ledger rules as a manual payment (CARD_GATEWAY method, PAID at
     * cumulative >= total, credit event, subscription reactivation) but with
     * no human actor. Called by {@code PaymentWebhookService} inside its
     * transaction; the provider event id is the idempotency key there.
     */
    @Transactional
    public InvoiceDetailDto recordGatewayPayment(String invoiceNumber, long amountMinor,
                                                 String reference) {
        if (invoiceNumber == null || invoiceNumber.isBlank() || amountMinor <= 0) {
            throw ApiException.validation("INVALID_PAYMENT",
                    "Gateway payment event is incomplete",
                    List.of(FieldIssue.of("amountMinor", "MIN", "error.field.invalid")));
        }
        Invoice invoice = invoices.findByNumber(invoiceNumber.trim())
                .orElseThrow(ApiException::notFound);
        return applyPayment(invoice, amountMinor, PaymentMethod.CARD_GATEWAY, reference,
                null, null);
    }

    /** Shared ledger write: one payment row, PAID transition, event, reactivation, audit. */
    private InvoiceDetailDto applyPayment(Invoice invoice, long amountMinor, PaymentMethod method,
                                          String reference, CurrentUser actor,
                                          HttpServletRequest http) {
        if (!invoice.getStatus().isPayable()) {
            throw conflict("INVOICE_NOT_PAYABLE",
                    "Payments can only be recorded on ISSUED invoices");
        }
        LocalDateTime now = LocalDateTime.now(clock);
        long paidBefore = payments.sumByInvoiceId(invoice.getId());
        payments.save(new PaymentRecord(invoice.getId(), amountMinor, method, reference,
                actor == null ? null : actor.userId(), now));
        long paid = paidBefore + amountMinor;
        if (paid >= invoice.getTotalMinor()) {
            invoice.markPaid(now);
            invoices.save(invoice);
            long credit = paid - invoice.getTotalMinor();
            events.save(new SubscriptionEvent(invoice.getSubscriptionId(),
                    SubscriptionEvent.INVOICE_PAID, "{\"invoiceId\":\"" + invoice.getId()
                    + "\",\"paidMinor\":" + paid + ",\"totalMinor\":" + invoice.getTotalMinor()
                    + ",\"creditMinor\":" + Math.max(0, credit) + "}", now));
            // M3-04/decision #9: a settled balance resumes publishing, jobs
            // and users if the subscription was in grace or suspended.
            subscriptionService.reactivateIfSettled(invoice.getSubscriptionId(),
                    actor == null ? null : actor.userId(),
                    actor == null ? "PROVIDER" : actor.role());
            // M5-04 outbox writer: PAID transition + webhook event together.
            outbox.publish("INVOICE", invoice.getId().toString(),
                    WebhookEventType.INVOICE_PAID, invoice.getOrganisationId(),
                    Map.of("invoiceId", invoice.getId().toString(),
                            "invoiceNumber", String.valueOf(invoice.getNumber()),
                            "paidMinor", paid,
                            "totalMinor", invoice.getTotalMinor()));
        }
        Map<String, Object> after = new LinkedHashMap<>(state(invoice));
        after.put("paidMinor", paid);
        audit.record(actor, "INVOICE_PAYMENT_RECORDED", "INVOICE", invoice.getId().toString(),
                Map.of("paidMinor", paidBefore), after, reference, http,
                invoice.getOrganisationId(), null);
        return detail(invoice);
    }

    // ------------------------------------------------------------------
    // Void
    // ------------------------------------------------------------------

    /** §E: DRAFT/ISSUED -> VOID with a reason; the number is kept (§G.7). */
    @Transactional
    public InvoiceDetailDto voidInvoice(CurrentUser actor, UUID invoiceId,
                                        VoidInvoiceRequest request, HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.BILLING_WRITE);
        Invoice invoice = invoices.findById(invoiceId).orElseThrow(ApiException::notFound);
        String reason = request == null ? null : optionalText(request.reason(), 255, "reason");
        if (reason == null) {
            throw ApiException.validation("REASON_REQUIRED", "A void reason is required",
                    List.of(FieldIssue.of("reason", "REQUIRED", "error.field.invalid")));
        }
        if (!invoice.getStatus().isVoidable()) {
            throw conflict("INVOICE_NOT_VOIDABLE",
                    "Only DRAFT or ISSUED invoices can be voided");
        }
        if (payments.existsByInvoiceId(invoiceId)) {
            throw conflict("INVOICE_HAS_PAYMENTS",
                    "An invoice with recorded payments cannot be voided");
        }
        Map<String, Object> before = state(invoice);
        LocalDateTime now = LocalDateTime.now(clock);
        invoice.voidInvoice(reason, now);
        invoices.save(invoice);
        events.save(new SubscriptionEvent(invoice.getSubscriptionId(),
                SubscriptionEvent.INVOICE_VOID, "{\"invoiceId\":\"" + invoice.getId()
                + "\",\"invoiceNumber\":" + (invoice.getNumber() == null
                ? "null" : "\"" + invoice.getNumber() + "\"") + "}", now));
        audit.record(actor, "INVOICE_VOID", "INVOICE", invoice.getId().toString(), before,
                state(invoice), reason, http, invoice.getOrganisationId(), null);
        return detail(invoice);
    }

    // ------------------------------------------------------------------
    // Reads + PDF
    // ------------------------------------------------------------------

    /** Paged list, newest first; optional organisation filter. */
    @Transactional(readOnly = true)
    public InvoicePageDto list(UUID organisationId, int page, int size) {
        PageValidator.ValidatedPage validated = PageValidator.validate(page, size);
        PageRequest pageable = PageRequest.of(validated.page(), validated.size());
        Page<Invoice> result = organisationId == null
                ? invoices.findAllByOrderByCreatedAtDesc(pageable)
                : invoices.findByOrganisationIdOrderByCreatedAtDesc(organisationId, pageable);
        return new InvoicePageDto(result.getContent().stream().map(this::summary).toList(),
                result.getTotalElements(), validated.page(), validated.size());
    }

    @Transactional(readOnly = true)
    public InvoiceDetailDto detail(UUID invoiceId) {
        return detail(invoices.findById(invoiceId).orElseThrow(ApiException::notFound));
    }

    /** §F/§J: PDF bytes for an entitled caller, never a public link. */
    @Transactional(readOnly = true)
    public InvoicePdf pdf(UUID invoiceId) {
        Invoice invoice = invoices.findById(invoiceId).orElseThrow(ApiException::notFound);
        return new InvoicePdf(pdf.render(invoice, lines.findByInvoiceIdOrderByIdAsc(invoiceId),
                payments.findByInvoiceIdOrderByRecordedAtAsc(invoiceId)), invoice.getNumber());
    }

    /** Rendered invoice PDF plus its number (null while DRAFT). */
    public record InvoicePdf(byte[] bytes, String number) {
    }

    // ------------------------------------------------------------------
    // Mapping + helpers
    // ------------------------------------------------------------------

    private InvoiceDetailDto detail(Invoice invoice) {
        List<InvoiceLine> invoiceLines = lines.findByInvoiceIdOrderByIdAsc(invoice.getId());
        List<PaymentRecord> invoicePayments =
                payments.findByInvoiceIdOrderByRecordedAtAsc(invoice.getId());
        long paid = invoicePayments.stream().mapToLong(PaymentRecord::getAmountMinor).sum();
        return new InvoiceDetailDto(summary(invoice), invoice.getBuyerTrn(),
                invoice.getSellerName(), invoice.getSellerTrn(), invoice.getGatewayRef(),
                invoice.getNotes(), invoice.getVoidedAt(), invoice.getVoidReason(), paid,
                invoice.getTotalMinor() - paid,
                invoiceLines.stream().map(this::lineDto).toList(),
                invoicePayments.stream().map(this::paymentDto).toList());
    }

    private InvoiceSummaryDto summary(Invoice invoice) {
        return new InvoiceSummaryDto(invoice.getId(), invoice.getNumber(),
                invoice.getOrganisationId(), invoice.getSubscriptionId(), invoice.getBuyerName(),
                invoice.getStatus().name(), invoice.getSubtotalMinor(), invoice.getVatRateBps(),
                invoice.getVatMinor(), invoice.getTotalMinor(), invoice.getCurrency(),
                invoice.getPeriodStart(), invoice.getPeriodEnd(), invoice.getIssuedAt(),
                invoice.getDueAt(), invoice.getPaidAt(), invoice.getCreatedAt());
    }

    private InvoiceLineDto lineDto(InvoiceLine line) {
        return new InvoiceLineDto(line.getId(), line.getDescription(), line.getQuantity(),
                line.getUnitAmountMinor(), line.getLineTotalMinor(), line.getKind().name());
    }

    private PaymentDto paymentDto(PaymentRecord payment) {
        return new PaymentDto(payment.getId(), payment.getAmountMinor(),
                payment.getMethod().name(), payment.getReference(), payment.getRecordedBy(),
                payment.getRecordedAt());
    }

    private static Map<String, Object> state(Invoice invoice) {
        Map<String, Object> state = new LinkedHashMap<>();
        state.put("status", invoice.getStatus().name());
        state.put("number", invoice.getNumber());
        state.put("totalMinor", invoice.getTotalMinor());
        state.put("currency", invoice.getCurrency());
        return state;
    }

    private static PaymentMethod parseMethod(String method) {
        if (method != null) {
            for (PaymentMethod candidate : PaymentMethod.values()) {
                if (candidate.name().equals(method.trim())) {
                    return candidate;
                }
            }
        }
        throw ApiException.validation("INVALID_PAYMENT_METHOD",
                "method must be MANUAL_TRANSFER, CASH or CARD_GATEWAY",
                List.of(FieldIssue.of("method", "INVALID", "error.field.invalid")));
    }

    private static String optionalText(String value, int max, String field) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        if (trimmed.isEmpty()) {
            return null;
        }
        if (trimmed.length() > max) {
            throw ApiException.validation("FIELD_TOO_LONG", field + " exceeds " + max + " characters",
                    List.of(FieldIssue.of(field, "MAX_LENGTH", "error.field.invalid")));
        }
        return trimmed;
    }

    private static ApiException required(String field) {
        return ApiException.validation("FIELD_REQUIRED", field + " is required",
                List.of(FieldIssue.of(field, "REQUIRED", "error.field.invalid")));
    }

    private static ApiException conflict(String code, String message) {
        return ApiException.conflict(code, message);
    }
}
