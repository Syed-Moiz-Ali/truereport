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
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** The PDF is the public report page with embedded assets, not a separate layout. */
class PublicReportPdfRenderTest {

    private static final ObjectMapper JSON = new ObjectMapper();
    private static final String SVG = "<svg xmlns='http://www.w3.org/2000/svg' width='40' height='30'>"
            + "<rect width='40' height='30' fill='#0a6b4e'/></svg>";

    private record Fixture(Map<String, Object> page, List<EvidenceDerivative> derivatives) {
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

    private ObjectStorage storage() {
        byte[] bytes = SVG.getBytes(StandardCharsets.UTF_8);
        return new ObjectStorage() {
            @Override
            public void put(String key, byte[] content, String contentType) {
            }

            @Override
            public byte[] get(String key) {
                return bytes;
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

    private Fixture fixture(String uiLanguage) throws Exception {
        UUID photo = UUID.randomUUID();
        ReportSnapshot.ItemSnapshot item = new ReportSnapshot.ItemSnapshot(
                "ENG-OIL-01", "Engine Oil", null, null, null, "Engine Oil", "", "",
                "DEFECT_FOUND", "SAFETY_CRITICAL", "Replace at once", "en", null, "",
                List.of(photo.toString()), List.of(), 42);
        ReportSnapshot.Category category = new ReportSnapshot.Category(
                "Engine", null, "Engine", List.of(item));
        ReportSnapshot snapshot = new ReportSnapshot(
                "PDF-TEST-01", 2, "2026-12-03T05:00:00", "2026-12-03T05:30:00",
                new ReportSnapshot.Vehicle("Toyota", "Yaris", 2022, "***KDE1",
                        10000, "KM", "SUV", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 2, "2026-12-03T05:00:00"),
                new ReportSnapshot.Workshop("QA Workshop", "Main"),
                new ReportSnapshot.Technician("QA Technician"),
                "QA Customer", new ReportSnapshot.Coverage(1, 1, 1, 0, 0, 0),
                new ReportSnapshot.Summary(1, 1, 0, 100.0),
                42, "D", false, null, List.of(item), List.of(category),
                List.of(), List.of("Limitation"), "Disclaimer", "hash", "en");
        ReportVersion version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 2,
                "PDF-TEST-01", new byte[]{1, 2}, JSON.writeValueAsString(snapshot),
                new byte[]{3}, LocalDateTime.of(2026, 12, 3, 5, 0));
        EvidenceDerivative derivative = new EvidenceDerivative(
                UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID(), photo,
                "PUBLIC_FULL", "photo-key", SVG.getBytes(StandardCharsets.UTF_8),
                "image/svg+xml", (long) SVG.length(), 40, 30);
        Map<String, Object> page = new ReportViewMapper(JSON)
                .publicPage(version, List.of(derivative), null, uiLanguage, true,
                        "tok", null, null);
        return new Fixture(page, List.of(derivative));
    }

    private BrandResolver defaultBrands() {
        BrandResolver brands = Mockito.mock(BrandResolver.class);
        Mockito.when(brands.forWorkshop(Mockito.any(java.util.UUID.class)))
                .thenReturn(BrandProfile.platformDefault());
        return brands;
    }

    private String renderHtml(Fixture fixture) throws Exception {
        String[] captured = new String[1];
        PdfRenderer renderer = html -> {
            captured[0] = html;
            return new byte[]{1};
        };
        ReportPdfService service = new ReportPdfService(engine(), new ReportViewMapper(JSON),
                new ReportFonts(), renderer, storage(), defaultBrands());
        service.renderPublicPage(fixture.page(), "tok", fixture.derivatives(), null, null);
        return captured[0];
    }

    @Test
    void publicPdfUsesTheSamePageWithEmbeddedAssets() throws Exception {
        Fixture fixture = fixture("en");
        String html = renderHtml(fixture);
        assertTrue(html.contains("<style>"), "stylesheet inlined");
        assertTrue(html.contains("@font-face"), "fonts embedded");
        assertTrue(html.contains("data:image/svg+xml;base64"), "photos embedded");
        assertFalse(html.contains("<script"), "no scripts in the PDF HTML");
        assertFalse(html.contains("src=\"/r/tok/photo/"), "no relative photo URLs in src");
        assertFalse(html.contains("src=\"/r/assets/vehicle-map-base.png\""), "map embedded");
        assertTrue(html.contains("Engine Oil"), "report content preserved");
        if (System.getProperty("pdf.preview.html") != null) {
            Path out = Path.of(System.getProperty("pdf.preview.html"));
            Files.createDirectories(out.getParent());
            Files.writeString(out, html, StandardCharsets.UTF_8);
        }
    }

    @Test
    void publicPdfChromeFollowsTheRequestedLanguage() throws Exception {
        String arabic = renderHtml(fixture("ar"));
        assertTrue(arabic.contains("dir=\"rtl\""), "RTL direction");
        assertTrue(arabic.contains(ReportMessages.label("ar", "overview")), "Arabic chrome labels");
        if (System.getProperty("pdf.preview.ar") != null) {
            Path out = Path.of(System.getProperty("pdf.preview.ar"));
            Files.createDirectories(out.getParent());
            Files.writeString(out, arabic, StandardCharsets.UTF_8);
        }
    }

    @Test
    void publicPdfRendersGeneratedFindingNoteInEnglishAndArabic() throws Exception {
        String enNote = FindingNoteComposer.compose("en", "DEFECT_FOUND", List.of(
                new FindingNoteComposer.NoteValue("ISSUE_TYPE", "Issue Type", null, "WORN", "Worn", null, null, null, 1),
                new FindingNoteComposer.NoteValue("LOCATION", "Location", null, "FRONT_LEFT", "Front Left", null, null, null, 2),
                new FindingNoteComposer.NoteValue("COMPONENT", "Component", null, "BRAKE_PAD", "Brake Pad", null, null, null, 3),
                new FindingNoteComposer.NoteValue("ACTION", "Recommended Action", null, "REPLACE", "Replace", null, null, null, 6),
                new FindingNoteComposer.NoteValue("URGENCY", "Urgency", null, "IMMEDIATE", "Immediate", null, null, null, 7)
        ));
        String arNote = FindingNoteComposer.compose("ar", "DEFECT_FOUND", List.of(
                new FindingNoteComposer.NoteValue("ISSUE_TYPE", "نوع المشكلة", null, "WORN", "متآكل", null, null, null, 1),
                new FindingNoteComposer.NoteValue("LOCATION", "الموقع", null, "FRONT_LEFT", "أمامي يسار", null, null, null, 2),
                new FindingNoteComposer.NoteValue("COMPONENT", "الجزء", null, "BRAKE_PAD", "فحمات الفرامل", null, null, null, 3),
                new FindingNoteComposer.NoteValue("ACTION", "الإجراء الموصى به", null, "REPLACE", "استبدال", null, null, null, 6),
                new FindingNoteComposer.NoteValue("URGENCY", "الأولوية", null, "IMMEDIATE", "فوري", null, null, null, 7)
        ));

        String enHtml = renderHtml(fixtureWithGeneratedNote("en", "Front Brake Pads", enNote));
        if (System.getProperty("pdf.preview.finding.en") != null) {
            Path out = Path.of(System.getProperty("pdf.preview.finding.en"));
            Files.createDirectories(out.getParent());
            Files.writeString(out, enHtml, StandardCharsets.UTF_8);
        }
        assertTrue(enHtml.contains(enNote), "EN generated note rendered");
        assertTrue(enHtml.contains("lang=\"en\""), "EN note lang");
        assertTrue(enHtml.contains("dir=\"ltr\""), "EN note dir");

        String arHtml = renderHtml(fixtureWithGeneratedNote("ar", "فحمات الفرامل الأمامية", arNote));
        if (System.getProperty("pdf.preview.finding.ar") != null) {
            Path out = Path.of(System.getProperty("pdf.preview.finding.ar"));
            Files.createDirectories(out.getParent());
            Files.writeString(out, arHtml, StandardCharsets.UTF_8);
        }
        assertTrue(arHtml.contains(arNote), "AR generated note rendered");
        assertTrue(arHtml.contains("lang=\"ar\""), "AR note lang");
        assertTrue(arHtml.contains("dir=\"rtl\""), "AR note dir");
    }

    private Fixture fixtureWithGeneratedNote(String uiLanguage, String label, String generatedNote) throws Exception {
        UUID photo = UUID.randomUUID();
        ReportSnapshot.ItemSnapshot item = new ReportSnapshot.ItemSnapshot(
                "BRK-PAD-01", label, null, null, null, label, "", "",
                "DEFECT_FOUND", "SAFETY_CRITICAL", "", uiLanguage, null, "",
                List.of(photo.toString()), List.of(), 38, generatedNote);
        ReportSnapshot.Category category = new ReportSnapshot.Category(
                "ar".equals(uiLanguage) ? "الفرامل" : "Brakes", null,
                "ar".equals(uiLanguage) ? "الفرامل" : "Brakes", List.of(item));
        ReportSnapshot snapshot = new ReportSnapshot(
                "PDF-J12-01", 2, "2026-12-08T10:00:00", "2026-12-08T10:30:00",
                new ReportSnapshot.Vehicle("Toyota", "Yaris", 2022, "***KDE1",
                        10000, "KM", "SUV", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 2, "2026-12-08T10:00:00"),
                new ReportSnapshot.Workshop("TrueReport Workshop", "Main"),
                new ReportSnapshot.Technician("QA Technician"),
                "QA Customer", new ReportSnapshot.Coverage(1, 1, 1, 0, 0, 0),
                new ReportSnapshot.Summary(1, 1, 0, 100.0),
                38, "D", false, null, List.of(item), List.of(category),
                List.of(), List.of("Limitation"), "Disclaimer", "hash", uiLanguage);
        ReportVersion version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 2,
                "PDF-J12-01", new byte[]{1, 2}, JSON.writeValueAsString(snapshot),
                new byte[]{3}, LocalDateTime.of(2026, 12, 8, 10, 0));
        EvidenceDerivative derivative = new EvidenceDerivative(
                UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID(), photo,
                "PUBLIC_FULL", "photo-key", SVG.getBytes(StandardCharsets.UTF_8),
                "image/svg+xml", (long) SVG.length(), 40, 30);
        Map<String, Object> page = new ReportViewMapper(JSON)
                .publicPage(version, List.of(derivative), null, uiLanguage, true,
                        "tok", null, null);
        return new Fixture(page, List.of(derivative));
    }
}
