package com.truereport.billing.api;

import com.truereport.billing.CustomerBillingService;
import com.truereport.billing.InvoiceService;
import com.truereport.billing.api.BillingDtos.CustomerBillingSummaryDto;
import com.truereport.billing.api.BillingDtos.InvoiceDetailDto;
import com.truereport.billing.api.BillingDtos.InvoicePageDto;
import com.truereport.shared.security.CurrentUserService;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/**
 * M3-06 customer billing console API (spec M3-billing §F/§I): read-only plan,
 * usage and invoices for the caller's organisation. There is deliberately no
 * POST/PATCH customer-side (§G.1) - plan changes and payment recording are
 * platform console work (M3-07).
 *
 * <p>Path is {@code /api/v1/org/billing} per §F. SecurityConfig has no role
 * matcher for {@code /org/**} yet (only {@code authenticated()}), so the
 * service's {@code requireOrgPermission(BILLING_VIEW)} is the gate - the first
 * real M2-02 enforcement site (ORG_OWNER/ORG_ADMIN yes, AREA_MANAGER no).
 */
@RestController
@RequestMapping("/api/v1/org/billing")
public class CustomerBillingController {

    private final CustomerBillingService billing;
    private final CurrentUserService currentUserService;

    public CustomerBillingController(CustomerBillingService billing,
                                     CurrentUserService currentUserService) {
        this.billing = billing;
        this.currentUserService = currentUserService;
    }

    @GetMapping
    public CustomerBillingSummaryDto summary(JwtAuthenticationToken authentication) {
        return billing.summary(currentUserService.require(authentication));
    }

    @GetMapping("/invoices")
    public InvoicePageDto invoices(JwtAuthenticationToken authentication,
                                   @RequestParam(defaultValue = "0") int page,
                                   @RequestParam(defaultValue = "20") int size) {
        return billing.invoices(currentUserService.require(authentication), page, size);
    }

    @GetMapping("/invoices/{id}")
    public InvoiceDetailDto invoice(JwtAuthenticationToken authentication,
                                    @PathVariable UUID id) {
        return billing.invoice(currentUserService.require(authentication), id);
    }

    /** §F/§J: authenticated PDF only - never a public link. */
    @GetMapping("/invoices/{id}/pdf")
    public ResponseEntity<byte[]> pdf(JwtAuthenticationToken authentication,
                                      @PathVariable UUID id) {
        InvoiceService.InvoicePdf document =
                billing.pdf(currentUserService.require(authentication), id);
        String filename = document.number() == null
                ? "invoice-draft-" + id + ".pdf"
                : document.number() + ".pdf";
        return ResponseEntity.ok()
                .contentType(MediaType.APPLICATION_PDF)
                .header(HttpHeaders.CONTENT_DISPOSITION,
                        "attachment; filename=\"" + filename + "\"")
                .body(document.bytes());
    }
}
