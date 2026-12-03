package com.truereport.reports;

import com.fasterxml.jackson.databind.ObjectMapper;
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
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** Temporary render-to-file harness for redesign screenshots. Not part of the suite. */
class PublicReportPreviewDumpTest {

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

    private static ReportSnapshot.ItemSnapshot item(String code, String label, String result,
            String severity, String note, List<UUID> photos, List<ReportSnapshot.Measurement> measurements,
            Integer score) {
        List<String> ids = new ArrayList<>();
        photos.forEach(p -> ids.add(p.toString()));
        return new ReportSnapshot.ItemSnapshot(code, label, null, null, null, label, "", "",
                result, severity, note, "en", null, "", ids, measurements, score);
    }

    private static ReportSnapshot snapshot(UUID[] p, UUID[] v) {
        ReportSnapshot.ItemSnapshot oil = item("ENG-OIL-01", "Engine oil condition",
                "NO_ISSUE_OBSERVED", null, "Clear, at correct level.", List.of(p[0], p[1]), List.of(), 95);
        ReportSnapshot.ItemSnapshot coolant = item("ENG-COOL-01", "Coolant level and colour",
                "NO_ISSUE_OBSERVED", null, "", List.of(p[2]), List.of(), 92);
        ReportSnapshot.ItemSnapshot belt = item("ENG-BELT-01", "Auxiliary drive belt",
                "ATTENTION_RECOMMENDED", "MINOR", "Light surface cracking on the inner ribs. Replace at next service.",
                List.of(p[3]), List.of(), 74);
        ReportSnapshot.ItemSnapshot pads = item("BRK-PAD-FR", "Front brake pads",
                "DEFECT_FOUND", "SAFETY_CRITICAL", "Friction material below 2 mm on the outer pad. Metal backing is close to the disc.",
                List.of(p[4], p[5], v[0]), List.of(), 38);
        ReportSnapshot.ItemSnapshot discs = item("BRK-DSC-FR", "Front brake discs",
                "ATTENTION_RECOMMENDED", "MODERATE", "Light scoring across the swept face; measure again at pad replacement.",
                List.of(p[6]), List.of(), 68);
        ReportSnapshot.ItemSnapshot abs = item("BRK-ABS-01", "ABS and stability control",
                "NO_ISSUE_OBSERVED", null, "No stored fault codes. Self-test passed.", List.of(), List.of(), 100);
        ReportSnapshot.Measurement fl = new ReportSnapshot.Measurement("TREAD", "FL", new BigDecimal("5.5"), "mm", "ATTENTION_RECOMMENDED", 70);
        ReportSnapshot.Measurement fr = new ReportSnapshot.Measurement("TREAD", "FR", new BigDecimal("7.2"), "mm", "NO_ISSUE_OBSERVED", 100);
        ReportSnapshot.Measurement rl = new ReportSnapshot.Measurement("TREAD", "RL", new BigDecimal("7.8"), "mm", "NO_ISSUE_OBSERVED", 100);
        ReportSnapshot.Measurement rr = new ReportSnapshot.Measurement("TREAD", "RR", new BigDecimal("7.6"), "mm", "NO_ISSUE_OBSERVED", 100);
        ReportSnapshot.ItemSnapshot tyre = item("TYRE-TREAD-01", "Tyre tread depth",
                "ATTENTION_RECOMMENDED", "MODERATE", "Front left is worn on the outer shoulder. Check alignment.",
                List.of(p[7], p[8], v[1]), List.of(fl, fr, rl, rr), 70);
        ReportSnapshot.ItemSnapshot bumper = item("BODY-BUMP-FR", "Front bumper and paint",
                "ATTENTION_RECOMMENDED", "MINOR", "Two stone chips and a scuff on the lower lip. Paint depth within factory range.",
                List.of(p[9], p[10], v[2]), List.of(), 76);
        ReportSnapshot.ItemSnapshot quarter = item("BODY-QTR-L", "Left quarter panel",
                "NO_ISSUE_OBSERVED", null, "", List.of(p[11]), List.of(), 100);
        ReportSnapshot.ItemSnapshot seats = item("INT-SEAT-01", "Seat upholstery and rails",
                "NO_ISSUE_OBSERVED", null, "No tears. Rails free of play.", List.of(p[12]), List.of(), 96);
        ReportSnapshot.ItemSnapshot info = item("INT-INFO-01", "Infotainment and controls",
                "NO_ISSUE_OBSERVED", null, "All controls respond. Software version current.", List.of(p[13]), List.of(), 98);
        ReportSnapshot.ItemSnapshot battery = item("ELC-BAT-01", "Battery and charging",
                "NO_ISSUE_OBSERVED", null, "12.6 V at rest, 14.1 V charging.", List.of(), List.of(
                        new ReportSnapshot.Measurement("VOLT", null, new BigDecimal("12.6"), "V", "NO_ISSUE_OBSERVED", 94)), 94);
        ReportSnapshot.ItemSnapshot lights = item("ELC-LGT-01", "Exterior lighting",
                "NO_ISSUE_OBSERVED", null, "", List.of(), List.of(), 100);

        ReportSnapshot.Category engine = new ReportSnapshot.Category(
                "Engine & powertrain", null, "Engine & powertrain", List.of(oil, coolant, belt));
        ReportSnapshot.Category brakes = new ReportSnapshot.Category(
                "Brakes & safety", null, "Brakes & safety", List.of(pads, discs, abs));
        ReportSnapshot.Category tyres = new ReportSnapshot.Category(
                "Tyres & wheels", null, "Tyres & wheels", List.of(tyre));
        ReportSnapshot.Category body = new ReportSnapshot.Category(
                "Body & paint", null, "Body & paint", List.of(bumper, quarter));
        ReportSnapshot.Category interior = new ReportSnapshot.Category(
                "Interior & cabin", null, "Interior & cabin", List.of(seats, info));
        ReportSnapshot.Category electrical = new ReportSnapshot.Category(
                "Electrical", null, "Electrical", List.of(battery, lights));

        return new ReportSnapshot(
                "TR-2026-004182", 3, "2026-12-01T07:46:36", "2026-12-01T08:00:00",
                new ReportSnapshot.Vehicle("Mercedes-Benz", "GLC 300", 2021, "W1N***KDE1",
                        64200, "KM", "SUV", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 3, "2026-12-01T07:46:00"),
                new ReportSnapshot.Workshop("Al Quoz Diagnostic Centre", "Al Quoz"),
                new ReportSnapshot.Technician("Rashid Al Mansoori"),
                "Hessa Al Marzooqi",
                new ReportSnapshot.Coverage(14, 14, 14, 0, 0, 0),
                new ReportSnapshot.Summary(4, 1, 8, 100.0),
                86, "B", false, null,
                List.of(pads, belt, tyre, bumper),
                List.of(engine, brakes, tyres, body, interior, electrical),
                List.of(new ReportSnapshot.NotChecked("Underbody corrosion", null, "NOT_CHECKED",
                        "Vehicle could not be raised on the workshop lift during this visit.")),
                List.of("Coverage is not a condition score."),
                "This is a visual, non-invasive inspection. Components were not dismantled. Hidden faults may remain. This report is not a warranty, official certificate or independent approval, and reflects the vehicle only at the time and within the scope of the inspection.",
                "8f4c1d9b7a2e6c05d3f8114a9e7b2c6d", "en");
    }

    @Test
    void dump() throws Exception {
        org.junit.jupiter.api.Assumptions.assumeTrue(
                System.getProperty("preview.out") != null, "preview harness");
        UUID[] p = new UUID[14];
        for (int i = 0; i < p.length; i++) {
            p[i] = UUID.randomUUID();
        }
        UUID[] v = {UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID()};
        ReportSnapshot snap = snapshot(p, v);
        var tree = (com.fasterxml.jackson.databind.node.ObjectNode) JSON.valueToTree(snap);
        String signatureSvg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 320 90'>"
                + "<path d='M8 62 C34 18 52 78 74 44 C92 16 104 70 126 52 "
                + "C150 32 168 66 192 44 C214 24 234 62 252 46 C272 30 290 52 312 40' "
                + "fill='none' stroke='#171a15' stroke-width='3' stroke-linecap='round'/></svg>";
        tree.putObject("signature")
                .put("imageDataUri", "data:image/svg+xml;base64,"
                        + java.util.Base64.getEncoder().encodeToString(
                                signatureSvg.getBytes(StandardCharsets.UTF_8)))
                .put("signerName", "Hessa Al Marzooqi")
                .put("signedAt", "01 Dec 2026, 11:58 GST");
        var bands = tree.putArray("gradeBoundaries");
        bands.addObject().put("gradeCode", "A").put("minScore", 90).put("maxScore", 100);
        bands.addObject().put("gradeCode", "B").put("minScore", 75).put("maxScore", 89);
        bands.addObject().put("gradeCode", "C").put("minScore", 60).put("maxScore", 74);
        bands.addObject().put("gradeCode", "D").put("minScore", 0).put("maxScore", 59);
        String json = JSON.writeValueAsString(tree);
        ReportVersion version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(), 3,
                "TR-2026-004182", new byte[]{9}, json, new byte[]{8},
                LocalDateTime.of(2026, 12, 1, 7, 46, 36));
        List<EvidenceDerivative> derivatives = new ArrayList<>();
        for (UUID id : p) {
            derivatives.add(image(id));
        }
        for (UUID id : v) {
            derivatives.add(video(id));
        }

        String previewLang = System.getProperty("preview.lang", "en");
        Map<String, Object> page = "en".equals(previewLang)
                ? new ReportViewMapper(JSON).publicPage(version, derivatives, "en", true, "preview-token")
                : new ReportViewMapper(JSON).publicPage(version, derivatives, null, previewLang,
                        true, "preview-token", null, null);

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
        context.setVariable("token", "preview-token");
        context.setVariable("languages", List.of(
                new Object() {
                    public String getCode() { return "en"; }
                    public String getNativeName() { return "English"; }
                },
                new Object() {
                    public String getCode() { return "ar"; }
                    public String getNativeName() { return "العربية"; }
                }));
        context.setVariable("activeLanguage", "en");
        String html = engine.process("public-report", context);

        Path out = Path.of(System.getProperty("preview.out",
                System.getProperty("java.io.tmpdir") + "/truereport-preview/index.html"));
        Files.createDirectories(out.getParent());
        Files.writeString(out, html, StandardCharsets.UTF_8);
        System.out.println("PREVIEW_WRITTEN " + out.toAbsolutePath());
    }
}
