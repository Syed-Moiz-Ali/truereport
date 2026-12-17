package com.truereport.billing;

import com.truereport.reports.ReportFonts;
import org.junit.jupiter.api.Test;
import org.thymeleaf.spring6.SpringTemplateEngine;
import org.thymeleaf.templateresolver.FileTemplateResolver;

import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M3-03: the invoice PDF is the Thymeleaf template rendered through the shared
 * {@link com.truereport.reports.PdfRenderer} - this test captures the HTML the
 * renderer would print (same pattern as PublicReportPdfRenderTest).
 */
class InvoicePdfTemplateTest {

    private SpringTemplateEngine engine() {
        FileTemplateResolver resolver = new FileTemplateResolver();
        resolver.setPrefix("src/main/resources/templates/");
        resolver.setSuffix(".html");
        resolver.setCharacterEncoding(StandardCharsets.UTF_8.name());
        resolver.setTemplateMode("HTML");
        SpringTemplateEngine engine = new SpringTemplateEngine();
        engine.setTemplateResolver(resolver);
        return engine;
    }

    private Invoice issuedInvoice() {
        Invoice invoice = new Invoice(UUID.randomUUID(), UUID.randomUUID(),
                "Acme Inspections LLC", "TrueReport", LocalDate.of(2026, 12, 1),
                LocalDate.of(2026, 12, 31), 15400, 500, 770, 16170, "100123456700003",
                "100987654300001", "PO-77", UUID.randomUUID());
        invoice.issue("INV-2026-000042", LocalDateTime.of(2026, 12, 17, 10, 0),
                LocalDateTime.of(2027, 1, 16, 10, 0));
        return invoice;
    }

    private static InvoiceLine line(String description, int quantity, long unit,
                                    InvoiceLineKind kind) {
        return new InvoiceLine(description, quantity, unit, kind);
    }

    @Test
    void issuedInvoiceHtmlCarriesPartiesLinesVatTotalsAndPayments() {
        Invoice invoice = issuedInvoice();
        String[] captured = new String[1];
        InvoicePdfService service = new InvoicePdfService(engine(), new ReportFonts(), html -> {
            captured[0] = html;
            return "%PDF-1.7".getBytes(StandardCharsets.US_ASCII);
        });

        byte[] pdf = service.render(invoice,
                List.of(line("Starter plan - December 2026", 1, 14900, InvoiceLineKind.PLAN),
                        line("Job overage - 5 beyond 200 included", 5, 100,
                                InvoiceLineKind.OVERAGE)),
                List.of(new PaymentRecord(UUID.randomUUID(), 10000, PaymentMethod.MANUAL_TRANSFER,
                        "BANK-REF-1", UUID.randomUUID(), LocalDateTime.of(2026, 12, 20, 9, 30))));

        assertEquals("%PDF-1.7", new String(pdf, StandardCharsets.US_ASCII),
                "the service returns exactly what the renderer produced");
        String html = captured[0];
        assertTrue(html.contains("@font-face"), "fonts embedded for Chromium");
        assertTrue(html.contains("TAX INVOICE"));
        assertTrue(html.contains("INV-2026-000042"));
        assertTrue(html.contains("TrueReport"), "seller letterhead");
        assertTrue(html.contains("Acme Inspections LLC"), "buyer snapshot");
        assertTrue(html.contains("100123456700003"), "buyer TRN shown when present");
        assertTrue(html.contains("Starter plan - December 2026"));
        assertTrue(html.contains("Job overage - 5 beyond 200 included"));
        assertTrue(html.contains("VAT (5%)"));
        assertTrue(html.contains("AED 154.00"), "subtotal");
        assertTrue(html.contains("AED 7.70"), "VAT");
        assertTrue(html.contains("AED 161.70"), "total");
        assertTrue(html.contains("AED 100.00"), "recorded payment");
        assertTrue(html.contains("BANK-REF-1"));
        assertTrue(html.contains("Payments recorded"));
        assertTrue(html.contains("ISSUED"));
    }

    @Test
    void draftInvoiceHtmlHasNoNumberAndNoPaymentSection() {
        Invoice invoice = new Invoice(UUID.randomUUID(), UUID.randomUUID(), "Acme", "TrueReport",
                LocalDate.of(2026, 12, 1), LocalDate.of(2026, 12, 31), 14900, 500, 745, 15645,
                null, null, null, UUID.randomUUID());
        String[] captured = new String[1];
        InvoicePdfService service = new InvoicePdfService(engine(), new ReportFonts(), html -> {
            captured[0] = html;
            return "%PDF-1.7".getBytes(StandardCharsets.US_ASCII);
        });

        service.render(invoice, List.of(line("Starter plan", 1, 14900, InvoiceLineKind.PLAN)),
                List.of());

        assertTrue(captured[0].contains("DRAFT"));
        assertFalse(captured[0].contains("Payments recorded"));
        assertFalse(captured[0].contains("TRN "), "no TRN line without a TRN");
    }

    @Test
    void voidInvoiceShowsTheReasonBadge() {
        Invoice invoice = issuedInvoice();
        invoice.voidInvoice("Duplicate of INV-2026-000041", LocalDateTime.now());
        String[] captured = new String[1];
        InvoicePdfService service = new InvoicePdfService(engine(), new ReportFonts(), html -> {
            captured[0] = html;
            return "%PDF-1.7".getBytes(StandardCharsets.US_ASCII);
        });

        service.render(invoice, List.of(), List.of());

        assertTrue(captured[0].contains("VOID: Duplicate of INV-2026-000041"));
        assertTrue(captured[0].contains("INV-2026-000042"), "void keeps the number");
    }
}
