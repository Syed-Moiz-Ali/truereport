package com.truereport.billing.api;

import com.truereport.billing.InvoiceService;
import com.truereport.billing.PlatformBillingService;
import com.truereport.billing.api.BillingDtos.BillingPlanDto;
import com.truereport.billing.api.BillingDtos.CreateInvoiceRequest;
import com.truereport.billing.api.BillingDtos.InvoiceDetailDto;
import com.truereport.billing.api.BillingDtos.InvoicePageDto;
import com.truereport.billing.api.BillingDtos.OrganisationBillingPageDto;
import com.truereport.billing.api.BillingDtos.OrganisationBillingSummaryDto;
import com.truereport.billing.api.BillingDtos.RecordPaymentRequest;
import com.truereport.billing.api.BillingDtos.VoidInvoiceRequest;
import com.truereport.shared.security.CurrentUserService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/**
 * Platform billing API (spec M3-billing §F). Everything under
 * {@code /api/v1/platform/billing/**} is OWNER+BILLING at the HTTP matcher
 * (M2-01); the class-level {@code @PreAuthorize} repeats it as defence in
 * depth, and the write services re-check {@code BILLING_WRITE}. SUPPORT_RO has
 * no access to this sub-path, even for reads. No customer-facing endpoint here
 * - the workshop app console is M3-06.
 *
 * <p>M3-03 added the manual-invoice surface; M3-07 adds the console's reads
 * (subscription directory, per-organisation detail, plan catalogue) under the
 * same reserved matcher.
 */
@RestController
@RequestMapping("/api/v1/platform/billing")
@PreAuthorize("hasAnyRole('PLATFORM_OWNER','PLATFORM_BILLING')")
public class PlatformBillingController {

    private final InvoiceService invoices;
    private final PlatformBillingService billing;
    private final CurrentUserService currentUserService;

    public PlatformBillingController(InvoiceService invoices, PlatformBillingService billing,
                                     CurrentUserService currentUserService) {
        this.invoices = invoices;
        this.billing = billing;
        this.currentUserService = currentUserService;
    }

    // ------------------------------------------------------- M3-07 console reads

    /** §F/§I: seeded plan tiers (read-only in M3-07). */
    @GetMapping("/plans")
    public List<BillingPlanDto> plans() {
        return billing.plans();
    }

    /** §F: paged organisation subscriptions with plan, status, period and meters. */
    @GetMapping("/subscriptions")
    public OrganisationBillingPageDto subscriptions(
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return billing.subscriptions(status, page, size);
    }

    /** §F: one organisation's subscription detail (neutral 404 when unknown). */
    @GetMapping("/subscriptions/{organisationId}")
    public OrganisationBillingSummaryDto subscription(@PathVariable UUID organisationId) {
        return billing.subscription(organisationId);
    }

    // ------------------------------------------------------- M3-03 invoicing

    /** §F: generate a DRAFT invoice for an organisation period. */
    @PostMapping("/invoices")
    public ResponseEntity<InvoiceDetailDto> generate(JwtAuthenticationToken authentication,
                                                     @RequestBody CreateInvoiceRequest request,
                                                     HttpServletRequest http) {
        InvoiceDetailDto created =
                invoices.generate(currentUserService.require(authentication), request, http);
        return ResponseEntity.status(201).body(created);
    }

    @GetMapping("/invoices")
    public InvoicePageDto list(@RequestParam(required = false) UUID organisationId,
                               @RequestParam(defaultValue = "0") int page,
                               @RequestParam(defaultValue = "20") int size) {
        return invoices.list(organisationId, page, size);
    }

    @GetMapping("/invoices/{id}")
    public InvoiceDetailDto detail(@PathVariable UUID id) {
        return invoices.detail(id);
    }

    /** §F/§J: authenticated PDF only - never a public link. */
    @GetMapping("/invoices/{id}/pdf")
    public ResponseEntity<byte[]> pdf(@PathVariable UUID id) {
        InvoiceService.InvoicePdf document = invoices.pdf(id);
        String filename = document.number() == null
                ? "invoice-draft-" + id + ".pdf"
                : document.number() + ".pdf";
        return ResponseEntity.ok()
                .contentType(MediaType.APPLICATION_PDF)
                .header(HttpHeaders.CONTENT_DISPOSITION,
                        "attachment; filename=\"" + filename + "\"")
                .body(document.bytes());
    }

    /** §F: DRAFT -> ISSUED, number allocated. */
    @PostMapping("/invoices/{id}/issue")
    public InvoiceDetailDto issue(JwtAuthenticationToken authentication, @PathVariable UUID id,
                                  HttpServletRequest http) {
        return invoices.issue(currentUserService.require(authentication), id, http);
    }

    /** §F: record a manual payment against the ledger. */
    @PostMapping("/invoices/{id}/payments")
    public InvoiceDetailDto recordPayment(JwtAuthenticationToken authentication,
                                          @PathVariable UUID id,
                                          @RequestBody RecordPaymentRequest request,
                                          HttpServletRequest http) {
        return invoices.recordPayment(currentUserService.require(authentication), id, request, http);
    }

    /** §E: void a DRAFT/ISSUED invoice with a reason. */
    @PostMapping("/invoices/{id}/void")
    public InvoiceDetailDto voidInvoice(JwtAuthenticationToken authentication,
                                        @PathVariable UUID id,
                                        @RequestBody VoidInvoiceRequest request,
                                        HttpServletRequest http) {
        return invoices.voidInvoice(currentUserService.require(authentication), id, request, http);
    }
}
