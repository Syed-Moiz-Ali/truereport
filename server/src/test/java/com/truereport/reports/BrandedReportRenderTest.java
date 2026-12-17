package com.truereport.reports;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.tenancy.BrandProfile;
import com.truereport.tenancy.BrandResolver;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.thymeleaf.spring6.SpringTemplateEngine;
import org.thymeleaf.templateresolver.FileTemplateResolver;

import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M4-05: brand parameterisation of the rendered PDF templates. Unbranded
 * organisations keep the exact TrueReport literals; a branded organisation
 * replaces the wordmark, colours and {@code @page} footer, and its logo is
 * embedded as a data URI (Chromium cannot fetch URLs from the temporary file).
 */
class BrandedReportRenderTest {

    private static final ObjectMapper JSON = new ObjectMapper();
    private static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G'};

    private static final BrandProfile ACME = new BrandProfile("Acme Inspections",
            "#123456", "#654321", "help@acme.test", "acme", PNG, "image/png");

    private ObjectStorage storage() {
        return new ObjectStorage() {
            @Override
            public void put(String key, byte[] content, String contentType) {
            }

            @Override
            public byte[] get(String key) {
                return new byte[0];
            }

            @Override
            public URI presignedGet(String key, Duration ttl) {
                return URI.create("memory://" + key);
            }

            @Override
            public URI presignedPut(String key, Duration ttl, String contentType) {
                return URI.create("memory://" + key);
            }

            @Override
            public void delete(String key) {
            }
        };
    }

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

    private ReportVersion version() throws Exception {
        ReportSnapshot.ItemSnapshot item = new ReportSnapshot.ItemSnapshot(
                "ENG-OIL-01", "Engine Oil", null, null, null, "Engine Oil", "", "",
                "NO_ISSUE_OBSERVED", null, "All good", "en", null, "",
                List.of(), List.of(), 42);
        ReportSnapshot.Category category = new ReportSnapshot.Category(
                "Engine", null, "Engine", List.of(item));
        ReportSnapshot snapshot = new ReportSnapshot(
                "M405-PDF-01", 1, "2026-12-17T05:00:00", "2026-12-17T05:30:00",
                new ReportSnapshot.Vehicle("Toyota", "Yaris", 2022, "***KDE1",
                        10000, "KM", "SUV", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 1, "2026-12-17T05:00:00"),
                new ReportSnapshot.Workshop("QA Workshop", "Main"),
                new ReportSnapshot.Technician("QA Technician"),
                "QA Customer", new ReportSnapshot.Coverage(1, 1, 1, 0, 0, 0),
                new ReportSnapshot.Summary(1, 1, 0, 100.0),
                42, "D", false, null, List.of(item), List.of(category),
                List.of(), List.of("Limitation"), "Disclaimer", "hash", "en");
        return new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 1,
                "M405-PDF-01", new byte[]{1, 2}, JSON.writeValueAsString(snapshot),
                new byte[]{3}, LocalDateTime.of(2026, 12, 17, 5, 0));
    }

    private ReportPdfService service(BrandProfile brand) {
        BrandResolver brands = Mockito.mock(BrandResolver.class);
        Mockito.when(brands.forWorkshop(Mockito.any(UUID.class))).thenReturn(brand);
        return new ReportPdfService(engine(), new ReportViewMapper(JSON), new ReportFonts(),
                html -> html.getBytes(StandardCharsets.UTF_8), storage(), brands);
    }

    private String renderPrint(BrandProfile brand) throws Exception {
        byte[] pdf = service(brand).render(version(), List.of());
        return new String(pdf, StandardCharsets.UTF_8);
    }

    private String renderPublic(BrandProfile brand) throws Exception {
        Map<String, Object> page = new ReportViewMapper(JSON)
                .publicPage(version(), List.of(), "en", true, "tok");
        page.put("brand", brand.templateModel());
        byte[] pdf = service(brand).renderPublicPage(page, "tok", List.of(), null, null);
        return new String(pdf, StandardCharsets.UTF_8);
    }

    @Test
    void unbrandedPrintKeepsTheTrueReportLiterals() throws Exception {
        String html = renderPrint(BrandProfile.platformDefault());
        assertTrue(html.contains("--brand-dark:   #006C49"), "default token literal");
        assertTrue(html.contains("content: \"TrueReport\""), "default @page footer");
        assertTrue(html.contains("<div class=\"cover-brand-name\">TrueReport</div>"), html);
        assertTrue(html.contains("TrueReport\u2122"), "trademark wordmark preserved");
        assertFalse(html.contains("Acme"), "no override block is emitted");
        assertFalse(html.contains("--brand: #654321"));
    }

    @Test
    void brandedPrintInjectsNameColoursFooterAndLogo() throws Exception {
        String html = renderPrint(ACME);
        assertTrue(html.contains("--brand-dark: #123456"), html);
        assertTrue(html.contains("--brand: #654321"), html);
        assertTrue(html.contains("content: \"Acme Inspections\""), "generated @page footer");
        assertTrue(html.contains("<div class=\"cover-brand-name\">Acme Inspections</div>"), html);
        assertTrue(html.contains("data:image/png;base64,"), "logo embedded for Chromium");
        assertFalse(html.contains("TrueReport\u2122"), "tenant wordmark replaces the trademark");
    }

    @Test
    void unbrandedPublicPageKeepsTheTrueReportLook() throws Exception {
        String html = renderPublic(BrandProfile.platformDefault());
        assertTrue(html.contains(">TrueReport</span>"), "masthead and colophon name");
        assertFalse(html.contains("class=\"brand__logo\""), "no logo element without a logo");
        assertTrue(html.contains("--accent: #0a6b4e"), "the stylesheet's own default stands");
        assertFalse(html.contains("--on-accent: #FFFFFF; --accent-soft"),
                "no theme override when unbranded");
    }

    @Test
    void brandedPublicPageInjectsNameThemeAndEmbeddedLogo() throws Exception {
        String html = renderPublic(ACME);
        assertTrue(html.contains(">Acme Inspections</span>"), html);
        assertTrue(html.contains("--accent: #123456"), "brand theme override");
        assertTrue(html.contains("class=\"brand__logo\""), "logo rendered when it exists");
        assertTrue(html.contains("data:image/png;base64,"),
                "the URL is swapped for a data URI in the PDF");
        assertFalse(html.contains("/api/v1/public/branding/logo?slug=acme"),
                "Chromium cannot fetch the public URL");
    }
}
