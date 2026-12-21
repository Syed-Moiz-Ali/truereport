package com.truereport.reports;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.localization.LanguageRepository;
import com.truereport.localization.api.LanguageDtos.LanguageDto;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.mock.web.MockServletContext;
import org.thymeleaf.context.WebContext;
import org.thymeleaf.spring6.SpringTemplateEngine;
import org.thymeleaf.templateresolver.FileTemplateResolver;
import org.thymeleaf.web.IWebExchange;
import org.thymeleaf.web.servlet.JakartaServletWebApplication;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * Public report page: no hardcoded document center, complete snapshot content.
 *
 * <p>Renders {@code report/public-report} through the real {@link ReportViewMapper}
 * page model plus the real Thymeleaf template and asserts the document cards and
 * fake diagnostics are gone while every snapshot category/item/photo/video is shown.
 */
class PublicReportCompletionTest {

    private static final ObjectMapper JSON = new ObjectMapper();

    private static EvidenceDerivative image(UUID assetId) {
        return new EvidenceDerivative(UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID(),
                assetId, "PUBLIC_FULL", "reports/key-" + assetId, new byte[]{1, 2, 3},
                "image/jpeg", 9L, 10, 10);
    }

    private static EvidenceDerivative video(UUID assetId) {
        return new EvidenceDerivative(UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID(),
                assetId, "PUBLIC_FULL", "reports/key-" + assetId, new byte[]{1, 2, 3},
                "video/mp4", 11L, null, null);
    }

    private ReportSnapshot snapshot(UUID photoA, UUID photoB, UUID photoC, UUID clip) {
        ReportSnapshot.ItemSnapshot oil = new ReportSnapshot.ItemSnapshot(
                "ENG-OIL-01", "Engine Oil", null, null, null, "Engine Oil Condition",
                "Checked ok", "", "NO_ISSUE_OBSERVED", null, "All good", "en",
                null, "", List.of(photoA.toString(), photoB.toString()), List.of());
        ReportSnapshot.Measurement tread = new ReportSnapshot.Measurement(
                "TREAD", "FL", new BigDecimal("5.5"), "mm", "ATTENTION_RECOMMENDED", 70);
        ReportSnapshot.ItemSnapshot tyre = new ReportSnapshot.ItemSnapshot(
                "TYRE-FLT-01", "Tyre Tread", null, null, null, "Front Tyre Tread",
                "Low tread", "", "ATTENTION_RECOMMENDED", null, "Worn edge", "en",
                "LOW_TREAD", "Tread below 6mm", List.of(photoC.toString()), List.of(tread));
        ReportSnapshot.ItemSnapshot brakes = new ReportSnapshot.ItemSnapshot(
                "BRK-PAD-01", "Brake Pads", null, null, null, "Brake Pad Thickness",
                "Worn out", "", "DEFECT_FOUND", "SAFETY_CRITICAL", "Metal on metal", "en",
                "WORN", "Replace now", List.of(photoA.toString(), clip.toString()), List.of());
        ReportSnapshot.Category engine = new ReportSnapshot.Category(
                "Engine", null, "Engine", List.of(oil, brakes));
        ReportSnapshot.Category wheels = new ReportSnapshot.Category(
                "Wheels", null, "Wheels", List.of(tyre));
        return new ReportSnapshot(
                "JOB-TEST-01", 1, "2026-12-01T07:46:36", "2026-12-01T08:00:00",
                new ReportSnapshot.Vehicle("Toyota", "Yaris", 2022, "***KDE1",
                        10000, "KM", "SUV", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 3, "2026-12-01T07:46:00"),
                new ReportSnapshot.Workshop("QA Workshop", "Main"),
                new ReportSnapshot.Technician("QA Technician"),
                "B6 Smoke", new ReportSnapshot.Coverage(3, 3, 3, 0, 0, 0),
                new ReportSnapshot.Summary(1, 1, 1, 100.0),
                73, "C", false, null,
                List.of(brakes),
                List.of(engine, wheels),
                List.of(), List.of("Limit one"), "Disclaimer text",
                "abc123hash", "en");
    }

    private String render(Map<String, Object> page, String token) {
        return render(page, token, null, null);
    }

    private String render(Map<String, Object> page, String token, List<?> languages,
                          String activeLanguage) {
        FileTemplateResolver resolver = new FileTemplateResolver();
        resolver.setPrefix("src/main/resources/templates/report/");
        resolver.setSuffix(".html");
        resolver.setCharacterEncoding(StandardCharsets.UTF_8.name());
        resolver.setTemplateMode("HTML");
        SpringTemplateEngine engine = new SpringTemplateEngine();
        engine.setTemplateResolver(resolver);
        MockServletContext servletContext = new MockServletContext();
        MockHttpServletRequest request = new MockHttpServletRequest(servletContext);
        MockHttpServletResponse response = new MockHttpServletResponse();
        JakartaServletWebApplication application =
                JakartaServletWebApplication.buildApplication(servletContext);
        IWebExchange exchange = application.buildExchange(request, response);
        WebContext context = new WebContext(exchange);
        context.setVariable("r", page);
        context.setVariable("token", token);
        context.setVariable("languages", languages);
        context.setVariable("activeLanguage", activeLanguage);
        return engine.process("public-report", context);
    }

    @Test
    @SuppressWarnings("unchecked")
    void publicPageIsCompleteWithNoHardcodedDocuments() throws Exception {
        UUID photoA = UUID.randomUUID();
        UUID photoB = UUID.randomUUID();
        UUID photoC = UUID.randomUUID();
        UUID clip = UUID.randomUUID();
        ReportSnapshot snap = snapshot(photoA, photoB, photoC, clip);
        String snapshotJson = JSON.writeValueAsString(snap);
        ReportVersion version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 1,
                "JOB-TEST-01", new byte[]{9}, snapshotJson, new byte[]{8},
                LocalDateTime.of(2026, 12, 1, 7, 46, 36));
        List<EvidenceDerivative> derivatives =
                List.of(image(photoA), image(photoB), image(photoC), video(clip));

        ReportViewMapper mapper = new ReportViewMapper(JSON);
        Map<String, Object> page = mapper.publicPage(version, derivatives, "en", true, "tok123");

        // ---- page model completeness ----
        List<Map<String, Object>> categories = (List<Map<String, Object>>) page.get("categories");
        assertEquals(2, categories.size(), "categories == snapshot categories");
        int items = categories.stream()
                .mapToInt(c -> ((List<?>) c.get("items")).size()).sum();
        assertEquals(3, items, "items == snapshot items");
        Map<String, Object> oilItem = (Map<String, Object>) ((List<?>) categories.get(0).get("items")).get(0);
        String oilPhotos = (String) oilItem.get("photoUrlsJson");
        assertEquals(2, oilPhotos.split("/r/tok123/photo/", -1).length - 1,
                "item with 2 photos exposes both: " + oilPhotos);

        List<Map<String, Object>> showcase = (List<Map<String, Object>>) page.get("vehicleShowcase");
        assertEquals(3, showcase.size(), "gallery == PUBLIC_FULL image derivatives");
        for (Map<String, Object> photo : showcase) {
            assertTrue(photo.get("imageUrl").toString().startsWith("/r/tok123/photo/"),
                    "token-scoped photo url: " + photo.get("imageUrl"));
        }

        List<Map<String, Object>> videos = (List<Map<String, Object>>) page.get("inspectionVideos");
        assertEquals(1, videos.size(), "videos == PUBLIC_FULL video derivatives");
        assertEquals("/r/tok123/video/" + derivatives.get(3).getId(), videos.get(0).get("videoUrl"));

        // key finding carries its real owning category + all photos + its video
        List<Map<String, Object>> findings = (List<Map<String, Object>>) page.get("keyFindings");
        assertEquals(1, findings.size());
        assertEquals("Engine", findings.get(0).get("category"), "real category, not hardcoded");
        assertEquals("/r/tok123/photo/" + derivatives.get(0).getId(), findings.get(0).get("partPhoto"));
        String findingPhotos = (String) findings.get(0).get("photoUrlsJson");
        assertTrue(findingPhotos.contains("/r/tok123/photo/"), "finding exposes its photo");
        String findingVideos = (String) findings.get(0).get("videoUrlsJson");
        assertTrue(findingVideos.contains("/r/tok123/video/"),
                "finding with clip exposes its video: " + findingVideos);
        assertTrue((Boolean) findings.get(0).get("hasVideo"));
        assertEquals("/r/tok123/video/" + derivatives.get(3).getId(), findings.get(0).get("videoUrl"));

        // grade + dates from the snapshot
        assertEquals("C", page.get("grade"));
        assertTrue(page.get("finalizedAt").toString().contains("2026"));
        assertTrue(page.get("publishedAt").toString().contains("2026"));

        // labels: document keys gone, empty-state key present
        Map<String, Object> labels = (Map<String, Object>) page.get("labels");
        assertFalse(labels.containsKey("batteryReport"));
        assertFalse(labels.containsKey("downloadAllDocuments"));
        assertTrue(labels.containsKey("noVideos"));

        // tyre assembly: localized position, no fabricated fields
        List<Map<String, Object>> tyres = (List<Map<String, Object>>) page.get("tyreAssemblies");
        assertEquals(1, tyres.size());
        assertEquals("Front left", tyres.get(0).get("position"));
        assertFalse(tyres.get(0).containsKey("brakePad") && !((String) tyres.get(0).get("brakePad")).isEmpty(),
                "no fabricated brake pads");
        assertEquals("", tyres.get(0).get("pressure"),
                "pressure key kept empty for the print template (SpringEL fails on missing keys)");
        assertEquals("", tyres.get(0).get("diagnosticSensor"),
                "sensor key kept empty for the print template");
        assertTrue(tyres.get(0).get("treadDepth").toString().contains("5.5"));

        // damage map: all 25 shared-artwork parts; only wheels carry status
        List<Map<String, Object>> mapParts =
                (List<Map<String, Object>>) page.get("damageMapParts");
        assertEquals(25, mapParts.size(), "every map part renders");
        Map<String, Object> flWheel = mapParts.stream()
                .filter(m -> "front_left_wheel".equals(m.get("id"))).findFirst().orElseThrow();
        assertEquals("ATTENTION", flWheel.get("status"),
                "wheel status from positional measurement");
        assertNull(flWheel.get("zoneId"), "no zone link without a matching damage zone");
        for (Map<String, Object> part : mapParts) {
            if (!"front_left_wheel".equals(part.get("id"))) {
                assertEquals("CLEAN", part.get("status"),
                        "no invented panel status: " + part.get("id"));
            }
        }

        // ---- rendered HTML ----
        String html = render(page, "tok123");
        assertFalse(html.contains("id=\"documents\""), "no documents section");
        assertFalse(html.contains("#documents"), "no documents nav chip");
        for (String banned : List.of("14.2V", "680 CCA", "100% Health", "Cold Start",
                "Electrical System Report", "Battery &amp; Charging", "Battery & Charging",
                "Pre-Road Test", "Post-Road Test", "Tire &amp; Wheel", "Dynamic Driving")) {
            assertFalse(html.contains(banned), "hardcoded value leaked: " + banned);
        }
        // complete content renders
        assertTrue(html.contains("Engine Oil Condition"));
        assertTrue(html.contains("Brake Pad Thickness"));
        assertTrue(html.contains("Front Tyre Tread"));
        assertTrue(html.contains("/r/tok123/photo/"));
        assertTrue(html.contains("/r/tok123/video/"));
        assertTrue(html.contains(">C<") || html.contains(">C</span>"), "snapshot grade renders");
        assertTrue(html.contains("data-photos="), "all-photos payload present");
        assertTrue(html.contains("data-action=\"open-video-dialog\""),
                "video cards open the dialog");
        // top-view damage map from the shared artwork, no fake wireframe
        assertTrue(html.contains("/r/assets/vehicle-map-base.png"), "map base renders");
        assertTrue(html.contains("data-part-id=\"front_left_wheel\""), "map parts render");
        assertTrue(html.contains("map-part-attention"), "wheel status class renders");
        assertFalse(html.contains("zone-svg-hotspot"), "old wireframe pins gone");
        assertFalse(html.contains("car-wireframe-svg"), "old wireframe art gone");
        // download buttons render when the link allows PDF
        assertTrue(html.contains("/pdf"), "pdf links render when enabled");
        assertTrue(html.contains("header-download-btn"), "header download button renders");
        // lightbox counter from snapshot, not hardcoded 38
        assertFalse(html.contains(">38<") && html.contains("lightbox-counter-total"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void emptyEvidenceRendersHonestEmptyStates() throws Exception {
        ReportSnapshot snap = new ReportSnapshot(
                "JOB-EMPTY-01", 1, "2026-12-01T07:46:36", "2026-12-01T08:00:00",
                new ReportSnapshot.Vehicle("Toyota", "Yaris", 2022, "***KDE1",
                        10000, "KM", "SUV", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 3, "2026-12-01T07:46:00"),
                new ReportSnapshot.Workshop("QA Workshop", "Main"),
                new ReportSnapshot.Technician("QA Technician"),
                "Nobody", new ReportSnapshot.Coverage(0, 0, 0, 0, 0, 0),
                new ReportSnapshot.Summary(0, 0, 0, 0.0),
                100, "A", false, null,
                List.of(), List.of(), List.of(),
                List.of("Limit one"), "Disclaimer text", "hash0", "en");
        String snapshotJson = JSON.writeValueAsString(snap);
        ReportVersion version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 1,
                "JOB-EMPTY-01", new byte[]{9}, snapshotJson, new byte[]{8},
                LocalDateTime.of(2026, 12, 1, 7, 46, 36));

        Map<String, Object> page = new ReportViewMapper(JSON)
                .publicPage(version, List.of(), "en", true, "tok0");
        String html = render(page, "tok0");

        assertTrue(((List<?>) page.get("vehicleShowcase")).isEmpty());
        assertTrue(((List<?>) page.get("inspectionVideos")).isEmpty());
        assertTrue(html.contains("No public evidence photos."));
        assertTrue(html.contains("No public inspection videos."));
        assertFalse(html.contains("id=\"documents\""));
    }

    @Test
    void arabicPageUsesRtlAndStoredContentHash() throws Exception {
        var snapshotTree =
                JSON.valueToTree(
                        snapshot(
                                UUID.randomUUID(),
                                UUID.randomUUID(),
                                UUID.randomUUID(),
                                UUID.randomUUID()));
        ((com.fasterxml.jackson.databind.node.ObjectNode) snapshotTree).put("language", "ar");
        ReportVersion version =
                new ReportVersion(
                        UUID.randomUUID(),
                        UUID.randomUUID(),
                        3,
                        "RTL-TEST",
                        new byte[] {1},
                        JSON.writeValueAsString(snapshotTree),
                        new byte[] {2, 3},
                        LocalDateTime.of(2026, 12, 1, 7, 0));
        var page =
                new ReportViewMapper(JSON).publicPage(version, List.of(), "en", false, "rtl-token");
        assertEquals("ar", page.get("lang"));
        assertEquals("rtl", page.get("dir"));
        assertEquals(true, page.get("isRtl"));
        assertEquals("0203", page.get("verificationHash"));
        assertTrue(render(page, "rtl-token").contains("dir=\"rtl\""));
    }

    @Test
    void requestedPageLanguageChangesChromeButKeepsSnapshotContent() throws Exception {
        ReportSnapshot snap = snapshot(UUID.randomUUID(), UUID.randomUUID(),
                UUID.randomUUID(), UUID.randomUUID());
        ReportVersion version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 1,
                "LANG-TEST", new byte[]{9}, JSON.writeValueAsString(snap), new byte[]{8},
                LocalDateTime.of(2026, 12, 1, 7, 0));

        Map<String, Object> page = new ReportViewMapper(JSON)
                .publicPage(version, List.of(), "en", "es", false, "lang-token", null, null);

        assertEquals("es", page.get("lang"), "requested chrome language wins");
        assertEquals("en", page.get("contentLang"), "snapshot content stays English");
        assertEquals("ltr", page.get("dir"));
        @SuppressWarnings("unchecked")
        Map<String, Object> labels = (Map<String, Object>) page.get("labels");
        assertEquals(ReportMessages.label("es", "language"), labels.get("language"),
                "page labels come from the Spanish bundle");
        String html = render(page, "lang-token");
        assertTrue(html.contains("Engine Oil Condition"),
                "snapshot item text is not translated");
        assertTrue(html.contains(ReportMessages.label("es", "summary")),
                "Spanish chrome label renders");
    }

    @Test
    void printPageLanguageChangesChromeButKeepsSnapshotContent() throws Exception {
        ReportSnapshot snap = snapshot(UUID.randomUUID(), UUID.randomUUID(),
                UUID.randomUUID(), UUID.randomUUID());
        ReportVersion version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 1,
                "PRINT-LANG-TEST", new byte[]{9}, JSON.writeValueAsString(snap), new byte[]{8},
                LocalDateTime.of(2026, 12, 1, 7, 0));
        ReportViewMapper mapper = new ReportViewMapper(JSON);

        Map<String, Object> unchanged = mapper.printPage(version, List.of());
        assertEquals("en", unchanged.get("lang"),
                "without a language the snapshot language is kept");

        Map<String, Object> arabic = mapper.printPage(version, List.of(), null, null, null, "ar");
        assertEquals("ar", arabic.get("lang"), "the requested print language wins");
        assertEquals("rtl", arabic.get("dir"));
        @SuppressWarnings("unchecked")
        Map<String, Object> labels = (Map<String, Object>) arabic.get("labels");
        assertEquals(ReportMessages.label("ar", "summary"), labels.get("summary"),
                "print chrome labels come from the Arabic bundle");

        String html = renderPrint(arabic);
        assertTrue(html.contains("dir=\"rtl\""), "print page renders RTL");
        assertTrue(html.contains(ReportMessages.label("ar", "title")),
                "Arabic chrome reaches the printed document");
        assertTrue(html.contains("Engine Oil"),
                "snapshot item text is not re-translated by the print language");
    }

    private String renderPrint(Map<String, Object> page) {
        page.put("fontCss", "");
        FileTemplateResolver resolver = new FileTemplateResolver();
        resolver.setPrefix("src/main/resources/templates/");
        resolver.setSuffix(".html");
        resolver.setCharacterEncoding(StandardCharsets.UTF_8.name());
        resolver.setTemplateMode("HTML");
        SpringTemplateEngine engine = new SpringTemplateEngine();
        engine.setTemplateResolver(resolver);
        org.thymeleaf.context.Context context = new org.thymeleaf.context.Context();
        context.setVariable("r", page);
        return engine.process("report/print-report", context);
    }

    @Test
    void requestedArabicChromeLanguageFlipsDirectionAndKeepsStoredHash() throws Exception {
        ReportSnapshot snap = snapshot(UUID.randomUUID(), UUID.randomUUID(),
                UUID.randomUUID(), UUID.randomUUID());
        ReportVersion version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 1,
                "AR-LANG-TEST", new byte[]{9}, JSON.writeValueAsString(snap), new byte[]{2, 3},
                LocalDateTime.of(2026, 12, 1, 7, 0));

        Map<String, Object> page = new ReportViewMapper(JSON)
                .publicPage(version, List.of(), "en", "ar", false, "ar-lang", null, null);

        assertEquals("ar", page.get("lang"));
        assertEquals("en", page.get("contentLang"));
        assertEquals("rtl", page.get("dir"));
        assertEquals("0203", page.get("verificationHash"));
        assertTrue(render(page, "ar-lang").contains("dir=\"rtl\""));
    }

    @Test
    void languageSwitchOffersEveryLiveRegistryLanguage() throws Exception {
        ReportSnapshot snap = snapshot(UUID.randomUUID(), UUID.randomUUID(),
                UUID.randomUUID(), UUID.randomUUID());
        ReportVersion version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 1,
                "NAV-TEST", new byte[]{9}, JSON.writeValueAsString(snap), new byte[]{8},
                LocalDateTime.of(2026, 12, 1, 7, 0));
        Map<String, Object> page = new ReportViewMapper(JSON)
                .publicPage(version, List.of(), "en", "es", false, "nav-token", null, null);
        LanguageRepository repository = mock(LanguageRepository.class);
        when(repository.findLive()).thenReturn(List.of(
                new LanguageDto("en", "English", "ltr", true, true, 0, "LIVE"),
                new LanguageDto("es", "Español", "ltr", true, false, 1, "LIVE"),
                new LanguageDto("fr", "Français", "ltr", true, false, 2, "LIVE"),
                new LanguageDto("de", "Deutsch", "ltr", true, false, 3, "LIVE"),
                new LanguageDto("ar", "العربية", "rtl", true, false, 4, "LIVE")));
        ReportLanguageCatalog catalog = new ReportLanguageCatalog(repository);

        String html = render(page, "nav-token", catalog.options(), "es");

        assertTrue(html.contains("id=\"reportLanguageSelect\""));
        for (String code : List.of("en", "es", "fr", "de", "ar")) {
            assertTrue(html.contains("value=\"" + code + "\""),
                    "language option missing: " + code);
        }
        assertTrue(html.contains("selected"), "the active language starts selected");
    }

    @Test
    void publicSignatureRendersUsingPublicLabelsInBothLanguages() throws Exception {
        for (String language : List.of("en", "ar")) {
            var tree = JSON.valueToTree(snapshot(UUID.randomUUID(), UUID.randomUUID(),
                    UUID.randomUUID(), UUID.randomUUID()));
            var root = (com.fasterxml.jackson.databind.node.ObjectNode) tree;
            root.put("language", language);
            root.put("score", 82);
            root.putArray("gradeBoundaries").addObject()
                    .put("gradeCode", "QA-GRADE").put("minScore", 81).put("maxScore", 99);
            root.putObject("signature")
                    .put("imageDataUri", "data:image/png;base64,cWE=")
                    .put("signerName", "QA signed customer")
                    .put("signedAt", "2026-12-03T05:00:00Z");
            var version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 1,
                    "QA-SIGNATURE", new byte[]{1}, JSON.writeValueAsString(root),
                    new byte[]{2}, LocalDateTime.of(2026, 12, 3, 5, 0));
            var page = new ReportViewMapper(JSON).publicPage(version, List.of(), language, false, "qa");
            String html = render(page, "qa");
            assertTrue(html.contains("QA signed customer"));
            assertTrue(html.contains(ReportMessages.label(language, "signature")));
            assertTrue(html.contains("QA-GRADE"));
            assertTrue(html.contains("81% – 99%"));
            assertTrue(html.contains("82%"));
            assertFalse(html.contains("90% – 100%"));
        }
    }

    @Test
    void storedUtcReportTimesAreConvertedToGstRatherThanRelabelled() {
        assertEquals("03 Dec 2026, 09:39 GST",
                ReportViewMapper.formatDate("2026-12-03T05:39:00Z", "en"));
        assertEquals("03 Dec 2026, 09:39 GST",
                ReportViewMapper.formatDate("2026-12-03T05:39:00", "en"));
        assertEquals("03 Dec 2026, 09:39 GST",
                ReportViewMapper.formatDate("2026-12-03T09:39:00+04:00", "en"));
    }
}
