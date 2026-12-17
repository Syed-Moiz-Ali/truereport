package com.truereport.billing;

import com.truereport.reports.PdfRenderer;
import com.truereport.reports.ReportFonts;
import org.springframework.stereotype.Service;
import org.thymeleaf.context.Context;
import org.thymeleaf.spring6.SpringTemplateEngine;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * M3-03: invoice PDF through the existing report pipeline - the Thymeleaf
 * template {@code billing/invoice.html} rendered to HTML and printed by the
 * shared {@link PdfRenderer} (headless Chromium, same as report PDFs). Plain
 * platform letterhead only: no tenant branding fields (M4 boundary).
 *
 * <p>The HTML is fully self-contained (inline CSS, embedded fonts) because
 * Chromium prints it from a temporary file with no server to fetch assets from.
 */
@Service
public class InvoicePdfService {

    private static final DateTimeFormatter DATE = DateTimeFormatter.ofPattern("d MMM yyyy", Locale.ENGLISH);
    private static final DateTimeFormatter DATE_TIME =
            DateTimeFormatter.ofPattern("d MMM yyyy HH:mm", Locale.ENGLISH);

    private final SpringTemplateEngine templateEngine;
    private final ReportFonts fonts;
    private final PdfRenderer renderer;

    public InvoicePdfService(SpringTemplateEngine templateEngine, ReportFonts fonts,
                             PdfRenderer renderer) {
        this.templateEngine = templateEngine;
        this.fonts = fonts;
        this.renderer = renderer;
    }

    public byte[] render(Invoice invoice, List<InvoiceLine> lines, List<PaymentRecord> payments) {
        long paid = payments.stream().mapToLong(PaymentRecord::getAmountMinor).sum();
        Map<String, Object> model = new LinkedHashMap<>();
        model.put("number", invoice.getNumber() == null ? "DRAFT" : invoice.getNumber());
        model.put("status", invoice.getStatus().name());
        model.put("statusClass", statusClass(invoice.getStatus()));
        model.put("currency", invoice.getCurrency());
        model.put("buyerName", invoice.getBuyerName());
        model.put("buyerTrn", invoice.getBuyerTrn());
        model.put("sellerName", invoice.getSellerName());
        model.put("sellerTrn", invoice.getSellerTrn());
        model.put("periodStart", invoice.getPeriodStart().format(DATE));
        model.put("periodEnd", invoice.getPeriodEnd().format(DATE));
        model.put("issuedAt", format(invoice.getIssuedAt()));
        model.put("dueAt", format(invoice.getDueAt()));
        model.put("paidAt", format(invoice.getPaidAt()));
        model.put("subtotal", Money.format(invoice.getSubtotalMinor()));
        model.put("vatRate", Money.percent(invoice.getVatRateBps()));
        model.put("vat", Money.format(invoice.getVatMinor()));
        model.put("total", Money.format(invoice.getTotalMinor()));
        model.put("paid", Money.format(paid));
        model.put("balance", Money.format(Math.max(0, invoice.getTotalMinor() - paid)));
        model.put("notes", invoice.getNotes());
        model.put("voidReason", invoice.getVoidReason());
        model.put("voidNote", invoice.getVoidReason() == null
                ? "VOID" : "VOID: " + invoice.getVoidReason());
        model.put("lines", lines.stream().map(line -> Map.of(
                "description", line.getDescription(),
                "quantity", String.valueOf(line.getQuantity()),
                "unit", Money.format(line.getUnitAmountMinor()),
                "amount", Money.format(line.getLineTotalMinor()))).toList());
        model.put("payments", payments.stream().map(payment -> Map.of(
                "method", payment.getMethod().name(),
                "reference", payment.getReference() == null ? "-" : payment.getReference(),
                "recordedAt", payment.getRecordedAt().format(DATE_TIME),
                "amount", Money.format(payment.getAmountMinor()))).toList());

        Context context = new Context();
        context.setVariable("inv", model);
        context.setVariable("fontCss", fonts.publicFontCss());
        String html = templateEngine.process("billing/invoice", context);
        return renderer.render(html);
    }

    private static String format(LocalDateTime value) {
        return value == null ? "-" : value.format(DATE_TIME);
    }

    private static String statusClass(InvoiceStatus status) {
        return switch (status) {
            case VOID -> "void";
            case DRAFT -> "draft";
            default -> "";
        };
    }
}
